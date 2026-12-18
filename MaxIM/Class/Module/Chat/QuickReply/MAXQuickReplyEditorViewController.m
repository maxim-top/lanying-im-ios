#import "MAXQuickReplyEditorViewController.h"
#import "MAXQuickReplyModels.h"
#import "UIView+Addtions.h"
#import "UIViewController+CustomNavigationBar.h"

@interface MAXQuickReplyEditorViewController () <UITextViewDelegate>

@property (nonatomic, strong) NSArray<MAXQuickReplyGroup *> *groups;
@property (nonatomic, strong) MAXQuickReplyGroup *selectedGroup;
@property (nonatomic, strong, nullable) MAXQuickReplyItem *editingItem;
@property (nonatomic, copy) MAXQuickReplyEditorSaveHandler saveHandler;
@property (nonatomic, copy, nullable) MAXQuickReplyEditorDeleteHandler deleteHandler;

@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) UIButton *groupButton;
@property (nonatomic, strong) UITextView *contentView;
@property (nonatomic, strong) UILabel *placeholderLabel;
@property (nonatomic, strong) UIView *bottomActionView;
@property (nonatomic, strong) UIButton *saveButton;
@property (nonatomic, strong) UIButton *deleteButton;

@end

@implementation MAXQuickReplyEditorViewController

static CGFloat const kQuickReplyContentMinHeight = 90.0;
static CGFloat const kQuickReplyContentMaxLines = 20.0;
static CGFloat const kQuickReplyContentMaxVisibleRatio = 0.55;

