/*
 *  Copyright 2015 The WebRTC Project Authors. All rights reserved.
 */

#import "CallView.h"

#import <AVFoundation/AVFoundation.h>
#import <math.h>
#import <WebRTC/RTCMTLVideoView.h>
#import <floo-ios/floo_proxy.h>

#import "MAXUtils.h"

static CGFloat const kLocalPreviewWidth = 120.0;
static CGFloat const kLocalPreviewHeight = 160.0;
static CGFloat const kLocalPreviewMargin = 12.0;
static CGFloat const kControlBarBottomPadding = 20.0;
static CGFloat const kControlBarHorizontalInset = 20.0;
static CGFloat const kControlBarCornerRadius = 30.0;
static CGFloat const kControlBarContentInset = 14.0;
static CGFloat const kControlBarMinHeight = 84.0;
static CGFloat const kButtonSize = 52.0;
static CGFloat const kEndCallButtonSize = 56.0;
static CGFloat const kTopGradientHeight = 180.0;
static CGFloat const kBottomGradientHeight = 260.0;
static CGFloat const kStatusDotSize = 10.0;
static CGFloat const kStatusDotSpacing = 12.0;
static CGFloat const kRemoteAvatarSize = 180.0;
static CGFloat const kRemoteAvatarRingSize = 204.0;
static CGFloat const kRemotePlaceholderAvatarSize = 132.0;
static CGFloat const kRemotePlaceholderAvatarRingSize = 150.0;

static BOOL CallViewCGFloatIsFinite(CGFloat value) {
    return isfinite((double)value);
}

static CGFloat CallViewFiniteCGFloatOr(CGFloat value, CGFloat fallback) {
    return CallViewCGFloatIsFinite(value) ? value : fallback;
}

static BOOL CallViewCGRectIsFinite(CGRect rect) {
    return CallViewCGFloatIsFinite(CGRectGetMinX(rect)) &&
           CallViewCGFloatIsFinite(CGRectGetMinY(rect)) &&
           CallViewCGFloatIsFinite(CGRectGetWidth(rect)) &&
           CallViewCGFloatIsFinite(CGRectGetHeight(rect));
}

static UIEdgeInsets CallViewFiniteInsets(UIEdgeInsets insets) {
    return UIEdgeInsetsMake(CallViewFiniteCGFloatOr(insets.top, 0.0),
                            CallViewFiniteCGFloatOr(insets.left, 0.0),
                            CallViewFiniteCGFloatOr(insets.bottom, 0.0),
                            CallViewFiniteCGFloatOr(insets.right, 0.0));
}

@interface CallView () <RTCVideoViewDelegate, UIGestureRecognizerDelegate>
@property (nonatomic, strong, readwrite) UILabel *statusLabel;
@property (nonatomic, strong, readwrite) UIView *localVideoView;
@property (nonatomic, strong, readwrite) UIView *remoteVideoView;
@property (nonatomic, strong) BMXRosterItem *currentRoster;
@property (nonatomic, strong) UIView *topOverlayView;
@property (nonatomic, strong) UIView *bottomOverlayView;
@property (nonatomic, strong) CAGradientLayer *topGradientLayer;
@property (nonatomic, strong) CAGradientLayer *bottomGradientLayer;
@property (nonatomic, strong) UIView *foregroundIdentityView;
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UILabel *durationLabel;
@property (nonatomic, strong) UIStackView *statusDotsView;
@property (nonatomic, strong) NSArray<UIView *> *statusDotViews;
@property (nonatomic, strong) UIView *remoteImageRingView;
@property (nonatomic, strong) CAShapeLayer *remoteImageOuterRingLayer;
@property (nonatomic, strong) CAShapeLayer *remoteImageInnerRingLayer;
@property (nonatomic, strong) UIImageView *remoteImageView;
@property (nonatomic, strong) UIView *remotePlaceholderView;
@property (nonatomic, strong) UIImageView *remotePlaceholderBackgroundView;
@property (nonatomic, strong) UIVisualEffectView *remotePlaceholderBlurView;
@property (nonatomic, strong) UIView *remoteForegroundRingView;
@property (nonatomic, strong) CAShapeLayer *remoteForegroundOuterRingLayer;
@property (nonatomic, strong) CAShapeLayer *remoteForegroundInnerRingLayer;
@property (nonatomic, strong) UIImageView *remoteForegroundImageView;
@property (nonatomic, strong) UIView *localPlaceholderView;
@property (nonatomic, strong) UIImageView *localPlaceholderBackgroundView;
@property (nonatomic, strong) UIVisualEffectView *localPlaceholderBlurView;
@property (nonatomic, strong) UIImageView *myImageView;
@property (nonatomic, strong) UIVisualEffectView *controlBarView;
@property (nonatomic, strong) UIStackView *controlStackView;
@property (nonatomic, strong) UIButton *flipCameraButton;
@property (nonatomic, strong) UIButton *micButton;
@property (nonatomic, strong) UIButton *speakerButton;
@property (nonatomic, strong) UIButton *cameraButton;
@property (nonatomic, strong) UIButton *hangupButton;
@property (nonatomic, strong) UIButton *answerButton;
@property (nonatomic, strong) NSLayoutConstraint *localPreviewLeadingConstraint;
@property (nonatomic, strong) NSLayoutConstraint *localPreviewTopConstraint;
@property (nonatomic, strong) NSLayoutConstraint *remotePreviewLeadingConstraint;
@property (nonatomic, strong) NSLayoutConstraint *remotePreviewTopConstraint;
@property (nonatomic, strong) NSArray<NSLayoutConstraint *> *localPreviewConstraints;
@property (nonatomic, strong) NSArray<NSLayoutConstraint *> *localFullscreenConstraints;
@property (nonatomic, strong) NSArray<NSLayoutConstraint *> *remotePreviewConstraints;
@property (nonatomic, strong) NSArray<NSLayoutConstraint *> *remoteFullscreenConstraints;
@property (nonatomic, strong) NSLayoutConstraint *controlBarBottomConstraint;
@property (nonatomic, strong) NSLayoutConstraint *remoteForegroundRingWidthConstraint;
@property (nonatomic, strong) NSLayoutConstraint *remoteForegroundRingHeightConstraint;
@property (nonatomic, strong) NSLayoutConstraint *remoteForegroundImageWidthConstraint;
@property (nonatomic, strong) NSLayoutConstraint *remoteForegroundImageHeightConstraint;
@property (nonatomic, strong) NSArray<UITapGestureRecognizer *> *localPreviewDoubleTapGestures;
@property (nonatomic, strong) NSArray<UITapGestureRecognizer *> *remotePreviewDoubleTapGestures;
@property (nonatomic, assign) BOOL cameraOn;
@property (nonatomic, assign) BOOL remoteVideoEnabled;
@property (nonatomic, assign) BOOL micOn;
@property (nonatomic, assign) BOOL speakerOn;
@property (nonatomic, assign) BOOL didApplyInitialPreviewPosition;
@property (nonatomic, assign) CGSize remoteVideoSize;
@property (nonatomic, assign) long duration;
@property (nonatomic, strong) NSTimer *timer;
@property (nonatomic, strong) NSTimer *statusAnimationTimer;
@property (nonatomic, assign) NSInteger statusAnimationStep;
@property (nonatomic, assign) BOOL controlsHidden;
@property (nonatomic, assign) BOOL localVideoFullscreenDuringCall;
@property (nonatomic, assign) BOOL isEndingCall;
@property (nonatomic, assign) BOOL isAnsweringCall;
@end

@implementation CallView

- (instancetype)initWithFrame:(CGRect)frame
                     isCaller:(BOOL)isCaller
                     hasVideo:(BOOL)hasVideo
                currentRoster:(BMXRosterItem *)roster {
    self = [super initWithFrame:frame];
    if (!self) {
        return nil;
    }

    _isCaller = isCaller;
    _hasVideo = hasVideo;
    _isConnected = NO;
    _currentRoster = roster;
    _cameraOn = hasVideo;
    _remoteVideoEnabled = YES;
    _micOn = YES;
    _speakerOn = YES;
    _controlsHidden = NO;
    _localVideoFullscreenDuringCall = NO;
    _remoteVideoSize = CGSizeMake(360.0, 640.0);

    [self configureViewHierarchy];
    [self configureAppearance];
    [self configureConstraints];
    [self configureGestures];
    [self updateRemoteAvatarImage:[UIImage imageNamed:@"profileavatar"]];
    [self updateLocalAvatarImage:[UIImage imageNamed:@"profileavatar"]];
    [self configureStaticContent];
    [self loadSelfAvatar];
    [self updateControlsForCurrentState];
    return self;
}

