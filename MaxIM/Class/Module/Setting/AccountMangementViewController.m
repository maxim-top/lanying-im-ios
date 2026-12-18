//
//  AccountMangementViewController.m
//  MaxIM
//
//  Created by 韩雨桐 on 2019/12/17.
//  Copyright © 2019 hyt. All rights reserved.
//

#import "AccountMangementViewController.h"
#import "UIViewController+CustomNavigationBar.h"
#import "AccountListStorage.h"
#import "AccountInfoTableViewCell.h"
#import "DeviceTableViewCell.h"
#import "IMAcount.h"
#import "IMAcountInfoStorage.h"
#import <floo-ios/floo_proxy.h>
#import "BMXError+Description.h"
#import "AppIDManager.h"
#import "AppDelegate.h"

#import "GetTokenApi.h"
#import "MAXGlobalTool.h"
#import "AccountManagementManager.h"
#import "AccountListStorage.h"
#import "HostConfigManager.h"
#import "NetWorkingManager.h"
#import "MainViewController.h"

@interface AccountMangementViewController ()<UITableViewDataSource, UITableViewDelegate>

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) NSArray *accountArray;
@property (nonatomic, strong) IMAcount *currentAccount;
@property (nonatomic, assign) BOOL switchingAccount;
- (void)finishAccountSwitch;
- (void)showAppIDAfterFailedSwitch:(IMAcount *)account;

@end

@implementation AccountMangementViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    [self setUpNavItem];
    [self loadAccountData];
    
    self.currentAccount = [IMAcountInfoStorage loadObject];
}
- (void)loadAccountData {
    NSArray *list = [AccountListStorage loadObject];
    self.accountArray = list;
    IMAcount *a = self.accountArray[0];
    [[[BMXClient sharedClient] rosterService] searchWithRosterId:[a.usedId integerValue] forceRefresh:YES completion:^(BMXRosterItem *item, BMXError *error) {
    }];
    
    [self.tableView reloadData];
}

- (void)setUpNavItem {
    [self setNavigationBarTitle:NSLocalizedString(@"Switch_account", @"切换账号") navLeftButtonIcon:@"blackback"];
}

- (void)changeNewAccount:(IMAcount *)account{
    [self logoutWithNewAccount:account];
}

- (void)logoutWithNewAccount:(IMAcount *)account {
    AppDelegate *appDelegate = (AppDelegate *)UIApplication.sharedApplication.delegate;
    if (self.switchingAccount || appDelegate.accountSwitchInProgress) return;
    [appDelegate beginAccountSwitchTrace];
    self.switchingAccount = YES;
    appDelegate.accountSwitchInProgress = YES;
    [appDelegate logAccountSwitchStage:@"oldPage.cleanup.begin"];
    if ([appDelegate.window.rootViewController isKindOfClass:MAXTabBarController.class]) {
        [(MAXTabBarController *)appDelegate.window.rootViewController removeIMListener];
    }
    [appDelegate logAccountSwitchStage:@"oldPage.cleanup.end"];
    self.tableView.userInteractionEnabled = NO;
    self.navigationItem.hidesBackButton = YES;
    [self.view.window endEditing:YES];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"conversationListLoading" object:nil];
    [appDelegate logAccountSwitchStage:@"signOut.request"];
    [[BMXClient sharedClient] signOutWithUid:(long long)[self.currentAccount.usedId longLongValue] ignoreUnbindDevice:NO completion:^(BMXError * _Nonnull error) {
        [appDelegate logAccountSwitchStage:[NSString stringWithFormat:@"signOut.callback error=%ld", (long)error.errorCode]];
        if (!error) {
            [self logoutDealWithData:account];
        } else {
            [appDelegate logAccountSwitchStage:@"forceSignOut.request"];
            [[BMXClient sharedClient] signOutWithUid:[self.currentAccount.usedId longLongValue] ignoreUnbindDevice:YES completion:^(BMXError * _Nonnull error) {
                [appDelegate logAccountSwitchStage:[NSString stringWithFormat:@"forceSignOut.callback error=%ld", (long)error.errorCode]];
                if (error) {
                    [self showAppIDAfterFailedSwitch:account];
                    [HQCustomToast showDialog:error.localizedDescription];
                    return;
                }
                [self logoutDealWithData:account];
            }];
        }
    }];

}

