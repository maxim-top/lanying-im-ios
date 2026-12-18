//
//  LHChatVC.m
//  LHChatUI
//
//  Created by hyt on 2016/12/22.
//  Copyright © 2016年 hyt. All rights reserved.
//

#import "LHChatVC.h"
#import "NSString+Extention.h"
#import "LHChatBarView.h"
#import "LHContentModel.h"
#import "LHMessageModel.h"
#import "LHIMDBManager.h"
#import "LHTools.h"

#import "LHChatViewCell.h"
#import "LHChatTimeCell.h"
#import "SDImageCache.h"
#import "LHPhotoPreviewController.h"
#import "XSBrowserAnimateDelegate.h"

#import "BMXRecoderTools.h"
#import "BMXVoiceHud.h"

#import <floo-ios/floo_proxy.h>

#import "IMAcount.h"
#import "IMAcountInfoStorage.h"

#import "GroupDetailViewController.h"
#import "ChatRosterProfileViewController.h"
#import "TransterViewController.h"

#import "UIButton+Extention.h"
#import "MJRefresh.h"

#import "GroupCreateViewController.h"
#import "GroupOwnerTransterViewController.h"
#import "GroupAlreadyReadListViewController.h"

#import "BubbleViewAlertView.h"
#import "YYLabel.h"
#import "NSAttributedString+YYText.h"
#import "LocationManger.h"
#import "VideoView.h"
#import "VideoManager.h"
#import "ICAVPlayer.h"
#import <AVFoundation/AVFoundation.h>
#import <Photos/Photos.h>
#import <QuickLook/QuickLook.h>

#import <CoreLocation/CoreLocation.h>
#import "UIViewController+CustomNavigationBar.h"
#import "CallViewController.h"
#import "TextLayoutCache.h"
#import "MAXUtils.h"
#import "FraudNoticedIdStorage.h"
#import "TextRenderStorage.h"
#import "SupportsStorage.h"
#import "SupportStaffApi.h"
#import "LHChatWebBrowserController.h"
#import "BMXError+Description.h"
#import "MAXQuickReplyViewController.h"
#import "UserVerificationViewController.h"
#import "GroupPinnedMessageApi.h"
#import "GroupMutePolicy.h"
#import "MAXAvatarManager.h"

// A compact, full-width sheet shared by the attachment preview actions.
@interface MAXCardPreviewMenuController : UIViewController
@property (nonatomic, copy) void (^forwardAction)(void);
@property (nonatomic, copy) void (^downloadAction)(void);
@property (nonatomic, copy) void (^conversationAction)(BMXConversation *conversation);
@property (nonatomic, strong) UIView *panel;
@property (nonatomic, strong) UIStackView *recents;
@property (nonatomic, strong) NSMutableArray<BMXConversation *> *conversations;
@end

@implementation MAXCardPreviewMenuController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithWhite:0 alpha:0.35];
    UIButton *backdrop = [UIButton buttonWithType:UIButtonTypeCustom];
    backdrop.frame = self.view.bounds;
    backdrop.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [backdrop addTarget:self action:@selector(closeMenu) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:backdrop];
    self.panel = [UIView new];
    self.panel.backgroundColor = UIColor.systemBackgroundColor;
    self.panel.layer.cornerRadius = 16;
    self.panel.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
    self.panel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.panel];
    UILabel *title = [UILabel new];
    title.text = NSLocalizedString(@"Card_preview_forward_to", @"转发给");
    title.font = [UIFont boldSystemFontOfSize:17];
    title.translatesAutoresizingMaskIntoConstraints = NO;
    [self.panel addSubview:title];
    UIScrollView *scroll = [UIScrollView new];
    scroll.showsHorizontalScrollIndicator = NO;
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.panel addSubview:scroll];
    self.recents = [UIStackView new];
    self.recents.axis = UILayoutConstraintAxisHorizontal;
    self.recents.spacing = 12;
    self.recents.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:self.recents];
    UIButton *forward = [UIButton buttonWithType:UIButtonTypeSystem];
    [forward setTitle:NSLocalizedString(@"Forward", @"转发") forState:UIControlStateNormal];
    [forward setImage:[UIImage systemImageNamed:@"arrowshape.turn.up.right"] forState:UIControlStateNormal];
    [forward addTarget:self action:@selector(forwardTapped) forControlEvents:UIControlEventTouchUpInside];
    UIButton *download = [UIButton buttonWithType:UIButtonTypeSystem];
    [download setTitle:NSLocalizedString(@"Card_preview_download", @"下载") forState:UIControlStateNormal];
    [download setImage:[UIImage systemImageNamed:@"arrow.down.to.line"] forState:UIControlStateNormal];
    [download addTarget:self action:@selector(downloadTapped) forControlEvents:UIControlEventTouchUpInside];
    UIStackView *actions = [[UIStackView alloc] initWithArrangedSubviews:@[forward, download]];
    actions.distribution = UIStackViewDistributionFillEqually;
    actions.translatesAutoresizingMaskIntoConstraints = NO;
    [self.panel addSubview:actions];
    [NSLayoutConstraint activateConstraints:@[
        [self.panel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.panel.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.panel.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [self.panel.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-230],
        [title.topAnchor constraintEqualToAnchor:self.panel.topAnchor constant:18],
        [title.leadingAnchor constraintEqualToAnchor:self.panel.leadingAnchor constant:20],
        [scroll.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:16],
        [scroll.leadingAnchor constraintEqualToAnchor:self.panel.leadingAnchor constant:16],
        [scroll.trailingAnchor constraintEqualToAnchor:self.panel.trailingAnchor constant:-16],
        [scroll.heightAnchor constraintEqualToConstant:92],
        [self.recents.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor],
        [self.recents.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor],
        [self.recents.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor],
        [self.recents.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor],
        [self.recents.heightAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.heightAnchor],
        [actions.leadingAnchor constraintEqualToAnchor:self.panel.leadingAnchor constant:16],
        [actions.trailingAnchor constraintEqualToAnchor:self.panel.trailingAnchor constant:-16],
        [actions.topAnchor constraintEqualToAnchor:scroll.bottomAnchor constant:12],
        [actions.heightAnchor constraintEqualToConstant:54]
    ]];
    self.conversations = [NSMutableArray array];
    __weak typeof(self) weakSelf = self;
    [[[BMXClient sharedClient] chatService] getAllConversationsWithCompletion:^(BMXConversationList *list) {
        NSMutableArray *items = [NSMutableArray array];
        for (NSUInteger i = 0; i < list.size; i++) {
            BMXConversation *conversation = [list get:(int)i];
            if (conversation.conversationId > 0 && (conversation.type == BMXConversation_Type_Single || conversation.type == BMXConversation_Type_Group)) {
                [items addObject:conversation];
            }
        }
        [items sortUsingComparator:^NSComparisonResult(BMXConversation *a, BMXConversation *b) {
            long long first = MAX(a.lastMsg.serverTimestamp, a.lastMsg.clientTimestamp);
            long long second = MAX(b.lastMsg.serverTimestamp, b.lastMsg.clientTimestamp);
            if (first == second) return NSOrderedSame;
            return first > second ? NSOrderedAscending : NSOrderedDescending;
        }];
        NSArray *recent = [items subarrayWithRange:NSMakeRange(0, MIN(items.count, 12))];
        dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf showConversations:recent]; });
    }];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    self.panel.transform = CGAffineTransformMakeTranslation(0, self.panel.bounds.size.height);
    [UIView animateWithDuration:0.25 animations:^{ self.panel.transform = CGAffineTransformIdentity; }];
}
- (void)showConversations:(NSArray<BMXConversation *> *)conversations {
    [self.conversations addObjectsFromArray:conversations];
    for (BMXConversation *conversation in conversations) {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
        button.tag = [self.conversations indexOfObject:conversation];
        [button.widthAnchor constraintEqualToConstant:68].active = YES;
        UIImageView *avatar = [[UIImageView alloc] initWithFrame:CGRectMake(10, 0, 48, 48)];
        avatar.layer.cornerRadius = 8;
        avatar.clipsToBounds = YES;
        avatar.contentMode = UIViewContentModeScaleAspectFill;
        avatar.image = [UIImage imageNamed:@"contact_placeholder"];
        [button addSubview:avatar];
        UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(0, 54, 68, 34)];
        name.font = [UIFont systemFontOfSize:12];
        name.textAlignment = NSTextAlignmentCenter;
        name.numberOfLines = 2;
        name.text = [NSString stringWithFormat:@"%lld", conversation.conversationId];
        [button addSubview:name];
        [button addTarget:self action:@selector(conversationTapped:) forControlEvents:UIControlEventTouchUpInside];
        [self.recents addArrangedSubview:button];
        if (conversation.type == BMXConversation_Type_Group) {
            [[[BMXClient sharedClient] groupService] searchWithGroupId:conversation.conversationId forceRefresh:NO completion:^(BMXGroup *group, BMXError *error) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (!group || error) return;
                    name.text = group.name;
                    [[MAXAvatarManager sharedManager] showAvatarForGroup:group inImageView:avatar];
                });
            }];
        } else {
            [[[BMXClient sharedClient] rosterService] searchWithRosterId:conversation.conversationId forceRefresh:NO completion:^(BMXRosterItem *roster, BMXError *error) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (!roster || error) return;
                    name.text = [MAXUtils getRosterDisplayName:roster];
                    [[MAXAvatarManager sharedManager] showAvatarForRoster:roster inImageView:avatar];
                });
            }];
        }
    }
}
- (void)closeMenu { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)forwardTapped {
    void (^action)(void) = self.forwardAction;
    [self dismissViewControllerAnimated:YES completion:action];
}
- (void)downloadTapped {
    void (^action)(void) = self.downloadAction;
    [self dismissViewControllerAnimated:YES completion:action];
}
- (void)conversationTapped:(UIButton *)sender {
    BMXConversation *conversation = self.conversations[sender.tag];
    void (^action)(BMXConversation *) = self.conversationAction;
    [self dismissViewControllerAnimated:YES completion:^{ if (action) action(conversation); }];
}
@end

NSString *const kTableViewOffset = @"contentOffset";
NSString *const kTableViewFrame = @"frame";
NSString *const kChatBarFrame = @"frame";
NSUInteger const kMaxWaitTimes = 200;
static NSTimeInterval const kMessageLoadingTitleDelay = 2.0;
static NSInteger const MAXGroupPinnedMessageLimit = 5;

static NSAttributedString *MAXPinnedMessageTitle(NSString *operatorName, NSString *summary, UIFont *font) {
    CGFloat iconSize = 21.0;
    UIImageSymbolConfiguration *configuration = [UIImageSymbolConfiguration configurationWithPointSize:iconSize weight:UIImageSymbolWeightMedium];
    UIColor *pinColor = [UIColor lh_colorWithHex:0xFFD000];
    UIImage *pinImage = [[UIImage systemImageNamed:@"pin.circle.fill" withConfiguration:configuration] imageWithTintColor:pinColor renderingMode:UIImageRenderingModeAlwaysOriginal];
    NSTextAttachment *pinAttachment = [[NSTextAttachment alloc] init];
    pinAttachment.image = pinImage;
    pinAttachment.bounds = CGRectMake(0, (font.capHeight - iconSize) / 2.0, iconSize, iconSize);

    NSMutableAttributedString *title = [[NSMutableAttributedString alloc] initWithAttributedString:[NSAttributedString attributedStringWithAttachment:pinAttachment]];
    [title addAttribute:NSFontAttributeName value:font range:NSMakeRange(0, title.length)];
    NSString *text = [NSString stringWithFormat:@" %@: %@", operatorName ?: @"", summary ?: @""];
    [title appendAttributedString:[[NSAttributedString alloc] initWithString:text attributes:@{NSFontAttributeName: font, NSForegroundColorAttributeName: UIColor.blackColor}]];
    return title;
}

@interface MAXPinnedMessagesBannerView : UIView
@property (nonatomic, copy) dispatch_block_t tapHandler;
- (void)updateWithItem:(MAXGroupPinnedMessage *)item totalCount:(NSInteger)totalCount;
@end

@interface MAXPinnedMessagesBannerView ()
@property (nonatomic, strong) UIVisualEffectView *bottomBlurView;
@property (nonatomic, strong) UIView *backCard;
@property (nonatomic, strong) UIButton *frontCard;
@property (nonatomic, strong) UILabel *messageLabel;
@end

@implementation MAXPinnedMessagesBannerView
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.backgroundColor = UIColor.clearColor;
    self.hidden = YES;
    _bottomBlurView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleLight]];
    _bottomBlurView.contentView.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.80];
    [self addSubview:_bottomBlurView];
    _backCard = [[UIView alloc] initWithFrame:CGRectZero];
    _backCard.backgroundColor = UIColor.whiteColor;
    _backCard.layer.cornerRadius = 10.0;
    _backCard.layer.shadowColor = UIColor.blackColor.CGColor;
    _backCard.layer.shadowOpacity = 0.08;
    [self addSubview:_backCard];
    _frontCard = [UIButton buttonWithType:UIButtonTypeCustom];
    _frontCard.backgroundColor = UIColor.whiteColor;
    _frontCard.layer.cornerRadius = 10.0;
    _frontCard.layer.shadowColor = UIColor.blackColor.CGColor;
    _frontCard.layer.shadowOpacity = 0.12;
    _frontCard.layer.shadowRadius = 6.0;
    [_frontCard addTarget:self action:@selector(tapped) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_frontCard];
    _messageLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _messageLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    _messageLabel.textColor = UIColor.blackColor;
    _messageLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [_frontCard addSubview:_messageLabel];
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat inset = 12.0;
    self.bottomBlurView.frame = CGRectMake(0, -8, self.bounds.size.width, self.bounds.size.height + 8);
    self.backCard.frame = CGRectMake(inset + 5, 6, self.bounds.size.width - inset * 2 - 10, self.bounds.size.height - 12);
    self.frontCard.frame = CGRectMake(inset, 2, self.bounds.size.width - inset * 2, self.bounds.size.height - 12);
    self.messageLabel.frame = CGRectInset(self.frontCard.bounds, 14, 0);
}
- (void)updateWithItem:(MAXGroupPinnedMessage *)item totalCount:(NSInteger)totalCount {
    self.messageLabel.attributedText = item ? MAXPinnedMessageTitle(item.operatorName, item.summary, self.messageLabel.font) : nil;
    self.backCard.hidden = totalCount <= 1;
    self.hidden = item == nil;
}
- (void)tapped { if (self.tapHandler) self.tapHandler(); }
@end

@interface MAXPinnedMessagesListViewController : UITableViewController
@property (nonatomic, copy) NSArray<MAXGroupPinnedMessage *> *items;
@property (nonatomic, assign) BOOL canManage;
@property (nonatomic, copy) void (^selectHandler)(MAXGroupPinnedMessage *item);
@property (nonatomic, copy) void (^removeHandler)(MAXGroupPinnedMessage *item);
- (instancetype)initWithItems:(NSArray<MAXGroupPinnedMessage *> *)items canManage:(BOOL)canManage;
@end

@implementation MAXPinnedMessagesListViewController
- (instancetype)initWithItems:(NSArray<MAXGroupPinnedMessage *> *)items canManage:(BOOL)canManage {
    self = [super initWithStyle:UITableViewStylePlain];
    if (self) { _items = [items copy]; _canManage = canManage; }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = NSLocalizedString(@"Pinned_messages", @"置顶消息");
    self.tableView.rowHeight = 72;
    self.tableView.tableFooterView = [[UIView alloc] initWithFrame:CGRectZero];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(closeList)];
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.items.count; }
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *identifier = @"MAXPinnedMessageCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:identifier];
    MAXGroupPinnedMessage *item = self.items[indexPath.row];
    cell.textLabel.text = [NSString stringWithFormat:@"%@: %@", item.operatorName ?: @"", item.summary ?: @""];
    cell.textLabel.font = [UIFont systemFontOfSize:15];
    NSDictionary *typeNames = @{@"TEXT": NSLocalizedString(@"Message_text", @"文本"),
                                @"IMAGE": NSLocalizedString(@"Message_image", @"图片"),
                                @"AUDIO": NSLocalizedString(@"Message_voice", @"语音"),
                                @"VIDEO": NSLocalizedString(@"Message_video", @"视频"),
                                @"FILE": NSLocalizedString(@"Message_file", @"文件"),
                                @"LOCATION": NSLocalizedString(@"Message_location", @"位置"),
                                @"FORWARD": NSLocalizedString(@"Message_forward", @"合并转发")};
    NSString *typeName = typeNames[item.messageType] ?: item.messageType ?: @"";
    cell.detailTextLabel.text = [NSString stringWithFormat:NSLocalizedString(@"Pinned_message_id_type", @"消息ID %@ · %@"), item.messageId ?: @"", typeName];
    cell.detailTextLabel.textColor = [UIColor colorWithWhite:0.55 alpha:1];
    if (self.canManage) {
        UIButton *remove = [UIButton buttonWithType:UIButtonTypeSystem];
        remove.frame = CGRectMake(0, 0, 52, 34);
        remove.tag = indexPath.row;
        [remove setTitle:NSLocalizedString(@"Pinned_message_remove", @"移除") forState:UIControlStateNormal];
        [remove addTarget:self action:@selector(removeTapped:) forControlEvents:UIControlEventTouchUpInside];
        cell.accessoryView = remove;
    } else {
        cell.accessoryView = nil;
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    MAXGroupPinnedMessage *item = self.items[indexPath.row];
    UIViewController *presentedController = self.navigationController ?: self;
    [presentedController dismissViewControllerAnimated:YES completion:^{ if (self.selectHandler) self.selectHandler(item); }];
}
- (void)removeTapped:(UIButton *)button {
    if (button.tag >= self.items.count) return;
    MAXGroupPinnedMessage *item = self.items[button.tag];
    UIViewController *presentedController = self.navigationController ?: self;
    [presentedController dismissViewControllerAnimated:YES completion:^{ if (self.removeHandler) self.removeHandler(item); }];
}
- (void)closeList { [(self.navigationController ?: self) dismissViewControllerAnimated:YES completion:nil]; }
@end

@interface MAXPinnedMessagesOverlayView : UIView
@property (nonatomic, copy) void (^selectHandler)(MAXGroupPinnedMessage *item);
@property (nonatomic, copy) void (^removeHandler)(MAXGroupPinnedMessage *item);
- (instancetype)initWithFrame:(CGRect)frame items:(NSArray<MAXGroupPinnedMessage *> *)items canManage:(BOOL)canManage topOffset:(CGFloat)topOffset;
- (void)animateIn;
@end

@interface MAXPinnedMessagesOverlayView ()
@property (nonatomic, copy) NSArray<MAXGroupPinnedMessage *> *items;
@property (nonatomic, assign) BOOL canManage;
@property (nonatomic, assign) CGFloat topOffset;
@property (nonatomic, strong) UIVisualEffectView *blurView;
@property (nonatomic, strong) UIControl *scrimControl;
@property (nonatomic, strong) NSMutableArray<UIButton *> *itemButtons;
@property (nonatomic, strong) NSMutableArray<UILabel *> *itemLabels;
@property (nonatomic, strong) NSMutableArray *removeButtons;
@property (nonatomic, strong) UIButton *collapseButton;
- (void)collapse;
- (void)collapseWithCompletion:(dispatch_block_t)completion;
- (void)selectItem:(UIButton *)button;
- (void)removeItem:(UIButton *)button;
@end

@implementation MAXPinnedMessagesOverlayView
- (instancetype)initWithFrame:(CGRect)frame items:(NSArray<MAXGroupPinnedMessage *> *)items canManage:(BOOL)canManage topOffset:(CGFloat)topOffset {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    _items = [items copy];
    _canManage = canManage;
    _topOffset = topOffset;
    _itemButtons = [NSMutableArray array];
    _itemLabels = [NSMutableArray array];
    _removeButtons = [NSMutableArray array];
    self.backgroundColor = UIColor.clearColor;
    self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

    _blurView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleLight]];
    _blurView.frame = self.bounds;
    _blurView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self addSubview:_blurView];

    _scrimControl = [[UIControl alloc] initWithFrame:self.bounds];
    _scrimControl.backgroundColor = [UIColor colorWithWhite:0 alpha:0.30];
    [_scrimControl addTarget:self action:@selector(collapse) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_scrimControl];

    for (NSUInteger index = 0; index < items.count; index++) {
        UIButton *row = [UIButton buttonWithType:UIButtonTypeCustom];
        row.tag = (NSInteger)index;
        row.backgroundColor = UIColor.whiteColor;
        row.layer.cornerRadius = 10.0;
        row.layer.shadowColor = UIColor.blackColor.CGColor;
        row.layer.shadowOpacity = 0.12;
        row.layer.shadowRadius = 6.0;
        row.layer.shadowOffset = CGSizeMake(0, 2);
        [row addTarget:self action:@selector(selectItem:) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:row];
        [_itemButtons addObject:row];

        UILabel *label = [[UILabel alloc] initWithFrame:CGRectZero];
        label.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
        label.textColor = UIColor.blackColor;
        label.lineBreakMode = NSLineBreakByTruncatingTail;
        label.attributedText = MAXPinnedMessageTitle(items[index].operatorName, items[index].summary, label.font);
        [row addSubview:label];
        [_itemLabels addObject:label];

        if (canManage) {
            UIButton *remove = [UIButton buttonWithType:UIButtonTypeSystem];
            remove.tag = (NSInteger)index;
            [remove setTitle:NSLocalizedString(@"Pinned_message_remove", @"移除") forState:UIControlStateNormal];
            [remove addTarget:self action:@selector(removeItem:) forControlEvents:UIControlEventTouchUpInside];
            [row addSubview:remove];
            [_removeButtons addObject:remove];
        } else {
            [_removeButtons addObject:[NSNull null]];
        }
    }

    _collapseButton = [UIButton buttonWithType:UIButtonTypeCustom];
    _collapseButton.backgroundColor = UIColor.whiteColor;
    _collapseButton.layer.cornerRadius = 10.0;
    _collapseButton.layer.shadowColor = UIColor.blackColor.CGColor;
    _collapseButton.layer.shadowOpacity = 0.12;
    _collapseButton.layer.shadowRadius = 6.0;
    _collapseButton.layer.shadowOffset = CGSizeMake(0, 2);
    _collapseButton.tintColor = UIColor.darkGrayColor;
    [_collapseButton setImage:[UIImage systemImageNamed:@"chevron.up"] forState:UIControlStateNormal];
    [_collapseButton addTarget:self action:@selector(collapse) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_collapseButton];
    if (self.itemButtons.count > 0) {
        [self insertSubview:_collapseButton aboveSubview:self.scrimControl];
        [self bringSubviewToFront:self.itemButtons.firstObject];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    self.scrimControl.frame = self.bounds;
    CGFloat width = MAX(0, self.bounds.size.width - 24.0);
    CGFloat rowHeight = 46.0;
    CGFloat rowStep = rowHeight + 8.0;
    CGFloat x = 12.0;
    CGFloat expandedListHeight = self.itemButtons.count * rowStep + rowHeight + 4.0;
    self.blurView.frame = CGRectMake(0, self.topOffset, self.bounds.size.width, expandedListHeight);
    for (NSUInteger index = 0; index < self.itemButtons.count; index++) {
        UIButton *row = self.itemButtons[index];
        row.frame = CGRectMake(x, self.topOffset + index * rowStep + 2.0, width, rowHeight);
        UILabel *label = self.itemLabels[index];
        CGFloat accessoryWidth = self.canManage ? 66.0 : 0.0;
        label.frame = CGRectMake(14.0, 0, MAX(0, row.bounds.size.width - 28.0 - accessoryWidth), row.bounds.size.height);
        id removeObject = self.removeButtons[index];
        if ([removeObject isKindOfClass:[UIButton class]]) {
            UIButton *remove = removeObject;
            remove.frame = CGRectMake(row.bounds.size.width - 66.0, 0, 58.0, row.bounds.size.height);
        }
    }
    self.collapseButton.frame = CGRectMake(x, self.topOffset + self.itemButtons.count * rowStep + 2.0, width, rowHeight);
}

- (void)animateIn {
    self.scrimControl.alpha = 0;
    for (NSUInteger index = 0; index < self.itemButtons.count; index++) {
        self.itemButtons[index].transform = CGAffineTransformMakeTranslation(0, -(CGFloat)index * 48.0);
    }
    self.collapseButton.transform = CGAffineTransformMakeTranslation(0, -(CGFloat)self.itemButtons.count * 48.0);
    [UIView animateWithDuration:0.32 delay:0 usingSpringWithDamping:0.90 initialSpringVelocity:0.25 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction animations:^{
        self.scrimControl.alpha = 1.0;
        for (UIButton *row in self.itemButtons) row.transform = CGAffineTransformIdentity;
        self.collapseButton.transform = CGAffineTransformIdentity;
    } completion:nil];
}

- (void)collapse { [self collapseWithCompletion:nil]; }

- (void)collapseWithCompletion:(dispatch_block_t)completion {
    self.userInteractionEnabled = NO;
    [self removeFromSuperview];
    if (completion) completion();
}

- (void)selectItem:(UIButton *)button {
    if (button.tag < 0 || button.tag >= self.items.count) return;
    MAXGroupPinnedMessage *item = self.items[(NSUInteger)button.tag];
    [self collapseWithCompletion:^{ if (self.selectHandler) self.selectHandler(item); }];
}

- (void)removeItem:(UIButton *)button {
    if (button.tag < 0 || button.tag >= self.items.count) return;
    MAXGroupPinnedMessage *item = self.items[(NSUInteger)button.tag];
    [self collapseWithCompletion:^{ if (self.removeHandler) self.removeHandler(item); }];
}
@end

@interface LHCardImagePreviewView : UIScrollView <UIScrollViewDelegate>
@property (nonatomic, strong) UIImageView *imageView;
- (instancetype)initWithImage:(UIImage *)image;
@end

@implementation LHCardImagePreviewView
- (instancetype)initWithImage:(UIImage *)image {
    if (self = [super initWithFrame:CGRectZero]) {
        self.minimumZoomScale = 1;
        self.maximumZoomScale = 4;
        self.delegate = self;
        self.showsHorizontalScrollIndicator = NO;
        self.showsVerticalScrollIndicator = NO;
        self.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
        self.imageView = [[UIImageView alloc] initWithImage:image];
        self.imageView.contentMode = UIViewContentModeScaleAspectFit;
        [self addSubview:self.imageView];
    }
    return self;
}

- (UIView *)viewForZoomingInScrollView:(UIScrollView *)scrollView {
    return self.imageView;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (self.zoomScale == self.minimumZoomScale) {
        self.imageView.frame = (CGRect){CGPointZero, self.bounds.size};
        self.contentSize = self.bounds.size;
    }
    self.imageView.center = CGPointMake(MAX(self.contentSize.width, self.bounds.size.width) / 2,
                                        MAX(self.contentSize.height, self.bounds.size.height) / 2);
}
@end

@interface LHChatVC () <UITableViewDelegate,
UITableViewDataSource,
XSBrowserDelegate,
BMXChatServiceProtocol,
BMXRosterServiceProtocol,
BMXRTCServiceProtocol,
LHChatBarViewDelegate,
GroupCreateViewControllerDelegate,
GroupOwnerTransterViewControllerDelegate,
TransterContactProtocol,
BMXRecoderToolsProtocol,
BMXGroupServiceProtocol,
UIDocumentInteractionControllerDelegate,
QLPreviewControllerDataSource,
ICAVPlayerDelegate,
CLLocationManagerDelegate>
{
    NSArray *_imageKeys;
    
    UIMenuItem * _copyMenuItem;
    UIMenuItem * _forwardMenuItem;
    UIMenuItem * _multiForwardMenuItem;
    UIMenuItem * _recallMenuItem;
    UIMenuItem * _unreadMenuItem;
    UIMenuItem * _deleteMenuItem;
    UIMenuItem * _pinMessageMenuItem;

    NSIndexPath *_longIndexPath;
    
}

@property (nonatomic, strong) BMXRosterItem *currentRoster;
- (void)updateGroupNameForCell:(LHChatViewCell *)cell model:(LHMessageModel *)model;
@property (nonatomic, strong) BMXGroup *currentGroup;
@property (nonatomic,assign)  BMXMessage_MessageType messageType;


@property (strong, nonatomic) UITableView *tableView;
@property (nonatomic, strong) LHChatBarView *chatBarView;
@property (nonatomic, strong) UIButton *quickReplyFloatingButton;
@property (nonatomic, strong) NSArray *supportList;
// 满足刷新
@property (nonatomic, assign, getter=isMeetRefresh) BOOL meetRefresh;
// 正在刷新
@property (nonatomic, assign, getter=isHeaderRefreshing) BOOL headerRefreshing;

@property (nonatomic, strong) NSMutableArray *dataSource;
@property (nonatomic, strong) NSMutableArray *messages;
@property (nonatomic, strong) NSMutableArray *recallMessages;
@property (atomic, strong) NSMutableSet *deliveringMsgClientIds;
@property (nonatomic, strong) NSMutableSet<NSNumber *> *preparingCardMessageIds;

@property (nonatomic, strong) NSCache *rowHeight;

// 消息时间
@property (nonatomic, strong) NSString *lastTime;
@property (nonatomic, assign) CGFloat tableViewOffSetY;
@property (nonatomic, assign) NSInteger imageIndex;

@property (nonatomic, strong) XSBrowserAnimateDelegate *browserAnimateDelegate;

@property (nonatomic, strong) IMAcount *account;

// 录音
@property (nonatomic, strong) BMXVoiceHud *voiceHud;
@property (nonatomic, strong) UILabel *voiceTip;
@property (nonatomic, strong) NSTimer *timer; //记录录音的动画

@property (nonatomic, assign) long long conversationId;
@property (nonatomic, strong) UIImage *selfImage;
@property (nonatomic, strong) UIImage *deImage;

@property (nonatomic, strong) BMXConversation *conversation;

@property (nonatomic,assign) BOOL groupAt;

@property (nonatomic, strong) NSArray *atArray;

@property (nonatomic, strong) LHMessageModel *currentMessage;
@property (nonatomic, strong) NSArray<LHMessageModel *> *pendingForwardMessages;
@property (nonatomic, strong) NSMutableSet<NSNumber *> *selectedForwardClientIds;
@property (nonatomic, assign) BOOL isForwardSelecting;
@property (nonatomic, assign) BOOL didRestoreConversationDraft;
@property (nonatomic, strong) MAXPinnedMessagesBannerView *pinnedMessageBannerView;
@property (nonatomic, copy) NSArray<MAXGroupPinnedMessage *> *pinnedMessages;
@property (nonatomic, strong) NSMutableSet<NSString *> *locallyReadPinnedMessageKeys;
@property (nonatomic, assign) BOOL allowChatPin;
@property (nonatomic, assign) BOOL chatPinConfigLoaded;
@property (nonatomic, assign) BOOL groupAdminListLoaded;
@property (nonatomic, assign) BOOL pinRequestInFlight;
@property (nonatomic, assign) NSUInteger pinListRequestGeneration;

- (NSString *)p_cardComposerDraftDirectory;
- (NSString *)p_cardComposerDraftManifestPath;
- (void)p_saveComposerDraft;
- (void)p_clearCardComposerDraft;
- (NSArray<LHCardDraftItem *> *)p_loadCardComposerDraftItems;
@property (nonatomic, strong) UITapGestureRecognizer *forwardSelectTapGesture;
@property (nonatomic, copy) NSString *normalNavTitle;
@property (nonatomic, assign) NSUInteger messageLoadingCount;
@property (nonatomic, assign) NSUInteger messageLoadingGeneration;
@property (nonatomic, assign) BOOL messageLoadingTitleVisible;

