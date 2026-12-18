#import "LHChatBarView.h"
#import "LHChatBarEmoticonView.h"
#import "LHChatBarMoreView.h"
#import "LHCardComposerView.h"
#import "LHContentModel.h"
#import "LHPhotoPreviewController.h"
#import "ICAVPlayer.h"
#import "LHTools.h"
#import "TZImagePickerController.h"
#import "ICDocumentViewController.h"
#import <floo-ios/floo_proxy.h>

#import "VideoView.h"
#import "VideoManager.h"
#import "UIView+Addtions.h"
#import "AppDelegate.h"
#import "MAXUtils.h"
#import "UIResponder+Router.h"
#import "KeyboardEmojiTextView.h"
#import <AVFoundation/AVFoundation.h>
#import <MobileCoreServices/MobileCoreServices.h>

@interface LHChatBarView () <UITextViewDelegate, LHChatBarMoreViewDelegate,
TZImagePickerControllerDelegate, UINavigationControllerDelegate,
UIImagePickerControllerDelegate, ICDocumentDelegate, UIDocumentPickerDelegate,
UIDocumentInteractionControllerDelegate>{
    UIViewAnimationCurve _animationCurve;
    CGFloat _animationDuration;
    CGFloat _keyboardHeight;
}

@property (nonatomic, strong) UIButton *emojiBtn;


@property (nonatomic, strong) UIView *inputAccessoryView;
@property (nonatomic, strong) LHPhotosModel *photos;
@property (nonatomic, strong) LHContentModel *contentModel;
@property (nonatomic, strong) UIView *videoView;
@property (nonatomic, strong) NSString *filePath;
@property (nonatomic, strong) NSLayoutConstraint *textViewHeightConstraint; // 用于动态调整高度
@property (nonatomic, strong) LHCardComposerView *composerView;
@property (nonatomic, strong) UIButton *expandBtn;
@property (nonatomic, strong) NSLayoutConstraint *voiceBtnTopConstraint;
@property (nonatomic, strong) NSLayoutConstraint *expandBtnTopConstraint;
@property (nonatomic, strong) NSLayoutConstraint *textViewTopConstraint;
@property (nonatomic, strong) NSLayoutConstraint *talkButtonTopConstraint;
@property (nonatomic, strong) NSLayoutConstraint *emoticonButtonTopConstraint;
@property (nonatomic, strong) NSLayoutConstraint *moreButtonTopConstraint;
@property (nonatomic, assign) BOOL expandButtonVisible;
@property (nonatomic, strong) UIView *expandedTextOverlay;
@property (nonatomic, strong) UITextView *expandedTextView;
@property (nonatomic, strong) UIWindow *expandedTextWindow;
@property (nonatomic, assign) BOOL selectingCardAttachment;
@property (nonatomic, assign) BOOL voiceRecordingRequested;
@property (nonatomic, assign, readwrite) BOOL collectingVoiceAttachment;
@property (nonatomic, assign, readwrite) BOOL collectingVideoAttachment;
@property (nonatomic, assign) BOOL composerFocusRestorePending;
@property (nonatomic, strong) UIDocumentInteractionController *documentInteractionController;
@property (nonatomic, strong) NSURL *draftPreviewDirectoryURL;
- (void)restoreComposerFocus;
- (void)removeDraftPreviewFile;

@end

@implementation LHChatBarView

- (void)setOverrideNextResponder:(UIResponder *)overrideNextResponder {
    self.composerView.overrideNextResponder = overrideNextResponder;
}

- (UIResponder *)overrideNextResponder {
    return self.composerView.overrideNextResponder;
}

+ (CGFloat)defaultBarHeight {
    return MAXIsFullScreen ? 83.0f : kChatBarHeight;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (self = [super initWithFrame:frame]) {
        [self setupUI];
        [self setupConfig];
        _currentMode = LHChatBarModeDefault;
        [self setupDefaultMode];
    }
    return self;
}

- (void)setupUI {
    // 语音按钮
    self.voiceBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    [self.voiceBtn setImage:[UIImage imageNamed:@"record"] forState:UIControlStateNormal];
    [self.voiceBtn addTarget:self action:@selector(voiceBtnTapped) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:self.voiceBtn];

    self.expandBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    [self.expandBtn setImage:[UIImage imageNamed:@"expand"] forState:UIControlStateNormal];
    self.expandBtn.hidden = YES;
    [self.expandBtn addTarget:self action:@selector(expandBtnTapped) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:self.expandBtn];
    
    // 统一的文字/附件块编辑器
    self.composerView = [[LHCardComposerView alloc] init];
    self.textView = self.composerView.activeTextView;
    __weak typeof(self) weakSelf = self;
    self.composerView.contentDidChange = ^(LHCardComposerView *composer) {
        weakSelf.textView = composer.activeTextView;
        [weakSelf textViewChanged:weakSelf.textView];
        if (weakSelf.attachmentStateChanged) {
            weakSelf.attachmentStateChanged(composer.hasAttachments);
        }
    };
    self.composerView.shouldChangeText = ^BOOL(UITextView *textView, NSRange range, NSString *replacementText) {
        return [weakSelf textView:textView shouldChangeTextInRange:range replacementText:replacementText];
    };
    self.composerView.didBeginEditing = ^(UITextView *textView) {
        weakSelf.textView = textView;
        [[NSNotificationCenter defaultCenter] postNotificationName:@"ChatTextFieldBegin" object:nil];
    };
    self.composerView.didEndEditing = ^(UITextView *textView) {
        [[NSNotificationCenter defaultCenter] postNotificationName:@"ChatTextFieldEnd" object:nil];
    };
    self.composerView.previewItem = ^(LHCardDraftItem *item) {
        [weakSelf previewDraftItem:item];
    };
    [self addSubview:self.composerView];

    // 按住说话按钮
    self.talkButton = [UIButton buttonWithType:UIButtonTypeCustom];
    [self.talkButton setTitle:NSLocalizedString(@"Press_to_speak", @"按住 说话") forState:UIControlStateNormal];
    [self.talkButton setTitleColor:[UIColor darkGrayColor] forState:UIControlStateNormal];
    self.talkButton.layer.cornerRadius = 4;
    self.talkButton.layer.borderWidth = 0.5;
    self.talkButton.layer.borderColor = [UIColor lightGrayColor].CGColor;
    [self.talkButton addTarget:self action:@selector(talkButtonDown:) forControlEvents:UIControlEventTouchDown];
    [self.talkButton addTarget:self action:@selector(talkButtonUpInside:) forControlEvents:UIControlEventTouchUpInside];
    [self.talkButton addTarget:self action:@selector(talkButtonUpOutside:) forControlEvents:UIControlEventTouchUpOutside];
    [self.talkButton addTarget:self action:@selector(talkButtonTouchCancel:) forControlEvents:UIControlEventTouchCancel];
    [self.talkButton addTarget:self action:@selector(talkButtonDragOutside:) forControlEvents:UIControlEventTouchDragOutside];
    [self.talkButton addTarget:self action:@selector(talkButtonDragInside:) forControlEvents:UIControlEventTouchDragInside];

    self.talkButton.hidden = YES;
    [self addSubview:self.talkButton];
    
    // 表情按钮
    self.emoticonButton = [UIButton buttonWithType:UIButtonTypeCustom];
    [self.emoticonButton setImage:[UIImage imageNamed:@"emoji"] forState:UIControlStateNormal];
    [self.emoticonButton addTarget:self action:@selector(emoticonButtonTapped) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:self.emoticonButton];
    
    // 更多按钮
    self.moreBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    [self.moreBtn setImage:[UIImage imageNamed:@"more"] forState:UIControlStateNormal];
    [self.moreBtn addTarget:self action:@selector(moreBtnTapped) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:self.moreBtn];
    
    // 表情视图
    self.emojiKeyboard = [[LHChatBarEmoticonView alloc] init];
    self.emojiKeyboard.hidden = YES;
    self.emojiKeyboard.didSelectEmoticon = ^(NSString *emoticon) {
        NSRange selectedRange = weakSelf.textView.selectedRange;
        NSString *text = weakSelf.textView.text;
        if ([emoticon isEqualToString:kEmoticonButtonBackspace]) {
            [weakSelf.textView deleteBackward];
        } else if ([emoticon isEqualToString:kEmoticonButtonSend]) {
            if (weakSelf.sendContent && weakSelf.sendContent(weakSelf.contentModel)) {
                [weakSelf resetState];
            }
        } else {
            NSString *newText = [text stringByReplacingCharactersInRange:selectedRange withString:emoticon];
            weakSelf.textView.text = newText;
            weakSelf.textView.selectedRange = NSMakeRange(selectedRange.location + emoticon.length, 0);
        }
        [weakSelf.composerView notifyActiveTextChanged];
    };
    [self addSubview:self.emojiKeyboard];
    
    // 更多功能视图
    self.moreView = [[LHChatBarMoreView alloc]initWithFrame:CGRectMake(0, MAXScreenH - kChatExtensionViewHeight, MAXScreenW, kChatExtensionViewHeight)];;
    self.moreView.delegate = self;
    self.moreView.hidden = YES;
    self.moreView.autoresizingMask = UIViewAutoresizingFlexibleTopMargin;
    [self addSubview:self.moreView];

    [self setupConstraints];
}