- (void)dealloc {
    [_timer invalidate];
    [_statusAnimationTimer invalidate];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    self.topGradientLayer.frame = self.topOverlayView.bounds;
    self.bottomGradientLayer.frame = self.bottomOverlayView.bounds;
    [self updateAvatarRingLayersForView:self.remoteImageRingView
                             outerLayer:self.remoteImageOuterRingLayer
                             innerLayer:self.remoteImageInnerRingLayer];
    [self updateAvatarRingLayersForView:self.remoteForegroundRingView
                             outerLayer:self.remoteForegroundOuterRingLayer
                             innerLayer:self.remoteForegroundInnerRingLayer];
    if (!self.didApplyInitialPreviewPosition) {
        CGRect safeFrame = [self safeAreaFrame];
        CGPoint origin = CGPointMake(CGRectGetMaxX(safeFrame) - kLocalPreviewWidth - kLocalPreviewMargin,
                                     CGRectGetMinY(safeFrame) + kLocalPreviewMargin);
        [self updateLocalPreviewOrigin:[self clampedOriginForPreview:origin]];
        [self updateRemotePreviewOrigin:[self defaultRemotePreviewOrigin]];
        self.didApplyInitialPreviewPosition = YES;
    } else if (self.localPreviewConstraints.firstObject.active || self.remotePreviewConstraints.firstObject.active) {
        [self updateLocalPreviewOrigin:[self clampedOriginForPreview:CGPointMake(self.localPreviewLeadingConstraint.constant,
                                                                                 self.localPreviewTopConstraint.constant)]];
        [self updateRemotePreviewOrigin:[self clampedOriginForPreview:CGPointMake(self.remotePreviewLeadingConstraint.constant,
                                                                                  self.remotePreviewTopConstraint.constant)]];
    }
}

#pragma mark - Public

- (void)setConnected:(BOOL)isConnected {
    _isConnected = isConnected;
    self.controlsHidden = NO;
    self.localVideoFullscreenDuringCall = NO;
    if (isConnected) {
        self.isAnsweringCall = NO;
        [self setButton:self.hangupButton interactionEnabled:YES];
        [self setButton:self.answerButton interactionEnabled:YES];
        [self setButton:self.flipCameraButton interactionEnabled:YES];
        [self setButton:self.micButton interactionEnabled:YES];
        [self setButton:self.speakerButton interactionEnabled:YES];
        [self setButton:self.cameraButton interactionEnabled:YES];
        [self stopStatusAnimation];
        self.duration = 0;
        self.durationLabel.text = @"00:00";
        [self.timer invalidate];
        __weak typeof(self) weakSelf = self;
        self.timer = [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer * _Nonnull timer) {
            weakSelf.duration += 1;
            weakSelf.durationLabel.text = [NSString stringWithFormat:@"%02ld:%02ld", weakSelf.duration / 60, weakSelf.duration % 60];
        }];
    } else {
        [self.timer invalidate];
        self.timer = nil;
        self.durationLabel.text = @"";
        [self startStatusAnimation];
    }
    [self updateControlsForCurrentState];
}

- (void)showVideo:(BOOL)show {
    self.remoteVideoEnabled = show;
    [self updateControlsForCurrentState];
}

- (void)setSpeakerEnabled:(BOOL)enabled {
    self.speakerOn = enabled;
    [self updateSpeakerButtonAppearance];
}

- (void)setButton:(UIButton *)button interactionEnabled:(BOOL)enabled {
    button.enabled = enabled;
    button.userInteractionEnabled = enabled;
    button.alpha = enabled ? 1.0 : 0.45;
}

- (BOOL)beginTerminalActionForButton:(UIButton *)button {
    if (self.isEndingCall || self.isAnsweringCall || !button.enabled) {
        return NO;
    }
    [self setButton:self.hangupButton interactionEnabled:NO];
    [self setButton:self.answerButton interactionEnabled:NO];
    button.alpha = 0.45;
    return YES;
}

#pragma mark - Setup

- (void)configureViewHierarchy {
    self.backgroundColor = [UIColor blackColor];

    self.remoteVideoView = self.hasVideo ? [[RTCMTLVideoView alloc] initWithFrame:CGRectZero] : [[UIView alloc] initWithFrame:CGRectZero];
    if ([self.remoteVideoView isKindOfClass:[RTCMTLVideoView class]]) {
        ((RTCMTLVideoView *)self.remoteVideoView).delegate = self;
    }
    self.remoteVideoView.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:self.remoteVideoView];

    self.remotePlaceholderView = [[UIView alloc] init];
    self.remotePlaceholderView.translatesAutoresizingMaskIntoConstraints = NO;
    self.remotePlaceholderView.clipsToBounds = YES;
    [self addSubview:self.remotePlaceholderView];

    self.remotePlaceholderBackgroundView = [[UIImageView alloc] init];
    self.remotePlaceholderBackgroundView.translatesAutoresizingMaskIntoConstraints = NO;
    self.remotePlaceholderBackgroundView.contentMode = UIViewContentModeScaleAspectFill;
    [self.remotePlaceholderView addSubview:self.remotePlaceholderBackgroundView];

    self.remotePlaceholderBlurView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleLight]];
    self.remotePlaceholderBlurView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.remotePlaceholderView addSubview:self.remotePlaceholderBlurView];

    self.remoteForegroundRingView = [[UIView alloc] init];
    self.remoteForegroundRingView.translatesAutoresizingMaskIntoConstraints = NO;
    self.remoteForegroundRingView.userInteractionEnabled = NO;
    [self.remotePlaceholderView addSubview:self.remoteForegroundRingView];

    self.remoteForegroundImageView = [[UIImageView alloc] init];
    self.remoteForegroundImageView.translatesAutoresizingMaskIntoConstraints = NO;
    self.remoteForegroundImageView.contentMode = UIViewContentModeScaleAspectFill;
    self.remoteForegroundImageView.layer.cornerRadius = kRemotePlaceholderAvatarSize / 2.0;
    self.remoteForegroundImageView.layer.masksToBounds = YES;
    [self.remotePlaceholderView addSubview:self.remoteForegroundImageView];

    self.localVideoView = [[UIView alloc] init];
    self.localVideoView.translatesAutoresizingMaskIntoConstraints = NO;
    self.localVideoView.layer.cornerRadius = 12.0;
    self.localVideoView.layer.masksToBounds = YES;
    self.localVideoView.layer.borderWidth = 1.0;
    self.localVideoView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.2].CGColor;
    [self addSubview:self.localVideoView];

    self.localPlaceholderView = [[UIView alloc] init];
    self.localPlaceholderView.translatesAutoresizingMaskIntoConstraints = NO;
    self.localPlaceholderView.layer.cornerRadius = 12.0;
    self.localPlaceholderView.layer.masksToBounds = YES;
    self.localPlaceholderView.layer.borderWidth = 1.0;
    self.localPlaceholderView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.2].CGColor;
    [self addSubview:self.localPlaceholderView];

    self.localPlaceholderBackgroundView = [[UIImageView alloc] init];
    self.localPlaceholderBackgroundView.translatesAutoresizingMaskIntoConstraints = NO;
    self.localPlaceholderBackgroundView.contentMode = UIViewContentModeScaleAspectFill;
    [self.localPlaceholderView addSubview:self.localPlaceholderBackgroundView];

    self.localPlaceholderBlurView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleLight]];
    self.localPlaceholderBlurView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.localPlaceholderView addSubview:self.localPlaceholderBlurView];

    self.myImageView = [[UIImageView alloc] init];
    self.myImageView.translatesAutoresizingMaskIntoConstraints = NO;
    self.myImageView.contentMode = UIViewContentModeScaleAspectFill;
    self.myImageView.layer.cornerRadius = 24.0;
    self.myImageView.layer.masksToBounds = YES;
    [self.localPlaceholderView addSubview:self.myImageView];

    self.topOverlayView = [[UIView alloc] init];
    self.topOverlayView.translatesAutoresizingMaskIntoConstraints = NO;
    self.topOverlayView.userInteractionEnabled = NO;
    [self addSubview:self.topOverlayView];

    self.bottomOverlayView = [[UIView alloc] init];
    self.bottomOverlayView.translatesAutoresizingMaskIntoConstraints = NO;
    self.bottomOverlayView.userInteractionEnabled = NO;
    [self addSubview:self.bottomOverlayView];

    self.foregroundIdentityView = [[UIView alloc] init];
    self.foregroundIdentityView.translatesAutoresizingMaskIntoConstraints = NO;
    self.foregroundIdentityView.userInteractionEnabled = NO;
    [self addSubview:self.foregroundIdentityView];

    self.remoteImageRingView = [[UIView alloc] init];
    self.remoteImageRingView.translatesAutoresizingMaskIntoConstraints = NO;
    self.remoteImageRingView.userInteractionEnabled = NO;
    [self.foregroundIdentityView addSubview:self.remoteImageRingView];

    self.remoteImageView = [[UIImageView alloc] init];
    self.remoteImageView.translatesAutoresizingMaskIntoConstraints = NO;
    self.remoteImageView.contentMode = UIViewContentModeScaleAspectFill;
    self.remoteImageView.layer.cornerRadius = kRemoteAvatarSize / 2.0;
    self.remoteImageView.layer.masksToBounds = YES;
    [self.foregroundIdentityView addSubview:self.remoteImageView];

    self.nameLabel = [[UILabel alloc] init];
    self.nameLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.foregroundIdentityView addSubview:self.nameLabel];

    self.statusDotsView = [[UIStackView alloc] init];
    self.statusDotsView.translatesAutoresizingMaskIntoConstraints = NO;
    self.statusDotsView.axis = UILayoutConstraintAxisHorizontal;
    self.statusDotsView.alignment = UIStackViewAlignmentCenter;
    self.statusDotsView.distribution = UIStackViewDistributionEqualSpacing;
    self.statusDotsView.spacing = kStatusDotSpacing;
    [self.foregroundIdentityView addSubview:self.statusDotsView];

    NSMutableArray<UIView *> *statusDots = [NSMutableArray arrayWithCapacity:3];
    for (NSInteger index = 0; index < 3; index++) {
        UIView *dotView = [[UIView alloc] init];
        dotView.translatesAutoresizingMaskIntoConstraints = NO;
        dotView.backgroundColor = [UIColor whiteColor];
        dotView.layer.cornerRadius = kStatusDotSize / 2.0;
        dotView.alpha = 0.28;
        [self.statusDotsView addArrangedSubview:dotView];
        [NSLayoutConstraint activateConstraints:@[
            [dotView.widthAnchor constraintEqualToConstant:kStatusDotSize],
            [dotView.heightAnchor constraintEqualToConstant:kStatusDotSize]
        ]];
        [statusDots addObject:dotView];
    }
    self.statusDotViews = statusDots.copy;

    self.durationLabel = [[UILabel alloc] init];
    self.durationLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.topOverlayView addSubview:self.durationLabel];

    self.statusLabel = [[UILabel alloc] init];
    self.statusLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.foregroundIdentityView addSubview:self.statusLabel];

    self.controlBarView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark]];
    self.controlBarView.translatesAutoresizingMaskIntoConstraints = NO;
    self.controlBarView.layer.cornerRadius = kControlBarCornerRadius;
    self.controlBarView.layer.cornerCurve = kCACornerCurveContinuous;
    self.controlBarView.clipsToBounds = YES;
    [self addSubview:self.controlBarView];

    self.controlStackView = [[UIStackView alloc] init];
    self.controlStackView.translatesAutoresizingMaskIntoConstraints = NO;
    self.controlStackView.axis = UILayoutConstraintAxisHorizontal;
    self.controlStackView.alignment = UIStackViewAlignmentCenter;
    self.controlStackView.distribution = UIStackViewDistributionEqualSpacing;
    [self.controlBarView.contentView addSubview:self.controlStackView];

    self.flipCameraButton = [self circularControlButtonWithSymbol:@"camera.rotate.fill" action:@selector(onCamerasSwitch:)];
    self.micButton = [self circularControlButtonWithSymbol:@"mic.fill" action:@selector(onSwitchMic:)];
    self.speakerButton = [self circularControlButtonWithSymbol:@"speaker.wave.3.fill" action:@selector(onSwitchSoundOutputDevice:)];
    self.cameraButton = [self circularControlButtonWithSymbol:@"video.fill" action:@selector(onCamera:)];
    self.hangupButton = [self circularControlButtonWithSymbol:@"phone.down.fill" action:@selector(onHangup:)];
    self.answerButton = [self circularControlButtonWithSymbol:@"phone.fill" action:@selector(onAnswer:)];

    [self.controlStackView addArrangedSubview:self.flipCameraButton];
    [self.controlStackView addArrangedSubview:self.micButton];
    [self.controlStackView addArrangedSubview:self.hangupButton];
    [self.controlStackView addArrangedSubview:self.speakerButton];
    [self.controlStackView addArrangedSubview:self.cameraButton];
    [self.controlStackView addArrangedSubview:self.answerButton];
}

