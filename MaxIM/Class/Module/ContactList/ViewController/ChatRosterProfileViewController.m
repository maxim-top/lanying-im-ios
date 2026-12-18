//  ----------------------------------------------------------------------
//   File    :  ChatRosterProfileViewController.m
//   Author  : HYT yutong@bmxlabs.com
//   Purpose :
//   Created : 2019/1/3 by HYT yutong@bmxlabs.com
//
//  ----------------------------------------------------------------------
//
//                    Copyright (C) 2018-2019   MaxIM.Top
//
// You may obtain a copy of the licence at http://www.maxim.top/LICENCE-MAXIM.md
//
//  ----------------------------------------------------------------------
    

#import "ChatRosterProfileViewController.h"
#import "TitleSwitchTableViewCell.h"
#import "UIView+BMXframe.h"

#import <floo-ios/floo_proxy.h>
#import "UIViewController+CustomNavigationBar.h"
#import "LHChatVC.h"
#import "CallViewController.h"
#import "IMAcount.h"
#import "IMAcountInfoStorage.h"
#import "SupportsStorage.h"
#import "CopyableLabel.h"
#import "MAXUtils.h"

static const float FOOTER_BUTTON_HEIGHT = 50.0f;
static const float FOOTER_BUTTON_PADDING = 10.0f;

@interface ChatRosterProfileViewController ()<UITableViewDelegate, UITableViewDataSource, TitleSwitchTableViewCellDelegate>

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIView *footerView;
@property (nonatomic, strong) UIView *headerView;
@property (nonatomic, strong) UIButton *beginChatButton;
@property (nonatomic, strong) UIImageView *avatarImageView;
@property (nonatomic, strong) CopyableLabel *nameLabel;
@property (nonatomic, strong) UILabel *supportSourceLabel;
@property (nonatomic, strong) UILabel *userIDLabelCap;
@property (nonatomic, strong) CopyableLabel *userIDLabel;
@property (nonatomic, strong) NSArray *cellDataArray;
@property (nonatomic, strong) BMXRosterItem *currentRoster;
@property (nonatomic, strong) IMAcount *account;
@property (nonatomic, strong) UIButton *startChatButton;
@property (nonatomic, strong) UIButton *videoCallButton;
@property (nonatomic, strong) UIButton *voiceCallButton;
@property (nonatomic, assign) BOOL isInBlacklist;
@property (nonatomic, assign) BOOL conversationPinned;
@property (nonatomic, assign) BOOL pinStateLoaded;
@property (nonatomic, assign) BOOL pinRequestInFlight;

@end

@implementation ChatRosterProfileViewController

- (BOOL)shouldShowContactActionButtons {
    return self.currentRoster.relation == BMXRosterItem_RosterRelation_Friend;
}

- (instancetype)initWithRoster:(BMXRosterItem *)roster {
    if (self = [super init]) {
        self.currentRoster  = roster;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    [self setUpNavItem];
    [self tableView];
    
    self.avatarImageView.image = [UIImage imageNamed:@"profileavatar"];
    if ([self.currentRoster.avatarThumbnailPath length]) {
        UIImage *image = [UIImage imageWithContentsOfFile:self.currentRoster.avatarThumbnailPath];
        self.avatarImageView.image = image ? image : [UIImage imageNamed:@"profileavatar"];
    }
    
    if ([self.currentRoster.username length]) {
        self.nameLabel.text = [MAXUtils getRosterDisplayName:self.currentRoster];
        [self.nameLabel sizeToFit];
    }
    self.supportSourceLabel.text = [self supportSourceText];
    self.supportSourceLabel.hidden = self.supportSourceLabel.text.length == 0;
    
    self.userIDLabel.text = [NSString stringWithFormat:@"%lld", self.currentRoster.rosterId];
    [self.userIDLabelCap sizeToFit];
    [self.userIDLabel sizeToFit];
    
    self.cellDataArray = [self getSettingConfigDataArray];
    [self.tableView reloadData];
    
    [self getRosterInfo:NO];
    [self getBlacklistInfo];
    [self loadConversationPinState];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [self getRosterInfo:YES];
    });
    self.account = [IMAcountInfoStorage loadObject];
}

