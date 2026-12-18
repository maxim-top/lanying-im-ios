//
//  ContactListViewController.m
//  MaxIM
//
//  Created by hyt on 2018/11/17.
//  Copyright © 2018年 hyt. All rights reserved.
//

#import "ContactListViewController.h"
#import "BMXError+Description.h"
#import "RosterSearchViewController.h"
#import "RosterDetailViewController.h"
#import "ImageTitleBasicTableViewCell.h"
#import "LHChatVC.h"
#import "UIViewController+CustomNavigationBar.h"
#import <floo-ios/floo_proxy.h>

#import "GroupListTableViewAdapter.h"
#import "GroupCreateViewController.h"
#import "GroupInviteViewController.h"
#import "SupportStaffApi.h"
#import "MenuView.h"
#import "UIControl+Category.h"
#import "ScanViewController.h"
#import "JoinGroupViewController.h"
#import "GroupCreateViewController.h"
#import "MenuViewManager.h"
#import "MaxEmptyTipView.h"
#import "AppIDManager.h"
#import "SupportsStorage.h"
#import "MAXUtils.h"
#import "MJRefresh.h"
#import "IMAcount.h"
#import "IMAcountInfoStorage.h"
#import "LHChatWebBrowserController.h"

// Each tab owns its refresh state; all updates occur on the main queue.
@interface MAXContactListLoadState : NSObject
@property (nonatomic) BOOL loaded;
@property (nonatomic) BOOL inFlight;
@property (nonatomic) BOOL pending;
@property (nonatomic) BOOL manual;
@property (nonatomic) NSTimeInterval lastSuccess;
@end
@implementation MAXContactListLoadState
@end

@interface ContactListViewController ()<UITableViewDelegate,
                                        UITableViewDataSource,
                                        BMXRosterServiceProtocol,
                                        MenuViewDeleagte,
                                        UITextFieldDelegate>

@property (nonatomic, strong) MAXContactListLoadState *rosterLoadState;
@property (nonatomic, strong) MAXContactListLoadState *groupLoadState;
@property (nonatomic, copy) NSString *listAccountKey;
@property (nonatomic) BOOL accountActivityStopped;
@property (nonatomic, strong) UITableView *rosterListTableView;
@property (nonatomic, strong) UITableView *groupListTableView;
@property (nonatomic, strong) UITableView *supportListTableView;
@property (nonatomic, strong) UIView *webPageContainerView;
@property (nonatomic, strong) LHChatWebBrowserController *webBrowserVC;
@property (nonatomic, strong) UIView *webAddressBarView;
@property (nonatomic, strong) UITextField *webAddressTextField;
@property (nonatomic, strong) UIButton *webBackButton;
@property (nonatomic, copy)   NSString *customPageURL;
@property (nonatomic, assign) BOOL shouldShowCustomPageTab;
@property (nonatomic, assign) BOOL isWebAddressBarVisible;
@property (nonatomic, assign) CGFloat segmentWidth;
@property (nonatomic, strong) NSArray<NSNumber *> *segmentTextWidths;

@property (nonatomic, strong) NSArray<BMXGroup *> *groupArray;
@property (nonatomic, strong) NSArray *groupTableviewCellArray;

@property (nonatomic, strong) NSArray *rosterArray;
@property (nonatomic, strong) NSArray *rosterIdArray;
@property (nonatomic, strong) NSArray *actionArray;
@property (nonatomic, strong) NSArray *keyArray;

@property (nonatomic,assign) NSInteger tag;
@property (nonatomic, strong) UIView *selectView;
@property (nonatomic, strong) UIView *navSepLine;

@property (nonatomic, strong) NSArray *supportArray;
@property (nonatomic, strong) MenuViewManager *menuViewManager;

@property (nonatomic, strong) MaxEmptyTipView *tipView;
@property (nonatomic,assign) CGFloat height;
@property (nonatomic, assign) BOOL supportLoadFailed;

@end

@implementation ContactListViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    if (self.accountActivityStopped) return;
    self.tag = 0;
    self.rosterLoadState = [MAXContactListLoadState new];
    self.groupLoadState = [MAXContactListLoadState new];
    self.listAccountKey = [self currentListAccountKey];
    
    self.height = MAXScreenH - NavHeight- 36;
    if (@available(iOS 26.0, *)) {
        self.height = MAXScreenH - NavHeight;
    }
    NSString *customPageConfigValue = [MAXUtils getAppConfigStringFromLocal:@"custom_page"];
    self.shouldShowCustomPageTab = [MAXUtils shouldShowCustomPageWithConfigValue:customPageConfigValue];

    [self setUpNavItem];
    [self selectView];
    [self rosterListTableView];
    [self actionArray];
    [self.rosterListTableView reloadData];
    
    
    [self configSupportData];
    
    [[[BMXClient sharedClient] rosterService] addRosterListener:self];
    
    [self setNotifications];

}

- (void)stopAccountActivity {
    self.accountActivityStopped = YES;
    [[[BMXClient sharedClient] rosterService] removeRosterListener:self];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    self.rosterArray = nil;
    self.groupArray = nil;
    _rosterListTableView.tableFooterView = nil;
    _groupListTableView.tableFooterView = nil;
    [_rosterListTableView reloadData];
    [_groupListTableView reloadData];
    [_rosterListTableView.mj_header endRefreshing];
    [_groupListTableView.mj_header endRefreshing];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self updateWebAddressBarLayoutAnimated:NO];
}

- (void)hideMenu {
    [self.menuViewManager hide];
}

- (void)configSupportData {
    [self getSupportData];
}