@property (nonatomic, copy) NSString *recordName;

@property (nonatomic, strong)  UIDocumentInteractionController *documentIntertactionController;
@property (nonatomic, strong) BMXCardItem *previewingCardItem;
@property (nonatomic, assign) BOOL mediaPreviewDownloadInFlight;
@property (nonatomic, strong) BMXCardItem *pendingForwardCardItem;
@property (nonatomic, strong) NSURL *cardPreviewURL;
@property (nonatomic, strong) ICAVPlayer *cardPreviewVideoView;
@property (nonatomic, weak) UIButton *cardVoicePlayButton;
@property (nonatomic, assign) BOOL cardVoicePlaying;

@property (nonatomic,copy) NSString *editContent;

@property (nonatomic, strong) NSString *voicePath;
@property (nonatomic, strong) NSIndexPath *curVoiceIndexPath;

@property (nonatomic, strong) CLLocationManager *locationManager;//设置manager
@property (nonatomic, strong) NSString *currentCity;

@property (nonatomic,assign) BOOL needAutoScrollToBottom;//自动滚屏到最新消息

@property (nonatomic, strong) VideoView *videoView;

@property (nonatomic, strong) LHMessageModel *typeWriterDbMessageModel; //当前使用打字机动画的消息
@property (nonatomic, copy) NSString *typeWriterMessageText; //打字机动画消息全部文本
@property (nonatomic, strong) NSIndexPath *typeWriterIndex; //打字机动画消息索引
@property (nonatomic,assign) BOOL needTypeToEnd;//将当前打字机动画结束（新消息到达时）
@property (nonatomic, strong) NSLock *typeWriterLock; //打字机锁，控制相关变量的读写
@property (nonatomic, strong) NSLock *messageHandleLock; //消息处理锁
@property (nonatomic,assign) NSUInteger waitingTimes;//等待后续消息片断计次
@property (nonatomic, assign) BOOL hideMemberInfo;
@property (nonatomic, assign) BOOL isAdmin;
@property (nonatomic, strong) NSDictionary* groupNickNameById;//成员userID对应的群昵称
@property (nonatomic,assign) BOOL isGroupAdmin;//我是当前群的管理员

- (void)previewCardItem:(BMXCardItem *)item;
- (void)closeCardAttachmentPreview;
- (void)downloadCardAttachment;
- (void)forwardCardAttachment;
- (void)addActionButtonsToCardPreview:(UIViewController *)preview;
- (void)stopCardAttachmentPreviewPlayback;
- (void)clearCardAttachmentPreviewState;
- (NSString *)videoThumbnailPathForCardItem:(BMXCardItem *)item;
- (BMXMessageAttachment *)messageAttachmentForCardItem:(BMXCardItem *)item;
- (void)sendCardItem:(BMXCardItem *)item
                  to:(long long)toId
         messageType:(BMXMessage_MessageType)messageType;
- (void)toggleCardVoicePreview:(UIButton *)sender;
- (UIViewController *)cardImagePreviewControllerWithImage:(UIImage *)image;
- (UIViewController *)cardContainerForChildController:(UIViewController *)child;
- (UIViewController *)cardVoicePreviewControllerForItem:(BMXCardItem *)item;
- (UIViewController *)unsupportedCardPreviewControllerForItem:(BMXCardItem *)item;
- (BOOL)cardPhotoLibraryStatusAllowsSaving:(PHAuthorizationStatus)status;
- (void)saveCardMediaItemToPhotos:(BMXCardItem *)item;
@end

@implementation LHChatVC

- (instancetype)initWithRoster:(BMXRosterItem *)roster
                   messageType:(BMXMessage_MessageType)messageType {
    if (self = [super init]) {
        self.currentRoster = roster;
        self.messageType = messageType;
        MAXLog(@"单聊：roster%lld",self.currentRoster.rosterId );
    }
    return self;
}

- (instancetype)initWithConversationId:(long long)conversationId
                   messageType:(BMXMessage_MessageType)messageType {
    if (self = [super init]) {
        self.conversationId = conversationId;
        self.messageType = messageType;
        MAXLog(@"单聊：conversationId:%lld",self.conversationId );
    }
    return self;
}

- (instancetype)initWithGroupChat:(BMXGroup *)group
                      messageType:(BMXMessage_MessageType)messageType {
    if (self = [super init]) {
        self.currentGroup = group;
        self.messageType = messageType;
        self.hideMemberInfo = group.hideMemberInfo;
        self.groupNickNameById = [NSDictionary dictionary];
        MAXLog(@"群聊：group%lld",self.currentGroup.groupId );
    }
    return self;
}

- (void)viewWillDisappear:(BOOL)animated {
    MAXLog(@"关闭会话");
    [super viewWillDisappear:animated];
    [[BMXRecoderTools shareManager] stopPlayRecorder:@""];

    if (self.isMovingFromParentViewController || self.isBeingDismissed) {
        [self p_saveComposerDraft];
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:@"RefreshConversation" object:self.conversation];
    if (self.curVoiceIndexPath) {
        LHChatViewCell *cell = [self.tableView cellForRowAtIndexPath:self.curVoiceIndexPath];
        LHChatAudioBubbleView *bubbleView =  (LHChatAudioBubbleView *)cell.bubbleView;
        [bubbleView.voiceIcon stopAnimating];
        self.curVoiceIndexPath = nil;
    }
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self.chatBarView restoreComposerFocusIfNeeded];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self updateQuickReplyFloatingButtonFrame];
    if (self.pinnedMessageBannerView.superview) {
        CGFloat bannerY = CGRectGetMinY(self.tableView.frame) + 8.0;
        self.pinnedMessageBannerView.frame = CGRectMake(0, bannerY, self.view.bounds.size.width, 58.0);
    }
}

#pragma mark - 初始化
- (void)viewDidLoad {
    [super viewDidLoad];
    _needAutoScrollToBottom = true;
    self.view.backgroundColor = [UIColor whiteColor];
    self.automaticallyAdjustsScrollViewInsets = NO;
    
    self.account = [IMAcountInfoStorage loadObject];
    
    [self setUpNavItem];
    [self setupSubview];
    // Display local history independently of profile and group metadata requests.
    [self loadMessages:0];
    [self getMyProfile];
    [self getSupportDataForQuickReply];
    [self initHideMemberInfo];
    
    dispatch_queue_t queue = dispatch_queue_create("chatServiceDelegate",DISPATCH_QUEUE_SERIAL);
    BMXChatService *chatService = [[BMXClient sharedClient] chatService];
    if (chatService) {
        [chatService addDelegate:self delegateQueue:queue];
    }
    BMXRosterService *rosterService = [[BMXClient sharedClient] rosterService];
    if (rosterService) {
        [rosterService addDelegate:self delegateQueue:dispatch_get_main_queue()];
    }
    BMXRTCService *rtcService = [[BMXClient sharedClient] rtcService];
    if (rtcService) {
        [rtcService addDelegate:self delegateQueue:dispatch_get_main_queue()];
    }
    BMXGroupService *groupService = [[BMXClient sharedClient] groupService];
    if (groupService) {
        [groupService addDelegate:self delegateQueue:dispatch_get_main_queue()];
    }

    [self p_configNotification];
    [self p_configEditMessage];
    
    _typeWriterLock = [NSLock new];
    _messageHandleLock = [NSLock new];
    [self getAdminList];
    [self loadChatPinConfiguration];
    if (false && ![FraudNoticedIdStorage has:[NSString stringWithFormat:@"%lld", self.conversationId]]) {
        //插入消息
        NSString *message = [NSString stringWithFormat:NSLocalizedString(@"fraud_notice", @"请您不轻信他人发送的链接、二维码，谨防诈骗！凡涉及金钱交易，务必通过正规渠道核实，守护家人财产安全！")];
        BMXMessage *messageObject;
        long long toId = [self.account.usedId longLongValue];
        messageObject = [BMXMessage createMessageWithFrom:self.conversationId to:toId type:BMXMessage_MessageType_System conversationId:self.conversationId content:message];
        BMXMessageList *list = [[BMXMessageList alloc] init];
        [list addWithX: messageObject];
        [[[BMXClient sharedClient] chatService] insertMessagesWithList:list completion:^(BMXError *aError) {
        }];
        [FraudNoticedIdStorage add:[NSString stringWithFormat:@"%lld", self.conversationId]];
    }
    [self updateCaptionBar];
}

- (void)getSupportDataForQuickReply {
    SupportStaffApi *api = [[SupportStaffApi alloc] init];
    __weak typeof(self) weakSelf = self;
    [api startWithSuccessBlock:^(ApiResult * _Nullable result) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) {
            return;
        }
        if (result.isOK && [result.resultData isKindOfClass:[NSArray class]]) {
            self.supportList = result.resultData;
            [SupportsStorage saveObject:result.resultData];
        } else {
            self.supportList = @[];
            MAXLog(@"getSupportDataForQuickReply failed.");
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            [self refreshQuickReplyFloatingButton];
        });
    } failureBlock:^(NSError * _Nullable error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) {
            return;
        }
        self.supportList = @[];
        dispatch_async(dispatch_get_main_queue(), ^{
            [self refreshQuickReplyFloatingButton];
        });
    }];
}

- (void)refreshQuickReplyFloatingButton {
    if ([self shouldShowQuickReplyFloatingButton]) {
        if (!self.quickReplyFloatingButton.superview) {
            [self.view addSubview:self.quickReplyFloatingButton];
        }
        [self.view bringSubviewToFront:self.quickReplyFloatingButton];
        [self updateQuickReplyFloatingButtonFrame];
    } else {
        [self.quickReplyFloatingButton removeFromSuperview];
    }

    [self updateQuickReplyFloatingButtonFrame];
}

-(void)updateCaptionBar{
    if (self.messageType == BMXMessage_MessageType_Single) {
        [[[BMXClient sharedClient] rosterService] searchWithRosterId:self.conversationId forceRefresh:YES completion:^(BMXRosterItem *roster, BMXError *error) {
            if (!error && roster) {
                BOOL isFriend = roster.relation == BMXRosterItem_RosterRelation_Friend;
                NSString *title = [MAXUtils getRosterDisplayName:self.currentRoster];
                if (!title) {
                    title = [NSString stringWithFormat:@"%lld", self.conversationId];
                }
                [self setupNavWithTitle:title];
            } else {
                self.navRightButton.hidden = YES;
                if ([error errorCode] == BMXErrorCode_RosterHasDeletedFromSystem){
                    [self disableInputBarWithMessage:@"对方无法接收消息"];
                }
            }
        }];
    }
}

-(void)getAdminList
{
    self.isGroupAdmin = NO;
    if (!self.currentGroup) {
        return;
    }
    [[[BMXClient sharedClient] groupService] getAdmins:self.currentGroup forceRefresh:YES completion:^(BMXGroupMemberList *groupMembers, BMXError *error) {
        BOOL isAdmin = NO;
        unsigned long sz = groupMembers ? groupMembers.size : 0;
        for (int i=0; i<sz; i++) {
            BMXGroupMember* member = [groupMembers get:i];
            NSString* memberId = [NSString stringWithFormat:@"%lld", member.getMUid];
            if ([self.account.usedId isEqualToString:memberId]) {
                isAdmin = YES;
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            self.isGroupAdmin = isAdmin;
            self.groupAdminListLoaded = !error;
            [self refreshPinnedMessages];
            [self refreshPinnedMessageBanner];
        });
    }];
}

- (NSString *)locallyReadPinnedMessagesStorageKey {
    return [NSString stringWithFormat:@"MAXReadPinnedMessageInstances.v2.%@.%lld", self.account.usedId ?: @"", self.currentGroup.groupId];
}

- (NSMutableSet<NSString *> *)locallyReadPinnedMessageKeys {
    if (!_locallyReadPinnedMessageKeys) {
        NSArray *storedIds = [[NSUserDefaults standardUserDefaults] arrayForKey:[self locallyReadPinnedMessagesStorageKey]];
        _locallyReadPinnedMessageKeys = [NSMutableSet setWithArray:storedIds ?: @[]];
    }
    return _locallyReadPinnedMessageKeys;
}

- (NSString *)localReadKeyForPinnedMessage:(MAXGroupPinnedMessage *)item {
    return [NSString stringWithFormat:@"%@|%lld", item.messageId ?: @"", item.pinnedAt];
}

- (BOOL)canManagePinnedMessages {
    if (self.messageType != BMXMessage_MessageType_Group || !self.currentGroup) return NO;
    NSString *ownerId = [NSString stringWithFormat:@"%lld", self.currentGroup.ownerId];
    return [ownerId isEqualToString:self.account.usedId] || (self.groupAdminListLoaded && self.isGroupAdmin);
}

- (BOOL)isEligiblePinnedMessage:(LHMessageModel *)messageModel {
    if (!messageModel || messageModel.status != MessageDeliveryState_Delivered || messageModel.messageObjc.msgId <= 0) return NO;
    if (messageModel.messageObjc.type == BMXMessage_MessageType_System || messageModel.type == MessageBodyType_Command) return NO;
    return messageModel.type == MessageBodyType_Text || messageModel.type == MessageBodyType_Image ||
        messageModel.type == MessageBodyType_Video || messageModel.type == MessageBodyType_Location ||
        messageModel.type == MessageBodyType_Voice || messageModel.type == MessageBodyType_File;
}

- (void)loadChatPinConfiguration {
    if (self.messageType != BMXMessage_MessageType_Group || !self.currentGroup) return;
    MAXChatPinConfigurationApi *api = [[MAXChatPinConfigurationApi alloc] init];
    __weak typeof(self) weakSelf = self;
    [api startWithSuccessBlock:^(ApiResult * _Nullable result) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        id enabled = result.isOK && [result.resultData isKindOfClass:[NSDictionary class]] ? result.resultData[@"allow_chat_pin"] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            self.chatPinConfigLoaded = YES;
            self.allowChatPin = [enabled respondsToSelector:@selector(boolValue)] && [enabled boolValue];
            if (!self.allowChatPin) {
                self.pinnedMessageBannerView.hidden = YES;
                return;
            }
            if (!self.pinnedMessageBannerView.superview) [self.view addSubview:self.pinnedMessageBannerView];
            [self.view bringSubviewToFront:self.pinnedMessageBannerView];
            [self refreshPinnedMessages];
        });
    } failureBlock:^(NSError * _Nullable error) {
        __weak typeof(self) selfRef = weakSelf;
        dispatch_async(dispatch_get_main_queue(), ^{
            selfRef.chatPinConfigLoaded = YES;
            selfRef.allowChatPin = NO;
            selfRef.pinnedMessageBannerView.hidden = YES;
        });
    }];
}

- (void)refreshPinnedMessages {
    if (!self.allowChatPin || self.messageType != BMXMessage_MessageType_Group || !self.currentGroup) return;
    NSUInteger generation = ++self.pinListRequestGeneration;
    __weak typeof(self) weakSelf = self;
    [[[BMXClient sharedClient] groupService] getPinnedMessagesWithGroupId:self.currentGroup.groupId completion:^(NSString * _Nullable response, BMXError * _Nullable error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self || generation != self.pinListRequestGeneration) return;
        NSDictionary *envelope = MAXPinnedMessageEnvelopeFromResponse(response);
        NSArray *items = !error ? MAXPinnedMessagesFromResponseData(envelope[@"data"]) : nil;
        if (!items) return;
        if (generation != self.pinListRequestGeneration) return;
        self.pinnedMessages = items;
        [self refreshPinnedMessageBanner];
    }];
}

- (NSArray<MAXGroupPinnedMessage *> *)visiblePinnedMessages {
    if ([self canManagePinnedMessages]) return self.pinnedMessages ?: @[];
    return [(self.pinnedMessages ?: @[]) filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(MAXGroupPinnedMessage *item, NSDictionary *bindings) {
        return ![self.locallyReadPinnedMessageKeys containsObject:[self localReadKeyForPinnedMessage:item]];
    }]];
}

- (void)refreshPinnedMessageBanner {
    if (!self.allowChatPin || !self.pinnedMessageBannerView.superview) return;
    NSString *ownerId = [NSString stringWithFormat:@"%lld", self.currentGroup.ownerId];
    if (![ownerId isEqualToString:self.account.usedId] && !self.groupAdminListLoaded) {
        self.pinnedMessageBannerView.hidden = YES;
        return;
    }
    NSArray *visibleItems = [self visiblePinnedMessages];
    [self.pinnedMessageBannerView updateWithItem:visibleItems.firstObject totalCount:self.pinnedMessages.count];
    if (visibleItems.count) [self.view bringSubviewToFront:self.pinnedMessageBannerView];
}

- (MAXGroupPinnedMessage *)pinnedItemWithMessageId:(long long)messageId {
    NSString *identifier = [NSString stringWithFormat:@"%lld", messageId];
    for (MAXGroupPinnedMessage *item in self.pinnedMessages) {
        if ([item.messageId isEqualToString:identifier]) return item;
    }
    return nil;
}

- (MAXPinnedMessagesBannerView *)pinnedMessageBannerView {
    if (!_pinnedMessageBannerView) {
        _pinnedMessageBannerView = [[MAXPinnedMessagesBannerView alloc] initWithFrame:CGRectZero];
        __weak typeof(self) weakSelf = self;
        _pinnedMessageBannerView.tapHandler = ^{ [weakSelf showPinnedMessagesList]; };
    }
    return _pinnedMessageBannerView;
}

- (void)showPinnedMessagesList {
    NSArray *items = [self visiblePinnedMessages];
    if (items.count == 0) return;
    MAXPinnedMessagesOverlayView *overlay = [[MAXPinnedMessagesOverlayView alloc] initWithFrame:self.view.bounds
                                                                                          items:items
                                                                                     canManage:[self canManagePinnedMessages]
                                                                                      topOffset:CGRectGetMinY(self.pinnedMessageBannerView.frame)];
    __weak typeof(self) weakSelf = self;
    overlay.selectHandler = ^(MAXGroupPinnedMessage *item) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        if (![self canManagePinnedMessages]) {
            [self.locallyReadPinnedMessageKeys addObject:[self localReadKeyForPinnedMessage:item]];
            [[NSUserDefaults standardUserDefaults] setObject:self.locallyReadPinnedMessageKeys.allObjects forKey:[self locallyReadPinnedMessagesStorageKey]];
            [self refreshPinnedMessageBanner];
        }
        [self locatePinnedMessage:item];
    };
    overlay.removeHandler = ^(MAXGroupPinnedMessage *item) {
        [weakSelf removePinnedMessage:item];
    };
    [self.view addSubview:overlay];
    [self.view bringSubviewToFront:overlay];
    [overlay animateIn];
}

- (void)removePinnedMessage:(MAXGroupPinnedMessage *)item {
    if (![self canManagePinnedMessages] || !self.allowChatPin || item.messageId.longLongValue <= 0) return;
    self.pinRequestInFlight = YES;
    __weak typeof(self) weakSelf = self;
    [[[BMXClient sharedClient] groupService] unpinMessageWithGroupId:self.currentGroup.groupId messageId:item.messageId.longLongValue completion:^(NSString * _Nullable response, BMXError * _Nullable error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        self.pinRequestInFlight = NO;
        NSDictionary *envelope = MAXPinnedMessageEnvelopeFromResponse(response);
        NSArray *items = !error ? MAXPinnedMessagesFromResponseData(envelope[@"data"]) : nil;
        if (items) {
            self.pinnedMessages = items;
            [self refreshPinnedMessageBanner];
        } else {
            [HQCustomToast showDialog:NSLocalizedString(@"Pinned_message_remove_failed", @"群消息置顶移除失败") time:1.5];
        }
    }];
}

- (void)pinCurrentMessage {
    if (![self canManagePinnedMessages] || !self.allowChatPin || self.pinRequestInFlight || ![self isEligiblePinnedMessage:self.currentMessage]) return;
    long long messageId = self.currentMessage.messageObjc.msgId;
    __weak typeof(self) weakSelf = self;
    [[[BMXClient sharedClient] groupService] getPinnedMessagesWithGroupId:self.currentGroup.groupId completion:^(NSString * _Nullable response, BMXError * _Nullable error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        NSDictionary *envelope = MAXPinnedMessageEnvelopeFromResponse(response);
        NSArray *items = !error ? MAXPinnedMessagesFromResponseData(envelope[@"data"]) : nil;
        if (!items) {
            [HQCustomToast showDialog:NSLocalizedString(@"Pinned_message_fetch_failed", @"获取置顶消息失败") time:1.5];
            return;
        }
        self.pinnedMessages = items;
        [self refreshPinnedMessageBanner];
        for (MAXGroupPinnedMessage *item in items) {
            if (item.messageId.longLongValue == messageId) return;
        }
        MAXGroupPinnedMessage *newItem = [[MAXGroupPinnedMessage alloc] init];
        newItem.messageId = [NSString stringWithFormat:@"%lld", messageId];
        MAXGroupPinnedMessage *oldest = items.count >= MAXGroupPinnedMessageLimit ? items.lastObject : nil;
        if (oldest) [self confirmPinMessage:newItem replacing:oldest];
        else [self submitPinMessage:newItem expectedReplacedMessageId:0];
    }];
}

- (void)confirmPinMessage:(MAXGroupPinnedMessage *)item replacing:(MAXGroupPinnedMessage *)oldest {
    NSString *title = [NSString stringWithFormat:NSLocalizedString(@"Pinned_message_replace_title", @"将替换最早置顶的消息：%@"), oldest.summary ?: @""];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:nil preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"Pinned_message_replace", @"替换置顶") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [self submitPinMessage:item expectedReplacedMessageId:oldest.messageId.longLongValue];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel", @"取消") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)submitPinMessage:(MAXGroupPinnedMessage *)item expectedReplacedMessageId:(long long)expectedReplacedMessageId {
    self.pinRequestInFlight = YES;
    __weak typeof(self) weakSelf = self;
    [[[BMXClient sharedClient] groupService] pinMessageWithGroupId:self.currentGroup.groupId
                                                         messageId:item.messageId.longLongValue
                                          expectedReplacedMessageId:expectedReplacedMessageId
                                                        completion:^(NSString * _Nullable response, BMXError * _Nullable error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        self.pinRequestInFlight = NO;
        NSDictionary *envelope = MAXPinnedMessageEnvelopeFromResponse(response);
        NSArray *items = MAXPinnedMessagesFromResponseData(envelope[@"data"]);
        if (!error && items) {
            self.pinnedMessages = items;
            [self refreshPinnedMessageBanner];
            return;
        }
        if (MAXPinnedMessageResponseCodeFromResponse(response) == 20026 && items.count > 0) {
            self.pinnedMessages = items;
            [self refreshPinnedMessageBanner];
            [self confirmPinMessage:item replacing:items.lastObject];
            return;
        }
        [HQCustomToast showDialog:NSLocalizedString(@"Pinned_message_add_failed", @"群消息置顶添加失败") time:1.5];
    }];
}

- (void)unpinCurrentMessage {
    if (![self canManagePinnedMessages] || !self.currentMessage) return;
    MAXGroupPinnedMessage *item = [self pinnedItemWithMessageId:self.currentMessage.messageObjc.msgId];
    if (item) [self removePinnedMessage:item];
}

- (void)locatePinnedMessage:(MAXGroupPinnedMessage *)item {
    long long messageId = item.messageId.longLongValue;
    if (messageId <= 0) {
        [HQCustomToast showDialog:NSLocalizedString(@"Pinned_message_missing", @"消息不存在") time:1.5];
        return;
    }
    __block LHMessageModel *found;
    for (id object in self.dataSource) {
        if ([object isKindOfClass:[LHMessageModel class]] && ((LHMessageModel *)object).messageObjc.msgId == messageId) {
            found = object;
            break;
        }
    }
    if (found.messageObjc.deliveryStatus == BMXMessage_DeliveryStatus_Recalled) found = nil;
    if (found) {
        NSInteger row = [self.dataSource indexOfObjectIdenticalTo:found];
        if (row != NSNotFound) [self.tableView scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:row inSection:0] atScrollPosition:UITableViewScrollPositionMiddle animated:YES];
        return;
    }
    if (!self.conversation) {
        [HQCustomToast showDialog:NSLocalizedString(@"Pinned_message_missing", @"消息不存在") time:1.5];
        return;
    }
    __weak typeof(self) weakSelf = self;
    [[[BMXClient sharedClient] chatService] retrieveHistoryMessagesWithConversation:self.conversation refMsgId:messageId size:10 completion:^(BMXMessageList *messageList, BMXError *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!error && messageList && !messageList.isEmpty) {
                for (int i = 0; i < messageList.size; i++) {
                    BMXMessage *message = [messageList get:i];
                    BOOL exists = NO;
                    for (id object in self.dataSource) {
                        if ([object isKindOfClass:[LHMessageModel class]] && ((LHMessageModel *)object).messageObjc.msgId == message.msgId) { exists = YES; break; }
                    }
                    if (!exists) [self changeUIModelWithBMXMessage:message atIndex:0];
                }
                [self p_rebuildOrderedMessageRowsAndTimeMarkers];
                [self.tableView reloadData];
            }
            NSInteger row = NSNotFound;
            for (NSUInteger index = 0; index < self.dataSource.count; index++) {
                id object = self.dataSource[index];
                if ([object isKindOfClass:[LHMessageModel class]] && ((LHMessageModel *)object).messageObjc.msgId == messageId) { row = (NSInteger)index; break; }
            }
            if (row != NSNotFound && ((LHMessageModel *)self.dataSource[(NSUInteger)row]).messageObjc.deliveryStatus == BMXMessage_DeliveryStatus_Recalled) row = NSNotFound;
            if (row == NSNotFound) {
                [HQCustomToast showDialog:NSLocalizedString(@"Pinned_message_missing", @"消息不存在") time:1.5];
            } else {
                [self.tableView scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:row inSection:0] atScrollPosition:UITableViewScrollPositionMiddle animated:YES];
            }
        });
    }];
}

- (void)p_configNotification {
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(beginEdit) name:@"ChatTextFieldBegin" object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(endEdit) name:@"ChatTextFieldEnd" object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(p_saveComposerDraft) name:UIApplicationDidEnterBackgroundNotification object:nil];
}

- (void)p_configEditMessage {
    if (self.didRestoreConversationDraft || !self.conversation) {
        return;
    }
    self.didRestoreConversationDraft = YES;
    NSArray<LHCardDraftItem *> *cardDraft = [self p_loadCardComposerDraftItems];
    if (cardDraft.count > 0) {
        [self.chatBarView restoreCardDraftItems:cardDraft];
    } else if (![[NSFileManager defaultManager] fileExistsAtPath:[self p_cardComposerDraftManifestPath]] && [self.conversation.editMessage length] > 0) {
        [self.chatBarView setText: self.conversation.editMessage];
    }
}

//监听状态,处理typing状态
- (void)endEdit {
    MAXLog(@"结束编辑");
    if (self.messageType == BMXMessage_MessageType_Group) {
        return;
    }
    [self sendTypingMessage:@{@"input_status":@"nothing"}];
}

- (void)sendTypingMessage:(NSDictionary *)configdic {
    BMXMessage * msg = [BMXMessage createMessageWithFrom:[self.account.usedId longLongValue]  to:self.currentRoster.rosterId type:BMXMessage_MessageType_Single conversationId:self.currentRoster.rosterId content:@""];
    msg.extension = [NSString jsonStringWithDictionary:configdic];
    msg.deliveryQos = BMXMessage_DeliveryQos_AtMostOnce;
    [[[BMXClient sharedClient] chatService] sendMessageWithMsg:msg completion:^(BMXError *aError) {
    }];
}

- (void)beginEdit {
    MAXLog(@"正在编辑");
    if (self.messageType == BMXMessage_MessageType_Group) {
        return;
    }
    [self sendTypingMessage:@{@"input_status":@"typing"}];
}

- (void)getMyProfile {
    [[[BMXClient sharedClient] userService] getProfile:NO completion:^(BMXUserProfile *profile, BMXError *error) {
        if (!error) {
            [self getSelfAvatar:profile];
        }
    }];
}

- (void)setSelfImage:(UIImage *)selfImage {
    _selfImage = selfImage;
    for (LHChatViewCell *cell in self.tableView.visibleCells) {
        if ([cell isKindOfClass:LHChatViewCell.class] && cell.messageModel.isSender) {
            [cell setAvaratImage:selfImage];
        }
    }
}

- (void)getSelfAvatar:(BMXUserProfile *)profile {
    UIImage *avarat = [UIImage imageWithContentsOfFile:profile.avatarThumbnailPath];
    if (avarat) {
        self.selfImage  = avarat;
    }else {
        [[[BMXClient sharedClient] userService] downloadAvatarWithProfile:profile thumbnail:YES callback:^(int progress) {} completion:^(BMXError *error) {
            if (!error) {
                UIImage *image = [UIImage imageWithContentsOfFile:profile.avatarThumbnailPath];
                self.selfImage  = image;
            }
        }];
    }
}

- (void)setupSubview {
    [self.view addSubview:self.tableView];
    [self.view addSubview:self.chatBarView];
    if ([self shouldShowQuickReplyFloatingButton]) {
        [self.view addSubview:self.quickReplyFloatingButton];
        [self.view bringSubviewToFront:self.quickReplyFloatingButton];
    }
    [self updateQuickReplyFloatingButtonFrame];
    
    UITapGestureRecognizer *tapGesture = [[UITapGestureRecognizer alloc] initWithTarget:self.chatBarView action:@selector(hideKeyboard)];
    [self.tableView addGestureRecognizer:tapGesture];
    
    __weak LHChatVC *weakSelf = self;
    self.tableView.mj_header = [MJRefreshStateHeader headerWithRefreshingBlock:^{
        [weakSelf getHistoryMessage];
    }];
}

#pragma mark - public
//刷新并滑动到底部
- (void)scrollToBottomAnimated:(BOOL)animated refresh:(BOOL)refresh {
    // 表格滑动到底部
    NSInteger s = [self.tableView numberOfSections];  //有多少组
    if (s<1) return;  //无数据时不执行 要不会crash
    NSInteger r = [self.tableView numberOfRowsInSection:s-1]; //最后一组有多少行
    if (r<1) return;
    NSIndexPath *ip = [NSIndexPath indexPathForRow:r-1 inSection:s-1];  //取最后一行数据
    [self.tableView scrollToRowAtIndexPath:ip atScrollPosition:UITableViewScrollPositionBottom animated:animated]; //滚动到最后一行
}

#pragma mark - private
- (void)dealWithidTyping:(BOOL)istyping {
    MAXLog(@"对方正在输入%d", istyping);
    if (istyping == YES) {
        self.title = NSLocalizedString(@"Typing", @"对方正在输入...");
    } else {
        self.title = [MAXUtils getRosterDisplayName:self.currentRoster];
    }
    [self setupNavWithTitle:self.title];
}

- (void)p_dropDownLoadDataWithScrollView:(UIScrollView *)scrollView {
    if ([scrollView isMemberOfClass:[UITableView class]]) {
        if (!self.isHeaderRefreshing) return;
        
        LHMessageModel *model = self.messages.firstObject;
        self.tableViewOffSetY = (self.tableView.contentSize.height - self.tableView.contentOffset.y);
        [self loadMessageWithId:model.id];
        [self.tableView reloadData];
        [self.tableView setContentOffset:CGPointMake(0, self.tableView.contentSize.height - self.tableViewOffSetY)];
        self.headerRefreshing = NO;
    }
}

