#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

#define SGKeyPlaylistAnimatedCover @"spotifyglass.playlist.animatedCover"
extern NSNotificationName const SGPlaylistMotionDidChangeNotification;
BOOL SGPlaylistMotionEnabled(void);
UIViewController *SGPlaylistMotionSettingsPage(void);