- (void)showSupportTipView {
    self.supportLoadFailed = YES;
    self.supportArray = @[];
    [self.supportListTableView reloadData];
    if (self.tag == 2 && !self.tipView.superview) {
        [self.view insertSubview:self.tipView aboveSubview:self.supportListTableView];
    }
}

- (void)hideSupportTipView {
    self.supportLoadFailed = NO;
    if (self.tag == 2) {
        [self.tipView removeFromSuperview];
    }
}

- (void)getSupportListProfileWithArray:(NSArray *)arr{
    ListOfLongLong * idList = [[ListOfLongLong alloc] init];
    for (NSDictionary *dic in arr) {
        NSString *str = [NSString stringWithFormat:@"%@", dic[@"user_id"]];
        long long rosterId = [str longLongValue];
        [idList addWithX: &rosterId];
    }
    [self getSupportListProfileWithList: idList];
}

- (void)getSupportData {
    SupportStaffApi *api  = [[SupportStaffApi alloc] init];
    [api startWithSuccessBlock:^(ApiResult * _Nullable result) {
        if (result.isOK) {
            [SupportsStorage saveObject:result.resultData];
            NSArray *arr = result.resultData;
            [self getSupportListProfileWithArray:arr];
        } else {
            MAXLog(@"getSupportData failed.");
            [self showSupportTipView];
        }
    } failureBlock:^(NSError * _Nullable error) {
        [HQCustomToast showNetworkError];
        [self showSupportTipView];
    }];
}

- (void)getSupportListProfileWithList:(ListOfLongLong *)idList {
    [[[BMXClient sharedClient] rosterService] searchWithRosterIdList:idList forceRefresh:NO completion:^(BMXRosterItemList *list, BMXError *error) {
        if (!error) {
            NSMutableArray *arr = [[NSMutableArray alloc] init];
            unsigned long sz = list.size;
            MAXLog(@"%lu", sz);
            for (int i=0; i<sz; i++) {
                [arr addObject:[list get:i]];
            }
            self.supportArray = [NSArray arrayWithArray:arr];
            [self.supportListTableView reloadData];
            [self hideSupportTipView];
        } else {
            [self showSupportTipView];
        }
    }];
}

- (void)contactRefreshIfNeededToast:(BOOL)isNeed {
    if (self.accountActivityStopped) return;
    [self loadViewIfNeeded];
    // The legacy argument no longer controls a global blocking spinner.
    if (self.tag == 1) [self getGroupTableViewDatasource];
    else if (self.tag == 0) [self getAllRoster:NO];
}

- (NSString *)currentListAccountKey {
    IMAcount *account = [IMAcountInfoStorage loadObject];
    if (!account.isLogin) return nil;
    return [NSString stringWithFormat:@"%@:%@", account.appid ?: @"", account.usedId ?: @""];
}

- (BOOL)canApplyListResult {
    return !self.accountActivityStopped && [self.listAccountKey isEqualToString:[self currentListAccountKey]];
}

- (void)requestList:(BOOL)isGroup forceRefresh:(BOOL)force completion:(void (^)(NSArray *, BMXError *))completion {
    if (isGroup) {
        [[[BMXClient sharedClient] groupService] get:force completion:^(BMXGroupList *list, BMXError *error) {
            if (![self canApplyListResult]) return;
            NSMutableArray *items = [NSMutableArray array];
            if (!error) {
                for (int i = 0; i < list.size; i++) {
                    BMXGroup *group = [list get:i];
                    if (group.groupStatus != BMXGroup_GroupStatus_Destroyed && group.isMember) [items addObject:group];
                }
            }
            completion(items, error);
        }];
    } else {
        [[[BMXClient sharedClient] rosterService] get:force completion:^(ListOfLongLong *ids, BMXError *error) {
            if (![self canApplyListResult]) return;
            if (error || ids.size == 0) { completion(@[], error); return; }
            [[[BMXClient sharedClient] rosterService] searchWithRosterIdList:ids forceRefresh:force completion:^(BMXRosterItemList *list, BMXError *error) {
                if (![self canApplyListResult]) return;
                NSMutableArray *items = [NSMutableArray array];
                if (!error) {
                    for (int i = 0; i < list.size; i++) {
                        BMXRosterItem *item = [list get:i];
                        if (item.relation == BMXRosterItem_RosterRelation_Friend) [items addObject:item];
                    }
                }
                completion(items, error);
            }];
        }];
    }
}

- (void)applyList:(NSArray *)items isGroup:(BOOL)isGroup {
    if (![self canApplyListResult]) return;
    if (isGroup) self.groupArray = items;
    else self.rosterArray = items;
    UITableView *table = isGroup ? self.groupListTableView : self.rosterListTableView;
    table.tableFooterView = nil;
    [table reloadData];
}