- (instancetype)initWithGroups:(NSArray<MAXQuickReplyGroup *> *)groups
                 selectedGroup:(MAXQuickReplyGroup *)selectedGroup
                   editingItem:(MAXQuickReplyItem *)editingItem
                   saveHandler:(MAXQuickReplyEditorSaveHandler)saveHandler
                 deleteHandler:(MAXQuickReplyEditorDeleteHandler)deleteHandler {
    self = [super init];
    if (self) {
        _groups = groups ?: @[];
        _selectedGroup = selectedGroup ?: _groups.firstObject;
        _editingItem = editingItem;
        _saveHandler = [saveHandler copy];
        _deleteHandler = [deleteHandler copy];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor lh_colorWithHex:0xf4f5f7];
    self.navigationController.interactivePopGestureRecognizer.enabled = YES;
    NSString *navTitle = self.editingItem ? NSLocalizedString(@"quick_reply_editor_edit_title", nil) : NSLocalizedString(@"quick_reply_editor_new_title", nil);
    self.title = navTitle;
    [self setNavigationBarTitle:navTitle navLeftButtonIcon:@"blackback" navRightButtonTitle:nil];
    [self setupViews];
    [self reloadGroupButtonTitle];
    self.contentView.text = self.editingItem.content;
    [self updateContentViewHeight];
    self.placeholderLabel.hidden = self.contentView.text.length > 0;
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardWillChangeFrame:) name:UIKeyboardWillChangeFrameNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardWillHide:) name:UIKeyboardWillHideNotification object:nil];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)setupViews {
    self.scrollView = [[UIScrollView alloc] initWithFrame:CGRectMake(0,
                                                                     NavHeight,
                                                                     self.view.bounds.size.width,
                                                                     self.view.bounds.size.height - NavHeight)];
    self.scrollView.alwaysBounceVertical = YES;
    [self.view addSubview:self.scrollView];

    self.cardView = [[UIView alloc] initWithFrame:CGRectMake(16, 16, self.view.width - 32, 234)];
    self.cardView.backgroundColor = [UIColor whiteColor];
    self.cardView.layer.cornerRadius = 14;
    [self.scrollView addSubview:self.cardView];

    UILabel *groupLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, 18, 90, 20)];
    groupLabel.text = NSLocalizedString(@"quick_reply_group_label", nil);
    groupLabel.font = [UIFont boldSystemFontOfSize:15];
    [self.cardView addSubview:groupLabel];

    self.groupButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.groupButton.frame = CGRectMake(16, 46, self.cardView.width - 32, 40);
    self.groupButton.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    self.groupButton.backgroundColor = [UIColor lh_colorWithHex:0xf5f7fb];
    self.groupButton.layer.cornerRadius = 10;
    self.groupButton.contentEdgeInsets = UIEdgeInsetsMake(0, 12, 0, 12);
    [self.groupButton setTitleColor:[UIColor blackColor] forState:UIControlStateNormal];
    [self.groupButton addTarget:self action:@selector(selectGroupAction) forControlEvents:UIControlEventTouchUpInside];
    [self.cardView addSubview:self.groupButton];

    UILabel *contentLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, 104, 90, 20)];
    contentLabel.text = NSLocalizedString(@"quick_reply_content_label", nil);
    contentLabel.font = [UIFont boldSystemFontOfSize:15];
    [self.cardView addSubview:contentLabel];

    self.contentView = [[UITextView alloc] initWithFrame:CGRectMake(16, 132, self.cardView.width - 32, kQuickReplyContentMinHeight)];
    self.contentView.font = [UIFont systemFontOfSize:15];
    self.contentView.layer.cornerRadius = 10;
    self.contentView.layer.borderWidth = 1;
    self.contentView.layer.borderColor = [UIColor lh_colorWithHex:0xe2e6ee].CGColor;
    self.contentView.delegate = self;
    [self.cardView addSubview:self.contentView];

    self.placeholderLabel = [[UILabel alloc] initWithFrame:CGRectMake(22, 140, self.contentView.width - 12, 20)];
    self.placeholderLabel.text = NSLocalizedString(@"quick_reply_content_placeholder", nil);
    self.placeholderLabel.textColor = [UIColor lh_colorWithHex:0x9aa3b2];
    self.placeholderLabel.font = [UIFont systemFontOfSize:14];
    [self.cardView addSubview:self.placeholderLabel];

    CGFloat actionHeight = self.editingItem ? 108 : 56;
    self.bottomActionView = [[UIView alloc] initWithFrame:CGRectMake(0,
                                                                     CGRectGetMaxY(self.cardView.frame) + 12,
                                                                     self.view.bounds.size.width,
                                                                     actionHeight)];
    self.bottomActionView.backgroundColor = [UIColor lh_colorWithHex:0xf4f5f7];
    [self.scrollView addSubview:self.bottomActionView];

    CGFloat buttonHeight = 44;
    CGFloat buttonWidth = self.view.bounds.size.width - 32;
    self.saveButton = [UIButton buttonWithType:UIButtonTypeCustom];
    self.saveButton.frame = CGRectMake(16, 12, buttonWidth, buttonHeight);
    self.saveButton.backgroundColor = [UIColor whiteColor];
    self.saveButton.titleLabel.font = [UIFont fontWithName:@"PingFangSC-Regular" size:17];
    [self.saveButton setTitle:NSLocalizedString(@"quick_reply_save", nil) forState:UIControlStateNormal];
    [self.saveButton setTitleColor:[UIColor blackColor] forState:UIControlStateNormal];
    [self.saveButton addTarget:self action:@selector(saveAction) forControlEvents:UIControlEventTouchUpInside];
    [self.bottomActionView addSubview:self.saveButton];

    if (self.editingItem) {
        self.deleteButton = [UIButton buttonWithType:UIButtonTypeCustom];
        self.deleteButton.frame = CGRectMake(16, CGRectGetMaxY(self.saveButton.frame) + 8, buttonWidth, buttonHeight);
        self.deleteButton.backgroundColor = [UIColor whiteColor];
        self.deleteButton.titleLabel.font = [UIFont fontWithName:@"PingFangSC-Regular" size:17];
        [self.deleteButton setTitle:NSLocalizedString(@"quick_reply_delete_reply", nil) forState:UIControlStateNormal];
        [self.deleteButton setTitleColor:[UIColor lh_colorWithHex:0xEA6A57] forState:UIControlStateNormal];
        [self.deleteButton addTarget:self action:@selector(deleteAction) forControlEvents:UIControlEventTouchUpInside];
        [self.bottomActionView addSubview:self.deleteButton];
    }
    self.scrollView.contentSize = CGSizeMake(self.view.bounds.size.width, CGRectGetMaxY(self.bottomActionView.frame) + 16);
}

- (void)updateContentViewHeight {
    CGFloat lineHeight = self.contentView.font.lineHeight;
    CGFloat lineLimitedHeight = ceil(lineHeight * kQuickReplyContentMaxLines + self.contentView.textContainerInset.top + self.contentView.textContainerInset.bottom);
    CGFloat visibleLimitedHeight = floor(self.scrollView.bounds.size.height * kQuickReplyContentMaxVisibleRatio);
    CGFloat maxHeight = MAX(kQuickReplyContentMinHeight, MIN(lineLimitedHeight, visibleLimitedHeight));
    CGSize fittingSize = [self.contentView sizeThatFits:CGSizeMake(self.contentView.bounds.size.width, CGFLOAT_MAX)];
    CGFloat targetHeight = MIN(MAX(kQuickReplyContentMinHeight, ceil(fittingSize.height)), maxHeight);
    self.contentView.scrollEnabled = fittingSize.height > maxHeight;

    CGRect contentFrame = self.contentView.frame;
    if (fabs(contentFrame.size.height - targetHeight) > 0.5) {
        contentFrame.size.height = targetHeight;
        self.contentView.frame = contentFrame;
    }

    CGRect placeholderFrame = self.placeholderLabel.frame;
    placeholderFrame.origin.y = CGRectGetMinY(self.contentView.frame) + 8;
    self.placeholderLabel.frame = placeholderFrame;

    CGRect cardFrame = self.cardView.frame;
    cardFrame.size.height = CGRectGetMaxY(self.contentView.frame) + 12;
    self.cardView.frame = cardFrame;

    CGRect actionFrame = self.bottomActionView.frame;
    actionFrame.origin.y = CGRectGetMaxY(self.cardView.frame) + 12;
    self.bottomActionView.frame = actionFrame;
    self.scrollView.contentSize = CGSizeMake(self.view.bounds.size.width, CGRectGetMaxY(self.bottomActionView.frame) + 16);
    [self scrollActionAreaVisibleIfNeededAnimated:NO];
}