- (BOOL)isHaveExtion:(BMXMessage *)model {
    if ([model.extension length]) {
        return YES;
    } else {
        return NO;
    }
}

- (BOOL)isInTyping:(BMXMessage *)message {
    NSString *extionJson = message.extension;
    NSDictionary *dic = [NSString dictionaryWithJsonString:extionJson];
    if ([dic[@"input_status"] isEqualToString:@"typing"] &&
        message.fromId == self.currentRoster.rosterId) {
        return YES;
    } else if ([dic[@"input_status"] isEqualToString:@"nothing"] ){
        return NO;
    } else {
        return NO;
    }
}

- (BOOL)isTypingMessage:(NSString *)extionJson {
    NSDictionary *dic = [NSString dictionaryWithJsonString:extionJson];
    return [dic objectForKey:@"input_status"] != nil;
}

- (long long)p_displayTimestampForMessageModel:(LHMessageModel *)messageModel {
    long long timestamp = messageModel.messageObjc.serverTimestamp;
    if (timestamp <= 0) {
        timestamp = messageModel.messageObjc.clientTimestamp;
    }
    if (timestamp <= 0) {
        timestamp = messageModel.date.longLongValue;
    }
    return timestamp;
}

- (NSComparisonResult)p_compareMessageModel:(LHMessageModel *)message1
                              toMessageModel:(LHMessageModel *)message2 {
    long long timestamp1 = [self p_displayTimestampForMessageModel:message1];
    long long timestamp2 = [self p_displayTimestampForMessageModel:message2];
    if (timestamp1 < timestamp2) return NSOrderedAscending;
    if (timestamp1 > timestamp2) return NSOrderedDescending;

    long long identifier1 = message1.messageObjc.msgId > 0 ? message1.messageObjc.msgId : message1.messageObjc.clientMsgId;
    long long identifier2 = message2.messageObjc.msgId > 0 ? message2.messageObjc.msgId : message2.messageObjc.clientMsgId;
    if (identifier1 < identifier2) return NSOrderedAscending;
    if (identifier1 > identifier2) return NSOrderedDescending;
    return NSOrderedSame;
}

- (void)p_rebuildOrderedMessageRowsAndTimeMarkers {
    NSMutableArray<LHMessageModel *> *messageModels = [NSMutableArray array];
    for (id row in self.dataSource) {
        if ([row isKindOfClass:[LHMessageModel class]]) {
            [messageModels addObject:row];
        }
    }

    [messageModels sortUsingComparator:^NSComparisonResult(LHMessageModel *message1, LHMessageModel *message2) {
        return [self p_compareMessageModel:message1 toMessageModel:message2];
    }];
    [self.messages sortUsingComparator:^NSComparisonResult(id message1, id message2) {
        if (![message1 isKindOfClass:[LHMessageModel class]] ||
            ![message2 isKindOfClass:[LHMessageModel class]]) {
            return NSOrderedSame;
        }
        return [self p_compareMessageModel:message1 toMessageModel:message2];
    }];

    [self.dataSource removeAllObjects];
    NSString *previousTime = nil;
    for (LHMessageModel *messageModel in messageModels) {
        long long timestamp = [self p_displayTimestampForMessageModel:messageModel];
        NSString *time = [LHTools dayStringWithDate:[NSString stringWithFormat:@"%lld", timestamp]];
        if (time.length > 0 && ![previousTime isEqualToString:time]) {
            [self.dataSource addObject:time];
            previousTime = time;
        }
        [self.dataSource addObject:messageModel];
    }

    LHMessageModel *latestMessage = messageModels.lastObject;
    if (latestMessage) {
        self.lastTime = [NSString stringWithFormat:@"%f", [self p_displayTimestampForMessageModel:latestMessage] * 0.001];
    }
}

- (BOOL)p_isTableViewNearBottom {
    CGFloat visibleBottom = CGRectGetMaxY(self.tableView.bounds) - self.tableView.adjustedContentInset.bottom;
    return self.tableView.contentSize.height - visibleBottom <= 80.0;
}

- (void)loadMessages:(long long)firstMessageId {
    BMXConversation *conversation;
    if (self.messageType == BMXConversation_Type_Group) {
        self.conversationId =  self.conversationId ?self.conversationId : (NSInteger)self.currentGroup.groupId;
        BMXConversation *groupConversation = [[[BMXClient sharedClient] chatService] openConversationWithConversationId:self.conversationId type:BMXConversation_Type_Group createIfNotExist:YES];
        conversation = groupConversation;
    } else {
        self.conversationId = self.conversationId ? self.conversationId: (NSInteger)self.currentRoster.rosterId;
        BMXConversation *singleConversation = [[[BMXClient sharedClient] chatService] openConversationWithConversationId:self.conversationId type:BMXConversation_Type_Single createIfNotExist:YES];
        conversation = singleConversation;
        
        UIImage *image = [UIImage imageWithContentsOfFile:self.currentRoster.avatarThumbnailPath];
        self.deImage = image;
        
    }
    self.conversation = conversation;
    if (!conversation) {
        [self.tableView.mj_header endRefreshing];
        return;
    }
    [self setMessageLoading:YES];
    [self p_configEditMessage];
    if (firstMessageId == 0 &&
        [IMAcountInfoStorage historyRefreshGenerationForAccount:self.account conversationID:self.conversationId type:self.messageType] > 0) {
        [self getHistoryMessageFromServer:0];
    } else {
        [conversation loadMessagesWithRefMsgId:firstMessageId size:10 completion:^(BMXMessageList *messageList, BMXError *error) {
            if (!error) {
                if (messageList.isEmpty) {
                    [self getHistoryMessageFromServer:firstMessageId];
                }else{
                    NSMutableArray *messageListms = [[NSMutableArray alloc] init];
                    for (int i=0; i<messageList.size; i++){
                        BMXMessage *msg = [messageList get:i];
                        if (msg.contentType != BMXMessage_ContentType_RTC ||
                            [msg.config.getRTCAction isEqualToString: @"record"]) {
                            [messageListms addObject: msg];
                        }
                    }
                
                    NSArray *sortedMessages =  [messageListms sortedArrayUsingComparator:^NSComparisonResult(BMXMessage *message1, BMXMessage *message2) {
                        if (message1.serverTimestamp > message2.serverTimestamp) return NSOrderedAscending;
                        if (message1.serverTimestamp < message2.serverTimestamp) return NSOrderedDescending;
                        if (message1.msgId > message2.msgId) return NSOrderedAscending;
                        if (message1.msgId < message2.msgId) return NSOrderedDescending;
                        return NSOrderedSame;
                    }];
                
                    [sortedMessages enumerateObjectsUsingBlock:^(BMXMessage *message, NSUInteger idx, BOOL * stop) {
                    
                        LHMessageModel *messageModel = [self changeUIModelWithBMXMessage:message atIndex:0];
                        if (!messageModel) return;
                    
                        if (self.messageType == BMXMessage_MessageType_Single) {
                            [self ackMessagebyModel:messageModel];
                        } else {
                            if (self.currentGroup.enableReadAck == YES) {
                                [self ackMessagebyModel:messageModel];
                            }
                        }
                    
                    }];
                    [self p_rebuildOrderedMessageRowsAndTimeMarkers];
                    [self.tableView.mj_header endRefreshing];
                    [self.tableView reloadData];
                    if (firstMessageId == 0) {
                        dispatch_async(dispatch_get_main_queue(), ^{
                            [self scrollToBottomAnimated:NO refresh:NO];
                        });
                    }
                    [self setMessageLoading:NO];
                }
            }else{
                [self getHistoryMessageFromServer:firstMessageId];
            }
        }];
    }
    if (self.messageType == BMXMessage_MessageType_Single && self.currentRoster && !self.deImage) {
        __weak typeof(self) weakSelf = self;
        [[[BMXClient sharedClient] rosterService] downloadAvatarWithItem:self.currentRoster thumbnail:YES callback:^(int progress) {} completion:^(BMXError *error) {
            if (!error) {
                weakSelf.deImage = [UIImage imageWithContentsOfFile:weakSelf.currentRoster.avatarThumbnailPath];
                [weakSelf.tableView reloadData];
            }
        }];
    }
}

// 挂断消息在界面展示时需要伪装成以呼叫发起者身份发出
- (BOOL)isSenderOfMessageModel: (LHMessageModel *)messageModel{
    BMXMessage *message = messageModel.messageObjc;
    NSString *fromidStr = [NSString stringWithFormat:@"%lld", message.fromId];
    //非呼叫挂断类的消息，发送者为from
    BOOL res = [fromidStr isEqualToString:self.account.usedId];
    if ([message.config.getRTCAction isEqualToString: @"hangup"]) {
        res = message.config.getRTCInitiator == [self.account.usedId longLongValue];
    }
    return res;
}

- (LHMessageModel *)changeUIModelWithBMXMessage:(BMXMessage *)message atIndex:(NSUInteger)index{
    if ([message bmx_isCardMessage] &&
        ![[[BMXClient sharedClient] chatService] bmx_isCardMessageReady:message]) {
        [self p_prepareCardMessageForDisplay:message attempt:0];
        return nil;
    }
    NSString *date =  [NSString stringWithFormat:@"%lld", message.serverTimestamp];
    LHMessageModel *dbMessageModel = [[LHIMDBManager shareManager] searchModel:[LHMessageModel class] keyValues:@{@"date" : date, @"status" : @(MessageDeliveryState_Delivered)}];
    dbMessageModel.messageObjc = message;
    [dbMessageModel applyCardExtensionFromMessage:message];
    NSString *fromidStr = [NSString stringWithFormat:@"%lld", message.fromId];
    BOOL isFrom = [fromidStr isEqualToString:self.account.usedId];
    dbMessageModel.isSender = [self isSenderOfMessageModel:dbMessageModel];
    dbMessageModel.date = date;
    dbMessageModel.id = date;
    switch ( message.deliveryStatus) {
        case BMXMessage_DeliveryStatus_New:
            dbMessageModel.status = MessageDeliveryState_Pending;
            break;
        case BMXMessage_DeliveryStatus_Delivering:
            dbMessageModel.status = MessageDeliveryState_Delivering;
            break;
        case BMXMessage_DeliveryStatus_Deliveried:
            dbMessageModel.status = MessageDeliveryState_Delivered;
            break;
        case BMXMessage_DeliveryStatus_Failed:
            dbMessageModel.status = MessageDeliveryState_Failure;
            break;
        case BMXMessage_DeliveryStatus_Recalled:
            dbMessageModel.status = MessageDeliveryState_Pending;
            break;
            
        default:
            break;
    }
    
    if (message.contentType == BMXMessage_ContentType_Text) {
        dbMessageModel.content = message.content;
        dbMessageModel.type = MessageBodyType_Text;
        if (index == 0) {
            [self.dataSource insertObject:dbMessageModel atIndex:index];
            [self.messages insertObject:dbMessageModel atIndex:index];
        }else{
            [self.dataSource addObject:dbMessageModel];
            [self.messages addObject:dbMessageModel];
        }
    } else if (message.contentType == BMXMessage_ContentType_RTC) {
        if ([message.config.getRTCAction isEqualToString: @"record"]) {
            dbMessageModel.content = message.content;
            dbMessageModel.type = MessageBodyType_Text;
            if ([message.content isEqualToString:@"rejected"]) {
                if (!isFrom) {
                    dbMessageModel.content = NSLocalizedString(@"call_rejected", @"通话已拒绝");
                }else{
                    dbMessageModel.content = NSLocalizedString(@"call_rejected_by_callee", @"通话已被对方拒绝");
                }
            } else if ([message.content isEqualToString:@"canceled"]) {
                if (isFrom) {
                    dbMessageModel.content = NSLocalizedString(@"call_canceled", @"通话已取消");
                }else{
                    dbMessageModel.content = NSLocalizedString(@"call_canceled_by_caller", @"通话已被对方取消");
                }
            } else if ([message.content isEqualToString:@"timeout"]) {
                if (isFrom) {
                    dbMessageModel.content = NSLocalizedString(@"callee_not_responding", @"对方未应答");
                }else{
                    dbMessageModel.content = NSLocalizedString(@"call_not_responding", @"未应答");
                }
            } else if ([message.content isEqualToString:@"busy"]) {
                if (!isFrom) {
                    dbMessageModel.content = NSLocalizedString(@"call_busy", @"忙线未接听");
                }else{
                    dbMessageModel.content = NSLocalizedString(@"callee_busy", @"对方忙");
                }
            } else{
                int sec = [dbMessageModel.content intValue]/1000;
                NSString *format = dbMessageModel.messageObjc.config.isPeerDrop?
                NSLocalizedString(@"call_ended", @"通话中断：%02d:%02d"):
                NSLocalizedString(@"call_duration", @"通话时长：%02d:%02d");
                dbMessageModel.content = [NSString stringWithFormat:format, sec/60, sec%60];
            }
            if (index == 0) {
                [self.dataSource insertObject:dbMessageModel atIndex:index];
                [self.messages insertObject:dbMessageModel atIndex:index];
            }else{
                [self.dataSource addObject:dbMessageModel];
                [self.messages addObject:dbMessageModel];
            }
        }
    } else if (message.contentType == BMXMessage_ContentType_Image) {
        dbMessageModel.type = MessageBodyType_Image;
        BMXImageAttachment *imageAtt = [BMXImageAttachment dynamicCastWithAttachment:message.attachment];
        dbMessageModel.width = imageAtt.size.getMWidth;
        dbMessageModel.height = imageAtt.size.getMHeight;
        dbMessageModel.imageRemoteURL = imageAtt.thumbnailPath;
        [self addImageMessageModel:dbMessageModel atIndex:index updateTable:NO];

        if (![[NSFileManager defaultManager] fileExistsAtPath:dbMessageModel.imageRemoteURL]) {
            [[[BMXClient sharedClient] chatService] downloadThumbnailWithMsg:message strategy:BMXChatService_ThumbnailStrategy_ThirdpartyServerCreate completion:^(BMXError *aError) {
            }];
        }else {
            
        }
        
    } else if (message.contentType == BMXMessage_ContentType_Voice) {
        dbMessageModel.type = MessageBodyType_Voice;
        BMXVoiceAttachment *voiceAtt = [BMXVoiceAttachment dynamicCastWithAttachment:message.attachment];
        
        dbMessageModel.vociePath = voiceAtt.path;
        dbMessageModel.content = [NSString stringWithFormat:@"  %d s",voiceAtt.duration];
        if (index == 0) {
            [self.dataSource insertObject:dbMessageModel atIndex:index];
            [self.messages insertObject:dbMessageModel atIndex:index];
        }else{
            [self.dataSource addObject:dbMessageModel];
            [self.messages addObject:dbMessageModel];
        }

        if (![[NSFileManager defaultManager] fileExistsAtPath:dbMessageModel.vociePath]) {
            [[[BMXClient sharedClient] chatService] downloadAttachmentWithMsg:message completion:^(BMXError *aError) {
            }];
        }
        
    }else if (message.contentType == BMXMessage_ContentType_Location) {
        BMXLocationAttachment *locationAttach = [BMXLocationAttachment dynamicCastWithAttachment: message.attachment];
        dbMessageModel.content = [NSString stringWithFormat:NSLocalizedString(@"Current_location", @"当前位置：%@"),locationAttach.address];
        dbMessageModel.status = MessageDeliveryState_Delivered;
        dbMessageModel.type = MessageBodyType_Location;
        if (index == 0) {
            [self.dataSource insertObject:dbMessageModel atIndex:index];
            [self.messages insertObject:dbMessageModel atIndex:index];
        }else{
            [self.dataSource addObject:dbMessageModel];
            [self.messages addObject:dbMessageModel];
        }
    } else if (message.contentType == BMXMessage_ContentType_File) {
        BMXFileAttachment *fileAtt = [BMXFileAttachment dynamicCastWithAttachment: message.attachment];
        dbMessageModel.content = fileAtt.displayName ? fileAtt.displayName : @"file";
        dbMessageModel.type = MessageBodyType_File;
        if (![[NSFileManager defaultManager] fileExistsAtPath:fileAtt.path]) {
            [[[BMXClient sharedClient] chatService] downloadAttachmentWithMsg:message completion:^(BMXError *aError) {
            }];
        }
        if (index == 0) {
            [self.dataSource insertObject:dbMessageModel atIndex:index];
            [self.messages insertObject:dbMessageModel atIndex:index];
        }else{
            [self.dataSource addObject:dbMessageModel];
            [self.messages addObject:dbMessageModel];
        }
    } else if (message.contentType == BMXMessage_ContentType_Video) {
        BMXVideoAttachment *videoAtt = [BMXVideoAttachment dynamicCastWithAttachment: message.attachment];
        dbMessageModel.content = videoAtt.displayName ? videoAtt.displayName : @"video";
        dbMessageModel.type = MessageBodyType_Video;
        
        dbMessageModel.width = videoAtt.size.getMWidth;
        dbMessageModel.height = videoAtt.size.getMHeight;
        dbMessageModel.imageRemoteURL = videoAtt.thumbnailPath;
        dbMessageModel.videoPath = videoAtt.path;

        if (![[NSFileManager defaultManager] fileExistsAtPath:dbMessageModel.imageRemoteURL]) {
            [[[BMXClient sharedClient] chatService] downloadThumbnailWithMsg:message strategy:BMXChatService_ThumbnailStrategy_ThirdpartyServerCreate completion:^(BMXError *aError) {
            }];
            
        }else {
//            MAXLog(@"存在");
        }
        
        if (index == 0) {
            [self.dataSource insertObject:dbMessageModel atIndex:index];
            [self.messages insertObject:dbMessageModel atIndex:index];
        }else{
            [self.dataSource addObject:dbMessageModel];
            [self.messages addObject:dbMessageModel];
        }
    }
    return dbMessageModel;
}

- (void)loadMessageWithId:(NSString *)Id {
    NSArray *messages = [[LHIMDBManager shareManager] searchModelArr:[LHMessageModel class] byKey:Id];
    self.meetRefresh = messages.count == kMessageCount;
    [messages enumerateObjectsUsingBlock:^(LHMessageModel *messageModel, NSUInteger idx, BOOL * stop) {
        messageModel.date = [NSString stringWithFormat:@"%f",messageModel.messageObjc.serverTimestamp * 0.001];
        NSString *time = [LHTools dayStringWithDate:messageModel.date];
        
        if (![self.lastTime isEqualToString:time]) {
            [self.dataSource insertObject:time atIndex:0];
            self.lastTime = time;
        }
    }];
    
    NSUInteger index = self.lastTime ? [self.dataSource indexOfObject:self.lastTime] : 0;
    if (index) {
        [self.dataSource removeObjectAtIndex:index];
        [self.dataSource insertObject:self.lastTime atIndex:0];
    }
}

- (NSIndexPath *)insertNewMessageOrTime:(id)NewMessage {
    __block NSIndexPath *index;
    if ([NSThread isMainThread]) {
        index = [self insertNewMessageOrTimeImpl:NewMessage];
    }else{
        dispatch_semaphore_t semaphore = dispatch_semaphore_create(0);
        dispatch_async(dispatch_get_main_queue(), ^{
            index = [self insertNewMessageOrTimeImpl:NewMessage];
            dispatch_semaphore_signal(semaphore);
        });
        dispatch_semaphore_wait(semaphore, DISPATCH_TIME_FOREVER);
    }
    return index;
}

- (NSIndexPath *)insertNewMessageOrTimeImpl:(id)NewMessage {
    NSIndexPath *index = [NSIndexPath indexPathForRow:self.dataSource.count inSection:0];
    [self.dataSource addObject:NewMessage];
    if([NewMessage class] != [NSString class]){
        [self.messages addObject:NewMessage];
    }
    [self.tableView insertRowsAtIndexPaths:@[index] withRowAnimation:UITableViewRowAnimationNone];
    return index;
}

- (NSIndexPath *)addImageMessageModel:(LHMessageModel *)model
                              atIndex:(NSUInteger)index
                          updateTable:(BOOL)updateTable {
    if (updateTable) {
        return [self insertNewMessageOrTime:model];
    }
    if (index == 0) {
        [self.dataSource insertObject:model atIndex:0];
        [self.messages insertObject:model atIndex:0];
        return [NSIndexPath indexPathForRow:0 inSection:0];
    }
    [self.dataSource addObject:model];
    [self.messages addObject:model];
    return [NSIndexPath indexPathForRow:self.dataSource.count - 1 inSection:0];
}

- (BOOL)sendMessage:(LHContentModel *)content {
    if (content.cardAttachment.items.count > 0) {
        return [self p_sendCardMessageWithContent:content];
    }
    BOOL accepted = NO;
    if (content.words && content.words.length) {
        // 文字类型
        [self p_configsendMessage:content.words type:MessageBodyType_Text duartion:0];
        accepted = YES;
    }
    if (content.photos.photos.count > 0) {
        // 图片类型
        [content.photos.photos enumerateObjectsUsingBlock:^(UIImage *image, NSUInteger idx, BOOL * stop) {
            [self p_configsendMessage:image type:MessageBodyType_Image duartion:0];
        }];
        accepted = YES;
    }
    return accepted;
}

- (NSString *)p_cardDraftPathForItem:(LHCardDraftItem *)item identifier:(NSString *)identifier {
    BMXChatService *chatService = [[BMXClient sharedClient] chatService];
    NSString *attachmentRoot = chatService.attachmentDir;
    NSString *conversationDirectory = [chatService attachmentDirForConversationWithConversationId:self.conversationId];
    if (conversationDirectory.length > 0 && attachmentRoot.length > 0 && ![conversationDirectory hasPrefix:attachmentRoot]) {
        conversationDirectory = [attachmentRoot stringByAppendingPathComponent:conversationDirectory ?: @""];
    }
    if (conversationDirectory.length == 0) return nil;
    NSString *directory = [conversationDirectory stringByAppendingPathComponent:@"card-drafts"];
    NSError *directoryError = nil;
    if (![[NSFileManager defaultManager] createDirectoryAtPath:directory
                                  withIntermediateDirectories:YES
                                                   attributes:nil
                                                        error:&directoryError]) {
        return nil;
    }
    NSString *extension = item.kind == LHCardDraftItemKindImage ? @"jpg" : item.displayName.pathExtension;
    NSCharacterSet *invalid = [[NSCharacterSet alphanumericCharacterSet] invertedSet];
    extension = [[extension componentsSeparatedByCharactersInSet:invalid] componentsJoinedByString:@""];
    if (extension.length == 0 || extension.length > 10) extension = @"bin";
    return [directory stringByAppendingPathComponent:[NSString stringWithFormat:@"%@.%@", identifier, extension.lowercaseString]];
}

- (NSString *)p_cardComposerDraftDirectory {
    BMXChatService *chatService = [[BMXClient sharedClient] chatService];
    NSString *attachmentRoot = chatService.attachmentDir;
    NSString *conversationDirectory = [chatService attachmentDirForConversationWithConversationId:self.conversationId];
    if (conversationDirectory.length > 0 && attachmentRoot.length > 0 && ![conversationDirectory hasPrefix:attachmentRoot]) {
        conversationDirectory = [attachmentRoot stringByAppendingPathComponent:conversationDirectory ?: @""];
    }
    return conversationDirectory.length > 0 ? [conversationDirectory stringByAppendingPathComponent:@"composer-card-draft"] : nil;
}

- (NSString *)p_cardComposerDraftManifestPath {
    NSString *directory = [self p_cardComposerDraftDirectory];
    return directory.length > 0 ? [directory stringByAppendingPathComponent:@"draft.json"] : nil;
}

- (void)p_clearCardComposerDraft {
    NSString *directory = [self p_cardComposerDraftDirectory];
    if (directory.length > 0) [[NSFileManager defaultManager] removeItemAtPath:directory error:nil];
}

- (NSArray<LHCardDraftItem *> *)p_loadCardComposerDraftItems {
    NSString *manifestPath = [self p_cardComposerDraftManifestPath];
    NSData *manifestData = manifestPath.length > 0 ? [NSData dataWithContentsOfFile:manifestPath] : nil;
    NSDictionary *manifest = manifestData.length > 0 ? [NSJSONSerialization JSONObjectWithData:manifestData options:0 error:nil] : nil;
    NSString *snapshot = [manifest[@"snapshot"] isKindOfClass:NSString.class] ? manifest[@"snapshot"] : nil;
    NSArray *records = [manifest[@"items"] isKindOfClass:NSArray.class] ? manifest[@"items"] : nil;
    if ([manifest[@"version"] integerValue] != 1 || snapshot.length == 0 || records.count == 0) return nil;
    if ([snapshot rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789ABCDEF-abcdef"] invertedSet]].location != NSNotFound) return nil;
    NSString *snapshotDirectory = [[self p_cardComposerDraftDirectory] stringByAppendingPathComponent:snapshot];
    NSMutableArray<LHCardDraftItem *> *items = [NSMutableArray arrayWithCapacity:records.count];
    for (NSDictionary *record in records) {
        if (![record isKindOfClass:NSDictionary.class]) return nil;
        NSInteger kindValue = [record[@"kind"] integerValue];
        if (kindValue < LHCardDraftItemKindText || kindValue > LHCardDraftItemKindFile) return nil;
        LHCardDraftItem *item = [LHCardDraftItem new];
        item.kind = (LHCardDraftItemKind)kindValue;
        item.text = [record[@"text"] isKindOfClass:NSString.class] ? record[@"text"] : @"";
        item.displayName = [record[@"displayName"] isKindOfClass:NSString.class] ? record[@"displayName"] : nil;
        item.mimeType = [record[@"mimeType"] isKindOfClass:NSString.class] ? record[@"mimeType"] : nil;
        item.duration = [record[@"duration"] integerValue];
        item.mediaSize = CGSizeMake([record[@"width"] doubleValue], [record[@"height"] doubleValue]);
        if (item.kind != LHCardDraftItemKindText) {
            NSString *asset = [record[@"asset"] isKindOfClass:NSString.class] ? record[@"asset"] : nil;
            if (asset.length == 0 || ![asset.lastPathComponent isEqualToString:asset]) return nil;
            item.localPath = [snapshotDirectory stringByAppendingPathComponent:asset];
            if (![[NSFileManager defaultManager] isReadableFileAtPath:item.localPath]) return nil;
            if (item.kind == LHCardDraftItemKindImage) {
                item.image = [UIImage imageWithContentsOfFile:item.localPath];
                if (!item.image) return nil;
            }
            NSString *thumbnail = [record[@"thumbnail"] isKindOfClass:NSString.class] ? record[@"thumbnail"] : nil;
            if (thumbnail.length > 0) {
                if (![thumbnail.lastPathComponent isEqualToString:thumbnail]) return nil;
                item.thumbnailPath = [snapshotDirectory stringByAppendingPathComponent:thumbnail];
                if (![[NSFileManager defaultManager] isReadableFileAtPath:item.thumbnailPath]) return nil;
                item.image = [UIImage imageWithContentsOfFile:item.thumbnailPath];
            }
        }
        [items addObject:item];
    }
    return items;
}

- (void)p_saveComposerDraft {
    if (!self.didRestoreConversationDraft || !self.conversation || !self.chatBarView) return;
    NSArray<LHCardDraftItem *> *items = self.chatBarView.textView.isEditable
        ? (self.chatBarView.cardDraftItems ?: @[])
        : (self.chatBarView.cardDraftItemsWithoutSync ?: @[]);
    BOOL hasAttachments = NO;
    NSMutableArray *textParts = [NSMutableArray array];
    for (LHCardDraftItem *item in items) {
        if (item.kind == LHCardDraftItemKindText) {
            if (item.text.length > 0) [textParts addObject:item.text];
        } else {
            hasAttachments = YES;
        }
    }
    if (!hasAttachments) {
        [self p_clearCardComposerDraft];
        self.conversation.editMessage = [textParts componentsJoinedByString:@""];
        [[NSNotificationCenter defaultCenter] postNotificationName:@"RefreshConversation" object:self.conversation];
        return;
    }

    NSString *baseDirectory = [self p_cardComposerDraftDirectory];
    if (baseDirectory.length == 0) return;
    NSString *snapshot = NSUUID.UUID.UUIDString;
    NSString *snapshotDirectory = [baseDirectory stringByAppendingPathComponent:snapshot];
    NSError *error = nil;
    if (![[NSFileManager defaultManager] createDirectoryAtPath:snapshotDirectory withIntermediateDirectories:YES attributes:nil error:&error]) return;
    NSMutableArray *records = [NSMutableArray arrayWithCapacity:items.count];
    BOOL success = YES;
    NSUInteger index = 0;
    for (LHCardDraftItem *item in items) {
        NSMutableDictionary *record = [@{@"kind": @(item.kind), @"text": item.text ?: @""} mutableCopy];
        if (item.kind != LHCardDraftItemKindText) {
            NSString *extension = item.kind == LHCardDraftItemKindImage ? @"jpg" : (item.displayName.pathExtension.length > 0 ? item.displayName.pathExtension : @"bin");
            NSCharacterSet *invalid = [[NSCharacterSet alphanumericCharacterSet] invertedSet];
            extension = [[extension componentsSeparatedByCharactersInSet:invalid] componentsJoinedByString:@""];
            if (extension.length == 0 || extension.length > 10) extension = @"bin";
            NSString *assetName = [NSString stringWithFormat:@"%03lu.%@", (unsigned long)index, extension.lowercaseString];
            NSString *assetPath = [snapshotDirectory stringByAppendingPathComponent:assetName];
            NSData *assetData = item.kind == LHCardDraftItemKindImage && item.image ? UIImageJPEGRepresentation(item.image, 0.9) : item.data;
            if (assetData.length > 0) success = [assetData writeToFile:assetPath options:NSDataWritingAtomic error:nil];
            else if (item.localPath.length > 0) success = [[NSFileManager defaultManager] copyItemAtPath:item.localPath toPath:assetPath error:nil];
            else success = NO;
            if (!success) break;
            record[@"asset"] = assetName;
            record[@"displayName"] = item.displayName ?: @"";
            record[@"mimeType"] = item.mimeType ?: @"";
            record[@"duration"] = @(item.duration);
            record[@"width"] = @(item.mediaSize.width);
            record[@"height"] = @(item.mediaSize.height);
            if (item.kind == LHCardDraftItemKindVideo) {
                NSString *thumbName = [NSString stringWithFormat:@"%03lu-thumb.jpg", (unsigned long)index];
                NSString *thumbPath = [snapshotDirectory stringByAppendingPathComponent:thumbName];
                NSData *thumbData = item.thumbnailPath.length > 0 ? [NSData dataWithContentsOfFile:item.thumbnailPath] : (item.image ? UIImageJPEGRepresentation(item.image, 0.82) : nil);
                if (thumbData.length > 0 && [thumbData writeToFile:thumbPath atomically:YES]) record[@"thumbnail"] = thumbName;
            }
        }
        [records addObject:record];
        index++;
    }
    NSDictionary *manifest = @{@"version": @1, @"snapshot": snapshot, @"items": records};
    NSData *manifestData = success ? [NSJSONSerialization dataWithJSONObject:manifest options:0 error:&error] : nil;
    NSString *manifestPath = [self p_cardComposerDraftManifestPath];
    if (manifestData.length > 0) {
        [[NSFileManager defaultManager] createDirectoryAtPath:baseDirectory withIntermediateDirectories:YES attributes:nil error:nil];
        success = [manifestData writeToFile:manifestPath options:NSDataWritingAtomic error:&error];
    } else success = NO;
    if (!success) {
        [[NSFileManager defaultManager] removeItemAtPath:snapshotDirectory error:nil];
        return;
    }
    self.conversation.editMessage = NSLocalizedString(@"Card_message_summary", @"[卡片消息]");
    [[NSNotificationCenter defaultCenter] postNotificationName:@"RefreshConversation" object:self.conversation];
}

- (BOOL)p_sendCardMessageWithContent:(LHContentModel *)content {
    NSMutableArray<LHCardDraftItem *> *drafts = [NSMutableArray arrayWithArray:content.cardAttachment.items ?: @[]];
    if (content.words.length > 0) {
        LHCardDraftItem *text = [LHCardDraftItem new];
        text.kind = LHCardDraftItemKindText;
        text.text = content.words;
        [drafts addObject:text];
    }

    NSMutableArray<BMXCardItem *> *items = [NSMutableArray arrayWithCapacity:drafts.count];
    for (LHCardDraftItem *draft in drafts) {
        NSString *identifier = NSUUID.UUID.UUIDString;
        BMXCardItem *item = nil;
        if (draft.kind == LHCardDraftItemKindText) {
            item = [BMXCardItem textItemWithId:identifier text:draft.text ?: @""];
        } else {
            NSString *path = draft.localPath;
            NSString *composerDraftDirectory = [self p_cardComposerDraftDirectory];
            if (path.length > 0 && composerDraftDirectory.length > 0 && [path hasPrefix:[composerDraftDirectory stringByAppendingPathComponent:@""]]) {
                NSString *sendPath = [self p_cardDraftPathForItem:draft identifier:identifier];
                if (sendPath.length == 0 || ![[NSFileManager defaultManager] copyItemAtPath:path toPath:sendPath error:nil]) {
                    [HQCustomToast showDialog:NSLocalizedString(@"Failed_to_prepare_card", @"卡片文件准备失败")];
                    return NO;
                }
                path = sendPath;
            }
            if (path.length == 0) {
                path = [self p_cardDraftPathForItem:draft identifier:identifier];
                NSData *data = draft.kind == LHCardDraftItemKindImage ? UIImageJPEGRepresentation(draft.image, 0.9) : draft.data;
                if (path.length == 0 || data.length == 0 || ![data writeToFile:path atomically:YES]) {
                    [HQCustomToast showDialog:NSLocalizedString(@"Failed_to_prepare_card", @"卡片文件准备失败")];
                    return NO;
                }
            } else if (![[NSFileManager defaultManager] isReadableFileAtPath:path]) {
                [HQCustomToast showDialog:NSLocalizedString(@"Failed_to_prepare_card", @"卡片文件准备失败")];
                return NO;
            }
            NSString *thumbnailPath = draft.thumbnailPath;
            if (thumbnailPath.length > 0 && composerDraftDirectory.length > 0 && [thumbnailPath hasPrefix:[composerDraftDirectory stringByAppendingPathComponent:@""]]) {
                LHCardDraftItem *thumbnailDraft = [LHCardDraftItem new];
                thumbnailDraft.kind = LHCardDraftItemKindImage;
                thumbnailDraft.displayName = @"thumbnail.jpg";
                NSString *sendThumbnailPath = [self p_cardDraftPathForItem:thumbnailDraft identifier:[identifier stringByAppendingString:@"-thumb"]];
                if (sendThumbnailPath.length == 0 || ![[NSFileManager defaultManager] copyItemAtPath:thumbnailPath toPath:sendThumbnailPath error:nil]) {
                    [HQCustomToast showDialog:NSLocalizedString(@"Failed_to_prepare_card", @"卡片文件准备失败")];
                    return NO;
                }
                thumbnailPath = sendThumbnailPath;
            }
            if (thumbnailPath.length > 0 && ![[NSFileManager defaultManager] isReadableFileAtPath:thumbnailPath]) {
                thumbnailPath = nil;
            }
            if (draft.kind == LHCardDraftItemKindVideo && thumbnailPath.length == 0 && draft.image) {
                LHCardDraftItem *thumbnailDraft = [LHCardDraftItem new];
                thumbnailDraft.kind = LHCardDraftItemKindImage;
                thumbnailDraft.displayName = @"thumbnail.jpg";
                thumbnailPath = [self p_cardDraftPathForItem:thumbnailDraft identifier:[identifier stringByAppendingString:@"-thumb"]];
                NSData *thumbnailData = UIImageJPEGRepresentation(draft.image, 0.82);
                if (thumbnailPath.length == 0 || thumbnailData.length == 0 || ![thumbnailData writeToFile:thumbnailPath atomically:YES]) {
                    [HQCustomToast showDialog:NSLocalizedString(@"Failed_to_prepare_card", @"卡片文件准备失败")];
                    return NO;
                }
            }
            switch (draft.kind) {
                case LHCardDraftItemKindImage:
                    item = [BMXCardItem imageItemWithId:identifier path:path
                                           displayName:draft.displayName ?: @"image.jpg"
                                              mimeType:draft.mimeType ?: @"image/jpeg"
                                                  size:draft.mediaSize];
                    break;
                case LHCardDraftItemKindVoice:
                    item = [BMXCardItem voiceItemWithId:identifier path:path
                                           displayName:draft.displayName ?: @"voice.m4a"
                                              mimeType:draft.mimeType ?: @"audio/mp4"
                                              duration:draft.duration];
                    break;
                case LHCardDraftItemKindVideo:
                    item = [BMXCardItem videoItemWithId:identifier path:path
                                           displayName:draft.displayName ?: @"video.mp4"
                                              mimeType:draft.mimeType ?: @"video/mp4"
                                              duration:draft.duration size:draft.mediaSize
                                         thumbnailPath:thumbnailPath];
                    break;
                case LHCardDraftItemKindFile:
                    item = [BMXCardItem fileItemWithId:identifier path:path
                                          displayName:draft.displayName ?: @"file"
                                             mimeType:draft.mimeType ?: @"application/octet-stream"];
                    break;
                default:
                    break;
            }
        }
        if (!item) {
            [HQCustomToast showDialog:NSLocalizedString(@"Failed_to_prepare_card", @"卡片内容无效")];
            return NO;
        }
        [items addObject:item];
    }

    long long toId = self.messageType == BMXMessage_MessageType_Single ? self.currentRoster.rosterId : self.currentGroup.groupId;
    BMXMessage *message = [BMXMessage bmx_cardMessageWithFrom:[self.account.usedId longLongValue]
                                                           to:toId
                                                         type:self.messageType
                                               conversationId:self.conversationId
                                                     contents:items];
    if (!message) {
        [HQCustomToast showDialog:NSLocalizedString(@"Failed_to_prepare_card", @"卡片内容无效")];
        return NO;
    }
    message.config = [self dealtWithConfigjson];

    LHMessageModel *model = [LHMessageModel new];
    model.isSender = YES;
    model.type = MessageBodyType_Text;
    model.status = MessageDeliveryState_Delivering;
    model.content = message.content;
    model.messageObjc = message;
    model.date = [NSString stringWithFormat:@"%lld", message.clientTimestamp];
    model.id = model.date;
    model.clientMsgId = message.clientMsgId;
    [model applyCardExtensionFromMessage:message];
    [self.deliveringMsgClientIds addObject:@(model.clientMsgId)];
    [[LHIMDBManager shareManager] insertModel:model];

    [self p_clearCardComposerDraft];
    self.conversation.editMessage = @"";

    NSIndexPath *index = [self insertNewMessageOrTime:model];
    if (index) {
        // The send callback returns before the composer resets its height.
        // Scroll after that synchronous reset and resolve the final row layout.
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) return;
            [self.view layoutIfNeeded];
            [self.tableView layoutIfNeeded];
            [self scrollToBottomAnimated:NO refresh:NO];
        });
    }
    [[[BMXClient sharedClient] chatService] bmx_sendCardMessageWithMsg:message];
    return YES;
}