- (void)refreshList:(BOOL)isGroup force:(BOOL)force manual:(BOOL)manual {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self refreshList:isGroup force:force manual:manual]; });
        return;
    }
    if (![self canApplyListResult]) return;
    MAXContactListLoadState *state = isGroup ? self.groupLoadState : self.rosterLoadState;
    if (state.inFlight) {
        state.manual |= manual;
        state.pending |= force;
        return;
    }
    if (!force && state.lastSuccess > 0 && NSProcessInfo.processInfo.systemUptime - state.lastSuccess < 30.0) return;
    state.inFlight = YES;
    state.manual = manual;
    UITableView *table = isGroup ? self.groupListTableView : self.rosterListTableView;
    if (!state.loaded && !manual) {
        UIActivityIndicatorView *indicator = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
        indicator.frame = CGRectMake(0, 0, table.bounds.size.width, 44);
        table.tableFooterView = indicator;
        [indicator startAnimating];
    }
    void (^fetchServer)(void) = ^{
        if (![self canApplyListResult]) return;
        [self requestList:isGroup forceRefresh:YES completion:^(NSArray *items, BMXError *error) {
            if (![self canApplyListResult]) return;
            if (!error) {
                [self applyList:items isGroup:isGroup];
                state.loaded = YES;
                state.lastSuccess = NSProcessInfo.processInfo.systemUptime;
            }
            state.inFlight = NO;
            table.tableFooterView = nil;
            [table.mj_header endRefreshing];
            if (error && state.manual) [HQCustomToast showDialog:error.localizedDescription];
            state.manual = NO;
            if (state.pending) {
                state.pending = NO;
                [self refreshList:isGroup force:YES manual:NO];
            }
        }];
    };
    if (!state.loaded) {
        [self requestList:isGroup forceRefresh:NO completion:^(NSArray *items, BMXError *error) {
            if (![self canApplyListResult]) return;
            if (!error) {
                [self applyList:items isGroup:isGroup];
                state.loaded = YES;
            }
            fetchServer();
        }];
    } else {
        fetchServer();
    }
}

#pragma mark - Manager
// 同意好友申请
- (void)acceptApplication:(NSInteger)rosterId {
    [[[BMXClient sharedClient] rosterService] acceptWithRosterId:rosterId completion:^(BMXError *error) {
        MAXLog(@"%@", [error description]);
    }];
}

// Explicit changes bypass the tab-switch throttle; ordinary tab visits do not.
- (void)getAllRoster:(BOOL)forceRefresh {
    [self refreshList:NO force:forceRefresh manual:NO];
}

- (void)getAllRosterForceRefresh {
    [self getAllRoster:YES];
}

// 删除好友
-  (void)removeRoster:(NSInteger)rosterId {
    MAXLog(@"删除好友");
    [[[BMXClient sharedClient] rosterService] removeWithRosterId:rosterId completion:^(BMXError *error) {
        [self getAllRoster: YES];
    }];
}

// 拒绝加好友申请
- (void)declineRosterById:(NSInteger)roster reason:(NSString *)reason {
    [[[BMXClient sharedClient] rosterService] declineWithRosterId:roster reason:reason completion:^(BMXError *error) {
        
    }];
}

#pragma mark - listener
// 用户B同意用户A的加好友请求后，用户A会收到这个回调
- (void)friendAddedByUser:(long long)userId {
    [self getAllRoster:YES];
     MAXLog(@"对方%lld同意好友的请求", userId);
}

// 用户B申请加A为好友后，用户A会收到这个回调
- (void)friendDidRecivedAppliedFromUser:(long long)userId message:(NSString *)message {
    MAXLog(@"收到%lld添加好友的请求", userId);
}

// 用户B拒绝用户A的加好友请求后，用户A会收到这个回调
- (void)friendDidApplicationDeclinedFromUser:(long long)userId reson:(NSString *)reason {
    
}

//  用户B删除与用户A的好友关系后，用户A会收到这个回调
- (void)friendRemovedByUser:(long long)userId {
    [self getAllRoster:YES];
    
}

//  用户B同意用户A的加好友请求后，用户A会收到这个回调
- (void)friendDidApplicationAcceptedFromUser:(long long)userId {
    [self getAllRoster:YES];
    
}

- (void)addFriend {
    RosterSearchViewController *vc = [[RosterSearchViewController alloc] init];
    vc.hidesBottomBarWhenPushed = YES;
    [vc setHidesBottomBarWhenPushed:YES];
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)joinGroup {
    JoinGroupViewController *vc = [[JoinGroupViewController alloc] init];
    vc.hidesBottomBarWhenPushed = YES;
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)jumpToScanVC {
    ScanViewController *vc = [[ScanViewController alloc] init];
    vc.hidesBottomBarWhenPushed = YES;
    [self.navigationController pushViewController:vc animated: YES];
}

- (void)jumpToCreateGroup {
    GroupCreateViewController* ctrl = [[GroupCreateViewController alloc] init];
    ctrl.hidesBottomBarWhenPushed = YES;
    [self.navigationController pushViewController:ctrl animated:YES];
}

- (void)addToBlackList:(NSInteger)userId {
    [[[BMXClient sharedClient] rosterService] blockWithRosterId:userId
                                              completion:^(BMXError *error) {
                                                  if (!error) {
                                                      MAXLog(@"添加成功");
                                                      [self getAllRoster: YES];
                                                  } else {
                                                      [HQCustomToast showDialog:[NSString stringWithFormat:@"%@", [error description]] time:2];
                                                  }
                                              }];
}

- (void)clickAddButton:(UIButton *)button {
    [self.menuViewManager show];
    self.menuViewManager.view.delegate = self;
}

#pragma mark - delegate

- (void)menuViewDidSelectbutton:(UIButton *)button {
    if ([button.orderTags isEqualToString:NSLocalizedString(@"Add_friend", @"添加好友")]) {
        [self addFriend];
    } else if ([button.orderTags isEqualToString:NSLocalizedString(@"Join_group", @"加入群组")]) {
        [self joinGroup];
    } else if ([button.orderTags isEqualToString:NSLocalizedString(@"Create_group", @"创建群组")]) {
        [self jumpToCreateGroup];
    } else {
        [self jumpToScanVC];
    }
}

