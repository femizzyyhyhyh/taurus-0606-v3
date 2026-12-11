#import "SGFeedbackPage.h"
#import <MessageUI/MessageUI.h>
#import <PhotosUI/PhotosUI.h>
#import <AVFoundation/AVFoundation.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import "Core/SGCore.h"

static NSString *const kSGFeedbackRecipientEmail = @"isnotspotify@gmail.com";
static const CGFloat kSGSideMargin = 16.0;
static const CGFloat kSGCardRadius = 16.0;
static const CGFloat kSGActionHeight = 48.0;

@interface SGFeedbackPage () <UITextViewDelegate, MFMailComposeViewControllerDelegate, PHPickerViewControllerDelegate>
@end

@implementation SGFeedbackPage {
    UISegmentedControl *_modeSwitch;
    UITextField *_titleField;
    UITextView *_detailsView;
    UILabel *_placeholderLabel;
    UISwitch *_includeDeviceSwitch;
    NSArray<NSString *> *_areas;
    NSMutableArray<UIButton *> *_areaButtons;
    NSInteger _selectedArea;
    UIButton *_attachMediaButton;
    UIView *_previewContainer;
    UIImageView *_previewImageView;
    UIImageView *_videoBadgeView;
    UIImage *_attachedImage;
    NSData *_attachedVideoData;
    NSString *_attachedVideoFileName;
    UIButton *_submitButton;
    UILabel *_statusLabel;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithWhite:0.08 alpha:1.0];
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;

    _areas = @[ @"Player", @"Home", @"Lyrics", @"UI / Glass", @"Other" ];
    _areaButtons = [NSMutableArray array];
    _selectedArea = 0;

    [self buildHeader];
    [self buildForm];
}

- (void)closeTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)buildHeader {
    UILabel *title = [UILabel new];
    title.text = @"Report / Suggest";
    title.font = [UIFont systemFontOfSize:22 weight:UIFontWeightBold];
    title.textColor = UIColor.whiteColor;
    title.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:title];

    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImage *xImg = [UIImage systemImageNamed:@"xmark"];
    [closeBtn setImage:xImg forState:UIControlStateNormal];
    closeBtn.tintColor = UIColor.whiteColor;
    closeBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [closeBtn addTarget:self action:@selector(closeTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:closeBtn];

    [NSLayoutConstraint activateConstraints:@[
        [title.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:16],
        [title.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:kSGSideMargin],
        [closeBtn.centerYAnchor constraintEqualToAnchor:title.centerYAnchor],
        [closeBtn.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-kSGSideMargin],
        [closeBtn.widthAnchor constraintEqualToConstant:32],
        [closeBtn.heightAnchor constraintEqualToConstant:32],
    ]];
}

