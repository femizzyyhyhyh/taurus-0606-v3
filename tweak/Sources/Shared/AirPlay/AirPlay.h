#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

#define SGKeyAirPlayFlashlightEnabled @"spotifyglass.airplay.flashlight"
#define SGKeyAirPlayLyricsEnabled @"spotifyglass.airplay.lyrics"
#define SGKeyAirPlayShowVideoSwitch @"spotifyglass.airplay.videoSwitch"
#define SGKeyCarPlayLyricsEnabled @"spotifyglass.carplay.lyrics"
extern NSNotificationName const SGAirPlayRouteDidChangeNotification;
BOOL SGAirPlayOutputActive(void);
BOOL SGCarPlayOutputActive(void);
UIViewController *SGAirPlaySettingsPage(void);
UIViewController *SGCarPlaySettingsPage(void);
