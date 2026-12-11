
#import "Core/SGCore.h"
#import "Native/Appearance/Repaint.h"
#import "NowPlaying.h"
#import "Native/Appearance/Appearance.h"
#import "Shared/LocalFiles/LocalFiles.h"
#import "Shared/Player/PlayerState.h"

static const CGFloat kButtonMin = 36, kButtonMax = 48;
static const CGFloat kArtRadius = 12;

static BOOL backdropOn(void) {
    return SGFlag(SGKeyPlayerBackdrop, NO);
}

#pragma mark - Native player metadata refresh

static __weak UIViewController *sg_nativeInfoUnit;
static NSString *sg_lastNativeDiagnostic;
static BOOL sg_refreshingNativePlayerInfo = NO;

static UILabel *nativeLabelWithIdentifier(UIView *view, NSString *identifier) {
    if (!view || !identifier.length) return nil;

    if ([view isKindOfClass:UILabel.class] &&
        [view.accessibilityIdentifier isEqualToString:identifier]) {
        return (UILabel *)view;
    }

    for (UIView *child in view.subviews) {
        UILabel *found = nativeLabelWithIdentifier(child, identifier);
        if (found) return found;
    }

    return nil;
}

static UILabel *nativeLabelMatchingText(UIView *view,
                                        NSArray<NSString *> *candidates,
                                        UILabel *excluding) {
    if (!view || !candidates.count) return nil;

    if ([view isKindOfClass:UILabel.class] && view != excluding) {
        UILabel *label = (UILabel *)view;
        NSString *text = label.text ?: @"";
        NSString *accessibility = label.accessibilityLabel ?: @"";

        for (NSString *candidate in candidates) {
            if (!candidate.length) continue;
            if ([text isEqualToString:candidate] ||
                [accessibility isEqualToString:candidate]) {
                return label;
            }
        }
    }

    for (UIView *child in view.subviews) {
        UILabel *found = nativeLabelMatchingText(child, candidates, excluding);
        if (found) return found;
    }

    return nil;
}

static void dumpNativePlayerLabels(UIView *view,
                                   NSString *parentPath,
                                   NSMutableString *output) {
    if (!view) return;

    NSString *className = NSStringFromClass(view.class);
    NSString *path = [parentPath stringByAppendingFormat:@"/%@", className];

    if ([view isKindOfClass:UILabel.class]) {
        UILabel *label = (UILabel *)view;
        [output appendFormat:
            @"\nLABEL path=%@ id=%@ text=%@ accessibilityLabel=%@ frame=%@",
            path,
            label.accessibilityIdentifier.length ? label.accessibilityIdentifier : @"(none)",
            label.text ?: @"(nil)",
            label.accessibilityLabel ?: @"(nil)",
            NSStringFromCGRect(label.frame)];
    }

    for (UIView *child in view.subviews) {
        dumpNativePlayerLabels(child, path, output);
    }
}