- (void)setupConfig {
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardWillShow:) name:UIKeyboardWillShowNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardWillHide:) name:UIKeyboardWillHideNotification object:nil];
}

#pragma mark - Keyboard Notifications

- (void)keyboardWillShow:(NSNotification *)notification {
    NSDictionary *userInfo = notification.userInfo;
    CGRect keyboardFrame = [userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];
    _keyboardHeight = (keyboardFrame.origin.y != MAXScreenH) ? keyboardFrame.size.height:0;
    if (!_keyboardHeight) return;
    _animationDuration = [userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue];
    _animationCurve = [userInfo[UIKeyboardAnimationCurveUserInfoKey] integerValue];
    // Use the same height calculation for the composer and keyboard; the bar's
    // previous height may already include the keyboard or an attachment panel.
    self.currentMode = LHChatBarModeKeyboard;
    [self textViewChanged:self.textView];
}

- (void)keyboardWillHide:(NSNotification *)notification {
    _keyboardHeight = 0;
    if (self.currentMode == LHChatBarModeMore || self.currentMode == LHChatBarModeEmoticon) {
        return;
    }

    NSDictionary *userInfo = notification.userInfo;
    NSTimeInterval duration = [userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue];
    UIViewAnimationCurve curve = [userInfo[UIKeyboardAnimationCurveUserInfoKey] integerValue];
    if (self.currentMode == LHChatBarModeKeyboard) {
        _currentMode = LHChatBarModeDefault;
    }

    CGFloat composerHeight = self.currentMode == LHChatBarModeVoice ?
        kChatBarTextViewHeight : MAX(kChatBarTextViewHeight, self.composerView.desiredHeight);
    self.textViewHeightConstraint.constant = composerHeight;
    CGFloat targetHeight = [LHChatBarView defaultBarHeight] +
        (self.currentMode == LHChatBarModeVoice ? 0 : composerHeight - kChatBarTextViewHeight);
    [UIView animateWithDuration:duration
                          delay:0
                        options:(curve << 16 | UIViewAnimationOptionBeginFromCurrentState)
                     animations:^{
        self.transform = CGAffineTransformIdentity;
        self.height = targetHeight;
        CGFloat y = MAXScreenH - targetHeight;
        [self setTop:y];
        [self setTableViewBottom:y];
        [self layoutIfNeeded];
    } completion:nil];
}

