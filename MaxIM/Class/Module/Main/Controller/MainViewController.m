//
//  MainVCTableViewController.m
//  LHChatUI
//
//  Created by hyt on 2016/12/22.
//  Copyright © 2016年 hyt. All rights reserved.
//

#import "MainViewController.h"
#import "LHChatVC.h"
#import "NSString+Extention.h"

#import "IMAcountInfoStorage.h"

#import "IMAcount.h"
#import "IMAcountInfoStorage.h"


#import "MAXGlobalTool.h"

#import "RecentConversaionTableViewCell.h"

#import "BMXSearchView.h"
#import "SearchContentViewController.h"
#import "UIView+BMXframe.h"

#import "UIViewController+CustomNavigationBar.h"
#import "ScanViewController.h"
#import "SystemNotificationViewController.h"
#import "MaxEmptyTipView.h"
#import "UIControl+Category.h"
#import <floo-ios/floo_proxy.h>
#import "CallViewController.h"
#import <floo-rtc-ios/RTCEngineManager.h>
#import "LHTools.h"
#import "SchemURIStorage.h"
#import "MAXUtils.h"
#import "NetWorkingManager.h"
#import "AppMarketReport.h"
#import "AppMarketReviewDecisionApi.h"
#import "MAXAvatarManager.h"

@interface MainViewController ()<UITableViewDelegate, UITableViewDataSource, UITextFieldDelegate, ChatVCDelegate, BMXChatServiceProtocol,BMXRTCServiceProtocol>

// Captured on the main thread; logging may run on SDK/background queues.
@property (atomic, weak) AppDelegate *accountSwitchTraceDelegate;
@property (nonatomic, strong) NSMutableArray<BMXConversation *> *conversatonList;
@property (nonatomic, strong) NSMutableDictionary *indexOfConversationId;
@property (nonatomic, strong) NSMutableDictionary *rosters;
@property (nonatomic, strong) UITableView *tableview;
@property (nonatomic, assign) bool isLogin;
@property (nonatomic, assign) long long lastTimestamp;
@property (nonatomic, strong) BMXSearchView *searchView;
@property (nonatomic, strong) UIButton *searchbigButton;
@property (nonatomic, strong) UILabel *headerLabel;
@property (nonatomic, strong) MaxEmptyTipView *tipView;
@property (nonatomic, strong) IMAcount *account;
@property (nonatomic, strong) NSLock *profileLock;
@property (nonatomic, strong) NSMutableSet *hungUpCalls;
@property (nonatomic, strong) NSMutableDictionary<NSString *, BMXMessage *> *pendingRTCCalls;
@property (nonatomic, strong) NSMutableSet<NSString *> *presentedRTCCallIds;
@property (nonatomic, copy) NSString *loadedRTCEndedCallsStorageKey;
@property (atomic, assign) BOOL accountActivityStopped;
@property (nonatomic, strong) NSTimer *timer; //会话列表更新计时器
@property(nonatomic, strong, nullable) dispatch_source_t refreshConversationsTimer;//延时获取会话列表
@property(nonatomic, strong, nullable) dispatch_source_t networkDisconnectHintTimer;
@property(nonatomic, assign) BOOL marketDialogShown;
@property(nonatomic, assign) BOOL marketReviewDecisionRequested;
@property(nonatomic, assign) BOOL conversationRefreshScheduled;
@property(nonatomic, assign) BOOL conversationRefreshInFlight;
@property(nonatomic, assign) BOOL conversationRefreshPending;
@property(nonatomic, strong) NSMutableSet<NSNumber *> *loadingRosterIds;
@property(nonatomic, strong) NSMutableSet<NSNumber *> *loadingGroupIds;
@property(nonatomic, copy) NSSet<NSNumber *> *pinnedConversationIds;
@property(nonatomic, strong) NSMutableDictionary<NSNumber *, NSNumber *> *pendingPinStates;
@property(nonatomic, assign) NSUInteger pinStateVersion;

- (void)loadPersistedEndedCallsForUserId:(long long)userId;
- (void)markRTCCallEnded:(NSString *)callId userId:(long long)userId;
- (void)recoverInterruptedRTCCallForUserId:(long long)userId;
- (BOOL)shouldSuppressRTCCallMessage:(BMXMessage *)message userId:(long long)userId;

@end

static const NSTimeInterval kNetworkDisconnectHintDelay = 10.0; // 给前台恢复连接更多时间，避免瞬时抖动误报
static const NSTimeInterval kRTCCallValidityInterval = 60.0;
static const NSTimeInterval kRTCOfflineCallDecisionDelay = 1.5;
static const NSTimeInterval kRTCLiveCallDecisionDelay = 0.25;
static const NSTimeInterval kRTCEndedCallRetentionInterval = 24.0 * 60.0 * 60.0;
static NSString * const kRTCActiveCallStorageKey = @"MAXRTCActiveCallState.v1";
static NSString * const kRTCEndedCallsStorageKeyPrefix = @"MAXRTCEndedCalls.v1";

@implementation MainViewController

- (void)p_traceAccountSwitch:(NSString *)stage {
    AppDelegate *appDelegate = self.accountSwitchTraceDelegate;
    [appDelegate logAccountSwitchStage:[NSString stringWithFormat:@"%@ page=%@:%p", stage, NSStringFromClass(self.class), self]];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.accountSwitchTraceDelegate = (AppDelegate *)UIApplication.sharedApplication.delegate;
    if (self.accountActivityStopped) return;
    [self p_traceAccountSwitch:@"list.viewDidLoad.begin"];
    _profileLock = [[NSLock alloc] init];
    _hungUpCalls = [[NSMutableSet alloc] init];
    _pendingRTCCalls = [[NSMutableDictionary alloc] init];
    _presentedRTCCallIds = [[NSMutableSet alloc] init];
    self.view.backgroundColor = [UIColor whiteColor];
    [self setUpNavItem];

    BMXChatService *chatService = [[BMXClient sharedClient] chatService];
    if (chatService) {
        [chatService addChatListener:self];
    }
    BMXRTCService *rtcService = [[BMXClient sharedClient] rtcService];
    if (rtcService) {
        [rtcService addDelegate:self];
    }

    [NetWorkingManager netWorkingManagerWithNetworkStatusListening];
    [self p_addObserver];
    
    [self showUnReadNumber:[[[BMXClient sharedClient] chatService] getAllConversationsUnreadCount]];
    //
    self.account = [IMAcountInfoStorage loadObject];
    [self loadPinnedConversationCache];
    NSString *url = [SchemURIStorage loadObject];
    if(url.length > 0){
        AppDelegate *appDelegate = [UIApplication sharedApplication].delegate;
        NSString *package = @"https://package.maximtop.com/";
        NSString *lanying = @"lanying:";
        NSString *path;
        if ([url hasPrefix:package]) {
            path = [url substringFromIndex:package.length];
        } else if ([url hasPrefix:lanying]) {
            path = [url substringFromIndex:lanying.length];
        }
        [appDelegate processExternalLinkWithPath: path];
        [SchemURIStorage clearObject];
    }
    __weak typeof(self) weakSelf = self;
    _timer = [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer * _Nonnull timer) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self || self.accountActivityStopped) {
            [timer invalidate];
            return;
        }
        long long now = [[NSDate date] timeIntervalSince1970];
        if ((now - self.lastTimestamp) < 2 || self.conversatonList.count == 0) {
            [self scheduleConversationListRefresh];
        }
    }];
    dispatch_queue_t queue = dispatch_get_main_queue();
    if (self.refreshConversationsTimer) {
        dispatch_cancel(self.refreshConversationsTimer);
        self.refreshConversationsTimer = nil;
    }
    self.refreshConversationsTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, queue);
    dispatch_time_t start = dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC);
    uint64_t interval = DISPATCH_TIME_FOREVER;
    dispatch_source_set_timer(self.refreshConversationsTimer, start, interval, 0);
    dispatch_source_set_event_handler(self.refreshConversationsTimer, ^{
        __strong typeof(weakSelf) self = weakSelf;
        if (!self || self.accountActivityStopped) return;
        if (self.refreshConversationsTimer) {
            dispatch_source_cancel(self.refreshConversationsTimer);
            self.refreshConversationsTimer = nil;
        }
        [self getAllConversations];
    });
    dispatch_resume(self.refreshConversationsTimer);
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(chatTabBarDoubleClick) name:@"ChatTabBarDoubleClick" object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(p_loginSuccess)
                                                 name:@"loginSuccess" object:nil];
    [self p_traceAccountSwitch:@"list.viewDidLoad.end"];
}

- (void)p_addObserver {
    NSNotificationCenter *notifCenter = [NSNotificationCenter defaultCenter];
    [notifCenter addObserver:self
                    selector:@selector(p_resetNetworkDisconnectHintAfterForeground)
                        name:UIApplicationWillEnterForegroundNotification object:nil];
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
    [notifCenter addObserver:self
                    selector:@selector(RefreshConversation:)
                        name:@"RefreshConversation"
                      object:nil];
}