- (void)buildForm {
    _modeSwitch = [[UISegmentedControl alloc] initWithItems:@[ @"Bug", @"Suggestion" ]];
    _modeSwitch.selectedSegmentIndex = 0;
    _modeSwitch.translatesAutoresizingMaskIntoConstraints = NO;
    [_modeSwitch addTarget:self action:@selector(modeChanged) forControlEvents:UIControlEventValueChanged];
    [self.view addSubview:_modeSwitch];

    UIView *card = [UIView new];
    card.backgroundColor = [UIColor colorWithWhite:0.14 alpha:1.0];
    card.layer.cornerRadius = kSGCardRadius;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:card];

    _titleField = [UITextField new];
    _titleField.placeholder = @"Short summary";
    _titleField.textColor = UIColor.whiteColor;
    _titleField.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    _titleField.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:_titleField];

    UIView *line = [UIView new];
    line.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.12];
    line.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:line];

    _detailsView = [UITextView new];
    _detailsView.backgroundColor = UIColor.clearColor;
    _detailsView.textColor = UIColor.whiteColor;
    _detailsView.font = [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];
    _detailsView.delegate = self;
    _detailsView.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:_detailsView];

    _placeholderLabel = [UILabel new];
    _placeholderLabel.text = @"What happened or what do you want added";
    _placeholderLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.4];
    _placeholderLabel.font = _detailsView.font;
    _placeholderLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [_detailsView addSubview:_placeholderLabel];

    UIScrollView *chipScroll = [UIScrollView new];
    chipScroll.showsHorizontalScrollIndicator = NO;
    chipScroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:chipScroll];

    UIStackView *chipStack = [UIStackView new];
    chipStack.axis = UILayoutConstraintAxisHorizontal;
    chipStack.spacing = 8;
    chipStack.translatesAutoresizingMaskIntoConstraints = NO;
    [chipScroll addSubview:chipStack];

    for (NSUInteger i = 0; i < _areas.count; i++) {
        NSString *titleText = _areas[i];
        UIButton *chip = [UIButton buttonWithType:UIButtonTypeSystem];
        chip.tag = (NSInteger)i;
        [chip setTitle:titleText forState:UIControlStateNormal];
        chip.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
        chip.layer.cornerRadius = 15;
        chip.layer.cornerCurve = kCACornerCurveContinuous;
        chip.translatesAutoresizingMaskIntoConstraints = NO;

        CGFloat textWidth = [titleText sizeWithAttributes:@{ NSFontAttributeName: chip.titleLabel.font }].width;
        [chip.widthAnchor constraintEqualToConstant:ceil(textWidth) + 28.0].active = YES;
        [chip.heightAnchor constraintEqualToConstant:30.0].active = YES;

        [chip addTarget:self action:@selector(areaTapped:) forControlEvents:UIControlEventTouchUpInside];
        [chipStack addArrangedSubview:chip];
        [_areaButtons addObject:chip];
    }
    [self refreshChips];

    UILabel *deviceLabel = [UILabel new];
    deviceLabel.text = @"Attach iOS & app version";
    deviceLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.75];
    deviceLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightRegular];
    deviceLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:deviceLabel];

    _includeDeviceSwitch = [UISwitch new];
    _includeDeviceSwitch.on = YES;
    _includeDeviceSwitch.onTintColor = [UIColor systemGreenColor];
    _includeDeviceSwitch.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_includeDeviceSwitch];

    _attachMediaButton = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImage *camImg = [UIImage systemImageNamed:@"photo.badge.plus"];
    [_attachMediaButton setImage:camImg forState:UIControlStateNormal];
    [_attachMediaButton setTitle:@" Attach Photo / Video" forState:UIControlStateNormal];
    _attachMediaButton.tintColor = UIColor.whiteColor;
    [_attachMediaButton setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    _attachMediaButton.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    _attachMediaButton.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.12];
    _attachMediaButton.layer.cornerRadius = 12;
    _attachMediaButton.layer.cornerCurve = kCACornerCurveContinuous;
    _attachMediaButton.translatesAutoresizingMaskIntoConstraints = NO;
    [_attachMediaButton addTarget:self action:@selector(pickMediaTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_attachMediaButton];

    _previewContainer = [UIView new];
    _previewContainer.hidden = YES;
    _previewContainer.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_previewContainer];

    _previewImageView = [UIImageView new];
    _previewImageView.contentMode = UIViewContentModeScaleAspectFill;
    _previewImageView.clipsToBounds = YES;
    _previewImageView.layer.cornerRadius = 10;
    _previewImageView.layer.cornerCurve = kCACornerCurveContinuous;
    _previewImageView.translatesAutoresizingMaskIntoConstraints = NO;
    [_previewContainer addSubview:_previewImageView];

    _videoBadgeView = [UIImageView new];
    _videoBadgeView.image = [UIImage systemImageNamed:@"video.fill"];
    _videoBadgeView.tintColor = UIColor.whiteColor;
    _videoBadgeView.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.65];
    _videoBadgeView.layer.cornerRadius = 8;
    _videoBadgeView.clipsToBounds = YES;
    _videoBadgeView.hidden = YES;
    _videoBadgeView.translatesAutoresizingMaskIntoConstraints = NO;
    [_previewContainer addSubview:_videoBadgeView];

    UIButton *removeImgBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *xCfg = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIImageSymbolWeightBold];
    [removeImgBtn setImage:[UIImage systemImageNamed:@"xmark.circle.fill" withConfiguration:xCfg] forState:UIControlStateNormal];
    removeImgBtn.tintColor = UIColor.whiteColor;
    removeImgBtn.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.65];
    removeImgBtn.layer.cornerRadius = 11;
    removeImgBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [removeImgBtn addTarget:self action:@selector(removeMediaTapped) forControlEvents:UIControlEventTouchUpInside];
    [_previewContainer addSubview:removeImgBtn];

    _submitButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [_submitButton setTitle:@"Send to Email" forState:UIControlStateNormal];
    [_submitButton setTitleColor:UIColor.blackColor forState:UIControlStateNormal];
    _submitButton.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightBold];
    _submitButton.backgroundColor = [UIColor systemGreenColor];
    _submitButton.layer.cornerRadius = kSGActionHeight / 2;
    _submitButton.layer.cornerCurve = kCACornerCurveContinuous;
    _submitButton.translatesAutoresizingMaskIntoConstraints = NO;
    [_submitButton addTarget:self action:@selector(submitTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_submitButton];

    _statusLabel = [UILabel new];
    _statusLabel.textColor = [UIColor systemGreenColor];
    _statusLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    _statusLabel.textAlignment = NSTextAlignmentCenter;
    _statusLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_statusLabel];

    [NSLayoutConstraint activateConstraints:@[
        [_modeSwitch.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:64],
        [_modeSwitch.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:kSGSideMargin],
        [_modeSwitch.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-kSGSideMargin],

        [card.topAnchor constraintEqualToAnchor:_modeSwitch.bottomAnchor constant:16],
        [card.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:kSGSideMargin],
        [card.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-kSGSideMargin],
        [card.heightAnchor constraintEqualToConstant:175],

        [_titleField.topAnchor constraintEqualToAnchor:card.topAnchor constant:12],
        [_titleField.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14],
        [_titleField.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-14],

        [line.topAnchor constraintEqualToAnchor:_titleField.bottomAnchor constant:10],
        [line.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14],
        [line.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-14],
        [line.heightAnchor constraintEqualToConstant:1],

        [_detailsView.topAnchor constraintEqualToAnchor:line.bottomAnchor constant:8],
        [_detailsView.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:10],
        [_detailsView.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-10],
        [_detailsView.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-10],

        [_placeholderLabel.topAnchor constraintEqualToAnchor:_detailsView.topAnchor constant:8],
        [_placeholderLabel.leadingAnchor constraintEqualToAnchor:_detailsView.leadingAnchor constant:5],

        [chipScroll.topAnchor constraintEqualToAnchor:card.bottomAnchor constant:14],
        [chipScroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:kSGSideMargin],
        [chipScroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-kSGSideMargin],
        [chipScroll.heightAnchor constraintEqualToConstant:34],

        [chipStack.topAnchor constraintEqualToAnchor:chipScroll.topAnchor],
        [chipStack.bottomAnchor constraintEqualToAnchor:chipScroll.bottomAnchor],
        [chipStack.leadingAnchor constraintEqualToAnchor:chipScroll.leadingAnchor],
        [chipStack.trailingAnchor constraintEqualToAnchor:chipScroll.trailingAnchor],
        [chipStack.heightAnchor constraintEqualToAnchor:chipScroll.heightAnchor],

        [deviceLabel.topAnchor constraintEqualToAnchor:chipScroll.bottomAnchor constant:16],
        [deviceLabel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:kSGSideMargin],
        [_includeDeviceSwitch.centerYAnchor constraintEqualToAnchor:deviceLabel.centerYAnchor],
        [_includeDeviceSwitch.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-kSGSideMargin],

        [_attachMediaButton.topAnchor constraintEqualToAnchor:deviceLabel.bottomAnchor constant:16],
        [_attachMediaButton.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:kSGSideMargin],
        [_attachMediaButton.heightAnchor constraintEqualToConstant:40],
        [_attachMediaButton.widthAnchor constraintEqualToConstant:192],

        [_previewContainer.centerYAnchor constraintEqualToAnchor:_attachMediaButton.centerYAnchor],
        [_previewContainer.leadingAnchor constraintEqualToAnchor:_attachMediaButton.trailingAnchor constant:12],
        [_previewContainer.widthAnchor constraintEqualToConstant:44],
        [_previewContainer.heightAnchor constraintEqualToConstant:44],

        [_previewImageView.topAnchor constraintEqualToAnchor:_previewContainer.topAnchor],
        [_previewImageView.bottomAnchor constraintEqualToAnchor:_previewContainer.bottomAnchor],
        [_previewImageView.leadingAnchor constraintEqualToAnchor:_previewContainer.leadingAnchor],
        [_previewImageView.trailingAnchor constraintEqualToAnchor:_previewContainer.trailingAnchor],

        [_videoBadgeView.leadingAnchor constraintEqualToAnchor:_previewContainer.leadingAnchor constant:2],
        [_videoBadgeView.bottomAnchor constraintEqualToAnchor:_previewContainer.bottomAnchor constant:-2],
        [_videoBadgeView.widthAnchor constraintEqualToConstant:18],
        [_videoBadgeView.heightAnchor constraintEqualToConstant:16],

        [removeImgBtn.topAnchor constraintEqualToAnchor:_previewContainer.topAnchor constant:-4],
        [removeImgBtn.trailingAnchor constraintEqualToAnchor:_previewContainer.trailingAnchor constant:4],
        [removeImgBtn.widthAnchor constraintEqualToConstant:22],
        [removeImgBtn.heightAnchor constraintEqualToConstant:22],

        [_submitButton.topAnchor constraintEqualToAnchor:_attachMediaButton.bottomAnchor constant:22],
        [_submitButton.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:kSGSideMargin],
        [_submitButton.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-kSGSideMargin],
        [_submitButton.heightAnchor constraintEqualToConstant:kSGActionHeight],

        [_statusLabel.topAnchor constraintEqualToAnchor:_submitButton.bottomAnchor constant:10],
        [_statusLabel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:kSGSideMargin],
        [_statusLabel.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-kSGSideMargin],
    ]];
}

