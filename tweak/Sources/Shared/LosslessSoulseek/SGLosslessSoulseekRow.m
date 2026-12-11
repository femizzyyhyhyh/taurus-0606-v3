#import "SGLosslessSoulseekRow.h"
#import "Core/SGCore.h"
#import "Settings/SGModPage.h"
#import "Settings/SGPageStyle.h"

@class SGLosslessSoulseekManager;
@interface SGLosslessSoulseekManager : NSObject
+ (instancetype)sharedManager;
- (NSString *)menuSummaryText;
@end

extern UIViewController *SGLosslessSoulseekPage(void);

static NSString *SGLosslessSoulseekSummaryText(void) {
    Class mgrCls = NSClassFromString(@"SGLosslessSoulseekManager");
    if (mgrCls && [mgrCls respondsToSelector:@selector(sharedManager)]) {
        id mgr = [mgrCls performSelector:@selector(sharedManager)];
        if ([mgr respondsToSelector:@selector(menuSummaryText)]) {
            NSString *txt = [mgr performSelector:@selector(menuSummaryText)];
            if (txt.length > 0) return txt;
        }
    }
    return @"FLAC";
}

SGModRow *SGLosslessSoulseekSettingsRow(void) {
    SGModRow *row = SGPageRow(@"Lossless & Soulseek", ^UIViewController *{
        return SGLosslessSoulseekPage();
    });
    row.value = ^NSString *{
        return SGLosslessSoulseekSummaryText();
    };
    return SGWithSymbol(row, @"waveform.path.ecg");
}