
#import <UIKit/UIKit.h>
#import "Shared/Haptics/SGMusicAnalyzer.h"

#define SGKeyFlashlightEnabled \
    @"spotifyglass.flashlight.enabled"

#define SGKeyFlashlightSource \
    @"spotifyglass.flashlight.source"

#define SGKeyFlashlightSensitivity \
    @"spotifyglass.flashlight.sensitivity"

#define SGKeyFlashlightIntensity \
    @"spotifyglass.flashlight.intensity"

extern NSNotificationName const SGFlashlightSyncDidChangeNotification;

UIViewController *SGFlashlightSyncSettingsPage(void);

NSString *SGFlashlightSyncSummary(void);

NSString *SGFlashlightSyncStatus(void);

BOOL SGFlashlightSyncSpotifyEnabled(void);

void SGFlashlightSyncSettingsChanged(void);

void SGFlashlightSyncTestPulse(void);
