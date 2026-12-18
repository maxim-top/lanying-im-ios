
//
//  MAXTabBarController.m
//  MaxIMDemo
//
//  Created by hyt on 2018/11/8.
//  Copyright © 2018年 hyt. All rights reserved.
//

#import "MAXTabBarController.h"
#import "AppDelegate.h"

#import <floo-ios/floo_proxy.h>

#define TabVC    @"vc"
#define TabTitle @"title"
#define TabImage @"image"
#define TabSelectedImage @""
#define TabBarCount 3

#import "IMAcount.h"
#import "IMAcountInfoStorage.h"
#import "MainViewController.h"

#import "SettingViewController.h"
#import "ContactListViewController.h"
#import "AppIDManager.h"
#import "MAXAvatarManager.h"


typedef enum : NSUInteger {
    MAXRecentContactType,
    MAXContactListType,
    MAXSettingType,
} MAXTabBarType;


@interface MAXTabBarController ()<BMXChatServiceProtocol, BMXRTCServiceProtocol, BMXRosterServiceProtocol, BMXUserServiceProtocol, BMXGroupServiceProtocol>

// Captured on the main thread; logging may run on SDK/background queues.
@property (atomic, weak) AppDelegate *accountSwitchTraceDelegate;
@property (nonatomic, strong) UITabBarItem *item;
@property (nonatomic, strong) NSDictionary *tabbarInfoDic;

@property (nonatomic,assign) BOOL isLoadedProfileSetting;
@property (nonatomic,assign) BOOL isLoadedContact;

@property (nonatomic, strong) UIView *line;
@property (nonatomic, strong) UIView *bgView;
@property (nonatomic, assign) NSInteger lastSelectedIndex; // 上一次点击的索引
@property (nonatomic, strong) NSDate *lastClickDate;     // 上一次点击的时间
//@property (nonatomic, strong) NSArray *tabbarArray;

@end

@implementation MAXTabBarController

- (void)p_traceAccountSwitch:(NSString *)stage {
    AppDelegate *appDelegate = self.accountSwitchTraceDelegate;
    [appDelegate logAccountSwitchStage:[NSString stringWithFormat:@"%@ page=%@:%p", stage, NSStringFromClass(self.class), self]];
}

+ (instancetype)instance {
    AppDelegate *appDelegate = (AppDelegate *)[UIApplication sharedApplication].delegate;
    UIViewController *vc = appDelegate.window.rootViewController;
    if ([vc isKindOfClass:[MAXTabBarController class]]) {
        return (MAXTabBarController *)vc;
    }else{
        return nil;
    }
}


- (void)viewDidLoad {
    [super viewDidLoad];
    self.accountSwitchTraceDelegate = (AppDelegate *)UIApplication.sharedApplication.delegate;
    [self p_traceAccountSwitch:@"tab.viewDidLoad.begin"];
    [self configtabBarItem];
    self.bgView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, MAXScreenW, MAXScreenH)];
    self.bgView.backgroundColor = [UIColor lh_colorWithHex:0x1A18D3];
    CGFloat logoWidth = 100;
    CGFloat logoHeight = 80;
    UIImageView *logo = [[UIImageView alloc] initWithFrame:CGRectMake(MAXScreenW / 2 - logoWidth / 2,
                                                                      MAXScreenH / 2 - logoHeight / 2,
                                                                      logoWidth,
                                                                      logoHeight)];
    logo.image = [UIImage imageNamed:@"splash"];
    [self.bgView addSubview:logo];

    UILabel *versionLabel = [[UILabel alloc] initWithFrame:CGRectMake(0,
                                                                      MAXScreenH * 0.8 - 10,
                                                                      MAXScreenW,
                                                                      20)];
    versionLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
    versionLabel.font = [UIFont systemFontOfSize:12.0];
    versionLabel.textColor = UIColor.whiteColor;
    versionLabel.textAlignment = NSTextAlignmentCenter;
    NSString *shortVersion = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    NSString *buildNumber = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleVersion"];
    versionLabel.text = [NSString stringWithFormat:@"%@.%@", shortVersion, buildNumber];
    [self.bgView addSubview:versionLabel];

    [self.view addSubview:self.bgView];
    [self.view bringSubviewToFront:self.bgView];

    [NetWorkingManager netWorkingManagerWithNetworkStatusListening];
    [self p_addObserver];
    [self p_traceAccountSwitch:@"tab.viewDidLoad.end splashVisible=1"];

}

