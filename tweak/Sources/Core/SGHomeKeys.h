#import <Foundation/Foundation.h>

// Shared Home preference keys used by the Native and Redesigned Home implementations.
#define SGKeyHomeShowFilters @"spotifyglass.redesign.home.showFilters"
#define SGHideHomePills @"spotifyglass.hide.homePills"

// Cross-layer event: Shared navigation asks the Redesigned Home header to reveal its native filter pills.
#define SGHomeRevealFilterPillsNotification @"com.taurus.home.revealFilterPills"