#pragma mark - 事件监听
- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    if (object == self.chatBarView && [keyPath isEqualToString:kChatBarFrame]) {
        [self updateQuickReplyFloatingButtonFrame];
        return;
    }
    if ([keyPath isEqualToString:kTableViewFrame]) {
        UITableView *tableView = (UITableView *)object;
        CGRect newValue = [change[NSKeyValueChangeNewKey] CGRectValue];
        CGRect oldValue = [change[NSKeyValueChangeOldKey] CGRectValue];
        if (newValue.size.height != oldValue.size.height &&
            tableView.contentSize.height > newValue.size.height) {
            [tableView setContentOffset:CGPointMake(0, tableView.contentSize.height - newValue.size.height) animated:NO];
        }
        return;
    }
    
    CGPoint newValue = [change[NSKeyValueChangeNewKey] CGPointValue];
    if (!self.headerRefreshing) self.headerRefreshing = newValue.y < 40 && self.isMeetRefresh;
}

- (void)updateQuickReplyFloatingButtonFrame {
    if (!self.isViewLoaded || !self.quickReplyFloatingButton.superview) {
        return;
    }
    CGFloat buttonHeight = 32.0f;
    CGFloat buttonMinWidth = 104.0f;
    CGFloat leftMargin = 12.0f;
    CGFloat bottomSpacing = 2.0f;
    CGFloat maxY = CGRectGetMinY(self.chatBarView.frame) - buttonHeight - bottomSpacing;
    CGFloat minY = CGRectGetMinY(self.tableView.frame) + 12.0f;
    CGFloat originY = MAX(minY, maxY);
    if ([self shouldShowQuickReplyFloatingButton] && self.quickReplyFloatingButton.superview) {
        [self.quickReplyFloatingButton sizeToFit];
        CGFloat buttonWidth = MAX(buttonMinWidth, self.quickReplyFloatingButton.width + 28.0f);
        self.quickReplyFloatingButton.frame = CGRectMake(leftMargin, originY, buttonWidth, buttonHeight);
    }
}

- (BOOL)shouldShowQuickReplyFloatingButton {
    if (![MAXUtils getAppSwitch:@"enable_cs"]) {
        return NO;
    }
    
    IMAcount *account = self.account ?: [IMAcountInfoStorage loadObject];
    if (account.usedId.length == 0) {
        return NO;
    }
    
    for (NSDictionary *supportInfo in self.supportList) {
        NSString *supportUserId = [NSString stringWithFormat:@"%@", supportInfo[@"user_id"]];
        if ([supportUserId isEqualToString:account.usedId]) {
            return YES;
        }
    }
    return NO;
}

- (void)quickReplyFloatingButtonTapped {
    [self chatViewDidTapQuickReply];
}

- (void)showWebViewWithUrl: (NSString*)target {
    LHChatWebBrowserController *browser = [[LHChatWebBrowserController alloc] initWithURLString:target];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:browser];
    nav.modalPresentationStyle = UIModalPresentationFullScreen;
    [self presentViewController:nav animated:YES completion:nil];
}

#pragma mark  cell事件处理
- (void)routerEventWithName:(NSString *)eventName userInfo:(NSDictionary *)userInfo {
    LHMessageModel *model = [userInfo objectForKey:kMessageKey];

    if ([eventName isEqualToString:kRouterEventLongPressName]) {
        [self chatBubbleLongPressed:model ges:[userInfo objectForKey:@"ges"]];
    } else if ([eventName isEqualToString:kRouterEventImageBubbleTapEventName]) {
        //点击图片
        [self chatImageCellBubblePressed:model imageIndex:[userInfo[@"imageIndex"] integerValue]];
    }else if ([eventName isEqualToString:kRouterEventVoiceBubbleTapEventName]) {
        [self chatVoiceCellBubblePressed:model lable:[userInfo objectForKey:@"audio"]];
    }else if([eventName isEqualToString:kRouterEventFileBubbleTapEventName]){
        [self chatFileCellBubblePressed:model];
    } else if ([eventName isEqualToString:kRouterEventCardItemTapEventName]) {
        BMXCardItem *cardItem = userInfo[@"cardItem"];
        if ([userInfo[@"playVoice"] boolValue]) {
            if (self.cardVoicePlaying && self.previewingCardItem == cardItem) {
                [[BMXRecoderTools shareManager] stopPlayRecorder:cardItem.localPath];
                self.cardVoicePlaying = NO;
                self.previewingCardItem = nil;
            } else {
                if (self.cardVoicePlaying && self.previewingCardItem.localPath.length > 0) {
                    [[BMXRecoderTools shareManager] stopPlayRecorder:self.previewingCardItem.localPath];
                }
                [[BMXRecoderTools shareManager] addRecoderDelegate:self];
                [[BMXRecoderTools shareManager] startPlayRecorder:cardItem.localPath];
                self.previewingCardItem = cardItem;
                self.cardVoicePlaying = YES;
            }
        } else {
            [self previewCardItem:cardItem];
        }
    }else if ([eventName isEqualToString:GXRouterEventVideoRecordExit]) {
        [self resignFirstResponder];
        [self.chatBarView cancelAttachmentCapture];
    } else if ([eventName isEqualToString:GXRouterEventVideoRecordFinish]) {
        NSString *videoPath = userInfo[VideoPathKey];
        if (self.chatBarView.collectingVideoAttachment) {
            int duration = [[VideoManager shareManager] getVideoTimeByUrlString:videoPath];
            UIImage *thumbnail = [[VideoManager shareManager] getVideoPreViewImage:[NSURL fileURLWithPath:videoPath]];
            [self.chatBarView insertRecordedVideoAtPath:videoPath thumbnail:thumbnail duration:duration];
        } else {
            [self p_configVideoMessageWithpath:videoPath];
        }
        [self.videoView removeFromSuperview]; // 移除video视图
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            [[VideoManager shareManager] exit];  // 防止内存泄露
        });
        MAXLog(@"发送小视频");
    } else if ([eventName isEqualToString:kRouterEventVideoBubbleTapEventName]) {
        MAXLog(@"点击播放小视频");
        [self chatVideoCellBubblePressed:model];
    } else if ([eventName isEqualToString:kRouterEventChatReadStatusLabelTapEventName]) {
        MAXLog(@"跳转已读列表");
        GroupAlreadyReadListViewController *vc = [[GroupAlreadyReadListViewController alloc] initWithMessage:model.messageObjc group:self.currentGroup];
        [self.navigationController pushViewController:vc animated:YES];
    } else if ([eventName isEqualToString:kRouterEventTextURLTapEventName]) {
        MAXLog(@"点击文本中超链接");
        NSString *url = userInfo[@"url"];
        [self p_showHyperLinkMenuViewController:url];
    } else if ([eventName isEqualToString:kRouterEventSystemMessageVerificationTapEventName]) {
        UserVerificationViewController *vc = [[UserVerificationViewController alloc] init];
        [self.navigationController pushViewController:vc animated:YES];
    }
}

- (void)p_configVideoMessageWithpath:(NSString *)path {
    
    MAXLog(@"%@", path);
    int dur =  [[VideoManager shareManager] getVideoTimeByUrlString:path];
    UIImage *image = [[VideoManager shareManager] getVideoPreViewImage:[NSURL fileURLWithPath:path]];
    NSData *thumbNailData = UIImageJPEGRepresentation(image,1.0f);//第二个参数为压缩倍数
    NSData *data = [NSData dataWithContentsOfFile:path];
    NSDictionary *dic = @{@"videodata" : data,
                          @"thumbnaildata" : thumbNailData,
                          @"thumbImage":image};

    [self p_configsendMessage:dic type:MessageBodyType_Video duartion:dur];
}

-(void)onAddContact {
    BMXRosterItem *roster = self.currentRoster;
    [MAXUtils addContact:self andRosterItem:roster];
}

-(void)clickMoreButton {


    switch (self.messageType) {
        case BMXMessage_MessageType_Group:
            if(self.currentGroup != nil) {
                if (self.currentGroup.groupStatus
                    == BMXGroup_GroupStatus_Normal) {
                    [[[BMXClient sharedClient] groupService] fetchGroupByIdWithGroupId:self.currentGroup.groupId forceRefresh:YES completion:^(BMXGroup *group, BMXError *error) {
                        if(error){
                            [[[BMXClient sharedClient] groupService] fetchGroupByIdWithGroupId:self.currentGroup.groupId forceRefresh:NO completion:^(BMXGroup *group, BMXError *error) {
                                if(error){
                                    return;
                                }
                                [[[BMXClient sharedClient] groupService] getAdmins:group forceRefresh:NO completion:^(BMXGroupMemberList *groupMembers, BMXError *error) {
                                    if(error){
                                        return;
                                    }
                                   NSMutableDictionary* dict = [NSMutableDictionary dictionary];
                                    unsigned long sz = groupMembers.size;
                                    IMAcount* acc = [IMAcountInfoStorage loadObject];
                                    NSString* currentAccId = acc.usedId;
                                    for (int i=0; i<sz; i++) {
                                        BMXGroupMember* member = [groupMembers get:i];
                                        NSString* guidStr = [NSString stringWithFormat:@"%lld", member.getMUid];
                                        if([guidStr isEqualToString:currentAccId]) {
                                            self.isAdmin = YES;
                                        }
                                        [dict setObject:member.getMGroupNickname forKey:guidStr];
                                    }
                                    self.groupNickNameById = [NSDictionary dictionaryWithDictionary:dict];
                                    BOOL hide = group.hideMemberInfo;
                                    NSString* ownerId = [NSString stringWithFormat:@"%lld", group.ownerId];
                                    if (hide && !self.isAdmin && ![ownerId isEqualToString:currentAccId]) {
                                        self.hideMemberInfo = YES;
                                    }else{
                                        self.hideMemberInfo = NO;
                                    }
                                    
                                    GroupDetailViewController* ctrl = [[GroupDetailViewController alloc] initWithGroup:self.currentGroup hideMemberInfo:self.hideMemberInfo];
                                    ctrl.conversation = self.conversation;
                                    [self.navigationController pushViewController:ctrl animated:YES];
                                }];
                            }];

                            return;
                        }
                        [[[BMXClient sharedClient] groupService] getAdmins:group forceRefresh:YES completion:^(BMXGroupMemberList *groupMembers, BMXError *error) {
                            if(error){
                                return;
                            }
                           NSMutableDictionary* dict = [NSMutableDictionary dictionary];
                            unsigned long sz = groupMembers.size;
                            IMAcount* acc = [IMAcountInfoStorage loadObject];
                            NSString* currentAccId = acc.usedId;
                            for (int i=0; i<sz; i++) {
                                BMXGroupMember* member = [groupMembers get:i];
                                NSString* guidStr = [NSString stringWithFormat:@"%lld", member.getMUid];
                                if([guidStr isEqualToString:currentAccId]) {
                                    self.isAdmin = YES;
                                }
                                [dict setObject:member.getMGroupNickname forKey:guidStr];
                            }
                            self.groupNickNameById = [NSDictionary dictionaryWithDictionary:dict];
                            BOOL hide = group.hideMemberInfo;
                            NSString* ownerId = [NSString stringWithFormat:@"%lld", group.ownerId];
                            if (hide && !self.isAdmin && ![ownerId isEqualToString:currentAccId]) {
                                self.hideMemberInfo = YES;
                            }else{
                                self.hideMemberInfo = NO;
                            }
                            
                            GroupDetailViewController* ctrl = [[GroupDetailViewController alloc] initWithGroup:self.currentGroup hideMemberInfo:self.hideMemberInfo];
                            ctrl.conversation = self.conversation;
                            [self.navigationController pushViewController:ctrl animated:YES];
                        }];
                    }];
                } else {
                    [HQCustomToast showDialog:NSLocalizedString(@"This_group_has_been_dismissed", @"该群已解散")];
                }
            }
            break;
        case BMXMessage_MessageType_Single:
            if(self.currentRoster != nil) {
                ChatRosterProfileViewController* vc = [[ChatRosterProfileViewController alloc] initWithRoster:self.currentRoster];
                [self.navigationController pushViewController:vc animated:YES];


//                [self testCommon];
            }
            break;
        default:
            break;
    }
}


//#pragma warning - test
//- (void)testCommon {
//
//    BMXMessageObject *commondmessage = [[BMXMessageObject alloc] initWithBMXCommandMessageText:@"commond" fromId:[self.account.usedId longLongValue ] toId:self.currentRoster.rosterId type:BMXMessageTypeSingle conversationId:self.currentRoster.rosterId];
//
//    [[[BMXClient sharedClient] chatService] sendMessage:commondmessage];
//
//}

#pragma mark - Event
- (void)returnButtonClick {
    MAXLog(@"点击了返回");
    if (self.isForwardSelecting) {
        [self exitForwardSelectionMode];
        return;
    }
    [self.navigationController popViewControllerAnimated:YES];
    //    weakSelf.editContent = content.words;
    
    if (self.delegate &&  [self.delegate respondsToSelector:@selector(chatVCDidSelectReturnButton)]) {
        [self.delegate chatVCDidSelectReturnButton];
    }
}

#pragma mark - Event BubbleItem
// 复制
- (void)copyMessage {
    UIPasteboard *pasteboard  = [UIPasteboard generalPasteboard];
    pasteboard.string         = self.currentMessage.messageObjc.content;
    [[UIMenuController sharedMenuController] setMenuItems:@[]];
}

// 转发
- (void)forwardMessage{
    self.pendingForwardCardItem = nil;
    self.pendingForwardMessages = nil;
    TransterViewController *vc = [[TransterViewController alloc] init];
    vc.delegate = self;
    [self.navigationController pushViewController:vc animated:YES];
    [[UIMenuController sharedMenuController] setMenuItems:@[]];
}

- (void)multiForwardMessage {
    self.pendingForwardCardItem = nil;
    [self enterForwardSelectionModeWithInitialMessage:self.currentMessage];
    [[UIMenuController sharedMenuController] setMenuItems:@[]];
}

// 撤回
- (void)recallMessage {
    [[UIMenuController sharedMenuController] setMenuVisible:NO animated:YES];
    [[[BMXClient sharedClient] chatService] recallMessageWithMsg: self.currentMessage.messageObjc completion:^(BMXError *aError) {
        [self.recallMessages addObject:self.currentMessage];
        self.currentMessage = nil;
        [[UIMenuController sharedMenuController] setMenuItems:@[]];
    }];
}

// 设置未读
- (void)setUnread {
    [[[BMXClient sharedClient] chatService] readCancelWithMsg: self.currentMessage.messageObjc completion:^(BMXError *aError) {
        [[UIMenuController sharedMenuController] setMenuItems:@[]];
    }];
}

// 删除消息
- (void)deleteMessage {
    [[UIMenuController sharedMenuController] setMenuVisible:NO animated:YES];
    [[[BMXClient sharedClient] chatService] removeMessageWithMsg:self.currentMessage.messageObjc synchronize:YES completion:^(BMXError *aError) {
        [[UIMenuController sharedMenuController] setMenuItems:@[]];

        if(self.currentMessage.messageObjc) {
            NSInteger index = -1;
            if ([self.dataSource containsObject:self.currentMessage]) {
                index = [self.dataSource indexOfObject:self.currentMessage];
                [self.dataSource removeObject:self.currentMessage];
            }
            if ([self.messages containsObject:self.currentMessage]) {
                [self.messages removeObject:self.currentMessage];
            }
            
            dispatch_async(dispatch_get_main_queue(), ^{
                [self.tableView reloadData];
            });
            MAXLog(@"删除");
        }
        
        self.currentMessage = nil;
    }];
}

- (NSString *)chatNavTitle {
    if (self.messageType == BMXMessage_MessageType_Group) {
        return self.currentGroup.name ?: @"";
    }
    if (self.messageType == BMXMessage_MessageType_Single) {
        if (self.currentRoster != nil) {
            NSString *title = [MAXUtils getRosterDisplayName:self.currentRoster];
            if (!title || title.length == 0) {
                return [NSString stringWithFormat:@"%lld", self.conversationId];
            }
            return title;
        }
        if (self.conversationId == 0) {
            return NSLocalizedString(@"System_notification", @"系统通知");
        }
    }
    return @"";
}

- (void)enterForwardSelectionModeWithInitialMessage:(LHMessageModel *)message {
    if (self.isForwardSelecting) {
        return;
    }
    self.isForwardSelecting = YES;
    [self.selectedForwardClientIds removeAllObjects];
    if (message) {
        [self.selectedForwardClientIds addObject:[NSNumber numberWithLongLong:message.messageObjc.clientMsgId]];
    }
    [self setNavigationBarTitle:[self chatNavTitle]
              navLeftButtonIcon:@"blackback"
            navRightButtonTitle:NSLocalizedString(@"Forward", @"转发")];
    [self removeNavLeftButtonDefaultEvent];
    [self.navLeftButton addTarget:self action:@selector(returnButtonClick) forControlEvents:UIControlEventTouchUpInside];
    [self.navRightButton addTarget:self action:@selector(confirmForwardSelection) forControlEvents:UIControlEventTouchUpInside];
    self.tableView.allowsSelectionDuringEditing = YES;
    self.tableView.allowsMultipleSelectionDuringEditing = YES;
    [self.tableView setEditing:YES animated:YES];
    if (self.forwardSelectTapGesture && ![self.tableView.gestureRecognizers containsObject:self.forwardSelectTapGesture]) {
        [self.tableView addGestureRecognizer:self.forwardSelectTapGesture];
    }
    self.chatBarView.hidden = YES;
    [self.tableView reloadData];
    if (message && message.indexPath) {
        [self.tableView selectRowAtIndexPath:message.indexPath animated:NO scrollPosition:UITableViewScrollPositionNone];
    }
    [self updateForwardSelectionState];
}

- (void)exitForwardSelectionMode {
    self.isForwardSelecting = NO;
    [self.selectedForwardClientIds removeAllObjects];
    self.pendingForwardMessages = nil;
    [self.tableView setEditing:NO animated:YES];
    if (self.forwardSelectTapGesture) {
        [self.tableView removeGestureRecognizer:self.forwardSelectTapGesture];
    }
    self.chatBarView.hidden = NO;
    [self setupNavWithTitle:[self chatNavTitle]];
    [self.tableView reloadData];
}

- (void)updateForwardSelectionState {
    NSUInteger count = self.selectedForwardClientIds.count;
    self.navRightButton.enabled = count > 0;
    self.navRightButton.alpha = count > 0 ? 1.0 : 0.5;
}

- (long long)forwardSelectKeyForMessageModel:(LHMessageModel *)messageModel {
    if (!messageModel) {
        return 0;
    }
    if (messageModel.clientMsgId != 0) {
        return messageModel.clientMsgId;
    }
    if (messageModel.messageObjc) {
        if (messageModel.messageObjc.clientMsgId != 0) {
            return messageModel.messageObjc.clientMsgId;
        }
        return messageModel.messageObjc.msgId;
    }
    return 0;
}

- (BOOL)isClientMsgIdSelected:(long long)clientMsgId {
    for (NSNumber *number in self.selectedForwardClientIds) {
        if (number.longLongValue == clientMsgId) {
            return YES;
        }
    }
    return NO;
}

- (void)confirmForwardSelection {
    NSMutableArray<LHMessageModel *> *selectedMessages = [NSMutableArray array];
    for (id obj in self.dataSource) {
        if (![obj isKindOfClass:[LHMessageModel class]]) {
            continue;
        }
        LHMessageModel *model = (LHMessageModel *)obj;
        if ([self isClientMsgIdSelected:model.messageObjc.clientMsgId]) {
            [selectedMessages addObject:model];
        }
    }
    if (selectedMessages.count == 0) {
        return;
    }
    self.pendingForwardMessages = selectedMessages;
    TransterViewController *vc = [[TransterViewController alloc] init];
    vc.delegate = self;
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)handleForwardSelectTap:(UITapGestureRecognizer *)gesture {
    if (!self.isForwardSelecting) {
        return;
    }
    CGPoint point = [gesture locationInView:self.tableView];
    NSIndexPath *indexPath = [self.tableView indexPathForRowAtPoint:point];
    if (!indexPath) {
        return;
    }
    id obj = [self.dataSource objectAtIndex:indexPath.row];
    if (![obj isKindOfClass:[LHMessageModel class]]) {
        return;
    }
    LHMessageModel *model = (LHMessageModel *)obj;
    if ([self isClientMsgIdSelected:model.messageObjc.clientMsgId]) {
        NSNumber *clientMsgId = [NSNumber numberWithLongLong:model.messageObjc.clientMsgId];
        [self.selectedForwardClientIds removeObject:clientMsgId];
        [self.tableView deselectRowAtIndexPath:indexPath animated:NO];
    } else {
        NSNumber *clientMsgId = [NSNumber numberWithLongLong:model.messageObjc.clientMsgId];
        [self.selectedForwardClientIds addObject:clientMsgId];
        [self.tableView selectRowAtIndexPath:indexPath animated:NO scrollPosition:UITableViewScrollPositionNone];
    }
    [self updateForwardSelectionState];
}

#pragma mark - Delegate BMXRecoderToolsProtocol
- (void)audioPlayerDidFinishPlaying {
    if (self.cardVoicePlaying) {
        self.cardVoicePlaying = NO;
        [self.cardVoicePlayButton setTitle:NSLocalizedString(@"Card_preview_play", @"播放")
                                  forState:UIControlStateNormal];
    }
    if (self.curVoiceIndexPath) {
        LHChatViewCell *cell = [self.tableView cellForRowAtIndexPath:self.curVoiceIndexPath];
        LHChatAudioBubbleView *bubbleView =  (LHChatAudioBubbleView *)cell.bubbleView;
        [bubbleView.voiceIcon stopAnimating];
        self.curVoiceIndexPath = nil;
    }
}

#pragma mark - Delegate LocationDelegate
- (void)locationManager:(CLLocationManager *)manager didFailWithError:(NSError *)error {
    [HQCustomToast hideWating];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"Alert", @"提示") message:NSLocalizedString(@"location_service_need_to_turn_it_on", @"您还未开启定位服务，是否需要开启？") preferredStyle:UIAlertControllerStyleAlert];
    UIAlertAction *cancel = [UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel", @"取消") style:UIAlertActionStyleCancel handler:^(UIAlertAction * _Nonnull action) {
    }];
    UIAlertAction *queren = [UIAlertAction actionWithTitle:NSLocalizedString(@"Confirm", @"确定") style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        NSURL *setingsURL = [NSURL URLWithString:UIApplicationOpenSettingsURLString];
        [[UIApplication sharedApplication]openURL:setingsURL];
    }];
    [alert addAction:cancel];
    [alert addAction:queren];
    [self.navigationController presentViewController:alert animated:YES completion:nil];
}