- (void)pickMediaTapped {
    PHPickerConfiguration *config = [[PHPickerConfiguration alloc] init];
    config.selectionLimit = 1;
    config.filter = [PHPickerFilter anyFilterMatchingSubfilters:@[
        [PHPickerFilter imagesFilter],
        [PHPickerFilter videosFilter]
    ]];
    PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:config];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)removeMediaTapped {
    _attachedImage = nil;
    _attachedVideoData = nil;
    _attachedVideoFileName = nil;
    _previewImageView.image = nil;
    _videoBadgeView.hidden = YES;
    _previewContainer.hidden = YES;
    [_attachMediaButton setTitle:@" Attach Photo / Video" forState:UIControlStateNormal];
}

- (UIImage *)thumbnailForVideoURL:(NSURL *)url {
    AVAsset *asset = [AVAsset assetWithURL:url];
    AVAssetImageGenerator *gen = [[AVAssetImageGenerator alloc] initWithAsset:asset];
    gen.appliesPreferredTrackTransform = YES;
    CMTime time = CMTimeMakeWithSeconds(0.1, 600);
    CGImageRef cgImg = [gen copyCGImageAtTime:time actualTime:NULL error:nil];
    if (!cgImg) return nil;
    UIImage *thumb = [UIImage imageWithCGImage:cgImg];
    CGImageRelease(cgImg);
    return thumb;
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    PHPickerResult *first = results.firstObject;
    if (!first) return;

    NSItemProvider *provider = first.itemProvider;
    NSString *movieType = UTTypeMovie.identifier;

    if ([provider hasItemConformingToTypeIdentifier:movieType]) {
        [provider loadFileRepresentationForTypeIdentifier:movieType completionHandler:^(NSURL * _Nullable url, NSError * _Nullable error) {
            if (!url || error) return;
            NSData *data = [NSData dataWithContentsOfURL:url];
            if (!data) return;
            UIImage *thumb = [self thumbnailForVideoURL:url];
            NSString *ext = url.pathExtension.length ? url.pathExtension : @"mp4";
            NSString *fname = [NSString stringWithFormat:@"recording.%@", ext];
            dispatch_async(dispatch_get_main_queue(), ^{
                self->_attachedImage = nil;
                self->_attachedVideoData = data;
                self->_attachedVideoFileName = fname;
                self->_previewImageView.image = thumb;
                self->_videoBadgeView.hidden = NO;
                self->_previewContainer.hidden = NO;
                [self->_attachMediaButton setTitle:@" Change Media" forState:UIControlStateNormal];
            });
        }];
        return;
    }

    if ([provider canLoadObjectOfClass:[UIImage class]]) {
        [provider loadObjectOfClass:[UIImage class] completionHandler:^(__kindof id<NSItemProviderReading> _Nullable object, NSError * _Nullable error) {
            if (![object isKindOfClass:[UIImage class]]) return;
            UIImage *img = (UIImage *)object;
            dispatch_async(dispatch_get_main_queue(), ^{
                self->_attachedVideoData = nil;
                self->_attachedVideoFileName = nil;
                self->_attachedImage = img;
                self->_previewImageView.image = img;
                self->_videoBadgeView.hidden = YES;
                self->_previewContainer.hidden = NO;
                [self->_attachMediaButton setTitle:@" Change Media" forState:UIControlStateNormal];
            });
        }];
    }
}

