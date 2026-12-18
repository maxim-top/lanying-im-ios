#import "PushSettingsViewController.h"
#import "TitleSwitchTableViewCell.h"
#import "HQCustomToast.h"
#import <floo-ios/floo_proxy.h>
#import "UIViewController+CustomNavigationBar.h"

typedef NS_ENUM(NSInteger, PushSettingsRow) {
    PushSettingsRowEnablePush = 0,
    PushSettingsRowShowPreview,
    PushSettingsRowNickname,
    PushSettingsRowSound,
    PushSettingsRowVibrate
};

@interface PushSettingsViewController () <UITableViewDataSource, UITableViewDelegate, TitleSwitchTableViewCellDelegate>

@property (nonatomic, strong) UITableView *tableView;

@end

@implementation PushSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    [self setUpNavItem];
    self.view.backgroundColor = [UIColor lh_colorWithHex:0xf8f8f8];
    [self.view addSubview:self.tableView];
}

- (UITableView *)tableView {
    if (!_tableView) {
        CGFloat height = MAXScreenH - NavHeight;
        _tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, NavHeight, MAXScreenW, height) style:UITableViewStylePlain];
        _tableView.dataSource = self;
        _tableView.delegate = self;
        _tableView.backgroundColor = [UIColor lh_colorWithHex:0xf8f8f8];
        _tableView.separatorStyle = UITableViewCellSeparatorStyleSingleLine;
        _tableView.tableFooterView = [[UIView alloc] init];
        if (@available(iOS 15.0, *)) {
            _tableView.sectionHeaderTopPadding = 0;
        }
    }
    return _tableView;
}

- (void)setUpNavItem {
    [self setNavigationBarTitle:NSLocalizedString(@"Push_Settings", @"Push Settings") navLeftButtonIcon:@"blackback"];
}

- (PushSettingsRow)rowTypeAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        return PushSettingsRowEnablePush;
    }
    if (indexPath.section == 1) {
        return indexPath.row == 0 ? PushSettingsRowSound : PushSettingsRowVibrate;
    }
    if (indexPath.row == 0) {
        return PushSettingsRowShowPreview;
    }
    return PushSettingsRowNickname;
}

- (UIView *)sectionHeaderViewWithTitle:(NSString *)title {
    UIView *headerView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, MAXScreenW, 40)];
    headerView.backgroundColor = [UIColor lh_colorWithHex:0xf8f8f8];
    UILabel *titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(15, 5, MAXScreenW - 100, 30)];
    titleLabel.text = title;
    titleLabel.font = [UIFont fontWithName:@"PingFangSC-Medium" size:12];
    titleLabel.textColor = [UIColor colorWithRed:100 / 255.0 green:100 / 255.0 blue:100 / 255.0 alpha:1.0];
    [headerView addSubview:titleLabel];
    return headerView;
}

- (void)refreshProfile {
    [[[BMXClient sharedClient] userService] getProfile:YES completion:^(BMXUserProfile *profile, BMXError *error) {
        if (!error) {
            self.profile = profile;
            [self.tableView reloadData];
        }
    }];
}

