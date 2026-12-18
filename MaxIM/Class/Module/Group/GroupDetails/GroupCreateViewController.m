//
//  ----------------------------------------------------------------------
//   File    :  GroupCreateViewController.m
//   Author  : shaohui.yang shaohui@bmxlabs.com
//   Purpose :
//   Created : 2018/12/27 by shaohui.yang shaohui@bmxlabs.com
//
//  ----------------------------------------------------------------------
//
//                    Copyright (C) 2018-2019   MaxIM.Top
//
// You may obtain a copy of the licence at http://www.maxim.top/LICENCE-MAXIM.md
//
//  ----------------------------------------------------------------------

#import "GroupCreateViewController.h"
#import "UIViewController+CustomNavigationBar.h"
#import "GorupLittleCell.h"
#import <floo-ios/floo_proxy.h>
#import "MAXUtils.h"

@interface GroupCreateViewController ()<UITableViewDelegate, UITableViewDataSource, UITextFieldDelegate, UITextViewDelegate>

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) NSArray* rosterArray;
@property (nonatomic, strong) NSArray* recentRosterArray;
@property (nonatomic, strong) NSArray* friendRosterArray;
@property (nonatomic, strong) NSArray* allFriendRosterArray;
@property (nonatomic, strong) NSArray* recentConversationRosterIds;
@property (nonatomic, strong) BMXGroup *currentGroup;
@property (nonatomic, strong) NSMutableDictionary* selectedUids;

@property (nonatomic, assign) BOOL isCreateInfoMode;
@property (nonatomic, strong) NSString *groupNameText;
@property (nonatomic, strong) NSString *groupDescText;
@property (nonatomic, strong) NSString *groupInviteText;
@property (nonatomic, assign) BOOL isChatroom;

@end

@implementation GroupCreateViewController

- (NSAttributedString *)createGroupPlaceholderWithText:(NSString *)text {
    return [[NSAttributedString alloc] initWithString:text attributes:@{
        NSFontAttributeName: [UIFont systemFontOfSize:15],
        NSForegroundColorAttributeName: [UIColor lh_colorWithHex:0xC0C4CC]
    }];
}

- (instancetype)initWithCurrentGroup:(BMXGroup *)group {
    if (self = [super init]) {
        self.currentGroup = group;
    }
    return self;
}