- (void)finishAccountSwitch {
    AppDelegate *appDelegate = (AppDelegate *)UIApplication.sharedApplication.delegate;
    [appDelegate logAccountSwitchStage:@"switch.unlockUI"];
    appDelegate.accountSwitchInProgress = NO;
    self.switchingAccount = NO;
    self.tableView.userInteractionEnabled = YES;
    self.navigationItem.hidesBackButton = NO;
    [HQCustomToast hideWating];
}

- (void)showAppIDAfterFailedSwitch:(IMAcount *)account {
    [(AppDelegate *)UIApplication.sharedApplication.delegate logAccountSwitchStage:@"switch.failure.showAppID.begin"];
    [IMAcountInfoStorage clearObject];
    [AppIDManager changeAppid:account.appid isSave:YES];
    [[NetWorkingManager netWorkingManager] resetHeaderWithAppID:account.appid];
    AppDelegate *appDelegate = (AppDelegate *)UIApplication.sharedApplication.delegate;
    // Keep the switch flag set until the prefilled AppID page is installed.
    [appDelegate removeIMListenerAndLogout];
    [self finishAccountSwitch];
    [appDelegate logAccountSwitchStage:@"switch.failure.showAppID.end"];
    [appDelegate finishAccountSwitchTrace];
}

- (void)logoutDealWithData:(IMAcount *)account {
    [(AppDelegate *)UIApplication.sharedApplication.delegate logAccountSwitchStage:@"oldAccount.clearStorage"];
    [AppIDManager clearAppid];
    [IMAcountInfoStorage clearObject];
    [self loginWithaccount:account];
}

- (void)loginWithaccount:(IMAcount *)account {
    AppDelegate *appDelegate = (AppDelegate *)[UIApplication sharedApplication].delegate;
    UIViewController *vc = appDelegate.window.rootViewController;
    if ([vc isKindOfClass:[MAXTabBarController class]]) {
        UINavigationController *navigation = (UINavigationController *)[vc.childViewControllers firstObject];
        if ([NSStringFromClass([navigation.childViewControllers firstObject].class) isEqualToString:@"MainViewController"] ) {
            MainViewController *mainVC = [navigation.childViewControllers firstObject];
            [[[BMXClient sharedClient] chatService] removeChatListener:mainVC];
        }
    }

    [HostConfigManager sharedManager].IMServer = account.IMServer;
    [HostConfigManager sharedManager].IMPort = account.IMPort;
    [HostConfigManager sharedManager].restServer = account.restServer;
    [appDelegate logAccountSwitchStage:@"hostConfig.update.begin"];
    [[HostConfigManager sharedManager]  updataConfig];
    [appDelegate logAccountSwitchStage:@"hostConfig.update.end"];
    
    [appDelegate logAccountSwitchStage:@"changeAppID.request"];
    [[BMXClient sharedClient] changeAppIdWithAppId  :account.appid completion:^(BMXError * _Nonnull error) {
        [appDelegate logAccountSwitchStage:[NSString stringWithFormat:@"changeAppID.callback error=%ld", (long)error.errorCode]];
        if (!error) {
            [[NetWorkingManager netWorkingManager] resetHeaderWithAppID:account.appid];
            [self signByaccount:account];
        } else {
            [self showAppIDAfterFailedSwitch:account];
        }
    }];
}

