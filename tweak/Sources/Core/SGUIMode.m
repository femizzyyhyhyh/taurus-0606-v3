#import "SGUIMode.h"
#import "SGLog.h"
#import "SGPrefs.h"

BOOL SGRedesignAvailable(void) {
    if (@available(iOS 26.0, *)) return YES;
    return NO;
}

BOOL SGRedesignedUI(void) {
    static BOOL on;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        on = SGRedesignedUIStored();
        SGLog(@"ui: %@%@", on ? @"redesigned" : @"native", SGRedesignAvailable() ? @"" : @" (the redesign needs iOS 26)");
    });
    return on;
}

BOOL SGNativeUI(void) {
    return !SGRedesignedUI();
}

SGAppearanceMode SGAppearanceModeStored(void) {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if ([defaults objectForKey:SGKeyAppearanceMode]) {
        NSInteger mode = [defaults integerForKey:SGKeyAppearanceMode];
        if (mode < SGAppearanceModeClassic || mode > SGAppearanceModeMP3) mode = SGAppearanceModeClassic;
        if (mode == SGAppearanceModeMP3) mode = SGAppearanceModeAppleMusic;
        return SGRedesignAvailable() ? (SGAppearanceMode)mode : SGAppearanceModeClassic;
    }
    return SGRedesignAvailable() && SGFlag(SGKeyRedesign, YES) ? SGAppearanceModeAppleMusic : SGAppearanceModeClassic;
}

BOOL SGRedesignedUIStored(void) { return SGAppearanceModeStored() != SGAppearanceModeClassic && SGRedesignAvailable(); }