- (void)modifyPushNickname:(NSString *)nickname {
    [HQCustomToast showWating];
    [[[BMXClient sharedClient] userService] setPushNickname:nickname completion:^(BMXError *error) {
        [HQCustomToast hideWating];
        if (!error) {
            [HQCustomToast showDialog:NSLocalizedString(@"Set_successfully", @"设置成功")];
            [self refreshProfile];
        }
    }];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) {
        return 1;
    }
    if (section == 1) {
        return 2;
    }
    return 2;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 3;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 158.0 / 3.0;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    if (section == 0) {
        return 0.001f;
    }
    if (section == 1) {
        return 35.0f;
    }
    return 10.0f;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    if (section == 1) {
        return [self sectionHeaderViewWithTitle:NSLocalizedString(@"In-app_Notification", @"应用内通知")];
    }
    return [[UIView alloc] initWithFrame:CGRectZero];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    TitleSwitchTableViewCell *cell = [TitleSwitchTableViewCell cellWithTableView:tableView];
    cell.delegate = self;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.contentLabel.text = @"";
    switch ([self rowTypeAtIndexPath:indexPath]) {
        case PushSettingsRowEnablePush:
            cell.titleLabel.text = NSLocalizedString(@"Accept_new_message_notification", @"接受推送提醒");
            [cell.mswitch setHidden:NO];
            [cell.mswitch setOn:self.profile.messageSetting.getMPushEnabled];
            break;
        case PushSettingsRowShowPreview:
            cell.titleLabel.text = NSLocalizedString(@"Whether_to_push_details", @"是否推送详情");
            [cell.mswitch setHidden:NO];
            [cell.mswitch setOn:self.profile.messageSetting.getMPushDetail];
            break;
        case PushSettingsRowSound:
            cell.titleLabel.text = NSLocalizedString(@"Sound", @"声音");
            [cell.mswitch setHidden:NO];
            [cell.mswitch setOn:self.profile.messageSetting.getMNotificationSound];
            break;
        case PushSettingsRowVibrate:
            cell.titleLabel.text = NSLocalizedString(@"Vibrate", @"震动");
            [cell.mswitch setHidden:NO];
            [cell.mswitch setOn:self.profile.messageSetting.getMNotificationVibrate];
            break;
        case PushSettingsRowNickname:
            cell.titleLabel.text = NSLocalizedString(@"Set_push_nickname", @"设置推送昵称");
            [cell.mswitch setHidden:YES];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            cell.contentLabel.text = self.profile.messageSetting.getMPushNickname;
            break;
        default:
            break;
    }
    return cell;
}

- (void)cellDidchangeSwitchStatus:(UISwitch *)mswtich cell:(TitleSwitchTableViewCell *)cell {
    NSIndexPath *indexPath = [self.tableView indexPathForCell:cell];
    if (!indexPath) {
        return;
    }
    BOOL state = mswtich.on;
    switch ([self rowTypeAtIndexPath:indexPath]) {
        case PushSettingsRowEnablePush: {
            [[[BMXClient sharedClient] userService] setEnablePush:state completion:^(BMXError *error) {
                if (!error) {
                    [HQCustomToast showDialog:NSLocalizedString(@"Set_successfully", @"设置成功")];
                }
            }];
            break;
        }
        case PushSettingsRowShowPreview: {
            [[[BMXClient sharedClient] userService] setEnablePushDetaile:state completion:^(BMXError *error) {
                if (!error) {
                    [HQCustomToast showDialog:NSLocalizedString(@"Set_successfully", @"设置成功")];
                }
            }];
            break;
        }
        case PushSettingsRowSound: {
            [[[BMXClient sharedClient] userService] setNotificationSound:state completion:^(BMXError *error) {
                if (!error) {
                    [HQCustomToast showDialog:NSLocalizedString(@"Set_successfully", @"设置成功")];
                }
            }];
            break;
        }
        case PushSettingsRowVibrate: {
            [[[BMXClient sharedClient] userService] setNotificationVibrate:state completion:^(BMXError *error) {
                if (!error) {
                    [HQCustomToast showDialog:NSLocalizedString(@"Set_successfully", @"设置成功")];
                }
            }];
            break;
        }
        default:
            break;
    }
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if ([self rowTypeAtIndexPath:indexPath] != PushSettingsRowNickname) {
        return;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"Modify_nickname", @"修改昵称")
                                                                   message:@""
                                                            preferredStyle:UIAlertControllerStyleAlert];
    UIAlertAction *okAction = [UIAlertAction actionWithTitle:NSLocalizedString(@"Confirm", @"确定")
                                                       style:UIAlertActionStyleDefault
                                                     handler:^(UIAlertAction *action) {
        UITextField *textField = alert.textFields.firstObject;
        NSString *nickname = textField.text ?: @"";
        [self modifyPushNickname:nickname];
    }];
    UIAlertAction *cancelAction = [UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel", @"取消")
                                                           style:UIAlertActionStyleCancel
                                                         handler:nil];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *textField) {
        textField.placeholder = NSLocalizedString(@"enter_nickname", @"请输入昵称");
        textField.text = self.profile.messageSetting.getMPushNickname ?: @"";
    }];
    [alert addAction:okAction];
    [alert addAction:cancelAction];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