- (void)configureAppearance {
    self.remoteVideoView.backgroundColor = [UIColor blackColor];
    self.localVideoView.backgroundColor = [UIColor colorWithWhite:0.18 alpha:1.0];
    self.localPlaceholderView.backgroundColor = [UIColor colorWithWhite:0.18 alpha:1.0];

    self.nameLabel.textColor = [UIColor whiteColor];
    self.nameLabel.font = [UIFont systemFontOfSize:24.0 weight:UIFontWeightSemibold];
    self.nameLabel.textAlignment = NSTextAlignmentCenter;

    self.durationLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.92];
    self.durationLabel.font = [UIFont monospacedDigitSystemFontOfSize:16.0 weight:UIFontWeightMedium];
    self.durationLabel.textAlignment = NSTextAlignmentCenter;

    self.statusLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.88];
    self.statusLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightRegular];
    self.statusLabel.textAlignment = NSTextAlignmentCenter;
    self.statusLabel.numberOfLines = 2;

    self.remoteImageView.layer.borderWidth = 1.0;
    self.remoteImageView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.16].CGColor;
    self.remoteForegroundImageView.layer.borderWidth = 1.0;
    self.remoteForegroundImageView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.16].CGColor;

    self.remoteImageOuterRingLayer = [self avatarRingLayerWithColor:[UIColor colorWithRed:0.71 green:0.90 blue:0.73 alpha:0.95]];
    self.remoteImageInnerRingLayer = [self avatarRingLayerWithColor:[UIColor colorWithRed:0.14 green:0.47 blue:0.24 alpha:0.98]];
    [self.remoteImageRingView.layer addSublayer:self.remoteImageOuterRingLayer];
    [self.remoteImageRingView.layer addSublayer:self.remoteImageInnerRingLayer];
    self.remoteForegroundOuterRingLayer = [self avatarRingLayerWithColor:[UIColor colorWithRed:0.71 green:0.90 blue:0.73 alpha:0.95]];
    self.remoteForegroundInnerRingLayer = [self avatarRingLayerWithColor:[UIColor colorWithRed:0.14 green:0.47 blue:0.24 alpha:0.98]];
    [self.remoteForegroundRingView.layer addSublayer:self.remoteForegroundOuterRingLayer];
    [self.remoteForegroundRingView.layer addSublayer:self.remoteForegroundInnerRingLayer];

    self.topGradientLayer = [CAGradientLayer layer];
    self.topGradientLayer.colors = @[
        (__bridge id)[UIColor colorWithWhite:0.0 alpha:0.72].CGColor,
        (__bridge id)[UIColor colorWithWhite:0.0 alpha:0.0].CGColor
    ];
    self.topGradientLayer.startPoint = CGPointMake(0.5, 0.0);
    self.topGradientLayer.endPoint = CGPointMake(0.5, 1.0);
    [self.topOverlayView.layer insertSublayer:self.topGradientLayer atIndex:0];

    self.bottomGradientLayer = [CAGradientLayer layer];
    self.bottomGradientLayer.colors = @[
        (__bridge id)[UIColor colorWithWhite:0.0 alpha:0.0].CGColor,
        (__bridge id)[UIColor colorWithWhite:0.0 alpha:0.84].CGColor
    ];
    self.bottomGradientLayer.startPoint = CGPointMake(0.5, 0.0);
    self.bottomGradientLayer.endPoint = CGPointMake(0.5, 1.0);
    [self.bottomOverlayView.layer insertSublayer:self.bottomGradientLayer atIndex:0];

    [self applyFilledConfigurationToButton:self.flipCameraButton symbol:@"camera.rotate.fill"];
    [self applyFilledConfigurationToButton:self.micButton symbol:@"mic.fill"];
    [self applyFilledConfigurationToButton:self.speakerButton symbol:@"speaker.wave.3.fill"];
    [self applyFilledConfigurationToButton:self.cameraButton symbol:@"video.fill"];
    [self applyFilledConfigurationToButton:self.answerButton symbol:@"phone.fill"];
    [self applyEndCallConfiguration];
}