- (instancetype)initWithSelectedUids:(NSDictionary<NSString *,NSString *> *)selectedUids rosterArray:(NSArray<BMXRosterItem *> *)rosterArray {
    if (self = [super init]) {
        self.isCreateInfoMode = YES;
        self.selectedUids = [NSMutableDictionary dictionaryWithDictionary:selectedUids ?: @{}];
        self.rosterArray = rosterArray ?: @[];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    if (!self.selectedUids) {
        self.selectedUids = [NSMutableDictionary dictionary];
    }
    if (!self.rosterArray) {
        self.rosterArray = @[];
    }
    self.recentRosterArray = @[];
    self.friendRosterArray = @[];
    self.allFriendRosterArray = @[];
    self.recentConversationRosterIds = @[];
    self.groupNameText = @"";
    self.groupDescText = @"";
    self.groupInviteText = @"";
    self.isChatroom = NO;

    [self setUpNavItem];
    [self.view addSubview:self.tableView];

    if (!self.isCreateInfoMode) {
        if (self.isAt == YES) {
            [self getMembers];
        } else {
            [self getAllRoster];
        }
    }
}

#pragma mark - Data
- (void)getMembers {
    [MAXUtils getMemberIdArrayWithGroup:self.currentGroup completion:^(NSArray *arr) {
        ListOfLongLong *list = [[ListOfLongLong alloc] init];
        for (NSString *sId in arr) {
            long long lId = [sId longLongValue];
            [list addWithX: &lId];
        }
        [self getRostersByidArray:list];
    }];
}

- (void)getRostersByidArray:(ListOfLongLong *)list {
    [MAXUtils getRostersByidArray:list completion:^(NSArray *arr) {
        self.rosterArray = arr;
        [self.tableView reloadData];
    }];
}

- (void)getAllRoster {
    [MAXUtils getAllRosterWithCompletion:^(NSArray *arr) {
        self.allFriendRosterArray = arr ?: @[];
        [self buildContactDataSource];
    }];
    [self getRecentConversationRosterIds];
}

- (void)getRecentConversationRosterIds {
    [[[BMXClient sharedClient] chatService] getAllConversationsWithCompletion:^(BMXConversationList *res) {
        NSMutableArray<NSNumber *> *orderedIds = [NSMutableArray array];
        NSMutableSet<NSNumber *> *seen = [NSMutableSet set];
        NSMutableArray *conversations = [NSMutableArray array];
        for (int i = 0; i < res.size; i++) {
            [conversations addObject:[res get:i]];
        }
        [conversations sortUsingComparator:^NSComparisonResult(BMXConversation *obj1, BMXConversation *obj2) {
            long long ts1 = obj1.lastMsg ? obj1.lastMsg.serverTimestamp : 0;
            long long ts2 = obj2.lastMsg ? obj2.lastMsg.serverTimestamp : 0;
            if (ts1 < ts2) {
                return NSOrderedDescending;
            }
            if (ts1 > ts2) {
                return NSOrderedAscending;
            }
            return NSOrderedSame;
        }];
        for (BMXConversation *conversation in conversations) {
            if (conversation.type != BMXConversation_Type_Single) {
                continue;
            }
            if (conversation.conversationId <= 0) {
                continue;
            }
            NSNumber *uid = @(conversation.conversationId);
            if (![seen containsObject:uid]) {
                [seen addObject:uid];
                [orderedIds addObject:uid];
            }
        }
        self.recentConversationRosterIds = orderedIds;
        [self buildContactDataSource];
    }];
}

- (void)buildContactDataSource {
    if (self.allFriendRosterArray.count == 0) {
        return;
    }
    NSMutableDictionary<NSNumber *, BMXRosterItem *> *friendMap = [NSMutableDictionary dictionary];
    for (BMXRosterItem *roster in self.allFriendRosterArray) {
        friendMap[@(roster.rosterId)] = roster;
    }

    NSMutableArray *recent = [NSMutableArray array];
    NSMutableSet<NSNumber *> *recentSet = [NSMutableSet set];
    for (NSNumber *uid in self.recentConversationRosterIds) {
        BMXRosterItem *roster = friendMap[uid];
        if (roster) {
            [recent addObject:roster];
            [recentSet addObject:uid];
        }
    }

    NSMutableArray *friends = [NSMutableArray array];
    for (BMXRosterItem *roster in self.allFriendRosterArray) {
        NSNumber *uid = @(roster.rosterId);
        if (![recentSet containsObject:uid]) {
            [friends addObject:roster];
        }
    }

    self.recentRosterArray = recent;
    self.friendRosterArray = friends;
    NSMutableArray *merged = [NSMutableArray arrayWithArray:recent];
    [merged addObjectsFromArray:friends];
    self.rosterArray = merged;
    [self.tableView reloadData];
}

- (BOOL)shouldUseSectionedContactList {
    return NO;
}

- (BMXRosterItem *)rosterAtIndexPath:(NSIndexPath *)indexPath {
    if (!self.isCreateInfoMode && !self.isAt) {
        return [self.rosterArray objectAtIndex:indexPath.row];
    }
    return [self.rosterArray objectAtIndex:indexPath.row];
}

#pragma mark - TableView
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    if (self.isCreateInfoMode) {
        return 3;
    }
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (self.isCreateInfoMode) {
        if (section == 0) {
            return 1;
        }
        if (section == 1) {
            return 1;
        }
        return 2;
    }
    return self.rosterArray.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (!self.isCreateInfoMode) {
        return 60.f;
    }
    if (indexPath.section == 0) {
        return 100.f;
    }
    if (indexPath.section == 2 && indexPath.row == 0) {
        return 136.f;
    }
    return 56.f;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    if (!self.isCreateInfoMode) {
        return 0.01f;
    }
    return 16.f;
}

- (CGFloat)tableView:(UITableView *)tableView heightForFooterInSection:(NSInteger)section {
    if (!self.isCreateInfoMode) {
        return 0.01f;
    }
    if (section == 1) {
        return 66.f;
    }
    return 8.f;
}

- (UIView *)tableView:(UITableView *)tableView viewForFooterInSection:(NSInteger)section {
    UIView *footer = [[UIView alloc] init];
    footer.backgroundColor = [UIColor clearColor];
    if (!self.isCreateInfoMode || section != 1) {
        return footer;
    }
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(15, 6, MAXScreenW - 30, 56)];
    label.numberOfLines = 0;
    label.font = [UIFont systemFontOfSize:12];
    label.textColor = [UIColor lh_colorWithHex:0x999999];
    label.text = @"开启后，群组将变为公开聊天室，非群成员也可加入，且不保存历史消息；关闭则为普通私密群组。";
    [footer addSubview:label];
    return footer;
}

