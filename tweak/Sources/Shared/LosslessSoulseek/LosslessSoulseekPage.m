#import "Shared/LosslessSoulseek/LosslessSoulseek.h"
#import "Shared/Player/PlayerState.h"
#import "Shared/Player/SGLastTrack.h"
#import "Shared/Lossless/SLSoulseek.h"
#import "Shared/Lossless/SGLossless.h"

@interface SGLosslessSoulseekPageController : UIViewController <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate>
@property (nonatomic, assign) SGLosslessSoulseekTab activeTab;
@property (nonatomic, strong) UISegmentedControl *segmentedControl;
@property (nonatomic, strong) UITextField *searchField;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) NSArray<NSDictionary<NSString *, id> *> *searchResults;
@property (nonatomic, strong) UIView *heroCard;
@property (nonatomic, strong) UILabel *heroTitleLabel;
@property (nonatomic, strong) UILabel *heroSubLabel;
@property (nonatomic, strong) UILabel *heroBadgeLabel;
@property (nonatomic, assign) BOOL searchInProgress;
@property (nonatomic, copy) NSString *searchError;
@property (nonatomic, assign) NSUInteger searchGeneration;
@property (nonatomic, strong) NSTimer *statusTimer;
@end

@implementation SGLosslessSoulseekPageController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Lossless Audio";
    self.view.backgroundColor = [UIColor colorWithRed:0.03 green:0.03 blue:0.04 alpha:1.0];
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;

    self.navigationItem.rightBarButtonItems = @[
        [[UIBarButtonItem alloc] initWithTitle:@"Account"
                                         style:UIBarButtonItemStylePlain
                                        target:self
                                        action:@selector(openAccountTapped)],
        [[UIBarButtonItem alloc] initWithTitle:@"Downloads"
                                         style:UIBarButtonItemStylePlain
                                        target:self
                                        action:@selector(openDownloadsTapped)]
    ];

    [self sgr_setupHeroCard];

    self.segmentedControl = [[UISegmentedControl alloc] initWithItems:@[@"Find", @"Settings", @"Activity"]];
    self.segmentedControl.selectedSegmentIndex = self.activeTab;
    self.segmentedControl.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.06];
    self.segmentedControl.selectedSegmentTintColor = [UIColor colorWithRed:0.12 green:0.78 blue:0.38 alpha:0.28];
    [self.segmentedControl setTitleTextAttributes:@{
        NSForegroundColorAttributeName: [UIColor colorWithWhite:0.75 alpha:1.0],
        NSFontAttributeName: [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold]
    } forState:UIControlStateNormal];
    [self.segmentedControl setTitleTextAttributes:@{
        NSForegroundColorAttributeName: UIColor.whiteColor,
        NSFontAttributeName: [UIFont systemFontOfSize:13 weight:UIFontWeightBold]
    } forState:UIControlStateSelected];
    [self.segmentedControl addTarget:self action:@selector(tabChanged:) forControlEvents:UIControlEventValueChanged];
    self.segmentedControl.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.segmentedControl];

    self.searchField = [UITextField new];
    self.searchField.placeholder = @"Search Soulseek for a track";
    self.searchField.attributedPlaceholder = [[NSAttributedString alloc] initWithString:@"Search Soulseek for a track"
                                                                         attributes:@{NSForegroundColorAttributeName: [UIColor colorWithWhite:0.45 alpha:1.0]}];
    self.searchField.returnKeyType = UIReturnKeySearch;
    self.searchField.delegate = self;
    self.searchField.textColor = UIColor.whiteColor;
    self.searchField.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    self.searchField.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.07];
    self.searchField.layer.cornerRadius = 12.0;
    self.searchField.layer.borderWidth = 1.0;
    self.searchField.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.12].CGColor;
    self.searchField.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 12, 38)];
    self.searchField.leftViewMode = UITextFieldViewModeAlways;
    self.searchField.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.searchField];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.tableView.backgroundColor = UIColor.clearColor;
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.contentInset = UIEdgeInsetsMake(6, 0, 24, 0);
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.tableView];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.heroCard.topAnchor constraintEqualToAnchor:safe.topAnchor constant:8],
        [self.heroCard.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:14],
        [self.heroCard.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-14],
        [self.heroCard.heightAnchor constraintEqualToConstant:70],

        [self.segmentedControl.topAnchor constraintEqualToAnchor:self.heroCard.bottomAnchor constant:10],
        [self.segmentedControl.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:14],
        [self.segmentedControl.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-14],
        [self.segmentedControl.heightAnchor constraintEqualToConstant:34],

        [self.searchField.topAnchor constraintEqualToAnchor:self.segmentedControl.bottomAnchor constant:10],
        [self.searchField.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:14],
        [self.searchField.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-14],
        [self.searchField.heightAnchor constraintEqualToConstant:40],

        [self.tableView.topAnchor constraintEqualToAnchor:self.searchField.bottomAnchor constant:8],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];

    self.searchResults = @[];
    [self updateSearchBarVisibility];
    [self sgr_refreshHeroCard];

    [NSNotificationCenter.defaultCenter addObserver:self
                                             selector:@selector(handleManagerUpdate:)
                                                 name:SGLosslessSoulseekDidUpdateNotification
                                               object:nil];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [[SGLosslessSoulseekManager sharedManager] refreshLocalLosslessFiles];
    [self sgr_refreshHeroCard];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (!self.statusTimer) {
        __weak typeof(self) weakSelf = self;
        self.statusTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer *timer) {
            (void)timer;
            [weakSelf sgr_refreshHeroCard];
        }];
    }
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self.statusTimer invalidate];
    self.statusTimer = nil;
}