static void refreshNativePlayerInfo(void) {
    // viewDidLayoutSubviews can be entered again while Spotify is laying out
    // labels. Never recurse into the same refresh pass.
    if (sg_refreshingNativePlayerInfo) return;
    UIViewController *unit = sg_nativeInfoUnit;
    UIView *host = unit.viewIfLoaded;
    if (!host) return;

    SPTPlayerState *state = SGPlayerState();
    SPTPlayerTrack *track = state.track;
    if (!track) return;

    sg_refreshingNativePlayerInfo = YES;

    NSDictionary *metadata =
        [track.metadata isKindOfClass:NSDictionary.class]
            ? track.metadata : nil;

    NSString *albumURI =
        [metadata[@"album_uri"] isKindOfClass:NSString.class]
            ? metadata[@"album_uri"] : nil;

    NSString *uri = SGURIString(track.URI) ?: @"(no URI)";
    NSDictionary *edit = SGTrackEditFor(uri, albumURI);
    NSDictionary *originalMetadata = SGTrackOriginalMetadata(track);
    if (![originalMetadata isKindOfClass:NSDictionary.class]) {
        originalMetadata = metadata;
    }

    NSString *originalTitle =
        [originalMetadata[@"title"] isKindOfClass:NSString.class]
            ? originalMetadata[@"title"] : track.trackTitle;
    NSString *originalArtist =
        [originalMetadata[@"artist_name"] isKindOfClass:NSString.class]
            ? originalMetadata[@"artist_name"] : track.artistName;

    NSString *titleText =
        [edit[@"title"] isKindOfClass:NSString.class] &&
        [edit[@"title"] length]
            ? edit[@"title"] : track.trackTitle;

    NSString *artistText =
        [edit[@"artist"] isKindOfClass:NSString.class] &&
        [edit[@"artist"] length]
            ? edit[@"artist"] : track.artistName;

    // Log again only when the label hierarchy or its displayed text changes.
    // This catches labels that Spotify creates after the first layout pass.
    NSMutableString *dump = [NSMutableString stringWithFormat:
        @"NATIVE PLAYER INFO DIAGNOSTIC\n"
         "Track URI: %@\n"
         "Original/current track title: %@\n"
         "Original/current artist: %@\n"
         "Saved edit title: %@\n"
         "Saved edit artist: %@\n"
         "Information unit class: %@\n"
         "Host class: %@",
        uri,
        track.trackTitle ?: @"(nil)",
        track.artistName ?: @"(nil)",
        edit[@"title"] ?: @"(none)",
        edit[@"artist"] ?: @"(none)",
        NSStringFromClass(unit.class),
        NSStringFromClass(host.class)];

    dumpNativePlayerLabels(host, @"", dump);

    UILabel *title = nativeLabelWithIdentifier(
        host, @"now-playing-title-label"
    );
    if (!title) {
        title = nativeLabelMatchingText(
            host, @[originalTitle ?: @"", titleText ?: @""], nil
        );
    }

    UILabel *artist = nativeLabelWithIdentifier(
        host, @"now-playing-subtitle-label"
    );
    if (!artist) {
        artist = nativeLabelMatchingText(
            host, @[originalArtist ?: @"", artistText ?: @""], title
        );
    }

    [dump appendFormat:
        @"\nMatched title label: %@ text=%@ id=%@"
         "\nMatched artist label: %@ text=%@ id=%@",
        title ? NSStringFromClass(title.class) : @"(not found)",
        title.text ?: @"(nil)",
        title.accessibilityIdentifier ?: @"(none)",
        artist ? NSStringFromClass(artist.class) : @"(not found)",
        artist.text ?: @"(nil)",
        artist.accessibilityIdentifier ?: @"(none)"];

    if (![dump isEqualToString:sg_lastNativeDiagnostic]) {
        sg_lastNativeDiagnostic = [dump copy];
        SGLogLong(@"NATIVE_PLAYER_INFO", dump);
    }

    if (title && titleText.length &&
        ![title.text isEqualToString:titleText]) {
        title.text = titleText;
        [title setNeedsLayout];
    }

    if (artist && artistText.length &&
        ![artist.text isEqualToString:artistText]) {
        artist.text = artistText;
        [artist setNeedsLayout];
    }

    // Do not force layout from inside viewDidLayoutSubviews: that can
    // recursively re-enter this hook and crash Classic Spotify.
    sg_refreshingNativePlayerInfo = NO;
}

static void scheduleNativePlayerInfoRefresh(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        refreshNativePlayerInfo();
    });

    dispatch_after(
        dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)),
        dispatch_get_main_queue(), ^{
            refreshNativePlayerInfo();
        }
    );

    dispatch_after(
        dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.75 * NSEC_PER_SEC)),
        dispatch_get_main_queue(), ^{
            refreshNativePlayerInfo();
        }
    );
}

#pragma mark - glass behind the header buttons

static void glassBehindRoundButtons(UIViewController *unit) {
    UIView *host = unit.viewIfLoaded;
    if (!host) return;

    if (!SGFlag(SGKeyPlayer, NO)) {
        SGHideGlassFrom(host, 0);
        return;
    }

    UIStackView *row = SGRowIn(host);
    if (!row) return;

    [row layoutIfNeeded];

    NSUInteger index = 0;

    for (UIView *child in row.arrangedSubviews) {
        CGRect f = SGFrameIn(child, host);

        if (child.hidden || child.alpha == 0 ||
            f.size.width < 20 || f.size.height < 20) continue;

        if (f.size.width > f.size.height * 1.4) continue;

        CGFloat side = MAX(
            kButtonMin,
            MIN(MAX(f.size.width, f.size.height), kButtonMax)
        );

        UIVisualEffectView *glass = SGGlassAt(host, index++);

        if (glass.overrideUserInterfaceStyle != UIUserInterfaceStyleDark) {
            glass.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
        }

        glass.frame = CGRectMake(
            CGRectGetMidX(f) - side / 2,
            CGRectGetMidY(f) - side / 2,
            side,
            side
        );

        SGShapeGlass(glass, side / 2, YES);
    }

    SGHideGlassFrom(host, index);
}