- (void)p_addObserver {
    NSNotificationCenter *notifCenter = [NSNotificationCenter defaultCenter];
    [notifCenter addObserver:self
                    selector:@selector(p_networkStatusDidChanged:)
                        name:connectingIPhoneNetworkNotifation object:nil];
    
    [notifCenter addObserver:self
                    selector:@selector(p_networkStatusDidChanged:)
                        name:connectingInWifiNetworkNotifation
                      object:nil];
    
    [notifCenter addObserver:self
                    selector:@selector(p_networkStatusDidChanged:)
                        name:disConnectionNetworkNotifation
                      object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(conversationListOk) name:@"conversationListOk" object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(conversationListLoading) name:@"conversationListLoading" object:nil];
}

- (void)conversationListOk {
    AppDelegate *appDelegate = (AppDelegate *)UIApplication.sharedApplication.delegate;
    [self p_traceAccountSwitch:[NSString stringWithFormat:@"splash.hide.request switchInProgress=%d currentRoot=%d", appDelegate.accountSwitchInProgress, appDelegate.window.rootViewController == self]];
    if (appDelegate.accountSwitchInProgress) return;
    [self.bgView setHidden:YES];
    [self p_traceAccountSwitch:@"splash.hidden"];
    if (appDelegate.window.rootViewController == self) [appDelegate finishAccountSwitchTrace];
}

- (void)conversationListLoading {
    [self p_traceAccountSwitch:@"splash.show"];
    [self.bgView setHidden:NO];
}

- (void)p_networkStatusDidChanged:(NSNotification *)notifiaction {
    if ([notifiaction.name isEqualToString:@"disConnectionNetworkNotifation"]) {
        dispatch_queue_t queue = dispatch_queue_create("reconnect on MAXTabBarController",DISPATCH_QUEUE_SERIAL);
        dispatch_async(queue, ^{
            [[BMXClient sharedClient] onNetworkChangedWithType: BMXNetworkType_None reconnect:NO];
            MAXLog(@"无网络");
        });
    } else if ([notifiaction.name isEqualToString:@"connectingIPhoneNetworkNotifation"]) {
        dispatch_queue_t queue = dispatch_queue_create("reconnect on MAXTabBarController",DISPATCH_QUEUE_SERIAL);
        dispatch_async(queue, ^{
            [[BMXClient sharedClient] onNetworkChangedWithType: BMXNetworkType_Mobile reconnect:NO];
            MAXLog(@"蜂窝");
        });
    } else if ([notifiaction.name isEqualToString:@"connectingInWifiNetworkNotifation"]) {
        dispatch_queue_t queue = dispatch_queue_create("reconnect on MAXTabBarController",DISPATCH_QUEUE_SERIAL);
        dispatch_async(queue, ^{
            [[BMXClient sharedClient] onNetworkChangedWithType: BMXNetworkType_Wifi reconnect:NO];
            MAXLog(@"WIFI");
        });
    }
}


- (void)addIMListener {
    BMXClient *client = [BMXClient sharedClient];
    if (client) {
        BMXRosterService *rosterService = [client rosterService];
        if (rosterService) {
            [rosterService addDelegate:self];
        }

        BMXChatService *chatService = [client chatService];
        if (chatService) {
            [chatService addDelegate:self];
        }

        BMXRTCService *rtcService = [client rtcService];
        if (rtcService) {
            [rtcService addDelegate:self];
        }

        BMXUserService *userService = [client userService];
        if (userService) {
            [userService addDelegate:self];
        }

        BMXGroupService *groupService = [client groupService];
        if (groupService) {
            [groupService addDelegate:self];
        }
    }
}