- (void)dealloc {
    [self.statusTimer invalidate];
    [NSNotificationCenter.defaultCenter removeObserver:self];
}

- (void)sgr_setupHeroCard {
    self.heroCard = [UIView new];
    self.heroCard.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.06];
    self.heroCard.layer.cornerRadius = 16.0;
    self.heroCard.layer.borderWidth = 1.0;
    self.heroCard.layer.borderColor = [UIColor colorWithRed:0.12 green:0.78 blue:0.38 alpha:0.35].CGColor;
    self.heroCard.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.heroCard];

    self.heroTitleLabel = [UILabel new];
    self.heroTitleLabel.textColor = UIColor.whiteColor;
    self.heroTitleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightBold];
    self.heroTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.heroCard addSubview:self.heroTitleLabel];

    self.heroSubLabel = [UILabel new];
    self.heroSubLabel.textColor = [UIColor colorWithWhite:0.65 alpha:1.0];
    self.heroSubLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    self.heroSubLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.heroCard addSubview:self.heroSubLabel];

    self.heroBadgeLabel = [UILabel new];
    self.heroBadgeLabel.textAlignment = NSTextAlignmentCenter;
    self.heroBadgeLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightBold];
    self.heroBadgeLabel.layer.cornerRadius = 10.0;
    self.heroBadgeLabel.layer.masksToBounds = YES;
    self.heroBadgeLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.heroCard addSubview:self.heroBadgeLabel];

    [NSLayoutConstraint activateConstraints:@[
        [self.heroTitleLabel.topAnchor constraintEqualToAnchor:self.heroCard.topAnchor constant:13],
        [self.heroTitleLabel.leadingAnchor constraintEqualToAnchor:self.heroCard.leadingAnchor constant:14],
        [self.heroTitleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.heroBadgeLabel.leadingAnchor constant:-8],

        [self.heroSubLabel.topAnchor constraintEqualToAnchor:self.heroTitleLabel.bottomAnchor constant:3],
        [self.heroSubLabel.leadingAnchor constraintEqualToAnchor:self.heroCard.leadingAnchor constant:14],
        [self.heroSubLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.heroBadgeLabel.leadingAnchor constant:-8],

        [self.heroBadgeLabel.centerYAnchor constraintEqualToAnchor:self.heroCard.centerYAnchor],
        [self.heroBadgeLabel.trailingAnchor constraintEqualToAnchor:self.heroCard.trailingAnchor constant:-12],
        [self.heroBadgeLabel.widthAnchor constraintGreaterThanOrEqualToConstant:82],
        [self.heroBadgeLabel.heightAnchor constraintEqualToConstant:24]
    ]];
}