- (void)setalias:(NSString *)name {
    [[[BMXClient sharedClient] rosterService] setItemAlias:self.currentRoster alias:name completion:^(BMXError *error) {
        if (!error) {
            [HQCustomToast showDialog:NSLocalizedString(@"Set_successfully", @"设置成功")];
            BMXRosterItem * item = [[BMXRosterItem alloc] init];
            BMXErrorCode error = [[[BMXClient sharedClient] rosterService] searchWithRosterId:self.currentRoster.rosterId forceRefresh:YES item:item];
            if (!error) {
                self.currentRoster = item;
                [self.tableView reloadData];
            }
        }
    }];
}

- (void)setExtension:(NSString *)ext {
    [[[BMXClient sharedClient] rosterService] setItemExtension:self.currentRoster extension:ext completion:^(BMXError *error) {
        [[[BMXClient sharedClient] rosterService] searchWithRosterId:self.currentRoster.rosterId forceRefresh:YES completion:^(BMXRosterItem *roster, BMXError *error) {
            if (!error) {
                self.currentRoster = roster;
                [self.tableView reloadData];
            }
        }];
    }];
}

- (void)getRosterInfo:(BOOL)forceUpdate {
    [[[BMXClient sharedClient] rosterService] searchWithRosterId:self.currentRoster.rosterId forceRefresh:forceUpdate completion:^(BMXRosterItem *item, BMXError *error) {
        if (!error) {
            self.currentRoster = item;
            [self setupFooterView];
            [self.tableView reloadData];
        }
    }];
}

- (NSArray *)getSettingConfigDataArray {
    NSDictionary *configDic = [NSDictionary dictionaryWithDictionary:[self readLocalFileWithName:@"chatdetailproiledetail"]];
    NSMutableArray *dataArray = [NSMutableArray array];
    for (NSDictionary *dic in configDic[@"cells"]) {
        [dataArray addObject:dic];
    }
    [dataArray addObject:@{
        @"type": NSLocalizedString(@"Pin_conversation", @"置顶会话"),
        @"control": @"1"
    }];
    [dataArray addObject:@{
        @"type": NSLocalizedString(@"Add_to_blacklist", @"加入黑名单"),
        @"control": @"1"
    }];
    return dataArray;
}

- (void)loadConversationPinState {
    self.pinStateLoaded = NO;
    __weak typeof(self) weakSelf = self;
    [[[BMXClient sharedClient] chatService] getPinnedConversationListWithCompletion:^(ListOfLongLong *res, BMXError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || (error && error.errorCode != BMXErrorCode_NoError)) {
            return;
        }
        BOOL pinned = NO;
        for (int i = 0; i < res.size; i++) {
            long long *conversationId = [res get:i];
            if (conversationId && *conversationId == strongSelf.currentRoster.rosterId) {
                pinned = YES;
                break;
            }
        }
        strongSelf.conversationPinned = pinned;
        strongSelf.pinStateLoaded = YES;
        [strongSelf.tableView reloadData];
    }];
}

- (void)setConversationPinned:(BOOL)pinned switcher:(UISwitch *)switcher {
    if (self.pinRequestInFlight) {
        [switcher setOn:self.conversationPinned animated:YES];
        return;
    }
    self.pinRequestInFlight = YES;
    switcher.enabled = NO;
    __weak typeof(self) weakSelf = self;
    void (^completion)(BMXError *) = ^(BMXError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) {
            return;
        }
        strongSelf.pinRequestInFlight = NO;
        if (error && error.errorCode != BMXErrorCode_NoError) {
            NSString *messageKey = pinned ? @"conversation_pin_failed" : @"conversation_unpin_failed";
            [HQCustomToast showDialog:NSLocalizedString(messageKey, @"会话置顶操作失败") time:1.0f];
            [strongSelf.tableView reloadData];
            return;
        }
        strongSelf.conversationPinned = pinned;
        [strongSelf.tableView reloadData];
    };

    BMXChatService *chatService = [[BMXClient sharedClient] chatService];
    if (pinned) {
        [chatService pinConversationWithConversationId:self.currentRoster.rosterId completion:completion];
    } else {
        [chatService unpinConversationWithConversationId:self.currentRoster.rosterId completion:completion];
    }
}