- (void)modeChanged {
    BOOL isBug = (_modeSwitch.selectedSegmentIndex == 0);
    _titleField.placeholder = isBug ? @"Bug title" : @"Feature idea";
    _placeholderLabel.text = isBug ? @"Steps to reproduce and what broke" : @"How it should work and where";
}

- (void)areaTapped:(UIButton *)sender {
    _selectedArea = sender.tag;
    [self refreshChips];
}

- (void)refreshChips {
    for (UIButton *chip in _areaButtons) {
        BOOL active = (chip.tag == _selectedArea);
        chip.backgroundColor = active ? UIColor.whiteColor : [UIColor colorWithWhite:1.0 alpha:0.12];
        [chip setTitleColor:(active ? UIColor.blackColor : UIColor.whiteColor) forState:UIControlStateNormal];
    }
}

- (void)textViewDidChange:(UITextView *)textView {
    _placeholderLabel.hidden = (textView.text.length > 0);
}

- (void)submitTapped {
    NSString *type = (_modeSwitch.selectedSegmentIndex == 0) ? @"BUG" : @"SUGGESTION";
    NSString *area = _areas[(NSUInteger)_selectedArea];
    NSString *summary = _titleField.text.length ? _titleField.text : @"Untitled";
    NSString *bodyText = _detailsView.text.length ? _detailsView.text : @"No extra details";

    NSString *subject = [NSString stringWithFormat:@"[Taurus %@] (%@) %@", type, area, summary];
    NSMutableString *report = [NSMutableString stringWithFormat:@"Type: %@\nArea: %@\nSummary: %@\n\n%@", type, area, summary, bodyText];
    if (_includeDeviceSwitch.isOn) {
        NSString *appVer = NSBundle.mainBundle.infoDictionary[@"CFBundleShortVersionString"] ?: @"?";
        NSString *iosVer = UIDevice.currentDevice.systemVersion ?: @"?";
        NSString *model = UIDevice.currentDevice.model ?: @"?";
        [report appendFormat:@"\n\nDevice: %@ | iOS %@ | Spotify %@", model, iosVer, appVer];
    }

    UIPasteboard.generalPasteboard.string = report;

    if ([MFMailComposeViewController canSendMail]) {
        MFMailComposeViewController *mail = [MFMailComposeViewController new];
        mail.mailComposeDelegate = self;
        [mail setToRecipients:@[ kSGFeedbackRecipientEmail ]];
        [mail setSubject:subject];
        [mail setMessageBody:report isHTML:NO];
        if (_attachedVideoData) {
            [mail addAttachmentData:_attachedVideoData mimeType:@"video/mp4" fileName:(_attachedVideoFileName ?: @"recording.mp4")];
        } else if (_attachedImage) {
            NSData *jpegData = UIImageJPEGRepresentation(_attachedImage, 0.85);
            if (jpegData) {
                [mail addAttachmentData:jpegData mimeType:@"image/jpeg" fileName:@"screenshot.jpg"];
            }
        }
        [self presentViewController:mail animated:YES completion:nil];
        _statusLabel.text = @"Opening Mail compose";
        return;
    }

    if (_attachedImage) {
        UIPasteboard.generalPasteboard.image = _attachedImage;
    }
    NSString *encodedSubject = [subject stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLQueryAllowedCharacterSet] ?: @"";
    NSString *encodedBody = [report stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLQueryAllowedCharacterSet] ?: @"";
    NSURL *mailtoURL = [NSURL URLWithString:[NSString stringWithFormat:@"mailto:%@?subject=%@&body=%@", kSGFeedbackRecipientEmail, encodedSubject, encodedBody]];
    if (mailtoURL && [UIApplication.sharedApplication canOpenURL:mailtoURL]) {
        [UIApplication.sharedApplication openURL:mailtoURL options:@{} completionHandler:nil];
        _statusLabel.text = _attachedImage ? @"Opened mail app image copied" : @"Copied & opened mail app";
    } else {
        _statusLabel.text = @"Copied report no mail app configured";
    }
}

- (void)mailComposeController:(MFMailComposeViewController *)controller didFinishWithResult:(MFMailComposeResult)result error:(NSError *)error {
    [controller dismissViewControllerAnimated:YES completion:nil];
    if (error) {
        _statusLabel.text = @"Mail error report copied to clipboard";
    } else if (result == MFMailComposeResultSent) {
        _statusLabel.text = @"Sent to isnotspotify@gmail.com";
    } else if (result == MFMailComposeResultSaved) {
        _statusLabel.text = @"Saved to mail drafts report copied";
    } else {
        _statusLabel.text = @"Report copied to clipboard";
    }
}

@end