- (void)setupConstraints {
    // 设置自动布局约束
    self.voiceBtn.translatesAutoresizingMaskIntoConstraints = NO;
    self.expandBtn.translatesAutoresizingMaskIntoConstraints = NO;
    self.composerView.translatesAutoresizingMaskIntoConstraints = NO;
    self.talkButton.translatesAutoresizingMaskIntoConstraints = NO;
    self.emoticonButton.translatesAutoresizingMaskIntoConstraints = NO;
    self.moreBtn.translatesAutoresizingMaskIntoConstraints = NO;
    
    [NSLayoutConstraint activateConstraints:@[
        // 语音按钮约束
        [self.voiceBtn.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:8],
       ( self.voiceBtnTopConstraint = [self.voiceBtn.topAnchor constraintEqualToAnchor:self.topAnchor constant:8]),
        [self.voiceBtn.widthAnchor constraintEqualToConstant:32],
        [self.voiceBtn.heightAnchor constraintEqualToConstant:32],

        [self.expandBtn.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:8],
       ( self.expandBtnTopConstraint = [self.expandBtn.topAnchor constraintEqualToAnchor:self.topAnchor constant:8]),
        [self.expandBtn.widthAnchor constraintEqualToConstant:32],
        [self.expandBtn.heightAnchor constraintEqualToConstant:32],
        
        // 输入框约束
        [self.composerView.leadingAnchor constraintEqualToAnchor:self.voiceBtn.trailingAnchor constant:8],
       ( self.textViewTopConstraint = [self.composerView.topAnchor constraintEqualToAnchor:self.topAnchor constant:4]),
        [self.composerView.trailingAnchor constraintEqualToAnchor:self.emoticonButton.leadingAnchor constant:-8],
       ( self.textViewHeightConstraint = [self.composerView.heightAnchor constraintEqualToConstant:kChatBarTextViewHeight]),
        
        // 按住说话按钮约束
        [self.talkButton.leadingAnchor constraintEqualToAnchor:self.voiceBtn.trailingAnchor constant:8],
        [self.talkButton.trailingAnchor constraintEqualToAnchor:self.emoticonButton.leadingAnchor constant:-8],
       ( self.talkButtonTopConstraint = [self.talkButton.topAnchor constraintEqualToAnchor:self.topAnchor constant:4]),
        [self.talkButton.heightAnchor constraintEqualToConstant:kChatBarTextViewHeight],
        
        // 表情按钮约束
        [self.emoticonButton.leadingAnchor constraintEqualToAnchor:self.composerView.trailingAnchor constant:8],
       ( self.emoticonButtonTopConstraint = [self.emoticonButton.topAnchor constraintEqualToAnchor:self.topAnchor constant:8]),
        [self.emoticonButton.widthAnchor constraintEqualToConstant:32],
        [self.emoticonButton.heightAnchor constraintEqualToConstant:32],
        
        // 更多按钮约束
        [self.moreBtn.leadingAnchor constraintEqualToAnchor:self.emoticonButton.trailingAnchor constant:8],
        [self.moreBtn.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-8],
       ( self.moreButtonTopConstraint = [self.moreBtn.topAnchor constraintEqualToAnchor:self.topAnchor constant:8]),
        [self.moreBtn.widthAnchor constraintEqualToConstant:32],
        [self.moreBtn.heightAnchor constraintEqualToConstant:32],
    ]];
    self.textViewHeightConstraint.priority = UILayoutPriorityDefaultHigh; // 优先级非必需，但有时可避免布局警告

    // 设置表情视图和更多功能视图的约束
    self.emojiKeyboard.translatesAutoresizingMaskIntoConstraints = NO;
    self.moreView.translatesAutoresizingMaskIntoConstraints = NO;
    
    [NSLayoutConstraint activateConstraints:@[
        [self.emojiKeyboard.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [self.emojiKeyboard.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [self.emojiKeyboard.topAnchor constraintEqualToAnchor:self.composerView.bottomAnchor constant:8],
        [self.emojiKeyboard.heightAnchor constraintEqualToConstant:kChatExtensionViewHeight],
        [self.moreView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [self.moreView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [self.moreView.topAnchor constraintEqualToAnchor:self.composerView.bottomAnchor constant:8],
        [self.moreView.heightAnchor constraintEqualToConstant:kChatExtensionViewHeight]
    ]];
}

#pragma mark - Mode Switching

- (void)setCurrentMode:(LHChatBarMode)currentMode {
    if (_currentMode == currentMode) return;
    
    _currentMode = currentMode;
    
    // 更新UI状态
    switch (currentMode) {
        case LHChatBarModeDefault:
            [self setupDefaultMode];
            break;
        case LHChatBarModeVoice:
            [self setupVoiceMode];
            break;
        case LHChatBarModeKeyboard:
            [self setupKeyboardMode];
            break;
        case LHChatBarModeEmoticon:
            [self setupEmoticonMode];
            break;
        case LHChatBarModeMore:
            [self setupMoreMode];
            break;
    }
}

- (void)setupDefaultMode {
    [self.voiceBtn setImage:[UIImage imageNamed:@"record"] forState:UIControlStateNormal];
    self.composerView.hidden = NO;
    self.talkButton.hidden = YES;
    self.emojiKeyboard.hidden = YES;
    self.moreView.hidden = YES;

    [self.emoticonButton setImage:[UIImage imageNamed:@"emoji"] forState:UIControlStateNormal];
    [self.moreBtn setImage:[UIImage imageNamed:@"more"] forState:UIControlStateNormal];

    [self.textView resignFirstResponder];
    if (self.composerView.orderedItems.count > 0) {
        [self textViewChanged:self.textView];
    } else {
        self.textViewHeightConstraint.constant = kChatBarTextViewHeight;
        [self updateExpandButtonVisibilityForTextView:self.textView measuredHeight:kChatBarTextViewHeight];
        self.height = [LHChatBarView defaultBarHeight];
        CGFloat y = MAXScreenH - self.height;
        [self setTop: y];
        [self setTableViewBottom:y];
    }
}

- (void)setupVoiceMode {
    [self.voiceBtn setImage:[UIImage imageNamed:@"keyboard"] forState:UIControlStateNormal];
    self.composerView.hidden = YES;
    self.textViewHeightConstraint.constant = kChatBarTextViewHeight;
    self.talkButton.hidden = NO;
    self.emojiKeyboard.hidden = YES;
    self.moreView.hidden = YES;
    [self.emoticonButton setImage:[UIImage imageNamed:@"emoji"] forState:UIControlStateNormal];
    [self.moreBtn setImage:[UIImage imageNamed:@"more"] forState:UIControlStateNormal];
    
    [self.textView resignFirstResponder];
    [self updateExpandButtonVisibilityForTextView:self.textView measuredHeight:kChatBarTextViewHeight];
    
    self.height = [LHChatBarView defaultBarHeight];
    CGFloat y = MAXScreenH - self.height;
    [self setTop: y];
    [self setTableViewBottom:y];
}

- (void)setupKeyboardMode {
    [self.voiceBtn setImage:[UIImage imageNamed:@"record"] forState:UIControlStateNormal];
    self.composerView.hidden = NO;
    self.talkButton.hidden = YES;
    self.emojiKeyboard.hidden = YES;
    self.moreView.hidden = YES;
    [self.emoticonButton setImage:[UIImage imageNamed:@"emoji"] forState:UIControlStateNormal];
    [self.moreBtn setImage:[UIImage imageNamed:@"more"] forState:UIControlStateNormal];
    [self.textView becomeFirstResponder];
    [self textViewChanged:self.textView];
}

- (void)setupEmoticonMode {
    [self.voiceBtn setImage:[UIImage imageNamed:@"record"] forState:UIControlStateNormal];
    self.composerView.hidden = NO;
    self.talkButton.hidden = YES;
    [self.emoticonButton setImage:[UIImage imageNamed:@"keyboard"] forState:UIControlStateNormal];
    [self.moreBtn setImage:[UIImage imageNamed:@"more"] forState:UIControlStateNormal];
    
    [self showEmoticonView];
    [self.textView resignFirstResponder];
}

- (void)setupMoreMode {
    [self.voiceBtn setImage:[UIImage imageNamed:@"record"] forState:UIControlStateNormal];
    self.composerView.hidden = NO;
    self.talkButton.hidden = YES;
    [self.emoticonButton setImage:[UIImage imageNamed:@"emoji"] forState:UIControlStateNormal];
    [self.moreBtn setImage:[UIImage imageNamed:@"keyboard"] forState:UIControlStateNormal];
    
    [self showMoreView];
    [self.textView resignFirstResponder];
}

#pragma mark - Button Actions

- (void)voiceBtnTapped {
    if (self.currentMode == LHChatBarModeVoice) {
        self.collectingVoiceAttachment = NO;
        self.currentMode = LHChatBarModeKeyboard;
    } else {
        self.currentMode = LHChatBarModeVoice;
    }
}

- (void)emoticonButtonTapped {
    if (self.currentMode == LHChatBarModeEmoticon) {
        self.currentMode = LHChatBarModeKeyboard;
    } else {
        self.currentMode = LHChatBarModeEmoticon;
    }
}

- (void)moreBtnTapped {
    if (self.currentMode == LHChatBarModeMore) {
        self.currentMode = LHChatBarModeKeyboard;
    } else {
        self.currentMode = LHChatBarModeMore;
    }
}

- (void)expandBtnTapped {
    [self.textView resignFirstResponder];
    [self hideKeyboard];

    UIWindow *mainWindow = ((AppDelegate *)[UIApplication sharedApplication].delegate).window;
    if (!mainWindow) {
        return;
    }

    [self.expandedTextOverlay removeFromSuperview];
    self.expandedTextWindow.hidden = YES;
    self.expandedTextWindow = nil;

    UIWindow *editorWindow = [[UIWindow alloc] initWithFrame:mainWindow.bounds];
    editorWindow.windowLevel = UIWindowLevelNormal + 1;
    editorWindow.backgroundColor = [UIColor clearColor];
    UIViewController *rootController = [[UIViewController alloc] init];
    rootController.view.backgroundColor = [UIColor clearColor];
    editorWindow.rootViewController = rootController;
    self.expandedTextWindow = editorWindow;

    CGFloat statusBarHeight = ((AppDelegate *)[UIApplication sharedApplication].delegate).statusBarHeight;
    UIView *overlay = [[UIView alloc] initWithFrame:CGRectMake(0, statusBarHeight, editorWindow.bounds.size.width, editorWindow.bounds.size.height - statusBarHeight)];
    overlay.backgroundColor = [UIColor whiteColor];
    overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

    UIView *toolbar = [[UIView alloc] init];
    toolbar.translatesAutoresizingMaskIntoConstraints = NO;
    toolbar.backgroundColor = [UIColor whiteColor];
    [overlay addSubview:toolbar];

    UIButton *backButton = [UIButton buttonWithType:UIButtonTypeCustom];
    [backButton setImage:[UIImage imageNamed:@"blackback"] forState:UIControlStateNormal];
    backButton.contentHorizontalAlignment = UIControlContentHorizontalAlignmentCenter;
    backButton.translatesAutoresizingMaskIntoConstraints = NO;
    [backButton addTarget:self action:@selector(finishExpandedTextEditor) forControlEvents:UIControlEventTouchUpInside];
    [toolbar addSubview:backButton];

    UIView *separator = [[UIView alloc] init];
    separator.backgroundColor = [UIColor colorWithWhite:0.9 alpha:1.0];
    separator.translatesAutoresizingMaskIntoConstraints = NO;
    [toolbar addSubview:separator];

    UITextView *editorTextView = [[UITextView alloc] init];
    editorTextView.font = self.textView.font ?: [UIFont systemFontOfSize:16];
    editorTextView.text = self.textView.text;
    editorTextView.alwaysBounceVertical = YES;
    editorTextView.translatesAutoresizingMaskIntoConstraints = NO;
    [overlay addSubview:editorTextView];

    [rootController.view addSubview:overlay];
    self.expandedTextOverlay = overlay;
    self.expandedTextView = editorTextView;

    [NSLayoutConstraint activateConstraints:@[
        [toolbar.leadingAnchor constraintEqualToAnchor:overlay.leadingAnchor],
        [toolbar.trailingAnchor constraintEqualToAnchor:overlay.trailingAnchor],
        [toolbar.topAnchor constraintEqualToAnchor:overlay.topAnchor],
        [toolbar.heightAnchor constraintEqualToConstant:44],

        [backButton.leadingAnchor constraintEqualToAnchor:toolbar.leadingAnchor constant:12],
        [backButton.topAnchor constraintEqualToAnchor:toolbar.topAnchor],
        [backButton.bottomAnchor constraintEqualToAnchor:toolbar.bottomAnchor],
        [backButton.widthAnchor constraintEqualToConstant:44],

        [separator.leadingAnchor constraintEqualToAnchor:toolbar.leadingAnchor],
        [separator.trailingAnchor constraintEqualToAnchor:toolbar.trailingAnchor],
        [separator.bottomAnchor constraintEqualToAnchor:toolbar.bottomAnchor],
        [separator.heightAnchor constraintEqualToConstant:0.5],

        [editorTextView.leadingAnchor constraintEqualToAnchor:overlay.leadingAnchor constant:12],
        [editorTextView.trailingAnchor constraintEqualToAnchor:overlay.trailingAnchor constant:-12],
        [editorTextView.topAnchor constraintEqualToAnchor:toolbar.bottomAnchor constant:8],
        [editorTextView.bottomAnchor constraintEqualToAnchor:overlay.bottomAnchor constant:-12]
    ]];

    NSRange endRange = NSMakeRange(editorTextView.text.length, 0);
    editorTextView.selectedRange = endRange;
    [editorWindow makeKeyAndVisible];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [editorTextView becomeFirstResponder];
    });
}

- (void)finishExpandedTextEditor {
    self.textView.text = self.expandedTextView.text ?: @"";
    [self.composerView notifyActiveTextChanged];
    [self.expandedTextView resignFirstResponder];
    [self.expandedTextOverlay removeFromSuperview];
    self.expandedTextOverlay = nil;
    self.expandedTextView = nil;
    self.expandedTextWindow.hidden = YES;
    self.expandedTextWindow = nil;
    [((AppDelegate *)[UIApplication sharedApplication].delegate).window makeKeyWindow];
    [self.textView becomeFirstResponder];
}

- (LHContentModel *)contentModel {
    NSArray<LHCardDraftItem *> *items = self.composerView.orderedItems;
    BOOL hasAttachments = [items indexOfObjectPassingTest:^BOOL(LHCardDraftItem *item, NSUInteger idx, BOOL *stop) {
        return item.isFileItem;
    }] != NSNotFound;
    if (!hasAttachments) {
        NSMutableString *plainText = [NSMutableString string];
        for (LHCardDraftItem *item in items) {
            if (item.kind == LHCardDraftItemKindText && item.text.length > 0) {
                [plainText appendString:item.text];
            }
        }
        return [LHContentModel contentModelWitiPhotos:self.photos words:plainText.copy];
    }

    LHContentModel *model = [LHContentModel contentModelWitiPhotos:nil words:nil];
    LHCardAttachmentModel *card = [LHCardAttachmentModel new];
    card.items = [[NSArray alloc] initWithArray:items copyItems:YES];
    model.cardAttachment = card;
    return model;
}

#pragma mark - Extension View Animation

- (void)showEmoticonView {
    self.emojiKeyboard.hidden = NO;
    self.moreView.hidden = YES;
    [self textViewChanged:self.textView];
}

- (void)showMoreView {
    self.emojiKeyboard.hidden = YES;
    self.moreView.hidden = NO;
    [self textViewChanged:self.textView];
}

#pragma mark - LHChatBarMoreViewDelegate
- (BOOL)prepareAttachmentSelection {
    self.selectingCardAttachment = self.composerView.orderedItems.count > 0;
    if (self.selectingCardAttachment && self.composerView.fileItemCount >= 10) {
        self.selectingCardAttachment = NO;
        [HQCustomToast showDialog:NSLocalizedString(@"Card_attachment_limit", @"最多添加 10 个附件")];
        return NO;
    }
    return YES;
}

- (void)moreViewTakePicAction:(LHChatBarMoreView *)moreView {
    if (![self prepareAttachmentSelection]) return;
    if (![UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypeCamera]) {
        self.selectingCardAttachment = NO;
        UIAlertView *alertView = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"Error", @"错误")
                                                            message:NSLocalizedString(@"No_camera_on_device", @"设备没有摄像头")
                                                           delegate:nil
                                                  cancelButtonTitle:NSLocalizedString(@"OK", @"好的")
                                                  otherButtonTitles: nil];
        [alertView show];
    } else {
        UIImagePickerController *picker = [[UIImagePickerController alloc] init];
        picker.delegate = self;
        picker.allowsEditing = NO;
        picker.sourceType = UIImagePickerControllerSourceTypeCamera;
        picker.mediaTypes = self.selectingCardAttachment ? @[(__bridge NSString *)kUTTypeImage, (__bridge NSString *)kUTTypeMovie] : @[(__bridge NSString *)kUTTypeImage];
        
        if (![LHTools cameraLimit]) {
            self.selectingCardAttachment = NO;
            [LHTools showPermissionSettingAlertWithMessage:NSLocalizedString(@"allow_LHChatUI_to_access_your_camera", @"请在iPhone的设置-隐私-相机选项中,允许LHChatUI访问你的相机")
                                   presentingViewController:self.viewController];
            return;
        }
        picker.modalPresentationStyle = UIModalPresentationFullScreen;
        [self.viewController presentViewController:picker animated:YES completion:nil];
    }
}