- (void)p_loginSuccess {
    [self p_traceAccountSwitch:[NSString stringWithFormat:@"list.loginSuccess stopped=%d", self.accountActivityStopped]];
    if (self.accountActivityStopped) return;
    self.account = [IMAcountInfoStorage loadObject];
    long long myId = [self.account.usedId longLongValue];
    [self loadPersistedEndedCallsForUserId:myId];
    [self recoverInterruptedRTCCallForUserId:myId];
    [self loadPinnedConversationCache];
    [self refreshPinnedConversations];
    [self getAllConversations];
    [self requestMarketReviewDecision];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self refreshPinnedConversations];
    [self requestMarketReviewDecision];
    // iOS 26+ 恢复 TabBar 显示，以便从会话界面返回时正常显示
    if (@available(iOS 26.0, *)) {
        self.tabBarController.tabBar.hidden = NO;
    }
}

- (void)requestMarketReviewDecision {
    if (self.marketReviewDecisionRequested) {
        return;
    }
    self.marketReviewDecisionRequested = YES;
    AppMarketReviewDecisionApi *api = [[AppMarketReviewDecisionApi alloc] initWithVendor:@"APP_STORE"];
    __weak typeof(self) weakSelf = self;
    [api startWithSuccessBlock:^(ApiResult * _Nullable result) {
        if (!result.isOK) {
            return;
        }
        NSDictionary *data = result.resultData;
        BOOL shouldShow = [data[@"show"] boolValue];
        if (!shouldShow) {
            return;
        }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [weakSelf showMarketReviewDialog];
        });
    } failureBlock:nil];
}

- (void)showMarketReviewDialog {
    if (self.accountActivityStopped) return;
    if (self.marketDialogShown) {
        return;
    }
    self.marketDialogShown = YES;

    UIAlertController *alertController =
        [UIAlertController alertControllerWithTitle:NSLocalizedString(@"market_review_title", @"喜欢我们吗？")
                                            message:NSLocalizedString(@"market_review_message", @"欢迎去应用市场给我们评分与评论，帮助我们做得更好。")
                                     preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) weakSelf = self;
    UIAlertAction *confirmAction =
        [UIAlertAction actionWithTitle:NSLocalizedString(@"market_review_confirm", @"去评价")
                                 style:UIAlertActionStyleDefault
                               handler:^(UIAlertAction * _Nonnull action) {
        [weakSelf reportAppMarketWithVendor:@"APP_STORE" clicked:@"1"];
        [weakSelf requestAppStoreReview];
    }];
    UIAlertAction *cancelAction =
        [UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel", @"取消")
                                 style:UIAlertActionStyleCancel
                               handler:^(UIAlertAction * _Nonnull action) {
            [weakSelf reportAppMarketWithVendor:@"APP_STORE" clicked:@"0"];
        }];
    [alertController addAction:cancelAction];
    [alertController addAction:confirmAction];
    [self presentViewController:alertController animated:YES completion:nil];
}

- (BOOL)isLogin {
    IMAcount *account = [IMAcountInfoStorage loadObject];
    return account && account.isLogin;
}

- (void)requestAppStoreReview {
    [MAXUtils requestAppStoreReview];
}

- (void)reportAppMarketWithVendor:(NSString *)vendor clicked:(NSString*)clicked {
    AppMarketReport *api = [[AppMarketReport alloc] initWithVendor:vendor clicked:clicked];
    [api startWithSuccessBlock:nil failureBlock:nil];
}

- (void)showUnReadNumber:(int)num {
    if (self.accountActivityStopped) return;
    if (num == 0) {
        [[UIApplication sharedApplication] setApplicationIconBadgeNumber:0];
        [self.tabBarController.tabBar.items[0] setBadgeValue:nil];
    }else if (num > 99) {
         [[UIApplication sharedApplication] setApplicationIconBadgeNumber:99];
        [self.tabBarController.tabBar.items[0] setBadgeValue:@"99+"];
    } else {
         [[UIApplication sharedApplication] setApplicationIconBadgeNumber:num];
        [self.tabBarController.tabBar.items[0] setBadgeValue:[NSString stringWithFormat:@"%d",num]];
    }
}

- (void)RefreshConversation:(NSNotification *)notify {
    if (self.accountActivityStopped) return;
    BMXConversation *conversation = notify.object;
    if (!conversation) {
        return;
    }
    long long ts = conversation.lastMsg.serverTimestamp;
    if (ts / 1000 > self.lastTimestamp) {
        self.lastTimestamp = ts / 1000;
    } else {
        [self reloadConversationRowWithConversationId:conversation.conversationId];
    }
}

- (NSIndexPath *)indexPathForConversationId:(long long)conversationId {
    for (NSInteger i = 0; i < self.conversatonList.count; i++) {
        BMXConversation *conversation = [self.conversatonList objectAtIndex:i];
        if (conversation.conversationId == conversationId) {
            return [NSIndexPath indexPathForRow:i inSection:0];
        }
    }
    return nil;
}

- (void)reloadConversationRowWithConversationId:(long long)conversationId {
    if (self.accountActivityStopped) return;
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.accountActivityStopped) return;
            [self reloadConversationRowWithConversationId:conversationId];
        });
        return;
    }
    [self.tableview reloadData];
}

- (void)p_networkStatusDidChanged:(NSNotification *)notifiaction {
    if (self.accountActivityStopped) return;
    if ([notifiaction.name isEqualToString:@"disConnectionNetworkNotifation"]) {
        [self p_scheduleNetworkDisconnectHint];
    } else if ([notifiaction.name isEqualToString:@"connectingIPhoneNetworkNotifation"]) {
        [self p_cancelNetworkDisconnectHint];
        [self p_hideNetworkDisconnectHint];
        MAXLog(@"蜂窝");
    } else if ([notifiaction.name isEqualToString:@"connectingInWifiNetworkNotifation"]) {
        [self p_cancelNetworkDisconnectHint];
        [self p_hideNetworkDisconnectHint];
        MAXLog(@"WIFI");
    }
    
}

- (void)p_resetNetworkDisconnectHintAfterForeground {
    if (self.accountActivityStopped) return;
    BOOL needsRecheck = self.networkDisconnectHintTimer != nil || self.tableview.tableHeaderView != nil ||
        [[BMXClient sharedClient] connectStatus] == BMXConnectStatus_Disconnected;
    [self p_cancelNetworkDisconnectHint];
    [self p_hideNetworkDisconnectHint];
    if (needsRecheck) {
        [self p_scheduleNetworkDisconnectHint];
    }
}

- (void)updateNetworkConnectionStatus:(BMXConnectStatus)status {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.accountActivityStopped) return;
        if (status == BMXConnectStatus_Disconnected) {
            [self p_scheduleNetworkDisconnectHint];
        } else {
            [self p_cancelNetworkDisconnectHint];
            [self p_hideNetworkDisconnectHint];
        }
    });
}

- (void)p_scheduleNetworkDisconnectHint {
    if (self.accountActivityStopped) return;
    [self p_cancelNetworkDisconnectHint];

    __weak typeof(self) weakSelf = self;
    dispatch_queue_t queue = dispatch_get_main_queue();
    dispatch_source_t timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, queue);
    self.networkDisconnectHintTimer = timer;

    dispatch_source_set_timer(timer,
                              dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kNetworkDisconnectHintDelay * NSEC_PER_SEC)),
                              DISPATCH_TIME_FOREVER,
                              0);
    dispatch_source_set_event_handler(timer, ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) {
            return;
        }
        [strongSelf p_showNetworkDisconnectHint];
        [strongSelf p_cancelNetworkDisconnectHint];
    });
    dispatch_resume(timer);
}

- (void)p_cancelNetworkDisconnectHint {
    if (self.networkDisconnectHintTimer) {
        dispatch_source_cancel(self.networkDisconnectHintTimer);
        self.networkDisconnectHintTimer = nil;
    }
}

- (void)p_showNetworkDisconnectHint {
    if (self.accountActivityStopped) return;
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, MAXScreenW, 44)];
    header.backgroundColor = [UIColor colorWithRed:253.0/255.0 green:236.0/255.0 blue:237.0/255.0 alpha:1];
    UIImageView *imageview = [[UIImageView alloc] initWithFrame:CGRectMake(20, 12, 20, 20)];
    imageview.image = [UIImage imageNamed:@"button_retry_comment"];
    [header addSubview:imageview];
    self.headerLabel = [[UILabel alloc] initWithFrame:CGRectMake(60, 0, MAXScreenW -  80, 44)];
    self.headerLabel.text = NSLocalizedString(@"network_is_not_available", @"当前网络不可用，请检查你的网络设置");
    self.headerLabel.font = [UIFont systemFontOfSize:13];
    [header addSubview:self.headerLabel];
    self.tableview.tableHeaderView = header;
}

- (void)p_hideNetworkDisconnectHint {
    self.tableview.tableHeaderView = nil;
}

- (void)pushTosearhViewController {
    SearchContentViewController *vc = [[SearchContentViewController alloc]init];
    vc.hidesBottomBarWhenPushed = YES;
    [self.navigationController pushViewController:vc animated:NO];
}

