//
//  ContactListViewController.m
//  MaxIM
//
//  Created by hyt on 2018/11/17.
//  Copyright © 2018年 hyt. All rights reserved.
//

#import "TransterViewController.h"

#import "RosterDetailViewController.h"
#import "ImageTitleBasicTableViewCell.h"
#import "LHChatVC.h"
#import "UIViewController+CustomNavigationBar.h"

#import <floo-ios/floo_proxy.h>
#import "MAXUtils.h"

@interface TransterViewController ()<UITableViewDelegate, UITableViewDataSource, BMXRosterServiceProtocol>

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) NSArray *rosterArray;
@property (nonatomic, strong) NSArray *rosterIdArray;
@property (nonatomic, strong) NSArray *groupArray;
@property (nonatomic, strong) NSMutableSet<NSNumber *> *selectedRosterIds;
@property (nonatomic, strong) NSMutableSet<NSNumber *> *selectedGroupIds;

@end

@implementation TransterViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    [self setUpNavItem];
    [self tableView];
    [self getAllRoster];
    [self getGroupList];
    [self.tableView reloadData];
    
    
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(getAllRoster) name:@"RefreshContactList" object:nil];
    [self updateConfirmButtonState];
}

#pragma mark - Manager

// 获取好友列表
- (void)getAllRoster {
    [MAXUtils getAllRosterIdsWithCompletion:^(ListOfLongLong *list) {
        [self searchRostersByidArray: list];
    }];
}

// 获取群list
- (void)getGroupList {
    [[[BMXClient sharedClient] groupService] get:YES completion:^(BMXGroupList *res, BMXError *aError) {
        unsigned long sz = res.size;
        MAXLog(@"%ld", sz);
        NSMutableArray *arr = [[NSMutableArray alloc] init];
        if (!aError) {
            for (int i=0; i<sz; i++) {
                [arr addObject:[res get: i]];
            }
            self.groupArray = arr;
            [self.tableView reloadData];
        }
    }];
}

// 批量搜索用户
- (void)searchRostersByidArray:(ListOfLongLong *)list {
    [MAXUtils getRostersByidArray:list completion:^(NSArray *arr) {
        self.rosterArray = arr;
        [self.tableView reloadData];
    }];
}

#pragma mark - TableViewDelegate
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) {
        return self.rosterArray.count ? self.rosterArray.count : 0;
        
    }else {
        return self.groupArray.count;
    }

}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 60.f;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    BOOL selected = NO;
    if (indexPath.section == 0) {
        
        ImageTitleBasicTableViewCell *cell = [ImageTitleBasicTableViewCell ImageTitleBasicTableViewCellWith:tableView];
        BMXRosterItem *roster = self.rosterArray[indexPath.row];
        [cell refresh:roster];
        selected = [self.selectedRosterIds containsObject:@(roster.rosterId)];
        cell.accessoryType = selected ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
        return cell;
        
    }
        ImageTitleBasicTableViewCell *cell = [ImageTitleBasicTableViewCell ImageTitleBasicTableViewCellWith:tableView];
        BMXGroup *group = self.groupArray[indexPath.row];
        [cell refreshByGroup:group];
        selected = [self.selectedGroupIds containsObject:@(group.groupId)];
        cell.accessoryType = selected ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:NO];
    if (indexPath.section == 0 ) {
        BMXRosterItem *roster = self.rosterArray[indexPath.row];
        NSNumber *rosterId = @(roster.rosterId);
        if ([self.selectedRosterIds containsObject:rosterId]) {
            [self.selectedRosterIds removeObject:rosterId];
        } else {
            [self.selectedRosterIds addObject:rosterId];
        }
    }else {
        BMXGroup *group = self.groupArray[indexPath.row];
        NSNumber *groupId = @(group.groupId);
        if ([self.selectedGroupIds containsObject:groupId]) {
            [self.selectedGroupIds removeObject:groupId];
        } else {
            [self.selectedGroupIds addObject:groupId];
        }
    }
    [self updateConfirmButtonState];
    [tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
}


- (UITableView *)tableView {
    if (!_tableView) {
        _tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, NavHeight, MAXScreenW, MAXScreenH - NavHeight - TabBarHeight) style:UITableViewStylePlain];
        _tableView.delegate = self;
        _tableView.dataSource = self;
        _tableView.allowsMultipleSelection = YES;
        [_tableView registerClass:[ImageTitleBasicTableViewCell class] forCellReuseIdentifier:@"ImageTitleBasicTableViewCell"];
        [self.view addSubview:_tableView];
    }
    return _tableView;
}

- (NSArray *)rosterArray {
    if (!_rosterArray) {
        _rosterArray = [NSArray array];
    }
    return _rosterArray;
}

- (void)setUpNavItem{
    [self setNavigationBarTitle:NSLocalizedString(@"Select_contact", @"选择联系人")
              navLeftButtonIcon:@"blackback"
            navRightButtonTitle:NSLocalizedString(@"Confirm", @"确定")];
    [self.navRightButton addTarget:self action:@selector(confirmTransfer) forControlEvents:UIControlEventTouchUpInside];
}

- (void)confirmTransfer {
    NSMutableArray<BMXRosterItem *> *selectedRosters = [NSMutableArray array];
    NSMutableArray<BMXGroup *> *selectedGroups = [NSMutableArray array];
    for (BMXRosterItem *roster in self.rosterArray) {
        if ([self.selectedRosterIds containsObject:@(roster.rosterId)]) {
            [selectedRosters addObject:roster];
        }
    }
    for (BMXGroup *group in self.groupArray) {
        if ([self.selectedGroupIds containsObject:@(group.groupId)]) {
            [selectedGroups addObject:group];
        }
    }
    if (selectedRosters.count == 0 && selectedGroups.count == 0) {
        return;
    }
    if (self.delegate && [self.delegate respondsToSelector:@selector(transterSlectedRosters:groups:)]) {
        [self.delegate transterSlectedRosters:selectedRosters groups:selectedGroups];
    } else {
        if (selectedRosters.count > 0 &&
            [self.delegate respondsToSelector:@selector(transterSlectedRoster:)]) {
            [self.delegate transterSlectedRoster:selectedRosters.firstObject];
        }
        if (selectedGroups.count > 0 &&
            [self.delegate respondsToSelector:@selector(transterSlectedGroup:)]) {
            [self.delegate transterSlectedGroup:selectedGroups.firstObject];
        }
    }
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)updateConfirmButtonState {
    NSUInteger selectedCount = self.selectedRosterIds.count + self.selectedGroupIds.count;
    self.navRightButton.enabled = selectedCount > 0;
    self.navRightButton.alpha = selectedCount > 0 ? 1.0 : 0.5;
}

- (NSMutableSet<NSNumber *> *)selectedRosterIds {
    if (!_selectedRosterIds) {
        _selectedRosterIds = [NSMutableSet set];
    }
    return _selectedRosterIds;
}

- (NSMutableSet<NSNumber *> *)selectedGroupIds {
    if (!_selectedGroupIds) {
        _selectedGroupIds = [NSMutableSet set];
    }
    return _selectedGroupIds;
}



@end