- (void)sgr_refreshHeroCard {
    SGLosslessSoulseekManager *mgr = [SGLosslessSoulseekManager sharedManager];
    SPTPlayerState *state = SGPlayerState();
    NSString *title = state.track.trackTitle;
    NSString *summary = [mgr menuSummaryText];

    self.heroTitleLabel.text = title.length ? title : @"Lossless & Local Hub";
    self.heroSubLabel.text = summary.length ? summary : [NSString stringWithFormat:@"%lu local files · %lu transfers",
                                                          (unsigned long)mgr.localLosslessFiles.count,
                                                          (unsigned long)mgr.transfers.count];

    BOOL replacing = SGLosslessPlaying();
    BOOL hasFiles = mgr.localLosslessFiles.count > 0;
    self.heroBadgeLabel.text = replacing ? @"REPLACING" : (hasFiles ? @"LOCAL FILES" : @"READY");
    self.heroBadgeLabel.textColor = replacing ? [UIColor colorWithRed:0.20 green:0.90 blue:0.46 alpha:1.0] : [UIColor colorWithWhite:0.78 alpha:1.0];
    self.heroBadgeLabel.backgroundColor = replacing ? [UIColor colorWithRed:0.12 green:0.78 blue:0.38 alpha:0.18] : [UIColor colorWithWhite:1.0 alpha:0.10];
    if (replacing) self.heroSubLabel.text = [NSString stringWithFormat:@"%@ · local lossless audio is replacing Spotify output", title ?: @"Playing"];
    else if (hasFiles) self.heroSubLabel.text = [NSString stringWithFormat:@"%lu local files · replacement starts when a matching track is found", (unsigned long)mgr.localLosslessFiles.count];
}

- (void)handleManagerUpdate:(NSNotification *)note {
    #pragma unused(note)
    dispatch_async(dispatch_get_main_queue(), ^{
        [self sgr_refreshHeroCard];
        [self.tableView reloadData];
    });
}

- (void)updateSearchBarVisibility {
    BOOL showSearch = (self.activeTab == SGLosslessSoulseekTabSearch);
    self.searchField.hidden = !showSearch;
}

- (void)tabChanged:(UISegmentedControl *)sender {
    self.activeTab = (SGLosslessSoulseekTab)sender.selectedSegmentIndex;
    [self updateSearchBarVisibility];
    if (self.activeTab == SGLosslessSoulseekTabTransfers) {
        [[SGLosslessSoulseekManager sharedManager] refreshLocalLosslessFiles];
    }
    [self sgr_refreshHeroCard];
    [self.tableView reloadData];
}

- (void)searchSoulseek:(NSString *)query {
    NSString *term = [query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!term.length) {
        self.searchResults = @[];
        self.searchError = @"Enter a track title to search real Soulseek peers.";
        self.searchInProgress = NO;
        [self.tableView reloadData];
        return;
    }
    NSUInteger generation = ++self.searchGeneration;
    self.searchInProgress = YES;
    self.searchError = nil;
    self.searchResults = @[];
    [self.tableView reloadData];
    SLSearchSoulseek(term, ^(NSArray<NSDictionary *> *results, NSString *error) {
        if (generation != self.searchGeneration) return;
        self.searchInProgress = NO;
        self.searchError = error;
        self.searchResults = results ?: @[];
        [self.tableView reloadData];
    });
}
- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    [self searchSoulseek:textField.text ?: @""];
    return YES;
}

- (void)openAccountTapped {
    [[SGLosslessSoulseekManager sharedManager] openSoulseekAccountPage];
}

- (void)openDownloadsTapped {
    [[SGLosslessSoulseekManager sharedManager] openSavedDownloadsPage];
}

- (void)clearFinishedTapped {
    [[SGLosslessSoulseekManager sharedManager] clearFinishedTransfers];
    [self.tableView reloadData];
}

- (void)downloadCurrentPlayingTrack {
    SPTPlayerState *state = SGPlayerState();
    NSString *title = state.track.trackTitle;
    NSString *artist = state.track.artistName;
    double duration = state.duration;
    if (!title.length) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"No Playing Track"
                                                                     message:@"Play a track in Spotify first or enter a title in Search."
                                                              preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }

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
        self.segmentedControl.selectedSegmentIndex = SGLosslessSoulseekTabTransfers;
        [self tabChanged:self.segmentedControl];
    };

    if (shown.current) {
        SGShownTrackArtwork(shown, launchWithCover);
    } else {
        launchWithCover(nil);
    }
}