#pragma mark - TableViewDelegate
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    if (tableView == self.rosterListTableView || tableView == self.groupListTableView) {
        return 2;
    } else if (tableView == self.supportListTableView) {
        return 1;
    }
    return 0;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (tableView == self.rosterListTableView) {
        if (section == 0) {
            return self.actionArray.count;
        } else {
            return self.rosterArray.count;
        }
    } else if (tableView == self.groupListTableView) {
        if (section == 0) {
            return self.groupTableviewCellArray.count;
        } else {
            return self.groupArray.count;
        }
    } else if (tableView == self.supportListTableView) {
        return self.supportArray.count;
    }
    return 0;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        return 63.f;
    } else {
        return 60.f;
    }
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
     ImageTitleBasicTableViewCell *cell = [ImageTitleBasicTableViewCell ImageTitleBasicTableViewCellWith:tableView];
    if (tableView == self.rosterListTableView) { // 好友列表
        if (indexPath.section == 0) {
            NSString *titleStr = [NSString stringWithFormat:@"%@", self.actionArray[indexPath.row]];
            [cell refreshByTitle:titleStr];
        } else {
            BMXRosterItem *roster = self.rosterArray[indexPath.row];
            [cell refresh:roster];
        }
    } else if (tableView == self.groupListTableView) { // 群组列表
        if (indexPath.section == 0) {
            NSString *titleStr = [NSString stringWithFormat:@"%@", self.groupTableviewCellArray[indexPath.row]];
            [cell refreshByTitle:titleStr];
            if ([titleStr isEqualToString:NSLocalizedString(@"Group_application_list", @"群申请列表")] || [titleStr isEqualToString: NSLocalizedString(@"System_message_of_group_chat", @"群聊系统消息")]) {
                cell.avatarImg.image = [UIImage imageNamed: [NSString stringWithFormat:@"group_application"]];
            }
        } else {
            if (indexPath.row < self.groupArray.count) {
                BMXGroup *group = self.groupArray[indexPath.row];
                [cell refreshByGroup:group];
            }
        }
    } else if (tableView == self.supportListTableView) {
        if (self.supportArray != nil && self.supportArray.count > 0){
            BMXRosterItem *roster = self.supportArray[indexPath.row];
            [cell refreshSupportRoster:roster];
        }
    }

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];

    if (tableView == self.rosterListTableView) {
        if (indexPath.section == 0) {
            NSString *string = self.actionArray[indexPath.row];
            if ([string isEqualToString:NSLocalizedString(@"Friend_request_and_notification", @"好友申请与通知")]) {
                RosterDetailViewController *vc = [[RosterDetailViewController alloc] init];
                vc.hidesBottomBarWhenPushed = YES;
                [self.navigationController pushViewController:vc animated:YES];
            }
        } else {
            BMXRosterItem *roster = self.rosterArray[indexPath.row];
            LHChatVC *vc = [[LHChatVC alloc] initWithRoster:roster messageType:BMXMessage_MessageType_Single];
            vc.hidesBottomBarWhenPushed = YES;
            [self.navigationController pushViewController:vc animated:YES];
        }
    } else if (tableView == self.groupListTableView) {
        if (indexPath.section == 0) {
            if (indexPath.row == 0) {
                GroupInviteViewController *VC = [[GroupInviteViewController alloc] init];
                VC.hidesBottomBarWhenPushed = YES;

                [self.navigationController pushViewController:VC animated:YES];
            }
            
        } else {
            BMXGroup *group = self.groupArray[indexPath.row];
            
            LHChatVC *vc = [[LHChatVC alloc] initWithGroupChat:group messageType:BMXMessage_MessageType_Group];
            vc.hidesBottomBarWhenPushed = YES;
            [self.navigationController pushViewController:vc animated:YES];
        }
    } else if (tableView == self.supportListTableView) {
        BMXRosterItem *roster = self.supportArray[indexPath.row];
        LHChatVC *vc = [[LHChatVC alloc] initWithRoster:roster messageType:BMXMessage_MessageType_Single];
        vc.hidesBottomBarWhenPushed = YES;
        [self.navigationController pushViewController:vc animated:YES];
    }
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0 || tableView != self.rosterListTableView) {
        return NO;
    }
    return YES;
}

- (NSArray<UITableViewRowAction *> *)tableView:(UITableView *)tableView editActionsForRowAtIndexPath:(NSIndexPath *)indexPath {
    // 添加一个删除按钮
    UITableViewRowAction *deleteRowAction = [UITableViewRowAction rowActionWithStyle:UITableViewRowActionStyleDestructive title:NSLocalizedString(@"Delete", @"删除")handler:^(UITableViewRowAction *action, NSIndexPath *indexPath) {
        MAXLog(@"点击了删除");
        BMXRosterItem *roster = self.rosterArray[indexPath.row];
        [self removeRoster:roster.rosterId];
        MAXLog(@"删除动作");
        
       
    }];
    // 删除一个置顶按钮
    UITableViewRowAction *topRowAction = [UITableViewRowAction rowActionWithStyle:UITableViewRowActionStyleDefault title:NSLocalizedString(@"Add_to_blacklist", @"加入黑名单")handler:^(UITableViewRowAction *action, NSIndexPath *indexPath) {
        MAXLog(@"点击了点入黑名单");
        BMXRosterItem *roster = self.rosterArray[indexPath.row];

        [self addToBlackList:roster.rosterId];
    }];
    topRowAction.backgroundColor = [UIColor blueColor];
    
    return @[deleteRowAction, topRowAction];
}

- (NSString *)tableView:(UITableView *)tableView titleForDeleteConfirmationButtonForRowAtIndexPath:(NSIndexPath *)indexPath {
    return NSLocalizedString(@"Delete", @"删除");
}

