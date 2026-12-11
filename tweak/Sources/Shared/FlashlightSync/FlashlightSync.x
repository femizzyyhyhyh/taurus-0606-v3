#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import <mach/mach_time.h>
#import <stdatomic.h>
#import <math.h>
#import <string.h>

#import "FlashlightSync.h"
#import "Shared/AirPlay/AirPlay.h"
#import "Settings/SGModPage.h"
#import "Shared/Audio/SGAudioPipeline.h"

#define SGFlashMonoFrames 4096
static const NSTimeInterval SGFlashPulseDuration = 0.095;
static const NSTimeInterval SGFlashMinimumInterval = 0.085;
static const NSTimeInterval SGFlashSpotifyTimeout = 1.35;

typedef NS_ENUM(NSInteger, SGFlashSource) {
    SGFlashSourceSpotify = 0,
    SGFlashSourceMicrophone = 1,
    SGFlashSourceBoth = 2
};

NSNotificationName const SGFlashlightSyncDidChangeNotification =
    @"com.spotifyglass.flashlightsync.changed";

static atomic_bool sg_flashEnabled = false;
static atomic_bool sg_flashActive = false;
static atomic_bool sg_micRunning = false;

static atomic_int sg_flashSource = SGFlashSourceSpotify;

static atomic_uint sg_audioGeneration = 0;
static atomic_uint sg_pulseGeneration = 0;
static atomic_uint sg_micGeneration = 0;

static atomic_uint_fast64_t sg_lastSpotifyAudio = 0;
static atomic_uint_fast64_t sg_lastPulseTime = 0;

static atomic_uint_fast64_t sg_spotifyRateBits = 0;
static atomic_uint_fast64_t sg_micRateBits = 0;
static atomic_uint_fast64_t sg_spotifyLayout = 0;

static atomic_uint_fast64_t sg_sensitivityBits = 0;
static atomic_uint_fast64_t sg_intensityBits = 0;

static double sg_secondsPerTick = 0.0;

static SGMusicAnalyzer sg_spotifyAnalyzer;
static SGMusicAnalyzer sg_micAnalyzer;

static float sg_spotifyMono[SGFlashMonoFrames];
static float sg_micMono[SGFlashMonoFrames];

static AVAudioEngine *sg_micEngine;
static AVAudioSessionCategory sg_previousCategory;
static AVAudioSessionMode sg_previousMode;
static AVAudioSessionCategoryOptions sg_previousOptions;
static BOOL sg_savedAudioSession = NO;

static dispatch_source_t sg_watchdog;

static void SGFlashStoreDouble(atomic_uint_fast64_t *slot, double value) {
    uint64_t bits = 0;
    memcpy(&bits, &value, sizeof(bits));
    atomic_store_explicit(slot, bits, memory_order_release);
}

static double SGFlashLoadDouble(atomic_uint_fast64_t *slot) {
    uint64_t bits = atomic_load_explicit(slot, memory_order_acquire);
    double value = 0;
    memcpy(&value, &bits, sizeof(value));
    return value;
}

static uint64_t SGFlashNow(void) {
    return mach_absolute_time();
}

static double SGFlashTicksPerSecond(void) {
    mach_timebase_info_data_t info = {0};
    mach_timebase_info(&info);

    if (!info.numer) return 1.0;

    return 1e9 * (double)info.denom / (double)info.numer;
}

static double SGFlashSecondsSince(uint64_t ticks) {
    if (!ticks || sg_secondsPerTick <= 0) return 999.0;
    return (double)(SGFlashNow() - ticks) * sg_secondsPerTick;
}

static BOOL SGFlashPreferenceEnabled(void) {
    BOOL enabled = [[NSUserDefaults standardUserDefaults] boolForKey:SGKeyFlashlightEnabled];
    if (enabled && SGAirPlayOutputActive() && ![[NSUserDefaults standardUserDefaults] boolForKey:SGKeyAirPlayFlashlightEnabled]) return NO;
    return enabled;
}

