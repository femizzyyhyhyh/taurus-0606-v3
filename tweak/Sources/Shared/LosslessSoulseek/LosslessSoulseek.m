#import "Shared/LosslessSoulseek/LosslessSoulseek.h"
#import "Shared/Lossless/SGLosslessStore.h"
#import "Shared/Lossless/SLSoulseek.h"
#import "Shared/Lossless/SLDownloadsPage.h"
#import "Shared/Lossless/SLSoulseekAccountPage.h"
#import "Shared/Player/PlayerState.h"
#import "Shared/Player/SGLastTrack.h"
#import "Core/SGCore.h"

NSString *const SGLosslessSoulseekDidUpdateNotification = @"com.spotifyglass.taurus.lossless.soulseek.didUpdate";

static NSString *const kSGPrefPreferFLAC = @"spotifyglass.lossless.preferFLAC";
static NSString *const kSGPrefPreferALAC = @"spotifyglass.lossless.preferALAC";
static NSString *const kSGPrefAutoSwap = @"spotifyglass.lossless.autoSwap";
static NSString *const kSGPrefMinBitDepth = @"spotifyglass.lossless.minBitDepth";

@implementation SGLosslessSoulseekTransfer
@end

@interface SGLosslessSoulseekManager ()
@property (nonatomic, strong, readwrite) NSArray<NSDictionary<NSString *, id> *> *localLosslessFiles;
@property (nonatomic, strong, readwrite) NSMutableArray<SGLosslessSoulseekTransfer *> *mutableTransfers;
@property (nonatomic, strong) NSMutableDictionary<NSString *, id> *activeOperations;
@end

@implementation SGLosslessSoulseekManager

+ (instancetype)sharedManager {
    static SGLosslessSoulseekManager *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[SGLosslessSoulseekManager alloc] init];
    });
    return shared;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        NSUserDefaults *defs = NSUserDefaults.standardUserDefaults;
        _preferFLAC = [defs objectForKey:kSGPrefPreferFLAC] ? [defs boolForKey:kSGPrefPreferFLAC] : YES;
        _preferALAC = [defs objectForKey:kSGPrefPreferALAC] ? [defs boolForKey:kSGPrefPreferALAC] : YES;
        _autoSwapWhenDownloaded = [defs objectForKey:kSGPrefAutoSwap] ? [defs boolForKey:kSGPrefAutoSwap] : YES;
        NSInteger savedDepth = [defs integerForKey:kSGPrefMinBitDepth];
        _minimumBitDepth = (savedDepth == 24) ? 24 : 16;

        _losslessFolderPath = [self losslessDirectoryPath];
        _mutableTransfers = [NSMutableArray array];
        _activeOperations = [NSMutableDictionary dictionary];
        _localLosslessFiles = @[];

        [self refreshLocalLosslessFiles];
    }
    return self;
}

- (void)setPreferFLAC:(BOOL)preferFLAC {
    _preferFLAC = preferFLAC;
    [NSUserDefaults.standardUserDefaults setBool:preferFLAC forKey:kSGPrefPreferFLAC];
    [self postUpdateNotification];
}

- (void)setPreferALAC:(BOOL)preferALAC {
    _preferALAC = preferALAC;
    [NSUserDefaults.standardUserDefaults setBool:preferALAC forKey:kSGPrefPreferALAC];
    [self postUpdateNotification];
}

- (void)setAutoSwapWhenDownloaded:(BOOL)autoSwapWhenDownloaded {
    _autoSwapWhenDownloaded = autoSwapWhenDownloaded;
    [NSUserDefaults.standardUserDefaults setBool:autoSwapWhenDownloaded forKey:kSGPrefAutoSwap];
    [self postUpdateNotification];
}

- (void)setMinimumBitDepth:(NSInteger)minimumBitDepth {
    _minimumBitDepth = (minimumBitDepth == 24) ? 24 : 16;
    [NSUserDefaults.standardUserDefaults setInteger:_minimumBitDepth forKey:kSGPrefMinBitDepth];
    [self postUpdateNotification];
}

- (void)postUpdateNotification {
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:SGLosslessSoulseekDidUpdateNotification object:self];
    });
}

- (NSArray<SGLosslessSoulseekTransfer *> *)transfers {
    return [self.mutableTransfers copy];
}