- (void)removeIMListener {
    [self p_traceAccountSwitch:@"tab.listeners.remove.begin"];
    for (UIViewController *child in self.childViewControllers) {
        if (![child isKindOfClass:UINavigationController.class]) continue;
        for (UIViewController *page in ((UINavigationController *)child).viewControllers) {
            if ([page isKindOfClass:MainViewController.class]) {
                [(MainViewController *)page stopAccountActivity];
            } else if ([page isKindOfClass:ContactListViewController.class]) {
                [(ContactListViewController *)page stopAccountActivity];
            }
        }
    }
    BMXClient *client = [BMXClient sharedClient];
    if (client) {
        BMXRosterService *rosterService = [client rosterService];
        if (rosterService) {
            [self p_traceAccountSwitch:@"tab.rosterService.remove.begin"];
            [rosterService removeDelegate:self];
            [self p_traceAccountSwitch:@"tab.rosterService.remove.end"];
        }

        BMXChatService *chatService = [client chatService];
        if (chatService) {
            [self p_traceAccountSwitch:@"tab.chatService.remove.begin"];
            [chatService removeDelegate:self];
            [self p_traceAccountSwitch:@"tab.chatService.remove.end"];
        }
        
        BMXRTCService *rtcService = [client rtcService];
        if (rtcService) {
            [self p_traceAccountSwitch:@"tab.rtcService.remove.begin"];
            [rtcService removeDelegate:self];
            [self p_traceAccountSwitch:@"tab.rtcService.remove.end"];
        }

        BMXUserService *userService = [client userService];
        if (userService) {
            [self p_traceAccountSwitch:@"tab.userService.remove.begin"];
            [userService removeDelegate:self];
            [self p_traceAccountSwitch:@"tab.userService.remove.end"];
        }

        BMXGroupService *groupService = [client groupService];
        if (groupService) {
            [self p_traceAccountSwitch:@"tab.groupService.remove.begin"];
            [groupService removeDelegate:self];
            [self p_traceAccountSwitch:@"tab.groupService.remove.end"];
        }
    }
    [self p_traceAccountSwitch:@"tab.listeners.remove.end"];
}

#pragma mark - grouplistener

/**
 * 多设备同步创建群组
 **/
- (void)groupDidCreated:(BMXGroup *)group {
    MAXLog(@"多设备同步创建群组");

}

- (void)groupInfoDidUpdate:(BMXGroup *)group
            updateInfoType:(BMXGroup_UpdateInfoType)type{

    MAXLog(@"群信息更新了");
}

/**
 * 加入新成员
 **/
- (void)groupMemberJoined:(BMXGroup *)group
                 memberId:(NSInteger)memberId
                  inviter:(NSInteger)inviter{
    MAXLog(@"群：%@有成员加入:%ld", group.name, (long)memberId);
    [[MAXAvatarManager sharedManager] refreshCompositeIfCachedForGroup:group];
    [HQCustomToast showToastWithInfo:[NSString stringWithFormat:NSLocalizedString(@"Group_member_joined", @"群：%@有成员加入:%ld"), group.name, (long)memberId]];
}

/**
 * 群成员退出
 **/
- (void)groupMemberLeft:(BMXGroup *)group
               memberId:(NSInteger)memberId
                 reason:(NSString *)reason{
    MAXLog(@"群：%@有成员退出:%ld", group.name, (long)memberId);
    [[MAXAvatarManager sharedManager] refreshCompositeIfCachedForGroup:group];
    [HQCustomToast showToastWithInfo:[NSString stringWithFormat:NSLocalizedString(@"Group_member_quited", @"群：%@有成员退出:%ld"), group.name, (long)memberId]];
}