static NSInteger SGFlashPreferenceSource(void) {
    NSInteger value = [[NSUserDefaults standardUserDefaults]
        integerForKey:SGKeyFlashlightSource];

    return MAX(0, MIN(2, value));
}

static double SGFlashPreferenceSensitivity(void) {
    double value = [[NSUserDefaults standardUserDefaults]
        doubleForKey:SGKeyFlashlightSensitivity];

    if (value <= 0) value = 55.0;
    return MAX(1.0, MIN(100.0, value));
}

static double SGFlashPreferenceIntensity(void) {
    double value = [[NSUserDefaults standardUserDefaults]
        doubleForKey:SGKeyFlashlightIntensity];

    if (value <= 0) value = 75.0;
    return MAX(5.0, MIN(100.0, value));
}

static void SGFlashTorchOff(void) {
    AVCaptureDevice *device =
        [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo];

    if (!device || !device.hasTorch || !device.torchActive) return;

    NSError *error = nil;
    if ([device lockForConfiguration:&error]) {
        [device setTorchMode:AVCaptureTorchModeOff];
        [device unlockForConfiguration];
    }
}

static void SGFlashTorchOn(void) {
    if (!atomic_load_explicit(&sg_flashEnabled, memory_order_acquire)) return;
    if (!atomic_load_explicit(&sg_flashActive, memory_order_acquire)) return;

    AVCaptureDevice *device =
        [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo];

    if (!device || !device.hasTorch) return;

    double intensity = SGFlashLoadDouble(&sg_intensityBits);
    float level = (float)(intensity / 100.0);

    level = MAX(0.05f, MIN(1.0f, level));

    NSError *error = nil;

    if (![device lockForConfiguration:&error]) return;

    if (device.isTorchAvailable) {
        [device setTorchModeOnWithLevel:level error:&error];
    }

    [device unlockForConfiguration];
}

static void SGFlashPulse(void) {
    if (!atomic_load_explicit(&sg_flashEnabled, memory_order_acquire)) return;
    if (!atomic_load_explicit(&sg_flashActive, memory_order_acquire)) return;

    uint64_t now = SGFlashNow();
    uint64_t previous = atomic_load_explicit(&sg_lastPulseTime, memory_order_relaxed);

    if (previous) {
        double elapsed = (double)(now - previous) * sg_secondsPerTick;
        if (elapsed < SGFlashMinimumInterval) return;
    }

    atomic_store_explicit(&sg_lastPulseTime, now, memory_order_relaxed);

    unsigned generation =
        atomic_fetch_add_explicit(&sg_pulseGeneration, 1, memory_order_relaxed) + 1;

    dispatch_async(dispatch_get_main_queue(), ^{
        if (!atomic_load(&sg_flashEnabled)) return;
        if (!atomic_load(&sg_flashActive)) return;

        SGFlashTorchOn();

        dispatch_after(
            dispatch_time(DISPATCH_TIME_NOW,
                (int64_t)(SGFlashPulseDuration * NSEC_PER_SEC)),
            dispatch_get_main_queue(), ^{
                if (atomic_load(&sg_pulseGeneration) != generation) return;
                SGFlashTorchOff();
            }
        );
    });
}

static void SGFlashEmit(const SGMusicEvent *event, void *context) {
    if (!event) return;
    if (!atomic_load_explicit(&sg_flashEnabled, memory_order_relaxed)) return;
    if (!atomic_load_explicit(&sg_flashActive, memory_order_relaxed)) return;

    if (event->kind != SGMusicEventKick &&
        event->kind != SGMusicEventSnare) return;

    double sensitivity = SGFlashLoadDouble(&sg_sensitivityBits);
    double threshold = 0.12 + ((100.0 - sensitivity) / 100.0) * 0.48;

    if (event->intensity < threshold) return;

    SGFlashPulse();
}