- (void)moreViewPhotoAction:(LHChatBarMoreView *)moreVie {
    if (![self prepareAttachmentSelection]) return;
    if (![LHTools photoLimit]) {
        self.selectingCardAttachment = NO;
        [LHTools showPermissionSettingAlertWithMessage:NSLocalizedString(@"allow_LHChatUI_to_access_your_photos", @"请在iPhone的设置-隐私-照片选项中,允许LHChatUI访问你的照片")
                               presentingViewController:self.viewController];
        return;
    }
    
    TZImagePickerController *imagePickerVc = [[TZImagePickerController alloc] initWithMaxImagesCount:(self.selectingCardAttachment ? 10 - self.composerView.fileItemCount : 9) delegate:self];
    [MAXUtils configurePhotoPickerNavigation:imagePickerVc];
    imagePickerVc.alwaysEnableDoneBtn = NO;
    imagePickerVc.allowPickingVideo = YES;
    imagePickerVc.allowTakePicture = NO;
    imagePickerVc.allowPickingOriginalPhoto = NO;
    imagePickerVc.modalPresentationStyle = UIModalPresentationFullScreen;
    [self.viewController presentViewController:imagePickerVc animated:YES completion:nil];
}

-(void)showAlertForPermissionError {
    UIAlertController *alertController = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"permission_required", @"权限不足") message:NSLocalizedString(@"permission_need_enabled", @"此业务需要开通，请联系App管理员。") preferredStyle:UIAlertControllerStyleAlert];
    [alertController addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"Confirm", @"确定") style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        
    }]];
    
    [self.viewController presentViewController:alertController animated:YES completion:nil];
}