- (void)getBlacklistInfo {
    [[[BMXClient sharedClient] rosterService] getBlockList:NO completion:^(ListOfLongLong *blockList, BMXError *error) {
        if (error) {
            return;
        }
        BOOL inBlacklist = NO;
        unsigned long size = blockList.size;
        for (int i = 0; i < size; i++) {
            long long rosterId = *[blockList get:i];
            if (rosterId == self.currentRoster.rosterId) {
                inBlacklist = YES;
                break;
            }
        }
        self.isInBlacklist = inBlacklist;
        [self setupFooterView];
        [self.tableView reloadData];
    }];
}

- (NSDictionary *)readLocalFileWithName:(NSString *)name {
    NSString *path = [[NSBundle mainBundle] pathForResource:name ofType:@"json"];
    NSData *data = [[NSData alloc] initWithContentsOfFile:path];
    return [NSJSONSerialization JSONObjectWithData:data options:kNilOptions error:nil];
}

- (NSString *)supportSourceText {
    NSString *source = [self supportSourceValue];
    if (!source.length) {
        return @"";
    }
    return [NSString stringWithFormat:@"🛡️ %@", [self displayTextForSupportSource:source]];
}

- (NSString *)supportSourceValue {
    NSArray *supports = [SupportsStorage loadObject];
    if (![supports isKindOfClass:[NSArray class]]) {
        return @"";
    }
    for (NSDictionary *support in supports) {
        if (![support isKindOfClass:[NSDictionary class]]) {
            continue;
        }
        long long userId = [[NSString stringWithFormat:@"%@", support[@"user_id"]] longLongValue];
        if (userId == self.currentRoster.rosterId) {
            NSString *source = [NSString stringWithFormat:@"%@", support[@"source"]];
            return source.length ? source : @"";
        }
    }
    return @"";
}

- (NSString *)displayTextForSupportSource:(NSString *)source {
    if ([source isEqualToString:@"official"]) {
        return NSLocalizedString(@"support_source_official", @"官方客服");
    }
    if ([source isEqualToString:@"chatbot"]) {
        return NSLocalizedString(@"support_source_chatbot", @"智能消息");
    }
    if ([source isEqualToString:@"clawchat"]) {
        return NSLocalizedString(@"support_source_clawchat", @"龙虾会话");
    }
    return source;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *dic = self.cellDataArray[indexPath.row];
    TitleSwitchTableViewCell *cell = [TitleSwitchTableViewCell cellWithTableView:tableView];
    cell.delegate = self;
    cell.titleLabel.text = dic[@"type"];
    [cell.mswitch setHidden:YES];
    cell.mswitch.enabled = YES;
//    if ([dic[@"type"] isEqualToString:@"ID"]) {
//        cell.contentLabel.text = [NSString stringWithFormat:@"%lld", self.currentRoster.rosterId];
//    } else
    if ([dic[@"type"] isEqualToString:NSLocalizedString(@"Common_info", @"公有信息")]) {
        cell.contentLabel.text = [NSString stringWithFormat:@"%@", self.currentRoster.publicInfo];
        cell.accessoryType = UITableViewCellAccessoryNone;
    } else if ([dic[@"type"] isEqualToString:NSLocalizedString(@"Username", @"用户名")]) {
        cell.contentLabel.text = [NSString stringWithFormat:@"%@", self.currentRoster.username];
    } else if ([dic[@"type"] isEqualToString:NSLocalizedString(@"Set_extension_info", @"设置扩展信息")]) {
        cell.contentLabel.text = [NSString stringWithFormat:@"%@", self.currentRoster.ext];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator; //显示最右边的箭头
    }  else  if ([dic[@"type"] isEqualToString:NSLocalizedString(@"Set_alias", @"设置别名")]) {
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator; //显示最右边的箭头
        cell.contentLabel.text = [NSString stringWithFormat:@"%@", self.currentRoster.alias];

    }  else if ([dic[@"type"] isEqualToString:NSLocalizedString(@"Do-Not-Disturb", @"消息免打扰")]) {
        cell.contentLabel.text = @"";
        if ([dic[@"control"] isEqualToString:@"0"]) {
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            [cell.mswitch setHidden:YES];
        } else {
            [cell.mswitch setHidden:NO];
            cell.accessoryType = UITableViewCellAccessoryNone;
        }
        [cell.mswitch setOn:self.currentRoster.isMuteNotification];
    } else if ([dic[@"type"] isEqualToString:NSLocalizedString(@"Add_to_blacklist", @"加入黑名单")]) {
        cell.contentLabel.text = @"";
        [cell.mswitch setHidden:NO];
        cell.accessoryType = UITableViewCellAccessoryNone;
        [cell.mswitch setOn:self.isInBlacklist];
    } else if ([dic[@"type"] isEqualToString:NSLocalizedString(@"Pin_conversation", @"置顶会话")]) {
        cell.contentLabel.text = @"";
        [cell.mswitch setHidden:NO];
        cell.accessoryType = UITableViewCellAccessoryNone;
        [cell.mswitch setOn:self.conversationPinned];
        cell.mswitch.enabled = self.pinStateLoaded && !self.pinRequestInFlight;
    }
    return cell;
}