static inline float SGFlashReadSample(
    const void *data,
    UInt32 index,
    UInt32 bytes,
    BOOL isFloat,
    UInt32 fraction
) {
    if (bytes == 4) {
        if (isFloat) {
            return ((const float *)data)[index];
        }

        int32_t value = ((const int32_t *)data)[index];

        if (fraction) {
            return (float)((double)value / (double)(1u << fraction));
        }

        return (float)((double)value / 2147483648.0);
    }

    return ((const int16_t *)data)[index] / 32768.0f;
}

static void SGFlashPrepare(AudioUnit output) {
    AudioStreamBasicDescription format = {0};
    UInt32 size = sizeof(format);

    OSStatus status = AudioUnitGetProperty(
        output,
        kAudioUnitProperty_StreamFormat,
        kAudioUnitScope_Output,
        0,
        &format,
        &size
    );

    UInt32 bytes = format.mBitsPerChannel / 8;

    BOOL supported =
        status == noErr &&
        format.mFormatID == kAudioFormatLinearPCM &&
        format.mSampleRate > 0 &&
        format.mChannelsPerFrame > 0 &&
        (bytes == 2 || bytes == 4) &&
        ((format.mFormatFlags & kAudioFormatFlagIsFloat) ||
         (format.mFormatFlags & kAudioFormatFlagIsSignedInteger));

    if (!supported) {
        atomic_store(&sg_spotifyLayout, 0);
        return;
    }

    SGFlashStoreDouble(&sg_spotifyRateBits, format.mSampleRate);

    uint64_t layout =
        (uint64_t)format.mFormatFlags |
        ((uint64_t)(format.mChannelsPerFrame & 0xffff) << 32) |
        ((uint64_t)bytes << 48);

    atomic_store_explicit(&sg_spotifyLayout, layout, memory_order_release);
    atomic_fetch_add_explicit(&sg_audioGeneration, 1, memory_order_relaxed);
}

static OSStatus SGFlashRendered(
    void *refCon,
    AudioUnitRenderActionFlags *flags,
    const AudioTimeStamp *timestamp,
    UInt32 bus,
    UInt32 frames,
    AudioBufferList *data
) {
    if (!flags || !timestamp || !data) return noErr;

    if (!(*flags & kAudioUnitRenderAction_PostRender)) return noErr;
    if (bus != 0 || frames == 0 || data->mNumberBuffers == 0) return noErr;

    if (!atomic_load_explicit(&sg_flashEnabled, memory_order_relaxed)) return noErr;

    NSInteger source = atomic_load_explicit(&sg_flashSource, memory_order_relaxed);

    if (source != SGFlashSourceSpotify && source != SGFlashSourceBoth) return noErr;

    if (*flags & kAudioUnitRenderAction_OutputIsSilence) return noErr;

    uint64_t layout = atomic_load_explicit(&sg_spotifyLayout, memory_order_acquire);

    UInt32 formatFlags = (UInt32)layout;
    UInt32 channels = (UInt32)(layout >> 32) & 0xffff;
    UInt32 bytes = (UInt32)(layout >> 48);

    BOOL isFloat = (formatFlags & kAudioFormatFlagIsFloat) != 0;
    BOOL split = (formatFlags & kAudioFormatFlagIsNonInterleaved) != 0;

    UInt32 fraction =
        (formatFlags & kLinearPCMFormatFlagsSampleFractionMask) >>
        kLinearPCMFormatFlagsSampleFractionShift;

    if ((bytes != 2 && bytes != 4) || channels < 1) return noErr;

    BOOL fits = split
        ? data->mNumberBuffers == channels
        : data->mNumberBuffers == 1 &&
          data->mBuffers[0].mNumberChannels == channels;

    for (UInt32 b = 0; fits && b < data->mNumberBuffers; b++) {
        fits = data->mBuffers[b].mData &&
            data->mBuffers[b].mDataByteSize ==
            frames * bytes * (split ? 1 : channels);
    }

    if (!fits) return noErr;

    double sampleRate = SGFlashLoadDouble(&sg_spotifyRateBits);
    if (sampleRate <= 0) return noErr;

    static double analyzedRate = 0;
    static unsigned analyzedGeneration = 0;

    unsigned generation = atomic_load_explicit(
        &sg_audioGeneration, memory_order_relaxed
    );

    if (sampleRate != analyzedRate || generation != analyzedGeneration) {
        SGMusicAnalyzerReset(
            &sg_spotifyAnalyzer,
            sampleRate,
            SGFlashTicksPerSecond()
        );

        analyzedRate = sampleRate;
        analyzedGeneration = generation;
    }

    atomic_store_explicit(
        &sg_lastSpotifyAudio,
        SGFlashNow(),
        memory_order_relaxed
    );

    const void *left = data->mBuffers[0].mData;

    const void *right =
        split && channels > 1
            ? data->mBuffers[1].mData
            : left;

    UInt32 stride = split ? 1 : channels;
    UInt32 rightOffset = !split && channels > 1 ? 1 : 0;

    uint64_t hostTime =
        (timestamp->mFlags & kAudioTimeStampHostTimeValid)
            ? timestamp->mHostTime
            : SGFlashNow();

    for (UInt32 done = 0; done < frames;) {
        UInt32 count = MIN(
            frames - done,
            (UInt32)SGFlashMonoFrames
        );

        for (UInt32 i = 0; i < count; i++) {
            UInt32 at = (done + i) * stride;

            float l = SGFlashReadSample(
                left, at, bytes, isFloat, fraction
            );

            float r = SGFlashReadSample(
                right, at + rightOffset, bytes, isFloat, fraction
            );

            sg_spotifyMono[i] = 0.5f * (l + r);
        }

        uint64_t chunkTime =
            hostTime +
            (uint64_t)((double)done / sampleRate / sg_secondsPerTick);

        SGMusicAnalyzerProcess(
            &sg_spotifyAnalyzer,
            sg_spotifyMono,
            count,
            chunkTime,
            SGFlashEmit,
            NULL
        );

        done += count;
    }
    return noErr;
}