-(void)indexDidChangeForSegmentedControl:(UISegmentedControl *)sender {
    
    [self.tipView removeFromSuperview];
    
    [self.menuViewManager hide];
    NSInteger selecIndex = sender.selectedSegmentIndex;
    switch(selecIndex){
        case 0:
        {
            sender.selectedSegmentIndex=0;
            self.tag = 0;

            [self.groupListTableView setHidden:YES];
            [self.rosterListTableView setHidden:NO];
            [self.supportListTableView setHidden:YES];
            [self.webPageContainerView setHidden:YES];

            [self selectViewAnimationWithTag:self.tag];
            [self getAllRoster:NO];

            break;
        }

        case 1:
        {
            sender.selectedSegmentIndex = 1;
            self.tag = 1;

            [self.groupListTableView setHidden:NO];
            [self.rosterListTableView setHidden:YES];
            [self.supportListTableView setHidden:YES];
            [self.webPageContainerView setHidden:YES];

            [self getGroupTableViewDatasource];

            [self selectViewAnimationWithTag:self.tag];
            break;
        }
        case 2: {
            sender.selectedSegmentIndex = 2;
            self.tag = 2;
            [self.groupListTableView setHidden:YES];
            [self.rosterListTableView setHidden:YES];
            [self.supportListTableView setHidden:NO];
            [self.webPageContainerView setHidden:YES];

            [self selectViewAnimationWithTag:self.tag];

            [self getSupportData];
            [self.supportListTableView reloadData];
            if (self.supportLoadFailed) {
                [self.view insertSubview:self.tipView aboveSubview:self.supportListTableView];
            } else {
                [self.tipView removeFromSuperview];
            }

            break;
        }
        case 3: {
            sender.selectedSegmentIndex = 3;
            self.tag = 3;
            [self.groupListTableView setHidden:YES];
            [self.rosterListTableView setHidden:YES];
            [self.supportListTableView setHidden:YES];
            [self.tipView removeFromSuperview];
            [self showWebPageTab];

            [self selectViewAnimationWithTag:self.tag];
            break;
        }
        default:
            break;
    }
}

- (void)getGroupTableViewDatasource {
    self.groupTableviewCellArray = [GroupListTableViewAdapter tableViewCellArray];
    [self refreshList:YES force:NO manual:NO];
}

- (void)selectViewAnimationWithTag:(NSInteger)tag {
    if (tag < 0 || tag >= (NSInteger)self.segmentTextWidths.count) return;
    CGFloat textWidth = [self.segmentTextWidths[tag] floatValue];
    CGFloat segStartX = 5;
    // segment 中心 x
    CGFloat segCenterX = segStartX + tag * self.segmentWidth + self.segmentWidth / 2.0;
    CGFloat lineX = segCenterX - textWidth / 2.0;
    [UIView animateWithDuration:0.2 animations:^{
        self.selectView.width = textWidth;
        self.selectView.x = lineX;
    }];
}

- (NSArray *)actionArray {
    return @[NSLocalizedString(@"Friend_request_and_notification", @"好友申请与通知")];
}

- (UITableView *)rosterListTableView {
    if (!_rosterListTableView) {
        _rosterListTableView = [[UITableView alloc] initWithFrame:CGRectMake(0, NavHeight, MAXScreenW, self.height) style:UITableViewStylePlain];
        _rosterListTableView.alwaysBounceVertical = YES;
        __weak typeof(self) weakSelf = self;
        _rosterListTableView.mj_header = [MJRefreshStateHeader headerWithRefreshingBlock:^{
            [weakSelf refreshList:NO force:YES manual:YES];
        }];
        _rosterListTableView.delegate = self;
        _rosterListTableView.dataSource = self;
        _rosterListTableView.separatorStyle = UITableViewCellSeparatorStyleNone;

        UIView *view =  [[UIView alloc] init];
        _rosterListTableView.tableHeaderView = view;
        view.backgroundColor  = BMXCOLOR_HEX(0xf8f8f8);
        _rosterListTableView.tableHeaderView.height = 10;
        [_rosterListTableView registerClass:[ImageTitleBasicTableViewCell class] forCellReuseIdentifier:@"ImageTitleBasicTableViewCell"];
        _rosterListTableView.hidden = self.tag != 0;
        [self.view addSubview:_rosterListTableView];
    }
    return _rosterListTableView;
}

- (UITableView *)groupListTableView {
    if (!_groupListTableView) {
        _groupListTableView = [[UITableView alloc] initWithFrame:CGRectMake(0, NavHeight, MAXScreenW, self.height) style:UITableViewStylePlain];
        _groupListTableView.alwaysBounceVertical = YES;
        __weak typeof(self) weakSelf = self;
        _groupListTableView.mj_header = [MJRefreshStateHeader headerWithRefreshingBlock:^{
            [weakSelf refreshList:YES force:YES manual:YES];
        }];
        _groupListTableView.delegate = self;
        _groupListTableView.dataSource = self;
        
        _groupListTableView.separatorStyle = UITableViewCellSeparatorStyleNone;
        UIView *view =  [[UIView alloc] init];
        _groupListTableView.tableHeaderView = view;
        view.backgroundColor  = BMXCOLOR_HEX(0xf8f8f8);
        _groupListTableView.tableHeaderView.height = 10;
        
        [_groupListTableView registerClass:[ImageTitleBasicTableViewCell class] forCellReuseIdentifier:@"ImageTitleBasicTableViewCell"];
        _groupListTableView.hidden = self.tag != 1;
        [self.view addSubview:_groupListTableView];
    }
    return _groupListTableView;
}

