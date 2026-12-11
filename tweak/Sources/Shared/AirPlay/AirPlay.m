#import <AVFoundation/AVFoundation.h>
#import "Core/SGCore.h"
#import "Settings/SGModPage.h"
#import "Settings/SGPageStyle.h"
#import "AirPlay.h"
#import "Shared/FlashlightSync/FlashlightSync.h"

NSNotificationName const SGAirPlayRouteDidChangeNotification = @"spotifyglass.airplay.routeDidChange";

BOOL SGAirPlayOutputActive(void) {
    for (AVAudioSessionPortDescription *output in AVAudioSession.sharedInstance.currentRoute.outputs) {
        if ([output.portType isEqualToString:AVAudioSessionPortAirPlay]) return YES;
    }
    return NO;
}

BOOL SGCarPlayOutputActive(void) {
    for (AVAudioSessionPortDescription *output in AVAudioSession.sharedInstance.currentRoute.outputs) {
        if ([output.portType isEqualToString:AVAudioSessionPortCarAudio]) return YES;
    }
    return NO;
}

UIViewController *SGCarPlaySettingsPage(void) {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if ([defaults objectForKey:SGKeyCarPlayLyricsEnabled] == nil) [defaults setBool:YES forKey:SGKeyCarPlayLyricsEnabled];

    SGModRow *lyrics = SGOptionRow(@"Lyrics in Live Activity",
        @"Keep Taurus lyrics available in the Live Activity while CarPlay is connected", SGKeyCarPlayLyricsEnabled);
    lyrics.changed = ^(BOOL on) {
        [[NSNotificationCenter defaultCenter] postNotificationName:SGAirPlayRouteDidChangeNotification object:nil];
    };

    SGModRow *route = SGStatRow(@"Connection", ^NSString *{
        return SGCarPlayOutputActive() ? @"CarPlay connected" : @"Not connected";
    });
    route.refreshOn = SGAirPlayRouteDidChangeNotification;

    SGModRow *native = SGStatRow(@"Playback controls", ^NSString *{
        return @"Spotify's native CarPlay controls";
    });

    return [[SGModPage alloc] initWithTitle:@"CarPlay Support"
        intro:@"Taurus detects the CarPlay audio route and keeps its playback integrations aware of the connection. Spotify supplies the CarPlay dashboard and its native playback controls."
        sections:@[SGSection(@"CarPlay behavior", @[lyrics]), SGSection(@"Connection", @[route, native])]
        footer:@"CarPlay dashboard access, browsing, and playback controls remain provided by Spotify and iOS. Taurus does not replace Apple's CarPlay interface."];
}

UIViewController *SGAirPlaySettingsPage(void) {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if ([defaults objectForKey:SGKeyAirPlayLyricsEnabled] == nil) [defaults setBool:YES forKey:SGKeyAirPlayLyricsEnabled];
    if ([defaults objectForKey:SGKeyAirPlayShowVideoSwitch] == nil) [defaults setBool:YES forKey:SGKeyAirPlayShowVideoSwitch];

    SGModRow *flashlight = SGOptionRow(@"Flashlight Sync on AirPlay",
        @"Allow the iPhone flashlight to pulse while audio is routed to AirPlay", SGKeyAirPlayFlashlightEnabled);
    flashlight.changed = ^(BOOL on) { SGFlashlightSyncSettingsChanged(); };

    SGModRow *lyrics = SGOptionRow(@"Lyrics in Live Activity",
        @"Keep the Live Activity lyrics view available while AirPlay is connected", SGKeyAirPlayLyricsEnabled);
    lyrics.changed = ^(BOOL on) {
        [[NSNotificationCenter defaultCenter] postNotificationName:SGAirPlayRouteDidChangeNotification object:nil];
    };

    SGModRow *video = SGOptionRow(@"Show music-video switch",
        @"Show Spotify's Switch to video control while AirPlay is connected", SGKeyAirPlayShowVideoSwitch);
    video.changed = ^(BOOL on) {
        [[NSNotificationCenter defaultCenter] postNotificationName:SGAirPlayRouteDidChangeNotification object:nil];
    };

    SGModRow *route = SGStatRow(@"Current output", ^NSString *{
        return SGAirPlayOutputActive() ? @"AirPlay connected" : @"iPhone / other audio output";
    });
    route.refreshOn = SGAirPlayRouteDidChangeNotification;

    return [[SGModPage alloc] initWithTitle:@"TV / AirPlay"
        intro:@"These controls apply when Spotify's audio route is an AirPlay output. They do not change another device's settings."
        sections:@[SGSection(@"AirPlay behavior", @[flashlight, lyrics, video]), SGSection(@"Connection", @[route])]
        footer:@"Lyrics are shown in Taurus's Live Activity/widget, not as a guaranteed tvOS overlay. Video availability and playback remain controlled by Spotify and the receiving device."];
}

__attribute__((constructor)) static void SGAirPlayInitialize(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter addObserverForName:AVAudioSessionRouteChangeNotification
            object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
                [[NSNotificationCenter defaultCenter] postNotificationName:SGAirPlayRouteDidChangeNotification object:nil];
                SGFlashlightSyncSettingsChanged();
            }];
    });
}