- (void)getAllConversations{
    if (self.accountActivityStopped) return;
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.accountActivityStopped) return;
            [self getAllConversations];
        });
        return;
    }
    if (self.conversationRefreshInFlight) {
        self.conversationRefreshPending = YES;
        return;
    }
    self.conversationRefreshInFlight = YES;
    [self p_traceAccountSwitch:@"list.load.request"];

    [[[BMXClient sharedClient] chatService] getAllConversationsWithCompletion:^(BMXConversationList *res) {
        if (self.accountActivityStopped) return;
        NSMutableArray *conversations = [NSMutableArray array];
        for (int i=0; i<res.size; i++){
            [conversations addObject:[res get: i]];
        }
        if (conversations.count == 0) {
             //展示空白页
            dispatch_async(dispatch_get_main_queue(), ^{
                if (self.accountActivityStopped) return;
                self.indexOfConversationId = [NSMutableDictionary dictionary];
                self.conversatonList = [NSMutableArray array];
                [self p_traceAccountSwitch:@"list.render.empty.begin"];
                [self.tableview reloadData];
                [self p_traceAccountSwitch:@"list.render.empty.end"];
                [self.view insertSubview:self.tipView aboveSubview:self.tableview];
                [self p_traceAccountSwitch:@"list.ready.post"];
                [[NSNotificationCenter defaultCenter] postNotificationName:@"conversationListOk" object:nil];
                [self finishConversationListRefresh];
            });
        }else {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (self.accountActivityStopped) return;
                [self.tipView removeFromSuperview];
            });
            [self getProfiletWithConversations:conversations];
        }

    }];
}

- (void)updateConversationWithRosterItem:(BMXRosterItem *)roster{
    [self reloadConversationRowWithConversationId:roster.rosterId];
}

- (void)scheduleConversationListRefresh {
    if (self.accountActivityStopped) return;
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.accountActivityStopped) return;
            [self scheduleConversationListRefresh];
        });
        return;
    }
    if (self.conversationRefreshScheduled) {
        return;
    }
    self.conversationRefreshScheduled = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (self.accountActivityStopped) return;
        self.conversationRefreshScheduled = NO;
        [self getAllConversations];
    });
}

- (void)finishConversationListRefresh {
    if (self.accountActivityStopped) return;
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.accountActivityStopped) return;
            [self finishConversationListRefresh];
        });
        return;
    }
    self.conversationRefreshInFlight = NO;
    if (self.conversationRefreshPending) {
        self.conversationRefreshPending = NO;
        [self scheduleConversationListRefresh];
    }
}

- (void)getProfiletWithConversations:(NSArray *)conversations {
    if (self.accountActivityStopped) return;
    
    if (conversations.count == 0) {
        return;
    }
    dispatch_async(dispatch_get_global_queue(0, 0), ^{
        if (self.accountActivityStopped) return;
        [self p_traceAccountSwitch:@"list.sort.begin"];
        [self getProfileWithConversatonList:[self sortConversationsByLastMessageTime:conversations]];
        [self p_traceAccountSwitch:@"list.sort.end"];
    });
}

- (void)getProfileWithConversatonList:(NSMutableArray *)conversatonList {
    if (self.accountActivityStopped) return;
    [_profileLock lock];
    NSMutableDictionary *indexMap = [NSMutableDictionary dictionary];
    for (int i=0; i< conversatonList.count; i++) {
        BMXConversation *c = [conversatonList objectAtIndex:i];
        NSNumber *index = [NSNumber numberWithInt:i];
        [indexMap setObject:index forKey:@(c.conversationId)];
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.accountActivityStopped) return;
        [self p_traceAccountSwitch:@"list.render.begin"];
        self.indexOfConversationId = indexMap;
        self.conversatonList = conversatonList;
        [self.tableview reloadData];
        [self p_traceAccountSwitch:@"list.render.end"];
        [self finishConversationListRefresh];
        dispatch_block_t hideSplashBlock = dispatch_block_create(0, ^{
            if (self.accountActivityStopped) return;
            [self p_traceAccountSwitch:@"list.ready.post"];
            [[NSNotificationCenter defaultCenter] postNotificationName:@"conversationListOk" object:nil];
        });
        dispatch_time_t delayTime = dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC));
        dispatch_after(delayTime, dispatch_get_main_queue(), hideSplashBlock);
    });

    [_profileLock unlock];
}

- (NSDictionary *)getSystemProfile {
    NSDictionary *configDic = [NSDictionary dictionaryWithDictionary:[self readLocalFileWithName:@"SystemRosterProfile"]];
    NSDictionary *dic = configDic[@"profile"];
    return dic;
    
}

// 读取本地JSON文件
- (NSDictionary *)readLocalFileWithName:(NSString *)name {
    NSString *path = [[NSBundle mainBundle] pathForResource:name ofType:@"json"];
    NSData *data = [[NSData alloc] initWithContentsOfFile:path];
    return [NSJSONSerialization JSONObjectWithData:data options:kNilOptions error:nil];
}


- (NSMutableArray *)sortConversationsByLastMessageTime:(NSArray *)conversations {
    NSSet<NSNumber *> *pinnedConversationIds = self.pinnedConversationIds ?: [NSSet set];
    NSArray *sort =  [conversations sortedArrayUsingComparator:^NSComparisonResult(id obj1,   id obj2) {
        BMXConversation *conversation1 = obj1;
        BMXConversation *conversation2 = obj2;
        BOOL firstPinned = [pinnedConversationIds containsObject:@(conversation1.conversationId)];
        BOOL secondPinned = [pinnedConversationIds containsObject:@(conversation2.conversationId)];
        if (firstPinned != secondPinned) {
            return firstPinned ? NSOrderedAscending : NSOrderedDescending;
        }

        long long firstTimestamp = conversation1.lastMsg ? conversation1.lastMsg.serverTimestamp : 0;
        long long secondTimestamp = conversation2.lastMsg ? conversation2.lastMsg.serverTimestamp : 0;
        if (firstTimestamp > secondTimestamp) {
            return NSOrderedAscending;
        }
        if (firstTimestamp < secondTimestamp) {
            return NSOrderedDescending;
        }
        return NSOrderedSame;
    }];
    return [NSMutableArray arrayWithArray:sort];
}

- (NSString *)pinnedConversationCacheKey {
    NSString *userId = self.account.usedId ?: @"";
    if (userId.length == 0) {
        return nil;
    }
    NSString *appId = self.account.appid ?: @"";
    return [NSString stringWithFormat:@"MAXPinnedConversationIds.%@.%@", appId, userId];
}

- (void)loadPinnedConversationCache {
    NSString *cacheKey = [self pinnedConversationCacheKey];
    NSArray *cachedIds = cacheKey ? [[NSUserDefaults standardUserDefaults] arrayForKey:cacheKey] : nil;
    NSMutableSet<NSNumber *> *validIds = [NSMutableSet set];
    for (id value in cachedIds) {
        if ([value isKindOfClass:[NSNumber class]]) {
            [validIds addObject:value];
        }
    }
    self.pinnedConversationIds = [validIds copy];
    self.pendingPinStates = [NSMutableDictionary dictionary];
    self.pinStateVersion += 1;
}

- (void)savePinnedConversationCache {
    NSString *cacheKey = [self pinnedConversationCacheKey];
    if (!cacheKey) {
        return;
    }
    NSArray<NSNumber *> *ids = [self.pinnedConversationIds.allObjects sortedArrayUsingSelector:@selector(compare:)];
    [[NSUserDefaults standardUserDefaults] setObject:ids forKey:cacheKey];
}

- (BOOL)isConversationPinned:(long long)conversationId {
    return [self.pinnedConversationIds containsObject:@(conversationId)];
}

- (BOOL)shouldApplyPinnedConversationResponseForCacheKey:(NSString *)requestedCacheKey
                                                 version:(NSUInteger)requestedVersion {
    if (requestedVersion != self.pinStateVersion) {
        return NO;
    }
    return requestedCacheKey == nil ||
           [requestedCacheKey isEqualToString:[self pinnedConversationCacheKey]];
}

- (void)setConversationId:(long long)conversationId pinned:(BOOL)pinned {
    NSMutableSet<NSNumber *> *updatedIds = [self.pinnedConversationIds mutableCopy] ?: [NSMutableSet set];
    NSNumber *conversationKey = @(conversationId);
    if (pinned) {
        [updatedIds addObject:conversationKey];
    } else {
        [updatedIds removeObject:conversationKey];
    }
    self.pinnedConversationIds = [updatedIds copy];
    self.pinStateVersion += 1;
    [self savePinnedConversationCache];
}

- (void)refreshPinnedConversations {
    if (self.accountActivityStopped) return;
    if (!self.account.isLogin) {
        return;
    }
    NSString *requestedCacheKey = [self pinnedConversationCacheKey];
    NSUInteger requestedVersion = self.pinStateVersion;
    __weak typeof(self) weakSelf = self;
    [[[BMXClient sharedClient] chatService] getPinnedConversationListWithCompletion:^(ListOfLongLong *res, BMXError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || strongSelf.accountActivityStopped || (error && error.errorCode != BMXErrorCode_NoError)) {
            return;
        }
        if (![strongSelf shouldApplyPinnedConversationResponseForCacheKey:requestedCacheKey
                                                                  version:requestedVersion]) {
            return;
        }
        NSMutableSet<NSNumber *> *serverIds = [NSMutableSet set];
        for (int i = 0; i < res.size; i++) {
            long long *conversationId = [res get:i];
            if (conversationId) {
                [serverIds addObject:@(*conversationId)];
            }
        }
        strongSelf.pinnedConversationIds = [serverIds copy];
        strongSelf.pinStateVersion += 1;
        [strongSelf savePinnedConversationCache];
        [strongSelf applyPinnedConversationOrdering];
    }];
}

