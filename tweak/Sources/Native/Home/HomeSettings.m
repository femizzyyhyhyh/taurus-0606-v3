#import "Core/SGCore.h"
#import "Settings/SGModPage.h"
#import "Home.h"
#import "Native/Playlist/Playlist.h"
#import "Native/Artist/Artist.h"
#import "Native/Album/Album.h"

static SGModRow *choiceRow(NSString *title, NSString *subtitle, SGHomeChoice choice) {
    return SGChoiceRow(title, subtitle, SGHomeChoiceKey(choice), SGHomeChoiceNames(choice),
                       SGHomeChoiceDefault(choice));
}

static SGModRow *coloredPageRow(NSString *title, NSString *symbol, UIColor *color, UIViewController *(^page)(void)) {
    SGModRow *row = SGWithSymbol(SGPageRow(title, page), symbol);
    if (color) row.color = color;
    return row;
}

UIViewController *SGHomeGradientPage(void) {
    return [[SGModPage alloc] initWithTitle:@"Gradient"
                                      intro:@"Turning it on or off applies after you restart Spotify."
                                   sections:@[
        SGSection(@"Gradient", @[
            SGOptionRow(@"Show", nil, SGKeyHomeGradient),
            choiceRow(@"Colour", nil, SGHomeChoiceTint),
            choiceRow(@"Strength", nil, SGHomeChoiceStrength),
            choiceRow(@"Height", nil, SGHomeChoiceHeight),
        ]),
    ] footer:nil];
}

static UIViewController *libraryPage(void) {
    return [[SGModPage alloc] initWithTitle:@"Library" intro:nil sections:@[
        SGSection(@"Library", @[
            SGFlagRow(@"Denser rows", @"ios-feature-yourlibaryx.denser_rows_enabled"),
            SGFlagRow(@"Sort playlists by recently updated", @"ios-feature-yourlibaryx.recently_updated_playlists_sort_enabled"),
            SGFlagRow(@"Sort artists by recently updated", @"ios-feature-yourlibaryx.recently_updated_artists_sort_enabled"),
            SGFlagRow(@"Recents", @"ios-feature-yourlibaryx.recents_enabled"),
            SGFlagRow(@"Recents sort order", @"ios-feature-yourlibaryx.recents_sort_order_enabled"),
            SGFlagRow(@"Library settings", @"ios-feature-yourlibaryx.library_settings_enabled"),
            SGFlagRow(@"Library Pro", @"ios-feature-yourlibaryx.your_library_pro_enabled"),
        ]),
    ] footer:nil];
}

UIViewController *SGHomeSettingsPage(void) {
    UIColor *playlistsPink = [UIColor colorWithRed:0.96 green:0.21 blue:0.52 alpha:1.0];
    UIColor *libraryPurple = [UIColor colorWithRed:0.55 green:0.36 blue:0.98 alpha:1.0];
    UIColor *albumGreen = [UIColor colorWithRed:0.13 green:0.77 blue:0.42 alpha:1.0];
    UIColor *artistCyan = [UIColor colorWithRed:0.02 green:0.71 blue:0.83 alpha:1.0];
    UIColor *gradientAmber = [UIColor colorWithRed:0.96 green:0.62 blue:0.04 alpha:1.0];

    // The row reads its own state out, so the section says which colour is set without being opened.
    SGModRow *gradient = coloredPageRow(@"Gradient", @"rectangle.tophalf.inset.filled", gradientAmber, ^UIViewController *{
        return SGHomeGradientPage();
    });
    gradient.value = ^NSString *{
        if (!SGFlag(SGKeyHomeGradient, NO)) return @"Off";
        return SGHomeChoiceNames(SGHomeChoiceTint)[(NSUInteger)SGHomeChoiceValue(SGHomeChoiceTint)];
    };

    NSArray<SGModSection *> *sections = @[
        SGSection(nil, @[
            coloredPageRow(@"Playlists", @"music.note.list", playlistsPink, ^UIViewController *{ return SGPlaylistSettingsPage(); }),
            coloredPageRow(@"Library", @"books.vertical", libraryPurple, ^UIViewController *{ return libraryPage(); }),
            coloredPageRow(@"Album", @"square.stack", albumGreen, ^UIViewController *{ return SGAlbumSettingsPage(); }),
            coloredPageRow(@"Artist", @"music.mic", artistCyan, ^UIViewController *{ return SGArtistSettingsPage(); }),
        ]),
        SGSection(@"Home", @[
            gradient,
            SGSwitchRow(@"Show filter pills", @"Show All, Music and other filters in the redesigned Home header", SGKeyHomeShowFilters),
            SGFlagRow(@"Pull to refresh", @"ios-home-evopage-impl.pull_to_refresh_enabled"),
        ]),
        SGSection(@"Hide on Home", @[
            SGHideRow(@"Filter pills", nil, SGHideHomePills),
            SGHideRow(@"Shortcuts grid", nil, SGHideHomeShortcuts),
            SGHideRow(@"Promo cards", nil, SGHideHomePromo),
            SGHideRow(@"Preview cards", nil, SGHideHomePreviews),
            SGHideRow(@"DJ card", nil, SGHideHomeDJ),
            SGKillRow(@"DJ button", @"ios-home-evopage-impl.idj_show_dj_button"),
            SGKillRow(@"DJ beta badge", @"ios-home-evopage-impl.dj_mdc_beta_badge_enabled"),
        ]),
    ];
    return [[SGModPage alloc] initWithTitle:@"Home & Library" intro:nil sections:sections footer:nil];
}