%hook _TtC20NowPlaying_ModesImpl18HeaderElementsUnit

- (void)viewDidLayoutSubviews {
    %orig;
    glassBehindRoundButtons((UIViewController *)self);
}

%end

#pragma mark - native player information elements

%hook _TtC20NowPlaying_ModesImpl23InformationElementsUnit

- (void)viewDidLayoutSubviews {
    %orig;

    sg_nativeInfoUnit = (UIViewController *)self;
    refreshNativePlayerInfo();
}

%end

#pragma mark - the cover behind the player

static char kBackdropKey;

static UIImage *sg_cover;
static UIImage *sg_coverSmall;
static __weak UIImageView *sg_coverView;

static void applyCoverToView(UIImageView *view, BOOL animated) {
    if (!view || !sg_coverSmall) return;

    if (view.image == sg_coverSmall &&
        view.alpha >= 0.99 && !view.hidden) return;

    view.hidden = NO;
    view.alpha = 1.0;

    if (!animated) {
        view.image = sg_coverSmall;
        return;
    }

    [UIView transitionWithView:view
                      duration:0.3
                       options:UIViewAnimationOptionTransitionCrossDissolve
                    animations:^{
        view.image = sg_coverSmall;
    } completion:nil];
}

static void showCover(UIImage *cover) {
    UIImageView *view = sg_coverView;

    if (!cover) {
        if (view && sg_coverSmall) applyCoverToView(view, NO);
        return;
    }

    if (cover == sg_cover && sg_coverSmall) {
        if (view) applyCoverToView(view, NO);
        return;
    }

    sg_cover = cover;

    UIImage *sampled = SGBackdropSample(cover);
    if (sampled) sg_coverSmall = sampled;

    if (view) applyCoverToView(view, YES);
}

static UIImage *coverInFront(UIScrollView *list) {
    if (!list || list.bounds.size.width <= 0) return nil;

    CGFloat middle =
        list.contentOffset.x + list.bounds.size.width / 2;

    __block UIImage *cover = nil;
    __block CGFloat widest = 200;

    for (UIView *cell in list.subviews) {
        if (cell.hidden || cell.alpha < 0.01) continue;

        if (middle < CGRectGetMinX(cell.frame) ||
            middle > CGRectGetMaxX(cell.frame)) continue;

        SGForEachView(cell, ^(UIView *view) {
            UIImageView *image = (UIImageView *)view;

            if (![view isKindOfClass:UIImageView.class] ||
                !image.image ||
                image.bounds.size.width <= widest) return;

            widest = image.bounds.size.width;
            cover = image.image;
        });
    }

    return cover;
}

static UIView *backdropIn(UIView *plane) {
    UIView *backdrop =
        objc_getAssociatedObject(plane, &kBackdropKey);

    if (backdrop) {
        backdrop.frame = plane.bounds;

        UIImageView *existingCover = SGBackdropImageView(backdrop);

        if (existingCover) {
            sg_coverView = existingCover;

            if (sg_coverSmall) {
                applyCoverToView(existingCover, NO);
            }
        }

        return backdrop;
    }

    backdrop = SGBackdropMake(
        plane.bounds,
        SGFlag(SGKeyAmoled, NO) ? 1 : 0.94
    );

    UIImageView *cover = SGBackdropImageView(backdrop);
    cover.image = sg_coverSmall;
    cover.hidden = NO;
    cover.alpha = 1.0;

    sg_coverView = cover;

    objc_setAssociatedObject(
        plane,
        &kBackdropKey,
        backdrop,
        OBJC_ASSOCIATION_RETAIN_NONATOMIC
    );

    return backdrop;
}

%hook _TtC21NowPlaying_ScrollImpl27NPVBackgroundViewController

- (void)viewDidLayoutSubviews {
    %orig;

    if (!backdropOn()) return;

    UIView *plane = ((UIViewController *)self).viewIfLoaded;

    if (!plane || plane.bounds.size.height < 200) return;

    sg_npvBackdropRoot = plane;

    UIView *backdrop = backdropIn(plane);

    for (UIView *sub in plane.subviews) {
        if (sub != backdrop) SGStripBackgrounds(sub);
    }

    plane.layer.backgroundColor = NULL;

    backdrop.hidden = NO;
    backdrop.alpha = 1.0;

    if (backdrop.superview != plane) {
        [plane insertSubview:backdrop atIndex:0];
    }

    if (sg_coverView && sg_coverSmall) {
        applyCoverToView(sg_coverView, NO);
    }
}