- (void)signByaccount:(IMAcount *)account {
    AppDelegate *traceDelegate = (AppDelegate *)UIApplication.sharedApplication.delegate;
    [traceDelegate logAccountSwitchStage:@"signIn.request"];
        [[BMXClient sharedClient] signInByNameWithName:account.userName password:account.password completion:^(BMXError * _Nonnull error) {
                [traceDelegate logAccountSwitchStage:[NSString stringWithFormat:@"signIn.callback error=%ld", (long)error.errorCode]];
                if (!error) {
                    [traceDelegate logAccountSwitchStage:@"loginTime.save.begin"];
                    [IMAcountInfoStorage recordSuccessfulLoginForUserName:account.userName appID:[[BMXClient sharedClient] getSDKConfig].getAppID];

                    [traceDelegate logAccountSwitchStage:@"loginTime.save.end"];
        //            [self uploadAppIdIfNeededWithUserName:name];

                    [traceDelegate logAccountSwitchStage:@"newAccount.prepare.begin"];
                    [self saveLastLoginAppid];

                    [self getAppTokenWithName:account.userName password:account.password];

                    [self getProfile];

                    [self bindDeviceToken];

                    // The new main page needs the target user ID immediately;
                    // the asynchronous profile refresh may not have returned yet.
                    account.isLogin = YES;
                    [IMAcountInfoStorage saveObject:account];
                    [traceDelegate logAccountSwitchStage:@"newAccount.prepare.end"];

                    AppDelegate *appDelegate = (AppDelegate *)UIApplication.sharedApplication.delegate;
                    // Rebuild the main page for the new account behind its splash.
                    [appDelegate removeIMListenerAndLogout];
                    [self finishAccountSwitch];
                    [traceDelegate logAccountSwitchStage:@"newPage.listeners.begin"];
                    [[MAXGlobalTool share].rootViewController addIMListener];
                    [traceDelegate logAccountSwitchStage:@"newPage.listeners.end"];
                    [traceDelegate logAccountSwitchStage:@"loginSuccess.post.begin"];
                    [[NSNotificationCenter defaultCenter] postNotificationName:@"loginSuccess" object:nil];
                    [traceDelegate logAccountSwitchStage:@"loginSuccess.post.end"];
                } else {
                    [self showAppIDAfterFailedSwitch:account];
                }
            }];
    
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    
//    BOOL iscurrentAccount = 
//    
//    if (indexPath.section == 0 || self.tag != 0) {
//        return NO;
//    }
    return YES;
}

- (NSArray<UITableViewRowAction *> *)tableView:(UITableView *)tableView editActionsForRowAtIndexPath:(NSIndexPath *)indexPath {
    // 添加一个删除按钮
    
    UITableViewRowAction *deleteRowAction = [UITableViewRowAction rowActionWithStyle:UITableViewRowActionStyleDestructive title:NSLocalizedString(@"Delete", @"删除")handler:^(UITableViewRowAction *action, NSIndexPath *indexPath) {
        MAXLog(@"点击了删除");
        IMAcount *account = self.accountArray[indexPath.row];
        
        if ([account.usedId isEqualToString:self.currentAccount.usedId]) {
            [HQCustomToast showDialog:NSLocalizedString(@"Cannot_delete_current_account", @"不能删除当前账户")];
        } else {
            [self removeAccount:account];

        }
        
    }];
    
    return @[deleteRowAction];
}

- (NSString *)tableView:(UITableView *)tableView titleForDeleteConfirmationButtonForRowAtIndexPath:(NSIndexPath *)indexPath {
    return NSLocalizedString(@"Delete", @"删除");
}

- (void)removeAccount:(IMAcount *)account {
    [AccountListStorage removeAccount:account];
    NSMutableArray *arrayM = [NSMutableArray arrayWithArray:self.accountArray];
    [arrayM removeObject:account];
    self.accountArray = [NSArray arrayWithArray:arrayM];
    [self.tableView reloadData];
}

- (void)saveIMAcountName:(NSString *)name password:(NSString *)password {
    IMAcount *account = [IMAcountInfoStorage loadObject];
    if (!account) {
        account = [[IMAcount alloc] init];
    }
    account.isLogin = YES;
    account.password = password;
    account.userName = [NSString stringWithFormat:@"%@", name];
    [IMAcountInfoStorage debugLogSaveRequest:account source:@"AccountMangement saveIMAcountName"];
    [IMAcountInfoStorage saveObject:account];
}

- (void)bindDeviceToken {
    NSString *deviceToken = [[NSUserDefaults standardUserDefaults] valueForKey:@"deviceToken"];
    if ([deviceToken length]) {
        [[[BMXClient sharedClient] userService] bindDeviceWithToken:deviceToken completion:^(BMXError *error) {
            MAXLog(@"绑定成功 %@", deviceToken);
        }];
    }
}