- (UITableViewCell *)buildMemberSelectCell:(UITableView *)tableView indexPath:(NSIndexPath *)indexPath {
    GorupLittleCell* cell = [tableView dequeueReusableCellWithIdentifier:@"GorupLittleCell"];
    if(cell == nil) {
        cell = [[GorupLittleCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"GorupLittleCell"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }
    BMXRosterItem* roster = [self rosterAtIndexPath:indexPath];
    NSString* idStr = [NSString stringWithFormat:@"%lld", roster.rosterId];
    NSString* dicIdValue = [self.selectedUids objectForKey:idStr];
    BOOL isSelected = ([dicIdValue isEqualToString:@"0"] || dicIdValue == nil) ? NO : YES;
    NSString* name = [MAXUtils getRosterDisplayName:roster];
    [cell setAvatarStr:roster.avatarUrl RosterName:name Selected:isSelected];
    [cell setDlownAvatar:roster Selected:isSelected];
    return cell;
}

- (UITableViewCell *)buildGroupBaseInfoCell:(UITableView *)tableView {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"create_group_base_info_cell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"create_group_base_info_cell"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;

        UITextField *nameField = [[UITextField alloc] initWithFrame:CGRectMake(15, 20, MAXScreenW - 30, 34)];
        nameField.attributedPlaceholder = [self createGroupPlaceholderWithText:@"请输入群名称"];
        nameField.clearButtonMode = UITextFieldViewModeWhileEditing;
        nameField.font = [UIFont systemFontOfSize:16];
        nameField.delegate = self;
        nameField.tag = 102;
        [nameField addTarget:self action:@selector(groupNameChanged:) forControlEvents:UIControlEventEditingChanged];
        [cell.contentView addSubview:nameField];

        UILabel *counterLabel = [[UILabel alloc] initWithFrame:CGRectMake(15, 58, MAXScreenW - 30, 16)];
        counterLabel.font = [UIFont systemFontOfSize:12];
        counterLabel.textColor = [UIColor lh_colorWithHex:0x999999];
        counterLabel.textAlignment = NSTextAlignmentRight;
        counterLabel.tag = 103;
        [cell.contentView addSubview:counterLabel];
    }

    UITextField *nameField = [cell.contentView viewWithTag:102];
    UILabel *counterLabel = [cell.contentView viewWithTag:103];
    nameField.text = self.groupNameText;
    counterLabel.text = [NSString stringWithFormat:@"%lu/20", (unsigned long)self.groupNameText.length];
    return cell;
}

- (UITableViewCell *)buildChatroomSwitchCell:(UITableView *)tableView {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"create_group_chatroom_switch_cell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"create_group_chatroom_switch_cell"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.textLabel.text = @"是否创建聊天室";
        cell.textLabel.font = [UIFont systemFontOfSize:16];

        UISwitch *sw = [[UISwitch alloc] initWithFrame:CGRectZero];
        sw.tag = 201;
        [sw addTarget:self action:@selector(chatroomSwitchChanged:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
    }
    UISwitch *sw = (UISwitch *)cell.accessoryView;
    sw.on = self.isChatroom;
    return cell;
}

- (UITableViewCell *)buildDescriptionCell:(UITableView *)tableView {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"create_group_desc_cell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"create_group_desc_cell"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;

        UITextView *textView = [[UITextView alloc] initWithFrame:CGRectMake(11, 8, MAXScreenW - 22, 90)];
        textView.font = [UIFont systemFontOfSize:15];
        textView.delegate = self;
        textView.tag = 301;
        [cell.contentView addSubview:textView];

        UILabel *placeholderLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, 15, MAXScreenW - 44, 20)];
        placeholderLabel.font = [UIFont systemFontOfSize:15];
        placeholderLabel.textColor = [UIColor lh_colorWithHex:0xC0C4CC];
        placeholderLabel.text = @"输入群简介，让大家了解这个群";
        placeholderLabel.tag = 302;
        [cell.contentView addSubview:placeholderLabel];

        UILabel *counterLabel = [[UILabel alloc] initWithFrame:CGRectMake(15, 102, MAXScreenW - 30, 16)];
        counterLabel.font = [UIFont systemFontOfSize:12];
        counterLabel.textColor = [UIColor lh_colorWithHex:0x999999];
        counterLabel.textAlignment = NSTextAlignmentRight;
        counterLabel.tag = 303;
        [cell.contentView addSubview:counterLabel];
    }

    UITextView *textView = [cell.contentView viewWithTag:301];
    UILabel *placeholderLabel = [cell.contentView viewWithTag:302];
    UILabel *counterLabel = [cell.contentView viewWithTag:303];
    textView.text = self.groupDescText;
    placeholderLabel.hidden = self.groupDescText.length > 0;
    counterLabel.text = [NSString stringWithFormat:@"%lu/100", (unsigned long)self.groupDescText.length];
    return cell;
}