/**
 * 群列表更新了
 */
- (void)groupListDidUpdate:(NSArray <BMXGroup *>*)groupList {
    MAXLog(@"群列表更新了");

}

- (void)groupOwnerAssigned:(BMXGroup *)group {
    MAXLog(@"群主是我了");

}

/**
 加入了某群
 
 @param group 群
 */
- (void)groupJoined:(BMXGroup *)group {
    MAXLog(@" 加入了某群");

}

/**
 退出了某群
 */
- (void)groupLeft:(BMXGroup *)group reason:(NSString *)reason {
    MAXLog(@"您退出了群：%@，原因:%@", group.name, reason);
    [HQCustomToast showToastWithInfo:[NSString stringWithFormat:NSLocalizedString(@"You_have_quit_the_group", @"您退出了群：%@，原因:%@"), group.name, reason]];
}

/**
 * 收到入群邀请
 **/
- (void)groupDidRecieveInviter:(NSInteger)inviter groupId:(NSInteger)groupId message:(NSString *)message {
    MAXLog(@"收到入群邀请");
}

/**
 * 入群邀请被接受
 **/
- (void)groupInvitationAccepted:(BMXGroup *)group inviteeId:(NSInteger)inviteeId {
    MAXLog(@"入群邀请被接受");

}

/**
 * 入群申请被拒绝
 **/
- (void)groupInvitationDeclined:(BMXGroup *)group
                      inviteeId:(NSInteger)inviteeId
                         reason:(NSString *)reason {
    MAXLog(@"入群申请被拒绝");

    
}
/**
 * 收到入群申请
 **/
- (void)groupDidRecieveApplied:(BMXGroup *)group
                   applicantId:(NSInteger)applicantId
                       message:(NSString *)message {
    
     MAXLog(@"收到入群申请");
}

/**
 * 入群申请被接受
 **/
- (void)groupApplicationAccepted:(BMXGroup *)group
                        approver:(NSInteger)approver {
    MAXLog(@"入群申请被接受");

}

/**
 * 入群申请被拒绝
 **/
- (void)groupApplicationDeclined:(BMXGroup *)group
                        approver:(NSInteger)approver
                          reason:(NSString *)reason {
    MAXLog(@"入群申请被拒绝");
}
#pragma mark - BMXRTCServiceProtocol
- (void)onRTCCallMessageReceiveWithMsg:(BMXMessage*)msg {
    UINavigationController *navigation = (UINavigationController *)[self.childViewControllers firstObject];
    if ([NSStringFromClass([navigation.childViewControllers firstObject].class) isEqualToString:@"MainViewController"] ) {
        MainViewController *mainVC = [navigation.childViewControllers firstObject];
        [mainVC receiveRTCCallMessage:msg];
    }
}

#pragma mark - BMXChatServiceProtocol
/**
 * 收到系统通知消息
 **/
- (void)receivedSystemMessages:(NSArray<BMXMessage*> *)messages {
    MAXLog(@"收到系统通知消息");
}

- (void)receiveReadAllMessages:(NSArray<BMXMessage *> *)messages {
    UINavigationController *navigation = (UINavigationController *)[self.childViewControllers firstObject];
    if ([NSStringFromClass([navigation.childViewControllers firstObject].class) isEqualToString:@"MainViewController"] ) {
        MainViewController *mainVC = [navigation.childViewControllers firstObject];
        [mainVC receiveNewMessage:[messages lastObject]];
    }
    MAXLog(@"已经readall");

}

- (void)receivedRecallMessages:(NSArray<BMXMessage *> *)messages {
    UINavigationController *navigation = (UINavigationController *)[self.childViewControllers firstObject];
    if ([NSStringFromClass([navigation.childViewControllers firstObject].class) isEqualToString:@"MainViewController"] ) {
        
        MainViewController *mainVC = [navigation.childViewControllers firstObject];
        [mainVC receiveNewMessage:[messages lastObject]];
    }
    MAXLog(@"已经收到消息 %@", [messages firstObject]);
}