- (UITableView *)supportListTableView {
    if (!_supportListTableView) {
        _supportListTableView = [[UITableView alloc] initWithFrame:CGRectMake(0, NavHeight, MAXScreenW, self.height) style:UITableViewStylePlain];
        _supportListTableView.bounces = NO;
        _supportListTableView.delegate = self;
        _supportListTableView.dataSource = self;
        _supportListTableView.separatorStyle = UITableViewCellSeparatorStyleNone;

        UIView *view =  [[UIView alloc] init];
        _supportListTableView.tableHeaderView = view;
        view.backgroundColor  = BMXCOLOR_HEX(0xf8f8f8);
        _supportListTableView.tableHeaderView.height = 10;
        
        [_supportListTableView registerClass:[ImageTitleBasicTableViewCell class] forCellReuseIdentifier:@"ImageTitleBasicTableViewCell"];
        _supportListTableView.hidden = self.tag != 2;
        [self.view addSubview:_supportListTableView];
    }
    return _supportListTableView;
    
}

- (UIView *)selectView {
    if (!_selectView) {
        // 初始位置对应 tag=0
        CGFloat textWidth = self.segmentTextWidths.count > 0 ? [self.segmentTextWidths[0] floatValue] : 30;
        CGFloat segStartX = 5;
        CGFloat lineX = segStartX + self.segmentWidth / 2.0 - textWidth / 2.0;
        _selectView = [[UIView alloc] init];
        _selectView.frame = CGRectMake(lineX, NavHeight - 2, textWidth, 2);
        _selectView.backgroundColor = BMXCOLOR_HEX(0x009FE8);
        _selectView.layer.cornerRadius = 2;
        _selectView.layer.masksToBounds = YES;
        [self.view addSubview:_selectView];
    }
    return _selectView;
}

- (NSArray *)rosterArray {
    if (!_rosterArray) {
        _rosterArray = [NSArray array];
    }
    return _rosterArray;
}

- (NSArray *)supportArray {
    if (!_supportArray) {
        _supportArray = [NSArray array];
    }
    return _supportArray;
}

- (NSArray *)groupTableviewCellArray {
    if (!_groupTableviewCellArray) {
        _groupTableviewCellArray = [NSArray array];
    }
    return _groupTableviewCellArray;
}

- (NSArray<BMXGroup *> *)groupArray {
    if (!_groupArray) {
        _groupArray = [NSArray array];
    }
    return _groupArray;
}

