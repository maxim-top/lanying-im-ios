//
//  ----------------------------------------------------------------------
//   File    :  GroupMemberViewController.m
//   Author  : shaohui.yang shaohui@bmxlabs.com
//   Purpose :
//   Created : 2018/12/25 by shaohui.yang shaohui@bmxlabs.com
//
//  ----------------------------------------------------------------------
//
//                    Copyright (C) 2018-2019   MaxIM.Top
//
// You may obtain a copy of the licence at http://www.maxim.top/LICENCE-MAXIM.md
//
//  ----------------------------------------------------------------------
    

#import "GroupMemberViewController.h"
#import "GorupLittleCell.h"
#import <floo-ios/floo_proxy.h>
#import "MAXUtils.h"
#import "IMAcount.h"
#import "IMAcountInfoStorage.h"
#import "ChatRosterProfileViewController.h"
#import "UIViewController+CustomNavigationBar.h"
#import "BMXSearchView.h"

@interface GroupMemberViewController ()<UITabBarDelegate, UITableViewDataSource, UITextFieldDelegate>
{
    NSMutableDictionary* _adlinDictionary;
    NSMutableDictionary* _selectedIdDictionary;
    BOOL _isAdmin;
}
@property (nonatomic ,strong) NSArray* memberList;
@property (nonatomic, strong) NSArray* allMemberList;
@property (nonatomic, strong) UITableView* tableView;
@property (nonatomic, strong) BMXSearchView* searchView;
@property (nonatomic, assign) BOOL searchingMembers;
@property (nonatomic, copy) NSString* searchKeyword;
@end

@implementation GroupMemberViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    [self.view setBackgroundColor:[UIColor whiteColor]];

    
    self.memberList = [NSArray array];
    self.allMemberList = [NSArray array];
    _adlinDictionary = [NSMutableDictionary dictionary];
    _selectedIdDictionary = [NSMutableDictionary dictionary];
    [self setUpNavItem];
    [self initViews];
    [self getMembers];
    [self getManageList];
}

-(void) initViews
{
    [self.view addSubview:self.tableView];
}

#pragma mark == tableview delegate
-(NSInteger) numberOfSectionsInTableView:(UITableView *)tableView{
    return 1;
}

-(NSInteger) tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section{
    return self.memberList.count;
}

-(CGFloat) tableView:(UITableView *)tableView heightForRowAtIndexPath:(nonnull NSIndexPath *)indexPath{
    return 60;
}