static void SGFlashStopMicrophone(void);

static void SGFlashMicrophoneEmit(
    const SGMusicEvent *event,
    void *context
) {
    SGFlashEmit(event, context);
}

static void SGFlashStartMicrophone(void) {
    if (atomic_load(&sg_micRunning)) return;
    if (!atomic_load(&sg_flashEnabled)) return;
    if (!atomic_load(&sg_flashActive)) return;

    AVAudioSession *session = AVAudioSession.sharedInstance;

    if (!sg_savedAudioSession) {
        sg_previousCategory = session.category;
        sg_previousMode = session.mode;
        sg_previousOptions = session.categoryOptions;
        sg_savedAudioSession = YES;
    }

    NSError *error = nil;

    BOOL categoryOK = [session setCategory:
        AVAudioSessionCategoryPlayAndRecord
        withOptions:
            AVAudioSessionCategoryOptionMixWithOthers |
            AVAudioSessionCategoryOptionDefaultToSpeaker |
            AVAudioSessionCategoryOptionAllowBluetoothHFP
        error:&error];

    if (!categoryOK) {
        SGFlashStopMicrophone();
        return;
    }

    error = nil;

    if (![session setActive:YES error:&error]) {
        SGFlashStopMicrophone();
        return;
    }

    sg_micEngine = [[AVAudioEngine alloc] init];

    AVAudioInputNode *input = sg_micEngine.inputNode;
    AVAudioFormat *format = [input inputFormatForBus:0];

    if (!format || format.sampleRate <= 0 || format.channelCount == 0) {
        SGFlashStopMicrophone();
        return;
    }

    double sampleRate = format.sampleRate;

    SGFlashStoreDouble(&sg_micRateBits, sampleRate);
    atomic_fetch_add(&sg_micGeneration, 1);

    SGMusicAnalyzerReset(
        &sg_micAnalyzer,
        sampleRate,
        SGFlashTicksPerSecond()
    );

    [input installTapOnBus:0
        bufferSize:1024
        format:format
        block:^(AVAudioPCMBuffer *buffer, AVAudioTime *when) {

        if (!atomic_load(&sg_flashEnabled)) return;
        if (!atomic_load(&sg_flashActive)) return;

        if (atomic_load(&sg_flashSource) == SGFlashSourceSpotify) return;

        AVAudioFrameCount frames = buffer.frameLength;
        AVAudioChannelCount channels = buffer.format.channelCount;

        if (frames == 0 || !buffer.floatChannelData || channels == 0) return;

        const float **channelData =
            (const float **)buffer.floatChannelData;

        uint64_t hostTime =
            when.isHostTimeValid ? when.hostTime : SGFlashNow();

        for (AVAudioFrameCount done = 0; done < frames;) {
            UInt32 count = (UInt32)MIN(
                (AVAudioFrameCount)SGFlashMonoFrames,
                frames - done
            );

            for (UInt32 i = 0; i < count; i++) {
                float sum = 0;

                for (AVAudioChannelCount channel = 0;
                     channel < channels;
                     channel++) {
                    sum += channelData[channel][done + i];
                }

                sg_micMono[i] = sum / (float)channels;
            }

            uint64_t chunkTime =
                hostTime +
                (uint64_t)((double)done /
                    sampleRate / sg_secondsPerTick);

            SGMusicAnalyzerProcess(
                &sg_micAnalyzer,
                sg_micMono,
                count,
                chunkTime,
                SGFlashMicrophoneEmit,
                NULL
            );

            done += count;
        }
    }];

    error = nil;

    if (![sg_micEngine startAndReturnError:&error]) {
        [input removeTapOnBus:0];
        SGFlashStopMicrophone();
        return;
    }

    atomic_store(&sg_micRunning, true);
}