- (void)applyPinnedConversationOrdering {
    if (self.accountActivityStopped) return;
    if (self.conversatonList.count == 0) {
        return;
    }
    self.conversatonList = [self sortConversationsByLastMessageTime:self.conversatonList];
    NSMutableDictionary *indexMap = [NSMutableDictionary dictionary];
    [self.conversatonList enumerateObjectsUsingBlock:^(BMXConversation *conversation, NSUInteger index, BOOL *stop) {
        indexMap[@(conversation.conversationId)] = @(index);
    }];
    self.indexOfConversationId = indexMap;
    [self.tableview reloadData];
}

- (void)updatePinStateForConversation:(BMXConversation *)conversation pinned:(BOOL)pinned {
    NSNumber *conversationKey = @(conversation.conversationId);
    if (self.pendingPinStates[conversationKey] != nil) {
        return;
    }

    BOOL previousState = [self isConversationPinned:conversation.conversationId];
    self.pendingPinStates[conversationKey] = @(pinned);
    [self setConversationId:conversation.conversationId pinned:pinned];
    [self applyPinnedConversationOrdering];

    __weak typeof(self) weakSelf = self;
    void (^completion)(BMXError *) = ^(BMXError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || strongSelf.accountActivityStopped) {
            return;
        }
        [strongSelf.pendingPinStates removeObjectForKey:conversationKey];
        if (error && error.errorCode != BMXErrorCode_NoError) {
            [strongSelf setConversationId:conversation.conversationId pinned:previousState];
            [strongSelf applyPinnedConversationOrdering];
            NSString *messageKey = pinned ? @"conversation_pin_failed" : @"conversation_unpin_failed";
            [HQCustomToast showDialog:NSLocalizedString(messageKey, @"会话置顶操作失败") time:1.0f];
        }
    };

    BMXChatService *chatService = [[BMXClient sharedClient] chatService];
    if (pinned) {
        [chatService pinConversationWithConversationId:conversation.conversationId completion:completion];
    } else {
        [chatService unpinConversationWithConversationId:conversation.conversationId completion:completion];
    }
}

- (void)receiveNewMessage:(BMXMessage *)message {
    if (self.accountActivityStopped) return;
    if (!message) {
        return;
    }
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.accountActivityStopped) return;
            [self receiveNewMessage:message];
        });
        return;
    }

    long long conversationId = message.conversationId;
    BOOL hasConversation = NO;
    NSMutableArray *temp = [[NSMutableArray alloc] init];
    [temp addObjectsFromArray:self.conversatonList];
    for (BMXConversation *conversation in temp) {
        if (conversationId == conversation.conversationId) {
            hasConversation  = YES;
            break;
        }
    }
    if (!hasConversation) {
        BMXConversation_Type type;
        if (message.type == BMXMessage_MessageType_Single) {
            type = BMXConversation_Type_Single;
        } else {
            type = BMXConversation_Type_Group;
        }
        [[[BMXClient sharedClient] chatService] openConversationWithConversationId:conversationId type:type createIfNotExist:YES];
    }
    [self scheduleConversationListRefresh];
    self.lastTimestamp = [[NSDate date] timeIntervalSince1970];
    if (self.conversatonList.count > 0) {
        [self.tipView removeFromSuperview];
    }
}

#pragma mark - BMXRTCServiceProtocol
- (void)onRTCHangupMessageReceiveWithMsg:(BMXMessage*)msg {
    if (self.accountActivityStopped) return;
    [self markRTCCallEnded:msg.config.getRTCCallId userId:[self currentRTCUserIdForMessage:msg]];
}

- (void)onRTCPickupMessageReceiveWithMsg:(BMXMessage *)msg {
    if (self.accountActivityStopped) return;
    long long myId = [self currentRTCUserIdForMessage:msg];
    if (myId > 0 && msg.fromId == myId) {
        [self markRTCCallEnded:msg.config.getRTCCallId userId:myId];
    }
}

- (void)onRTCRecordMessageReceiveWithMsg:(BMXMessage*)message {
    if (self.accountActivityStopped) return;
    if(message == nil){
        return;
    }
    // A record message is emitted only after a call reaches a terminal state.
    // Its content may also be "rejected" or a numeric duration, so every
    // record must suppress a delayed/replayed call message with the same id.
    [self markRTCCallEnded:message.config.getRTCCallId userId:[self currentRTCUserIdForMessage:message]];
    if (message.fromId == [self.account.usedId longLongValue] ||
        (![message.content isEqualToString:@"canceled"] &&
         ![message.content isEqualToString:@"timeout"] &&
         ![message.content isEqualToString:@"busy"]
         )) {
        [[[BMXClient sharedClient] chatService] ackMessageWithMsg:message];
    }
}

- (void)receiveRTCCallMessage:(BMXMessage *)message{
    if (self.accountActivityStopped) return;
    if (!message) {
        return;
    }
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.accountActivityStopped) return;
            [self receiveRTCCallMessage:message];
        });
        return;
    }
    long long roomId = message.config.getRTCRoomId;
    IMAcount *latestAccount = [IMAcountInfoStorage loadObject];
    if (latestAccount) {
        self.account = latestAccount;
    }
    long long myId = [self.account.usedId longLongValue];
    if (myId <= 0 && message.toId > 0) {
        myId = message.toId;
    }
    if (myId <= 0) {
        MAXLog(@"ignore rtc call message because myId is invalid, usedId:%@ toId:%lld", self.account.usedId, message.toId);
        return;
    }
    MAXLog(@"myId:%lld", myId);
    long long peerId = message.config.getRTCInitiator;
    // Ignore local outbound call message echoed on the same device, but allow
    // incoming RTC call messages from other devices under the same account.
    if (myId == peerId && ![message isReceiveMsg]){
        return;
    }
    NSString *pin = message.config.getRTCPin;
    NSString *callId = message.config.getRTCCallId;
    BOOL hasVideo = message.config.getRTCCallType == 1;
    if (callId.length == 0) {
        MAXLog(@"ignore rtc call message because callId is empty");
        return;
    }

    [self loadPersistedEndedCallsForUserId:myId];
    [self recoverInterruptedRTCCallForUserId:myId];
    if ([self shouldSuppressRTCCallMessage:message userId:myId]) {
        [self ackRTCCallMessage:message];
        return;
    }

    if ([[RTCEngineManager engineWithType:kMaxEngine] isOnCall]) {
        [self replyBusyWithCallId:callId myId:myId peerId:peerId];
        [self ackRTCCallMessage:message];
        return;
    }

    self.pendingRTCCalls[callId] = message;
    NSTimeInterval age = [self ageOfRTCMessage:message];
    NSTimeInterval delay = age > 2.0 ? kRTCOfflineCallDecisionDelay : kRTCLiveCallDecisionDelay;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (self.accountActivityStopped) return;
        BMXMessage *pendingMessage = self.pendingRTCCalls[callId];
        if (pendingMessage != message) {
            return;
        }
        [self.pendingRTCCalls removeObjectForKey:callId];
        if ([self shouldSuppressRTCCallMessage:message userId:myId]) {
            [self ackRTCCallMessage:message];
            return;
        }
        [self presentRTCCallMessage:message
                            roomId:roomId
                              myId:myId
                            peerId:peerId
                               pin:pin
                          hasVideo:hasVideo];
    });
}

- (void)presentRTCCallMessage:(BMXMessage *)message
                       roomId:(long long)roomId
                         myId:(long long)myId
                       peerId:(long long)peerId
                          pin:(NSString *)pin
                     hasVideo:(BOOL)hasVideo {
    if (self.accountActivityStopped) return;
    NSString *callId = message.config.getRTCCallId;
    [[[BMXClient sharedClient] rosterService] searchWithRosterId:peerId forceRefresh:NO completion:^(BMXRosterItem *bmxRosterItem, BMXError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.accountActivityStopped) return;
            if ([self shouldSuppressRTCCallMessage:message userId:myId]) {
                [self ackRTCCallMessage:message];
                return;
            }
            if ([[RTCEngineManager engineWithType:kMaxEngine] isOnCall]) {
                [self replyBusyWithCallId:callId myId:myId peerId:peerId];
                [self ackRTCCallMessage:message];
                return;
            }
            if (error) {
                MAXLog(@"search roster for incoming rtc failed, peerId:%lld error:%@", peerId, error.description);
            }

            CallViewController *videoCallViewController =
                [[CallViewController alloc] initForRoom:roomId
                                                 callId:callId
                                                   myId:myId
                                                 peerId:peerId
                                              messageId:message.msgId
                                                    pin:pin
                                               isCaller:NO
                                               hasVideo:hasVideo
                                          currentRoster:bmxRosterItem];
            [self.presentedRTCCallIds addObject:callId];
            videoCallViewController.modalTransitionStyle =  UIModalTransitionStyleCrossDissolve;
            videoCallViewController.modalPresentationStyle = UIModalPresentationFullScreen;
            [self presentViewController:videoCallViewController
                               animated:NO
                             completion:nil];
        });
    }];
}

