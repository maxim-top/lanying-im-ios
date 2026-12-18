//
//  JoinGroupViewController.m
//  MaxIM
//
//  Created by Codex on 2026/2/10.
//

#import "JoinGroupViewController.h"
#import "BMXSearchView.h"
#import "ScanViewController.h"
#import "UIViewController+CustomNavigationBar.h"
#import "UIView+BMXframe.h"
#import "HQCustomToast.h"
#import "MAXAvatarManager.h"
#import <floo-ios/floo_proxy.h>

@interface JoinGroupViewController () <UITextFieldDelegate>

@property (nonatomic, strong) BMXSearchView *searchView;
@property (nonatomic, strong) UIView *resultContainer;
@property (nonatomic, strong) UIView *resultView;
@property (nonatomic, strong) UIImageView *groupAvatarView;
@property (nonatomic, strong) UILabel *groupNameLabel;
@property (nonatomic, strong) UILabel *groupIdLabel;
@property (nonatomic, strong) UIButton *joinButton;
@property (nonatomic, strong) BMXGroup *currentGroup;

@end

@implementation JoinGroupViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    [self setupNavBarAndItem];
    [self setupSearchView];
    [self setupResultContainer];
}

- (void)setupNavBarAndItem {
    [self setNavigationBarTitle:NSLocalizedString(@"Join_group", @"加入群组")
             navLeftButtonIcon:@"blackback"
            navRightButtonTitle:NSLocalizedString(@"Scan", @"扫一扫")];
    [self.navRightButton addTarget:self action:@selector(clickSearch:) forControlEvents:UIControlEventTouchUpInside];
}

- (void)setupSearchView {
    self.searchView = [BMXSearchView searchView];
    self.searchView.searchTF.delegate = self;
    self.searchView.searchTF.returnKeyType = UIReturnKeySearch;
    self.searchView.searchTF.placeholder = NSLocalizedString(@"Enter_group_id", @"请输入群ID");
    [self.view addSubview:self.searchView];
}

- (void)setupResultContainer {
    self.resultContainer = [[UIView alloc] initWithFrame:CGRectZero];
    [self.view addSubview:self.resultContainer];

    self.resultView = [[UIView alloc] initWithFrame:CGRectZero];
    self.resultView.hidden = YES;
    [self.resultContainer addSubview:self.resultView];

    self.groupAvatarView = [[UIImageView alloc] initWithFrame:CGRectZero];
    self.groupAvatarView.contentMode = UIViewContentModeScaleAspectFill;
    self.groupAvatarView.layer.cornerRadius = 22;
    self.groupAvatarView.layer.masksToBounds = YES;
    [self.resultView addSubview:self.groupAvatarView];

    self.groupNameLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.groupNameLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightMedium];
    self.groupNameLabel.textColor = [UIColor blackColor];
    [self.resultView addSubview:self.groupNameLabel];

    self.groupIdLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.groupIdLabel.font = [UIFont systemFontOfSize:12];
    self.groupIdLabel.textColor = [UIColor grayColor];
    [self.resultView addSubview:self.groupIdLabel];

    self.joinButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.joinButton setTitle:NSLocalizedString(@"Join_group", @"加入群组") forState:UIControlStateNormal];
    self.joinButton.titleLabel.font = [UIFont systemFontOfSize:14];
    self.joinButton.layer.cornerRadius = 14;
    self.joinButton.layer.masksToBounds = YES;
    self.joinButton.backgroundColor = BMXCOLOR_HEX(0x0079F4);
    [self.joinButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [self.joinButton addTarget:self action:@selector(joinButtonTapped) forControlEvents:UIControlEventTouchUpInside];
    self.joinButton.enabled = NO;
    self.joinButton.alpha = 0.5;
    [self.resultView addSubview:self.joinButton];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat y = MaxNavHeight + 56 + 10;
    self.resultContainer.frame = CGRectMake(0, y, MAXScreenW, MAXScreenH - y);

    CGFloat padding = 16;
    CGFloat viewHeight = 64;
    self.resultView.frame = CGRectMake(0, 0, self.resultContainer.width, viewHeight);
    self.groupAvatarView.frame = CGRectMake(padding, 12, 44, 44);

    CGFloat nameX = self.groupAvatarView.bmx_right + 12;
    CGFloat nameWidth = self.resultContainer.width - nameX - padding - 80;
    self.groupNameLabel.frame = CGRectMake(nameX, 14, nameWidth, 20);
    self.groupIdLabel.frame = CGRectMake(nameX, 36, nameWidth, 16);

    self.joinButton.frame = CGRectMake(self.resultContainer.width - padding - 64, 20, 64, 28);
}

- (void)clickSearch:(id)sender {
    ScanViewController *vc = [[ScanViewController alloc] init];
    [self.navigationController pushViewController:vc animated:YES];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField endEditing:YES];
    NSString *text = [textField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (text.length == 0 || ![self isNumberString:text]) {
        [HQCustomToast showDialog:NSLocalizedString(@"enter_a_correct_group_id", @"请输入正确的群ID")];
        return YES;
    }

    [self searchGroupById:text];
    return YES;
}

- (BOOL)isNumberString:(NSString *)string {
    string = [string stringByTrimmingCharactersInSet:[NSCharacterSet decimalDigitCharacterSet]];
    return string.length == 0;
}

- (void)searchGroupById:(NSString *)groupId {
    long long gid = [groupId longLongValue];
    [[[BMXClient sharedClient] groupService] searchWithGroupId:gid forceRefresh:YES completion:^(BMXGroup *res, BMXError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!error && res) {
                self.currentGroup = res;
                [self updateResultWithGroup:res];
            } else if (error.errorCode == BMXErrorCode_InvalidParam) {
                [HQCustomToast showDialog:NSLocalizedString(@"enter_a_correct_group_id", @"请输入正确的群ID")];
            } else {
                [HQCustomToast showDialog:NSLocalizedString(@"Group_not_found", @"未找到该群")];
            }
        });
    }];
}

- (void)updateResultWithGroup:(BMXGroup *)group {
    self.resultView.hidden = NO;
    self.groupNameLabel.text = group.name.length > 0 ? group.name : @"-";
    self.groupIdLabel.text = [NSString stringWithFormat:@"ID: %lld", group.groupId];
    [[MAXAvatarManager sharedManager] showAvatarForGroup:group
                                                  inImageView:self.groupAvatarView];
    self.joinButton.enabled = YES;
    self.joinButton.alpha = 1.0;
}

- (void)joinButtonTapped {
    if (!self.currentGroup) {
        return;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"enter_group_application_message", @"请输入留言") message:nil preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField * _Nonnull textField) {
        textField.placeholder = NSLocalizedString(@"enter_group_application_message", @"请输入留言");
    }];
    __weak typeof(self) weakSelf = self;
    UIAlertAction *cancel = [UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel", @"取消") style:UIAlertActionStyleCancel handler:nil];
    UIAlertAction *confirm = [UIAlertAction actionWithTitle:NSLocalizedString(@"Confirm", @"确定") style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        NSString *msg = alert.textFields.firstObject.text ?: @"";
        if (msg.length > 32) {
            msg = [msg substringToIndex:32];
        }
        [[[BMXClient sharedClient] groupService] joinWithGroup:weakSelf.currentGroup message:msg completion:^(BMXError *aError) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (!aError) {
                    [HQCustomToast showDialog:NSLocalizedString(@"Apply_successfully", @"申请成功")];
                } else {
                    [HQCustomToast showDialog:[aError description]];
                }
            });
        }];
    }];
    [alert addAction:cancel];
    [alert addAction:confirm];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
