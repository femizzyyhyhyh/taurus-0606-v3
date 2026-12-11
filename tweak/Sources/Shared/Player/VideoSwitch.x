// Switch to video hidden from the player, under either look (SGKeyHideVideoSwitch, off until switched on).
//
// The switch is the chip Spotify puts over the track's title for a song with a music video, Switch to
// video and, once switched, Switch to audio. Its accessibility identifier is nowplaying-npv-musicvideos-switch:
// in 9.1.78's strings it sits between NowPlaying_ElementsKit's AudioVideoSwitchButtonAdapter and the
// sNowPlayingMusicVideosSwitchToVideo and ...SwitchToAudio strings, and no recorded tree shows it yet. The
// chips are FloatingElementsUnit's (Redesigned/Player/PlayerLyrics.x), a unit of Spotify's player that both
// looks keep, so its pass looks for it there. It goes by alpha, not hidden, since it may sit in one of
// Spotify's stacks (AGENTS.md), and takes no touches and says nothing to VoiceOver.
#import "Core/SGCore.h"
#import "PlayerSettings.h"
#import "Shared/AirPlay/AirPlay.h"
#import <objc/runtime.h>

static NSString *const kSwitchIdentifier = @"nowplaying-npv-musicvideos-switch";
static char kVideoSwitchOriginalAlphaKey, kVideoSwitchOriginalInteractionKey, kVideoSwitchOriginalAccessibilityKey;

static UIView *switchIn(UIView *root, int depth) {
    if ([root.accessibilityIdentifier isEqualToString:kSwitchIdentifier]) return root;
    if (depth > 10) return nil;
    for (UIView *child in root.subviews) {
        UIView *found = switchIn(child, depth + 1);
        if (found) return found;
    }
    return nil;
}

%hook _TtC20NowPlaying_ModesImpl20FloatingElementsUnit
- (void)viewDidLayoutSubviews {
    %orig;
    UIView *videoSwitch = switchIn(((UIViewController *)self).viewIfLoaded, 0);
    if (!videoSwitch) return;
    if (!objc_getAssociatedObject(videoSwitch, &kVideoSwitchOriginalAlphaKey)) {
        objc_setAssociatedObject(videoSwitch, &kVideoSwitchOriginalAlphaKey, @(videoSwitch.alpha), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(videoSwitch, &kVideoSwitchOriginalInteractionKey, @(videoSwitch.userInteractionEnabled), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(videoSwitch, &kVideoSwitchOriginalAccessibilityKey, @(videoSwitch.accessibilityElementsHidden), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    BOOL airPlayHides = SGAirPlayOutputActive() && !SGFlag(SGKeyAirPlayShowVideoSwitch, YES);
    if (!SGHidden(SGKeyHideVideoSwitch) && !airPlayHides) {
        videoSwitch.alpha = [objc_getAssociatedObject(videoSwitch, &kVideoSwitchOriginalAlphaKey) doubleValue];
        videoSwitch.userInteractionEnabled = [objc_getAssociatedObject(videoSwitch, &kVideoSwitchOriginalInteractionKey) boolValue];
        videoSwitch.accessibilityElementsHidden = [objc_getAssociatedObject(videoSwitch, &kVideoSwitchOriginalAccessibilityKey) boolValue];
        return;
    }
    static BOOL logged;
    if (!logged) {
        logged = YES;
        SGLog(@"player: Switch to video hidden, %@ %@", NSStringFromClass(videoSwitch.class), NSStringFromCGRect(videoSwitch.frame));
    }
    videoSwitch.alpha = 0;
    videoSwitch.userInteractionEnabled = NO;
    videoSwitch.accessibilityElementsHidden = YES;
}
%end

%ctor {

    %init;
    SGRequireClasses(@[@"_TtC20NowPlaying_ModesImpl20FloatingElementsUnit"]);
}