- (void)moreViewLocationAction:(LHChatBarMoreView *)moreView {
    bool disableSendLocation = [MAXUtils getAppSwitch:@"disable_send_location"];
    if (disableSendLocation) {
        [self showAlertForPermissionError];
        return;
    }
    // 进入定位页面，获取定位信息
    if (self.delegate && [self.delegate respondsToSelector:@selector(chatViewSendLocation)]) {
 
        [self.delegate chatViewSendLocation];
    }
}

- (void)moreViewFileAction:(LHChatBarMoreView *)moreView {
    if (![self prepareAttachmentSelection]) return;
     // 进入页面管理，选择文件
    
    if (SystemVersion >=  11.0) {
        [self displayChooseFileViewController];
    } else {
        ICDocumentViewController *docVC = [[ICDocumentViewController alloc] init];
        docVC.delegate = self;
        NSString *filePath = [[[[BMXClient sharedClient] chatService] attachmentDir] stringByAppendingPathComponent:@"file"];
        NSFileManager *fileManager = [NSFileManager defaultManager];
        if (![fileManager fileExistsAtPath:filePath]) {
            [fileManager createDirectoryAtPath:filePath withIntermediateDirectories:YES attributes:nil error:nil];
            
            NSString *testFile = @"test";
            [testFile writeToFile:[filePath stringByAppendingPathComponent:@"test.text"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
            
        }
        docVC.filePath = filePath;
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:docVC];
        nav.modalPresentationStyle = UIModalPresentationFullScreen;
        [self.viewController presentViewController:nav animated:YES completion:nil];
    }
}

- (void)moreViewVideoAction:(LHChatBarMoreView *)moreView {

    MAXLog(@"点击小视频");
    
    [self resignFirstResponder];
    if (![[VideoManager shareManager] canRecordViedo]) {
        self.collectingVideoAttachment = NO;
        [LHTools showPermissionSettingAlertWithMessage:NSLocalizedString(@"allow_MaxIM_to_access_your_camera_and_microphone", @"请在iPhone的设置-隐私选项中，允许Lanying IM访问你的摄像头和麦克风。")
                               presentingViewController:self.viewController];
    } else {
        [NSTimer scheduledTimerWithTimeInterval:0.3 target:self selector:@selector(videoViewWillAppear) userInfo:nil repeats:NO]; // 待动画完成
    }
}

- (void)moreViewVideoCallAction:(LHChatBarMoreView *)moreView {
    MAXLog(@"点击视频通话");
    if (self.delegate && [self.delegate respondsToSelector:@selector(chatViewVideoCall)]) {
        [self.delegate chatViewVideoCall];
    }
}

- (void)moreViewVoiceCallAction:(LHChatBarMoreView *)moreView {
    MAXLog(@"点击语音通话");
    if (self.delegate && [self.delegate respondsToSelector:@selector(chatViewVoiceCall)]) {
        [self.delegate chatViewVoiceCall];
    }
}

- (void)videoViewWillAppear {
    VideoView *videoView = [[VideoView alloc] initWithFrame:CGRectMake(0, 0, MAXScreenW, MAXScreenH)];
    UIWindow *window = ((AppDelegate *)[UIApplication sharedApplication].delegate).window;
    [self.viewController.view addSubview:videoView];
    self.videoView = videoView;
    videoView.hidden = YES;
    
    if (self.delegate && [self.delegate respondsToSelector:@selector(chatViewSendVideoWithVideoView:)]) {
        [self.delegate chatViewSendVideoWithVideoView:videoView];
    }
}

- (void)displayChooseFileViewController {
    // Accept any ordinary data file. Database and archive types (including
    // SQLite and ZIP) conform to public.data but not necessarily public.content.
    NSArray *documentTypes = @[@"public.data"];
    UIDocumentPickerViewController *vc = [[UIDocumentPickerViewController alloc] initWithDocumentTypes:documentTypes inMode:UIDocumentPickerModeOpen];
//    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];

    vc.delegate = self;
    vc.modalPresentationStyle = UIModalPresentationFullScreen;
    [self.viewController presentViewController:vc animated:YES completion:nil];}

#pragma mark - UITextViewDelegate
- (void)textViewDidChange:(UITextView *)textView {
    [self textViewChanged:textView];
}

- (BOOL)textView:(UITextView *)textView shouldChangeTextInRange:(NSRange)range replacementText:(NSString *)text {
    if (!text.length) {
        return YES;
    }
    else {
        if ([text isEqualToString:@"@"]) {
            [self.delegate inputat];
        }
        // 判断按了return(send) 调用发送内容的方法
        if ([text isEqualToString:@"\n"]) {
            if (self.sendContent && self.sendContent(self.contentModel)) {
                [self resetState];
            }
            return NO;
        }
        return YES;
    }
}

- (BOOL)textViewShouldBeginEditing:(UITextView *)textView {
    [[NSNotificationCenter defaultCenter] postNotificationName:@"ChatTextFieldBegin" object:nil];
    return YES;
}

- (BOOL)textViewShouldEndEditing:(UITextView *)textView {
    [[NSNotificationCenter defaultCenter] postNotificationName:@"ChatTextFieldEnd" object:nil];
    return YES;
    
}

#pragma mark - UIImagePickerControllerDelegate

- (void)imagePickerController:(UIImagePickerController *)picker didFinishPickingMediaWithInfo:(NSDictionary *)info {
    BOOL cardAttachment = self.selectingCardAttachment;
    self.selectingCardAttachment = NO;
    NSString *mediaType = info[UIImagePickerControllerMediaType];
    NSURL *videoURL = info[UIImagePickerControllerMediaURL];
    if (cardAttachment && [mediaType isEqualToString:(__bridge NSString *)kUTTypeMovie] && videoURL.isFileURL) {
        AVURLAsset *asset = [AVURLAsset URLAssetWithURL:videoURL options:nil];
        NSInteger duration = (NSInteger)CMTimeGetSeconds(asset.duration);
        UIImage *thumbnail = [[VideoManager shareManager] getVideoPreViewImage:videoURL];
        [picker dismissViewControllerAnimated:YES completion:^{
            [self insertRecordedVideoAtPath:videoURL.path thumbnail:thumbnail duration:duration];
        }];
        return;
    }
    UIImage *orgImage = info[UIImagePickerControllerOriginalImage];
    [picker dismissViewControllerAnimated:YES completion:^{
        if (cardAttachment) {
            LHCardDraftItem *item = [LHCardDraftItem imageItemWithImage:orgImage];
            if (item) [self insertCardDraftItems:@[item]];
            return;
        }
        self.photos = [LHPhotosModel photosModelWitiPhotos:@[orgImage] originalPhoto:NO];
        if (self.sendContent && self.sendContent(self.contentModel)) {
            [self resetState];
        }
    }];
}

- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker {
    BOOL restoreComposer = self.selectingCardAttachment;
    self.selectingCardAttachment = NO;
    [picker dismissViewControllerAnimated:YES completion:^{
        if (restoreComposer) [self restoreComposerFocus];
    }];
}

- (void)tz_imagePickerControllerDidCancel:(TZImagePickerController *)picker {
    BOOL restoreComposer = self.selectingCardAttachment;
    self.selectingCardAttachment = NO;
    if (restoreComposer) [self restoreComposerFocus];
}


#pragma mark - TZImagePickerControllerDelegate
// 相册选的图片
- (void)imagePickerController:(TZImagePickerController *)picker didFinishPickingPhotos:(NSArray *)photos sourceAssets:(NSArray *)assets isSelectOriginalPhoto:(BOOL)isSelectOriginalPhoto {
    if (self.selectingCardAttachment) {
        self.selectingCardAttachment = NO;
        if (photos.count > 0) {
            NSMutableArray<LHCardDraftItem *> *items = [NSMutableArray arrayWithCapacity:photos.count];
            for (UIImage *image in photos) {
                LHCardDraftItem *item = [LHCardDraftItem imageItemWithImage:image];
                if (item) [items addObject:item];
            }
            [self insertCardDraftItems:items];
        }
        return;
    }
    self.photos = [LHPhotosModel photosModelWitiPhotos:photos originalPhoto:isSelectOriginalPhoto];
    if (self.sendContent && self.sendContent(self.contentModel)) {
        [self resetState];
    }
}

- (void)imagePickerController:(TZImagePickerController *)picker didFinishPickingVideo:(UIImage *)coverImage sourceAssets:(PHAsset *)asset {
    PHVideoRequestOptions *options = [[PHVideoRequestOptions alloc] init];
    options.version = PHVideoRequestOptionsVersionOriginal; // 获取原始视频
    __weak typeof(self) weakSelf = self;

    [[PHImageManager defaultManager] requestAVAssetForVideo:asset
                                                       options:options
                                                 resultHandler:^(AVAsset * _Nullable avAsset,
                                                                 AVAudioMix * _Nullable audioMix,
                                                                 NSDictionary * _Nullable info) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if ([avAsset isKindOfClass:[AVURLAsset class]]) {
            AVURLAsset *urlAsset = (AVURLAsset *)avAsset;
            NSURL *videoURL = urlAsset.URL;
            dispatch_async(dispatch_get_main_queue(), ^{
                if (strongSelf.selectingCardAttachment) {
                    strongSelf.selectingCardAttachment = NO;
                    NSInteger duration = (NSInteger)CMTimeGetSeconds(avAsset.duration);
                    [strongSelf insertRecordedVideoAtPath:videoURL.path thumbnail:coverImage duration:duration];
                } else {
                    NSDictionary *userInfo = @{VideoPathKey : videoURL.path};
                    [strongSelf routerEventWithName:GXRouterEventVideoRecordFinish userInfo:userInfo];
                }
            });
        }
    }];
}