- (void)locationManager:(CLLocationManager *)manager didUpdateLocations:(NSArray<CLLocation *> *)locations {
    [HQCustomToast hideWating];
    [self.locationManager stopUpdatingLocation];//停止定位
    //地理反编码
    CLLocation *currentLocation = [locations lastObject];
    CLGeocoder *geoCoder = [[CLGeocoder alloc]init];
    
    CLLocation *newLocation = locations[0];
    CLLocationCoordinate2D oldCoordinate = newLocation.coordinate;
    MAXLog(@"旧的经度：%f,旧的纬度：%f",oldCoordinate.longitude,oldCoordinate.latitude);
    
    NSString *longt = [NSString stringWithFormat:@"%f", oldCoordinate.longitude];
    NSString *lait = [NSString stringWithFormat:@"%f", oldCoordinate.latitude];
    
    //当系统设置为其他语言时，可利用此方法获得中文地理名称
    NSMutableArray
    *userDefaultLanguages = [[NSUserDefaults standardUserDefaults]objectForKey:@"AppleLanguages"];
    // 强制 成 简体中文
    [[NSUserDefaults standardUserDefaults] setObject:[NSArray arrayWithObjects:@"zh-hans", nil]forKey:@"AppleLanguages"];
    [geoCoder reverseGeocodeLocation:currentLocation completionHandler:^(NSArray<CLPlacemark *> * _Nullable placemarks, NSError * _Nullable error) {
        if (placemarks.count > 0) {
            CLPlacemark *placeMark = placemarks[0];
            NSString *city = placeMark.locality;
            if (!city) {
                self.currentCity = NSLocalizedString(@"Failed_to_locate_click_to_retry", @"⟳定位获取失败,点击重试");
            } else {
                self.currentCity = placeMark.locality ;//获取当前城市
                
            }
            
            NSString *addr = [NSString stringWithFormat:@"%@%@%@", placeMark.subLocality,placeMark.thoroughfare,placeMark.name];
            
            UIAlertController *alert = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"Confirm_to_send", @"确定发送？") message:addr preferredStyle:UIAlertControllerStyleAlert];
            UIAlertAction *cancel = [UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel", @"取消") style:UIAlertActionStyleCancel handler:^(UIAlertAction * _Nonnull action) {
            }];
            UIAlertAction *queren = [UIAlertAction actionWithTitle:NSLocalizedString(@"Confirm", @"确定") style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
                           [self p_configsendMessage:@{@"latitude" : lait, @"longitude" :longt, @"address" : addr } type:MessageBodyType_Location duartion:0];

            }];
            [alert addAction:cancel];
            [alert addAction:queren];
            [self.navigationController presentViewController:alert animated:YES completion:nil];
            
            
            
            
            
        } else if (error == nil && placemarks.count == 0 ) {
        } else if (error) {
            self.currentCity = NSLocalizedString(@"Failed_to_locate_click_to_retry", @"⟳定位获取失败,点击重试");
            [HQCustomToast showDialog:self.currentCity];
        }
        // 还原Device 的语言
        [[NSUserDefaults
          standardUserDefaults] setObject:userDefaultLanguages
         forKey:@"AppleLanguages"];
    }];
}



#pragma mark - Delegate TransterMessageVC
- (void)transterSlectedRoster:(BMXRosterItem *)roster {
    if (self.pendingForwardCardItem) {
        BMXCardItem *item = self.pendingForwardCardItem;
        self.pendingForwardCardItem = nil;
        [self sendCardItem:item
                        to:roster.rosterId
               messageType:BMXMessage_MessageType_Single];
        return;
    }
    [self forwardSelectedMessagesToRoster:roster];
    if (self.isForwardSelecting) {
        [self exitForwardSelectionMode];
    }
}

- (void)transterSlectedGroup:(BMXGroup *)group {
    if (self.pendingForwardCardItem) {
        BMXCardItem *item = self.pendingForwardCardItem;
        self.pendingForwardCardItem = nil;
        [self sendCardItem:item
                        to:group.groupId
               messageType:BMXMessage_MessageType_Group];
        return;
    }
    [self forwardSelectedMessagesToGroup:group];
    if (self.isForwardSelecting) {
        [self exitForwardSelectionMode];
    }
}

- (void)transterSlectedRosters:(NSArray<BMXRosterItem *> *)rosters groups:(NSArray<BMXGroup *> *)groups {
    if (self.pendingForwardCardItem) {
        BMXCardItem *item = self.pendingForwardCardItem;
        self.pendingForwardCardItem = nil;
        for (BMXRosterItem *roster in rosters) {
            [self sendCardItem:item
                            to:roster.rosterId
                   messageType:BMXMessage_MessageType_Single];
        }
        for (BMXGroup *group in groups) {
            [self sendCardItem:item
                            to:group.groupId
                   messageType:BMXMessage_MessageType_Group];
        }
        return;
    }
    for (BMXRosterItem *roster in rosters) {
        [self forwardSelectedMessagesToRoster:roster];
    }
    for (BMXGroup *group in groups) {
        [self forwardSelectedMessagesToGroup:group];
    }
    if (self.isForwardSelecting) {
        [self exitForwardSelectionMode];
    }
}

- (void)groupOwnerTransterVCdidSelect:(id)toModel {
    [self forwardSelectedMessagesToRoster:toModel];
}

- (NSArray<LHMessageModel *> *)messagesForForwarding {
    if (self.pendingForwardMessages.count > 0) {
        return self.pendingForwardMessages;
    }
    if (self.currentMessage) {
        return @[self.currentMessage];
    }
    return @[];
}

- (void)forwardSelectedMessagesToRoster:(BMXRosterItem *)roster {
    NSArray<LHMessageModel *> *messages = [self messagesForForwarding];
    [messages enumerateObjectsUsingBlock:^(LHMessageModel *model, NSUInteger idx, BOOL *stop) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC) * (int64_t)idx), dispatch_get_main_queue(), ^{
            BMXMessage *m = [BMXMessage createForwardMessageWithMsg:model.messageObjc from:[self.account.usedId longLongValue] to:roster.rosterId type:BMXMessage_MessageType_Single conversationId:roster.rosterId];
            [[[BMXClient sharedClient] chatService] forwardMessageWithMsg:m completion:^(BMXError *aError) {
                BMXConversation *conversation = [[[BMXClient sharedClient] chatService] openConversationWithConversationId:roster.rosterId type:BMXConversation_Type_Single createIfNotExist:YES];
                [[NSNotificationCenter defaultCenter] postNotificationName:@"RefreshConversation" object:conversation];
            }];
        });
    }];
}

- (void)forwardSelectedMessagesToGroup:(BMXGroup *)group {
    NSArray<LHMessageModel *> *messages = [self messagesForForwarding];
    [messages enumerateObjectsUsingBlock:^(LHMessageModel *model, NSUInteger idx, BOOL *stop) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC) * (int64_t)idx), dispatch_get_main_queue(), ^{
            BMXMessage *m = [BMXMessage createForwardMessageWithMsg:model.messageObjc from:[self.account.usedId longLongValue] to:group.groupId type:BMXMessage_MessageType_Group conversationId:group.groupId];
            [[[BMXClient sharedClient] chatService] forwardMessageWithMsg:m completion:^(BMXError *aError) {
                BMXConversation *conversation = [[[BMXClient sharedClient] chatService] openConversationWithConversationId:group.groupId type:BMXConversation_Type_Group createIfNotExist:YES];
                [[NSNotificationCenter defaultCenter] postNotificationName:@"RefreshConversation" object:conversation];
            }];
        });
    }];
}

// video的bubble被点击
- (void)chatVideoCellBubblePressed:(LHMessageModel *)model {
    [self previewMediaMessage:model.messageObjc downloadIfNeeded:YES];
}

// 图片的bubble被点击
- (void)chatImageCellBubblePressed:(LHMessageModel *)model imageIndex:(NSInteger)imageIndex {
    [self previewMediaMessage:model.messageObjc downloadIfNeeded:YES];
}

- (void)previewMediaMessage:(BMXMessage *)message downloadIfNeeded:(BOOL)downloadIfNeeded {
    if (!message || self.presentedViewController || !self.view.window) return;
    BOOL isVideo = message.contentType == BMXMessage_ContentType_Video;
    if (!isVideo && message.contentType != BMXMessage_ContentType_Image) return;
    BMXFileAttachment *attachment = [BMXFileAttachment dynamicCastWithAttachment:message.attachment];
    NSString *path = attachment.path;
    if (path.length == 0 || ![[NSFileManager defaultManager] isReadableFileAtPath:path]) {
        if (!downloadIfNeeded || self.mediaPreviewDownloadInFlight) return;
        self.mediaPreviewDownloadInFlight = YES;
        __weak typeof(self) weakSelf = self;
        [[[BMXClient sharedClient] chatService] downloadAttachmentWithMsg:message completion:^(BMXError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                __strong typeof(weakSelf) self = weakSelf;
                if (!self) return;
                self.mediaPreviewDownloadInFlight = NO;
                if (!self.view.window || self.navigationController.topViewController != self || self.presentedViewController) return;
                if (error) {
                    [HQCustomToast showDialog:error.localizedDescription];
                    return;
                }
                [self previewMediaMessage:message downloadIfNeeded:NO];
            });
        }];
        return;
    }

    // Adapt the attachment for the shared preview without changing the message.
    NSString *identifier = [NSString stringWithFormat:@"media-%lld", message.clientMsgId];
    NSString *name = attachment.displayName.length ? attachment.displayName : path.lastPathComponent;
    BMXCardItem *item;
    if (isVideo) {
        BMXVideoAttachment *video = [BMXVideoAttachment dynamicCastWithAttachment:message.attachment];
        item = [BMXCardItem videoItemWithId:identifier path:path displayName:name mimeType:@"video/mp4"
                                 duration:video.duration size:CGSizeMake(video.size.getMWidth, video.size.getMHeight)
                            thumbnailPath:video.thumbnailPath];
    } else {
        BMXImageAttachment *image = [BMXImageAttachment dynamicCastWithAttachment:message.attachment];
        item = [BMXCardItem imageItemWithId:identifier path:path displayName:name mimeType:@"image/jpeg"
                                     size:CGSizeMake(image.size.getMWidth, image.size.getMHeight)];
    }
    [self previewCardItem:item];
}

// 语音cell被点击
- (void)chatVoiceCellBubblePressed:(LHMessageModel *)model lable:(NSString *)label {
    if (self.curVoiceIndexPath) {
        LHChatViewCell *cell = [self.tableView cellForRowAtIndexPath:self.curVoiceIndexPath];
        LHChatAudioBubbleView *bubbleView =  (LHChatAudioBubbleView *)cell.bubbleView;
        [bubbleView.voiceIcon stopAnimating];
    }
    [[BMXRecoderTools shareManager] addRecoderDelegate:self];
    [[BMXRecoderTools shareManager] startPlayRecorder:model.vociePath];
    
    LHChatViewCell *cell = [self.tableView cellForRowAtIndexPath:model.indexPath];
    LHChatAudioBubbleView *bubbleView =  (LHChatAudioBubbleView *)cell.bubbleView;
    [bubbleView.voiceIcon startAnimating];
    self.curVoiceIndexPath = model.indexPath;
    
}

- (void)chatFileCellBubblePressed:(LHMessageModel *)model {
    NSLog(@"查看文件");
    BMXFileAttachment *fileAtt = [BMXFileAttachment dynamicCastWithAttachment: model.messageObjc.attachment];
    
    if (fileAtt.path) {
        self.documentIntertactionController = [UIDocumentInteractionController interactionControllerWithURL:[NSURL fileURLWithPath:fileAtt.path]];
        self.documentIntertactionController.delegate = self;
        [self p_presentUIDocument];
    }
}

- (void)previewCardItem:(BMXCardItem *)item {
    if (![item isKindOfClass:[BMXCardItem class]] || item.localPath.length == 0 ||
        ![[NSFileManager defaultManager] fileExistsAtPath:item.localPath]) {
        return;
    }

    self.previewingCardItem = item;
    self.cardPreviewURL = [NSURL fileURLWithPath:item.localPath];
    UIViewController *preview = nil;
    switch (item.type) {
        case BMXCardItemTypeImage: {
            UIImage *image = [UIImage imageWithContentsOfFile:item.localPath];
            preview = image ? [self cardImagePreviewControllerWithImage:image] :
                              [self unsupportedCardPreviewControllerForItem:item];
            break;
        }
        case BMXCardItemTypeVoice:
            preview = [self cardVoicePreviewControllerForItem:item];
            break;
        case BMXCardItemTypeVideo: {
            preview = [UIViewController new];
            preview.view.backgroundColor = UIColor.blackColor;
            self.cardPreviewVideoView = [[ICAVPlayer alloc] initWithPlayerURL:self.cardPreviewURL];
            self.cardPreviewVideoView.delegate = self;
            [self.cardPreviewVideoView embedInView:preview.view];
            break;
        }
        case BMXCardItemTypeFile:
            if ([QLPreviewController canPreviewItem:self.cardPreviewURL]) {
                QLPreviewController *quickLook = [QLPreviewController new];
                quickLook.dataSource = self;
                preview = [self cardContainerForChildController:quickLook];
            } else {
                preview = [self unsupportedCardPreviewControllerForItem:item];
            }
            break;
        case BMXCardItemTypeText:
            break;
    }
    if (!preview) return;

    if (item.type == BMXCardItemTypeImage || item.type == BMXCardItemTypeVideo) {
        preview.edgesForExtendedLayout = UIRectEdgeAll;
        preview.extendedLayoutIncludesOpaqueBars = YES;
    }
    preview.title = (item.type == BMXCardItemTypeVideo || item.type == BMXCardItemTypeImage) ? nil :
        (item.displayName.length > 0 ? item.displayName : item.localPath.lastPathComponent);
    preview.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc]
        initWithImage:[UIImage systemImageNamed:@"chevron.backward"]
                style:UIBarButtonItemStylePlain
               target:self
               action:@selector(closeCardAttachmentPreview)];
    preview.navigationItem.leftBarButtonItem.accessibilityLabel = NSLocalizedString(@"Card_preview_close", @"关闭");
    [self addActionButtonsToCardPreview:preview];

    UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:preview];
    navigation.modalPresentationStyle = UIModalPresentationFullScreen;
    [self presentViewController:navigation animated:YES completion:^{
        if (item.type == BMXCardItemTypeVideo) {
            [self.cardPreviewVideoView paly];
        }
    }];
}

- (void)addActionButtonsToCardPreview:(UIViewController *)preview {
    UILongPressGestureRecognizer *press = [[UILongPressGestureRecognizer alloc]
        initWithTarget:self action:@selector(showCardPreviewMenu:)];
    press.cancelsTouchesInView = NO;
    [preview.view addGestureRecognizer:press];
}

- (void)showCardPreviewMenu:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state != UIGestureRecognizerStateBegan || !self.previewingCardItem) return;
    UIViewController *presenter = self.presentedViewController;
    if (!presenter || presenter.presentedViewController) return;
    MAXCardPreviewMenuController *menu = [MAXCardPreviewMenuController new];
    menu.modalPresentationStyle = UIModalPresentationOverFullScreen;
    menu.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
    __weak typeof(self) weakSelf = self;
    menu.forwardAction = ^{ [weakSelf forwardCardAttachment]; };
    menu.downloadAction = ^{ [weakSelf downloadCardAttachment]; };
    menu.conversationAction = ^(BMXConversation *conversation) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        BMXCardItem *item = self.previewingCardItem;
        UIAlertController *confirm = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"Forward", @"转发")
            message:NSLocalizedString(@"Card_preview_confirm_forward", @"转发此附件到选中的会话？") preferredStyle:UIAlertControllerStyleAlert];
        [confirm addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel", @"取消") style:UIAlertActionStyleCancel handler:nil]];
        [confirm addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"Forward", @"转发") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            [self sendCardItem:item to:conversation.conversationId messageType:conversation.type == BMXConversation_Type_Group ? BMXMessage_MessageType_Group : BMXMessage_MessageType_Single];
        }]];
        [self.presentedViewController presentViewController:confirm animated:YES completion:nil];
    };
    [presenter presentViewController:menu animated:NO completion:nil];
}

- (UIViewController *)cardImagePreviewControllerWithImage:(UIImage *)image {
    UIViewController *preview = [UIViewController new];
    preview.view.backgroundColor = UIColor.blackColor;
    LHCardImagePreviewView *imageView = [[LHCardImagePreviewView alloc] initWithImage:image];
    imageView.translatesAutoresizingMaskIntoConstraints = NO;
    [preview.view addSubview:imageView];
    [NSLayoutConstraint activateConstraints:@[
        [imageView.leadingAnchor constraintEqualToAnchor:preview.view.leadingAnchor],
        [imageView.trailingAnchor constraintEqualToAnchor:preview.view.trailingAnchor],
        [imageView.topAnchor constraintEqualToAnchor:preview.view.topAnchor],
        [imageView.bottomAnchor constraintEqualToAnchor:preview.view.bottomAnchor]
    ]];
    return preview;
}

- (UIViewController *)cardContainerForChildController:(UIViewController *)child {
    UIViewController *container = [UIViewController new];
    container.view.backgroundColor = UIColor.blackColor;
    [container addChildViewController:child];
    child.view.frame = container.view.bounds;
    child.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [container.view addSubview:child.view];
    [child didMoveToParentViewController:container];
    return container;
}

- (UIViewController *)cardVoicePreviewControllerForItem:(BMXCardItem *)item {
    UIViewController *preview = [UIViewController new];
    preview.view.backgroundColor = UIColor.systemBackgroundColor;

    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"waveform.circle.fill"]];
    icon.translatesAutoresizingMaskIntoConstraints = NO;
    icon.tintColor = UIColor.systemBlueColor;
    icon.contentMode = UIViewContentModeScaleAspectFit;
    [preview.view addSubview:icon];

    UILabel *name = [UILabel new];
    name.translatesAutoresizingMaskIntoConstraints = NO;
    name.text = item.displayName.length > 0 ? item.displayName : item.localPath.lastPathComponent;
    name.textAlignment = NSTextAlignmentCenter;
    name.numberOfLines = 2;
    [preview.view addSubview:name];

    UIButton *play = [UIButton buttonWithType:UIButtonTypeSystem];
    play.translatesAutoresizingMaskIntoConstraints = NO;
    play.titleLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    [play setTitle:NSLocalizedString(@"Card_preview_play", @"播放") forState:UIControlStateNormal];
    [play addTarget:self action:@selector(toggleCardVoicePreview:) forControlEvents:UIControlEventTouchUpInside];
    [preview.view addSubview:play];
    self.cardVoicePlayButton = play;

    [NSLayoutConstraint activateConstraints:@[
        [icon.centerXAnchor constraintEqualToAnchor:preview.view.centerXAnchor],
        [icon.centerYAnchor constraintEqualToAnchor:preview.view.centerYAnchor constant:-70],
        [icon.widthAnchor constraintEqualToConstant:92],
        [icon.heightAnchor constraintEqualToConstant:92],
        [name.topAnchor constraintEqualToAnchor:icon.bottomAnchor constant:24],
        [name.leadingAnchor constraintEqualToAnchor:preview.view.leadingAnchor constant:32],
        [name.trailingAnchor constraintEqualToAnchor:preview.view.trailingAnchor constant:-32],
        [play.topAnchor constraintEqualToAnchor:name.bottomAnchor constant:24],
        [play.centerXAnchor constraintEqualToAnchor:preview.view.centerXAnchor],
        [play.widthAnchor constraintGreaterThanOrEqualToConstant:96],
        [play.heightAnchor constraintEqualToConstant:44]
    ]];
    return preview;
}

- (UIViewController *)unsupportedCardPreviewControllerForItem:(BMXCardItem *)item {
    UIViewController *preview = [UIViewController new];
    preview.view.backgroundColor = UIColor.systemBackgroundColor;

    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"doc.fill"]];
    icon.translatesAutoresizingMaskIntoConstraints = NO;
    icon.tintColor = UIColor.systemGrayColor;
    icon.contentMode = UIViewContentModeScaleAspectFit;
    [preview.view addSubview:icon];

    UILabel *name = [UILabel new];
    name.translatesAutoresizingMaskIntoConstraints = NO;
    name.text = item.displayName.length > 0 ? item.displayName : item.localPath.lastPathComponent;
    name.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    name.textAlignment = NSTextAlignmentCenter;
    name.numberOfLines = 2;
    [preview.view addSubview:name];

    NSString *type = item.mimeType.length > 0 ? item.mimeType : item.localPath.pathExtension.uppercaseString;
    UILabel *message = [UILabel new];
    message.translatesAutoresizingMaskIntoConstraints = NO;
    message.text = type.length > 0 ?
        [NSString stringWithFormat:NSLocalizedString(@"Card_preview_unsupported_with_type", @"系统暂不支持预览此格式（%@）"), type] :
        NSLocalizedString(@"Card_preview_unsupported", @"系统暂不支持预览此格式");
    message.textColor = UIColor.secondaryLabelColor;
    message.font = [UIFont systemFontOfSize:14];
    message.textAlignment = NSTextAlignmentCenter;
    message.numberOfLines = 0;
    [preview.view addSubview:message];

    [NSLayoutConstraint activateConstraints:@[
        [icon.centerXAnchor constraintEqualToAnchor:preview.view.centerXAnchor],
        [icon.centerYAnchor constraintEqualToAnchor:preview.view.centerYAnchor constant:-80],
        [icon.widthAnchor constraintEqualToConstant:88],
        [icon.heightAnchor constraintEqualToConstant:88],
        [name.topAnchor constraintEqualToAnchor:icon.bottomAnchor constant:24],
        [name.leadingAnchor constraintEqualToAnchor:preview.view.leadingAnchor constant:32],
        [name.trailingAnchor constraintEqualToAnchor:preview.view.trailingAnchor constant:-32],
        [message.topAnchor constraintEqualToAnchor:name.bottomAnchor constant:16],
        [message.leadingAnchor constraintEqualToAnchor:preview.view.leadingAnchor constant:32],
        [message.trailingAnchor constraintEqualToAnchor:preview.view.trailingAnchor constant:-32]
    ]];
    return preview;
}

- (void)toggleCardVoicePreview:(UIButton *)sender {
    if (self.cardVoicePlaying) {
        [[BMXRecoderTools shareManager] stopPlayRecorder:self.previewingCardItem.localPath];
        [sender setTitle:NSLocalizedString(@"Card_preview_play", @"播放") forState:UIControlStateNormal];
    } else {
        [[BMXRecoderTools shareManager] addRecoderDelegate:self];
        [[BMXRecoderTools shareManager] startPlayRecorder:self.previewingCardItem.localPath];
        [sender setTitle:NSLocalizedString(@"Card_preview_stop", @"停止") forState:UIControlStateNormal];
    }
    self.cardVoicePlaying = !self.cardVoicePlaying;
}

- (void)closeCardAttachmentPreview {
    [self stopCardAttachmentPreviewPlayback];
    __weak typeof(self) weakSelf = self;
    [self dismissViewControllerAnimated:YES completion:^{
        [weakSelf clearCardAttachmentPreviewState];
    }];
}

- (void)forwardCardAttachment {
    BMXCardItem *item = self.previewingCardItem;
    BOOL canForward = item && item.type != BMXCardItemTypeText && item.localPath.length > 0 &&
        [[NSFileManager defaultManager] fileExistsAtPath:item.localPath];
    if (!canForward) {
        [HQCustomToast showDialog:NSLocalizedString(@"Card_preview_forward_file_missing", @"附件尚未下载，无法转发")];
        return;
    }

    self.pendingForwardMessages = nil;
    self.pendingForwardCardItem = item;
    [self stopCardAttachmentPreviewPlayback];
    __weak typeof(self) weakSelf = self;
    [self dismissViewControllerAnimated:YES completion:^{
        [weakSelf clearCardAttachmentPreviewState];
        TransterViewController *viewController = [[TransterViewController alloc] init];
        viewController.delegate = weakSelf;
        [weakSelf.navigationController pushViewController:viewController animated:YES];
    }];
}

- (void)closePlayerViewAction {
    [self closeCardAttachmentPreview];
}

- (void)stopCardAttachmentPreviewPlayback {
    [self.cardPreviewVideoView.player pause];
    if (self.cardVoicePlaying) {
        [[BMXRecoderTools shareManager] stopPlayRecorder:self.previewingCardItem.localPath];
    }
}

- (void)clearCardAttachmentPreviewState {
    self.previewingCardItem = nil;
    self.cardPreviewURL = nil;
    [self.cardPreviewVideoView stop];
    self.cardPreviewVideoView = nil;
    self.cardVoicePlayButton = nil;
    self.cardVoicePlaying = NO;
}

- (NSInteger)numberOfPreviewItemsInPreviewController:(QLPreviewController *)controller {
    return self.cardPreviewURL ? 1 : 0;
}

- (id<QLPreviewItem>)previewController:(QLPreviewController *)controller previewItemAtIndex:(NSInteger)index {
    return self.cardPreviewURL;
}

- (void)downloadCardAttachment {
    BMXCardItem *item = self.previewingCardItem;
    if (!item || ![[NSFileManager defaultManager] fileExistsAtPath:item.localPath]) return;
    if (item.type == BMXCardItemTypeImage || item.type == BMXCardItemTypeVideo) {
        [self saveCardMediaItemToPhotos:item];
        return;
    }

    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc]
        initWithURL:[NSURL fileURLWithPath:item.localPath]
        inMode:UIDocumentPickerModeExportToService];
    UIViewController *presenter = self.presentedViewController ?: self;
    [presenter presentViewController:picker animated:YES completion:nil];
}

- (BMXMessageAttachment *)messageAttachmentForCardItem:(BMXCardItem *)item {
    if (!item || item.localPath.length == 0 ||
        ![[NSFileManager defaultManager] fileExistsAtPath:item.localPath]) {
        return nil;
    }

    NSString *displayName = item.displayName.length > 0 ? item.displayName : item.localPath.lastPathComponent;
    switch (item.type) {
        case BMXCardItemTypeImage: {
            CGSize imageSize = item.mediaSize;
            if (imageSize.width <= 0 || imageSize.height <= 0) {
                UIImage *image = [UIImage imageWithContentsOfFile:item.localPath];
                imageSize = CGSizeMake(image.size.width * image.scale, image.size.height * image.scale);
            }
            BMXMessageAttachmentSize *size = [[BMXMessageAttachmentSize alloc] initWithWidth:imageSize.width
                                                                                      height:imageSize.height];
            BMXImageAttachment *attachment = [[BMXImageAttachment alloc] initWithPath:item.localPath
                                                                                  size:size
                                                                           displayName:displayName];
            [attachment setThumbnail:item.localPath];
            return attachment;
        }
        case BMXCardItemTypeVoice:
            return [[BMXVoiceAttachment alloc] initWithPath:item.localPath
                                                   duration:(int)item.duration
                                                displayName:displayName];
        case BMXCardItemTypeVideo: {
            NSString *thumbnailPath = [self videoThumbnailPathForCardItem:item];
            if (thumbnailPath.length == 0) {
                return nil;
            }
            CGSize videoSize = item.mediaSize;
            if (videoSize.width <= 0 || videoSize.height <= 0) {
                UIImage *thumbnail = [UIImage imageWithContentsOfFile:thumbnailPath];
                videoSize = CGSizeMake(thumbnail.size.width * thumbnail.scale,
                                       thumbnail.size.height * thumbnail.scale);
            }
            BMXMessageAttachmentSize *size = [[BMXMessageAttachmentSize alloc] initWithWidth:videoSize.width
                                                                                      height:videoSize.height];
            return [[BMXVideoAttachment alloc] initWithPath:item.localPath
                                              thumbnailPath:thumbnailPath
                                                   duration:(int)item.duration
                                                       size:size
                                                displayName:displayName];
        }
        case BMXCardItemTypeFile:
            return [[BMXFileAttachment alloc] initWithPath:item.localPath displayName:displayName];
        case BMXCardItemTypeText:
            return nil;
    }
    return nil;
}

- (NSString *)videoThumbnailPathForCardItem:(BMXCardItem *)item {
    if (item.thumbnailPath.length > 0 &&
        [[NSFileManager defaultManager] isReadableFileAtPath:item.thumbnailPath] &&
        [UIImage imageWithContentsOfFile:item.thumbnailPath]) {
        return item.thumbnailPath;
    }

    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:item.localPath]
                                            options:nil];
    AVAssetImageGenerator *generator = [[AVAssetImageGenerator alloc] initWithAsset:asset];
    generator.appliesPreferredTrackTransform = YES;
    generator.maximumSize = CGSizeMake(1280, 1280);
    NSError *error = nil;
    CGImageRef imageRef = [generator copyCGImageAtTime:CMTimeMakeWithSeconds(0, 600)
                                            actualTime:NULL
                                                 error:&error];
    if (!imageRef || error) {
        if (imageRef) CGImageRelease(imageRef);
        return nil;
    }

    UIImage *thumbnail = [UIImage imageWithCGImage:imageRef];
    CGImageRelease(imageRef);
    NSData *thumbnailData = UIImageJPEGRepresentation(thumbnail, 0.82);
    if (thumbnailData.length == 0) return nil;

    LHCardDraftItem *thumbnailDraft = [LHCardDraftItem new];
    thumbnailDraft.kind = LHCardDraftItemKindImage;
    thumbnailDraft.displayName = @"thumbnail.jpg";
    NSString *thumbnailPath = [self p_cardDraftPathForItem:thumbnailDraft
                                                identifier:[NSString stringWithFormat:@"forward-%@", NSUUID.UUID.UUIDString]];
    if (thumbnailPath.length == 0 || ![thumbnailData writeToFile:thumbnailPath atomically:YES]) {
        return nil;
    }
    return thumbnailPath;
}

- (void)sendCardItem:(BMXCardItem *)item
                  to:(long long)toId
         messageType:(BMXMessage_MessageType)messageType {
    BMXMessageAttachment *attachment = [self messageAttachmentForCardItem:item];
    if (!attachment) {
        [HQCustomToast showDialog:NSLocalizedString(@"Card_preview_forward_failed", @"附件转发失败")];
        return;
    }

    BMXMessage *message = [BMXMessage createMessageWithFrom:[self.account.usedId longLongValue]
                                                         to:toId
                                                       type:messageType
                                             conversationId:toId
                                                 attachment:attachment];
    if (!message) {
        [HQCustomToast showDialog:NSLocalizedString(@"Card_preview_forward_failed", @"附件转发失败")];
        return;
    }

    [[[BMXClient sharedClient] chatService] sendMessageWithMsg:message completion:^(BMXError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (error) {
                [HQCustomToast showDialog:NSLocalizedString(@"Card_preview_forward_failed", @"附件转发失败")];
                return;
            }
            BMXConversation_Type conversationType = messageType == BMXMessage_MessageType_Group ?
                BMXConversation_Type_Group : BMXConversation_Type_Single;
            BMXConversation *conversation = [[[BMXClient sharedClient] chatService]
                openConversationWithConversationId:toId
                                               type:conversationType
                                   createIfNotExist:YES];
            [[NSNotificationCenter defaultCenter] postNotificationName:@"RefreshConversation" object:conversation];
        });
    }];
}

- (BOOL)cardPhotoLibraryStatusAllowsSaving:(PHAuthorizationStatus)status {
    if (status == PHAuthorizationStatusAuthorized) return YES;
    if (@available(iOS 14, *)) {
        return status == PHAuthorizationStatusLimited;
    }
    return NO;
}

- (void)saveCardMediaItemToPhotos:(BMXCardItem *)item {
    PHAuthorizationStatus status = [PHPhotoLibrary authorizationStatus];
    if (status == PHAuthorizationStatusNotDetermined) {
        __weak typeof(self) weakSelf = self;
        [PHPhotoLibrary requestAuthorization:^(PHAuthorizationStatus resolvedStatus) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if ([weakSelf cardPhotoLibraryStatusAllowsSaving:resolvedStatus]) {
                    [weakSelf saveCardMediaItemToPhotos:item];
                } else {
                    [HQCustomToast showDialog:NSLocalizedString(@"Card_preview_photo_permission_denied", @"没有照片访问权限，无法保存")];
                }
            });
        }];
        return;
    }
    if (![self cardPhotoLibraryStatusAllowsSaving:status]) {
        [HQCustomToast showDialog:NSLocalizedString(@"Card_preview_photo_permission_denied", @"没有照片访问权限，无法保存")];
        return;
    }

    NSURL *fileURL = [NSURL fileURLWithPath:item.localPath];
    UIImage *image = item.type == BMXCardItemTypeImage ? [UIImage imageWithContentsOfFile:item.localPath] : nil;
    if (item.type == BMXCardItemTypeImage && !image) {
        [HQCustomToast showDialog:NSLocalizedString(@"Card_preview_save_failed", @"保存失败")];
        return;
    }

    [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
        if (item.type == BMXCardItemTypeImage) {
            [PHAssetChangeRequest creationRequestForAssetFromImage:image];
        } else {
            [PHAssetChangeRequest creationRequestForAssetFromVideoAtFileURL:fileURL];
        }
    } completionHandler:^(BOOL success, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [HQCustomToast showDialog:success ?
                NSLocalizedString(@"Card_preview_saved_to_photos", @"已保存到相册") :
                NSLocalizedString(@"Card_preview_save_failed", @"保存失败")];
        });
    }];
}