- (void)keyboardWillChangeFrame:(NSNotification *)notification {
    CGRect keyboardFrame = [notification.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];
    CGRect keyboardFrameInView = [self.view convertRect:keyboardFrame fromView:nil];
    CGFloat overlap = MAX(0, CGRectGetMaxY(self.view.bounds) - CGRectGetMinY(keyboardFrameInView));
    [self updateScrollViewInsetsWithKeyboardHeight:overlap];
    [self scrollActionAreaVisibleIfNeededAnimated:YES];
}

- (void)keyboardWillHide:(NSNotification *)notification {
    [self updateScrollViewInsetsWithKeyboardHeight:0];
    [self scrollActionAreaVisibleIfNeededAnimated:YES];
}

- (void)updateScrollViewInsetsWithKeyboardHeight:(CGFloat)keyboardHeight {
    UIEdgeInsets insets = self.scrollView.contentInset;
    insets.bottom = keyboardHeight + 16;
    self.scrollView.contentInset = insets;
    self.scrollView.scrollIndicatorInsets = insets;
}

- (void)scrollActionAreaVisibleIfNeededAnimated:(BOOL)animated {
    if (!self.bottomActionView) {
        return;
    }
    CGRect visibleBounds = self.scrollView.bounds;
    visibleBounds.origin.y = self.scrollView.contentOffset.y;
    visibleBounds.size.height = MAX(0, visibleBounds.size.height - self.scrollView.contentInset.bottom);

    CGRect targetRect = CGRectInset(self.bottomActionView.frame, 0, -8);
    if (CGRectContainsRect(visibleBounds, targetRect)) {
        return;
    }
    [self.scrollView scrollRectToVisible:targetRect animated:animated];
}

- (void)reloadGroupButtonTitle {
    NSString *title = self.selectedGroup.name.length > 0 ? self.selectedGroup.name : NSLocalizedString(@"quick_reply_missing_group_select", nil);
    [self.groupButton setTitle:title forState:UIControlStateNormal];
}

- (void)selectGroupAction {
    if (self.groups.count == 0) {
        [self showAlertWithTitle:NSLocalizedString(@"quick_reply_missing_group", nil) message:NSLocalizedString(@"quick_reply_missing_group_msg", nil)];
        return;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"quick_reply_select_group", nil) message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    for (MAXQuickReplyGroup *group in self.groups) {
        [alert addAction:[UIAlertAction actionWithTitle:group.name style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            self.selectedGroup = group;
            [self reloadGroupButtonTitle];
        }]];
    }
    [alert addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"quick_reply_cancel", nil) style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)saveAction {
    NSString *content = [self.contentView.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!self.selectedGroup) {
        [self showAlertWithTitle:NSLocalizedString(@"quick_reply_missing_group", nil) message:NSLocalizedString(@"quick_reply_missing_group_select", nil)];
        return;
    }
    if (content.length == 0) {
        [self showAlertWithTitle:NSLocalizedString(@"quick_reply_content_empty", nil) message:NSLocalizedString(@"quick_reply_content_empty_msg", nil)];
        return;
    }
    NSString *title = content;
    if (self.saveHandler) {
        self.saveHandler(self.selectedGroup, title, content);
    }
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)deleteAction {
    UIAlertController *confirm = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"quick_reply_delete_confirm_title", nil)
                                                                     message:NSLocalizedString(@"quick_reply_delete_confirm_msg", nil)
                                                              preferredStyle:UIAlertControllerStyleAlert];
    [confirm addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"quick_reply_cancel", nil) style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [confirm addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"quick_reply_confirm", nil) style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *action) {
        if (weakSelf.deleteHandler) {
            weakSelf.deleteHandler();
        }
        [weakSelf.navigationController popViewControllerAnimated:YES];
    }]];
    [self presentViewController:confirm animated:YES completion:nil];
}

- (void)backAction {
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)textViewDidChange:(UITextView *)textView {
    [self updateContentViewHeight];
    self.placeholderLabel.hidden = textView.text.length > 0;
}

- (void)showAlertWithTitle:(NSString *)title message:(NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"quick_reply_confirm", nil) style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