- (void)configureConstraints {
    UILayoutGuide *safeGuide = self.safeAreaLayoutGuide;

    self.localPreviewLeadingConstraint = [self.localVideoView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor];
    self.localPreviewTopConstraint = [self.localVideoView.topAnchor constraintEqualToAnchor:self.topAnchor];
    self.remotePreviewLeadingConstraint = [self.remoteVideoView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor];
    self.remotePreviewTopConstraint = [self.remoteVideoView.topAnchor constraintEqualToAnchor:self.topAnchor];
    self.remoteForegroundRingWidthConstraint = [self.remoteForegroundRingView.widthAnchor constraintEqualToConstant:kRemotePlaceholderAvatarRingSize];
    self.remoteForegroundRingHeightConstraint = [self.remoteForegroundRingView.heightAnchor constraintEqualToConstant:kRemotePlaceholderAvatarRingSize];
    self.remoteForegroundImageWidthConstraint = [self.remoteForegroundImageView.widthAnchor constraintEqualToConstant:kRemotePlaceholderAvatarSize];
    self.remoteForegroundImageHeightConstraint = [self.remoteForegroundImageView.heightAnchor constraintEqualToConstant:kRemotePlaceholderAvatarSize];

    self.controlBarBottomConstraint = [self.controlBarView.bottomAnchor constraintEqualToAnchor:safeGuide.bottomAnchor constant:-kControlBarBottomPadding];
    self.localFullscreenConstraints = @[
        [self.localVideoView.topAnchor constraintEqualToAnchor:self.topAnchor],
        [self.localVideoView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [self.localVideoView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [self.localVideoView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor]
    ];
    self.localPreviewConstraints = @[
        self.localPreviewLeadingConstraint,
        self.localPreviewTopConstraint,
        [self.localVideoView.widthAnchor constraintEqualToConstant:kLocalPreviewWidth],
        [self.localVideoView.heightAnchor constraintEqualToConstant:kLocalPreviewHeight],
        [self.localVideoView.trailingAnchor constraintLessThanOrEqualToAnchor:safeGuide.trailingAnchor constant:-kLocalPreviewMargin],
        [self.localVideoView.bottomAnchor constraintLessThanOrEqualToAnchor:safeGuide.bottomAnchor constant:-kLocalPreviewMargin],
        [self.localVideoView.leadingAnchor constraintGreaterThanOrEqualToAnchor:safeGuide.leadingAnchor constant:kLocalPreviewMargin],
        [self.localVideoView.topAnchor constraintGreaterThanOrEqualToAnchor:safeGuide.topAnchor constant:kLocalPreviewMargin]
    ];
    self.remoteFullscreenConstraints = @[
        [self.remoteVideoView.topAnchor constraintEqualToAnchor:self.topAnchor],
        [self.remoteVideoView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [self.remoteVideoView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [self.remoteVideoView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor]
    ];
    self.remotePreviewConstraints = @[
        self.remotePreviewLeadingConstraint,
        self.remotePreviewTopConstraint,
        [self.remoteVideoView.widthAnchor constraintEqualToConstant:kLocalPreviewWidth],
        [self.remoteVideoView.heightAnchor constraintEqualToConstant:kLocalPreviewHeight],
        [self.remoteVideoView.trailingAnchor constraintLessThanOrEqualToAnchor:safeGuide.trailingAnchor constant:-kLocalPreviewMargin],
        [self.remoteVideoView.bottomAnchor constraintLessThanOrEqualToAnchor:safeGuide.bottomAnchor constant:-kLocalPreviewMargin],
        [self.remoteVideoView.leadingAnchor constraintGreaterThanOrEqualToAnchor:safeGuide.leadingAnchor constant:kLocalPreviewMargin],
        [self.remoteVideoView.topAnchor constraintGreaterThanOrEqualToAnchor:safeGuide.topAnchor constant:kLocalPreviewMargin]
    ];
    [NSLayoutConstraint activateConstraints:self.localPreviewConstraints];
    [NSLayoutConstraint activateConstraints:self.remoteFullscreenConstraints];

    [NSLayoutConstraint activateConstraints:@[
        [self.remotePlaceholderView.topAnchor constraintEqualToAnchor:self.remoteVideoView.topAnchor],
        [self.remotePlaceholderView.leadingAnchor constraintEqualToAnchor:self.remoteVideoView.leadingAnchor],
        [self.remotePlaceholderView.trailingAnchor constraintEqualToAnchor:self.remoteVideoView.trailingAnchor],
        [self.remotePlaceholderView.bottomAnchor constraintEqualToAnchor:self.remoteVideoView.bottomAnchor],

        [self.remotePlaceholderBackgroundView.topAnchor constraintEqualToAnchor:self.remotePlaceholderView.topAnchor],
        [self.remotePlaceholderBackgroundView.leadingAnchor constraintEqualToAnchor:self.remotePlaceholderView.leadingAnchor],
        [self.remotePlaceholderBackgroundView.trailingAnchor constraintEqualToAnchor:self.remotePlaceholderView.trailingAnchor],
        [self.remotePlaceholderBackgroundView.bottomAnchor constraintEqualToAnchor:self.remotePlaceholderView.bottomAnchor],

        [self.remotePlaceholderBlurView.topAnchor constraintEqualToAnchor:self.remotePlaceholderView.topAnchor],
        [self.remotePlaceholderBlurView.leadingAnchor constraintEqualToAnchor:self.remotePlaceholderView.leadingAnchor],
        [self.remotePlaceholderBlurView.trailingAnchor constraintEqualToAnchor:self.remotePlaceholderView.trailingAnchor],
        [self.remotePlaceholderBlurView.bottomAnchor constraintEqualToAnchor:self.remotePlaceholderView.bottomAnchor],

        [self.remoteForegroundRingView.centerXAnchor constraintEqualToAnchor:self.remotePlaceholderView.centerXAnchor],
        [self.remoteForegroundRingView.centerYAnchor constraintEqualToAnchor:self.remotePlaceholderView.centerYAnchor],
        self.remoteForegroundRingWidthConstraint,
        self.remoteForegroundRingHeightConstraint,

        [self.remoteForegroundImageView.centerXAnchor constraintEqualToAnchor:self.remoteForegroundRingView.centerXAnchor],
        [self.remoteForegroundImageView.centerYAnchor constraintEqualToAnchor:self.remoteForegroundRingView.centerYAnchor],
        self.remoteForegroundImageWidthConstraint,
        self.remoteForegroundImageHeightConstraint,

        [self.localPlaceholderView.topAnchor constraintEqualToAnchor:self.localVideoView.topAnchor],
        [self.localPlaceholderView.leadingAnchor constraintEqualToAnchor:self.localVideoView.leadingAnchor],
        [self.localPlaceholderView.trailingAnchor constraintEqualToAnchor:self.localVideoView.trailingAnchor],
        [self.localPlaceholderView.bottomAnchor constraintEqualToAnchor:self.localVideoView.bottomAnchor],

        [self.localPlaceholderBackgroundView.topAnchor constraintEqualToAnchor:self.localPlaceholderView.topAnchor],
        [self.localPlaceholderBackgroundView.leadingAnchor constraintEqualToAnchor:self.localPlaceholderView.leadingAnchor],
        [self.localPlaceholderBackgroundView.trailingAnchor constraintEqualToAnchor:self.localPlaceholderView.trailingAnchor],
        [self.localPlaceholderBackgroundView.bottomAnchor constraintEqualToAnchor:self.localPlaceholderView.bottomAnchor],

        [self.localPlaceholderBlurView.topAnchor constraintEqualToAnchor:self.localPlaceholderView.topAnchor],
        [self.localPlaceholderBlurView.leadingAnchor constraintEqualToAnchor:self.localPlaceholderView.leadingAnchor],
        [self.localPlaceholderBlurView.trailingAnchor constraintEqualToAnchor:self.localPlaceholderView.trailingAnchor],
        [self.localPlaceholderBlurView.bottomAnchor constraintEqualToAnchor:self.localPlaceholderView.bottomAnchor],

        [self.myImageView.centerXAnchor constraintEqualToAnchor:self.localPlaceholderView.centerXAnchor],
        [self.myImageView.centerYAnchor constraintEqualToAnchor:self.localPlaceholderView.centerYAnchor],
        [self.myImageView.widthAnchor constraintEqualToConstant:48.0],
        [self.myImageView.heightAnchor constraintEqualToConstant:48.0],

        [self.topOverlayView.topAnchor constraintEqualToAnchor:self.topAnchor],
        [self.topOverlayView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [self.topOverlayView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [self.topOverlayView.heightAnchor constraintEqualToConstant:kTopGradientHeight],

        [self.bottomOverlayView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [self.bottomOverlayView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [self.bottomOverlayView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [self.bottomOverlayView.heightAnchor constraintEqualToConstant:kBottomGradientHeight],

        [self.foregroundIdentityView.centerXAnchor constraintEqualToAnchor:safeGuide.centerXAnchor],
        [self.foregroundIdentityView.centerYAnchor constraintEqualToAnchor:safeGuide.centerYAnchor constant:-80.0],
        [self.foregroundIdentityView.leadingAnchor constraintGreaterThanOrEqualToAnchor:safeGuide.leadingAnchor constant:24.0],
        [self.foregroundIdentityView.trailingAnchor constraintLessThanOrEqualToAnchor:safeGuide.trailingAnchor constant:-24.0],

        [self.remoteImageRingView.topAnchor constraintEqualToAnchor:self.foregroundIdentityView.topAnchor],
        [self.remoteImageRingView.centerXAnchor constraintEqualToAnchor:self.foregroundIdentityView.centerXAnchor],
        [self.remoteImageRingView.widthAnchor constraintEqualToConstant:kRemoteAvatarRingSize],
        [self.remoteImageRingView.heightAnchor constraintEqualToConstant:kRemoteAvatarRingSize],

        [self.remoteImageView.centerXAnchor constraintEqualToAnchor:self.remoteImageRingView.centerXAnchor],
        [self.remoteImageView.centerYAnchor constraintEqualToAnchor:self.remoteImageRingView.centerYAnchor],
        [self.remoteImageView.widthAnchor constraintEqualToConstant:kRemoteAvatarSize],
        [self.remoteImageView.heightAnchor constraintEqualToConstant:kRemoteAvatarSize],

        [self.nameLabel.topAnchor constraintEqualToAnchor:self.remoteImageRingView.bottomAnchor constant:20.0],
        [self.nameLabel.leadingAnchor constraintEqualToAnchor:self.foregroundIdentityView.leadingAnchor],
        [self.nameLabel.trailingAnchor constraintEqualToAnchor:self.foregroundIdentityView.trailingAnchor],

        [self.durationLabel.topAnchor constraintEqualToAnchor:safeGuide.topAnchor constant:18.0],
        [self.durationLabel.leadingAnchor constraintEqualToAnchor:safeGuide.leadingAnchor constant:24.0],
        [self.durationLabel.trailingAnchor constraintEqualToAnchor:safeGuide.trailingAnchor constant:-24.0],

        [self.statusDotsView.topAnchor constraintEqualToAnchor:self.nameLabel.bottomAnchor constant:14.0],
        [self.statusDotsView.centerXAnchor constraintEqualToAnchor:self.foregroundIdentityView.centerXAnchor],
        [self.statusDotsView.bottomAnchor constraintEqualToAnchor:self.foregroundIdentityView.bottomAnchor],

        [self.controlBarView.leadingAnchor constraintEqualToAnchor:safeGuide.leadingAnchor constant:kControlBarHorizontalInset],
        [self.controlBarView.trailingAnchor constraintEqualToAnchor:safeGuide.trailingAnchor constant:-kControlBarHorizontalInset],
        self.controlBarBottomConstraint,
        [self.controlBarView.heightAnchor constraintGreaterThanOrEqualToConstant:kControlBarMinHeight],

        [self.controlStackView.topAnchor constraintEqualToAnchor:self.controlBarView.contentView.topAnchor constant:kControlBarContentInset],
        [self.controlStackView.leadingAnchor constraintEqualToAnchor:self.controlBarView.contentView.leadingAnchor constant:20.0],
        [self.controlStackView.trailingAnchor constraintEqualToAnchor:self.controlBarView.contentView.trailingAnchor constant:-20.0],
        [self.controlStackView.bottomAnchor constraintEqualToAnchor:self.controlBarView.contentView.bottomAnchor constant:-kControlBarContentInset],

        [self.flipCameraButton.widthAnchor constraintEqualToConstant:kButtonSize],
        [self.flipCameraButton.heightAnchor constraintEqualToConstant:kButtonSize],
        [self.micButton.widthAnchor constraintEqualToConstant:kButtonSize],
        [self.micButton.heightAnchor constraintEqualToConstant:kButtonSize],
        [self.speakerButton.widthAnchor constraintEqualToConstant:kButtonSize],
        [self.speakerButton.heightAnchor constraintEqualToConstant:kButtonSize],
        [self.cameraButton.widthAnchor constraintEqualToConstant:kButtonSize],
        [self.cameraButton.heightAnchor constraintEqualToConstant:kButtonSize],
        [self.hangupButton.widthAnchor constraintEqualToConstant:kEndCallButtonSize],
        [self.hangupButton.heightAnchor constraintEqualToConstant:kEndCallButtonSize],
        [self.answerButton.widthAnchor constraintEqualToConstant:kEndCallButtonSize],
        [self.answerButton.heightAnchor constraintEqualToConstant:kEndCallButtonSize]
    ]];
}

- (void)configureGestures {
    UITapGestureRecognizer *backgroundTapGesture = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleBackgroundTap:)];
    backgroundTapGesture.delegate = self;
    [self addGestureRecognizer:backgroundTapGesture];

    UIPanGestureRecognizer *panGesture = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleLocalPreviewPan:)];
    [self.localVideoView addGestureRecognizer:panGesture];

    UIPanGestureRecognizer *placeholderPanGesture = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleLocalPreviewPan:)];
    [self.localPlaceholderView addGestureRecognizer:placeholderPanGesture];

    UITapGestureRecognizer *localVideoDoubleTapGesture = [self previewDoubleTapGesture];
    [self.localVideoView addGestureRecognizer:localVideoDoubleTapGesture];
    UITapGestureRecognizer *localPlaceholderDoubleTapGesture = [self previewDoubleTapGesture];
    [self.localPlaceholderView addGestureRecognizer:localPlaceholderDoubleTapGesture];
    self.localPreviewDoubleTapGestures = @[localVideoDoubleTapGesture, localPlaceholderDoubleTapGesture];

    UITapGestureRecognizer *remoteVideoDoubleTapGesture = [self previewDoubleTapGesture];
    [self.remoteVideoView addGestureRecognizer:remoteVideoDoubleTapGesture];
    UITapGestureRecognizer *remotePlaceholderDoubleTapGesture = [self previewDoubleTapGesture];
    [self.remotePlaceholderView addGestureRecognizer:remotePlaceholderDoubleTapGesture];
    self.remotePreviewDoubleTapGestures = @[remoteVideoDoubleTapGesture, remotePlaceholderDoubleTapGesture];
}

- (UITapGestureRecognizer *)previewDoubleTapGesture {
    UITapGestureRecognizer *gesture = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handlePreviewDoubleTap:)];
    gesture.numberOfTapsRequired = 2;
    return gesture;
}

- (void)configureStaticContent {
    self.nameLabel.text = [MAXUtils getRosterDisplayName:self.currentRoster];
    self.statusLabel.hidden = YES;
    self.durationLabel.text = @"";
    if ([self.currentRoster.avatarThumbnailPath length]) {
        UIImage *avatar = [UIImage imageWithContentsOfFile:self.currentRoster.avatarThumbnailPath];
        if (avatar) {
            [self updateRemoteAvatarImage:avatar];
        }
    }
    [self startStatusAnimation];
}

- (CAShapeLayer *)avatarRingLayerWithColor:(UIColor *)color {
    CAShapeLayer *layer = [CAShapeLayer layer];
    layer.fillColor = UIColor.clearColor.CGColor;
    layer.strokeColor = color.CGColor;
    layer.lineWidth = 1.5;
    return layer;
}

- (void)updateAvatarRingLayersForView:(UIView *)ringView
                           outerLayer:(CAShapeLayer *)outerLayer
                           innerLayer:(CAShapeLayer *)innerLayer {
    CGRect bounds = ringView.bounds;
    CGPoint center = CGPointMake(CGRectGetMidX(bounds), CGRectGetMidY(bounds));
    CGFloat outerRadius = MAX(0.0, CGRectGetWidth(bounds) / 2.0 - 1.5);
    CGFloat innerRadius = MAX(0.0, outerRadius - 6.0);
    outerLayer.frame = bounds;
    outerLayer.path = [UIBezierPath bezierPathWithArcCenter:center
                                                     radius:outerRadius
                                                 startAngle:0.0
                                                   endAngle:(CGFloat)(M_PI * 2.0)
                                                  clockwise:YES].CGPath;
    innerLayer.frame = bounds;
    innerLayer.path = [UIBezierPath bezierPathWithArcCenter:center
                                                     radius:innerRadius
                                                 startAngle:0.0
                                                   endAngle:(CGFloat)(M_PI * 2.0)
                                                  clockwise:YES].CGPath;
}

#pragma mark - Button Styling

- (UIButton *)circularControlButtonWithSymbol:(NSString *)symbol action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.translatesAutoresizingMaskIntoConstraints = NO;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (void)applyFilledConfigurationToButton:(UIButton *)button symbol:(NSString *)symbol {
    if (@available(iOS 15.0, *)) {
        UIButtonConfiguration *configuration = [UIButtonConfiguration filledButtonConfiguration];
        configuration.baseBackgroundColor = [UIColor colorWithWhite:1.0 alpha:0.14];
        configuration.baseForegroundColor = [UIColor whiteColor];
        configuration.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
        configuration.contentInsets = NSDirectionalEdgeInsetsMake(0, 0, 0, 0);
        configuration.image = [UIImage systemImageNamed:symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:21.0 weight:UIImageSymbolWeightMedium]];
        button.configuration = configuration;
    } else {
        button.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.14];
        button.tintColor = [UIColor whiteColor];
        [button setImage:[UIImage systemImageNamed:symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:21.0 weight:UIImageSymbolWeightMedium]] forState:UIControlStateNormal];
    }
    button.layer.cornerRadius = kButtonSize / 2.0;
    button.clipsToBounds = YES;
}

