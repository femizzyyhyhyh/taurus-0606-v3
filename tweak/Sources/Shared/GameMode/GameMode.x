#import <AVFoundation/AVFoundation.h>
#import "Core/SGCore.h"
#import "GameMode.h"

// Game Mode only adjusts Spotify's own audio-session request. It cannot control
// another process or prevent iOS from granting a game exclusive audio focus.
static AVAudioSessionCategory sgGameModeCategory;
static AVAudioSessionMode sgGameModeMode;
static AVAudioSessionCategoryOptions sgGameModeOriginalOptions;
static BOOL sgGameModeHasOriginalOptions;
static BOOL sgGameModeApplying;

static AVAudioSessionCategoryOptions sgGameModeOptions(AVAudioSessionCategoryOptions options) {
    return SGGameModeEnabled() ? (options | AVAudioSessionCategoryOptionMixWithOthers) : options;
}

void SGGameModeSettingsChanged(void) {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ SGGameModeSettingsChanged(); });
        return;
    }
    if (!sgGameModeHasOriginalOptions) return;
    AVAudioSession *session = AVAudioSession.sharedInstance;
    sgGameModeApplying = YES;
    [session setCategory:sgGameModeCategory mode:sgGameModeMode
                 options:sgGameModeOptions(sgGameModeOriginalOptions) error:nil];
    sgGameModeApplying = NO;
}

%hook AVAudioSession
- (BOOL)setCategory:(AVAudioSessionCategory)category
               mode:(AVAudioSessionMode)mode
            options:(AVAudioSessionCategoryOptions)options
              error:(NSError **)outError {
    if (!sgGameModeApplying) {
        sgGameModeCategory = category;
        sgGameModeMode = mode;
        sgGameModeOriginalOptions = options;
        sgGameModeHasOriginalOptions = YES;
    }
    return %orig(category, mode, sgGameModeOptions(options), outError);
}

- (BOOL)setCategory:(AVAudioSessionCategory)category
        withOptions:(AVAudioSessionCategoryOptions)options
              error:(NSError **)outError {
    if (!sgGameModeApplying) {
        sgGameModeCategory = category;
        sgGameModeMode = self.mode;
        sgGameModeOriginalOptions = options;
        sgGameModeHasOriginalOptions = YES;
    }
    return %orig(category, sgGameModeOptions(options), outError);
}
%end

%ctor {
    %init;
    SGLog(@"game mode: audio mixing hook ready");
}
