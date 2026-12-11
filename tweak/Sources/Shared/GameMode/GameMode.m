#import "Core/SGCore.h"
#import "Settings/SGModPage.h"
#import "Settings/SGPageStyle.h"
#import "GameMode.h"

NSNotificationName const SGGameModeDidChangeNotification = @"spotifyglass.gamemode.didChange";

BOOL SGGameModeEnabled(void) {
    return SGFlag(SGKeyGameMode, NO);
}

NSString *SGGameModeSummary(void) {
    return SGGameModeEnabled() ? @"Audio mixing enabled" : @"Off";
}

UIViewController *SGGameModeSettingsPage(void) {
    SGModRow *enabled = SGOptionRow(@"Game Mode", @"Allow Spotify audio to mix with other apps when iOS permits it", SGKeyGameMode);
    enabled.changed = ^(BOOL on) {
        SGGameModeSettingsChanged();
        [[NSNotificationCenter defaultCenter] postNotificationName:SGGameModeDidChangeNotification object:nil];
    };
    SGModRow *status = SGStatRow(@"Audio policy", ^NSString *{
        return SGGameModeEnabled()
            ? @"Taurus requests Mix With Others. Games can still interrupt or silence Spotify; iOS does not allow Taurus to override another app's audio policy."
            : @"Spotify uses its normal audio-session settings.";
    });
    status.refreshOn = SGGameModeDidChangeNotification;
    return [[SGModPage alloc] initWithTitle:@"Game Mode"
        intro:@"Game Mode asks Spotify's audio session to mix with other apps instead of automatically ducking them. It cannot force playback over a game that takes exclusive audio control."
        sections:@[SGSection(nil, @[enabled]), SGSection(@"What it changes", @[status])]
        footer:@"Some games and iOS audio routes still stop background music. If a game interrupts playback, resume Spotify from Control Center or the app. This setting does not bypass iOS restrictions."];
}