- (void)cellDidchangeSwitchStatus:(UISwitch *)mswtich cell:(TitleSwitchTableViewCell *)cell {
    NSIndexPath *indexPath = [self.tableView indexPathForCell:cell];
    NSDictionary *dic = self.cellDataArray[indexPath.row];
    NSString *str = dic[@"type"];
    BOOL state = mswtich.on ? YES : NO;
    if ([str isEqualToString:NSLocalizedString(@"Do-Not-Disturb", @"消息免打扰")]) {
        [[[BMXClient sharedClient] rosterService] setItemMuteNotification:self.currentRoster status:state completion:^(BMXError *error) {
            if (!error) {
                MAXLog(@"设置成功");
                [HQCustomToast showDialog:NSLocalizedString(@"Set_successfully", @"设置成功")];
            } else {
                MAXLog(@"设置失败");
            }
        }];
    } else if ([str isEqualToString:NSLocalizedString(@"Pin_conversation", @"置顶会话")]) {
        [self setConversationPinned:state switcher:mswtich];
    } else if ([str isEqualToString:NSLocalizedString(@"Add_to_blacklist", @"加入黑名单")]) {
        void (^completion)(BMXError *) = ^(BMXError *error) {
            if (!error) {
                self.isInBlacklist = state;
                [HQCustomToast showDialog:NSLocalizedString(@"Set_successfully", @"设置成功")];
                [self.navigationController popViewControllerAnimated:YES];
            } else {
                [mswtich setOn:!state animated:YES];
                MAXLog(@"设置失败");
            }
        };
        if (state) {
            [[[BMXClient sharedClient] rosterService] blockWithRosterId:self.currentRoster.rosterId completion:completion];
        } else {
            [[[BMXClient sharedClient] rosterService] unblockWithRosterId:self.currentRoster.rosterId completion:completion];
        }
    }
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.cellDataArray.count > 0 ? self.cellDataArray.count : 0;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 60.f;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 1;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *dic = self.cellDataArray[indexPath.row];
    if ([dic[@"type"] isEqualToString:NSLocalizedString(@"Set_alias", @"设置别名")]) {
        UIAlertController* alert = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"Set_alias", @"设置别名")
                                                                       message:@""
                                                                preferredStyle:UIAlertControllerStyleAlert];
        
        UIAlertAction* okAction = [UIAlertAction actionWithTitle:NSLocalizedString(@"Confirm", @"确定") style:UIAlertActionStyleDefault
                                                         handler:^(UIAlertAction * action) {
                                                             //响应事件
                                                             //得到文本信息
                                                             for(UITextField *text in alert.textFields){
                                                                 MAXLog(@"text = %@", text.text);
                                                                 [self setalias:text.text];
                                                                 
                                                             }
                                                         }];
        UIAlertAction* cancelAction = [UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel", @"取消") style:UIAlertActionStyleCancel
                                                             handler:^(UIAlertAction * action) {
                                                                 //响应事件
                                                                 MAXLog(@"action = %@", alert.textFields);
                                                             }];
        [alert addTextFieldWithConfigurationHandler:^(UITextField *textField) {
            textField.placeholder = NSLocalizedString(@"enter_nickname", @"请输入昵称");
        }];
        
        [alert addAction:okAction];
        [alert addAction:cancelAction];
        [self presentViewController:alert animated:YES completion:nil];
    } else if ([dic[@"type"] isEqualToString:NSLocalizedString(@"Set_extension_info", @"设置扩展信息")]) {
        NSString *message = [NSString stringWithFormat:@"%@\n\n\n\n\n",NSLocalizedString(@"ext_info_message", @"好友的扩展信息，可用于实现打标签之类的功能")];
        UIAlertController* alert = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"Set_extension_info", @"设置扩展信息")
                                                                       message:message
                                                                preferredStyle:UIAlertControllerStyleAlert];
        
        UIAlertAction* okAction = [UIAlertAction actionWithTitle:NSLocalizedString(@"Confirm", @"确定") style:UIAlertActionStyleDefault
            handler:^(UIAlertAction * action) {
                [self setExtension:((UITextView *)alert.view.subviews[1]).text];
            }];
        UIAlertAction* cancelAction = [UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel", @"取消") style:UIAlertActionStyleCancel
                                                             handler:^(UIAlertAction * action) {
                                                                 //响应事件
                                                                 MAXLog(@"action = %@", alert.textFields);
                                                             }];
        [alert addTextFieldWithConfigurationHandler:^(UITextField *textField) {
            textField.placeholder = NSLocalizedString(@"Input_extension_info", @"请输入扩展信息");
        }];
        alert.textFields.firstObject.borderStyle = UITextBorderStyleNone;
        
        UITextView *textView = [[UITextView alloc] initWithFrame:CGRectZero];
        textView.translatesAutoresizingMaskIntoConstraints = NO;
        textView.layer.borderWidth = 1.0;
        textView.layer.borderColor = [UIColor lh_colorWithHexString:@"DDDDDD"].CGColor;
        textView.font = [UIFont systemFontOfSize:15];
        
        NSLayoutConstraint *leadConstraint = [NSLayoutConstraint constraintWithItem:alert.view attribute:NSLayoutAttributeLeading relatedBy:NSLayoutRelationEqual toItem:textView attribute:NSLayoutAttributeLeading multiplier:1.0 constant:-14.0];
        NSLayoutConstraint *trailConstraint = [NSLayoutConstraint constraintWithItem:alert.view attribute:NSLayoutAttributeTrailing relatedBy:NSLayoutRelationEqual toItem:textView attribute:NSLayoutAttributeTrailing multiplier:1.0 constant:14.0];
        NSLayoutConstraint *topConstraint = [NSLayoutConstraint constraintWithItem:alert.view attribute:NSLayoutAttributeTop relatedBy:NSLayoutRelationEqual toItem:textView attribute:NSLayoutAttributeTop multiplier:1.0 constant:-95.0];
        NSLayoutConstraint *bottomConstraint = [NSLayoutConstraint constraintWithItem:alert.view attribute:NSLayoutAttributeBottom relatedBy:NSLayoutRelationEqual toItem:textView attribute:NSLayoutAttributeBottom multiplier:1.0 constant:55.0];
        [alert.view addSubview:textView];
        textView.text = self.currentRoster.ext;
        
        [NSLayoutConstraint activateConstraints:@[leadConstraint, trailConstraint, topConstraint, bottomConstraint]];

        [alert addAction:okAction];
        [alert addAction:cancelAction];
        [self presentViewController:alert animated:YES completion:nil];
    }
}