- (NSString *)losslessDirectoryPath {
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSString *dir = [docs stringByAppendingPathComponent:@"Lossless"];
    if (![NSFileManager.defaultManager fileExistsAtPath:dir]) {
        [NSFileManager.defaultManager createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    }
    return dir;
}

- (void)refreshLocalLosslessFiles {
    NSString *dir = [self losslessDirectoryPath];
    self.losslessFolderPath = dir;
    NSFileManager *fm = NSFileManager.defaultManager;
    NSError *err = nil;
    NSArray<NSString *> *items = [fm contentsOfDirectoryAtPath:dir error:&err];
    if (!items) {
        self.localLosslessFiles = @[];
        return;
    }

    NSSet<NSString *> *losslessExts = [NSSet setWithArray:@[@"flac", @"alac", @"m4a", @"wav", @"aiff"]];
    NSMutableArray<NSDictionary<NSString *, id> *> *found = [NSMutableArray array];

    for (NSString *name in items) {
        if ([name hasPrefix:@"."]) continue;
        NSString *ext = name.pathExtension.lowercaseString;
        if (![losslessExts containsObject:ext]) continue;

        NSString *fullPath = [dir stringByAppendingPathComponent:name];
        NSDictionary *attrs = [fm attributesOfItemAtPath:fullPath error:nil];
        unsigned long long bytes = [attrs fileSize];
        NSString *sizeStr = bytes >= 1000000000
            ? [NSString stringWithFormat:@"%.2f GB", bytes / 1e9]
            : [NSString stringWithFormat:@"%.1f MB", bytes / 1e6];

        NSDictionary *storedMeta = nil;
        if ([SGLosslessStoreInfo(name) isKindOfClass:NSDictionary.class]) {
            storedMeta = SGLosslessStoreInfo(name);
        }

        NSString *displayTitle = storedMeta[@"title"] ?: name.stringByDeletingPathExtension;
        NSString *artist = storedMeta[@"artist"] ?: @"Local Lossless";

        [found addObject:@{
            @"fileName": name,
            @"path": fullPath,
            @"title": displayTitle,
            @"artist": artist,
            @"ext": ext.uppercaseString,
            @"sizeText": sizeStr,
            @"bytes": @(bytes)
        }];
    }

    [found sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [a[@"fileName"] localizedCaseInsensitiveCompare:b[@"fileName"]];
    }];

    self.localLosslessFiles = [found copy];
    [self postUpdateNotification];
}

- (NSString *)menuSummaryText {
    NSInteger activeCount = 0;
    for (SGLosslessSoulseekTransfer *t in self.mutableTransfers) {
        if (!t.completed && !t.failed) activeCount++;
    }
    if (activeCount > 0) {
        return [NSString stringWithFormat:@"%ld active", (long)activeCount];
    }
    NSInteger count = (NSInteger)self.localLosslessFiles.count;
    if (count > 0) {
        return [NSString stringWithFormat:@"%ld files", (long)count];
    }
    return @"Search Soulseek";
}