- (void)applyEndCallConfiguration {
    if (@available(iOS 15.0, *)) {
        UIButtonConfiguration *configuration = [UIButtonConfiguration filledButtonConfiguration];
        configuration.baseBackgroundColor = [UIColor systemRedColor];
        configuration.baseForegroundColor = [UIColor whiteColor];
        configuration.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
        configuration.contentInsets = NSDirectionalEdgeInsetsMake(0, 0, 0, 0);
        configuration.image = [UIImage systemImageNamed:@"phone.down.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:21.0 weight:UIImageSymbolWeightMedium]];
        self.hangupButton.configuration = configuration;
    } else {
        self.hangupButton.backgroundColor = [UIColor systemRedColor];
        self.hangupButton.tintColor = [UIColor whiteColor];
        [self.hangupButton setImage:[UIImage systemImageNamed:@"phone.down.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:21.0 weight:UIImageSymbolWeightMedium]] forState:UIControlStateNormal];
    }
    self.hangupButton.layer.cornerRadius = kEndCallButtonSize / 2.0;
    self.hangupButton.clipsToBounds = YES;
}

- (void)updateMicButtonAppearance {
    NSString *symbol = self.micOn ? @"mic.fill" : @"mic.slash.fill";
    if (@available(iOS 15.0, *)) {
        UIButtonConfiguration *configuration = [UIButtonConfiguration filledButtonConfiguration];
        configuration.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
        configuration.contentInsets = NSDirectionalEdgeInsetsMake(0, 0, 0, 0);
        configuration.image = [UIImage systemImageNamed:symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:21.0 weight:UIImageSymbolWeightMedium]];
        if (self.micOn) {
            configuration.baseBackgroundColor = [UIColor colorWithWhite:1.0 alpha:0.14];
            configuration.baseForegroundColor = [UIColor whiteColor];
        } else {
            configuration.baseBackgroundColor = [UIColor whiteColor];
            configuration.baseForegroundColor = [UIColor blackColor];
        }
        self.micButton.configuration = configuration;
    } else {
        self.micButton.backgroundColor = self.micOn ? [UIColor colorWithWhite:1.0 alpha:0.14] : [UIColor whiteColor];
        self.micButton.tintColor = self.micOn ? [UIColor whiteColor] : [UIColor blackColor];
        [self.micButton setImage:[UIImage systemImageNamed:symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:21.0 weight:UIImageSymbolWeightMedium]] forState:UIControlStateNormal];
    }
    self.micButton.layer.cornerRadius = kButtonSize / 2.0;
}

- (void)updateSpeakerButtonAppearance {
    NSString *symbol = self.speakerOn ? @"speaker.wave.3.fill" : @"speaker.slash.fill";
    if (@available(iOS 15.0, *)) {
        UIButtonConfiguration *configuration = [UIButtonConfiguration filledButtonConfiguration];
        configuration.baseBackgroundColor = [UIColor colorWithWhite:1.0 alpha:0.14];
        configuration.baseForegroundColor = [UIColor whiteColor];
        configuration.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
        configuration.contentInsets = NSDirectionalEdgeInsetsMake(0, 0, 0, 0);
        configuration.image = [UIImage systemImageNamed:symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:21.0 weight:UIImageSymbolWeightMedium]];
        self.speakerButton.configuration = configuration;
    } else {
        self.speakerButton.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.14];
        self.speakerButton.tintColor = [UIColor whiteColor];
        [self.speakerButton setImage:[UIImage systemImageNamed:symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:21.0 weight:UIImageSymbolWeightMedium]] forState:UIControlStateNormal];
    }
    self.speakerButton.layer.cornerRadius = kButtonSize / 2.0;
}

