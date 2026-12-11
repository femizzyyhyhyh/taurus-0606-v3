#import <Foundation/Foundation.h>

#define SGKeyRedesign @"spotifyglass.redesign"
#define SGKeyAppearanceMode @"spotifyglass.appearance.mode"
typedef NS_ENUM(NSInteger, SGAppearanceMode) { SGAppearanceModeClassic = 0, SGAppearanceModeAppleMusic = 1, SGAppearanceModeMP3 = 2 };
SGAppearanceMode SGAppearanceModeStored(void);

BOOL SGRedesignAvailable(void);

BOOL SGRedesignedUI(void);
BOOL SGNativeUI(void);
BOOL SGRedesignedUIStored(void);