- (long long)currentRTCUserIdForMessage:(BMXMessage *)message {
    IMAcount *latestAccount = [IMAcountInfoStorage loadObject];
    if (latestAccount) {
        self.account = latestAccount;
    }
    long long myId = [self.account.usedId longLongValue];
    if (myId <= 0 && message.toId > 0) {
        myId = message.toId;
    }
    return myId;
}

- (NSString *)endedCallsStorageKeyForUserId:(long long)userId {
    NSString *appId = [[BMXClient sharedClient] getSDKConfig].getAppID ?: @"";
    return [NSString stringWithFormat:@"%@.%@.%lld", kRTCEndedCallsStorageKeyPrefix, appId, userId];
}

- (NSTimeInterval)currentTimeMilliseconds {
    return NSDate.date.timeIntervalSince1970 * 1000.0;
}

- (NSTimeInterval)ageOfRTCMessage:(BMXMessage *)message {
    if (message.serverTimestamp <= 0) {
        return 0.0;
    }
    return MAX(0.0, ([self currentTimeMilliseconds] - message.serverTimestamp) / 1000.0);
}

- (void)loadPersistedEndedCallsForUserId:(long long)userId {
    if (userId <= 0) {
        return;
    }
    NSString *storageKey = [self endedCallsStorageKeyForUserId:userId];
    if ([self.loadedRTCEndedCallsStorageKey isEqualToString:storageKey]) {
        return;
    }
    self.loadedRTCEndedCallsStorageKey = storageKey;
    [self.hungUpCalls removeAllObjects];

    NSDictionary<NSString *, NSNumber *> *storedCalls = [[NSUserDefaults standardUserDefaults] dictionaryForKey:storageKey];
    NSTimeInterval now = [self currentTimeMilliseconds];
    NSMutableDictionary<NSString *, NSNumber *> *validCalls = [NSMutableDictionary dictionary];
    [storedCalls enumerateKeysAndObjectsUsingBlock:^(NSString *callId, NSNumber *timestamp, BOOL *stop) {
        if (callId.length > 0 && now - timestamp.doubleValue <= kRTCEndedCallRetentionInterval * 1000.0) {
            validCalls[callId] = timestamp;
            [self.hungUpCalls addObject:callId];
        }
    }];
    [[NSUserDefaults standardUserDefaults] setObject:validCalls forKey:storageKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

- (void)markRTCCallEnded:(NSString *)callId userId:(long long)userId {
    if (callId.length == 0 || userId <= 0) {
        return;
    }
    [self loadPersistedEndedCallsForUserId:userId];
    [self.hungUpCalls addObject:callId];
    [self.pendingRTCCalls removeObjectForKey:callId];

    NSString *storageKey = [self endedCallsStorageKeyForUserId:userId];
    NSMutableDictionary<NSString *, NSNumber *> *storedCalls = [[[NSUserDefaults standardUserDefaults] dictionaryForKey:storageKey] mutableCopy];
    if (!storedCalls) {
        storedCalls = [NSMutableDictionary dictionary];
    }
    storedCalls[callId] = @([self currentTimeMilliseconds]);
    [[NSUserDefaults standardUserDefaults] setObject:storedCalls forKey:storageKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

- (BOOL)shouldSuppressRTCCallMessage:(BMXMessage *)message userId:(long long)userId {
    NSString *callId = message.config.getRTCCallId;
    if ([self.hungUpCalls containsObject:callId] || [self.presentedRTCCallIds containsObject:callId]) {
        return YES;
    }
    if ([self ageOfRTCMessage:message] > kRTCCallValidityInterval) {
        [self markRTCCallEnded:callId userId:userId];
        return YES;
    }
    return NO;
}

- (void)ackRTCCallMessage:(BMXMessage *)message {
    if (message) {
        [[[BMXClient sharedClient] chatService] ackMessageWithMsg:message];
    }
}

- (void)recoverInterruptedRTCCallForUserId:(long long)userId {
    if (userId <= 0) {
        return;
    }
    NSDictionary *activeCall = [[NSUserDefaults standardUserDefaults] dictionaryForKey:kRTCActiveCallStorageKey];
    NSString *appId = [[BMXClient sharedClient] getSDKConfig].getAppID ?: @"";
    if ([activeCall[@"myId"] longLongValue] != userId ||
        ![activeCall[@"appId"] isEqualToString:appId]) {
        return;
    }

    NSString *callId = activeCall[@"callId"];
    NSString *state = activeCall[@"state"];
    NSTimeInterval startedAt = [activeCall[@"startedAt"] doubleValue];
    BOOL knownCallState = [state isEqualToString:@"connected"] || [state isEqualToString:@"ringing"];
    BOOL callStillOwnedByCurrentProcess = [self.presentedRTCCallIds containsObject:callId] ||
                                          [[RTCEngineManager engineWithType:kMaxEngine] isOnCall];
    if (!knownCallState || callStillOwnedByCurrentProcess) {
        return;
    }

    [self markRTCCallEnded:callId userId:userId];
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:kRTCActiveCallStorageKey];
    [[NSUserDefaults standardUserDefaults] synchronize];

    long long peerId = [activeCall[@"peerId"] longLongValue];
    if (callId.length == 0 || peerId <= 0) {
        return;
    }
    BMXMessageConfig *config = [BMXMessageConfig createMessageConfigWithMentionAll:NO];
    [config setRTCHangupInfo:callId peerDrop:YES];
    [config setPushMessageLocKey:@"call_ended_push"];
    NSString *content = [NSString stringWithFormat:@"%.0f", MAX(0.0, [self currentTimeMilliseconds] - startedAt)];
    long long seconds = [content longLongValue] / 1000;
    [config setPushMessageLocArgs:[NSString stringWithFormat:@"[\"%02lld:%02lld\"]", seconds / 60, seconds % 60]];
    BMXMessage *hangup = [BMXMessage createRTCMessageWithFrom:userId to:peerId type:BMXMessage_MessageType_Single conversationId:peerId content:content];
    hangup.config = config;
    [[[BMXClient sharedClient] rtcService] sendRTCMessageWithMsg:hangup completion:^(BMXError *error) {
        if (error) {
            MAXLog(@"send interrupted rtc hangup failed, callId:%@ error:%@", callId, error.description);
        }
    }];
}

- (void)replyBusyWithCallId:(NSString*)callId myId:(long long)myId peerId:(long long) peerId{
    // send rtc message
    BMXMessageConfig *config = [BMXMessageConfig createMessageConfigWithMentionAll: NO];
    [config setRTCHangupInfo:callId peerDrop:NO];
    NSString *content = @"busy"; //Caller canceled
    BMXMessage *msg = [BMXMessage createRTCMessageWithFrom:myId to:peerId type:BMXMessage_MessageType_Single conversationId:peerId content:content];
    [config setPushMessageLocKey:@"callee_busy"];

    msg.config = config;
    BMXRTCService *rtcService = [[BMXClient sharedClient] rtcService];
    if (rtcService) {
        [rtcService sendRTCMessageWithMsg:msg completion:^(BMXError *aError) {
        }];
    }
}

- (void)sendNewMessage:(BMXMessage *)message {
    if (self.accountActivityStopped) return;
    if (!message) {
        return;
    }
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.accountActivityStopped) return;
            [self sendNewMessage:message];
        });
        return;
    }
    
    long long conversationId = message.conversationId;
    BOOL hasConversation = NO;
    NSArray *temp = [self.conversatonList copy];
    for (BMXConversation *conversation in temp) {
        
        if (conversationId == conversation.conversationId) {
            hasConversation  = YES;
        }
    }
    if (!hasConversation) {
        BMXConversation_Type type;
        if (message.type == BMXMessage_MessageType_Single) {
            type = BMXConversation_Type_Single;
        } else {
            type = BMXConversation_Type_Group;
        }
        [[[BMXClient sharedClient] chatService] openConversationWithConversationId:conversationId type:type createIfNotExist:YES];
    }
    [self scheduleConversationListRefresh];
    if (self.conversatonList.count > 0) {
        [self.tipView removeFromSuperview];
    }
    
}

- (void)loadAllConversationDidFinished {
    if (self.accountActivityStopped) return;
    MAXLog(@"loadAllConversationDidFinished");
    [self scheduleConversationListRefresh];
}


#pragma mark - UITableViewDataSource
- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 68.f;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.conversatonList.count > 0 ? self.conversatonList.count : 0;
}