-(UITableViewCell*) tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    GorupLittleCell* cell = [tableView dequeueReusableCellWithIdentifier:@"GorupLittleCell"];
    if(cell == nil) {
        cell = [[GorupLittleCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"GorupLittleCell"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }
    id member = [self.memberList objectAtIndex:indexPath.row];
    long long memberId = [self memberId:member];
    NSString* rosterIdStr = [NSString stringWithFormat:@"%lld", memberId];
    BOOL isAdmin = [[_adlinDictionary objectForKey:rosterIdStr] boolValue];
    BOOL isSel = [[_selectedIdDictionary objectForKey:rosterIdStr] boolValue];
    if ([member isKindOfClass:[BMXGroupMember class]]) {
        BMXGroupMember* groupMember = (BMXGroupMember*)member;
        [cell setAvatarUrl:[groupMember getMAvatar]
                RosterName:[self displayNameForGroupMember:groupMember]
                  Selected:isSel];
    } else {
        BMXRosterItem* roster = (BMXRosterItem*)member;
        NSString* uname = [MAXUtils getRosterDisplayName:roster];
        [cell setAvatarStr:roster.avatarUrl RosterName:uname Selected:isSel];
        [cell setDlownAvatar:roster Selected:isSel];
    }
    [cell showAdmin:isAdmin];
    return cell;
}

-(void) tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    id member = [self.memberList objectAtIndex:indexPath.row];
    if (self.selectToRemoveMode) {
        BMXRosterItem* roster = (BMXRosterItem*)member;
        NSString* rosterIdStr = [NSString stringWithFormat:@"%lld", roster.rosterId];
        if ([self tableView:tableView canEditRowAtIndexPath:indexPath]) {
            BOOL isSel = [[_selectedIdDictionary objectForKey:rosterIdStr] boolValue];
            [_selectedIdDictionary setObject:[NSNumber numberWithBool:!isSel] forKey:rosterIdStr];
            [tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
        }
        [tableView deselectRowAtIndexPath:indexPath animated:YES];
        return;
    }
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if ([member isKindOfClass:[BMXGroupMember class]]) {
        long long memberId = [(BMXGroupMember*)member getMUid];
        [[[BMXClient sharedClient] rosterService] searchWithRosterId:memberId forceRefresh:NO completion:^(BMXRosterItem *roster, BMXError *error) {
            if (!error && roster) {
                [self showProfileForRoster:roster];
            }
        }];
        return;
    }
    BMXRosterItem* roster = (BMXRosterItem*)member;
    [self showProfileForRoster:roster];
}

- (void)showProfileForRoster:(BMXRosterItem*)roster {
    ChatRosterProfileViewController *vc = [[ChatRosterProfileViewController alloc] initWithRoster:roster];
    vc.hidesBottomBarWhenPushed = YES;
    [self.navigationController pushViewController:vc animated:YES];
}

-(BOOL) tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath
{
    BOOL canEdit = NO;
    id member = [self.memberList objectAtIndex:indexPath.row];
    if (![member isKindOfClass:[BMXRosterItem class]]) {
        return NO;
    }
    BMXRosterItem* roster = (BMXRosterItem*)member;
    NSString* rosterIdStr = [NSString stringWithFormat:@"%lld", roster.rosterId];
    
    if([self isSelf:rosterIdStr]) { //是自己
        //
    }else if([self isOwner]) {
        canEdit = YES;
    }else if(_isAdmin && ![[_adlinDictionary objectForKey:rosterIdStr] boolValue]) { //自己是管理员，并且对方不是
        canEdit = YES;
    }
    return canEdit;
}

- (NSArray*)tableView:(UITableView *)tableView editActionsForRowAtIndexPath:(nonnull NSIndexPath *)indexPath
{
    if (self.selectToRemoveMode) {
        return @[];
    }
    UITableViewRowAction *deleteAction = [UITableViewRowAction rowActionWithStyle:UITableViewRowActionStyleNormal title:NSLocalizedString(@"Delete", @"删除") handler:^(UITableViewRowAction *action, NSIndexPath *indexPath)
                                         {
                                             [tableView setEditing:NO animated:YES];
                                             BMXRosterItem* roster = self.memberList [indexPath.row];
                                             [self deleteR:roster];
                                         }];
    
    UITableViewRowAction *blackAction = [UITableViewRowAction rowActionWithStyle:UITableViewRowActionStyleNormal title:NSLocalizedString(@"Add_to_blacklist", @"加入黑名单") handler:^(UITableViewRowAction *action, NSIndexPath *indexPath)
    {
        [tableView setEditing:NO animated:YES];
        [self blackMember:indexPath.row];
    }];
    // 创建action
    UITableViewRowAction *muteAction = [UITableViewRowAction rowActionWithStyle:UITableViewRowActionStyleNormal title:NSLocalizedString(@"Ban", @"禁言") handler:^(UITableViewRowAction *action, NSIndexPath *indexPath)
    {
        [tableView setEditing:NO animated:YES];
        [self muteMember:indexPath.row];
    }];
    return @[deleteAction ,blackAction, muteAction];
}

- (void) blackMember:(NSInteger) index
{
    UIAlertController* alert = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"Warning", @"警告") message:NSLocalizedString(@"Confirm_to_blacklist", @"确定加入黑名单？") preferredStyle:UIAlertControllerStyleAlert];
    UIAlertAction* okAction = [UIAlertAction actionWithTitle:NSLocalizedString(@"Confirm", @"确定") style:UIAlertActionStyleDefault handler:^(UIAlertAction * action) {
        BMXRosterItem* roster = [self.memberList objectAtIndex:index];
        long long rosterId = roster.rosterId;
        ListOfLongLong *members = [[ListOfLongLong alloc] init];
        [members addWithX:&rosterId];
        [[[BMXClient sharedClient] groupService] blockMembersWithGroup:self.group members:members completion:^(BMXError *error) {
            if(!error) {
                [[NSNotificationCenter defaultCenter] postNotificationName:@"KEY_NOTIFICATION_GROUP_MEMBER_UPDATED" object:nil];
                [self getMembers];
            }
        }];
    }];
    UIAlertAction* cancelAction = [UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel", @"取消") style:UIAlertActionStyleCancel handler:^(UIAlertAction * action) {}];
    [alert addAction:okAction];
    [alert addAction:cancelAction];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void) muteMember:(NSInteger) index
{
    UIAlertController* alert = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"Warning", @"警告") message:NSLocalizedString(@"Confirm_to_ban", @"确定要禁言吗？") preferredStyle:UIAlertControllerStyleAlert];
    UIAlertAction* okAction = [UIAlertAction actionWithTitle:NSLocalizedString(@"Confirm", @"确定") style:UIAlertActionStyleDefault handler:^(UIAlertAction * action) {
        BMXRosterItem* roster = [self.memberList objectAtIndex:index];
        long long rosterId = roster.rosterId;
        ListOfLongLong *members = [[ListOfLongLong alloc] init];
        [members addWithX:&rosterId];
        NSString* muteDurationStr = [alert.textFields objectAtIndex:0].text;
        long long duration = [muteDurationStr longLongValue];
        [[[BMXClient sharedClient] groupService] banMembersWithGroup:self.group members:members duration:duration reason:NSLocalizedString(@"Ban", @"禁言") completion:^(BMXError *error) {
            if (error) {
                MAXLog(@"mute member error, code: %ld", (long)[error errorCode]);
            }
        }];
    }];
    UIAlertAction* cancelAction = [UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel", @"取消") style:UIAlertActionStyleCancel handler:^(UIAlertAction * action) {  }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *textField) {
        textField.placeholder = NSLocalizedString(@"enter_the_ban_time", @"请输入禁言时间");
    }];
    [alert addAction:okAction];
    [alert addAction:cancelAction];
    [self presentViewController:alert animated:YES completion:nil];
}