- (void)startDownloadForTitle:(NSString *)title
                       artist:(NSString *)artist
                        album:(NSString *)album
                          uri:(NSString *)uri
                     duration:(NSTimeInterval)duration
                     coverImg:(UIImage *)coverImg {
    NSString *cleanTitle = title.length > 0 ? title : @"Untitled Track";
    NSString *cleanArtist = artist.length > 0 ? artist : @"";
    NSString *transferID = NSUUID.UUID.UUIDString;

    SGLosslessSoulseekTransfer *xfer = [SGLosslessSoulseekTransfer new];
    xfer.identifier = transferID;
    xfer.title = cleanTitle;
    xfer.artist = cleanArtist;
    xfer.album = album;
    xfer.uri = uri;
    xfer.duration = duration;
    xfer.format = @"Lossless";
    xfer.bitrateOrRate = (self.minimumBitDepth == 24) ? @"24-bit Lossless" : @"16-bit Lossless";
    xfer.peerUser = @"Soulseek";
    xfer.statusText = @"Connecting to Soulseek...";
    xfer.progress = 0.02;

    [self.mutableTransfers insertObject:xfer atIndex:0];
    [self postUpdateNotification];

    __weak typeof(self) weakSelf = self;
    __weak SGLosslessSoulseekTransfer *weakXfer = xfer;

    id op = SLDownloadLossless(cleanTitle, cleanArtist, duration,
        ^(SLDownloadPhase phase, double fraction, NSString *source) {
            __strong typeof(weakSelf) strongSelf = weakSelf;
            __strong SGLosslessSoulseekTransfer *t = weakXfer;
            if (!strongSelf || !t) return;
            t.progress = MAX(0.0, MIN(1.0, fraction));
            if (source.length > 0) {
                t.peerUser = source;
                NSString *actualFormat = [[source componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceCharacterSet] firstObject];
                if ([actualFormat isEqualToString:@"FLAC"] || [actualFormat isEqualToString:@"M4A"]) t.format = actualFormat;
            }
            switch (phase) {
                case SLProgressSearching:
                    t.statusText = @"Searching Soulseek peers...";
                    break;
                case SLProgressQueued:
                    t.statusText = @"Queued on Soulseek peer...";
                    break;
                case SLProgressTransferring:
                    t.statusText = [NSString stringWithFormat:@"Downloading (%d%%)", (int)llround(t.progress * 100.0)];
                    break;
                default:
                    t.statusText = @"Working...";
                    break;
            }
            [strongSelf postUpdateNotification];
        },
        ^(NSURL *path, NSString *error) {
            __strong typeof(weakSelf) strongSelf = weakSelf;
            __strong SGLosslessSoulseekTransfer *t = weakXfer;
            if (!strongSelf) return;
            [strongSelf.activeOperations removeObjectForKey:transferID];
            if (!t) return;

            if (!path && !error) {
                [strongSelf.mutableTransfers removeObject:t];
                [strongSelf postUpdateNotification];
                return;
            }

            if (!path) {
                t.failed = YES;
                t.completed = NO;
                t.progress = 0.0;
                t.errorMessage = error.length > 0 ? error : @"Download failed";
                t.statusText = t.errorMessage;
                [strongSelf postUpdateNotification];
                return;
            }

            NSString *fileName = path.lastPathComponent;
            NSString *coverName = nil;
            NSData *jpeg = coverImg ? UIImageJPEGRepresentation(coverImg, 0.9) : nil;
            if (jpeg.length > 0 && fileName.length > 0) {
                coverName = [fileName stringByAppendingPathExtension:@"jpg"];
                NSString *coverPath = [SGLosslessCoversDirectory() stringByAppendingPathComponent:coverName];
                [jpeg writeToFile:coverPath atomically:YES];
            }

            NSMutableDictionary *info = [NSMutableDictionary dictionary];
            info[@"title"] = cleanTitle;
            if (cleanArtist.length > 0) info[@"artist"] = cleanArtist;
            if (album.length > 0) info[@"album"] = album;
            if (uri.length > 0) info[@"uri"] = uri;
            if (duration > 0) info[@"duration"] = @(duration);
            if (coverName.length > 0) info[@"cover"] = coverName;
            SGLosslessStoreSetInfo(fileName, info);

            if (strongSelf.autoSwapWhenDownloaded && [uri hasPrefix:@"spotify:track:"]) {
                SGLosslessStoreRemember(uri, path.path);
            }

            t.completed = YES;
            t.failed = NO;
            t.progress = 1.0;
            t.savedPath = path.path;
            t.statusText = strongSelf.autoSwapWhenDownloaded ? @"Downloaded & linked to track" : @"Downloaded to Lossless";

            [strongSelf refreshLocalLosslessFiles];
        });

    if (op) {
        self.activeOperations[transferID] = op;
    }
}

- (void)cancelTransferWithID:(NSString *)identifier {
    if (!identifier.length) return;
    id op = self.activeOperations[identifier];
    if (op && [op respondsToSelector:@selector(cancel)]) {
        [op performSelector:@selector(cancel)];
    }
    [self.activeOperations removeObjectForKey:identifier];

    SGLosslessSoulseekTransfer *target = nil;
    for (SGLosslessSoulseekTransfer *t in self.mutableTransfers) {
        if ([t.identifier isEqualToString:identifier]) {
            target = t;
            break;
        }
    }
    if (target) {
        [self.mutableTransfers removeObject:target];
        [self postUpdateNotification];
    }
}

- (void)clearFinishedTransfers {
    NSMutableArray<SGLosslessSoulseekTransfer *> *keep = [NSMutableArray array];
    for (SGLosslessSoulseekTransfer *t in self.mutableTransfers) {
        if (!t.completed && !t.failed) {
            [keep addObject:t];
        }
    }
    self.mutableTransfers = keep;
    [self postUpdateNotification];
}

- (void)openSavedDownloadsPage {
    SLOpenDownloads();
}

- (void)openSoulseekAccountPage {
    SLOpenSoulseekAccount();
}

@end