- (BOOL)isAtMeWithJson:(NSString *)json message:(BMXMessageObject *)message{
    IMAcount *im =  [IMAcountInfoStorage loadObject];

    NSDictionary *dic = [NSString dictionaryWithJsonString:json];
    if (dic == nil) {
        return NO;
    }
    NSArray *array = [NSArray arrayWithArray:dic[@"mentionList"]];
    for (NSString * idStr in array) {
        if ([idStr isEqualToString:im.usedId]) {
            return  YES;
        } else {
            return NO;
        }
    }
    return NO;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.row >= self.conversatonList.count) {
        return [RecentConversaionTableViewCell cellWithTableview:tableView];
    }

    BMXConversation *conversation = self.conversatonList[indexPath.row];

    RecentConversaionTableViewCell *cell = [RecentConversaionTableViewCell cellWithTableview:tableView];
    cell.separatorHidden = NO;
    UIColor *backgroundColor = [self isConversationPinned:conversation.conversationId]
        ? [UIColor colorWithWhite:0.96 alpha:1.0]
        : [UIColor whiteColor];
    cell.backgroundColor = backgroundColor;
    cell.contentView.backgroundColor = [UIColor clearColor];
    id row;
    @try {
        row = [self.rosters objectForKey:@(conversation.conversationId)];
    } @catch (NSException *exception) {
        MAXLog(@"indexPath.row :%ld exception:%@",(long)indexPath.row, exception.description);
    }
    if (row == nil){
        if (conversation.type == BMXConversation_Type_Group) {
            [[MAXAvatarManager sharedManager] showAvatarForGroup:nil
                                                         inImageView:cell.avatarImageView];
        } else {
            [[MAXAvatarManager sharedManager] prepareRosterAvatarImageView:cell.avatarImageView];
            cell.avatarImageView.image = [UIImage imageNamed:@"contact_placeholder"];
        }
        if (conversation.type == BMXConversation_Type_Single || conversation.type == BMXConversation_Type_System) {
            if (conversation.conversationId == 0) {
                [self.rosters setObject: [self getSystemProfile] forKey:@(0)];
            } else {
                NSNumber *rosterId = @(conversation.conversationId);
                if (![self.loadingRosterIds containsObject:rosterId]) {
                    [self.loadingRosterIds addObject:rosterId];
                    [[[BMXClient sharedClient] rosterService] searchWithRosterId:conversation.conversationId forceRefresh:NO completion:^(BMXRosterItem *bmxRosterItem, BMXError *error) {
                        dispatch_async(dispatch_get_main_queue(), ^{
                            if (self.accountActivityStopped) return;
                            [self.loadingRosterIds removeObject:rosterId];
                            if (!error && bmxRosterItem) {
                                [self.rosters setObject:bmxRosterItem forKey:@(bmxRosterItem.rosterId)];
                                [self reloadConversationRowWithConversationId:conversation.conversationId];
                            }
                        });
                    }];
                }
            }
        } else {
            NSNumber *groupId = @(conversation.conversationId);
            if (![self.loadingGroupIds containsObject:groupId]) {
                [self.loadingGroupIds addObject:groupId];
                [[[BMXClient sharedClient] groupService] searchWithGroupId:conversation.conversationId forceRefresh:NO completion:^(BMXGroup *res, BMXError *error) {
                    dispatch_async(dispatch_get_main_queue(), ^{
                        if (self.accountActivityStopped) return;
                        [self.loadingGroupIds removeObject:groupId];
                        if (!error && res) {
                            [self.rosters setObject:res forKey:@(res.groupId)];
                            [self reloadConversationRowWithConversationId:conversation.conversationId];
                        }
                    });
                }];
            }
        }
        cell.dotLabel.hidden = YES;
        return cell;
    }
    if ([NSStringFromClass([row class]) isEqualToString:@"BMXRosterItem"]) {
        BMXRosterItem *roster = nil;
        @try{
            roster = row;
        }@catch(NSException *exception) {
            MAXLog(@"indexPath.row :%ld exception:%@",(long)indexPath.row, exception.description);
        }
        if (roster && roster.rosterId == conversation.conversationId) {
            
            cell.titleLabel.text = [MAXUtils getRosterDisplayName:roster];
            [[MAXAvatarManager sharedManager] showAvatarForRoster:roster
                                                           inImageView:cell.avatarImageView];
            
        } else {
            cell.titleLabel.text = [NSString stringWithFormat:@"%lld", conversation.conversationId];
            [[MAXAvatarManager sharedManager] prepareRosterAvatarImageView:cell.avatarImageView];
            cell.avatarImageView.image = [UIImage imageNamed:@"contact_placeholder"];
        }
    } else if ([NSStringFromClass([row class]) isEqualToString:@"BMXGroup"]) {
        
        BMXGroup *group = row;
        if (group.groupId == conversation.conversationId) {
            
            cell.titleLabel.text = group.name != nil ? group.name : NSLocalizedString(@"No_name_for_now", @"暂无名字");
            [[MAXAvatarManager sharedManager] showAvatarForGroup:group
                                                          inImageView:cell.avatarImageView];
        }else {
            
            cell.titleLabel.text = [NSString stringWithFormat:@"%lld", conversation.conversationId];
            [[MAXAvatarManager sharedManager] showAvatarForGroup:nil
                                                         inImageView:cell.avatarImageView];
            
        }
    }  else if ([row isKindOfClass:[NSDictionary class]]) {
        NSDictionary *profile = row;
        cell.titleLabel.text = [NSString stringWithFormat:@"%@", profile[@"userName"]];
        [[MAXAvatarManager sharedManager] prepareRosterAvatarImageView:cell.avatarImageView];
        cell.avatarImageView.image = [UIImage imageNamed:@"systemAvater"];
        
    }
    
    cell.subtitleLabel.text = @"";
    BMXMessage *lastMsg = conversation.lastMsg;
    if ([lastMsg bmx_isCardMessage]) {
        NSString *summary = NSLocalizedString(@"Card_message_summary", @"[卡片消息]");
        for (BMXCardItem *item in [lastMsg bmx_cardContents]) {
            if (item.type != BMXCardItemTypeText) continue;
            NSString *text = [[item.text componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet]
                componentsJoinedByString:@" "];
            text = [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
            if (text.length > 0) summary = [NSString stringWithFormat:@"%@ %@", summary, text];
            break;
        }
        cell.subtitleLabel.text = summary;
    } else if (lastMsg.contentType == BMXMessage_ContentType_Text || (lastMsg.contentType == BMXMessage_ContentType_RTC&&[conversation.editMessage length]>0)) {
        cell.subtitleLabel.text = lastMsg.content;
    } else if (lastMsg.contentType == BMXMessage_ContentType_Image) {
        cell.subtitleLabel.text = @"[图片]";
    } else if (lastMsg.contentType == BMXMessage_ContentType_File) {
        cell.subtitleLabel.text = @"[文件]";
    } else if (lastMsg.contentType == BMXMessage_ContentType_Voice) {
        cell.subtitleLabel.text = @"[语音]";
    } else if (lastMsg.contentType == BMXMessage_ContentType_Location) {
        cell.subtitleLabel.text = @"[位置]";
    } else if (lastMsg.contentType == BMXMessage_ContentType_Video) {
        cell.subtitleLabel.text = @"[视频]";
    } else if (lastMsg.contentType == BMXMessage_ContentType_RTC) {
        BMXMessage *message = lastMsg;
        if ([message.config.getRTCAction isEqualToString: @"record"]) {
            cell.subtitleLabel.text = @"[通话]";
            BOOL isFrom = message.fromId == [self.account.usedId longLongValue] ;
            if ([message.content isEqualToString:@"rejected"]) {
                if (!isFrom) {
                    cell.subtitleLabel.text = NSLocalizedString(@"call_rejected", @"通话已拒绝");
                }else{
                    cell.subtitleLabel.text = NSLocalizedString(@"call_rejected_by_callee", @"通话已被对方拒绝");
                }
            } else if ([message.content isEqualToString:@"canceled"]) {
                if (isFrom) {
                    cell.subtitleLabel.text = NSLocalizedString(@"call_canceled", @"通话已取消");
                }else{
                    cell.subtitleLabel.text = NSLocalizedString(@"call_canceled_by_caller", @"通话已被对方取消");
                }
            } else if ([message.content isEqualToString:@"timeout"]) {
                if (isFrom) {
                    cell.subtitleLabel.text = NSLocalizedString(@"callee_not_responding", @"对方未应答");
                }else{
                    cell.subtitleLabel.text = NSLocalizedString(@"call_not_responding", @"未应答");
                }
            } else if ([message.content isEqualToString:@"busy"]) {
                if (!isFrom) {
                    cell.subtitleLabel.text = NSLocalizedString(@"call_busy", @"忙线未接听");
                }else{
                    cell.subtitleLabel.text = NSLocalizedString(@"callee_busy", @"对方忙");
                }
            } else{
                int sec = [message.content intValue]/1000;
                NSString *format = message.config.isPeerDrop?
                NSLocalizedString(@"call_ended", @"通话中断：%02d:%02d"):
                NSLocalizedString(@"call_duration", @"通话时长：%02d:%02d");
                cell.subtitleLabel.text = [NSString stringWithFormat:format, sec/60, sec%60];
            }
        }
    }
    
    if ([conversation.editMessage length]) {
        cell.subtitleLabel.text = [NSString stringWithFormat:@"[草稿] %@", conversation.editMessage];
    }
    
    if (lastMsg.serverTimestamp > 0) {
        cell.timeLabel.hidden = NO;
        NSString *date = [NSString stringWithFormat:@"%lld", lastMsg.serverTimestamp];
        cell.timeLabel.text = [LHTools dayStringOnConversationListWithDate:date];
    } else {
        cell.timeLabel.hidden = YES;
    }
    int unreadNumber = [conversation unreadNumber];
    NSString * t = [NSString stringWithFormat:@"%ld",(long)unreadNumber];
    cell.dotView.hidden = YES;
    cell.dotLabel.hidden = unreadNumber <= 0;
    cell.dotLabel.text  = t;
        
    if (conversation.type == BMXConversation_Type_Group) {
        BMXGroup *group = row;
        if ([NSStringFromClass(group.class) isEqualToString:@"BMXGroup"]) {
            if (group.msgMuteMode == BMXGroup_MsgMuteMode_MuteNotification) {
                cell.dotLabel.hidden = YES;
                if ([conversation unreadNumber] > 0) {
                    cell.dotView.hidden = NO;
                }
            }
        }
    } else if (conversation.type == BMXConversation_Type_Single){
        BMXRosterItem *roster = row;
        if ([NSStringFromClass(roster.class) isEqualToString:@"BMXRosterItem"]) {
            if (roster.isMuteNotification == YES) {
                cell.dotLabel.hidden = YES;
                if ([conversation unreadNumber] > 0) {
                    cell.dotView.hidden = NO;
                }
            }
        }
    }
    return cell;
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return YES;
}