- (void)getProfile {
    [[[BMXClient sharedClient] userService] getProfile:YES completion:^(BMXUserProfile *profile, BMXError *aError) {
        if (!aError) {
            IMAcount *account = [IMAcountInfoStorage loadObject];
            if (!account) {
                account = [[IMAcount alloc] init];
            }
            account.usedId = [NSString stringWithFormat:@"%lld", profile.userId];
            account.userName = profile.username;
            [IMAcountInfoStorage debugLogSaveRequest:account source:@"AccountMangement getProfile"];
            [IMAcountInfoStorage saveObject:account];
            account.appid = [[BMXClient sharedClient] getSDKConfig].getAppID;
            [self saveAccountToLoaclListWithaccount:account];
            
            [[[BMXClient sharedClient] userService] downloadAvatarWithProfile:profile thumbnail:YES callback:^(int progress) {
                
            } completion:^(BMXError *error) {
                
            }];
        }
        
    }];
}

- (void)saveAccountToLoaclListWithaccount:(IMAcount *)account {
    [[AccountManagementManager sharedAccountManagementManager] addAccountUserName:account.userName password:account.password userid:account.usedId appid:account.appid];
}


- (void)getAppTokenWithName:(NSString *)name password:(NSString *)password {
    GetTokenApi *api = [[GetTokenApi alloc] initWithName:name password:password];
    [api startWithSuccessBlock:^(ApiResult * _Nullable result) {
        if (result.isOK) {
            IMAcount *account = [IMAcountInfoStorage loadObject];
            if (!account) {
                account = [[IMAcount alloc] init];
                account.userName = name;
                account.password = password;
                account.isLogin = YES;
            }
            NSDictionary *dic = result.resultData;
            account.token = dic[@"token"];
            [IMAcountInfoStorage debugLogSaveRequest:account source:@"AccountMangement getAppTokenWithName"];
            [IMAcountInfoStorage saveObject:account];
            MAXLog(@"已获取token");
            
        }
    } failureBlock:^(NSError * _Nullable error) {
        
    }];
}

- (void)saveLastLoginAppid {
    
    BMXSDKConfig *sdkconfig = [[BMXClient sharedClient] getSDKConfig];

    [AppIDManager changeAppid:sdkconfig.getAppID isSave:YES];

    [[NetWorkingManager netWorkingManager] resetHeaderWithAppID:sdkconfig.getAppID];
    
//    BMXSDKConfig *sdkconfig = [[BMXClient sharedClient] sdkConfig];
//    AppDelegate *appDelegate = (AppDelegate *)[UIApplication sharedApplication].delegate;
//    [appDelegate reloadAppID:sdkconfig.appID];

}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.accountArray.count > 0 ? self.accountArray.count : 0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    AccountInfoTableViewCell *cell = [AccountInfoTableViewCell cellWithTableView:tableView];
    IMAcount *account = self.accountArray[indexPath.row];
    
    if ([account.usedId isEqualToString:self.currentAccount.usedId]) {
        [cell.selectImageView setHidden:NO];
    } else {
        [cell.selectImageView setHidden:YES];
    }
    
    cell.titleLabel.text = [NSString stringWithFormat:@"%@ (AppID:%@)",account.userName, account.appid];
    cell.subtitleLabel.text = account.usedId;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    
    IMAcount *account = self.accountArray[indexPath.row];
    if ([account.usedId isEqualToString:self.currentAccount.usedId]) {
        
    } else {
        [self changeNewAccount:account];
    }
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    return 10;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 69;
}

- (UITableView *)tableView {
    if (!_tableView) {
        _tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, NavHeight, MAXScreenW, MAXScreenH - NavHeight - kTabBarHeight) style:UITableViewStylePlain];
        _tableView.delegate = self;
        _tableView.dataSource = self;
        _tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
        [self.view addSubview:_tableView];
    }
    return _tableView;
}

- (NSArray *)accountArray {
    if (!_accountArray) {
        _accountArray = [NSArray array];
    }
    return _accountArray;
}

@end