+ (UIImage *)imageWithColor:(UIColor *)color {
    CGRect rect = CGRectMake(0, 0, 1, 1);
    UIGraphicsBeginImageContext(rect.size);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextSetFillColorWithColor(context, [color CGColor]);
    CGContextFillRect(context, rect);
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

- (UIImage *)imageWithColor:(UIColor *)color {
    CGRect rect = CGRectMake(0, 0, 1, 1);
    UIGraphicsBeginImageContext(rect.size);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextSetFillColorWithColor(context, [color CGColor]);
    CGContextFillRect(context, rect);
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

- (void)setUpNavItem{
    UIView *navigationBar = [[UIView alloc]  initWithFrame:CGRectMake(0, 0, MAXScreenW, NavHeight)];
    [self.view addSubview:navigationBar];
    self.navigationBar = navigationBar;

    // 加号按钮宽30，右侧间距10，左侧间距10
    CGFloat buttonWidth = 30;
    CGFloat buttonRight = 10;
    CGFloat segStartX = 5;
    // segment 可用宽度 = 屏幕宽 - segStartX - 加号左间距(10) - 加号宽(30) - 加号右间距(10)
    CGFloat totalSegWidth = MAXScreenW - segStartX - buttonRight - buttonWidth - buttonRight;
    NSMutableArray *items = [@[
        NSLocalizedString(@"Friend", @"好友"),
        NSLocalizedString(@"Group", @"群组"),
        NSLocalizedString(@"Support", @"客服")
    ] mutableCopy];
    if (self.shouldShowCustomPageTab) {
        [items addObject:NSLocalizedString(@"Web", @"页面")];
    }
    self.segmentWidth = floor(totalSegWidth / items.count);

    UISegmentedControl *control = [[UISegmentedControl alloc] initWithItems:items];
    for (int i = 0; i < (int)items.count; i++) {
        [control setWidth:self.segmentWidth forSegmentAtIndex:i];
    }

    [control setBackgroundImage:[self imageWithColor:[UIColor clearColor]] forState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
    [control setBackgroundImage:[self imageWithColor:[UIColor clearColor]] forState:UIControlStateSelected barMetrics:UIBarMetricsDefault];
    UIImage *dividerImage = [self imageWithColor:[UIColor clearColor]];
    [control setDividerImage:dividerImage forLeftSegmentState:UIControlStateNormal rightSegmentState:UIControlStateNormal barMetrics:UIBarMetricsDefault];

    control.frame = CGRectMake(segStartX, MAXIsFullScreen ? 28 + 26 : 28, self.segmentWidth * items.count, 25);
    control.tintColor = [UIColor whiteColor];

    UIFont *segFont = [UIFont fontWithName:@"PingFangSC-Medium" size:T5_30PX];
    NSDictionary *normalAttrs   = @{NSFontAttributeName: segFont, NSForegroundColorAttributeName: [UIColor blackColor]};
    NSDictionary *selectedAttrs = @{NSFontAttributeName: segFont, NSForegroundColorAttributeName: [UIColor blackColor]};
    [control setTitleTextAttributes:normalAttrs   forState:UIControlStateNormal];
    [control setTitleTextAttributes:selectedAttrs forState:UIControlStateSelected];
    control.layer.borderColor = [UIColor whiteColor].CGColor;
    control.selectedSegmentIndex = 0;
    [control addTarget:self action:@selector(indexDidChangeForSegmentedControl:) forControlEvents:UIControlEventValueChanged];
    if (self.shouldShowCustomPageTab) {
        UITapGestureRecognizer *webDoubleTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleWebSegmentDoubleTap:)];
        webDoubleTap.numberOfTapsRequired = 2;
        [control addGestureRecognizer:webDoubleTap];
    }
    [navigationBar addSubview:control];

    // 预计算每个 segment 文字的实际渲染宽度
    NSMutableArray *widths = [NSMutableArray array];
    for (NSString *title in items) {
        CGSize size = [title sizeWithAttributes:@{NSFontAttributeName: segFont}];
        [widths addObject:@(ceil(size.width))];
    }
    self.segmentTextWidths = [widths copy];

    // 加号按钮
    UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
    [button addTarget:self action:@selector(clickAddButton:) forControlEvents:UIControlEventTouchUpInside];
    [button setImage:[UIImage imageNamed:@"common_add"] forState:UIControlStateNormal];
    [button setImage:[UIImage imageNamed:@"common_add"] forState:UIControlStateHighlighted];
    button.frame = CGRectMake(MAXScreenW - buttonRight - buttonWidth, MAXIsFullScreen ? 28 + 26 : 28, buttonWidth, 25);
    [navigationBar addSubview:button];

    CGRect frame = CGRectMake(0, self.navigationBar.height - 0.5, self.navigationBar.width, 0.25);
    UIImageView *bottomSepImageView = [[UIImageView alloc] initWithFrame:frame];
    [navigationBar addSubview:bottomSepImageView];
    bottomSepImageView.backgroundColor = kColorC4_5;
    bottomSepImageView.clipsToBounds = NO;
    bottomSepImageView.layer.shadowOffset = CGSizeMake(0, -0.5);
    bottomSepImageView.layer.shadowRadius = 5;
    bottomSepImageView.layer.shadowOpacity = 0.5;
}

- (MenuViewManager *)menuViewManager {
    if (!_menuViewManager) {
        _menuViewManager = [MenuViewManager sharedMenuViewManager];

    }
    return _menuViewManager;
}

- (MaxEmptyTipView *)tipView {
    if (!_tipView) {
        
        CGFloat navh = kNavBarHeight;
        if (MAXIsFullScreen) {
            navh  = kNavBarHeight + 24;
        }
        _tipView = [[MaxEmptyTipView alloc] initWithFrame:CGRectMake(0, navh + 1 , MAXScreenW, MAXScreenH - navh - 37) type:MaxEmptyTipTypeContactSupport];
    }
    return _tipView;
}


#pragma mark == delegate of create group
- (void) setNotifications {
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onGrouplistChange) name:@"KGroupListModified" object:nil];
    
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(getAllRosterForceRefresh) name:@"RefreshContactList" object:nil];
    
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(hideMenu) name:@"HideMenu" object:nil];
}

- (void)onGrouplistChange {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self onGrouplistChange]; });
        return;
    }
    if (![self canApplyListResult]) return;
    self.groupLoadState.lastSuccess = 0;
    if (self.tag == 1 || self.groupLoadState.inFlight) [self refreshList:YES force:YES manual:NO];
}

#pragma mark - Web Page Tab