- (void)tableView:(UITableView *)tableView
commitEditingStyle:(UITableViewCellEditingStyle)editingStyle
forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle == UITableViewCellEditingStyleDelete) {
        if (indexPath.row >= self.conversatonList.count) {
            [self.tableview reloadData];
            return;
        }
        BMXConversation *conversation = self.conversatonList[indexPath.row];
        [self removeconversation:conversation];
        MAXLog(@"删除动作");
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForDeleteConfirmationButtonForRowAtIndexPath:(NSIndexPath *)indexPath {
    return NSLocalizedString(@"Delete", @"删除");
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView
trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath API_AVAILABLE(ios(11.0)) {
    if (indexPath.row >= self.conversatonList.count) {
        return nil;
    }

    BMXConversation *conversation = self.conversatonList[indexPath.row];
    BOOL pinned = [self isConversationPinned:conversation.conversationId];
    __weak typeof(self) weakSelf = self;
    UIContextualAction *pinAction =
        [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal
                                                title:pinned ? NSLocalizedString(@"Unpin", @"取消置顶")
                                                             : NSLocalizedString(@"Pin", @"置顶")
                                              handler:^(__kindof UIContextualAction *action, __kindof UIView *sourceView, void (^completionHandler)(BOOL)) {
        [weakSelf updatePinStateForConversation:conversation pinned:!pinned];
        completionHandler(YES);
    }];
    pinAction.backgroundColor = [UIColor colorWithRed:0.95 green:0.62 blue:0.16 alpha:1.0];

    UIContextualAction *deleteAction =
        [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive
                                                title:NSLocalizedString(@"Delete", @"删除")
                                              handler:^(__kindof UIContextualAction *action, __kindof UIView *sourceView, void (^completionHandler)(BOOL)) {
        [weakSelf removeconversation:conversation];
        completionHandler(YES);
    }];
    UISwipeActionsConfiguration *configuration =
        [UISwipeActionsConfiguration configurationWithActions:@[deleteAction, pinAction]];
    configuration.performsFirstActionWithFullSwipe = YES;
    return configuration;
}

- (void)removeconversation:(BMXConversation *)conversation {
    [[[BMXClient sharedClient] chatService] deleteConversationWithConversationId:conversation.conversationId];
    [self.conversatonList removeObject:conversation];
    [self.tableview reloadData];
}

- (void)conversationDidDeletedConversationId:(NSInteger)conversationId error:(BMXError *)error {
    if (self.accountActivityStopped) return;
    MAXLog(@"会话已被删除");
}

- (void)chatVCDidSelectReturnButton {
    [self.tableview reloadData];
}
- (void)conversationTotalCountChanged:(NSInteger)unreadCount {
    if (self.accountActivityStopped) return;
    
    [self showUnReadNumber:(int)unreadCount];
}
#pragma mark - UITableViewDelegate
- (void)tableView:(UITableView *)tableView didHighlightRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.row == 0) {
        return;
    }
    NSIndexPath *previousIndexPath = [NSIndexPath indexPathForRow:indexPath.row - 1
                                                       inSection:indexPath.section];
    RecentConversaionTableViewCell *previousCell = [tableView cellForRowAtIndexPath:previousIndexPath];
    previousCell.separatorHidden = YES;
}

- (void)tableView:(UITableView *)tableView didUnhighlightRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.row == 0) {
        return;
    }
    NSIndexPath *previousIndexPath = [NSIndexPath indexPathForRow:indexPath.row - 1
                                                       inSection:indexPath.section];
    RecentConversaionTableViewCell *previousCell = [tableView cellForRowAtIndexPath:previousIndexPath];
    previousCell.separatorHidden = NO;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.row >= self.conversatonList.count) {
        [self.tableview reloadData];
        return;
    }
    BMXConversation *conversation = self.conversatonList[indexPath.row];
    CFAbsoluteTime startedAt = CFAbsoluteTimeGetCurrent();
    MAXLog(@"[ChatOpen] selected conversationId=%lld", conversation.conversationId);
    LHChatVC *chatVC;
    id row;
    @try {
        row = [self.rosters objectForKey:@(conversation.conversationId)];
    } @catch (NSException *exception) {
        MAXLog(@"indexPath.row :%ld exception:%@",(long)indexPath.row, exception.description);
    }
    if (!row){
        MAXLog(@"[ChatOpen] skipped conversationId=%lld reason=missing_profile", conversation.conversationId);
        return;
    }

    RecentConversaionTableViewCell *cell = [tableView cellForRowAtIndexPath:indexPath];
    cell.dotView.hidden = YES;
    cell.dotLabel.hidden = YES;
    BOOL hadUnreadMessages = conversation.unreadNumber > 0;
    if (hadUnreadMessages) {
        // Local unread state must not depend on the server read-report round trip.
        __weak typeof(self) weakSelf = self;
        [conversation setAllMessagesReadWithCompletion:^(BMXError *error) {
            if (error) {
                MAXLog(@"[ChatOpen] clear unread failed conversationId=%lld error=%ld",
                       conversation.conversationId, (long)error.errorCode);
            }
            [weakSelf reloadConversationRowWithConversationId:conversation.conversationId];
        }];
    }
    if ([NSStringFromClass([row class]) isEqualToString:@"BMXRosterItem"]) {
        BMXRosterItem *roster = row;
        chatVC = [[LHChatVC alloc] initWithRoster:roster messageType:BMXMessage_MessageType_Single];


        chatVC.delegate = self;
        [chatVC setHidesBottomBarWhenPushed:YES];
        if (@available(iOS 26.0, *)) {
            self.tabBarController.tabBar.hidden = YES;
        }
        MAXLog(@"[ChatOpen] before_push conversationId=%lld elapsedMs=%.0f", conversation.conversationId,
               (CFAbsoluteTimeGetCurrent() - startedAt) * 1000);
        [self.navigationController pushViewController:chatVC animated:YES];
        MAXLog(@"[ChatOpen] after_push conversationId=%lld elapsedMs=%.0f", conversation.conversationId,
               (CFAbsoluteTimeGetCurrent() - startedAt) * 1000);
    } else if ([NSStringFromClass([row class]) isEqualToString:@"BMXGroup"]) {

        BMXGroup *group = row;
        chatVC = [[LHChatVC alloc] initWithGroupChat:(BMXGroup *)group messageType:BMXMessage_MessageType_Group];

        if (hadUnreadMessages) {

            // Resolving the last message and reporting reads must not delay navigation.
            dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
                BMXMessage *lastMsg = conversation.lastMsg;
                if (lastMsg) {
                    [[[BMXClient sharedClient] chatService] readAllMessageWithMsg:lastMsg completion:nil];
                }
            });
            cell.dotLabel.hidden = YES;
        }

        chatVC.delegate = self;
        [chatVC setHidesBottomBarWhenPushed:YES];
        if (@available(iOS 26.0, *)) {
            self.tabBarController.tabBar.hidden = YES;
        }
        MAXLog(@"[ChatOpen] before_push conversationId=%lld elapsedMs=%.0f", conversation.conversationId,
               (CFAbsoluteTimeGetCurrent() - startedAt) * 1000);
        [self.navigationController pushViewController:chatVC animated:YES];
        MAXLog(@"[ChatOpen] after_push conversationId=%lld elapsedMs=%.0f", conversation.conversationId,
               (CFAbsoluteTimeGetCurrent() - startedAt) * 1000);
    } else if ([row isKindOfClass:[NSDictionary class]]) {
        chatVC = [[LHChatVC alloc] initWithConversationId:conversation.conversationId messageType:BMXMessage_MessageType_Single];
        chatVC.delegate = self;
        [chatVC setHidesBottomBarWhenPushed:YES];
        if (@available(iOS 26.0, *)) {
            self.tabBarController.tabBar.hidden = YES;
        }
        MAXLog(@"[ChatOpen] before_push conversationId=%lld elapsedMs=%.0f", conversation.conversationId,
               (CFAbsoluteTimeGetCurrent() - startedAt) * 1000);
        [self.navigationController pushViewController:chatVC animated:YES];
        MAXLog(@"[ChatOpen] after_push conversationId=%lld elapsedMs=%.0f", conversation.conversationId,
               (CFAbsoluteTimeGetCurrent() - startedAt) * 1000);
    } else {
        [HQCustomToast showDialog:NSLocalizedString(@"Unable_to_access_conversation_profile", @"无法获取会话资料") time:1.0f];
        BMXMessage_MessageType messageType = BMXMessage_MessageType_Single;
        if (conversation.type == BMXConversation_Type_Group) {
            messageType = BMXMessage_MessageType_Group;
        }
        chatVC = [[LHChatVC alloc] initWithConversationId:conversation.conversationId messageType:messageType];


        chatVC.delegate = self;
        [chatVC setHidesBottomBarWhenPushed:YES];
        if (@available(iOS 26.0, *)) {
            self.tabBarController.tabBar.hidden = YES;
        }
        MAXLog(@"[ChatOpen] before_push conversationId=%lld elapsedMs=%.0f", conversation.conversationId,
               (CFAbsoluteTimeGetCurrent() - startedAt) * 1000);
        [self.navigationController pushViewController:chatVC animated:YES];
        MAXLog(@"[ChatOpen] after_push conversationId=%lld elapsedMs=%.0f", conversation.conversationId,
               (CFAbsoluteTimeGetCurrent() - startedAt) * 1000);
    }
}