- (UITableViewCell *)buildInvitationCell:(UITableView *)tableView {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"create_group_invite_cell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"create_group_invite_cell"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;

        UITextField *inviteField = [[UITextField alloc] initWithFrame:CGRectMake(15, 0, MAXScreenW - 30, 56)];
        inviteField.attributedPlaceholder = [self createGroupPlaceholderWithText:@"请输入群邀请信息"];
        inviteField.clearButtonMode = UITextFieldViewModeWhileEditing;
        inviteField.font = [UIFont systemFontOfSize:16];
        inviteField.delegate = self;
        inviteField.tag = 401;
        [inviteField addTarget:self action:@selector(inviteMessageChanged:) forControlEvents:UIControlEventEditingChanged];
        [cell.contentView addSubview:inviteField];
    }

    UITextField *inviteField = [cell.contentView viewWithTag:401];
    inviteField.text = self.groupInviteText;
    return cell;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (!self.isCreateInfoMode) {
        return [self buildMemberSelectCell:tableView indexPath:indexPath];
    }

    if (indexPath.section == 0) {
        return [self buildGroupBaseInfoCell:tableView];
    }
    if (indexPath.section == 1) {
        return [self buildChatroomSwitchCell:tableView];
    }
    if (indexPath.row == 0) {
        return [self buildDescriptionCell:tableView];
    }
    return [self buildInvitationCell:tableView];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    if (self.isCreateInfoMode) {
        [tableView deselectRowAtIndexPath:indexPath animated:YES];
        return;
    }

    BMXRosterItem* roster = [self rosterAtIndexPath:indexPath];
    NSString* idStr = [NSString stringWithFormat:@"%lld", roster.rosterId];
    NSString* selected = [self.selectedUids objectForKey:idStr];
    NSString* ret = [selected isEqualToString:@"0"] || selected == nil ? @"1" : @"0";
    [self.selectedUids setObject:ret forKey:idStr];
    [self.tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationAutomatic];
}

- (UITableView *)tableView {
    if (!_tableView) {
        CGFloat x = 0;
        CGFloat y = NavHeight;
        CGFloat w = MAXScreenW;
        CGFloat h = MAXScreenH - NavHeight;
        UITableViewStyle style = self.isCreateInfoMode ? UITableViewStyleGrouped : UITableViewStylePlain;
        _tableView = [[UITableView alloc] initWithFrame:CGRectMake(x, y, w, h) style:style];
        _tableView.delegate = self;
        _tableView.dataSource = self;
        _tableView.backgroundColor = [UIColor lh_colorWithHex:0xF5F6F8];
        _tableView.separatorStyle = UITableViewCellSeparatorStyleSingleLine;
        _tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    }
    return _tableView;
}

#pragma mark - Form Handlers
- (void)groupNameChanged:(UITextField *)textField {
    if (textField.text.length > 20) {
        textField.text = [textField.text substringToIndex:20];
    }
    self.groupNameText = textField.text ?: @"";
    [self updateCreateButtonState];
    UITableViewCell *cell = [self.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:0]];
    UILabel *counterLabel = [cell.contentView viewWithTag:103];
    counterLabel.text = [NSString stringWithFormat:@"%lu/20", (unsigned long)self.groupNameText.length];
}

- (void)inviteMessageChanged:(UITextField *)textField {
    self.groupInviteText = textField.text ?: @"";
}

- (void)chatroomSwitchChanged:(UISwitch *)sw {
    self.isChatroom = sw.on;
}

- (void)textViewDidChange:(UITextView *)textView {
    NSString *text = textView.text ?: @"";
    if (text.length > 100) {
        text = [text substringToIndex:100];
        textView.text = text;
    }
    self.groupDescText = text;
    UITableViewCell *cell = [self.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:2]];
    UILabel *placeholderLabel = [cell.contentView viewWithTag:302];
    UILabel *counterLabel = [cell.contentView viewWithTag:303];
    placeholderLabel.hidden = self.groupDescText.length > 0;
    counterLabel.text = [NSString stringWithFormat:@"%lu/100", (unsigned long)self.groupDescText.length];
}

- (BOOL)textView:(UITextView *)textView shouldChangeTextInRange:(NSRange)range replacementText:(NSString *)text {
    NSString *newText = [textView.text stringByReplacingCharactersInRange:range withString:text];
    return newText.length <= 100;
}