- (UITableView *)tableView {
    if (!_tableView) {
        _tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, NavHeight, MAXScreenW, MAXScreenH - NavHeight) style:UITableViewStylePlain];
        _tableView.backgroundColor = [UIColor lh_colorWithHex:0xffffff];
        _tableView.delegate = self;
        _tableView.dataSource = self;
        _tableView.tableFooterView = [[UIView alloc] init];
        _tableView.tableHeaderView = [[UIView alloc] init];
        _tableView.separatorStyle = UITableViewCellSeparatorStyleSingleLine;
    }
    return _tableView;
}

- (void)setUpNavItem {
    if (self.selectToRemoveMode) {
        [self setNavigationBarTitle:NSLocalizedString(@"Group_members", @"群成员") navLeftButtonIcon:@"blackback" navRightButtonTitle:NSLocalizedString(@"Delete", @"移除")];
        [self.navRightButton addTarget:self action:@selector(touchedRightBar) forControlEvents:UIControlEventTouchUpInside];
    } else {
        self.navigationItem.title = NSLocalizedString(@"Group_members", @"群成员");
        [self setNavigationBarTitle:NSLocalizedString(@"Group_members", @"群成员") navLeftButtonIcon:@"blackback" navRightButtonIcon:@"search"];
        [self.navRightButton addTarget:self action:@selector(touchedSearchButton) forControlEvents:UIControlEventTouchUpInside];
    }
}

- (void)touchedSearchButton {
    if (!self.searchView) {
        self.searchView = [BMXSearchView searchView];
        self.searchView.searchTF.delegate = self;
        self.searchView.searchTF.returnKeyType = UIReturnKeySearch;
        self.searchView.searchTF.placeholder = NSLocalizedString(@"Search", @"搜索");
        [self.searchView.searchTF addTarget:self action:@selector(searchTextChanged:) forControlEvents:UIControlEventEditingChanged];
        [self.view addSubview:self.searchView];
        self.tableView.frame = CGRectMake(0,
                                          NavHeight + self.searchView.frame.size.height,
                                          MAXScreenW,
                                          MAXScreenH - NavHeight - self.searchView.frame.size.height);
    }
    [self.searchView.searchTF becomeFirstResponder];
}

- (void)searchTextChanged:(UITextField*)textField {
    if (textField.text.length == 0) {
        self.searchKeyword = nil;
        self.searchingMembers = NO;
        self.memberList = self.allMemberList;
        [self.tableView reloadData];
    }
}