static void SGFlashStopMicrophone(void) {
    if (sg_micEngine) {
        [sg_micEngine.inputNode removeTapOnBus:0];
        [sg_micEngine stop];
        sg_micEngine = nil;
    }

    atomic_store(&sg_micRunning, false);

    if (sg_savedAudioSession) {
        AVAudioSession *session = AVAudioSession.sharedInstance;

        NSError *error = nil;

        [session setActive:NO
            withOptions:AVAudioSessionSetActiveOptionNotifyOthersOnDeactivation
            error:&error];

        error = nil;

        [session setCategory:sg_previousCategory
            mode:sg_previousMode
            options:sg_previousOptions
            error:&error];

        [session setActive:YES error:nil];

        sg_savedAudioSession = NO;
    }
}

static void SGFlashWatchdogTick(void) {
    if (!atomic_load(&sg_flashEnabled) ||
        !atomic_load(&sg_flashActive)) {
        SGFlashStopMicrophone();
        return;
    }

    NSInteger source = atomic_load(&sg_flashSource);

    if (source == SGFlashSourceSpotify) {
        SGFlashStopMicrophone();
        return;
    }

    if (source == SGFlashSourceMicrophone) {
        if (!atomic_load(&sg_micRunning)) {
            SGFlashStartMicrophone();
        }
        return;
    }

    double age = SGFlashSecondsSince(
        atomic_load(&sg_lastSpotifyAudio)
    );

    if (age < SGFlashSpotifyTimeout) {
        SGFlashStopMicrophone();
    } else if (!atomic_load(&sg_micRunning)) {
        SGFlashStartMicrophone();
    }
}

static void SGFlashStartWatchdog(void) {
    if (sg_watchdog) return;

    sg_watchdog = dispatch_source_create(
        DISPATCH_SOURCE_TYPE_TIMER,
        0,
        0,
        dispatch_get_main_queue()
    );

    dispatch_source_set_timer(
        sg_watchdog,
        dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC / 2),
        NSEC_PER_SEC / 2,
        NSEC_PER_SEC / 10
    );

    dispatch_source_set_event_handler(sg_watchdog, ^{
        SGFlashWatchdogTick();
    });

    dispatch_resume(sg_watchdog);
}