- (void)p_presentUIDocument{
    [self.documentIntertactionController presentPreviewAnimated:YES];
}

- (void)chatBubbleLongPressedfachu:(LHMessageModel *)message {
    UIAlertController* alert = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"Action", @"操作") message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    
    UIAlertAction* action1 = [UIAlertAction actionWithTitle:NSLocalizedString(@"Forward", @"转发") style:UIAlertActionStyleDefault
                                                    handler:^(UIAlertAction * action) {
                                                        //响应事件
                                                        TransterViewController *vc = [[TransterViewController alloc] init];
                                                        vc.delegate = self;
                                                        [self.navigationController pushViewController:vc animated:YES];
                                                        
                                                        self.currentMessage = message;
                                                        //
                                                        
                                                    }];
    UIAlertAction* action2 = [UIAlertAction actionWithTitle:NSLocalizedString(@"Set_to_unread", @"设置为未读") style:UIAlertActionStyleDefault
                                                    handler:^(UIAlertAction * action) {
                                                        if (message.messageObjc) {
                                                            //
                                                            [[[BMXClient sharedClient] chatService] readCancelWithMsg:message.messageObjc completion:^(BMXError *aError) {
                                                            }];
                                                        }
                                                        
                                                    }];
    
    [alert addAction:action1];
    [alert addAction:action2];
    [alert addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel", @"取消") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
    
   

}

//#warning -test
//- (void)test:(BMXMessageObject *)msg {
//    [self.conversation updateMessageExtension:msg completion:^(BMXError * _Nonnull error) {
//        if (!error) {
//            MAXLog(@"更新成功");
//        }
//
//    }];
//}


- (void)chatBubbleLongPressed:(LHMessageModel *)message
                          ges:(UILongPressGestureRecognizer*)ges {
    
    
//    message.messageObjc.extensionJson = @"rehh";
//    [self test:message.messageObjc];
    
    NSString *date = [NSString stringWithFormat:@"%@",  message.date];
    __block LHChatViewCell *messagecell;
    NSArray *cells = [self.tableView visibleCells];
    [cells enumerateObjectsUsingBlock:^(id obj, NSUInteger idx, BOOL * _Nonnull stop) {
        if ([obj isKindOfClass:[LHChatViewCell class]]) {
            LHChatViewCell *cell = (LHChatViewCell *)obj;
            if ([cell.messageModel.date isEqualToString:date]) {
                messagecell = cell;
                *stop = YES;
            }
        }
    }];
    if (messagecell) {
        CGPoint location       = [ges locationInView:self.tableView];
        NSIndexPath *indexPath = [self.tableView indexPathForRowAtPoint:location];
        _longIndexPath         = indexPath;
        if ([self.chatBarView.textView isFirstResponder]) {
            self.chatBarView.overrideNextResponder = messagecell;
            [[NSNotificationCenter defaultCenter] removeObserver:self name:UIMenuControllerWillHideMenuNotification object:nil];
            [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(menuControllerWillHide:) name:UIMenuControllerWillHideMenuNotification object:nil];
        } else {
            [messagecell becomeFirstResponder];
        }
        [self p_showMenuViewController:messagecell.bubbleView andIndexPath:indexPath message:message];
    }
    
}

- (void)p_showMenuViewController:(UIView *)showInView
                    andIndexPath:(NSIndexPath *)indexPath
                         message:(LHMessageModel *)messageModel {
    self.currentMessage = messageModel;
    
    if (messageModel.type == MessageBodyType_Text) {
        if (_copyMenuItem == nil) {
            _copyMenuItem = [[UIMenuItem alloc] initWithTitle:NSLocalizedString(@"Copy", @"复制") action:@selector(copyMessage)];
        }
    }
    
    if (_forwardMenuItem == nil) {
        _forwardMenuItem = [[UIMenuItem alloc] initWithTitle:NSLocalizedString(@"Forward", @"转发") action:@selector(forwardMessage)];
    }
    if (_multiForwardMenuItem == nil) {
        _multiForwardMenuItem = [[UIMenuItem alloc] initWithTitle:NSLocalizedString(@"Multiple_forward", @"多选转发") action:@selector(multiForwardMessage)];
    }
    
    
    if (_deleteMenuItem == nil) {
        _deleteMenuItem = [[UIMenuItem alloc] initWithTitle:NSLocalizedString(@"Delete", @"删除") action:@selector(deleteMessage)];
    }
    
    NSMutableArray<UIMenuItem *> *menuItems;
    if (messageModel.isSender || self.isGroupAdmin) {
        
        if (_recallMenuItem == nil) {
            _recallMenuItem = [[UIMenuItem alloc] initWithTitle:NSLocalizedString(@"Recall", @"撤回") action:@selector(recallMessage)];
        }
        
        if (messageModel.type == MessageBodyType_Text) {
            if (messageModel.status == MessageDeliveryState_Delivered) {
                menuItems = [@[_copyMenuItem,_forwardMenuItem,_multiForwardMenuItem,_recallMenuItem,_deleteMenuItem] mutableCopy];
            }else{
                menuItems = [@[_copyMenuItem,_forwardMenuItem,_multiForwardMenuItem,_deleteMenuItem] mutableCopy];
            }
        } else {
            if (messageModel.status == MessageDeliveryState_Delivered) {
                menuItems = [@[_forwardMenuItem,_multiForwardMenuItem,_recallMenuItem,_deleteMenuItem] mutableCopy];
            }else{
                menuItems = [@[_forwardMenuItem,_multiForwardMenuItem,_deleteMenuItem] mutableCopy];
            }
        }
    } else {
        if (_unreadMenuItem == nil) {
            _unreadMenuItem = [[UIMenuItem alloc] initWithTitle:NSLocalizedString(@"Set_unread", @"设置未读") action:@selector(setUnread)];
        }
        if (messageModel.type == MessageBodyType_Text) {
            menuItems = [@[_copyMenuItem,_forwardMenuItem,_multiForwardMenuItem,_unreadMenuItem,_deleteMenuItem] mutableCopy];
        } else {
            menuItems = [@[_forwardMenuItem,_multiForwardMenuItem,_unreadMenuItem,_deleteMenuItem] mutableCopy];
        }
        
    }

    if (self.allowChatPin && [self canManagePinnedMessages] && [self isEligiblePinnedMessage:messageModel]) {
        MAXGroupPinnedMessage *pinnedItem = [self pinnedItemWithMessageId:messageModel.messageObjc.msgId];
        _pinMessageMenuItem = [[UIMenuItem alloc] initWithTitle:NSLocalizedString(pinnedItem ? @"Unpin_message" : @"Pin_message", pinnedItem ? @"移除置顶" : @"添加置顶")
                                                        action:pinnedItem ? @selector(unpinCurrentMessage) : @selector(pinCurrentMessage)];
        [menuItems addObject:_pinMessageMenuItem];
    }
    [[UIMenuController sharedMenuController] setMenuItems:menuItems];

    [[UIMenuController sharedMenuController] setTargetRect:showInView.frame inView:showInView.superview];
    if (![[UIMenuController sharedMenuController] isMenuVisible]) {
        UIWindow *window = [[UIApplication sharedApplication].delegate window];
        if ([window isKeyWindow] == NO) {
            [window becomeKeyWindow];
            [window makeKeyAndVisible];
        }
        [[UIMenuController sharedMenuController] setMenuVisible:YES animated:YES];
    }
}

- (void)menuControllerWillHide:(NSNotification *)notification {
    self.chatBarView.overrideNextResponder = nil;
    [[UIMenuController sharedMenuController] setMenuItems:@[]];
    [[NSNotificationCenter defaultCenter] removeObserver:self name:UIMenuControllerWillHideMenuNotification object:nil];
}

- (void)p_showHyperLinkMenuViewController:(NSString *)url {
    UIAlertController* alert = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"open_url", @"打开网址") message:nil preferredStyle:UIAlertControllerStyleActionSheet];
   
    UIAlertAction* action1 = [UIAlertAction actionWithTitle:NSLocalizedString(@"copy_url", @"复制链接") style:UIAlertActionStyleDefault                                                        handler:^(UIAlertAction * action) {
        UIPasteboard *pasteboard  = [UIPasteboard generalPasteboard];
        pasteboard.string         = url;
        [[UIMenuController sharedMenuController] setMenuItems:@[]];
    }];
    UIAlertAction* action2 = [UIAlertAction actionWithTitle:NSLocalizedString(@"navigate_url", @"用Safari打开") style:UIAlertActionStyleDefault
        handler:^(UIAlertAction * action) {
        [self showWebViewWithUrl:url];
    }];
   UIAlertAction* cancelAction = [UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel", @"取消") style:UIAlertActionStyleCancel
                                                         handler:^(UIAlertAction * action) {
                                                         }];
    [alert addAction:action1];
    [alert addAction:action2];
    [alert addAction:cancelAction];
    [self presentViewController:alert animated:YES completion:nil];
}


#pragma mark - Delegate UIDocumentInteractionControllerDelegate
// 预览的时候需要加上系统的代理方法
- (UIViewController *)documentInteractionControllerViewControllerForPreview:(UIDocumentInteractionController *)controller{
    return self;
}

#pragma mark - UITableViewDataSource
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.dataSource.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    id obj = [self.dataSource objectAtIndex:indexPath.row];
    
    if ([obj isKindOfClass:[NSString class]]) {
        LHChatTimeCell *timeCell = (LHChatTimeCell *)[tableView dequeueReusableCellWithIdentifier:NSStringFromClass([LHChatTimeCell class])];
        if (!timeCell) {
            timeCell = [[LHChatTimeCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:NSStringFromClass([LHChatTimeCell class])];
        }
        UIView *timeSelectedBgView = [[UIView alloc] initWithFrame:CGRectZero];
        timeSelectedBgView.backgroundColor = timeCell.contentView.backgroundColor ?: [UIColor clearColor];
        timeCell.selectedBackgroundView = timeSelectedBgView;
        if ([timeCell respondsToSelector:@selector(setMultipleSelectionBackgroundView:)]) {
            UIView *timeMultiSelectedBgView = [[UIView alloc] initWithFrame:CGRectZero];
            timeMultiSelectedBgView.backgroundColor = timeCell.contentView.backgroundColor ?: [UIColor clearColor];
            timeCell.multipleSelectionBackgroundView = timeMultiSelectedBgView;
        }
        timeCell.timeLable.text = (NSString *)obj;
        return timeCell;
    }
    
    LHMessageModel *messageModel = (LHMessageModel *)obj;
    NSString *cellIdentifier = [LHChatViewCell cellIdentifierForMessageModel:messageModel];
    messageModel.indexPath = indexPath;
    LHChatViewCell *messageCell = (LHChatViewCell *)[tableView dequeueReusableCellWithIdentifier:cellIdentifier];
    if (!messageCell) {
        messageCell = [[LHChatViewCell alloc] initWithMessageModel:messageModel hideMemberInfo: self.hideMemberInfo reuseIdentifier:cellIdentifier];
    }
    
    long long callerId = messageModel.messageObjc.fromId;
    BMXMessage *message = messageModel.messageObjc;
    if (message.contentType == BMXMessage_ContentType_RTC) {
        if ([message.config.getRTCAction isEqualToString: @"hangup"]) {
            callerId = messageModel.messageObjc.config.getRTCInitiator;
            messageModel.isSender = [self isSenderOfMessageModel:messageModel];
        }
    }

    if (messageModel.isSender) {
        if (![self.deliveringMsgClientIds containsObject:[NSNumber numberWithLong:(long)messageModel.clientMsgId]]){
            messageCell.messageModel.status = MessageDeliveryState_Delivered;
        }
        if (self.messageType == BMXMessage_MessageType_Single) {
            // 配置是否已读
            if (messageModel.messageObjc.isReadAcked == YES) {
                messageCell.readStatusLabel.text = NSLocalizedString(@"Read", @"已读");
            } else {
                messageCell.readStatusLabel.text = NSLocalizedString(@"Unread", @"未读");
            }
            if (message.type == BMXMessage_MessageType_System) {
                messageCell.readStatusLabel.text = @"";
            }
        } else {
            messageCell.readStatusLabel.text = [NSString stringWithFormat:NSLocalizedString(@"npersons_have_read", @"%d人已读"), messageModel.messageObjc.groupAckCount];
        }
        [messageCell setAvaratImage:self.selfImage];
    }else{
        __weak  LHChatViewCell *weakCell = messageCell;
        [[[BMXClient sharedClient] rosterService] searchWithRosterId:callerId forceRefresh:NO completion:^(BMXRosterItem *roster, BMXError *error) {
            if (!error && roster) {
                
                if ([[NSFileManager defaultManager] fileExistsAtPath:roster.avatarThumbnailPath]) {
                    UIImage *avarat = [UIImage imageWithContentsOfFile:roster.avatarThumbnailPath];
                    [weakCell setAvaratImage:avarat];
                }else {
                    
                    [[[BMXClient sharedClient] rosterService] downloadAvatarWithItem:roster thumbnail:YES callback:^(int progress) {
                        
                    } completion:^(BMXError *error) {
                        if (!error) {
                            UIImage *avarat = [UIImage imageWithContentsOfFile:roster.avatarThumbnailPath];
                            [weakCell setAvaratImage:avarat];
                        }else {
                            [weakCell setAvaratImage:nil];
                        }
                    }];
                }
            } else if (self.conversationId == 0) {
                UIImage *avarat = [UIImage imageNamed:@"systemAvater"];
                [weakCell setAvaratImage:avarat];
            }
        }];
    }
    
    messageModel.isChatGroup = self.messageType == BMXMessage_MessageType_Group;
    messageCell.hideMemberInfo = self.hideMemberInfo;
    if (messageModel.content && ![messageModel.content isKindOfClass:[NSNull class]]){
        [[TextLayoutCache sharedInstance] layoutForKey:messageModel];
    }
    messageCell.messageModel = messageModel;
    if (messageModel.isChatGroup) [self updateGroupNameForCell:messageCell model:messageModel];
    UIView *selectedBgView = [[UIView alloc] initWithFrame:CGRectZero];
    selectedBgView.backgroundColor = messageCell.contentView.backgroundColor ?: [UIColor clearColor];
    messageCell.selectedBackgroundView = selectedBgView;
    if ([messageCell respondsToSelector:@selector(setMultipleSelectionBackgroundView:)]) {
        UIView *multiSelectedBgView = [[UIView alloc] initWithFrame:CGRectZero];
        multiSelectedBgView.backgroundColor = messageCell.contentView.backgroundColor ?: [UIColor clearColor];
        messageCell.multipleSelectionBackgroundView = multiSelectedBgView;
    }
    if (self.isForwardSelecting) {
        messageCell.selectionStyle = UITableViewCellSelectionStyleDefault;
        messageCell.contentView.userInteractionEnabled = NO;
        messageCell.bubbleView.userInteractionEnabled = NO;
        messageCell.headImageView.userInteractionEnabled = NO;
        BOOL check = [self isClientMsgIdSelected:messageModel.messageObjc.clientMsgId];
        messageCell.accessoryType = check ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    } else {
        messageCell.selectionStyle = UITableViewCellSelectionStyleNone;
        messageCell.contentView.userInteractionEnabled = YES;
        messageCell.bubbleView.userInteractionEnabled = YES;
        messageCell.headImageView.userInteractionEnabled = YES;
        messageCell.accessoryType = UITableViewCellAccessoryNone;
    }
    return messageCell;
}

#pragma mark - UITableViewDelegate
- (CGFloat)heightForMesage:(LHMessageModel *)messageModel {
    NSString *renderType  = [TextRenderStorage loadObject];
    BOOL isSystem = messageModel.messageObjc.type == BMXMessage_MessageType_System;
    YYTextLayout *textLayout = [[TextLayoutCache sharedInstance] layoutForKey: messageModel];
    if ([renderType isEqualToString:@"0"] || isSystem) {
        NSString *content = messageModel.content;
        NSDataDetector *detector = [NSDataDetector dataDetectorWithTypes:NSTextCheckingTypeLink error:nil];
        NSArray *matches = [detector matchesInString:content options:0 range:NSMakeRange(0, content.length)];

        NSMutableParagraphStyle *paragraphStyle = [[NSMutableParagraphStyle alloc] init];
        [paragraphStyle setLineSpacing:4];//调整行间距
        [paragraphStyle setParagraphSpacing:4];//调整行间距
        
        NSMutableAttributedString *text = [[NSMutableAttributedString alloc] init];
        NSDictionary *attri = [NSDictionary dictionaryWithObjects:@[[UIFont systemFontOfSize:15],messageModel.isSender ? [UIColor blackColor] : [UIColor lh_colorWithHex:0x47474a],paragraphStyle] forKeys:@[NSFontAttributeName,NSForegroundColorAttributeName,NSParagraphStyleAttributeName]];
        [text appendAttributedString:[[NSAttributedString alloc] initWithString:messageModel.content attributes:attri]];

        
        for (NSTextCheckingResult *match in matches) {
            if (match.resultType == NSTextCheckingTypeLink) {
                [text addAttribute:NSLinkAttributeName value:match.URL range:match.range];
            }
        }
        
        CGFloat width = TEXTLABEL_MAX_WIDTH;
        if (isSystem) {
            width = 360.0f;
        }
        YYTextContainer *container = [YYTextContainer containerWithSize:CGSizeMake(width, MAXFLOAT)];
        textLayout = [YYTextLayout layoutWithContainer:container text:text];
    }
    
    CGFloat height = 2 * BUBBLE_VIEW_PADDING + textLayout.textBoundingSize.height + 30;
    if (messageModel.messageObjc.type == BMXMessage_MessageType_System) {
        height += 35;
    }

    return height;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSObject *obj = [self.dataSource objectAtIndex:indexPath.row];
    if ([obj isKindOfClass:[NSString class]]) {
        return 31;
    } else {
        LHMessageModel *model = (LHMessageModel *)obj;
        CGFloat height;
        NSString *renderType  = [TextRenderStorage loadObject];
        BOOL isSDKCard = model.isCard;
        if (!isSDKCard && [renderType isEqualToString:@"0"] &&
            model.messageObjc.contentType == BMXMessage_ContentType_Text) {
            height = [self heightForMesage:model];
        } else {
            height = [LHChatViewCell tableView:tableView heightForRowAtIndexPath:indexPath withObject:model];
        }
        return height;
    }
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    if (self.isMeetRefresh) {
        return 40;
    }
    return 20;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    if (!self.isMeetRefresh) return nil;
    UIView *refreshView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, MAXScreenW, 40)];
    UIActivityIndicatorView *activityIndicatorView = [[UIActivityIndicatorView alloc] initWithFrame:CGRectMake((MAXScreenW - 15) * 0.5, (20 - 15) * 0.5, 15, 15)];
    activityIndicatorView.activityIndicatorViewStyle = UIActivityIndicatorViewStyleGray;
    [activityIndicatorView startAnimating];
    [refreshView addSubview:activityIndicatorView];
    return refreshView;
}

- (CGFloat)tableView:(UITableView *)tableView heightForFooterInSection:(NSInteger)section {
    return 0.1;
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    if (!self.isForwardSelecting) {
        return NO;
    }
    id obj = [self.dataSource objectAtIndex:indexPath.row];
    return [obj isKindOfClass:[LHMessageModel class]];
}

- (UITableViewCellEditingStyle)tableView:(UITableView *)tableView editingStyleForRowAtIndexPath:(NSIndexPath *)indexPath {
    return UITableViewCellEditingStyleNone;
}

- (NSIndexPath *)tableView:(UITableView *)tableView willSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    if (!self.isForwardSelecting) {
        return indexPath;
    }
    id obj = [self.dataSource objectAtIndex:indexPath.row];
    if (![obj isKindOfClass:[LHMessageModel class]]) {
        return nil;
    }
    return indexPath;
}

- (void)tableView:(UITableView *)tableView willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (!self.isForwardSelecting) {
        return;
    }
    if (indexPath.row >= self.dataSource.count) {
        return;
    }
    id obj = [self.dataSource objectAtIndex:indexPath.row];
    if (![obj isKindOfClass:[LHMessageModel class]]) {
        return;
    }
    LHMessageModel *model = (LHMessageModel *)obj;
    long long key = [self forwardSelectKeyForMessageModel:model];
    if ([self isClientMsgIdSelected:key]) {
        if (![[tableView indexPathsForSelectedRows] containsObject:indexPath]) {
            [tableView selectRowAtIndexPath:indexPath animated:NO scrollPosition:UITableViewScrollPositionNone];
        }
    } else {
        if ([[tableView indexPathsForSelectedRows] containsObject:indexPath]) {
            [tableView deselectRowAtIndexPath:indexPath animated:NO];
        }
    }
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    if (self.isForwardSelecting) {
        return;
    }
}

- (void)tableView:(UITableView *)tableView didDeselectRowAtIndexPath:(NSIndexPath *)indexPath {
    if (self.isForwardSelecting) {
        return;
    }
}

#pragma mark - UIScrollViewDelegate
- (void)scrollViewDidEndDecelerating:(UIScrollView *)scrollView {
    MAXLog(@" scrollViewDidEndDecelerating == %.2f", scrollView.contentOffset.y);
    [self p_dropDownLoadDataWithScrollView:scrollView];
    
    if (self.messageType == BMXMessage_MessageType_Group) {
        return;
    }
    // 屏幕内标记为已读
    NSArray *array = [self.tableView visibleCells];
    NSMutableArray *messageModelList = [NSMutableArray array];
    for (UITableViewCell *cell in array) {
        if ([cell isKindOfClass:[LHChatViewCell class]]) {
            NSIndexPath *indexPath = [self.tableView indexPathForCell:cell];
            if (self.dataSource.count > 0) {
                LHMessageModel *model = self.dataSource[indexPath.row];
                if (model != nil) {
                    [messageModelList addObject:model];
                }
            }
        }
    }
    if (self.messageType == BMXMessage_MessageType_Single) {
        [self ackMessage:messageModelList];
    } else {
        if (self.currentGroup.enableReadAck == YES) {
            [self ackMessage:messageModelList];
        }
    }
}

- (void)ackMessage:(NSArray<LHMessageModel *> *)modelArray {
    for (LHMessageModel *model in modelArray) {
        if ([model.class isKindOfClass:[LHMessageModel class]]) {
            continue;
        }
        if (!model.isSender && model.messageObjc.isReadAcked == NO) {
            [[[BMXClient sharedClient] chatService] ackMessageWithMsg:model.messageObjc completion:^(BMXError *aError) {
            }];
        }
    }
}

- (void)ackMessagebyModel:(LHMessageModel *)model {
    if (!model.isSender == YES && model.messageObjc.isReadAcked == NO) {
        [[[BMXClient sharedClient] chatService] ackMessageWithMsg:model.messageObjc completion:^(BMXError *aError) {
        }];
    }
}

- (void)ackMessagebyMessageObject:(BMXMessage *)messageObject {
    NSString *fromIdStr = [NSString stringWithFormat:@"%lld", messageObject.fromId];
    if (![fromIdStr isEqualToString:self.account.usedId] && messageObject.isRead == NO) {
        [[[BMXClient sharedClient] chatService] ackMessageWithMsg:messageObject completion:^(BMXError *aError) {
        }];
    }
}

- (void)scrollViewDidEndDragging:(UIScrollView *)scrollView willDecelerate:(BOOL)decelerate {
    if (decelerate == NO) {
        MAXLog(@"scrollView停止滚动，完全静止");
        [self p_dropDownLoadDataWithScrollView:scrollView];
    } else {
        MAXLog(@"用户停止拖拽，但是scrollView由于惯性，会继续滚动，并且减速");
    }
}

- (void)scrollViewWillBeginDragging:(UIScrollView *)scrollView {
    //打开会话后一旦用户拖动了画面，则无须再自动滚屏到最新消息
    _needAutoScrollToBottom = false;
    [self.chatBarView hideKeyboard];
}

#pragma mark - XSBrowserDelegate
/** 获取一个和被点击cell一模一样的UIImageView */
- (UIImageView *)XSBrowserDelegate:(XSBrowserAnimateDelegate *)browserDelegate imageViewForRowAtIndex:(NSInteger)index {
    NSArray *cells = [self.tableView visibleCells];
    __block UIImageView *imageView = nil;
    [cells enumerateObjectsUsingBlock:^(id  _Nonnull obj, NSUInteger idx, BOOL * _Nonnull stop) {
        if ([obj isKindOfClass:[LHChatViewCell class]]) {
            LHChatViewCell *cell = (LHChatViewCell *)obj;
            if (cell.messageModel.type == MessageBodyType_Image) {
                LHChatImageBubbleView *imageBubbleView = (LHChatImageBubbleView *)cell.bubbleView;
                if ([cell.messageModel.date isEqualToString:_imageKeys[index]]) {
                    imageView = [[UIImageView alloc] initWithImage:imageBubbleView.imageView.image];
                    imageView.frame = imageBubbleView.imageView.frame;
                    *stop = YES;
                }
            }
        }
    }];
    return imageView;
}

/** 获取被点击cell相对于keywindow的frame */
- (CGRect)XSBrowserDelegate:(XSBrowserAnimateDelegate *)browserDelegate fromRectForRowAtIndex:(NSInteger)index {
    NSArray *cells = [self.tableView visibleCells];
    __block LHChatImageBubbleView *currentImageBubbleView;
    __block UIImageView *imageView = nil;
    [cells enumerateObjectsUsingBlock:^(id  _Nonnull obj, NSUInteger idx, BOOL * _Nonnull stop) {
        if ([obj isKindOfClass:[LHChatViewCell class]]) {
            LHChatViewCell *cell = (LHChatViewCell *)obj;
            if (cell.messageModel.type == MessageBodyType_Image) {
                LHChatImageBubbleView *imageBubbleView = (LHChatImageBubbleView *)cell.bubbleView;
                if ([cell.messageModel.date isEqualToString:_imageKeys[index]]) {
                    imageView = imageBubbleView.imageView;
                    currentImageBubbleView = imageBubbleView;
                    *stop = YES;
                }
            }
        }
    }];
    if (imageView) {
        return [currentImageBubbleView convertRect:imageView.frame toView:[UIApplication sharedApplication].keyWindow];
    } else return CGRectZero;
}

/** 获取被点击cell中的图片, 将来在图片浏览器中显示的尺寸 */
- (CGRect)XSBrowserDelegate:(XSBrowserAnimateDelegate *)browserDelegate toRectForRowAtIndex:(NSInteger)index {
    return CGRectMake(0, 0, MAXScreenW, MAXScreenH);
}

/** 是否在可视区域 */
- (BOOL)XSBrowserDelegate:(XSBrowserAnimateDelegate *)browserDelegate isVisibleForRowAtIndex:(NSInteger)index {
    
    MAXLog(@"是否在可视区域");
    NSArray *cells = [self.tableView visibleCells];
    __block BOOL isVisual = YES;
    [cells enumerateObjectsUsingBlock:^(id  _Nonnull obj, NSUInteger idx, BOOL * _Nonnull stop) {
        if ([obj isKindOfClass:[LHChatViewCell class]]) {
            LHChatViewCell *cell = (LHChatViewCell *)obj;
            if (cell.messageModel.type == MessageBodyType_Image) {
                if ([cell.messageModel.date isEqualToString:_imageKeys[index]]) {
                    isVisual = NO;
                    *stop = YES;
                }
            }
        }
    }];
    return isVisual;
}

#pragma mark - manager

- (void)getHistoryMessageFromServer:(long long)firstMessageId {
    IMAcount *account = self.account;
    long long conversationID = self.conversationId;
    NSInteger conversationType = self.messageType;
    NSTimeInterval refreshGeneration = firstMessageId == 0
        ? [IMAcountInfoStorage historyRefreshGenerationForAccount:account conversationID:conversationID type:conversationType] : 0;
    [[[BMXClient sharedClient] chatService] retrieveHistoryMessagesWithConversation:self.conversation refMsgId:firstMessageId size:10 completion:^(BMXMessageList *messageList, BMXError *error) {
        if (error) {
            [self.tableView.mj_header endRefreshing];
            [self setMessageLoading:NO];
            return;
        }
        [IMAcountInfoStorage completeHistoryRefreshForAccount:account conversationID:conversationID type:conversationType generation:refreshGeneration];
        MAXLog(@"retrieveHistoryBMXconversation:%lu", (unsigned long)messageList.size);
        NSMutableArray *messageListms = [[NSMutableArray alloc] init];
        for (int i=0; i<messageList.size; i++){
            BMXMessage *message = [messageList get:i];
            if (message.contentType != BMXMessage_ContentType_RTC ||
                [message.config.getRTCAction isEqualToString: @"record"]) {
                [messageListms addObject:message];
            }
        }

        NSArray *sortedMessages =  [messageListms sortedArrayUsingComparator:^NSComparisonResult(BMXMessage *message1, BMXMessage *message2) {
            if (message1.serverTimestamp > message2.serverTimestamp) return NSOrderedAscending;
            if (message1.serverTimestamp < message2.serverTimestamp) return NSOrderedDescending;
            if (message1.msgId > message2.msgId) return NSOrderedAscending;
            if (message1.msgId < message2.msgId) return NSOrderedDescending;
            return NSOrderedSame;
        }];
        
        [sortedMessages enumerateObjectsUsingBlock:^(BMXMessage *message, NSUInteger idx, BOOL * stop) {
            if ([message.extension isEqualToString:@"istyping"] || [message.extension isEqualToString:@"endtyping"] ) {
                [self dealWithidTyping:message];
                
            }else {
                
                LHMessageModel *messageModel = [self changeUIModelWithBMXMessage:message atIndex:0];
                if (!messageModel) return;
            }
        }];
        [self p_rebuildOrderedMessageRowsAndTimeMarkers];
        [self.tableView.mj_header endRefreshing];
        [self.tableView reloadData];
        if (firstMessageId == 0) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [self scrollToBottomAnimated:NO refresh:NO];
            });
        }
        [self setMessageLoading:NO];
    }];
}

- (void)p_prepareCardMessageForDisplay:(BMXMessage *)message attempt:(NSUInteger)attempt {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self p_prepareCardMessageForDisplay:message attempt:attempt];
        });
        return;
    }
    NSNumber *identifier = @(message.msgId > 0 ? message.msgId : message.clientMsgId);
    if (attempt == 0) {
        if ([self.preparingCardMessageIds containsObject:identifier]) return;
        [self.preparingCardMessageIds addObject:identifier];
        [[[BMXClient sharedClient] chatService] bmx_prepareCardMessageWithMsg:message];
    }
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        if ([[[BMXClient sharedClient] chatService] bmx_isCardMessageReady:message]) {
            [self.preparingCardMessageIds removeObject:identifier];
            BOOL shouldKeepAtBottom = [self p_isTableViewNearBottom];
            LHMessageModel *messageModel = [self changeUIModelWithBMXMessage:message atIndex:0];
            if (messageModel) {
                if (self.messageType == BMXMessage_MessageType_Single) {
                    [self ackMessagebyModel:messageModel];
                } else if (self.currentGroup.enableReadAck == YES) {
                    [self ackMessagebyModel:messageModel];
                }
                [self p_rebuildOrderedMessageRowsAndTimeMarkers];
                [self.tableView reloadData];
                if (shouldKeepAtBottom) {
                    [self scrollToBottomAnimated:NO refresh:NO];
                }
            }
            return;
        }
        if ([self.preparingCardMessageIds containsObject:identifier]) {
            [self p_prepareCardMessageForDisplay:message attempt:attempt + 1];
        }
    });
}

