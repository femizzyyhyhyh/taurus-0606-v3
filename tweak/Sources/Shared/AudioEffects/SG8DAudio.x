// 8D motion is rendered sample-by-sample by SGDSPEngine. The former display-link
// controller fought the DSP settings and forced a second, unrelated pan animation.
#import "Core/SGCore.h"
#import "AudioEffects.h"
#import "AudioEffectsApply.h"

%ctor {
    // The effect is configured through the normal Audio Effects apply queue.
}