- (void)updateCreateButtonState {
    if (!self.isCreateInfoMode) {
        return;
    }
    BOOL enabled = self.groupNameText.length > 0;
    self.navRightButton.enabled = enabled;
    UIColor *color = enabled ? [UIColor lh_colorWithHex:0x0079F4] : [UIColor lh_colorWithHex:0xC0C4CC];
    [self.navRightButton setTitleColor:color forState:UIControlStateNormal];
}

#pragma mark - Actions
- (void)touchedRightBar {
    if (self.isAt == YES) {
        [self handleAtMentionSelection];
        return;
    }

    if (!self.isCreateInfoMode) {
        [self gotoCreateInfoPage];
        return;
    }

    [self createGroup];
}

- (void)handleAtMentionSelection {
    NSArray* allKey = self.selectedUids.allKeys;
    NSMutableArray *arry =[NSMutableArray array];
    for (NSString* idkey in allKey) {
        for (BMXRosterItem *roster in self.rosterArray) {
            if ([[self.selectedUids objectForKey:idkey] isEqualToString:@"1"] && roster.rosterId == [idkey longLongValue]) {
                [arry addObject:roster];
            }
        }
    }
    if (self.delegate && [self.delegate respondsToSelector:@selector(atgroupmemberVCdidPopToLastVC:)]) {
        [self.delegate atgroupmemberVCdidPopToLastVC:arry];
        [self.navigationController popViewControllerAnimated:YES];
        self.isAt = NO;
    }
}

- (void)gotoCreateInfoPage {
    BOOL hasSelected = NO;
    for (NSString *key in self.selectedUids.allKeys) {
        if ([[self.selectedUids objectForKey:key] isEqualToString:@"1"]) {
            hasSelected = YES;
            break;
        }
    }
    if (!hasSelected) {
        UIAlertController* alert = [UIAlertController alertControllerWithTitle:@"提示" message:@"请先选择群成员" preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }

    GroupCreateViewController *infoVC = [[GroupCreateViewController alloc] initWithSelectedUids:self.selectedUids rosterArray:self.rosterArray];
    infoVC.isAt = NO;
    [self.navigationController pushViewController:infoVC animated:YES];
}

- (void)createGroup {
    NSString *name = [self.groupNameText stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (name.length == 0) {
        return;
    }

    ListOfLongLong* ids = [[ListOfLongLong alloc] init];
    for (NSString* idkey in self.selectedUids.allKeys) {
        if ([[self.selectedUids objectForKey:idkey] isEqualToString:@"1"]) {
            long long uid = [idkey longLongValue];
            [ids addWithX:&uid];
        }
    }

    BMXGroupServiceCreateGroupOptions *option = [[BMXGroupServiceCreateGroupOptions alloc] initWithName:name description:self.groupDescText ?: @"" isPublic:YES];
    [option setMMessage:self.groupInviteText ?: @""];
    [option setMMembers:ids];
    [option setMIsChatroom:self.isChatroom];

    [[[BMXClient sharedClient] groupService] createWithOptions:option completion:^(BMXGroup *group, BMXError *error) {
        if (!error) {
            [[NSNotificationCenter defaultCenter] postNotificationName:@"KGroupListModified" object:nil];
            NSInteger currentIndex = [self.navigationController.viewControllers indexOfObject:self];
            if (currentIndex != NSNotFound && currentIndex >= 2) {
                [self.navigationController popToViewController:[self.navigationController.viewControllers objectAtIndex:currentIndex - 2] animated:YES];
            } else {
                [self.navigationController popViewControllerAnimated:YES];
            }
        }
    }];
}

- (void)setUpNavItem {
    if (self.isAt == YES) {
        [self setNavigationBarTitle:NSLocalizedString(@"Select_who_to_alert", @"选择提醒的人") navLeftButtonIcon:@"blackback" navRightButtonTitle:NSLocalizedString(@"Save", @"保存")];
        [self.navRightButton addTarget:self action:@selector(touchedRightBar) forControlEvents:UIControlEventTouchUpInside];
        return;
    }

    if (self.isCreateInfoMode) {
        [self setNavigationBarTitle:@"填写群信息" navLeftButtonIcon:@"blackback" navRightButtonTitle:@"创建"];
        [self.navRightButton addTarget:self action:@selector(touchedRightBar) forControlEvents:UIControlEventTouchUpInside];
        [self updateCreateButtonState];
    } else {
        [self setNavigationBarTitle:NSLocalizedString(@"Create_group", @"创建群组") navLeftButtonIcon:@"blackback" navRightButtonTitle:NSLocalizedString(@"Save", @"保存")];
        [self.navRightButton addTarget:self action:@selector(touchedRightBar) forControlEvents:UIControlEventTouchUpInside];
    }
}

@end
