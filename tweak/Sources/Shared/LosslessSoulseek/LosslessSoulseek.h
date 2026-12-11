#import <UIKit/UIKit.h>

FOUNDATION_EXPORT NSString *const SGLosslessSoulseekDidUpdateNotification;

typedef NS_ENUM(NSInteger, SGLosslessSoulseekTab) {
    SGLosslessSoulseekTabSearch = 0,
    SGLosslessSoulseekTabRules = 1,
    SGLosslessSoulseekTabTransfers = 2
};

@interface SGLosslessSoulseekTransfer : NSObject
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *artist;
@property (nonatomic, copy) NSString *album;
@property (nonatomic, copy) NSString *uri;
@property (nonatomic, assign) NSTimeInterval duration;
@property (nonatomic, copy) NSString *format;
@property (nonatomic, copy) NSString *bitrateOrRate;
@property (nonatomic, copy) NSString *peerUser;
@property (nonatomic, copy) NSString *statusText;
@property (nonatomic, copy) NSString *savedPath;
@property (nonatomic, copy) NSString *errorMessage;
@property (nonatomic, assign) double progress;
@property (nonatomic, assign) BOOL completed;
@property (nonatomic, assign) BOOL failed;
@end

@interface SGLosslessSoulseekManager : NSObject

@property (nonatomic, assign) BOOL preferFLAC;
@property (nonatomic, assign) BOOL preferALAC;
@property (nonatomic, assign) BOOL autoSwapWhenDownloaded;
@property (nonatomic, assign) NSInteger minimumBitDepth;
@property (nonatomic, copy) NSString *losslessFolderPath;
@property (nonatomic, strong, readonly) NSArray<NSDictionary<NSString *, id> *> *localLosslessFiles;
@property (nonatomic, strong, readonly) NSArray<SGLosslessSoulseekTransfer *> *transfers;

+ (instancetype)sharedManager;
- (NSString *)menuSummaryText;
- (NSString *)losslessDirectoryPath;
- (void)refreshLocalLosslessFiles;
- (void)startDownloadForTitle:(NSString *)title
                       artist:(NSString *)artist
                        album:(NSString *)album
                          uri:(NSString *)uri
                     duration:(NSTimeInterval)duration
                     coverImg:(UIImage *)coverImg;
- (void)cancelTransferWithID:(NSString *)identifier;
- (void)clearFinishedTransfers;
- (void)openSavedDownloadsPage;
- (void)openSoulseekAccountPage;

@end

FOUNDATION_EXPORT UIViewController *SGLosslessSoulseekPage(void);