#pragma mark - UITableViewDataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    #pragma unused(tableView)
    return 2;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    NSString *title = @"";
    if (self.activeTab == SGLosslessSoulseekTabSearch) {
        title = section == 0 ? @"QUICK GRAB" : @"SOULSEEK CANDIDATES";
    } else if (self.activeTab == SGLosslessSoulseekTabRules) {
        title = section == 0 ? @"PLAYBACK & DOWNLOAD RULES" : @"LOCAL FILES & ACCOUNT";
    } else {
        title = section == 0 ? @"ACTIVE & RECENT TRANSFERS" : @"LOCAL FILES LIBRARY";
    }

    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, tableView.bounds.size.width, 28)];
    UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(18, 6, tableView.bounds.size.width - 110, 18)];
    lbl.text = title;
    lbl.textColor = [UIColor colorWithWhite:0.52 alpha:1.0];
    lbl.font = [UIFont systemFontOfSize:11 weight:UIFontWeightBold];
    [header addSubview:lbl];

    if (self.activeTab == SGLosslessSoulseekTabTransfers && section == 0 && [SGLosslessSoulseekManager sharedManager].transfers.count > 0) {
        UIButton *clearBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        clearBtn.frame = CGRectMake(tableView.bounds.size.width - 84, 3, 68, 22);
        [clearBtn setTitle:@"Clear Done" forState:UIControlStateNormal];
        clearBtn.titleLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightBold];
        [clearBtn setTitleColor:[UIColor colorWithRed:0.20 green:0.90 blue:0.46 alpha:1.0] forState:UIControlStateNormal];
        [clearBtn addTarget:self action:@selector(clearFinishedTapped) forControlEvents:UIControlEventTouchUpInside];
        [header addSubview:clearBtn];
    }
    return header;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    #pragma unused(tableView, section)
    return 28.0;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    #pragma unused(tableView, indexPath)
    return 66.0;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    #pragma unused(tableView)
    SGLosslessSoulseekManager *mgr = [SGLosslessSoulseekManager sharedManager];
    if (self.activeTab == SGLosslessSoulseekTabSearch) {
        return section == 0 ? 1 : MAX(1, (NSInteger)self.searchResults.count);
    }
    if (self.activeTab == SGLosslessSoulseekTabRules) {
        return section == 0 ? 5 : 2;
    }
    return section == 0 ? MAX(1, (NSInteger)mgr.transfers.count) : MAX(1, (NSInteger)mgr.localLosslessFiles.count);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"SGLosslessCardCell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"SGLosslessCardCell"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.backgroundColor = UIColor.clearColor;
        cell.contentView.backgroundColor = UIColor.clearColor;

        UIView *card = [[UIView alloc] initWithFrame:CGRectZero];
        card.tag = 9001;
        card.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.055];
        card.layer.cornerRadius = 14.0;
        card.layer.borderWidth = 1.0;
        card.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.10].CGColor;
        card.translatesAutoresizingMaskIntoConstraints = NO;
        [cell.contentView insertSubview:card atIndex:0];

        [NSLayoutConstraint activateConstraints:@[
            [card.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:4],
            [card.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-4],
            [card.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:14],
            [card.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-14]
        ]];
    }

    cell.textLabel.textColor = UIColor.whiteColor;
    cell.textLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    cell.detailTextLabel.textColor = [UIColor colorWithWhite:0.62 alpha:1.0];
    cell.detailTextLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;

    SGLosslessSoulseekManager *mgr = [SGLosslessSoulseekManager sharedManager];

    if (self.activeTab == SGLosslessSoulseekTabSearch) {
        if (indexPath.section == 0) {
            SPTPlayerState *state = SGPlayerState();
            NSString *playing = state.track.trackTitle.length ? [NSString stringWithFormat:@"%@ — %@", state.track.trackTitle, state.track.artistName ?: @""] : @"No song playing";
            cell.textLabel.text = @"Grab Playing Track (Lossless)";
            cell.detailTextLabel.text = playing;
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            return cell;
        }
        if (self.searchResults.count == 0) {
            cell.textLabel.text = self.searchInProgress ? @"Searching Soulseek…" : (self.searchError.length ? @"Search unavailable" : @"No results yet");
            cell.detailTextLabel.text = self.searchError ?: (self.searchInProgress ? @"Waiting for real peer results" : @"Enter a title above and tap Search");
            cell.accessoryType = UITableViewCellAccessoryNone;
            return cell;
        }
        NSDictionary *item = self.searchResults[indexPath.row];
        unsigned long long bytes = [item[@"size"] unsignedLongLongValue];
        NSString *size = bytes >= 1000000000 ? [NSString stringWithFormat:@"%.2f GB", bytes / 1e9] : [NSString stringWithFormat:@"%.1f MB", bytes / 1e6];
        cell.textLabel.text = [NSString stringWithFormat:@"%@ · %@", item[@"title"] ?: @"Unknown track", item[@"format"] ?: @"Lossless"];
        NSString *artist = [item[@"artist"] isKindOfClass:[NSString class]] ? item[@"artist"] : @"";
        NSString *peer = [item[@"peer"] isKindOfClass:[NSString class]] ? item[@"peer"] : @"";
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ · %@ · %@", artist.length ? artist : @"Unknown artist", size, peer.length ? peer : @"Soulseek peer"];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }

    if (self.activeTab == SGLosslessSoulseekTabRules) {
        if (indexPath.section == 0) {
            if (indexPath.row == 0) {
                cell.textLabel.text = @"Local playback replacement";
                cell.detailTextLabel.text = SGLosslessPlaying() ? @"Active · local lossless audio is replacing Spotify" : (mgr.localLosslessFiles.count ? @"Waiting for a matching track and audio alignment" : @"No local lossless files available yet");
            } else if (indexPath.row == 1) {
                cell.textLabel.text = @"Include FLAC downloads";
                cell.detailTextLabel.text = mgr.preferFLAC ? @"FLAC results are eligible" : @"FLAC results are filtered out";
                UISwitch *sw = [UISwitch new];
                sw.on = mgr.preferFLAC;
                [sw addTarget:self action:@selector(togglePreferFLAC:) forControlEvents:UIControlEventValueChanged];
                cell.accessoryView = sw;
            } else if (indexPath.row == 2) {
                cell.textLabel.text = @"Include M4A lossless downloads";
                cell.detailTextLabel.text = mgr.preferALAC ? @"M4A results with lossless metadata are eligible" : @"M4A results are filtered out";
                UISwitch *sw = [UISwitch new];
                sw.on = mgr.preferALAC;
                [sw addTarget:self action:@selector(togglePreferALAC:) forControlEvents:UIControlEventValueChanged];
                cell.accessoryView = sw;
            } else if (indexPath.row == 3) {
                cell.textLabel.text = @"Automatic local replacement";
                cell.detailTextLabel.text = mgr.autoSwapWhenDownloaded ? @"Matching FLAC / ALAC files replace Spotify audio" : @"Off · downloaded files stay in your library";
                UISwitch *sw = [UISwitch new];
                sw.on = mgr.autoSwapWhenDownloaded;
                [sw addTarget:self action:@selector(toggleAutoSwap:) forControlEvents:UIControlEventValueChanged];
                cell.accessoryView = sw;
            } else {
                cell.textLabel.text = @"Minimum bit depth";
                cell.detailTextLabel.text = [NSString stringWithFormat:@"%ld-bit minimum for search results", (long)mgr.minimumBitDepth];
                cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            }
            return cell;
        }

        if (indexPath.row == 0) {
            cell.textLabel.text = @"Soulseek Account";
            cell.detailTextLabel.text = @"Login & peer connection settings";
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        } else {
            cell.textLabel.text = @"Local Files Folder";
            cell.detailTextLabel.text = mgr.losslessFolderPath ?: [mgr losslessDirectoryPath];
        }
        return cell;
    }

    if (indexPath.section == 0) {
        if (mgr.transfers.count == 0) {
            cell.textLabel.text = @"No active transfers";
            cell.detailTextLabel.text = @"Search a track or grab what's playing";
            return cell;
        }
        SGLosslessSoulseekTransfer *t = mgr.transfers[indexPath.row];
        cell.textLabel.text = t.title ?: @"Untitled Transfer";
        NSString *pct = [NSString stringWithFormat:@"%.0f%%", MAX(0.0, MIN(100.0, t.progress * 100.0))];
        NSString *stateStr = t.failed ? (t.errorMessage.length ? t.errorMessage : @"Failed") : (t.completed ? @"Saved" : (t.statusText.length ? t.statusText : pct));
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@%@ · %@ · %@",
                                     t.format ?: @"FLAC",
                                     t.bitrateOrRate.length ? [NSString stringWithFormat:@" (%@)", t.bitrateOrRate] : @"",
                                     stateStr,
                                     t.peerUser ?: @""];
        return cell;
    }

    if (mgr.localLosslessFiles.count == 0) {
        cell.textLabel.text = @"No local files yet";
        cell.detailTextLabel.text = mgr.losslessFolderPath ?: [mgr losslessDirectoryPath];
        return cell;
    }
    NSDictionary *f = mgr.localLosslessFiles[indexPath.row];
    cell.textLabel.text = f[@"title"] ?: f[@"fileName"] ?: @"Local Audio File";
    cell.detailTextLabel.text = [NSString stringWithFormat:@"LOCAL %@ · %@ · %@",
                                 f[@"ext"] ?: @"AUDIO",
                                 f[@"sizeText"] ?: @"",
                                 f[@"fileName"] ?: @""];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}