- (void)videoCall {
    CallViewController *videoCallViewController =
        [[CallViewController alloc] initForRoom:[self.account.usedId longLongValue]
                                                 callId:0
                                                   myId:[self.account.usedId longLongValue]
                                                 peerId:self.currentRoster.rosterId
                                              messageId:0
                                                    pin:@""
                                               isCaller:YES
                                               hasVideo:YES
                                          currentRoster:_currentRoster];
    videoCallViewController.modalTransitionStyle =  UIModalTransitionStyleCrossDissolve;
    videoCallViewController.modalPresentationStyle = UIModalPresentationFullScreen;
    [self presentViewController:videoCallViewController
                       animated:NO
                     completion:nil];
}

- (void)voiceCall {
    CallViewController *videoCallViewController =
        [[CallViewController alloc] initForRoom:[self.account.usedId longLongValue]
                                                 callId:0
                                                   myId:[self.account.usedId longLongValue]
                                                 peerId:self.currentRoster.rosterId
                                              messageId:0
                                                    pin:@""
                                               isCaller:YES
                                               hasVideo:NO
                                          currentRoster:_currentRoster];
    videoCallViewController.modalTransitionStyle =  UIModalTransitionStyleCrossDissolve;
    videoCallViewController.modalPresentationStyle = UIModalPresentationFullScreen;
    [self presentViewController:videoCallViewController
                       animated:NO
                     completion:nil];
}