static void SGFlashStopWatchdog(void) {
    if (!sg_watchdog) return;

    dispatch_source_cancel(sg_watchdog);
    sg_watchdog = nil;
}

BOOL SGFlashlightSyncSpotifyEnabled(void) {
    return atomic_load(&sg_flashEnabled);
}

NSString *SGFlashlightSyncStatus(void) {
    if (!atomic_load(&sg_flashEnabled)) return @"Off";

    if (!atomic_load(&sg_flashActive)) return @"Paused";

    NSInteger source = atomic_load(&sg_flashSource);

    if (source == SGFlashSourceMicrophone) {
        return atomic_load(&sg_micRunning)
            ? @"Listening to microphone"
            : @"Waiting for microphone";
    }

    if (source == SGFlashSourceBoth) {
        if (atomic_load(&sg_micRunning)) {
            return @"Microphone fallback active";
        }

        if (SGFlashSecondsSince(
            atomic_load(&sg_lastSpotifyAudio)
        ) < SGFlashSpotifyTimeout) {
            return @"Following Spotify";
        }

        return @"Waiting for audio";
    }

    if (SGFlashSecondsSince(
        atomic_load(&sg_lastSpotifyAudio)
    ) < SGFlashSpotifyTimeout) {
        return @"Following Spotify";
    }

    return @"Waiting for Spotify";
}

NSString *SGFlashlightSyncSummary(void) {
    if (!SGFlashPreferenceEnabled()) return @"Off";
    return SGFlashlightSyncStatus();
}

static void SGFlashApplyPreferences(void) {
    BOOL enabled = SGFlashPreferenceEnabled();

    NSInteger source = SGFlashPreferenceSource();

    SGFlashStoreDouble(
        &sg_sensitivityBits,
        SGFlashPreferenceSensitivity()
    );

    SGFlashStoreDouble(
        &sg_intensityBits,
        SGFlashPreferenceIntensity()
    );

    atomic_store(&sg_flashSource, (int)source);
    atomic_store(&sg_flashEnabled, enabled);

    if (!enabled) {
        atomic_store(&sg_flashActive, false);
        atomic_fetch_add(&sg_pulseGeneration, 1);

        SGFlashTorchOff();
        SGFlashStopMicrophone();
        SGFlashStopWatchdog();
    } else {
        atomic_store(&sg_flashActive, UIApplication.sharedApplication.applicationState ==
            UIApplicationStateActive);

        SGFlashStartWatchdog();
        SGFlashWatchdogTick();
    }

    [[NSNotificationCenter defaultCenter]
        postNotificationName:SGFlashlightSyncDidChangeNotification
        object:nil];
}

void SGFlashlightSyncSettingsChanged(void) {
    SGFlashApplyPreferences();
}

void SGFlashlightSyncTestPulse(void) {
    if (!SGFlashPreferenceEnabled()) {
        SGFlashTorchOn();
        dispatch_after(
            dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC / 10),
            dispatch_get_main_queue(),
            ^{ SGFlashTorchOff(); }
        );
        return;
    }

    SGFlashPulse();
}