- (void)togglePreferFLAC:(UISwitch *)sender {
    [SGLosslessSoulseekManager sharedManager].preferFLAC = sender.on;
    [self sgr_refreshHeroCard];
}

- (void)togglePreferALAC:(UISwitch *)sender {
    [SGLosslessSoulseekManager sharedManager].preferALAC = sender.on;
    [self sgr_refreshHeroCard];
}

- (void)toggleAutoSwap:(UISwitch *)sender {
    [SGLosslessSoulseekManager sharedManager].autoSwapWhenDownloaded = sender.on;
    if (sender.on) {
        [NSUserDefaults.standardUserDefaults setBool:YES forKey:SGKeyLossless];
        SGLosslessEnable();
    }
    [self sgr_refreshHeroCard];
}

#pragma mark - UITableViewDelegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    SGLosslessSoulseekManager *mgr = [SGLosslessSoulseekManager sharedManager];

    if (self.activeTab == SGLosslessSoulseekTabSearch) {
        if (indexPath.section == 0) {
            [self downloadCurrentPlayingTrack];
            return;
        }
        if (indexPath.row >= self.searchResults.count) return;
        NSDictionary *item = self.searchResults[indexPath.row];
        [mgr startDownloadForTitle:item[@"title"] ?: self.searchField.text ?: @""
                            artist:item[@"artist"] ?: @""
                             album:item[@"album"] ?: @""
                               uri:nil
                          duration:[item[@"duration"] doubleValue]
                          coverImg:nil];
        self.segmentedControl.selectedSegmentIndex = SGLosslessSoulseekTabTransfers;
        [self tabChanged:self.segmentedControl];
        return;
    }

    if (self.activeTab == SGLosslessSoulseekTabRules) {
        if (indexPath.section == 0 && indexPath.row == 4) {
            mgr.minimumBitDepth = (mgr.minimumBitDepth == 24) ? 16 : 24;
            [tableView reloadData];
        } else if (indexPath.section == 1 && indexPath.row == 0) {
            [mgr openSoulseekAccountPage];
        }
        return;
    }

    if (indexPath.section == 0 && mgr.transfers.count > 0) {
        SGLosslessSoulseekTransfer *t = mgr.transfers[indexPath.row];
        if (!t.completed && !t.failed && t.identifier.length > 0) {
            [mgr cancelTransferWithID:t.identifier];
        }
        return;
    }

    if (indexPath.section == 1 && mgr.localLosslessFiles.count > 0) {
        [mgr openSavedDownloadsPage];
    }
}

@end

UIViewController *SGLosslessSoulseekPage(void) {
    return [SGLosslessSoulseekPageController new];
}