%end

%hook _TtC35NowPlaying_ContentLayerPlatformImpl24AccessibleCollectionView

- (void)layoutSubviews {
    %orig;

    if (backdropOn()) {
        showCover(coverInFront((UIScrollView *)self));
    }
}

%end

#pragma mark - what the cover behind it changes around the player

%hook _TtC35CreativeWorkCommons_CoverArtTiltKit16CoverArtTiltView

- (void)layoutSubviews {
    %orig;

    if (!backdropOn()) return;

    UIView *tilt = (UIView *)self;
    CGSize size = tilt.bounds.size;

    if (size.width < 200) return;

    SGForEachView(tilt, ^(UIView *view) {
        if (view == tilt || !CGSizeEqualToSize(view.bounds.size, size)) return;

        view.hidden = NO;
        view.alpha = 1.0;
        view.layer.cornerRadius = kArtRadius;
        view.layer.cornerCurve = kCACornerCurveContinuous;
        view.clipsToBounds = YES;
    });

    tilt.hidden = NO;
    tilt.alpha = 1.0;

    tilt.layer.shadowColor = UIColor.blackColor.CGColor;
    tilt.layer.shadowOpacity = 0.45;
    tilt.layer.shadowRadius = 32;
    tilt.layer.shadowOffset = CGSizeMake(0, 12);

    tilt.layer.shadowPath =
        [UIBezierPath bezierPathWithRoundedRect:tilt.bounds
                                  cornerRadius:kArtRadius].CGPath;
}

%end

%hook _TtC22Lyrics_NPVContainerKit19LyricsContainerView

- (void)layoutSubviews {
    %orig;

    if (backdropOn()) {
        ((UIView *)self).alpha = 0.72;
    }
}

%end

static UIFont *timeFont(void) {
    static UIFont *font;
    static dispatch_once_t once;

    dispatch_once(&once, ^{
        font = [UIFont monospacedDigitSystemFontOfSize:11
                                                weight:UIFontWeightRegular];
    });

    return font;
}

%hook _TtC20NowPlaying_ModesImpl19DurationElementUnit

- (void)viewDidLayoutSubviews {
    %orig;

    UIView *host = backdropOn()
        ? ((UIViewController *)self).viewIfLoaded
        : nil;

    if (!host) return;

    SGForEachView(host, ^(UIView *view) {
        UILabel *label = (UILabel *)view;

        if (![view isKindOfClass:UILabel.class] ||
            label.font.pointSize > 11 ||
            label.font == timeFont()) return;

        label.font = timeFont();
    });
}

%end

#pragma mark - initialization

%ctor {
    if (!SGNativeUI()) return;

    %init;

    [NSNotificationCenter.defaultCenter
        addObserverForName:SGLocalFileEditsDidChangeNotification
                    object:nil
                     queue:NSOperationQueue.mainQueue
                usingBlock:^(NSNotification *note) {

        SPTPlayerState *state = SGPlayerState();
        NSString *currentURI = SGURIString(state.track.URI);

        NSString *editedURI =
            [note.object isKindOfClass:NSString.class]
                ? (NSString *)note.object : nil;

        NSString *currentAlbum =
            [state.track.metadata[@"album_uri"] isKindOfClass:NSString.class]
                ? state.track.metadata[@"album_uri"] : nil;

        NSString *editedAlbum =
            [note.userInfo[@"albumURI"] isKindOfClass:NSString.class]
                ? note.userInfo[@"albumURI"] : nil;

        BOOL sameTrack =
            editedURI.length && [editedURI isEqualToString:currentURI];

        BOOL sameAlbum =
            editedAlbum.length && [editedAlbum isEqualToString:currentAlbum];

        if (!sameTrack && !sameAlbum) return;

        scheduleNativePlayerInfoRefresh();
    }];

    SGRequireClasses(@[
        @"_TtC20NowPlaying_ModesImpl18HeaderElementsUnit",
        @"_TtC20NowPlaying_ModesImpl23InformationElementsUnit",
        @"_TtC21NowPlaying_ScrollImpl27NPVBackgroundViewController",
        @"_TtC35NowPlaying_ContentLayerPlatformImpl24AccessibleCollectionView",
        @"_TtC35CreativeWorkCommons_CoverArtTiltKit16CoverArtTiltView",
        @"_TtC22Lyrics_NPVContainerKit19LyricsContainerView",
        @"_TtC20NowPlaying_ModesImpl19DurationElementUnit",
    ]);
}