/**
 * 用户在其他设备上登出
 **/
- (void)userOtherDeviceDidSignOut:(NSInteger)deviceSN {
    MAXLog(@"用户");
}

/**
 * 用户在其他设备上登陆
 **/
- (void)userOtherDeviceDidSignIn:(NSInteger)deviceSN {
    MAXLog(@"用户在其他设备上登陆");

}

- (void)connectStatusDidChanged:(BMXConnectStatus)status {
    if (status == BMXConnectStatus_Connected) {
        AppDelegate *appDelegate = (AppDelegate *)UIApplication.sharedApplication.delegate;
        IMAcount *account = [IMAcountInfoStorage loadObject];
        NSString *appID = [[BMXClient sharedClient] getSDKConfig].getAppID;
        if (!appDelegate.accountSwitchInProgress && account.isLogin &&
            [account.appid isEqualToString:appID]) {
            [IMAcountInfoStorage recordSuccessfulLoginForUserName:account.userName appID:appID];
        }
    }
    UINavigationController *navigation = (UINavigationController *)[self.childViewControllers firstObject];
    if ([NSStringFromClass([navigation.childViewControllers firstObject].class) isEqualToString:@"MainViewController"]) {
        MainViewController *mainVC = (MainViewController *)[navigation.childViewControllers firstObject];
        [mainVC updateNetworkConnectionStatus:status];
    }
}

- (void)userSignOut:(BMXError *)error userId:(long long)userId {
    MAXLog(@"用户登出");
    AppDelegate *appDelegate = (AppDelegate *)UIApplication.sharedApplication.delegate;
    // Account switching owns logout, SDK configuration, and the next root page.
    if (appDelegate.accountSwitchInProgress) return;
    if (!error || [error errorCode] == BMXErrorCode_UserAuthFailed){
        [AppIDManager clearAppid];
        AppDelegate *appDelegate = [UIApplication sharedApplication].delegate;
        [appDelegate reloadAppID:BMXAppID];
        [IMAcountInfoStorage clearObject];
        [appDelegate removeIMListenerAndLogout];
    }
    if ([error errorCode] == BMXErrorCode_UserKickedByAppDeprecated) {
        UIAlertController* alert = [UIAlertController alertControllerWithTitle: NSLocalizedString(@"version_failed", @"版本失效")
                                                                       message: NSLocalizedString(@"error_code_UserKickedByAppDeprecated", @"当前版本已过时，请立即升级。")
                                                                preferredStyle: UIAlertControllerStyleAlert];

        UIAlertAction* okAction = [UIAlertAction actionWithTitle:NSLocalizedString(@"Confirm", @"确定") style:UIAlertActionStyleDefault
                                                         handler:^(UIAlertAction * action) {
            [AppIDManager clearAppid];
            AppDelegate *appDelegate = [UIApplication sharedApplication].delegate;
            [appDelegate reloadAppID:BMXAppID];
            [IMAcountInfoStorage clearObject];
            [appDelegate removeIMListenerAndLogout];
        }];
        [alert addAction:okAction];
        [self presentViewController:alert animated:YES completion:nil];
    }
}


- (void)userInfoDidUpdated:(BMXUserProfile *)userProflie {
    MAXLog(@"用户信息改变");
    [[[BMXClient sharedClient] userService] downloadAvatarWithProfile:userProflie thumbnail:YES callback:^(int progress) {} completion:^(BMXError *error) {
        if (!error){
            MAXLog(@"下载成功");
        }
    }];
}