- (void)clickScanButton:(UIButton *)button {
    ScanViewController *vc = [[ScanViewController alloc] init];
    vc.hidesBottomBarWhenPushed = YES;
    [self.navigationController pushViewController:vc animated: YES];
}

- (void)clickSearchButton:(UIButton *)button {
    [self pushTosearhViewController];
}

- (UITableView *)tableview {
    if (!_tableview) {
        _tableview = [[UITableView alloc] initWithFrame:self.view.bounds
                                                  style:UITableViewStylePlain];
        
        CGFloat navh = kNavBarHeight;
        if (MAXIsFullScreen) {
            navh  = kNavBarHeight + 20;
        }
        CGFloat height = MAXScreenH - navh - 36;
        if (@available(iOS 26.0, *)) {
            height = MAXScreenH - navh;
        }
        _tableview.frame = CGRectMake(0, navh , MAXScreenW, height);
        _tableview.delegate = self;
        _tableview.dataSource = self;
        _tableview.separatorStyle = UITableViewCellSeparatorStyleNone;
        [self.view addSubview:_tableview];
    }
    return _tableview;
}

- (void)chatTabBarDoubleClick {
    [self scrollToLastUnread: NO];
}

//滑动到未读会话
- (void)scrollToLastUnread:(BOOL)animated {
    NSInteger s = [self.tableview numberOfSections];  //有多少组
    if (s<1) return;  //无数据时不执行 要不会crash
    NSInteger r = [self.tableview numberOfRowsInSection:s-1]; //最后一组有多少行
    if (r<1) return;
    for (int j = 0; j < r; j++) {
        BMXConversation *conversation = self.conversatonList[j];
        if (conversation.unreadNumber > 0) {
            NSIndexPath *ip = [NSIndexPath indexPathForRow:j inSection:s-1];
            [self.tableview scrollToRowAtIndexPath:ip atScrollPosition:UITableViewScrollPositionTop animated:animated];
        }
    }
}

- (void)setUpNavItem{
    [self setMainNavigationBarTitle:NSLocalizedString(@"Maximtop", @"蓝莺IM")];
    
    UIImage *scanImage = [UIImage imageNamed:@"scanbutton"];
    UIButton *scanButton = [UIButton buttonWithType:UIButtonTypeCustom];
    [self.navigationBar addSubview:scanButton];
    [scanButton setImage:scanImage forState:UIControlStateNormal];
    scanButton.frame = CGRectMake(MAXScreenW - 10 - 30, NavHeight - 5 -30, 30, 30);
    [scanButton addTarget:self action:@selector(clickScanButton:) forControlEvents:UIControlEventTouchUpInside];
    
    UIImage *searchImage = [UIImage imageNamed:@"search"];
    UIButton *searchButton = [UIButton buttonWithType:UIButtonTypeCustom];
    [self.navigationBar addSubview:searchButton];
    [searchButton setImage:searchImage forState:UIControlStateNormal];
    searchButton.frame = CGRectMake(MAXScreenW - 10 - 30 - 5 -30, NavHeight - 5 -30, 30, 30);
    [searchButton addTarget:self action:@selector(clickSearchButton:) forControlEvents:UIControlEventTouchUpInside];

    
}

- (NSArray<BMXConversation *> *)conversatonList {
    if (_conversatonList == nil) {
        _conversatonList = [NSMutableArray array];
    }
    return _conversatonList;
}

- (NSMutableDictionary *) indexOfConversationId{
    if (_indexOfConversationId == nil) {
        _indexOfConversationId = [NSMutableDictionary dictionary];
    }
    return _indexOfConversationId;
}

- (NSCache *)rosters{
    if (!_rosters) {
        _rosters = [NSMutableDictionary dictionary];
      }
      return _rosters;
}

- (NSMutableSet<NSNumber *> *)loadingRosterIds {
    if (!_loadingRosterIds) {
        _loadingRosterIds = [NSMutableSet set];
    }
    return _loadingRosterIds;
}

- (NSMutableSet<NSNumber *> *)loadingGroupIds {
    if (!_loadingGroupIds) {
        _loadingGroupIds = [NSMutableSet set];
    }
    return _loadingGroupIds;
}

- (NSString *)compareCurrentTime:(NSTimeInterval)currentDate
                    comepareDate:(NSTimeInterval)comepareDate{
    
    NSTimeInterval  timeInterval = currentDate - comepareDate;
    if (timeInterval < 0) {
        timeInterval = -timeInterval;
    }
    long temp = 0;
    NSString *result;
    if (timeInterval < 60) {
        result = [NSString stringWithFormat:NSLocalizedString(@"Just_now", @"刚刚")];
    }else if((temp = timeInterval/60) < 60){
        result = [NSString stringWithFormat:NSLocalizedString(@"nminutes_ago", @"%ld分钟前"),temp];
    }else if((temp/60) < 24){
        
        NSDate *messageDate = [NSDate dateWithTimeIntervalSince1970:comepareDate];
        NSDateFormatter * df = [[NSDateFormatter alloc]init];
        [df setDateFormat:@"hh:mm aa"];
        [df setTimeZone:[NSTimeZone timeZoneForSecondsFromGMT:8*3600]];
        result = [df stringFromDate:messageDate];;
    }else {
        NSDate *messageDate = [NSDate dateWithTimeIntervalSince1970:comepareDate];
        NSDateFormatter * df = [[NSDateFormatter alloc]init];
        [df setDateFormat:@"MM-dd hh:mm"];
        [df setTimeZone:[NSTimeZone timeZoneForSecondsFromGMT:8*3600]];
        result = [df stringFromDate:messageDate];;
    }
    return  result;
}

- (MaxEmptyTipView *)tipView {
    
    if (!_tipView) {
        
        CGFloat navh = kNavBarHeight;
        if (MAXIsFullScreen) {
            navh  = kNavBarHeight + 24;
        }
        _tipView = [[MaxEmptyTipView alloc] initWithFrame:CGRectMake(0, navh + 1 , MAXScreenW, MAXScreenH - navh - 37) type:MaxEmptyTipTypeCommonBlank];
    }
    return _tipView;
}

- (void)stopAccountActivity {
    [self p_traceAccountSwitch:[NSString stringWithFormat:@"list.stop.begin stopped=%d", self.accountActivityStopped]];
    NSAssert(NSThread.isMainThread, @"Account page cleanup must run on the main thread");
    if (self.accountActivityStopped) return;
    self.accountActivityStopped = YES;
    [self.timer invalidate];
    self.timer = nil;
    if (self.refreshConversationsTimer) {
        dispatch_source_cancel(self.refreshConversationsTimer);
        self.refreshConversationsTimer = nil;
    }
    [self p_cancelNetworkDisconnectHint];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [[[BMXClient sharedClient] chatService] removeChatListener:self];
    [[[BMXClient sharedClient] rtcService] removeDelegate:self];
    [self.pendingRTCCalls removeAllObjects];
    self.conversationRefreshScheduled = NO;
    self.conversationRefreshPending = NO;
    self.conversationRefreshInFlight = NO;
    [self p_traceAccountSwitch:@"list.stop.end"];
}

- (void)dealloc {
    MAXLog(@"[AccountSwitchTrace] list.dealloc page=%p", self);
    if (_timer){
        [_timer invalidate];
        _timer  = nil;
    }
    if (_refreshConversationsTimer) dispatch_source_cancel(_refreshConversationsTimer);
    if (_networkDisconnectHintTimer) dispatch_source_cancel(_networkDisconnectHintTimer);
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

@end
