#import "RTCSettingsViewController.h"

#import "RTCSettingsStorage.h"
#import "TitleSwitchTableViewCell.h"
#import "UIViewController+CustomNavigationBar.h"

typedef NS_ENUM(NSInteger, RTCSettingsRow) {
    RTCSettingsRowAdaptiveResolution = 0,
    RTCSettingsRowResolution = 1,
    RTCSettingsRowSpeaker = 2,
};

@interface RTCSettingsViewController () <UITableViewDataSource, UITableViewDelegate, TitleSwitchTableViewCellDelegate>

@property (nonatomic, strong) UITableView *tableView;

@end

@implementation RTCSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor lh_colorWithHex:0xf8f8f8];
    [self setNavigationBarTitle:NSLocalizedString(@"RTC_Settings", @"RTC Settings") navLeftButtonIcon:@"blackback"];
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

- (NSString *)resolutionTitle {
    return [RTCSettingsStorage adaptiveVideoEnabled] ?
        NSLocalizedString(@"RTC_Initial_Resolution", @"Initial Resolution") :
        NSLocalizedString(@"RTC_Fixed_Resolution", @"Fixed Resolution");
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return 3;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 158.0 / 3.0;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    return 0.001f;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    return [[UIView alloc] initWithFrame:CGRectZero];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    TitleSwitchTableViewCell *cell = [TitleSwitchTableViewCell cellWithTableView:tableView];
    cell.delegate = self;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.contentLabel.text = @"";
    if (indexPath.row == RTCSettingsRowAdaptiveResolution) {
        cell.titleLabel.text = NSLocalizedString(@"RTC_Adaptive_Resolution", @"Adaptive Resolution");
        cell.accessoryType = UITableViewCellAccessoryNone;
        [cell.mswitch setHidden:NO];
        [cell.mswitch setOn:[RTCSettingsStorage adaptiveVideoEnabled]];
    } else if (indexPath.row == RTCSettingsRowResolution) {
        cell.titleLabel.text = [self resolutionTitle];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        [cell.mswitch setHidden:YES];
        cell.contentLabel.text = [RTCSettingsStorage videoProfileDisplayText];
    } else {
        cell.titleLabel.text = NSLocalizedString(@"RTC_Speaker", @"Speaker");
        cell.accessoryType = UITableViewCellAccessoryNone;
        [cell.mswitch setHidden:NO];
        [cell.mswitch setOn:[RTCSettingsStorage speakerEnabled]];
    }
    return cell;
}

- (void)cellDidchangeSwitchStatus:(UISwitch *)mswtich cell:(TitleSwitchTableViewCell *)cell {
    NSIndexPath *indexPath = [self.tableView indexPathForCell:cell];
    if (!indexPath) return;
    if (indexPath.row == RTCSettingsRowAdaptiveResolution) {
        [RTCSettingsStorage setAdaptiveVideoEnabled:mswtich.on];
        NSIndexPath *resolutionIndexPath = [NSIndexPath indexPathForRow:RTCSettingsRowResolution inSection:0];
        TitleSwitchTableViewCell *resolutionCell = [self.tableView cellForRowAtIndexPath:resolutionIndexPath];
        // Only the title changes; keep the value and accessory view intact.
        [UIView performWithoutAnimation:^{
            resolutionCell.titleLabel.text = [self resolutionTitle];
            [resolutionCell layoutIfNeeded];
        }];
        return;
    }
    if (indexPath.row == RTCSettingsRowSpeaker) {
        [RTCSettingsStorage setSpeakerEnabled:mswtich.on];
    }
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.row != RTCSettingsRowResolution) {
        return;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:[self resolutionTitle]
                                                                   message:nil
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSNumber *profileValue in [RTCSettingsStorage supportedVideoProfiles]) {
        MAXRTCVideoProfile profile = (MAXRTCVideoProfile)profileValue.integerValue;
        NSString *title = [self.class displayTextForProfile:profile];
        UIAlertAction *action = [UIAlertAction actionWithTitle:title
                                                         style:UIAlertActionStyleDefault
                                                       handler:^(__unused UIAlertAction * _Nonnull action) {
            [RTCSettingsStorage setVideoProfile:profile];
            [self.tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
        }];
        [alert addAction:action];
    }
    UIAlertAction *cancelAction = [UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel", @"Cancel")
                                                           style:UIAlertActionStyleCancel
                                                         handler:nil];
    [alert addAction:cancelAction];
    [self presentViewController:alert animated:YES completion:nil];
}

+ (NSString *)displayTextForProfile:(MAXRTCVideoProfile)profile {
    switch (profile) {
        case MAXRTCVideoProfile240x180:
            return @"240_180";
        case MAXRTCVideoProfile320x180:
            return @"320_180";
        case MAXRTCVideoProfile320x240:
            return @"320_240";
        case MAXRTCVideoProfile480x360:
            return @"480_360";
        case MAXRTCVideoProfile640x360:
            return @"640_360";
        case MAXRTCVideoProfile640x480:
            return @"640_480";
        case MAXRTCVideoProfile960x720:
            return @"960_720";
        case MAXRTCVideoProfile1280x720:
            return @"1280_720";
        case MAXRTCVideoProfile1920x1080:
            return @"1920_1080";
    }
    return @"480_360";
}

@end