UIViewController *SGFlashlightSyncSettingsPage(void) {
    SGModRow *enabled = SGOptionRow(
        @"Flashlight Sync",
        @"Make your iPhone flashlight pulse with the music.",
        SGKeyFlashlightEnabled
    );

    enabled.changed = ^(BOOL on) {
        SGFlashlightSyncSettingsChanged();
    };

    SGModRow *source = SGChoiceRow(
        @"Audio Source",
        @"Choose where the beat detection comes from.",
        SGKeyFlashlightSource,
        @[
            @"Spotify",
            @"Microphone",
            @"Both"
        ],
        SGFlashSourceSpotify
    );

    source.chosen = ^(NSInteger index) {
        [[NSUserDefaults standardUserDefaults]
            setInteger:index
            forKey:SGKeyFlashlightSource];

        SGFlashlightSyncSettingsChanged();
    };

    SGModRow *sensitivity = SGSliderRow(
        @"Sensitivity",
        @"Higher sensitivity detects quieter beats.",
        1,
        100,
        1,
        ^double {
            return SGFlashPreferenceSensitivity();
        },
        ^(double value) {
            [[NSUserDefaults standardUserDefaults]
                setDouble:value
                forKey:SGKeyFlashlightSensitivity];

            SGFlashlightSyncSettingsChanged();
        },
        ^NSString *(double value) {
            return [NSString stringWithFormat:@"%.0f%%", value];
        }
    );

    SGModRow *intensity = SGSliderRow(
        @"Flash Brightness",
        @"Adjust how bright each flash appears.",
        5,
        100,
        1,
        ^double {
            return SGFlashPreferenceIntensity();
        },
        ^(double value) {
            [[NSUserDefaults standardUserDefaults]
                setDouble:value
                forKey:SGKeyFlashlightIntensity];

            SGFlashlightSyncSettingsChanged();
        },
        ^NSString *(double value) {
            return [NSString stringWithFormat:@"%.0f%%", value];
        }
    );

    SGModRow *status = SGStatRow(
        @"Current Status",
        ^NSString *{
            return SGFlashlightSyncStatus();
        }
    );

    SGModRow *test = SGActionRow(
        @"Test Flash",
        @"Send one flashlight pulse.",
        ^{
            SGFlashlightSyncTestPulse();
        }
    );

    NSArray *rows = @[
        enabled,
        source,
        sensitivity,
        intensity,
        status,
        test
    ];

    return [[SGModPage alloc]
        initWithTitle:@"Flashlight Sync"
        intro:@"Synchronize your flashlight with the beat of your music. Spotify audio is preferred when available. Both mode automatically falls back to the microphone."
        sections:@[
            SGNotedSection(
                @"CONTROLS",
                rows,
                @"Microphone mode requires microphone permission. Flashlight availability depends on your iPhone hardware."
            )
        ]
        footer:@"Taurus Flashlight Sync"];
}

static void SGFlashPause(void) {
    atomic_store(&sg_flashActive, false);

    atomic_fetch_add(&sg_pulseGeneration, 1);

    SGFlashTorchOff();
    SGFlashStopMicrophone();
}

static void SGFlashResume(void) {
    if (!SGFlashPreferenceEnabled()) return;

    atomic_store(&sg_flashActive, true);

    SGFlashStartWatchdog();
    SGFlashWatchdogTick();
}

%ctor {
    mach_timebase_info_data_t timebase = {0};
    mach_timebase_info(&timebase);

    if (timebase.numer) {
        sg_secondsPerTick =
            (double)timebase.numer /
            (double)timebase.denom / 1e9;
    }

    SGFlashStoreDouble(
        &sg_sensitivityBits,
        SGFlashPreferenceSensitivity()
    );

    SGFlashStoreDouble(
        &sg_intensityBits,
        SGFlashPreferenceIntensity()
    );

    static const SGAudioProcessor processor = {
        SGFlashPrepare,
        SGFlashRendered
    };

    if (!SGAudioPipelineRegister(
        SGAudioStageFlashlight,
        &processor
    )) {
        NSLog(@"[Taurus Flashlight] Spotify audio stage registration failed.");
    }

    NSNotificationCenter *center =
        NSNotificationCenter.defaultCenter;

    [center addObserverForName:UIApplicationDidBecomeActiveNotification
        object:nil
        queue:NSOperationQueue.mainQueue
        usingBlock:^(NSNotification *note) {
            SGFlashResume();
        }];

    [center addObserverForName:UIApplicationWillResignActiveNotification
        object:nil
        queue:NSOperationQueue.mainQueue
        usingBlock:^(NSNotification *note) {
            SGFlashPause();
        }];

    dispatch_async(dispatch_get_main_queue(), ^{
        SGFlashApplyPreferences();
    });
}