#pragma mark - ICDocumentDelegate
- (void)selectedFileName:(NSString *)fileName {
    MAXLog(@"%@", fileName);

    if (fileName.length > 0) {
        if (self.delegate && [self.delegate respondsToSelector:@selector(chatViewSelectedFile:)]) {
            [self.delegate chatViewSelectedFile:fileName];
        }
    }
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentAtURL:(NSURL *)url {
    MAXLog(@"%@", url);
    
    BOOL fileUrlAuthorized = [url startAccessingSecurityScopedResource];
    NSFileCoordinator *fileCoordinator = [[NSFileCoordinator alloc] init];
    NSError *coordinationError;
    [fileCoordinator coordinateReadingItemAtURL:url options:0 error:&coordinationError byAccessor:^(NSURL *newURL) {
        NSString *fileName = [newURL lastPathComponent];
        NSError *readError = nil;
        NSData *fileData = [NSData dataWithContentsOfURL:newURL options:NSDataReadingMappedIfSafe error:&readError];
        if (readError || !fileData) {
            self.selectingCardAttachment = NO;
            return;
        }
        if (self.selectingCardAttachment) {
            self.selectingCardAttachment = NO;
            LHCardDraftItem *item = [LHCardDraftItem fileItemWithData:fileData displayName:fileName];
            if (item) [self insertCardDraftItems:@[item]];
        } else if (self.delegate && [self.delegate respondsToSelector:@selector(chatViewSelectedFileData:displayName:)]) {
            [self.delegate chatViewSelectedFileData:fileData displayName:fileName];
        }
    }];
    if (coordinationError) {
        self.selectingCardAttachment = NO;
    }
    if (fileUrlAuthorized) {
        [url stopAccessingSecurityScopedResource];
    }
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {
    BOOL restoreComposer = self.selectingCardAttachment;
    self.selectingCardAttachment = NO;
    if (restoreComposer) [self restoreComposerFocus];
}

- (void)insertCardDraftItems:(NSArray<LHCardDraftItem *> *)items {
    if (![self.composerView insertDraftItemsAtCursor:items]) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"Add_attachment", @"添加附件")
                                                                       message:NSLocalizedString(@"Card_attachment_limit", @"最多添加 10 个附件")
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"OK", @"好的") style:UIAlertActionStyleDefault handler:nil]];
        [self.viewController presentViewController:alert animated:YES completion:nil];
        return;
    }
    self.currentMode = LHChatBarModeKeyboard;
    self.textView = self.composerView.activeTextView;
    [self textViewChanged:self.textView];
    [self restoreComposerFocus];
}