- (void)updateCameraButtonAppearance {
    NSString *symbol = self.cameraOn ? @"video.fill" : @"video.slash.fill";
    if (@available(iOS 15.0, *)) {
        UIButtonConfiguration *configuration = [UIButtonConfiguration filledButtonConfiguration];
        configuration.baseBackgroundColor = [UIColor colorWithWhite:1.0 alpha:0.14];
        configuration.baseForegroundColor = [UIColor whiteColor];
        configuration.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
        configuration.contentInsets = NSDirectionalEdgeInsetsMake(0, 0, 0, 0);
        configuration.image = [UIImage systemImageNamed:symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:21.0 weight:UIImageSymbolWeightMedium]];
        self.cameraButton.configuration = configuration;
    } else {
        self.cameraButton.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.14];
        self.cameraButton.tintColor = [UIColor whiteColor];
        [self.cameraButton setImage:[UIImage systemImageNamed:symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:21.0 weight:UIImageSymbolWeightMedium]] forState:UIControlStateNormal];
    }
    self.cameraButton.layer.cornerRadius = kButtonSize / 2.0;
}

- (void)updateAnswerButtonAppearance {
    if (@available(iOS 15.0, *)) {
        UIButtonConfiguration *configuration = [UIButtonConfiguration filledButtonConfiguration];
        configuration.baseBackgroundColor = [UIColor colorWithRed:0.12 green:0.67 blue:0.31 alpha:1.0];
        configuration.baseForegroundColor = [UIColor whiteColor];
        configuration.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
        configuration.contentInsets = NSDirectionalEdgeInsetsMake(0, 0, 0, 0);
        configuration.image = [UIImage systemImageNamed:@"phone.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:21.0 weight:UIImageSymbolWeightMedium]];
        self.answerButton.configuration = configuration;
    } else {
        self.answerButton.backgroundColor = [UIColor colorWithRed:0.12 green:0.67 blue:0.31 alpha:1.0];
        self.answerButton.tintColor = [UIColor whiteColor];
        [self.answerButton setImage:[UIImage systemImageNamed:@"phone.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:21.0 weight:UIImageSymbolWeightMedium]] forState:UIControlStateNormal];
    }
    self.answerButton.layer.cornerRadius = kEndCallButtonSize / 2.0;
}

#pragma mark - State Updates

- (void)updateControlsForCurrentState {
    [self updateMicButtonAppearance];
    [self updateSpeakerButtonAppearance];
    [self updateCameraButtonAppearance];
    [self updateAnswerButtonAppearance];

    BOOL usesLocalVideoAsBackground = self.hasVideo && !self.isConnected && self.cameraOn;
    [self updateLocalVideoLayoutForFullscreen:(usesLocalVideoAsBackground || self.localVideoFullscreenDuringCall)];
    [self updateRemoteVideoLayoutForFullscreen:!self.isConnected || !self.localVideoFullscreenDuringCall];

    BOOL remotePreviewMode = self.isConnected && self.hasVideo && self.localVideoFullscreenDuringCall;
    self.localVideoView.layer.cornerRadius = (usesLocalVideoAsBackground || self.localVideoFullscreenDuringCall) ? 0.0 : 12.0;
    self.localVideoView.layer.borderWidth = (usesLocalVideoAsBackground || self.localVideoFullscreenDuringCall) ? 0.0 : 1.0;
    self.localPlaceholderView.layer.cornerRadius = (usesLocalVideoAsBackground || self.localVideoFullscreenDuringCall) ? 0.0 : 12.0;
    self.localPlaceholderView.layer.borderWidth = (usesLocalVideoAsBackground || self.localVideoFullscreenDuringCall) ? 0.0 : 1.0;
    self.localVideoView.userInteractionEnabled = !usesLocalVideoAsBackground;
    self.localPlaceholderView.userInteractionEnabled = !usesLocalVideoAsBackground;
    self.remoteVideoView.layer.cornerRadius = remotePreviewMode ? 12.0 : 0.0;
    self.remoteVideoView.layer.masksToBounds = YES;
    self.remoteVideoView.layer.borderWidth = remotePreviewMode ? 1.0 : 0.0;
    self.remoteVideoView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.2].CGColor;
    self.remoteVideoView.userInteractionEnabled = remotePreviewMode;
    self.remotePlaceholderView.layer.cornerRadius = remotePreviewMode ? 12.0 : 0.0;
    self.remotePlaceholderView.layer.borderWidth = remotePreviewMode ? 1.0 : 0.0;
    self.remotePlaceholderView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.2].CGColor;
    CGFloat remotePlaceholderRingSize = remotePreviewMode ? 72.0 : kRemotePlaceholderAvatarRingSize;
    CGFloat remotePlaceholderImageSize = remotePreviewMode ? 60.0 : kRemotePlaceholderAvatarSize;
    self.remoteForegroundRingWidthConstraint.constant = remotePlaceholderRingSize;
    self.remoteForegroundRingHeightConstraint.constant = remotePlaceholderRingSize;
    self.remoteForegroundImageWidthConstraint.constant = remotePlaceholderImageSize;
    self.remoteForegroundImageHeightConstraint.constant = remotePlaceholderImageSize;
    self.remoteForegroundImageView.layer.cornerRadius = remotePlaceholderImageSize / 2.0;

    BOOL localPreviewMode = self.isConnected && self.hasVideo && !self.localVideoFullscreenDuringCall;
    for (UITapGestureRecognizer *gesture in self.localPreviewDoubleTapGestures) {
        gesture.enabled = localPreviewMode;
    }
    for (UITapGestureRecognizer *gesture in self.remotePreviewDoubleTapGestures) {
        gesture.enabled = remotePreviewMode;
    }
    [self updateVideoViewStackingForRemotePreview:remotePreviewMode];

    self.remoteVideoView.hidden = !self.hasVideo || !self.isConnected || !self.remoteVideoEnabled;
    self.remotePlaceholderView.hidden = self.hasVideo && self.isConnected && self.remoteVideoEnabled;
    self.remoteForegroundImageView.hidden = !self.isConnected;
    self.remoteForegroundRingView.hidden = !self.isConnected;
    self.localVideoView.hidden = !self.hasVideo || !self.cameraOn;
    self.localPlaceholderView.hidden = !self.hasVideo || self.cameraOn || !self.isConnected;

    self.foregroundIdentityView.hidden = self.isConnected;
    self.remoteImageRingView.hidden = self.isConnected;
    self.remoteImageView.hidden = self.isConnected;
    self.nameLabel.hidden = self.isConnected;
    self.statusLabel.hidden = YES;
    self.statusDotsView.hidden = self.isConnected;
    if (!self.isConnected) {
        [self startStatusAnimation];
    }

    BOOL hideControls = self.isConnected && self.controlsHidden;
    self.durationLabel.hidden = !self.isConnected || hideControls;
    BOOL showAudioControls = self.isConnected || (self.isCaller && !self.hasVideo);
    BOOL showVideoControls = self.hasVideo && (self.isConnected || self.isCaller);
    self.micButton.hidden = !showAudioControls;
    self.speakerButton.hidden = !showAudioControls;
    self.cameraButton.hidden = !showVideoControls;
    self.flipCameraButton.hidden = !showVideoControls;
    self.answerButton.hidden = self.isConnected || self.isCaller;
    self.hangupButton.hidden = NO;

    self.controlBarView.hidden = hideControls;
    self.bottomOverlayView.hidden = hideControls;

    if (self.isEndingCall || self.isAnsweringCall) {
        [self setButton:self.hangupButton interactionEnabled:NO];
        [self setButton:self.answerButton interactionEnabled:NO];
    }
}

- (void)startStatusAnimation {
    if (self.isConnected) {
        return;
    }
    if (self.statusAnimationTimer) {
        return;
    }
    self.statusAnimationStep = 0;
    [self updateStatusAnimationFrame];
    __weak typeof(self) weakSelf = self;
    self.statusAnimationTimer = [NSTimer scheduledTimerWithTimeInterval:0.45 repeats:YES block:^(NSTimer * _Nonnull timer) {
        [weakSelf updateStatusAnimationFrame];
    }];
}

- (void)stopStatusAnimation {
    [self.statusAnimationTimer invalidate];
    self.statusAnimationTimer = nil;
    [self.statusDotViews enumerateObjectsUsingBlock:^(UIView * _Nonnull dotView, NSUInteger index, BOOL * _Nonnull stop) {
        dotView.alpha = 0.28;
    }];
}

- (void)updateStatusAnimationFrame {
    if (self.statusDotViews.count == 0) {
        return;
    }
    self.statusAnimationStep = self.statusAnimationStep % self.statusDotViews.count;
    [UIView animateWithDuration:0.2 animations:^{
        [self.statusDotViews enumerateObjectsUsingBlock:^(UIView * _Nonnull dotView, NSUInteger index, BOOL * _Nonnull stop) {
            dotView.alpha = index == self.statusAnimationStep ? 1.0 : 0.28;
        }];
    }];
    self.statusAnimationStep += 1;
}

- (void)updateLocalVideoLayoutForFullscreen:(BOOL)fullscreen {
    BOOL needsFullscreen = fullscreen && !self.localFullscreenConstraints.firstObject.active;
    BOOL needsPreview = !fullscreen && !self.localPreviewConstraints.firstObject.active;
    if (needsFullscreen) {
        [NSLayoutConstraint deactivateConstraints:self.localPreviewConstraints];
        [NSLayoutConstraint activateConstraints:self.localFullscreenConstraints];
    } else if (needsPreview) {
        [NSLayoutConstraint deactivateConstraints:self.localFullscreenConstraints];
        [NSLayoutConstraint activateConstraints:self.localPreviewConstraints];
        [self updateLocalPreviewOrigin:[self clampedOriginForPreview:CGPointMake(self.localPreviewLeadingConstraint.constant,
                                                                                 self.localPreviewTopConstraint.constant)]];
    }
}

- (void)updateRemoteVideoLayoutForFullscreen:(BOOL)fullscreen {
    BOOL needsFullscreen = fullscreen && !self.remoteFullscreenConstraints.firstObject.active;
    BOOL needsPreview = !fullscreen && !self.remotePreviewConstraints.firstObject.active;
    if (needsFullscreen) {
        [NSLayoutConstraint deactivateConstraints:self.remotePreviewConstraints];
        [NSLayoutConstraint activateConstraints:self.remoteFullscreenConstraints];
    } else if (needsPreview) {
        [NSLayoutConstraint deactivateConstraints:self.remoteFullscreenConstraints];
        [NSLayoutConstraint activateConstraints:self.remotePreviewConstraints];
        [self updateRemotePreviewOrigin:[self defaultRemotePreviewOrigin]];
    }
}

- (void)updateVideoViewStackingForRemotePreview:(BOOL)remotePreview {
    if (remotePreview) {
        [self bringSubviewToFront:self.remoteVideoView];
        [self bringSubviewToFront:self.remotePlaceholderView];
    } else {
        [self bringSubviewToFront:self.localVideoView];
        [self bringSubviewToFront:self.localPlaceholderView];
    }
    [self bringSubviewToFront:self.topOverlayView];
    [self bringSubviewToFront:self.bottomOverlayView];
    [self bringSubviewToFront:self.foregroundIdentityView];
    [self bringSubviewToFront:self.controlBarView];
}

#pragma mark - Dragging

- (void)handleBackgroundTap:(UITapGestureRecognizer *)gesture {
    if (!self.isConnected) {
        return;
    }
    self.controlsHidden = !self.controlsHidden;
    [self updateControlsForCurrentState];
}

- (void)handlePreviewDoubleTap:(UITapGestureRecognizer *)gesture {
    if (!self.isConnected || !self.hasVideo || gesture.state != UIGestureRecognizerStateRecognized) {
        return;
    }
    BOOL tappedLocalPreview = [self.localPreviewDoubleTapGestures containsObject:gesture] &&
                              self.localPreviewConstraints.firstObject.active;
    BOOL tappedRemotePreview = [self.remotePreviewDoubleTapGestures containsObject:gesture] &&
                               self.remotePreviewConstraints.firstObject.active;
    if (!tappedLocalPreview && !tappedRemotePreview) {
        return;
    }

    [self layoutIfNeeded];
    self.localVideoFullscreenDuringCall = tappedLocalPreview;
    [UIView animateWithDuration:0.25 animations:^{
        [self updateControlsForCurrentState];
        [self layoutIfNeeded];
    }];
}

- (void)handleLocalPreviewPan:(UIPanGestureRecognizer *)gesture {
    if (!self.isConnected || self.localVideoFullscreenDuringCall) {
        return;
    }
    CGPoint translation = [gesture translationInView:self];
    CGPoint currentOrigin = CGPointMake(self.localPreviewLeadingConstraint.constant, self.localPreviewTopConstraint.constant);
    CGPoint proposedOrigin = CGPointMake(currentOrigin.x + translation.x, currentOrigin.y + translation.y);
    [self updateLocalPreviewOrigin:[self clampedOriginForPreview:proposedOrigin]];
    [gesture setTranslation:CGPointZero inView:self];
}

- (CGRect)safeAreaFrame {
    CGRect bounds = self.bounds;
    if (!CallViewCGRectIsFinite(bounds) || CGRectGetWidth(bounds) <= 0.0 || CGRectGetHeight(bounds) <= 0.0) {
        CGRect screenBounds = UIScreen.mainScreen.bounds;
        if (CallViewCGRectIsFinite(screenBounds) && CGRectGetWidth(screenBounds) > 0.0 && CGRectGetHeight(screenBounds) > 0.0) {
            bounds = screenBounds;
        } else {
            bounds = CGRectMake(0.0,
                                0.0,
                                kLocalPreviewWidth + kLocalPreviewMargin * 2.0,
                                kLocalPreviewHeight + kLocalPreviewMargin * 2.0);
        }
    }

    CGRect safeFrame = UIEdgeInsetsInsetRect(bounds, CallViewFiniteInsets(self.safeAreaInsets));
    if (!CallViewCGRectIsFinite(safeFrame) || CGRectGetWidth(safeFrame) <= 0.0 || CGRectGetHeight(safeFrame) <= 0.0) {
        return bounds;
    }
    return safeFrame;
}

- (CGPoint) clampedOriginForPreview:(CGPoint)origin {
    CGRect safeFrame = CGRectInset([self safeAreaFrame], kLocalPreviewMargin, kLocalPreviewMargin);
    if (!CallViewCGRectIsFinite(safeFrame)) {
        safeFrame = CGRectMake(kLocalPreviewMargin,
                               kLocalPreviewMargin,
                               kLocalPreviewWidth,
                               kLocalPreviewHeight);
    }
    CGFloat maxX = MAX(CGRectGetMinX(safeFrame), CGRectGetMaxX(safeFrame) - kLocalPreviewWidth);
    CGFloat maxY = MAX(CGRectGetMinY(safeFrame), CGRectGetMaxY(safeFrame) - kLocalPreviewHeight);
    CGFloat minX = CallViewFiniteCGFloatOr(CGRectGetMinX(safeFrame), kLocalPreviewMargin);
    CGFloat minY = CallViewFiniteCGFloatOr(CGRectGetMinY(safeFrame), kLocalPreviewMargin);
    maxX = CallViewFiniteCGFloatOr(maxX, minX);
    maxY = CallViewFiniteCGFloatOr(maxY, minY);

    CGFloat x = MIN(MAX(CallViewFiniteCGFloatOr(origin.x, minX), minX), maxX);
    CGFloat y = MIN(MAX(CallViewFiniteCGFloatOr(origin.y, minY), minY), maxY);
    return CGPointMake(x, y);
}

- (void)updateLocalPreviewOrigin:(CGPoint)origin {
    CGPoint clampedOrigin = [self clampedOriginForPreview:origin];
    self.localPreviewLeadingConstraint.constant = CallViewFiniteCGFloatOr(clampedOrigin.x, kLocalPreviewMargin);
    self.localPreviewTopConstraint.constant = CallViewFiniteCGFloatOr(clampedOrigin.y, kLocalPreviewMargin);
}

- (CGPoint)defaultRemotePreviewOrigin {
    CGRect safeFrame = [self safeAreaFrame];
    CGPoint origin = CGPointMake(CGRectGetMaxX(safeFrame) - kLocalPreviewWidth - kLocalPreviewMargin,
                                 CGRectGetMinY(safeFrame) + kLocalPreviewMargin);
    return [self clampedOriginForPreview:origin];
}

- (void)updateRemotePreviewOrigin:(CGPoint)origin {
    CGPoint clampedOrigin = [self clampedOriginForPreview:origin];
    self.remotePreviewLeadingConstraint.constant = CallViewFiniteCGFloatOr(clampedOrigin.x, kLocalPreviewMargin);
    self.remotePreviewTopConstraint.constant = CallViewFiniteCGFloatOr(clampedOrigin.y, kLocalPreviewMargin);
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch {
    UIView *touchedView = touch.view;
    if ([touchedView isDescendantOfView:self.controlBarView]) {
        return NO;
    }
    if ([touchedView isDescendantOfView:self.localVideoView] && self.localPreviewConstraints.firstObject.active) {
        return NO;
    }
    if ([touchedView isDescendantOfView:self.localPlaceholderView] && self.localPreviewConstraints.firstObject.active) {
        return NO;
    }
    if ([touchedView isDescendantOfView:self.remoteVideoView] && self.remotePreviewConstraints.firstObject.active) {
        return NO;
    }
    if ([touchedView isDescendantOfView:self.remotePlaceholderView] && self.remotePreviewConstraints.firstObject.active) {
        return NO;
    }
    return YES;
}

#pragma mark - RTCVideoViewDelegate

- (void)videoView:(id<RTCVideoRenderer>)videoView didChangeVideoSize:(CGSize)size {
    if ((UIView *)videoView == self.remoteVideoView) {
        self.remoteVideoSize = size;
    }
}

#pragma mark - Actions

- (void)onCamerasSwitch:(id)sender {
    [self.delegate videoCallViewDidSwitchCameras:self];
}

- (void)onCamera:(id)sender {
    self.cameraOn = [self.delegate videoCallViewDidSwitchCamera:self];
    [self updateControlsForCurrentState];
}

- (void)onSwitchSoundOutputDevice:(id)sender {
    self.speakerOn = [self.delegate videoCallViewDidSwitchSoundOutputDevice:self];
    [self updateSpeakerButtonAppearance];
}

- (void)onSwitchMic:(id)sender {
    self.micOn = [self.delegate videoCallViewDidSwitchMic:self];
    [self updateMicButtonAppearance];
}

- (void)onHangup:(id)sender {
    if (![self beginTerminalActionForButton:(UIButton *)sender]) {
        return;
    }
    self.isEndingCall = YES;
    [self.delegate videoCallViewDidHangup:self];
}

- (void)onAnswer:(id)sender {
    if (![self beginTerminalActionForButton:(UIButton *)sender]) {
        return;
    }
    self.isAnsweringCall = YES;
    [self.delegate videoCallViewDidAnswer:self];
}

#pragma mark - Avatar Loading

- (void)loadSelfAvatar {
    __weak typeof(self) weakSelf = self;
    [[[BMXClient sharedClient] userService] getProfile:NO completion:^(BMXUserProfile *profile, BMXError *error) {
        if (error) {
            return;
        }
        UIImage *avatar = [UIImage imageWithContentsOfFile:profile.avatarThumbnailPath];
        if (avatar) {
            [weakSelf updateLocalAvatarImage:avatar];
            return;
        }
        [[[BMXClient sharedClient] userService] downloadAvatarWithProfile:profile thumbnail:YES callback:^(int progress) {} completion:^(BMXError *downloadError) {
            if (downloadError) {
                return;
            }
            UIImage *downloaded = [UIImage imageWithContentsOfFile:profile.avatarThumbnailPath];
            if (downloaded) {
                [weakSelf updateLocalAvatarImage:downloaded];
            }
        }];
    }];
}

- (void)updateLocalAvatarImage:(UIImage *)avatar {
    UIImage *image = avatar ?: [UIImage imageNamed:@"profileavatar"];
    self.myImageView.image = image;
    self.localPlaceholderBackgroundView.image = image;
}

- (void)updateRemoteAvatarImage:(UIImage *)avatar {
    UIImage *image = avatar ?: [UIImage imageNamed:@"profileavatar"];
    self.remoteImageView.image = image;
    self.remoteForegroundImageView.image = image;
    self.remotePlaceholderBackgroundView.image = image;
}

@end