- (BOOL)textFieldShouldReturn:(UITextField*)textField {
    NSString* keyword = [textField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    [textField resignFirstResponder];
    if (keyword.length == 0) {
        self.searchKeyword = nil;
        self.searchingMembers = NO;
        self.memberList = self.allMemberList;
        [self.tableView reloadData];
        return YES;
    }
    [self searchMembersWithKeyword:keyword];
    return YES;
}

- (void)searchMembersWithKeyword:(NSString*)keyword {
    self.searchKeyword = keyword;
    [[[BMXClient sharedClient] groupService] searchMembersWithGroup:self.group
                                                            keyword:keyword
                                                             cursor:@""
                                                           pageSize:100
                                                         completion:^(BMXGroupMemberResultPage *result, BMXError *error) {
        if (![self.searchKeyword isEqualToString:keyword]) {
            return;
        }
        if (error) {
            MAXLog(@"search group members failed, code: %ld", (long)[error errorCode]);
            return;
        }
        NSMutableArray* members = [NSMutableArray array];
        BMXGroupMemberList* resultList = result.result;
        for (int i = 0; i < resultList.size; i++) {
            BMXGroupMember* member = [resultList get:i];
            if (member) {
                [members addObject:member];
            }
        }
        self.searchingMembers = YES;
        self.memberList = members;
        [self.tableView reloadData];
    }];
}

- (long long)memberId:(id)member {
    if ([member isKindOfClass:[BMXGroupMember class]]) {
        return [(BMXGroupMember*)member getMUid];
    }
    return [(BMXRosterItem*)member rosterId];
}

- (NSString*)displayNameForGroupMember:(BMXGroupMember*)member {
    NSArray<NSString*>* names = @[[member getMGroupNickname] ?: @"",
                                  [member getMNickname] ?: @"",
                                  [member getMUsername] ?: @""];
    for (NSString* name in names) {
        if (name.length > 0) {
            return name;
        }
    }
    return [NSString stringWithFormat:@"%lld", [member getMUid]];
}

- (void)touchedRightBar
{
    ListOfLongLong* ids = [[ListOfLongLong alloc] init];
    for (NSString* uid in _selectedIdDictionary) {
        BOOL selected = [[_selectedIdDictionary objectForKey:uid] boolValue];
        if (selected) {
            long long val = [uid longLongValue];
            [ids addWithX:&val];
        }
    }
    if (ids.size <= 0) {
        UIAlertController* alert = [UIAlertController alertControllerWithTitle:@"提示" message:@"请先选择要移除的群成员" preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }
    UIAlertController* alert = [UIAlertController alertControllerWithTitle:@"提示" message:@"确认要移除选中的群成员吗？" preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        [[[BMXClient sharedClient] groupService] removeMembersWithGroup:self.group members:ids reason:@"" completion:^(BMXError *error) {
            if (!error) {
                [HQCustomToast showDialog:NSLocalizedString(@"Delete_successfully", @"删除成功")];
                [[NSNotificationCenter defaultCenter] postNotificationName:@"KEY_NOTIFICATION_GROUP_MEMBER_UPDATED" object:nil];
                [self.navigationController popViewControllerAnimated:YES];
            }
        }];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)deleteR:(BMXRosterItem *)roster{
    long long rosterId = roster.rosterId;
    ListOfLongLong *members = [[ListOfLongLong alloc] init];
    [members addWithX:&rosterId];

    [[[BMXClient sharedClient] groupService]removeMembersWithGroup:self.group members:members reason:@"" completion:^(BMXError *error) {
        if (!error) {
            [HQCustomToast showDialog:NSLocalizedString(@"Delete_successfully", @"删除成功")];
            [[NSNotificationCenter defaultCenter] postNotificationName:@"KEY_NOTIFICATION_GROUP_MEMBER_UPDATED" object:nil];
            [self getMembers];
        }
    }];
}

// 获取群成员
- (void)getMembers {
    [MAXUtils getMemberIdsWithGroup:self.group completion:^(ListOfLongLong *list) {
        [self getRostersByidArray:list];
    }];
}

// 获取群成员详情
- (void)getRostersByidArray:(ListOfLongLong *)idList {
    [MAXUtils getRostersByidArray:idList completion:^(NSArray *arr) {
         self.allMemberList = arr;
         if (!self.searchingMembers) {
             self.memberList = arr;
         }
         [self.tableView reloadData];
    }];
}

-(void) getManageList // 管理员不能被操作.
{
    [[[BMXClient sharedClient] groupService] getAdmins:self.group forceRefresh:YES completion:^(BMXGroupMemberList *adminList, BMXError *error) {
        unsigned long sz = adminList.size;
        for (int i=0; i<sz; i++) {
            BMXGroupMember* member = [adminList get:i];
            NSString* uidStr = [NSString stringWithFormat:@"%lld", member.getMUid];
            if([self isSelf:uidStr]) {
                self->_isAdmin = YES;
            }
            [self->_adlinDictionary setObject:[NSNumber numberWithBool:YES] forKey:uidStr];
        }
        if (adminList != nil && adminList.size > 0) {
            [self->_tableView reloadData];
        }
    }];
}


- (BOOL) isSelf:(NSString*) compareId
{
    IMAcount* acc = [IMAcountInfoStorage loadObject];
    NSString* currentAccId = acc.usedId;
    return [compareId isEqualToString:currentAccId];
}

- (BOOL) isOwner
{
    NSString* ownerStr = [NSString stringWithFormat:@"%lld", self.group.ownerId] ;
    IMAcount* acc = [IMAcountInfoStorage loadObject];
    NSString* currentAccId = acc.usedId;
    return [ownerStr isEqualToString:currentAccId];
}


@end
