#import "Core/SGCore.h"
#import "Redesigned/ContextMenu/ContextMenu.h"
#import "Shared/Player/PlayerState.h"
#import "Shared/Player/SGLastTrack.h"
#import "Shared/Player/SpeedPitch.h"
#import "Shared/AnimatedArtwork/AnimatedArtwork.h"
#import "Shared/LosslessSoulseek/LosslessSoulseek.h"
#import "Player.h"

static __weak UIView *sg_moreButton;

static UIImage *symbol(NSString *name) {
    return [UIImage systemImageNamed:name];
}

static NSString *speedText(double speed) {
    NSString *text = [NSString stringWithFormat:@"%.2f", speed];
    while ([text hasSuffix:@"0"]) text = [text substringToIndex:text.length - 1];
    if ([text hasSuffix:@"."]) text = [text substringToIndex:text.length - 1];
    return [text stringByAppendingString:@"×"];
}

static NSString *semitonesText(float semitones) {
    if (semitones == 0) return @"Original";
    return [NSString stringWithFormat:@"%@%.0f %@", semitones > 0 ? @"+" : @"−", fabsf(semitones), fabsf(semitones) == 1 ? @"Semitone" : @"Semitones"];
}

static BOOL pitchFollowing(void) {
    return SGPlayerSpeedAllowed() && SGPlayerPitchFollowsSpeed() && SGPlayerSpeed() != 1;
}

static UIAction *soundMenu(void) {
    NSMutableArray<NSString *> *changed = [NSMutableArray array];
    if (SGPlayerSpeedAllowed() && fabs(SGPlayerSpeed() - 1) >= 0.01) [changed addObject:speedText(SGPlayerSpeed())];
    if (SGPlayerPitchAvailable() && !pitchFollowing() && SGPlayerPitch() != 0) [changed addObject:semitonesText(SGPlayerPitch())];
    return nil;
}

static UIMenu *backgroundStyleMenu(void) {
    NSArray<NSString *> *names = SGRPlayerBackgroundNames();
    SGRPlayerBackgroundKind current = SGRPlayerBackground();
    NSMutableArray<UIMenuElement *> *choices = [NSMutableArray arrayWithCapacity:names.count];
    for (NSUInteger index = 0; index < names.count; index++) {
        SGRPlayerBackgroundKind kind = (SGRPlayerBackgroundKind)index;
        UIAction *choice = [UIAction actionWithTitle:names[index] image:nil identifier:nil handler:^(UIAction *action) { SGRPlayerMenuSetBackground(kind); }];
        choice.state = kind == current ? UIMenuElementStateOn : UIMenuElementStateOff;
        [choices addObject:choice];
    }
    return [UIMenu menuWithTitle:@"Background Style" image:symbol(@"circle.lefthalf.filled") identifier:nil options:UIMenuOptionsSingleSelection children:choices];
}

static UIMenu *lockScreenStyleMenu(void) {
    NSString *current = SGLockScreenCurrentStarView();
    NSMutableArray<UIMenuElement *> *choices = [NSMutableArray array];
    for (NSString *view in SGLockScreenAvailableStarViews()) {
        UIAction *choice = [UIAction actionWithTitle:SGLockScreenStarViewName(view) image:nil identifier:nil handler:^(UIAction *action) { SGLockScreenStarSelectView(view); }];
        choice.state = [view isEqualToString:current] ? UIMenuElementStateOn : UIMenuElementStateOff;
        [choices addObject:choice];
    }
    return [UIMenu menuWithTitle:@"Lock Screen Style" image:symbol(@"star") identifier:nil options:UIMenuOptionsSingleSelection children:choices];
}

static UIAction *losslessDownloadAction(void) {
    return [UIAction actionWithTitle:@"Download lossless"
                               image:symbol(@"arrow.down.circle")
                          identifier:@"com.spotifyglass.taurus.downloadLossless"
                             handler:^(__kindof UIAction * _Nonnull act) {
        #pragma unused(act)
        SPTPlayerState *state = SGPlayerState();
        NSString *title = state.track.trackTitle;
        NSString *artist = state.track.artistName;
        double duration = state.duration;
        if (!title.length) return;

        SGShownTrack *shown = SGShownTrackNow();
        NSString *uri = shown.current ? shown.uri : SGURIString(state.track.URI);
        NSString *album = shown.current ? shown.album : nil;

        void (^launchWithCover)(UIImage *) = ^(UIImage *cover) {
            [[SGLosslessSoulseekManager sharedManager] startDownloadForTitle:title
                                                                    artist:artist
                                                                     album:album
                                                                       uri:uri
                                                                  duration:duration
                                                                  coverImg:cover];
        };

        if (shown.current) {
            SGShownTrackArtwork(shown, launchWithCover);
        } else {
            launchWithCover(nil);
        }
    }];
}

static NSArray<UIMenuElement *> *playerItems(void) {
    NSMutableArray<UIMenuElement *> *items = [NSMutableArray array];
    UIAction *sound = soundMenu();
    if (sound) [items addObject:sound];
    [items addObject:lockScreenStyleMenu()];
    [items addObject:backgroundStyleMenu()];
    [items addObject:losslessDownloadAction()];
    return items;
}

static NSString *sheetKind(void) {
    NSArray<NSString *> *parts = [SGURIString(SGPlayerState().track.URI) componentsSeparatedByString:@":"];
    return parts.count > 2 ? parts[1] : @"";
}

void SGRPlayerMenuWatch(UIView *button) {
    sg_moreButton = button;
    SGRSystemMenuWatch(button, ^NSArray<UIMenuElement *> *{ return playerItems(); }, ^NSString *{ return sheetKind(); });
}