- (void)showWebPageTab {
    if (!self.shouldShowCustomPageTab || self.customPageURL.length == 0) {
        return;
    }
    if (!_webPageContainerView) {
        // 构建自定义导航栏：标题栏高度44，内嵌在 NavHeight 下方的内容区
        UIView *container = [[UIView alloc] initWithFrame:CGRectZero];
        container.translatesAutoresizingMaskIntoConstraints = NO;
        container.backgroundColor = [UIColor whiteColor];
        _webPageContainerView = container;
        [self.view addSubview:_webPageContainerView];
        [NSLayoutConstraint activateConstraints:@[
            [container.topAnchor constraintEqualToAnchor:self.navigationBar.bottomAnchor],
            [container.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor],
            [container.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor],
            [container.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor]
        ]];

        // 顶部地址栏（44pt）：左侧回退，中间 URL 输入框
        UIView *titleBar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, MAXScreenW, 44)];
        titleBar.backgroundColor = [UIColor whiteColor];
        titleBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        titleBar.hidden = YES;
        self.webAddressBarView = titleBar;
        self.isWebAddressBarVisible = NO;

        // 底部分隔线
        UIView *sep = [[UIView alloc] initWithFrame:CGRectMake(0, 43.5, MAXScreenW, 0.5)];
        sep.backgroundColor = [UIColor colorWithRed:196/255.0 green:196/255.0 blue:196/255.0 alpha:1.0];
        sep.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        [titleBar addSubview:sep];

        self.webBackButton = [UIButton buttonWithType:UIButtonTypeCustom];
        self.webBackButton.frame = CGRectMake(0, 0, 44, 44);
        if (@available(iOS 13.0, *)) {
            [self.webBackButton setImage:[UIImage systemImageNamed:@"chevron.backward"] forState:UIControlStateNormal];
        } else {
            [self.webBackButton setTitle:@"<" forState:UIControlStateNormal];
            [self.webBackButton setTitleColor:[UIColor colorWithRed:51/255.0 green:51/255.0 blue:51/255.0 alpha:1.0] forState:UIControlStateNormal];
        }
        [self.webBackButton addTarget:self action:@selector(webBackButtonClicked:) forControlEvents:UIControlEventTouchUpInside];
        [titleBar addSubview:self.webBackButton];

        self.webAddressTextField = [[UITextField alloc] initWithFrame:CGRectMake(44, 7, MAXScreenW - 88, 30)];
        self.webAddressTextField.delegate = self;
        self.webAddressTextField.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        self.webAddressTextField.textAlignment = NSTextAlignmentCenter;
        self.webAddressTextField.font = [UIFont systemFontOfSize:14];
        self.webAddressTextField.textColor = [UIColor colorWithRed:51/255.0 green:51/255.0 blue:51/255.0 alpha:1.0];
        self.webAddressTextField.clearButtonMode = UITextFieldViewModeWhileEditing;
        self.webAddressTextField.keyboardType = UIKeyboardTypeURL;
        self.webAddressTextField.autocapitalizationType = UITextAutocapitalizationTypeNone;
        self.webAddressTextField.autocorrectionType = UITextAutocorrectionTypeNo;
        self.webAddressTextField.returnKeyType = UIReturnKeyGo;
        self.webAddressTextField.borderStyle = UITextBorderStyleNone;
        self.webAddressTextField.text = self.customPageURL;
        [titleBar addSubview:self.webAddressTextField];

        [container addSubview:titleBar];

        // WebView 区域（标题栏下方），使用统一浏览器控制器
        CGFloat webViewHeight = self.height;
        self.webBrowserVC = [[LHChatWebBrowserController alloc] initWithURLString:self.customPageURL domainVerificationEnabled:YES];
        __weak typeof(self) weakSelf = self;
        self.webBrowserVC.URLDidChangeBlock = ^(NSString *URLString) {
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf || !URLString.length || strongSelf.webAddressTextField.isFirstResponder) {
                return;
            }
            strongSelf.webAddressTextField.text = URLString;
            strongSelf.customPageURL = URLString;
        };
        [self addChildViewController:self.webBrowserVC];
        self.webBrowserVC.view.frame = CGRectMake(0, 0, MAXScreenW, webViewHeight);
        self.webBrowserVC.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [container addSubview:self.webBrowserVC.view];
        [self.webBrowserVC didMoveToParentViewController:self];
    }

    if (!self.webAddressTextField.text.length) {
        self.webAddressTextField.text = self.customPageURL;
    }

    _webPageContainerView.hidden = NO;
}

- (void)webBackButtonClicked:(UIButton *)sender {
    [self.webAddressTextField resignFirstResponder];
    [self.webBrowserVC goBack:sender];
}

- (void)handleWebSegmentDoubleTap:(UITapGestureRecognizer *)gesture {
    if (gesture.state != UIGestureRecognizerStateRecognized || !self.shouldShowCustomPageTab) {
        return;
    }
    UISegmentedControl *control = (UISegmentedControl *)gesture.view;
    CGPoint point = [gesture locationInView:control];
    NSInteger index = (NSInteger)(point.x / MAX(self.segmentWidth, 1));
    NSInteger webIndex = control.numberOfSegments - 1;
    if (index != webIndex) {
        return;
    }
    if (self.tag != webIndex) {
        control.selectedSegmentIndex = webIndex;
        [self indexDidChangeForSegmentedControl:control];
        return;
    }
    [self toggleWebAddressBarVisibility];
}

- (void)toggleWebAddressBarVisibility {
    self.isWebAddressBarVisible = !self.isWebAddressBarVisible;
    [self.webAddressTextField resignFirstResponder];
    [self updateWebAddressBarLayoutAnimated:YES];
}

- (void)updateWebAddressBarLayoutAnimated:(BOOL)animated {
    if (!self.webAddressBarView || !self.webBrowserVC) {
        return;
    }
    CGFloat barHeight = self.isWebAddressBarVisible ? 44.0 : 0.0;
    CGFloat width = CGRectGetWidth(self.webPageContainerView.bounds);
    CGFloat height = CGRectGetHeight(self.webPageContainerView.bounds);
    void (^changes)(void) = ^{
        self.webAddressBarView.hidden = !self.isWebAddressBarVisible;
        self.webAddressBarView.frame = CGRectMake(0, 0, width, barHeight);
        self.webBrowserVC.view.frame = CGRectMake(0, barHeight, width, MAX(0.0, height - barHeight));
    };
    if (animated) {
        [UIView animateWithDuration:0.2 animations:changes];
    } else {
        changes();
    }
}

- (NSString *)normalizedWebAddressString:(NSString *)address {
    NSString *trimmed = [address stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!trimmed.length) {
        return @"";
    }
    NSURL *url = [NSURL URLWithString:trimmed];
    if (!url.scheme.length) {
        return [NSString stringWithFormat:@"https://%@", trimmed];
    }
    return trimmed;
}

#pragma mark - UITextFieldDelegate

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    if (textField != self.webAddressTextField) {
        return YES;
    }
    NSString *urlString = [self normalizedWebAddressString:textField.text];
    if (!urlString.length) {
        return NO;
    }
    textField.text = urlString;
    self.customPageURL = urlString;
    [textField resignFirstResponder];
    [self.webBrowserVC verifyAndLoadURLString:urlString];
    return NO;
}

- (NSString *)customPageURL {
    if (!_customPageURL && self.shouldShowCustomPageTab) {
        NSString *configURL = [MAXUtils getAppConfigStringFromLocal:@"custom_page"];
        _customPageURL = [MAXUtils resolvedCustomPageURLFromConfigValue:configURL];
    }
    return _customPageURL;
}

@end