- (void)restoreComposerFocus {
    self.composerFocusRestorePending = YES;
    self.currentMode = LHChatBarModeKeyboard;
    self.textView = self.composerView.activeTextView;
    if (!self.viewController.presentedViewController && self.viewController.view.window) {
        [self restoreComposerFocusIfNeeded];
    }
}

- (void)restoreComposerFocusIfNeeded {
    if (!self.composerFocusRestorePending) return;
    self.composerFocusRestorePending = NO;
    self.currentMode = LHChatBarModeKeyboard;
    self.textView = self.composerView.activeTextView;
    [self.textView becomeFirstResponder];
}

- (void)insertRecordedVoiceAtPath:(NSString *)path duration:(NSInteger)duration {
    self.collectingVoiceAttachment = NO;
    LHCardDraftItem *item = [LHCardDraftItem voiceItemWithPath:path
                                                  displayName:path.lastPathComponent
                                                     mimeType:@"audio/mp4"
                                                     duration:duration];
    if (item) [self insertCardDraftItems:@[item]];
}

- (void)insertRecordedVideoAtPath:(NSString *)path thumbnail:(UIImage *)thumbnail duration:(NSInteger)duration {
    self.collectingVideoAttachment = NO;
    LHCardDraftItem *item = [LHCardDraftItem videoItemWithPath:path
                                                thumbnailPath:nil
                                               thumbnailImage:thumbnail
                                                  displayName:path.lastPathComponent
                                                     mimeType:@"video/mp4"
                                                     duration:duration
                                                         size:thumbnail.size];
    if (item) [self insertCardDraftItems:@[item]];
}

- (void)cancelAttachmentCapture {
    BOOL restoreComposer = self.collectingVoiceAttachment || self.collectingVideoAttachment || self.selectingCardAttachment;
    self.collectingVoiceAttachment = NO;
    self.collectingVideoAttachment = NO;
    self.selectingCardAttachment = NO;
    self.composerFocusRestorePending = NO;
    if (restoreComposer) [self restoreComposerFocus];
}

- (void)previewDraftItem:(LHCardDraftItem *)item {
    if (item.kind == LHCardDraftItemKindImage) {
        UIImage *image = item.image ?: [UIImage imageWithContentsOfFile:item.localPath];
        if (image) {
            LHPhotoPreviewController *preview = [LHPhotoPreviewController new];
            preview.models = @[image];
            preview.currentIndex = 0;
            preview.modalPresentationStyle = UIModalPresentationFullScreen;
            [self.viewController presentViewController:preview animated:YES completion:nil];
            return;
        }
    }
    if (item.kind == LHCardDraftItemKindVideo && item.localPath.length > 0 &&
        [[NSFileManager defaultManager] fileExistsAtPath:item.localPath]) {
        [self.window endEditing:YES];
        ICAVPlayer *player = [[ICAVPlayer alloc] initWithPlayerURL:[NSURL fileURLWithPath:item.localPath]];
        UIWindow *keyWindow = UIApplication.sharedApplication.delegate.window;
        [player presentFromVideoView:self.viewController.view toContainer:keyWindow animated:YES completion:nil];
        return;
    }
    NSString *previewPath = item.localPath;
    NSError *previewError = nil;
    if (previewPath.length == 0 && item.kind == LHCardDraftItemKindFile && item.data) {
        [self removeDraftPreviewFile];
        NSURL *directory = [[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES]
            URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
        self.draftPreviewDirectoryURL = directory;
        if ([[NSFileManager defaultManager] createDirectoryAtURL:directory withIntermediateDirectories:YES
                                                     attributes:nil error:&previewError]) {
            NSString *name = item.displayName.lastPathComponent;
            if (name.length == 0 || [name isEqualToString:@"."] || [name isEqualToString:@".."]) name = @"file";
            NSURL *fileURL = [directory URLByAppendingPathComponent:name];
            if ([item.data writeToURL:fileURL options:NSDataWritingAtomic error:&previewError]) {
                previewPath = fileURL.path;
            }
        }
        if (previewError) [self removeDraftPreviewFile];
    }
    BOOL fileExists = previewPath.length > 0 && [[NSFileManager defaultManager] fileExistsAtPath:previewPath];
    if (fileExists) {
        self.documentInteractionController = [UIDocumentInteractionController interactionControllerWithURL:[NSURL fileURLWithPath:previewPath]];
        self.documentInteractionController.delegate = self;
        if ([self.documentInteractionController presentPreviewAnimated:YES]) return;
        [self removeDraftPreviewFile];
    }
    NSString *message = previewError.localizedDescription;
    if (message.length == 0 && fileExists) {
        NSString *extension = previewPath.pathExtension;
        message = extension.length > 0 ?
            [NSString stringWithFormat:NSLocalizedString(@"Card_preview_unsupported_with_type", @"系统暂不支持预览此格式（%@）"), extension] :
            NSLocalizedString(@"Card_preview_unsupported", @"系统暂不支持预览此格式");
    }
    if (message.length == 0) {
        message = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFileReadNoSuchFileError userInfo:nil].localizedDescription;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:item.displayName ?: NSLocalizedString(@"Card_attachment", @"附件")
                                                                   message:message
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"OK", @"好的") style:UIAlertActionStyleDefault handler:nil]];
    [self.viewController presentViewController:alert animated:YES completion:nil];
}

- (void)removeDraftPreviewFile {
    if (self.draftPreviewDirectoryURL) {
        [[NSFileManager defaultManager] removeItemAtURL:self.draftPreviewDirectoryURL error:nil];
        self.draftPreviewDirectoryURL = nil;
    }
}

- (void)documentInteractionControllerDidEndPreview:(UIDocumentInteractionController *)controller {
    [self removeDraftPreviewFile];
}

- (UIViewController *)documentInteractionControllerViewControllerForPreview:(UIDocumentInteractionController *)controller {
    return self.viewController;
}

#pragma mark - 公共方法
- (void)hideKeyboard {
    if (self.currentMode != LHChatBarModeDefault && self.currentMode != LHChatBarModeVoice) {
        self.currentMode = LHChatBarModeDefault;
    }
}

- (void)setText:(NSString *)text {
    [self.composerView setPlainText:text ?: @""];
    self.textView = self.composerView.activeTextView;
    [self textViewChanged:self.textView];

    dispatch_async(dispatch_get_main_queue(), ^{
        [self.textView becomeFirstResponder];
        NSRange endRange = NSMakeRange(self.textView.text.length, 0);
        self.textView.selectedRange = endRange;
    });
}