- (void)getHistoryMessage {
    BMXMessage *firstMessage;
    for (int i = 0; i < self.dataSource.count;i++) {
        LHMessageModel *messageModel = self.dataSource[i];
        if ([messageModel isKindOfClass:[LHMessageModel class]]) {
            firstMessage = messageModel.messageObjc;
            break;
        }
    }
    long long firstMessageId = firstMessage? firstMessage.msgId : 0;
    [self loadMessages:firstMessageId];
}

- (void)messageCellUpdateWithIndex:(NSInteger)index message:(BMXMessage*)message model:(LHMessageModel *)viewmodel{
    __block LHChatViewCell *messageCell = (LHChatViewCell *) [self.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:index inSection:0]];
    if (messageCell == nil) {
        NSArray *cells = [self.tableView visibleCells];
        [cells enumerateObjectsUsingBlock:^(id obj, NSUInteger idx, BOOL * _Nonnull stop) {
            if ([obj isKindOfClass:[LHChatViewCell class]]) {
                LHChatViewCell *cell = (LHChatViewCell *)obj;
                if (cell.messageModel.clientMsgId == message.clientMsgId) {
                    messageCell = cell;
                    *stop = YES;
                }
            }
        }];

    }
    viewmodel.messageObjc.deliveryStatus = message.deliveryStatus;

    switch ( message.deliveryStatus) {
        case BMXMessage_DeliveryStatus_New:
            messageCell.messageModel.status = MessageDeliveryState_Pending;
            break;
        case BMXMessage_DeliveryStatus_Delivering:
            messageCell.messageModel.status = MessageDeliveryState_Delivering;
            break;
        case BMXMessage_DeliveryStatus_Deliveried:
            messageCell.messageModel.status = MessageDeliveryState_Delivered;
            break;
        case BMXMessage_DeliveryStatus_Failed:
            messageCell.messageModel.status = MessageDeliveryState_Failure;
            break;
        case BMXMessage_DeliveryStatus_Recalled:
            messageCell.messageModel.status = MessageDeliveryState_Pending;
            break;

        default:
            break;
    }
    
    [messageCell layoutSubviews];

}

#pragma mark - listener
//  消息状态发生变化
- (void)messageStatusChanged:(BMXMessage *)message error:(BMXError *)error {
    MAXLog(@"message content:%@", message.content);
    if ([self isTypingMessage:message.extension]) {
        // 输入状态扩展不对应可见消息。
        return;
    } else {
        MAXLogDebug(@"Message have no ext");
        if (error) {
            [HQCustomToast showDialog:[error localizedDescription]];
        }
        [self.deliveringMsgClientIds removeObject:[NSNumber numberWithLong:(long) message.clientMsgId]];
        bool sentByMe = false;
        for (LHMessageModel *viewmodel in self.dataSource) {
            if (![viewmodel isKindOfClass:[LHMessageModel class]]) {
                continue;
            }
            BOOL matchesMessage = viewmodel.messageObjc.clientMsgId == message.clientMsgId;
            if (matchesMessage) {
                MAXLogDebug(@"Message found in list");
                sentByMe = true;
                NSInteger index = [self.dataSource indexOfObject:viewmodel];
                if ([NSThread isMainThread]) {
                    [self messageCellUpdateWithIndex:index message:message model:viewmodel];
                }else{
                    dispatch_async(dispatch_get_main_queue(), ^{
                        [self messageCellUpdateWithIndex:index message:message model:viewmodel];
                    });
                }
                break;
            }
        }
        if (!sentByMe) {
            [self dealWithMessage:message];
        }
    }
}

- (void)messageAttachmentUploadProgressChanged:(BMXMessage *)message percent:(int)percent {
    MAXLog(@"%d",percent);
}

// 收到消息
- (void)receivedMessages:(NSArray<BMXMessage*> *)messages {
    MAXLog(@"11--11---收到");
    if (messages.count > 0) {
        for (BMXMessage *message in messages) {
            [self dealWithMessage:message];
        }
    }
}

- (void)receiveDeleteMessages:(NSArray<BMXMessage*> *)messages{
    if (messages.count > 0) {
        for (BMXMessage *message in messages) {
            for (LHMessageModel *m in self.dataSource) {
                if ([m isKindOfClass:[LHMessageModel class]] && m.messageObjc.msgId == message.msgId) {
                    [self.dataSource removeObject:m];
                }
            }
            for (LHMessageModel *m in self.messages) {
                if ([m isKindOfClass:[LHMessageModel class]] && m.messageObjc.msgId == message.msgId) {
                    [self.messages removeObject:m];
                }
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                [self.tableView reloadData];
            });
        }
    }
}

/**
 * 收到追加内容消息
 **/
- (void)receivedAppendContentMessages:(NSArray<BMXMessage*> *)messages {
    for (BMXMessage *message in messages) {
        [_typeWriterLock lock];
        BOOL isTypeWriterRunning = _typeWriterMessageText !=nil && _typeWriterMessageText.length > 0;
        if(isTypeWriterRunning && message.msgId == _typeWriterDbMessageModel.messageObjc.msgId){
            _typeWriterMessageText = message.content;
        }
        [_typeWriterLock unlock];
    }
}
/**
 * 收到变更内容消息
 **/
- (void)receivedReplaceMessages:(NSArray<BMXMessage*> *)messages {
    for (BMXMessage *message in messages) {
        [_typeWriterLock lock];
        BOOL isTypeWriterRunning = _typeWriterMessageText !=nil && _typeWriterMessageText.length > 0;
        if(isTypeWriterRunning && message.msgId == _typeWriterDbMessageModel.messageObjc.msgId){
            _typeWriterMessageText = message.content;
            _needTypeToEnd = YES;
        }else{
            for (LHMessageModel *viewmodel in self.dataSource) {
                if ([viewmodel isKindOfClass:[LHMessageModel class]] &&  viewmodel.messageObjc.msgId  == message.msgId) {
                    NSInteger index = [self.dataSource indexOfObject:viewmodel];
                    dispatch_async(dispatch_get_main_queue(), ^{
                        NSString *date =  [NSString stringWithFormat:@"%lld", message.serverTimestamp];
                        LHMessageModel *dbMessageModel = [[LHIMDBManager shareManager] searchModel:[LHMessageModel class] keyValues:@{@"date" : date, @"status" : @(MessageDeliveryState_Delivered)}];
                        dbMessageModel.messageObjc = message;
                        [dbMessageModel applyCardExtensionFromMessage:message];

                        NSIndexPath *ip = [NSIndexPath indexPathForRow:index inSection:0];
                        [self.tableView reloadRowsAtIndexPaths:@[ip] withRowAnimation:UITableViewRowAnimationNone];
                    });
                }
            }
        }
        [_typeWriterLock unlock];
    }
}

- (void)showTypeWriter{
    [_typeWriterLock lock];
    NSString *typeWriterMessageText = self->_typeWriterMessageText;
    NSIndexPath *typeWriterIndex = self->_typeWriterIndex;
    [_typeWriterLock unlock];
    
    if(typeWriterIndex){
        LHChatViewCell *messageCell = (LHChatViewCell *) [self.tableView cellForRowAtIndexPath:typeWriterIndex];
        if(messageCell){
            [self.tableView reloadRowsAtIndexPaths:@[typeWriterIndex] withRowAnimation:UITableViewRowAnimationNone];
            [self.tableView scrollToRowAtIndexPath:typeWriterIndex atScrollPosition:UITableViewScrollPositionBottom animated:NO];
        }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [self showTypeWriter];
        });
        if(!typeWriterMessageText){
            [_typeWriterLock lock];
            _typeWriterIndex = nil;
            [_messageHandleLock unlock];
            [_typeWriterLock unlock];
        }
    }
}

- (void)stepTypeWriter{
    [_typeWriterLock lock];
    LHMessageModel *typeWriterDbMessageModel = self->_typeWriterDbMessageModel;
    NSString *typeWriterMessageText = self->_typeWriterMessageText;
    NSUInteger msgLen = typeWriterMessageText.length;
    NSUInteger curLen = typeWriterDbMessageModel.content.length + 5;
    if(curLen > msgLen){
        curLen = msgLen;
        _waitingTimes++;
    }else{
        _waitingTimes = 0;
    }
    NSUInteger waitTimes = _waitingTimes;
    [_typeWriterLock unlock];
    
    if(msgLen > 0){
        [_typeWriterLock lock];
        BOOL needTypeToEnd = _needTypeToEnd;
        [_typeWriterLock unlock];

        if(needTypeToEnd){
            typeWriterDbMessageModel.content = typeWriterMessageText;
        }else{
            typeWriterDbMessageModel.content = [typeWriterMessageText substringToIndex:curLen];
        }
        if(!needTypeToEnd && waitTimes < kMaxWaitTimes){
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                [self stepTypeWriter];
            });
        }else{
            [_typeWriterLock lock];
            _needTypeToEnd = NO;
            _typeWriterMessageText = nil;
            [_typeWriterLock unlock];
        }
    }
}

- (void)dealWithMessage:(BMXMessage *)message {
    [_typeWriterLock lock];
    BOOL isTypeWriterRunning = _typeWriterMessageText !=nil && _typeWriterMessageText.length > 0;
    if(isTypeWriterRunning){
        _needTypeToEnd = YES;
    }
    [_typeWriterLock unlock];
    if (message.type == BMXMessage_MessageType_Group) {
        if (self.conversation.type != BMXConversation_Type_Group || message.toId != self.conversation.conversationId) {
            return;
        }
    } else {
        if (message.fromId  != self.conversation.conversationId && message.type == BMXMessage_MessageType_Single) {
            if (message.fromId == [self.account.usedId longLongValue] && message.toId == self.conversation.conversationId) {
            } else {
                return;
            }
        }
    }
    if ([self isHaveExtion:message] ) {
        bool isTyping = [self isInTyping:message];
        dispatch_async(dispatch_get_main_queue(), ^{
            [self dealWithidTyping:isTyping];
        });
        bool isTypingMessage = [self isTypingMessage:message.extension];
        if (isTypingMessage){
            return;
        }
    }
    [_messageHandleLock lock];
    BOOL needTypeWriter = NO;
    {
        if (self.messageType == BMXMessage_MessageType_Single) {
            [self ackMessagebyMessageObject:message];
        } else {
            if (self.currentGroup.enableReadAck == YES) {
                MAXLog(@"enableReadAckandgroupack");

                [self ackMessagebyMessageObject:message];
            }
        }

        
        NSString *date =  [NSString stringWithFormat:@"%lld", message.clientTimestamp];
        LHMessageModel *dbMessageModel = [[LHIMDBManager shareManager] searchModel:[LHMessageModel class] keyValues:@{@"date" : date, @"status" : @(MessageDeliveryState_Delivered)}];
        dbMessageModel.content = message.content;
        dbMessageModel.messageObjc = message;
        [dbMessageModel applyCardExtensionFromMessage:message];
        dbMessageModel.status = MessageDeliveryState_Delivering;
        NSString *fromIdStr = [NSString stringWithFormat:@"%lld", message.fromId];
        BOOL isFrom = [fromIdStr isEqualToString:self.account.usedId];
        dbMessageModel.isSender = [self isSenderOfMessageModel:dbMessageModel];
        dbMessageModel.date = date;
        dbMessageModel.id = date;
        
        if (message.contentType == BMXMessage_ContentType_Text) {
            dbMessageModel.content = message.content;
            
            NSData *data = [message.extension dataUsingEncoding:NSUTF8StringEncoding];
            id result = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if ([result isKindOfClass:[NSDictionary class]] ||
                [result isKindOfClass:[NSMutableDictionary class]]){
                NSDictionary *ext = (NSDictionary *)result;
                NSDictionary *ai = [ext objectForKey:@"ai"];
                if(ai){
                    BOOL aiGenerate = [[ai objectForKey:@"ai_generate"] boolValue];
                    BOOL finish = [[ai objectForKey:@"finish"] boolValue];
                    if(aiGenerate && !finish){
                        needTypeWriter = YES;
                    }
                }
            }

            if(needTypeWriter){
                dbMessageModel.content = @"";
            }
            dbMessageModel.status = MessageDeliveryState_Delivered;
            dbMessageModel.type = MessageBodyType_Text;
            
            [[LHIMDBManager shareManager] insertModel:dbMessageModel];
            dispatch_async(dispatch_get_main_queue(), ^{
                NSIndexPath *index = [self insertNewMessageOrTime:dbMessageModel];
                [self.tableView scrollToRowAtIndexPath:index atScrollPosition:UITableViewScrollPositionBottom animated:NO];
                if (needTypeWriter){
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                                       dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
                        [self->_typeWriterLock lock];
                        self->_typeWriterMessageText = message.content;
                        self->_typeWriterDbMessageModel = dbMessageModel;
                        self->_typeWriterIndex = index;
                        [self->_typeWriterLock unlock];
                        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)),
                                       dispatch_get_main_queue(), ^{
                            [self showTypeWriter];
                        });
                        [self stepTypeWriter];
                    });
                }
            });
        } else if (message.contentType == BMXMessage_ContentType_Image) {
            [[[BMXClient sharedClient] chatService] downloadThumbnailWithMsg:message strategy:BMXChatService_ThumbnailStrategy_ThirdpartyServerCreate completion:^(BMXError *aError) {
            }];
            
            [[[BMXClient sharedClient] chatService] downloadAttachmentWithMsg:message completion:^(BMXError *aError) {
            }];
        } else if (message.contentType == BMXMessage_ContentType_Voice) {
            [[[BMXClient sharedClient] chatService] downloadAttachmentWithMsg:message completion:^(BMXError *aError) {
            }];
            
        } else if (message.contentType == BMXMessage_ContentType_Location) {
            BMXLocationAttachment *locationAttach = [BMXLocationAttachment dynamicCastWithAttachment: message.attachment];
            dbMessageModel.content = [NSString stringWithFormat:NSLocalizedString(@"Current_location", @"当前位置：%@"),locationAttach.address];
            dbMessageModel.status = MessageDeliveryState_Delivered;
            dbMessageModel.type = MessageBodyType_Location;
            [[LHIMDBManager shareManager] insertModel:dbMessageModel];
            NSIndexPath *index = [self insertNewMessageOrTime:dbMessageModel];
            [self.tableView scrollToRowAtIndexPath:index atScrollPosition:UITableViewScrollPositionBottom animated:NO];
        } else if (message.contentType == BMXMessage_ContentType_File) {
            [[[BMXClient sharedClient] chatService] downloadAttachmentWithMsg:message completion:^(BMXError *aError) {
            }];
        }else if (message.contentType == BMXMessage_ContentType_Video) {
            [[[BMXClient sharedClient] chatService] downloadThumbnailWithMsg:message strategy:BMXChatService_ThumbnailStrategy_ThirdpartyServerCreate completion:^(BMXError *aError) {
            }];
        }else if (message.contentType == BMXMessage_ContentType_RTC) {
            if ([message.config.getRTCAction isEqualToString: @"record"]) {
                dbMessageModel.content = message.content;
                if ([message.content isEqualToString:@"rejected"]) {
                    if (!isFrom) {
                        dbMessageModel.content = NSLocalizedString(@"call_rejected", @"通话已拒绝");
                    }else{
                        dbMessageModel.content = NSLocalizedString(@"call_rejected_by_callee", @"通话已被对方拒绝");
                    }
                } else if ([message.content isEqualToString:@"canceled"]) {
                    if (isFrom) {
                        dbMessageModel.content = NSLocalizedString(@"call_canceled", @"通话已取消");
                    }else{
                        dbMessageModel.content = NSLocalizedString(@"call_canceled_by_caller", @"通话已被对方取消");
                    }
                } else if ([message.content isEqualToString:@"timeout"]) {
                    if (isFrom) {
                        dbMessageModel.content = NSLocalizedString(@"callee_not_responding", @"对方未应答");
                    }else{
                        dbMessageModel.content = NSLocalizedString(@"call_not_responding", @"未应答");
                    }
                } else if ([message.content isEqualToString:@"busy"]) {
                    if (!isFrom) {
                        dbMessageModel.content = NSLocalizedString(@"call_busy", @"忙线未接听");
                    }else{
                        dbMessageModel.content = NSLocalizedString(@"callee_busy", @"对方忙");
                    }
                } else{
                    int sec = [dbMessageModel.content intValue]/1000;
                    NSString *format = dbMessageModel.messageObjc.config.isPeerDrop?
                    NSLocalizedString(@"call_ended", @"通话中断：%02d:%02d"):
                    NSLocalizedString(@"call_duration", @"通话时长：%02d:%02d");
                    dbMessageModel.content = [NSString stringWithFormat:format, sec/60, sec%60];
                }

                dbMessageModel.status = MessageDeliveryState_Delivered;
                dbMessageModel.type = MessageBodyType_Text;
                
                [[LHIMDBManager shareManager] insertModel:dbMessageModel];
                NSIndexPath *index = [self insertNewMessageOrTime:dbMessageModel];
                dispatch_async(dispatch_get_main_queue(), ^{
                    [self.tableView scrollToRowAtIndexPath:index atScrollPosition:UITableViewScrollPositionBottom animated:NO];
                });
            }
        }
    }
    if(!needTypeWriter){
        [_messageHandleLock unlock];
    }
}

//  附件下载状态发生变化
- (void)messageAttachmentStatusDidChanged:(BMXMessage *)message
                                    error:(BMXError*)error
                                  percent:(int)percent {
    if (message.type == BMXMessage_MessageType_Group) {
        if (self.conversation.type != BMXConversation_Type_Group || message.toId != self.conversation.conversationId) {
            return;
        }
    } else {
        if (message.fromId  != self.conversation.conversationId || message.type != BMXMessage_MessageType_Single) {
            if (message.fromId == [self.account.usedId longLongValue] && message.toId == self.conversation.conversationId) {
                
            } else {
                return;
            }
        }
    }
    
    if (percent == 101 && !error ) {

        NSString *date =  [NSString stringWithFormat:@"%lld",  message.serverTimestamp];
        LHMessageModel *dbMessageModel = [[LHIMDBManager shareManager] searchModel:[LHMessageModel class] keyValues:@{@"date" : date}];
        dbMessageModel.status = MessageDeliveryState_Delivered;
        dbMessageModel.messageObjc = message;
        [dbMessageModel applyCardExtensionFromMessage:message];
        NSString *fromIdStr = [NSString stringWithFormat:@"%lld", message.fromId];
        dbMessageModel.isSender = [self isSenderOfMessageModel:dbMessageModel];
        dbMessageModel.id = date;
        dbMessageModel.date = date;
        
        if (message.contentType == BMXMessage_ContentType_Image) {
            dbMessageModel.type = MessageBodyType_Image;
            BMXImageAttachment *imageAtt = [BMXImageAttachment dynamicCastWithAttachment: message.attachment];
            dbMessageModel.imageRemoteURL = imageAtt.thumbnailPath;
            dbMessageModel.width = imageAtt.size.getMWidth;
            dbMessageModel.height = imageAtt.size.getMHeight;
            
        } else if (message.contentType == BMXMessage_ContentType_Voice) {
            dbMessageModel.type = MessageBodyType_Voice;
            
            BMXVoiceAttachment *voiceAtt =[BMXVoiceAttachment dynamicCastWithAttachment:message.attachment];
            dbMessageModel.vociePath = voiceAtt.path;
            dbMessageModel.content = [NSString stringWithFormat:@"  %0.1d",voiceAtt.duration];
        } else if (message.contentType == BMXMessage_ContentType_File) {
            dbMessageModel.type = MessageBodyType_File;
            
            BMXFileAttachment *fileAtt = [BMXFileAttachment dynamicCastWithAttachment: message.attachment];
            dbMessageModel.content = fileAtt.displayName ? fileAtt.displayName : @"file";
        }else if (message.contentType == BMXMessage_ContentType_Video) {
            dbMessageModel.type = MessageBodyType_Video;
            BMXVideoAttachment *videoAtt = [BMXVideoAttachment dynamicCastWithAttachment: message.attachment];
            dbMessageModel.imageRemoteURL = videoAtt.thumbnailPath;
            dbMessageModel.width = videoAtt.size.getMWidth;
            dbMessageModel.height = videoAtt.size.getMHeight;
            dbMessageModel.content = videoAtt.displayName ? videoAtt.displayName : @"video";
            dbMessageModel.videoPath = videoAtt.path;

        }

        BOOL hasContain = NO;
        NSInteger index = 0;
        for (int i = 0 ; i < self.dataSource.count; i++) {
            if ([self.dataSource[i] isKindOfClass:[LHMessageModel class]]) {
                LHMessageModel *msg = self.dataSource[i];
                if ([msg.id isEqualToString:dbMessageModel.id]) {
                    hasContain = YES;
                    index = i;
                    break;
                }
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (hasContain) {
                NSIndexPath *ip = [NSIndexPath indexPathForRow:index inSection:0];
                [self.tableView reloadRowsAtIndexPaths:@[ip] withRowAnimation:UITableViewRowAnimationAutomatic];
            }else {
                [[LHIMDBManager shareManager] insertModel:dbMessageModel];
                NSIndexPath *index = [self insertNewMessageOrTime:dbMessageModel];
                [self.tableView scrollToRowAtIndexPath:index atScrollPosition:UITableViewScrollPositionBottom animated:NO];
            }
        });
    } else {
//        MAXLog(@"%@", error.errorMessage);
    }
}

//消息撤回状态改变
- (void)messageRecallStatusDidChanged:(BMXMessage *)message error:(BMXError *)error {
    MAXLog(@"消息撤回状态");
    
    if (!error) {
        LHMessageModel *deleteObject = nil;
        for (LHMessageModel *recallMessage in self.recallMessages) {
            
            NSString *recallId = [NSString stringWithFormat:@"%lld", recallMessage.messageObjc.msgId];
            NSString *messagId = [NSString stringWithFormat:@"%lld", message.msgId];
            
            if ([recallId isEqualToString:messagId]) {
                deleteObject = recallMessage;
                break;
                
            }
        }
        if(deleteObject) {
            NSInteger index = -1;
            [self.recallMessages removeObject:deleteObject];
            
            if ([self.dataSource containsObject:deleteObject]) {
                index = [self.dataSource indexOfObject:deleteObject];
                [self.dataSource removeObject:deleteObject];
            }
            if ([self.messages containsObject:deleteObject]) {
                [self.messages removeObject:deleteObject];
            }
            
            dispatch_async(dispatch_get_main_queue(), ^{
                [self.tableView reloadData];
            });
            MAXLog(@"删除");
        }
    } else {
        [HQCustomToast showDialog:[NSString stringWithFormat:@"%@", error.description]];
    }
}

//收到撤回的消息
- (void)receivedRecallMessages:(NSArray<BMXMessage *> *)messages{
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self receivedRecallMessages:messages];
        });
        return;
    }

    for (LHMessageModel *lhModel in self.dataSource) {
        if (![lhModel isKindOfClass:[LHMessageModel class]]) {
            continue;
        }
        BMXMessage *messageObjec = [messages firstObject];
        if (lhModel.messageObjc.msgId == messageObjec.msgId) {
            
            //更新撤回的信息的显示内容
            lhModel.content = NSLocalizedString(@"Withdrawn_by_the_other_party", @"对方已撤回");
            lhModel.type = MessageBodyType_Text;
//            messageObjec.contentType = BMXMessage_ContentType_Text;
            messageObjec.content = NSLocalizedString(@"Withdrawn_by_the_other_party", @"对方已撤回");
            
            [self.tableView reloadData];
        }
    }
    MAXLog(@"收到撤回的消息");
}

/**
 * 收到消息已读回执
 **/
- (void)receivedReadAcks:(NSArray<BMXMessage*> *)messages {
    //会话列表页面 刷新已读未读状态
    //会话页面 刷新已读未读状态
    
    //更新未读数
    MAXLog(@"收到消息已读回执");
    if (self.messageType == BMXMessage_MessageType_Single) {
        for (BMXMessage *message in messages) {
            for (LHMessageModel *viewmodel in self.dataSource) {
                if ([viewmodel isKindOfClass:[LHMessageModel class]] &&  viewmodel.messageObjc.msgId  == message.msgId) {
                    NSInteger index = [self.dataSource indexOfObject:viewmodel];
                    dispatch_async(dispatch_get_main_queue(), ^{
                        LHChatViewCell *messageCell = (LHChatViewCell *) [self.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:index inSection:0]];
                        viewmodel.messageObjc.isReadAcked = YES;
                        messageCell.readStatusLabel.text = NSLocalizedString(@"Read", @"已读");
                    });
                }
            }
        }
    } else {
            for (BMXMessage *message in messages) {
                for (LHMessageModel *viewmodel in self.dataSource) {
                    if ([viewmodel isKindOfClass:[LHMessageModel class]] &&  viewmodel.messageObjc.msgId  == message.msgId) {
                        NSInteger index = [self.dataSource indexOfObject:viewmodel];
                        dispatch_async(dispatch_get_main_queue(), ^{
                            LHChatViewCell *messageCell = (LHChatViewCell *) [self.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:index inSection:0]];
                            viewmodel.messageObjc.isReadAcked = YES;
                            messageCell.readStatusLabel.text = [NSString stringWithFormat:NSLocalizedString(@"npersons_have_read", @"%d人已读"),message.groupAckCount];
                        });
                    }
                }
            }
        
    }
    
}

#pragma mark -- recoder
// 语音动画
- (BMXVoiceHud *)voiceHud {
    if (!_voiceHud) {
        _voiceHud = [[BMXVoiceHud alloc] initWithFrame:CGRectMake(0, 0, 155, 155)];
        _voiceHud.hidden = YES;
        [self.view addSubview:_voiceHud];
        _voiceHud.center = CGPointMake(MAXScreenW/2, MAXScreenH/2);
    }
    return _voiceHud;
}

// 语音动画提示文字
- (UILabel *)voiceTip {
    if (!_voiceTip) {
        _voiceTip = [[UILabel alloc] init];
        _voiceTip.hidden = YES;
        _voiceTip.textColor = [UIColor whiteColor];
        _voiceTip.font = [UIFont systemFontOfSize:14.0];
        [self.view addSubview:_voiceTip];
    }
    return _voiceTip;
}

// 语音动画计时器
- (NSTimer *)timer {
    if (!_timer) {
        _timer =[NSTimer scheduledTimerWithTimeInterval:0.1f target:self selector:@selector(progressChange) userInfo:nil repeats:YES];
    }
    return _timer;
}

- (void)timerInvalue {
    [_timer invalidate];
    _timer  = nil;
}

// 录音动画
- (void)progressChange {
    AVAudioRecorder *recorder = [[BMXRecoderTools shareManager] recorder] ;
    [recorder updateMeters];
    float power= [recorder averagePowerForChannel:0];
    CGFloat progress = (1.0/160)*(power + 160);
    self.voiceHud.progress = progress;
}

- (void)changeVoiceTipWithText:(NSString *) text{
    self.voiceTip.text = text;
    [self.voiceTip sizeToFit];
    self.voiceTip.center = CGPointMake(MAXScreenW/2, MAXScreenH/2 + 50);
}

// 录音
- (void)chatViewDidStartRecordingVoice:(LHChatBarView *)chatView {
    self.recordName = [self p_currentRecordFileName];
    [[BMXRecoderTools shareManager] startRecordingWithFileName:self.recordName completion:^(NSError *error) {
        if (error) {
            if (error.code == 201) {
                
                [LHTools showPermissionSettingAlertWithMessage:NSLocalizedString(@"allow_BMX_to_access_your_microphone", @"请在iPhone的设置-隐私-麦克风选项中，允许BMX访问你的手机麦克风。")
                                       presentingViewController:self];
            }
        } else {            
            [self timerInvalue];
            self.voiceHud.hidden = NO;
            self.voiceTip.hidden = NO;
            [self timer];
            [self changeVoiceTipWithText: NSLocalizedString(@"Finger_up", @"手指上移，取消发送")];
        }
    }];
}
//
//- (void)chatBar:(LHChatBarView *)chatBar didChangeHeight:(CGFloat)newTotalHeight keyboardHeight:(CGFloat)keyboardHeight animationDuration:(NSTimeInterval)duration animationCurve:(UIViewAnimationCurve)curve {
//    
//    // 在这里处理布局变化
//    // 1. 更新ChatBar的frame或约束，以及可能随之移动的其他UI元素（如tableView）
//    // 2. 通常需要将键盘高度和动画参数应用到布局调整中，以实现平滑动画
//    
//    // 示例：更新ChatBar的约束（假设使用Auto Layout）
////    self.chatBarBottomConstraint.constant = keyboardHeight; // 假设有一个约束ChatBar底部的约束
//    [self.view setNeedsUpdateConstraints];
//    
//    // 使用接收到的动画参数执行动画
//    [UIView animateWithDuration:duration
//                          delay:0
//                        options:(curve << 16) // 将UIViewAnimationCurve转换为UIViewAnimationOptions
//                     animations:^{
//        [self.view layoutIfNeeded]; // 触发布局更新动画
//        // 也可以同时调整其他需要跟随键盘移动的视图，例如调整tableView的contentInset
//        UIEdgeInsets newInset = self.tableView.contentInset;
//        newInset.bottom = keyboardHeight + chatBar.bounds.size.height; // 根据实际情况计算
//        self.tableView.contentInset = newInset;
//        self.tableView.scrollIndicatorInsets = newInset;
//    } completion:nil];
//}


- (NSString *)p_currentRecordFileName {
    NSTimeInterval timeInterval = [[NSDate date] timeIntervalSince1970] * 1000;
    NSString *fileName = [NSString stringWithFormat:@"%ld",(long)timeInterval];
    return fileName;
}


- (void)chatViewDidCancelRecordingVoice:(LHChatBarView *)chatView {
    [chatView cancelAttachmentCapture];
    [[BMXRecoderTools shareManager] removeCurrentRecordFile:self.recordName];
    self.voiceHud.hidden = YES;
    self.voiceTip.hidden = YES;
    [self timerInvalue];
}

- (void)chatViewDidStopRecordingVoice:(LHChatBarView *)chatView {
    __weak typeof(self) weakSelf = self;
    [[BMXRecoderTools shareManager] stopRecordingWithCompletion:^(NSString *recordPath, int duation) {
        
        self.voiceHud.hidden = YES;
        self.voiceTip.hidden = YES;

        if ([recordPath isEqualToString:shortRecord]) {
            [chatView cancelAttachmentCapture];
            MAXLog(@"录音时间太短");
        } else if (chatView.collectingVoiceAttachment) {
            [chatView insertRecordedVoiceAtPath:recordPath duration:duation];
        } else {
            NSLog(@"发送录音消息 == %@", recordPath);
            [weakSelf sendVocieMessage:recordPath duration:duation];
        }
        [self timerInvalue];
    }];
}

