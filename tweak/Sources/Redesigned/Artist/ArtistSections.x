#import "Core/SGCore.h"
#import "Redesigned/Kit/SGRKit.h"
#import "Artist.h"

static char kSettledKey, kTrackKey;

static BOOL isMusicVideoCell(UIView *content) {
    __block BOOL found = NO;
    SGForEachView(content, ^(UIView *view) {
        if (found) return;
        NSString *identifier = view.accessibilityIdentifier;
        if ([identifier isEqualToString:@"Components.UI.MusicVideoShelfHeader"] ||
            [identifier isEqualToString:@"Music-Videos.Video-Card-Carousel"] ||
            [identifier isEqualToString:@"WatchFeedCarouselEntryPointElement"]) {
            found = YES;
        }
    });
    return found;
}

static UICollectionView *listOf(UIView *cell) {
    for (UIView *view = cell.superview; view; view = view.superview) {
        if ([view isKindOfClass:UICollectionView.class]) return (UICollectionView *)view;
    }
    return nil;
}

static void settleVideoCell(UICollectionViewCell *cell, CGFloat naturalHeight) {
    UIView *content = cell.contentView;
    objc_setAssociatedObject(cell, &kSettledKey, @(naturalHeight), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (content.autoresizingMask & UIViewAutoresizingFlexibleHeight) {
        content.autoresizingMask &= ~UIViewAutoresizingFlexibleHeight;
    }
    CGRect frame = CGRectMake(0, 0, cell.bounds.size.width, naturalHeight);
    if (!CGRectEqualToRect(content.frame, frame)) content.frame = frame;
    if (!content.hidden) content.hidden = YES;
    if (!cell.clipsToBounds) cell.clipsToBounds = YES;
    cell.accessibilityElementsHidden = YES;
}

static void restoreCell(UICollectionViewCell *cell) {
    UIView *content = cell.contentView;
    objc_setAssociatedObject(cell, &kSettledKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    content.autoresizingMask |= UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    content.frame = cell.bounds;
    content.hidden = NO;
    cell.clipsToBounds = NO;
    cell.accessibilityElementsHidden = NO;
}

%hook _TtC12Element_List18CollectionViewCell
- (UICollectionViewLayoutAttributes *)preferredLayoutAttributesFittingAttributes:(UICollectionViewLayoutAttributes *)attributes {
    UICollectionViewCell *cell = (UICollectionViewCell *)self;
    UICollectionView *list = listOf(cell);
    // Only alter cells belonging to the artist page's primary list, never nested carousel lists.
    BOOL artistPageCell = list && !listOf(list) && SGRArtistPageOf(cell) && attributes.indexPath;
    if (!artistPageCell) {
        if (objc_getAssociatedObject(cell, &kSettledKey)) restoreCell(cell);
        return %orig;
    }

    UICollectionViewLayoutAttributes *result = %orig;
    UIView *content = cell.contentView.subviews.firstObject ?: cell.contentView;
    if (!isMusicVideoCell(content)) {
        if (objc_getAssociatedObject(cell, &kSettledKey)) restoreCell(cell);
        return result;
    }

    settleVideoCell(cell, MAX(1, result.size.height));
    result.size = CGSizeMake(result.size.width, 0);
    return result;
}

// Spotify's own cell layout pass sizes content to the cell again; keep only the hidden
// music-video cell settled. No index-path cache or asynchronous layout invalidation is needed.
- (void)layoutSubviews {
    %orig;
    NSNumber *settled = objc_getAssociatedObject(self, &kSettledKey);
    if (settled) settleVideoCell((UICollectionViewCell *)self, settled.doubleValue);

    UICollectionView *list = listOf((UIView *)self);
    UIView *page = list && !listOf(list) ? SGRArtistPageOf((UIView *)self) : nil;
    if (page && SGRRevealWaitsFor(page, SGRRevealList)) {
        UIView *track = SGRFindByIdentifier((UIView *)self, @"Components.UI.RetrievalRowElementUI*", &kTrackKey);
        if (track && SGRRevealShowsText(track)) SGRRevealMark(page, SGRRevealList);
    }
}

- (void)prepareForReuse {
    %orig;
    if (objc_getAssociatedObject(self, &kSettledKey)) restoreCell((UICollectionViewCell *)self);
}
%end

%ctor {
    if (!SGRedesignedUI()) return;
    %init;
    SGRequireClasses(@[@"_TtC12Element_List18CollectionViewCell"]);
}