- (NSArray<LHCardDraftItem *> *)cardDraftItems {
    return self.composerView.orderedItems;
}

- (NSArray<LHCardDraftItem *> *)cardDraftItemsWithoutSync {
    return self.composerView.draftItemsWithoutSync;
}

- (void)restoreCardDraftItems:(NSArray<LHCardDraftItem *> *)items {
    [self.composerView setDraftItems:items ?: @[]];
    self.textView = self.composerView.activeTextView;
    [self textViewChanged:self.textView];
    if (self.attachmentStateChanged) {
        self.attachmentStateChanged(self.composerView.hasAttachments);
    }
}

- (void)insertTextAtCursor:(NSString *)text {
    [self.composerView appendTextAtCursor:text ?: @""];
    self.textView = self.composerView.activeTextView;
    [self.textView becomeFirstResponder];
}

#pragma mark - 私有方法
//重置状态
- (void)resetState {
    [self.composerView reset];
    self.textView = self.composerView.activeTextView;
    self.collectingVoiceAttachment = NO;
    self.collectingVideoAttachment = NO;
    self.selectingCardAttachment = NO;
    self.composerFocusRestorePending = NO;
    if (self.attachmentStateChanged) self.attachmentStateChanged(NO);
    [self hideKeyboard];
    _keyboardHeight = 0;
    self.contentModel = nil;
    self.photos = nil;
    // Reset the composer, bar and list together. Cleanup must not depend on
    // an animation completion that keyboard/layout animations can interrupt.
    [self textViewChanged:self.textView];
}

- (void)textViewChanged:(UITextView *)textView {
    if (textView != self.textView) {
        return;
    }
    CGFloat composerHeight = MAX(kChatBarTextViewHeight, self.composerView.desiredHeight);
    self.textViewHeightConstraint.constant = composerHeight;
    CGSize textSize = [textView sizeThatFits:CGSizeMake(CGRectGetWidth(textView.bounds), CGFLOAT_MAX)];
    [self updateExpandButtonVisibilityForTextView:textView measuredHeight:textSize.height];
    
    [UIView animateWithDuration:_animationDuration delay:0 options:(_animationCurve << 16 | UIViewAnimationOptionBeginFromCurrentState) animations:^{
        CGFloat keyboardHeight = self->_keyboardHeight;
        if (self.currentMode == LHChatBarModeMore || self.currentMode == LHChatBarModeEmoticon) {
            keyboardHeight = kChatExtensionViewHeight;
        } else if(self.currentMode == LHChatBarModeDefault){
            keyboardHeight = 0;
        }
        self.height = [LHChatBarView defaultBarHeight] + (composerHeight - kChatBarTextViewHeight) + keyboardHeight;
        CGFloat y = MAXScreenH - self.height;
        [self setTop: y];
        [self setTableViewBottom:y];
        [self layoutIfNeeded];
    } completion:^(BOOL finished) {
        if (self.currentMode != LHChatBarModeKeyboard || self->_keyboardHeight <= 0 ||
            self.tableView.isDragging || self.tableView.isDecelerating) {
            return;
        }
        // Card row heights/contentSize can settle after the frame observer ran.
        [self.tableView layoutIfNeeded];
        UIEdgeInsets insets = self.tableView.adjustedContentInset;
        CGFloat bottom = MAX(-insets.top, self.tableView.contentSize.height + insets.bottom - CGRectGetHeight(self.tableView.bounds));
        [self.tableView setContentOffset:CGPointMake(self.tableView.contentOffset.x, bottom) animated:NO];
    }];
}

- (void)updateExpandButtonVisibilityForTextView:(UITextView *)textView measuredHeight:(CGFloat)measuredHeight {
    if (textView != self.textView) {
        return;
    }
    CGFloat lineHeight = textView.font.lineHeight ?: kChatInputTextViewFont;
    CGFloat threeLineHeight = lineHeight * 3 + textView.textContainerInset.top + textView.textContainerInset.bottom;
    BOOL shouldShowExpand = !self.composerView.hidden && measuredHeight >= threeLineHeight;
    self.expandButtonVisible = shouldShowExpand;
    self.expandBtn.hidden = !shouldShowExpand;
    self.voiceBtnTopConstraint.constant = shouldShowExpand ? 45 : 8;
    self.expandBtnTopConstraint.constant = 8;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)setTop:(CGFloat)y{
    self.y = y;
}

- (void)setTableViewBottom:(CGFloat)bottom {
    CGFloat h = bottom - CGRectGetMinY(self.tableView.frame);
    if (self.superview && self.tableView.superview) {
        CGRect barFrame = [self.superview convertRect:self.frame toView:self.tableView.superview];
        h = CGRectGetMinY(barFrame) - CGRectGetMinY(self.tableView.frame);
    }
    self.tableView.height = MAX(0.0, h);
}

#pragma mark - Voice Recording
// 说话按钮
- (void)talkButtonDown:(UIButton *)sender
{
    self.voiceRecordingRequested = NO;
    self.collectingVoiceAttachment = self.composerView.orderedItems.count > 0;
    if (self.collectingVoiceAttachment && self.composerView.fileItemCount >= 10) {
        self.collectingVoiceAttachment = NO;
        [HQCustomToast showDialog:NSLocalizedString(@"Card_attachment_limit", @"最多添加 10 个附件")];
        return;
    }
    if (self.delegate && [self.delegate respondsToSelector:@selector(chatViewDidStartRecordingVoice:)]) {
        self.voiceRecordingRequested = YES;
        [self.delegate chatViewDidStartRecordingVoice:self];
    }
}

- (void)talkButtonUpInside:(UIButton *)sender
{
    if (!self.voiceRecordingRequested) return;
    self.voiceRecordingRequested = NO;
    if (self.delegate && [self.delegate respondsToSelector:@selector(chatViewDidStopRecordingVoice:)]) {
        [self.delegate chatViewDidStopRecordingVoice:self];
    }
}

- (void)talkButtonUpOutside:(UIButton *)sender
{
    if (!self.voiceRecordingRequested) return;
    self.voiceRecordingRequested = NO;
    if (self.delegate && [self.delegate respondsToSelector:@selector(chatViewDidCancelRecordingVoice:)]) {
        [self.delegate chatViewDidCancelRecordingVoice:self];
    }
}

- (void)talkButtonDragOutside:(UIButton *)sender
{
    if (!self.voiceRecordingRequested) return;
    if ([self.delegate respondsToSelector:@selector(chatViewDidDrag:)]) {
        [self.delegate chatViewDidDrag:NO];
    }
}

- (void)talkButtonDragInside:(UIButton *)sender
{
    if (!self.voiceRecordingRequested) return;
    if ([self.delegate respondsToSelector:@selector(chatViewDidDrag:)]) {
        [self.delegate chatViewDidDrag:YES];
    }
}

- (void)talkButtonTouchCancel:(UIButton *)sender
{
    [self talkButtonUpOutside:sender];
}


@end