- (void)chatViewDidDrag:(BOOL)inside {
    
    if (inside) {
        [_timer setFireDate:[NSDate distantPast]];
        _voiceHud.image  = [UIImage imageNamed:@"voice_1"];
        [self changeVoiceTipWithText: NSLocalizedString(@"Finger_up", @"手指上移，取消发送")];
    } else {
        [_timer setFireDate:[NSDate distantFuture]];
        self.voiceHud.animationImages  = nil;
        self.voiceHud.image = [UIImage imageNamed:@"cancelVoice"];
        [self changeVoiceTipWithText: NSLocalizedString(@"Finger_release", @"松开手指，取消发送")];
    }
}

- (BMXMessage *)configMessage:(id)message {
    BMXMessage *messageObject;
    long long toId = 0;
    NSInteger conversationId = self.conversationId;
    if (self.messageType == BMXMessage_MessageType_Single) {
        toId = self.currentRoster.rosterId;
    }else {
        toId = self.currentGroup.groupId;
    }
    
    if ([message isKindOfClass:[NSString class]]) {
        messageObject = [BMXMessage createMessageWithFrom:[self.account.usedId longLongValue] to:toId type:self.messageType conversationId:conversationId content:message];
    }else {
        messageObject = [BMXMessage createMessageWithFrom:[self.account.usedId longLongValue] to:toId type:self.messageType conversationId:conversationId attachment:message];
    }
    return messageObject;
}

- (BMXMessageConfig *)dealtWithConfigjson {
    BMXMessageConfig *config = [BMXMessageConfig createMessageConfigWithMentionAll:NO];
    ListOfLongLong *idArray = [[ListOfLongLong alloc] init];
    for (BMXRosterItem *roster in self.atArray) {
        long long rosterId = roster.rosterId;
        [idArray addWithX: &rosterId];
    }
    config.mentionList = idArray;
    config.mentionAll  = false;
    return config;
}

#pragma mark  - sendMessage
- (void)p_configsendMessage:(id)content type:(MessageBodyType)type duartion:(int)duartion {
    // 发送消息
    BMXMessage *messageObject;
    __block LHMessageModel *messageModel = [LHMessageModel new];
    messageModel.isSender = YES;
    messageModel.status = MessageDeliveryState_Delivering;
    messageModel.type = type;
    switch (type) {
        case MessageBodyType_Text: {
            messageModel.content = content;
            NSString *messageText = content;
            messageObject = [self configMessage:messageText];
            if (self.messageType == BMXMessage_MessageType_Group && self.groupAt == YES) {
                messageObject.config = [self dealtWithConfigjson];
                self.groupAt = NO;
            }
            
            break;
        }
        case MessageBodyType_Image: {
            UIImage *image = (UIImage *)content;
            messageModel.width = image.size.width;
            messageModel.height = image.size.height;
            [SDImageCache.sharedImageCache storeImage:image forKey:messageModel.date completion:nil];
            
            NSData *imageData = UIImageJPEGRepresentation(image,1.0f);
            NSData *thumImageData =  UIImageJPEGRepresentation(image,1.0f);
            BMXMessageAttachmentSize *sz = [[BMXMessageAttachmentSize alloc] initWithWidth:image.size.width height:image.size.height];
            BMXImageAttachment *imageAttachment = [[BMXImageAttachment alloc] initWithData:imageData thumbnailData:thumImageData imageSize:sz displayName:@"1" conversationId:(long)self.conversationId];
            messageObject = [self configMessage:imageAttachment];
            messageModel.imageRemoteURL = [imageAttachment thumbnailPath];
            break;
        }
        case MessageBodyType_Voice: {
            NSString *voicePath = (NSString *)content;
            BMXVoiceAttachment *vocieAttachment = [[BMXVoiceAttachment alloc] initWithPath:voicePath duration:duartion displayName:@"voice"];
            messageObject = [self configMessage:vocieAttachment];
            messageModel.vociePath = voicePath;
            messageModel.content = [NSString stringWithFormat:@"  %d s",duartion];
            
            break;
        }
        case MessageBodyType_Location: {
            NSDictionary *locationInfo = (NSDictionary *)content;
            double latitude = [locationInfo[@"latitude"] doubleValue];
            double longitude = [locationInfo[@"longitude"] doubleValue];
            NSString *address = locationInfo[@"address"];
            
            BMXLocationAttachment *locationment = [[BMXLocationAttachment alloc] initWithLatitude:latitude longitude:longitude address:address];
            messageObject = [self configMessage:locationment];
            messageModel.content = [NSString stringWithFormat:NSLocalizedString(@"Current_location", @"当前位置：%@"),locationment.address];
            break;
        }
        case MessageBodyType_File: {
            NSDictionary *dic = [NSDictionary dictionaryWithDictionary:content];
            BMXFileAttachment *fileAttachment = [[BMXFileAttachment alloc] initWithData:dic[@"data"] displayName:dic[@"displayName"] conversationId: (long)self.conversationId];
            messageObject = [self configMessage:fileAttachment];
            messageModel.content = dic[@"displayName"];
            break;
        }
            
        case MessageBodyType_Video: {
            NSDictionary *dic = [NSDictionary dictionaryWithDictionary:content];
            UIImage *image = dic[@"thumbImage"];
            BMXMessageAttachmentSize *sz = [[BMXMessageAttachmentSize alloc] initWithWidth:image.size.width height:image.size.height];
            BMXVideoAttachment *videoAttachment = [[BMXVideoAttachment alloc] initWithData:dic[@"videodata"]
                                                                             thumbnailData:dic[@"thumbnaildata"]
                                                                                  duration:duartion
                                                                                      size:sz
                                                                               displayName:@"1.mp4" conversationId:(long)self.conversationId];
            messageObject = [self configMessage:videoAttachment];
            messageModel.content = dic[@"displayName"];
            messageModel.width = image.size.width;
            messageModel.height = image.size.height;
            messageModel.imageRemoteURL = [videoAttachment thumbnailPath];
            messageModel.videoPath = videoAttachment.path;


            break;
        }
        default:
            break;
    }
    
    messageModel.date = [NSString stringWithFormat:@"%lld", messageObject.clientTimestamp];
    messageModel.id = messageModel.date;
    messageModel.clientMsgId = messageObject.clientMsgId;
    messageModel.messageObjc = messageObject;
    [self.deliveringMsgClientIds addObject:[NSNumber numberWithLong:(long) messageModel.clientMsgId]];

    [[LHIMDBManager shareManager] insertModel:messageModel];
    
    [_typeWriterLock lock];
    BOOL isTypeWriterRunning = _typeWriterMessageText !=nil && _typeWriterMessageText.length > 0;
    if(isTypeWriterRunning){
        _needTypeToEnd = YES;
    }
    [_typeWriterLock unlock];

    double delay = isTypeWriterRunning ? 0.2 : 0;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)),dispatch_get_main_queue(), ^{
        NSString *time = [LHTools dayStringWithDate:[NSString stringWithFormat:@"%f",messageModel.messageObjc.serverTimestamp * 0.001]];
        if (messageModel.messageObjc.serverTimestamp * 0.001 - self.lastTime.doubleValue > 3 * 60) {
            self.lastTime = [NSString stringWithFormat:@"%f",messageModel.messageObjc.serverTimestamp * 0.001];
            [self insertNewMessageOrTime:time];
            //        self.lastTime = time;
        }
        
        NSIndexPath *index = messageModel.type == MessageBodyType_Image ?
            [self addImageMessageModel:messageModel atIndex:NSUIntegerMax updateTable:YES] :
            [self insertNewMessageOrTime:messageModel];
        if (index) {
            [self.tableView scrollToRowAtIndexPath:index atScrollPosition:UITableViewScrollPositionBottom animated:NO];
        }
        if (messageObject) {
            messageObject.clientTimestamp = [messageModel.date longLongValue];
            [[[BMXClient sharedClient] chatService] sendMessageWithMsg: messageObject completion:^(BMXError *aError) {
            }];
        }
    });

}

//voice
- (void)sendVocieMessage:(NSString *)recordPath duration:(int)duration{
    [self p_configsendMessage:recordPath type:MessageBodyType_Voice duartion:duration];
}

#pragma mark - Delegate LHChatBarViewDelegate
- (void)chatViewSendLocation {
    [self p_StartLocate];
}

- (void)chatViewVideoCall {
    [self p_startRTCCallWithVideo:YES];
}

- (void)chatViewVoiceCall {
    [self p_startRTCCallWithVideo:NO];
}

- (void)p_startRTCCallWithVideo:(BOOL)hasVideo {
    if (hasVideo) {
        if (![LHTools cameraLimit] || ![LHTools microphoneLimit]) {
            [LHTools showPermissionSettingAlertWithMessage:NSLocalizedString(@"allow_MaxIM_to_access_your_camera_and_microphone", @"请在iPhone的设置-隐私选项中，允许Lanying IM访问你的摄像头和麦克风。")
                                   presentingViewController:self];
            return;
        }
    } else if (![LHTools microphoneLimit]) {
        [LHTools showPermissionSettingAlertWithMessage:NSLocalizedString(@"allow_BMX_to_access_your_microphone", @"请在iPhone的设置-隐私-麦克风选项中，允许BMX访问你的手机麦克风。")
                               presentingViewController:self];
        return;
    }

    CallViewController *videoCallViewController =
        [[CallViewController alloc] initForRoom:[self.account.usedId longLongValue]
                                                 callId:0
                                                   myId:[self.account.usedId longLongValue]
                                                 peerId:self.currentRoster.rosterId
                                              messageId:0
                                                    pin:@""
                                               isCaller:YES
                                               hasVideo:hasVideo
                                          currentRoster:_currentRoster];
    videoCallViewController.modalTransitionStyle =  UIModalTransitionStyleCrossDissolve;
    videoCallViewController.modalPresentationStyle = UIModalPresentationFullScreen;
    [self presentViewController:videoCallViewController
                       animated:NO
                     completion:nil];
}

- (void)p_StartLocate {
    CLAuthorizationStatus status = [CLLocationManager authorizationStatus];
    switch (status) {
        case kCLAuthorizationStatusNotDetermined:{
            [self.locationManager requestWhenInUseAuthorization];
        }
            break;
            
        case kCLAuthorizationStatusRestricted:
        case kCLAuthorizationStatusDenied:{
            
            UIAlertController *alert = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"Alert", @"提示") message:NSLocalizedString(@"location_service_need_to_turn_it_on", @"您还未开启定位服务，是否需要开启？") preferredStyle:UIAlertControllerStyleAlert];
            UIAlertAction *cancel = [UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel", @"取消") style:UIAlertActionStyleCancel handler:^(UIAlertAction * _Nonnull action) {
            }];
            UIAlertAction *queren = [UIAlertAction actionWithTitle:NSLocalizedString(@"Confirm", @"确定") style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
                NSURL *setingsURL = [NSURL URLWithString:UIApplicationOpenSettingsURLString];
                [[UIApplication sharedApplication]openURL:setingsURL];
            }];
            [alert addAction:cancel];
            [alert addAction:queren];
            [self.navigationController presentViewController:alert animated:YES completion:nil];
        }
            break;
            
        default:{
            self.locationManager.delegate = self;//设置代理
            self.locationManager.desiredAccuracy = kCLLocationAccuracyBest;//设置精度
            self.locationManager.distanceFilter = 1000.0f;//距离过滤
            [self.locationManager requestWhenInUseAuthorization];//位置权限申请
            [self.locationManager requestLocation];//开始定位
            [HQCustomToast showWating];
        }
            
            break;
    }
}

- (void)chatViewSendVideoWithVideoView:(VideoView *)view {
    self.videoView = view;
    view.hidden = NO;
        // 在这里创建视频设配
        UIView *videoLayerView = [view viewWithTag:1000];
        UIView *placeholderView = [view viewWithTag:1001];
        [[VideoManager shareManager] setVideoPreviewLayer:videoLayerView];
        [NSTimer scheduledTimerWithTimeInterval:1.0 target:self selector:@selector(videoPreviewLayerWillAppear:) userInfo:placeholderView repeats:NO];
}

// 移除录视频时的占位图片
- (void)videoPreviewLayerWillAppear:(NSTimer *)timer
{
    UIView *placeholderView = (UIView *)[timer userInfo];
    [placeholderView removeFromSuperview];
}

#pragma mark - ChatBarViewDelegate
// barview event
- (void)chatViewSelectedFile:(NSString *)filePath {
    [self p_configsendMessage:filePath type:MessageBodyType_File duartion:0];
}

- (void)chatViewSelectedFileData:(NSData *)data displayName:(NSString *)displayName {
    
    [self p_configsendMessage:@{@"data":data,
                        @"displayName":displayName}
                 type:MessageBodyType_File duartion:0];
}

- (void)chatViewDidTapQuickReply {
    __weak typeof(self) weakSelf = self;
    MAXQuickReplyViewController *viewController = [[MAXQuickReplyViewController alloc] initWithSelectionHandler:^(NSString *content) {
        [weakSelf.chatBarView insertTextAtCursor:content];
    }];
    [self.navigationController pushViewController:viewController animated:YES];
}

//group mention event
- (void)inputat {
    if (self.messageType == BMXMessage_MessageType_Group) {
        GroupCreateViewController  *vc = [[GroupCreateViewController alloc] initWithCurrentGroup:self.currentGroup];
        vc.isAt = YES;
        vc.delegate = self;
        [self.navigationController pushViewController:vc animated:YES];
    }
}

#pragma mark - GroupCreateViewControllerDelegate
- (void)atgroupmemberVCdidPopToLastVC:(NSArray<BMXRosterItem *> *)rosterArray {
    NSMutableArray *array = [NSMutableArray array];
    for (BMXRosterItem *r in rosterArray) {
        [array addObject:[MAXUtils getRosterDisplayName:r]];
    }
    NSString *string = [array componentsJoinedByString:@",@"];
    self.chatBarView.textView.text = [self.chatBarView.textView.text stringByAppendingString:string];
    self.atArray = rosterArray;
    
    self.groupAt = YES;
}

#pragma mark - lazy
- (UITableView *)tableView {
    if (!_tableView) {
        CGFloat chatBarHeight = [LHChatBarView defaultBarHeight];
        _tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, MAXIsFullScreen ? kNavBarHeight + 20 : kNavBarHeight , MAXScreenW, MAXScreenH - chatBarHeight - (MAXIsFullScreen ? kNavBarHeight + 20 : kNavBarHeight)) style:UITableViewStyleGrouped];
        _tableView.backgroundColor = [UIColor lh_colorWithHex:0xffffff];
        _tableView.delegate = self;
        _tableView.dataSource = self;
        _tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
        [_tableView addObserver:self forKeyPath:kTableViewOffset options:NSKeyValueObservingOptionNew | NSKeyValueObservingOptionOld context:nil];
        [_tableView addObserver:self forKeyPath:kTableViewFrame options:NSKeyValueObservingOptionNew | NSKeyValueObservingOptionOld context:nil];
    }
    return _tableView;
}

- (LHChatBarView *)chatBarView {
    if (!_chatBarView) {
        LHWeakSelf;
        CGFloat height = [LHChatBarView defaultBarHeight];
        _chatBarView = [[LHChatBarView alloc] initWithFrame:CGRectMake(0, MAXScreenH - height, MAXScreenW, height + kChatExtensionViewHeight)];
        _chatBarView.backgroundColor = [UIColor lh_colorWithHex:0xf8f8fa];
        _chatBarView.tableView = self.tableView;
        _chatBarView.delegate = self;
        
        _chatBarView.sendContent = ^BOOL(LHContentModel *content) {
            return [weakSelf sendMessage:content];
        };
        [_chatBarView addObserver:self forKeyPath:kChatBarFrame options:NSKeyValueObservingOptionNew | NSKeyValueObservingOptionOld context:nil];
    }
    return _chatBarView;
}

- (UIButton *)quickReplyFloatingButton {
    if (!_quickReplyFloatingButton) {
        _quickReplyFloatingButton = [UIButton buttonWithType:UIButtonTypeSystem];
        _quickReplyFloatingButton.backgroundColor = [UIColor whiteColor];
        _quickReplyFloatingButton.layer.cornerRadius = 16.0f;
        _quickReplyFloatingButton.layer.borderWidth = 0.5f;
        _quickReplyFloatingButton.layer.borderColor = [UIColor colorWithRed:196/255.0 green:218/255.0 blue:248/255.0 alpha:1].CGColor;
        _quickReplyFloatingButton.layer.shadowColor = [UIColor colorWithRed:60/255.0 green:115/255.0 blue:186/255.0 alpha:0.18f].CGColor;
        _quickReplyFloatingButton.layer.shadowOpacity = 1.0f;
        _quickReplyFloatingButton.layer.shadowRadius = 8.0f;
        _quickReplyFloatingButton.layer.shadowOffset = CGSizeMake(0, 3);
        _quickReplyFloatingButton.contentEdgeInsets = UIEdgeInsetsMake(0, 14, 0, 14);
        _quickReplyFloatingButton.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
        [_quickReplyFloatingButton setTitle:NSLocalizedString(@"quick_reply_floating_btn", nil) forState:UIControlStateNormal];
        [_quickReplyFloatingButton setTitleColor:[UIColor colorWithRed:24/255.0 green:98/255.0 blue:204/255.0 alpha:1] forState:UIControlStateNormal];
        [_quickReplyFloatingButton addTarget:self action:@selector(quickReplyFloatingButtonTapped) forControlEvents:UIControlEventTouchUpInside];
    }
    return _quickReplyFloatingButton;
}

- (NSMutableArray *)dataSource {
    if (!_dataSource) {
        _dataSource = @[].mutableCopy;
    }
    return _dataSource;
}

- (NSMutableSet<NSNumber *> *)preparingCardMessageIds {
    if (!_preparingCardMessageIds) {
        _preparingCardMessageIds = [NSMutableSet set];
    }
    return _preparingCardMessageIds;
}

- (NSMutableArray *)recallMessages {
    if (!_recallMessages) {
        _recallMessages = @[].mutableCopy;
    }
    return _recallMessages;
}

- (NSMutableArray *)messages {
    if (!_messages) {
        _messages = @[].mutableCopy;
    }
    return _messages;
}

- (NSMutableSet<NSNumber *> *)selectedForwardClientIds {
    if (!_selectedForwardClientIds) {
        _selectedForwardClientIds = [NSMutableSet set];
    }
    return _selectedForwardClientIds;
}

- (UITapGestureRecognizer *)forwardSelectTapGesture {
    if (!_forwardSelectTapGesture) {
        _forwardSelectTapGesture = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleForwardSelectTap:)];
        _forwardSelectTapGesture.cancelsTouchesInView = YES;
    }
    return _forwardSelectTapGesture;
}

- (NSCache *)rowHeight {
    if (!_rowHeight) {
        _rowHeight = [NSCache new];
    }
    return _rowHeight;
}

- (XSBrowserAnimateDelegate *)browserAnimateDelegate {
    if (!_browserAnimateDelegate) {
        _browserAnimateDelegate = [XSBrowserAnimateDelegate shareInstance];
    }
    return _browserAnimateDelegate;
}

- (void)updateMessageLoadingTitle {
    if (self.isForwardSelecting || !self.navMiddleButton) {
        return;
    }
    NSString *title = self.messageLoadingCount > 0 && self.messageLoadingTitleVisible
        ? NSLocalizedString(@"message_loading", @"消息加载中")
        : (self.normalNavTitle ?: @"");
    [self.navMiddleButton setTitle:title forState:UIControlStateNormal];
    [self reConfigNavMiddleButton];
}

- (void)setMessageLoading:(BOOL)loading {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self setMessageLoading:loading];
        });
        return;
    }
    if (loading) {
        BOOL firstLoadingRequest = self.messageLoadingCount == 0;
        self.messageLoadingCount++;
        if (firstLoadingRequest) {
            self.messageLoadingTitleVisible = NO;
            NSUInteger generation = ++self.messageLoadingGeneration;
            __weak typeof(self) weakSelf = self;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kMessageLoadingTitleDelay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                __strong typeof(weakSelf) self = weakSelf;
                if (!self || self.messageLoadingCount == 0 || self.messageLoadingGeneration != generation) {
                    return;
                }
                self.messageLoadingTitleVisible = YES;
                [self updateMessageLoadingTitle];
            });
        }
    } else if (self.messageLoadingCount > 0) {
        self.messageLoadingCount--;
        if (self.messageLoadingCount == 0) {
            self.messageLoadingGeneration++;
            self.messageLoadingTitleVisible = NO;
        }
    }
    [self updateMessageLoadingTitle];
}

- (void)setupNavWithTitle:(NSString*)title{
    self.normalNavTitle = title ?: @"";
    NSString *displayTitle = self.messageLoadingCount > 0 && self.messageLoadingTitleVisible
        ? NSLocalizedString(@"message_loading", @"消息加载中")
        : self.normalNavTitle;
    if (self.conversationId != 0 || (self.currentRoster != nil || self.currentGroup != nil)) {
        [self setNavigationBarTitle:displayTitle navLeftButtonIcon:@"blackback" navRightButtonIcon:@"chatNavMore"];
        [self.navRightButton addTarget:self action:@selector(clickMoreButton) forControlEvents:UIControlEventTouchUpInside];
    } else {
        [self setNavigationBarTitle:displayTitle navLeftButtonIcon:@"blackback"];
    }
    [self removeNavLeftButtonDefaultEvent];
    [self.navLeftButton addTarget:self action:@selector(returnButtonClick) forControlEvents:UIControlEventTouchUpInside];
}

- (void)setUpNavItem{
    NSString *title ;
    if (self.messageType == BMXMessage_MessageType_Group) {
        title = self.currentGroup.name;
    } else if (self.messageType == BMXMessage_MessageType_Single){
        if (self.currentRoster!=nil) {
            title = [MAXUtils getRosterDisplayName:self.currentRoster];
            if (!title || title.length == 0) {
                title = [NSString stringWithFormat:@"%lld", self.conversationId];
            }
        } else if (self.conversationId == 0) {
            title = NSLocalizedString(@"System_notification", @"系统通知");
        }
    } else {
        title = @"";
    }
    [self setupNavWithTitle:title];
}

- (void)dealloc {
    MAXLog(@"销毁");
    [_tableView removeObserver:self forKeyPath:kTableViewFrame];
    [_tableView removeObserver:self forKeyPath:kTableViewOffset];
    [_chatBarView removeObserver:self forKeyPath:kChatBarFrame];
    self.messageLoadingGeneration++;
    self.documentIntertactionController.delegate = nil;
    [self timerInvalue];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    BMXChatService *chatService = [[BMXClient sharedClient] chatService];
    if (chatService) {
        [chatService removeDelegate:self];
    }
    BMXRosterService *rosterService = [[BMXClient sharedClient] rosterService];
    if (rosterService) {
        [rosterService removeDelegate:self];
    }
    BMXRTCService *rtcService = [[BMXClient sharedClient] rtcService];
    if (rtcService) {
        [rtcService removeDelegate:self];
    }
    BMXGroupService *groupService = [[BMXClient sharedClient] groupService];
    if (groupService) {
        [groupService removeDelegate:self];
    }
}

- (CLLocationManager *)locationManager {
    if (_locationManager  == nil) {
        _locationManager = [[CLLocationManager alloc] init];
    }
    return _locationManager;
}

-(void)enableInputBarWithCanInput:(BOOL)canInput andMuteAll:(BOOL)muteAll{
    self.chatBarView.textView.editable = canInput;
    self.chatBarView.textView.userInteractionEnabled = canInput;
    
    self.chatBarView.textView.text = @"";
    if (!canInput) {
        if (muteAll) {
            self.chatBarView.textView.text = NSLocalizedString(@"group_mute_all", @"全员禁言中");
        }else{
            self.chatBarView.textView.text = NSLocalizedString(@"group_mute_you", @"你已被管理员禁言");
        }
        self.chatBarView.textView.textColor = [UIColor colorWithRed:153/255.0 green:153/255.0 blue:153/255.0 alpha:1/1.0];
    }else{
        self.chatBarView.textView.textColor = [UIColor blackColor];
    }
    self.chatBarView.voiceBtn.enabled = canInput;
    self.chatBarView.moreBtn.enabled = canInput;
}

-(void)disableInputBarWithMessage:(NSString *)message{
    self.chatBarView.textView.editable = NO;
    self.chatBarView.textView.userInteractionEnabled = NO;
    self.chatBarView.textView.text = message ?: @"";
    self.chatBarView.textView.textColor = [UIColor colorWithRed:153/255.0 green:153/255.0 blue:153/255.0 alpha:1/1.0];
    self.chatBarView.emoticonButton.enabled = NO;
    self.chatBarView.voiceBtn.enabled = NO;
    self.chatBarView.moreBtn.enabled = NO;
}

- (void)updateGroupNameForCell:(LHChatViewCell *)cell model:(LHMessageModel *)model {
    NSString *key = [@(model.messageObjc.fromId) stringValue];
    NSString *groupName = self.groupNickNameById[key];
    if (groupName.length > 0 && !self.hideMemberInfo) {
        model.nickName = groupName;
        [cell setMessageName:groupName];
        return;
    }
    [cell setMessageName:model.nickName ?: @""];
    __weak LHChatViewCell *weakCell = cell;
    [[[BMXClient sharedClient] rosterService] searchWithRosterId:model.messageObjc.fromId forceRefresh:NO completion:^(BMXRosterItem *item, BMXError *error) {
        if (error || !item || weakCell.messageModel != model) return;
        // Read current metadata: a group-info response may have arrived meanwhile.
        NSString *name = self.groupNickNameById[key];
        if (name.length == 0) name = [MAXUtils getRosterDisplayName:item];
        if (self.hideMemberInfo && [name isEqualToString:item.username]) {
            NSString *text = [NSString stringWithFormat:@"%@%lld", item.username, item.rosterId];
            name = [[MAXUtils MD5InBase64:text] substringToIndex:12];
        }
        model.nickName = name;
        [weakCell setMessageName:name];
    }];
}

-(void)initGroupInfoWithGroup:(BMXGroup *)group andMembers:(BMXGroupMemberList *)groupMembers{
    NSMutableDictionary* dict = [NSMutableDictionary dictionary];
    unsigned long sz = groupMembers.size;
    IMAcount* acc = [IMAcountInfoStorage loadObject];
    NSString* currentAccId = acc.usedId;
    for (int i=0; i<sz; i++) {
        BMXGroupMember* member = [groupMembers get:i];
        NSString* guidStr = [NSString stringWithFormat:@"%lld", member.getMUid];
        if([guidStr isEqualToString:currentAccId]) {
            self.isAdmin = YES;
        }
        [dict setObject:member.getMGroupNickname forKey:guidStr];
    }
    self.groupNickNameById = [NSDictionary dictionaryWithDictionary:dict];
    BOOL hide = group.hideMemberInfo;
    NSString* ownerId = [NSString stringWithFormat:@"%lld", group.ownerId];
    BOOL isOwner = [ownerId isEqualToString:currentAccId];
    if (hide && !self.isAdmin && !isOwner) {
        self.hideMemberInfo = YES;
    }else{
        self.hideMemberInfo = NO;
    }
    NSTimeInterval currentTime = [[NSDate date] timeIntervalSince1970];
    long long currentTimeSeconds = (long long)currentTime;
    long long currentTimeMilliseconds = (long long)(currentTime * 1000.0);
    BOOL canInput = self.isAdmin || isOwner || !MAXMuteExpirationIsActive(group.banExpireTime, currentTimeSeconds);
    [self enableInputBarWithCanInput:canInput andMuteAll:true];
    [[[BMXClient sharedClient] groupService] getBannedMembers:group completion:^(BMXGroupBannedMemberList *muteMemberList, BMXError *error) {
        unsigned long sz = muteMemberList.size;
        for (int i=0; i<sz; i++) {
            BMXGroupBannedMember *bannedMember = [muteMemberList get:i];
            long long uid = bannedMember.getMUid;
            NSString* guidStr = [NSString stringWithFormat:@"%lld", uid];
            if([guidStr isEqualToString:currentAccId]) {
                BOOL canInput = self.isAdmin || isOwner || !MAXMemberMuteExpirationIsActive(bannedMember.getMExpired, currentTimeMilliseconds);
                [self enableInputBarWithCanInput:canInput andMuteAll:false];
            }
        }
    }];
    // Group metadata must not rebind every message and restart avatar loading.
    for (LHChatViewCell *cell in self.tableView.visibleCells) {
        if (![cell isKindOfClass:LHChatViewCell.class] || !cell.messageModel.isChatGroup) continue;
        cell.hideMemberInfo = self.hideMemberInfo;
        [self updateGroupNameForCell:cell model:cell.messageModel];
        if (cell.messageModel.isSender) [cell setAvaratImage:self.selfImage];
    }
}

-(void)initHideMemberInfo
{
    if (self.messageType == BMXMessage_MessageType_Group) {
        [[[BMXClient sharedClient] groupService] fetchGroupByIdWithGroupId:self.currentGroup.groupId forceRefresh:YES completion:^(BMXGroup *group, BMXError *error) {
            if(error){
                [[[BMXClient sharedClient] groupService] fetchGroupByIdWithGroupId:self.currentGroup.groupId forceRefresh:NO completion:^(BMXGroup *group, BMXError *error) {
                    [[[BMXClient sharedClient] groupService] getAdmins:group forceRefresh:NO completion:^(BMXGroupMemberList *groupMembers, BMXError *error) {
                        if(error){
                            return;
                        }
                        [self initGroupInfoWithGroup:group andMembers:groupMembers];
                    }];
                }];
                return;
            }
            [[[BMXClient sharedClient] groupService] getAdmins:group forceRefresh:YES completion:^(BMXGroupMemberList *groupMembers, BMXError *error) {
                if(error){
                    return;
                }
                [self initGroupInfoWithGroup:group andMembers:groupMembers];
            }];
        }];
    }
}

#pragma mark - Delegate BMXGroupServiceProtocol

- (void)groupMembersMutedGroup:(BMXGroup *)group members:(NSArray<NSNumber *> *)members duration:(NSInteger)duration {
    if (self.messageType != BMXMessage_MessageType_Group || group.groupId != self.currentGroup.groupId) return;
    IMAcount *account = [IMAcountInfoStorage loadObject];
    NSNumber *currentUserId = @([account.usedId longLongValue]);
    if ([members containsObject:currentUserId]) {
        [self enableInputBarWithCanInput:NO andMuteAll:NO];
    }
}

- (void)groupMembersUnMutedGroup:(BMXGroup *)group Unmuted:(NSArray<NSNumber *> *)members {
    if (self.messageType != BMXMessage_MessageType_Group || group.groupId != self.currentGroup.groupId) return;
    IMAcount *account = [IMAcountInfoStorage loadObject];
    NSNumber *currentUserId = @([account.usedId longLongValue]);
    if ([members containsObject:currentUserId]) {
        [self initHideMemberInfo];
    }
}

- (void)groupInfoDidUpdate:(BMXGroup *)group
            updateInfoType:(BMXGroup_UpdateInfoType)type{
    if (self.messageType == BMXMessage_MessageType_Group && group.groupId == self.currentGroup.groupId) {
        [self initHideMemberInfo];
    }
}

- (void)groupPinnedMessagesUpdated:(long long)groupId content:(NSString *)content {
    if (self.messageType != BMXMessage_MessageType_Group || groupId != self.currentGroup.groupId) return;
    // Treat GroupNotice as an invalidation signal and always fetch the authoritative full list.
    [self refreshPinnedMessages];
}

- (void)friendDidRecivedAppliedSponsorId:(long long)sponsorId recipientId:(long long)recipientId message:(NSString *)message {
    [self updateCaptionBar];
}

@end