- (void)rosterInfoDidUpdate:(BMXRosterItem *)roster {
    MAXLog(@"好友信息变更");
    [[[BMXClient sharedClient] rosterService] downloadAvatarWithItem:roster thumbnail:YES callback:^(int progress) {} completion:^(BMXError *error) {
        if (!error){
            MAXLog(@"下载成功");
            // 会话页面刷新UI
            UINavigationController *navigation = (UINavigationController *)[self.childViewControllers firstObject];
            if ([NSStringFromClass([navigation.childViewControllers firstObject].class) isEqualToString:@"MainViewController"] ) {
                MainViewController *mainVC = [navigation.childViewControllers firstObject];
                [mainVC updateConversationWithRosterItem:roster];
            }
        }
    }];
}
/**
 * 收到消息已送达回执
 **/
- (void)receivedDeliverAcks:(NSArray<BMXMessage*> *)messages {
    MAXLog(@"收到消息已送达回执");
}

- (void)receivedReadAcks:(NSArray<BMXMessage *> *)messages {
    MAXLog(@"收到消息已读回执");
    UINavigationController *navigation = (UINavigationController *)[self.childViewControllers firstObject];
    if ([NSStringFromClass([navigation.childViewControllers firstObject].class) isEqualToString:@"MainViewController"] ) {
        
        MainViewController *mainVC = [navigation.childViewControllers firstObject];
        [mainVC receiveNewMessage:[messages lastObject]];
    }
}

- (void)retrieveHistoryMessagesConversation:(BMXConversation *)conversation {
    if (conversation.lastMsg.msgId != 0 ) {
        UINavigationController *navigation = (UINavigationController *)[self.childViewControllers firstObject];
        if ([NSStringFromClass([navigation.childViewControllers firstObject].class) isEqualToString:@"MainViewController"] ) {
            
            MainViewController *mainVC = [navigation.childViewControllers firstObject];
            [mainVC receiveNewMessage:conversation.lastMsg];
        }
    }
}

- (void)tabBar:(UITabBar *)tabBar didSelectItem:(UITabBarItem *)item {
    
    UINavigationController *navVC = self.childViewControllers[item.tag];
    UIViewController *vc = navVC.topViewController;
    bool chatTabClicked = false;
    if ([NSStringFromClass(vc.class) isEqualToString:@"SettingViewController"]) {
        if (self.isLoadedProfileSetting == NO) {
            SettingViewController *settingvc = (SettingViewController *)vc;
            [settingvc settingRefreshIfNeededToast:YES];
            self.isLoadedProfileSetting = YES;
        } else {
            SettingViewController *settingvc = (SettingViewController *)vc;
            [settingvc settingRefreshIfNeededToast:NO];
        }
    } else if ([NSStringFromClass(vc.class) isEqualToString:@"ContactListViewController"]) {
        if (self.isLoadedContact == NO) {
            ContactListViewController *contactListvc = (ContactListViewController *)vc;
            [contactListvc contactRefreshIfNeededToast:YES];
            self.isLoadedContact = YES;
        } else {
            ContactListViewController *contactListvc = (ContactListViewController *)vc;
            [contactListvc contactRefreshIfNeededToast:NO];
        }
    } else {
        chatTabClicked = true;
    }
    MAXLog(@"点击tab");
    [[NSNotificationCenter defaultCenter] postNotificationName:@"HideMenu" object:nil];
    
    NSInteger currentIndex = [tabBar.items indexOfObject:item];
    NSDate *now = [NSDate date];
    
    // 判断双击条件：同一索引 + 时间间隔 < 0.5秒
    if (currentIndex == self.lastSelectedIndex &&
        [now timeIntervalSinceDate:self.lastClickDate] < 0.5) {
        // 触发双击事件
        if (chatTabClicked) {
            [[NSNotificationCenter defaultCenter] postNotificationName:@"ChatTabBarDoubleClick"
                                                                object:nil];
        }
        // 重置时间戳，避免三击误判
        self.lastClickDate = [NSDate dateWithTimeIntervalSince1970:0];
    } else {
        // 更新记录
        self.lastSelectedIndex = currentIndex;
        self.lastClickDate = now;
    }
}