- (UITableView *)tableView {
    if (!_tableView) {
        _tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, NavHeight, MAXScreenW, MAXScreenH - NavHeight - TabBarHeight) style:UITableViewStylePlain];
        _tableView.delegate = self;
        _tableView.dataSource = self;
        
        [self setupHeaderView];
        _tableView.tableHeaderView = self.headerView;
        _tableView.tableHeaderView.bmx_height = 120.f;
        [self setupFooterView];
        _tableView.tableFooterView = self.footerView;

        [self.view addSubview:_tableView];
    }
    return _tableView;
}

- (void)setUpNavItem{
    if (self.currentRoster.relation == BMXRosterItem_RosterRelation_Stranger || self.currentRoster.relation == BMXRosterItem_RosterRelation_Deleted) {
        [self setNavigationBarTitle:[MAXUtils getRosterDisplayName:self.currentRoster] navLeftButtonIcon:@"blackback" navRightButtonIcon:@"contact_add"];
        [self.navRightButton addTarget:self action:@selector(onAddContact) forControlEvents:UIControlEventTouchUpInside];
    }else{
        [self setNavigationBarTitle:[MAXUtils getRosterDisplayName:self.currentRoster] navLeftButtonIcon:@"blackback"];
    }
}

-(void)onAddContact {
    BMXRosterItem *roster = self.currentRoster;
    [MAXUtils addContact:self andRosterItem:roster];
}

- (NSArray *)cellDataArray {
    if (!_cellDataArray) {
        _cellDataArray = [NSArray array];
    }
    return _cellDataArray;
}

- (void)setupHeaderView {
    self.headerView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, MAXScreenW, 120.f)];
    self.headerView.backgroundColor = [UIColor whiteColor];
    
    [self avatarImageView];
    [self nameLabel];
    [self supportSourceLabel];
    [self userIDLabelCap];
    [self userIDLabel];
}

- (void)setupFooterView {
    if ([self shouldShowContactActionButtons]) {
        self.footerView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, MAXScreenW, 120.f)];
        self.footerView.backgroundColor = [UIColor lh_colorWithHex:0xf8f8f8];
        self.startChatButton = nil;
        self.videoCallButton = nil;
        self.voiceCallButton = nil;
        [self startChatButton];
        [self videoCallButton];
        [self voiceCallButton];
        int numFooterButtons = 3;
        self.footerView.bmx_height = FOOTER_BUTTON_HEIGHT*numFooterButtons + FOOTER_BUTTON_PADDING*(numFooterButtons+1);
    } else {
        self.footerView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, MAXScreenW, 0.01f)];
        self.footerView.backgroundColor = [UIColor clearColor];
        self.startChatButton = nil;
        self.videoCallButton = nil;
        self.voiceCallButton = nil;
    }
    if (_tableView) {
        _tableView.tableFooterView = self.footerView;
    }
}