- (void)receivedMessages:(NSArray<BMXMessage*> *)messages {
    UINavigationController *navigation = (UINavigationController *)[self.childViewControllers firstObject];
    if ([NSStringFromClass([navigation.childViewControllers firstObject].class) isEqualToString:@"MainViewController"] ) {
        
        MainViewController *mainVC = [navigation.childViewControllers firstObject];
        
        [mainVC receiveNewMessage:[messages lastObject]];
    }
    MAXLog(@"已经收到消息 %@", [messages firstObject]);
}

- (void)receiveDeleteMessages:(NSArray<BMXMessage*> *)messages{
    UINavigationController *navigation = (UINavigationController *)[self.childViewControllers firstObject];
    if ([NSStringFromClass([navigation.childViewControllers firstObject].class) isEqualToString:@"MainViewController"] ) {
        
        MainViewController *mainVC = [navigation.childViewControllers firstObject];
        
        [mainVC receiveNewMessage:[messages lastObject]];
    }
}

- (void)receivedCommandMessages:(NSArray<BMXMessage *> *)messages {
    MAXLog(@"收到命令消息 %@", [messages firstObject]);

}

- (void)messageStatusChanged:(BMXMessage *)message
                       error:(BMXError *)error {

    
    if (!error) {
        UINavigationController *navigation = (UINavigationController *)[self.childViewControllers firstObject];
        if ([NSStringFromClass([navigation.childViewControllers firstObject].class) isEqualToString:@"MainViewController"] ) {
            
            MainViewController *mainVC = [navigation.childViewControllers firstObject];
            [mainVC sendNewMessage:message];
        }
    }
    UINavigationController *navigation = (UINavigationController *)[self.childViewControllers firstObject];
    if ([NSStringFromClass([navigation.childViewControllers firstObject].class) isEqualToString:@"MainViewController"] ) {
        
        MainViewController *mainVC = [navigation.childViewControllers firstObject];
        [mainVC sendNewMessage:message];
    }
     MAXLog(@"消息发送状态发生变化 %u",message.deliveryStatus);
}

- (void)friendDidRecivedAppliedSponsorId:(long long)sponsorId recipientId:(long long)recipientId message:(NSString *)message {
    MAXLog(@"已经收到申请，发起人%lld, 接收人%lld", sponsorId, recipientId);
}

- (void)friendDidApplicationAcceptedFromSponsorId:(long long)sponsorId recipientId:(long long)recipientId {
    [[NSNotificationCenter defaultCenter] postNotificationName:@"RefreshContactList" object:nil];
    MAXLog(@"好友已经同意请求  ，发起人%lld, 接收人%lld", sponsorId, recipientId);
}

- (void)friendDidApplicationDeclinedFromSponsorId:(long long)sponsorId recipientId:(long long)recipientId reson:(NSString *)reason {
    MAXLog(@"拒绝");
}

- (void)friendAddedtoBlackListSponsorId:(long long)sponsorId recipientId:(long long)recipientId {
    MAXLog(@"已添加黑名单");
}

- (void)friendRemovedSponsorId:(long long)sponsorId recipientId:(long long)recipientId {
    MAXLog(@"对方删除好友");
    [[NSNotificationCenter defaultCenter] postNotificationName:@"RefreshContactList" object:nil];
}

- (void)friendRemovedFromBlackListSponsorId:(long long)sponsorId recipientId:(long long)recipientId {
    MAXLog(@"移除黑名单");
}