- (void)startChat{
    LHChatVC *chatVC = [[LHChatVC alloc] initWithRoster:self.currentRoster messageType:BMXMessage_MessageType_Single];
    [chatVC setHidesBottomBarWhenPushed:YES];
    [self.navigationController pushViewController:chatVC animated:YES];
}

- (UIButton *)startChatButton {
    if (!_startChatButton) {
        _startChatButton = [UIButton buttonWithType:UIButtonTypeCustom];
        [_startChatButton addTarget:self action:@selector(startChat) forControlEvents:UIControlEventTouchUpInside];
        [self.footerView addSubview:_startChatButton];
        [_startChatButton setTitle:NSLocalizedString(@"start_chat", @"开始聊天") forState:UIControlStateNormal];
        [_startChatButton setTitleColor:[UIColor blackColor] forState:UIControlStateNormal];
        [_startChatButton setBackgroundColor:[UIColor whiteColor]];
        _startChatButton.titleLabel.font =  [UIFont fontWithName:@"PingFangSC-Regular" size:17];
        _startChatButton.bmx_size = CGSizeMake(MAXScreenW, self.currentRoster.relation == BMXRosterItem_RosterRelation_Friend ? FOOTER_BUTTON_HEIGHT: 1);
        _startChatButton.bmx_centerX = MAXScreenW / 2.0;
        _startChatButton.bmx_centerY = self.currentRoster.relation == BMXRosterItem_RosterRelation_Friend ? FOOTER_BUTTON_HEIGHT / 2.0 + FOOTER_BUTTON_PADDING : FOOTER_BUTTON_HEIGHT / 2.0 * -1;
    }
    return _startChatButton;
}

- (UIButton *)videoCallButton {
    if (!_videoCallButton) {
        _videoCallButton = [UIButton buttonWithType:UIButtonTypeCustom];
        [_videoCallButton addTarget:self action:@selector(videoCall) forControlEvents:UIControlEventTouchUpInside];
        [self.footerView addSubview:_videoCallButton];
        [_videoCallButton setTitle:NSLocalizedString(@"Video_call", @"视频通话") forState:UIControlStateNormal];
        [_videoCallButton setTitleColor:[UIColor blackColor] forState:UIControlStateNormal];
        [_videoCallButton setBackgroundColor:[UIColor whiteColor]];
        _videoCallButton.titleLabel.font =  [UIFont fontWithName:@"PingFangSC-Regular" size:17];
        _videoCallButton.bmx_size = CGSizeMake(MAXScreenW, FOOTER_BUTTON_HEIGHT);
        _videoCallButton.bmx_centerX = MAXScreenW / 2.0;
        _videoCallButton.bmx_centerY = _startChatButton.bmx_centerY + FOOTER_BUTTON_HEIGHT + FOOTER_BUTTON_PADDING;
    }
    return _videoCallButton;
}

- (UIButton *)voiceCallButton {
    if (!_voiceCallButton) {
        _voiceCallButton = [UIButton buttonWithType:UIButtonTypeCustom];
        [_voiceCallButton addTarget:self action:@selector(voiceCall) forControlEvents:UIControlEventTouchUpInside];
        [self.footerView addSubview:_voiceCallButton];
        [_voiceCallButton setTitle:NSLocalizedString(@"Voice_call", @"语音通话") forState:UIControlStateNormal];
        [_voiceCallButton setTitleColor:[UIColor blackColor] forState:UIControlStateNormal];
        [_voiceCallButton setBackgroundColor:[UIColor whiteColor]];
        _voiceCallButton.titleLabel.font =  [UIFont fontWithName:@"PingFangSC-Regular" size:17];
        _voiceCallButton.bmx_size = CGSizeMake(MAXScreenW, FOOTER_BUTTON_HEIGHT);
        _voiceCallButton.bmx_centerX = MAXScreenW / 2.0;
        _voiceCallButton.bmx_centerY = _videoCallButton.bmx_centerY + FOOTER_BUTTON_HEIGHT + FOOTER_BUTTON_PADDING;
    }
    return _voiceCallButton;
}

#pragma mark - lazy load

- (UIImageView *)avatarImageView {
    if (!_avatarImageView) {
        
        _avatarImageView = [[UIImageView alloc] init];
        [self.headerView addSubview:_avatarImageView];
        
        CGFloat avatarImageViewLeft = 15;
        CGSize avatarImageViewSize = CGSizeMake(71, 71);
        _avatarImageView.bmx_size = avatarImageViewSize;
        _avatarImageView.bmx_centerY = self.headerView.bmx_centerY;
        _avatarImageView.bmx_left = avatarImageViewLeft;
        
    }
    return _avatarImageView;
}

- (CopyableLabel *)nameLabel {
    if (!_nameLabel) {
        _nameLabel = [[CopyableLabel alloc] init];
        [self.headerView addSubview:_nameLabel];
        _nameLabel.text = @"Nick";
        _nameLabel.font = [UIFont fontWithName:@"PingFangSC-Semibold" size:20];
        _nameLabel.textColor = [UIColor blackColor];
        _nameLabel.textAlignment = NSTextAlignmentLeft;
        
        CGFloat nameLabelRight = 15;

        _nameLabel.bmx_left = self.avatarImageView.bmx_right + nameLabelRight;
        _nameLabel.size = CGSizeMake(MAXScreenW - nameLabelRight * 2 - _nameLabel.bmx_left, 20);
        _nameLabel.bmx_top = self.avatarImageView.bmx_top - 3;
    }
    return _nameLabel;
}

- (UILabel *)supportSourceLabel {
    if (!_supportSourceLabel) {
        _supportSourceLabel = [[UILabel alloc] init];
        [self.headerView addSubview:_supportSourceLabel];
        _supportSourceLabel.font = [UIFont systemFontOfSize:16];
        _supportSourceLabel.textColor = [UIColor blackColor];
        _supportSourceLabel.textAlignment = NSTextAlignmentLeft;
        _supportSourceLabel.numberOfLines = 1;
        
        CGFloat nameLabelRight = 15;
        _supportSourceLabel.bmx_left = self.avatarImageView.bmx_right + nameLabelRight;
        _supportSourceLabel.size = CGSizeMake(MAXScreenW - nameLabelRight * 2 - _supportSourceLabel.bmx_left, 20);
        _supportSourceLabel.bmx_top = self.userIDLabelCap.bmx_bottom + 3;
    }
    return _supportSourceLabel;
}

- (UILabel *)userIDLabelCap {
    if (!_userIDLabelCap) {
        _userIDLabelCap = [[UILabel alloc] init];
        [self.headerView addSubview:_userIDLabelCap];
        _userIDLabelCap.text = @"ID:";
        _userIDLabelCap.font = [UIFont systemFontOfSize:16];
        _userIDLabelCap.textColor = [UIColor blackColor];
        _userIDLabelCap.textAlignment = NSTextAlignmentLeft;
        [_userIDLabelCap sizeToFit];
        
        CGFloat nameLabelRight = 15;
        _userIDLabelCap.size = CGSizeMake(25, 20);
        _userIDLabelCap.bmx_top = self.nameLabel.bmx_bottom + 9;
        _userIDLabelCap.bmx_left = self.avatarImageView.bmx_right + nameLabelRight;
    }
    return _userIDLabelCap;
}

- (CopyableLabel *)userIDLabel {
    if (!_userIDLabel) {
        _userIDLabel = [[CopyableLabel alloc] init];
        [self.headerView addSubview:_userIDLabel];
        _userIDLabel.text = @"Nick";
        _userIDLabel.font = [UIFont systemFontOfSize:16];
        _userIDLabel.textColor = [UIColor blackColor];
        _userIDLabel.textAlignment = NSTextAlignmentLeft;
        [_userIDLabel sizeToFit];
        
        _userIDLabel.size = CGSizeMake(50, 20);
        _userIDLabel.bmx_top = self.userIDLabelCap.bmx_top;
        _userIDLabel.bmx_left = self.userIDLabelCap.bmx_right + 1;
    }
    return _userIDLabel;
}




@end