- (void)configtabBarItem {
    NSMutableArray *vcArray = [[NSMutableArray alloc] init];
    [self.tabbarArray enumerateObjectsUsingBlock:^(id obj, NSUInteger idx, BOOL *stop) {
        NSLog(@"%@", self.tabbarArray);
        NSDictionary * item =[self vcTabBarType:[obj integerValue]];
        NSString *vcName = item[TabVC];
        NSString *title  = item[TabTitle];
        NSString *imageName = item[TabImage];
        NSString *imageSelected = item[TabSelectedImage];
        Class clazz = NSClassFromString(vcName);
        
        //因为系统默认是将我们选中的图片渲染为蓝色的,所以在这里我们可以将选中的图片设置为初始值, 使其不被渲染就可以;
        UIImage * homeSelectImge = [UIImage imageNamed:imageSelected];
        homeSelectImge = [homeSelectImge imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
        
        NSMutableDictionary *attrs = [NSMutableDictionary dictionary];
        attrs[NSFontAttributeName] = [UIFont systemFontOfSize:10];
        attrs[NSForegroundColorAttributeName] =  [UIColor colorWithRed:155/255.0 green:155/255.0 blue:169/255.0 alpha:1/1.0];
        
        // 选中
        NSMutableDictionary *attrSelected = [NSMutableDictionary dictionary];
        attrSelected[NSFontAttributeName] = [UIFont systemFontOfSize:10];
        attrSelected[NSForegroundColorAttributeName] = [UIColor colorWithRed:51/255.0 green:51/255.0 blue:51/255.0 alpha:1/1.0];
        
        [[UITabBarItem appearance] setTitleTextAttributes:attrs forState:UIControlStateNormal];
        [[UITabBarItem appearance] setTitleTextAttributes:attrSelected forState:UIControlStateSelected];
        
        
        UIViewController *vc = [[clazz alloc] initWithNibName:nil bundle:nil];
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
        nav.navigationBar.hidden = YES;
        nav.tabBarItem = [[UITabBarItem alloc] initWithTitle:title
                                                       image:[UIImage imageNamed:imageName]
                                               selectedImage:homeSelectImge];
        nav.tabBarItem.tag = idx;

        [vcArray addObject:nav];
//        [handleArray addObject:handler];
    }];
    self.viewControllers = [NSArray arrayWithArray:vcArray];
    if (@available(iOS 15.0, *)) {
        self.tabBar.scrollEdgeAppearance = self.tabBar.standardAppearance;
    }
//    self.navigationHandlers = [NSArray arrayWithArray:handleArray];
}

- (NSDictionary *)vcTabBarType:(MAXTabBarType)type{
    if (_tabbarInfoDic == nil) {
        _tabbarInfoDic = @{ @(MAXRecentContactType) : @{
                                    TabVC           : @"MainViewController",
                                    TabTitle        : NSLocalizedString(@"Chats", @"对话"),
                                    TabImage        : @"recent",
                                    TabSelectedImage: @"recent_h",
                                    },
                            @(MAXContactListType)   : @{
                                    TabVC           : @"ContactListViewController",
                                    TabTitle        : NSLocalizedString(@"Address_book", @"通讯录"),
                                    TabImage        : @"contact",
                                    TabSelectedImage: @"contact_h",
                                    },
                            
                            @(MAXSettingType)       : @{
                                    TabVC           : @"SettingViewController",
                                    TabTitle        : NSLocalizedString(@"Set", @"设置"),
                                    TabImage        : @"tabsetting_n",
                                    TabSelectedImage: @"tabsetting_s",
                                    }
                            };
    }
    return _tabbarInfoDic[@(type)];
}

- (NSArray*)tabbarArray{
    NSMutableArray *items = [[NSMutableArray alloc] init];
    for (NSInteger tabbar = 0; tabbar < TabBarCount; tabbar++) {
        [items addObject:@(tabbar)];
    }
    return items;
}

- (void)didReceiveMemoryWarning {
    [super didReceiveMemoryWarning];
}

- (UIView *)line {
    if (!_line) {
        _line = [[UIView alloc] init];
        
    }
    return _line;
}

@end
