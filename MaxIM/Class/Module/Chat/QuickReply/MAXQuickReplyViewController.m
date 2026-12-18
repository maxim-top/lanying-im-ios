#import "MAXQuickReplyViewController.h"
#import "MAXQuickReplyEditorViewController.h"
#import "MAXQuickReplyModels.h"
#import "QuickReplyStorage.h"
#import "QuickReplyApi.h"
#import "UIViewController+CustomNavigationBar.h"
#import "UIView+BMXframe.h"

@interface MAXQuickReplyViewController () <UITableViewDelegate, UITableViewDataSource, UIDocumentPickerDelegate>

@property (nonatomic, copy) MAXQuickReplySelectionHandler selectionHandler;
@property (nonatomic, strong) MAXQuickReplyStore *store;
@property (nonatomic, assign) NSInteger selectedGroupIndex;

@property (nonatomic, strong) UIView *contentContainer;
@property (nonatomic, strong) UITableView *groupTableView;
@property (nonatomic, strong) UITableView *replyTableView;
@property (nonatomic, strong) UIView *replyEmptyView;

@end

@implementation MAXQuickReplyViewController

- (instancetype)initWithSelectionHandler:(MAXQuickReplySelectionHandler)selectionHandler {
    self = [super init];
    if (self) {
        _selectionHandler = [selectionHandler copy];
        _store = [QuickReplyStorage defaultStore];
        _selectedGroupIndex = _store.groups.count > 0 ? 0 : NSNotFound;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor lh_colorWithHex:0xf4f5f7];
    [self setNavigationBarTitle:NSLocalizedString(@"quick_reply_title", nil)
              navLeftButtonIcon:@"blackback"
             navRightButtonIcon:@"chatNavMore"];
    [self.navRightButton addTarget:self action:@selector(showQuickReplyMenu) forControlEvents:UIControlEventTouchUpInside];
    [self setupContentArea];
    [self reloadContentState];
    [self fetchRemoteQuickReplies];
}

- (void)fetchRemoteQuickReplies {
    QuickReplyApi *api = [[QuickReplyApi alloc] init];
    [api fetchQuickReplyListWithCompletion:^(BOOL success, NSArray<MAXQuickReplyItem *> * _Nullable items, NSError * _Nullable error) {
        if (success) {
            // 无论是否有数据都覆盖本地（清空旧缓存）
            dispatch_async(dispatch_get_main_queue(), ^{
                [self replaceLocalStoreWithRemoteItems:items ?: @[]];
            });
        }
    }];
}

- (void)replaceLocalStoreWithRemoteItems:(NSArray<MAXQuickReplyItem *> *)remoteItems {
    NSMutableArray<MAXQuickReplyGroup *> *localEmptyGroups = [NSMutableArray array];
    for (MAXQuickReplyGroup *group in self.store.groups) {
        if (group.items.count == 0) {
            [localEmptyGroups addObject:group];
        }
    }
    [self.store.groups removeAllObjects];

    // 按服务端 group 字段分组重建本地 store
    NSMutableDictionary<NSString *, MAXQuickReplyGroup *> *groupMap = [NSMutableDictionary dictionary];
    NSMutableArray<MAXQuickReplyGroup *> *orderedGroups = [NSMutableArray array];

    for (MAXQuickReplyItem *item in remoteItems) {
        NSString *groupName = item.group.length > 0 ? item.group : NSLocalizedString(@"quick_reply_add_group", nil);
        MAXQuickReplyGroup *group = groupMap[groupName];
        if (!group) {
            group = [MAXQuickReplyGroup groupWithName:groupName];
            groupMap[groupName] = group;
            [orderedGroups addObject:group];
        }
        [group.items addObject:item];
    }

    for (MAXQuickReplyGroup *group in localEmptyGroups) {
        if (group.name.length == 0 || groupMap[group.name]) {
            continue;
        }
        group.items = group.items ? [group.items mutableCopy] : [NSMutableArray array];
        groupMap[group.name] = group;
        [orderedGroups addObject:group];
    }

    [self.store.groups addObjectsFromArray:orderedGroups];
    [self saveStore];
    [self reloadContentState];
}

- (void)setupContentArea {
    CGFloat top = NavHeight;
    self.contentContainer = [[UIView alloc] initWithFrame:CGRectMake(0, top, self.view.bmx_width, self.view.bmx_height - top)];
    self.contentContainer.backgroundColor = [UIColor lh_colorWithHex:0xf4f5f7];
    [self.view addSubview:self.contentContainer];

    CGFloat groupWidth = 120;
    self.groupTableView = [[UITableView alloc] initWithFrame:CGRectMake(0, 0, groupWidth, self.contentContainer.bmx_height) style:UITableViewStylePlain];
    self.groupTableView.delegate = self;
    self.groupTableView.dataSource = self;
    self.groupTableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.groupTableView.backgroundColor = [UIColor lh_colorWithHex:0xf4f5f7];
    self.groupTableView.rowHeight = 64;
    UILongPressGestureRecognizer *groupLongPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleGroupLongPress:)];
    [self.groupTableView addGestureRecognizer:groupLongPress];
    [self.contentContainer addSubview:self.groupTableView];

    self.replyTableView = [[UITableView alloc] initWithFrame:CGRectMake(groupWidth, 0, self.contentContainer.bmx_width - groupWidth, self.contentContainer.bmx_height) style:UITableViewStylePlain];
    self.replyTableView.delegate = self;
    self.replyTableView.dataSource = self;
    self.replyTableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.replyTableView.backgroundColor = [UIColor whiteColor];
    self.replyTableView.rowHeight = 72;
    UILongPressGestureRecognizer *replyLongPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleReplyLongPress:)];
    [self.replyTableView addGestureRecognizer:replyLongPress];
    [self.contentContainer addSubview:self.replyTableView];

    self.replyEmptyView = [[UIView alloc] initWithFrame:self.replyTableView.frame];
    self.replyEmptyView.backgroundColor = [UIColor whiteColor];
    UILabel *emptyLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    emptyLabel.tag = 301;
    emptyLabel.text = NSLocalizedString(@"quick_reply_empty_no_reply", nil);
    emptyLabel.textColor = [UIColor lh_colorWithHex:0x999999];
    emptyLabel.font = [UIFont systemFontOfSize:14];
    emptyLabel.textAlignment = NSTextAlignmentCenter;
    [self.replyEmptyView addSubview:emptyLabel];

    UIButton *emptyActionButton = [UIButton buttonWithType:UIButtonTypeSystem];
    emptyActionButton.tag = 302;
    emptyActionButton.titleLabel.font = [UIFont systemFontOfSize:16];
    emptyActionButton.backgroundColor = [UIColor whiteColor];
    emptyActionButton.layer.cornerRadius = 8;
    [emptyActionButton setTitleColor:[UIColor colorWithRed:0 green:121/255.0 blue:244/255.0 alpha:1] forState:UIControlStateNormal];
    [self.replyEmptyView addSubview:emptyActionButton];
    [self.contentContainer addSubview:self.replyEmptyView];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (tableView == self.groupTableView) {
        return self.store.groups.count;
    }
    return [self currentGroup].items.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (tableView == self.groupTableView) {
        return [self groupCellForTableView:tableView indexPath:indexPath];
    }
    return [self replyCellForTableView:tableView indexPath:indexPath];
}

- (UITableViewCell *)groupCellForTableView:(UITableView *)tableView indexPath:(NSIndexPath *)indexPath {
    static NSString *identifier = @"MAXQuickReplyGroupCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
    UIView *indicator = nil;
    UILabel *nameLabel = nil;
    UILabel *countLabel = nil;
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:identifier];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.backgroundColor = [UIColor clearColor];

        indicator = [[UIView alloc] initWithFrame:CGRectMake(0, 10, 3, 44)];
        indicator.tag = 101;
        indicator.layer.cornerRadius = 1.5;
        [cell.contentView addSubview:indicator];

        nameLabel = [[UILabel alloc] initWithFrame:CGRectMake(12, 12, 96, 18)];
        nameLabel.tag = 102;
        nameLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
        nameLabel.textColor = [UIColor lh_colorWithHex:0x333333];
        [cell.contentView addSubview:nameLabel];

        countLabel = [[UILabel alloc] initWithFrame:CGRectMake(12, 34, 96, 16)];
        countLabel.tag = 103;
        countLabel.font = [UIFont systemFontOfSize:12];
        countLabel.textColor = [UIColor lh_colorWithHex:0x999999];
        [cell.contentView addSubview:countLabel];
    } else {
        indicator = [cell.contentView viewWithTag:101];
        nameLabel = [cell.contentView viewWithTag:102];
        countLabel = [cell.contentView viewWithTag:103];
    }

    MAXQuickReplyGroup *group = self.store.groups[indexPath.row];
    BOOL selected = indexPath.row == self.selectedGroupIndex;
    indicator.backgroundColor = [UIColor colorWithRed:0 green:121/255.0 blue:244/255.0 alpha:1];
    indicator.hidden = !selected;
    nameLabel.text = group.name;
    nameLabel.textColor = selected ? [UIColor colorWithRed:0 green:121/255.0 blue:244/255.0 alpha:1] : [UIColor lh_colorWithHex:0x333333];
    countLabel.text = [NSString stringWithFormat:NSLocalizedString(@"quick_reply_count_format", nil), (unsigned long)group.items.count];
    cell.contentView.backgroundColor = selected ? [UIColor whiteColor] : [UIColor clearColor];
    return cell;
}

- (UITableViewCell *)replyCellForTableView:(UITableView *)tableView indexPath:(NSIndexPath *)indexPath {
    static NSString *identifier = @"MAXQuickReplyItemCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
    UILabel *contentLabel = nil;
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:identifier];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.backgroundColor = [UIColor whiteColor];

        contentLabel = [[UILabel alloc] initWithFrame:CGRectMake(12, 12, tableView.bmx_width - 24, 48)];
        contentLabel.tag = 201;
        contentLabel.font = [UIFont systemFontOfSize:14];
        contentLabel.textColor = [UIColor lh_colorWithHex:0x333333];
        contentLabel.numberOfLines = 3;
        [cell.contentView addSubview:contentLabel];

        UIView *separator = [[UIView alloc] initWithFrame:CGRectMake(12, 71.5, tableView.bmx_width - 24, 0.5)];
        separator.backgroundColor = [UIColor lh_colorWithHex:0xf0f2f5];
        [cell.contentView addSubview:separator];
    } else {
        contentLabel = [cell.contentView viewWithTag:201];
    }

    MAXQuickReplyItem *item = [self currentGroup].items[indexPath.row];
    contentLabel.text = item.content.length > 0 ? item.content : item.title;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (tableView == self.groupTableView) {
        self.selectedGroupIndex = indexPath.row;
        [self reloadContentState];
        return;
    }

    MAXQuickReplyItem *item = [self currentGroup].items[indexPath.row];
    if (self.selectionHandler) {
        self.selectionHandler(item.content ?: @"");
    }
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)addGroupAction {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"quick_reply_new_group_title", nil) message:nil preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField * _Nonnull textField) {
        textField.placeholder = NSLocalizedString(@"quick_reply_new_group_placeholder", nil);
    }];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"quick_reply_cancel", nil) style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"quick_reply_save", nil) style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        NSString *name = [alert.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (name.length == 0) {
            return;
        }
        [weakSelf.store.groups addObject:[MAXQuickReplyGroup groupWithName:name]];
        weakSelf.selectedGroupIndex = weakSelf.store.groups.count - 1;
        [weakSelf saveStore];
        [weakSelf reloadContentState];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)addReplyAction {
    if (![self currentGroup]) {
        [self showError:NSLocalizedString(@"quick_reply_no_group_error", nil)];
        return;
    }
    [self presentEditorForGroupIndex:self.selectedGroupIndex itemIndex:NSNotFound];
}

- (void)showQuickReplyMenu {
    UIAlertController *menu = [UIAlertController alertControllerWithTitle:nil message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [menu addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"quick_reply_add_group", nil) style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        [self addGroupAction];
    }]];
    [menu addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"quick_reply_add_reply", nil) style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        [self addReplyAction];
    }]];
    [menu addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"quick_reply_import_csv", nil) style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        [self importAction];
    }]];
    [menu addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"quick_reply_export_csv", nil) style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        [self exportAction];
    }]];
    [menu addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"quick_reply_cancel", nil) style:UIAlertActionStyleCancel handler:nil]];

    UIPopoverPresentationController *popover = menu.popoverPresentationController;
    if (popover) {
        popover.sourceView = self.navRightButton;
        popover.sourceRect = self.navRightButton.bounds;
        popover.permittedArrowDirections = UIPopoverArrowDirectionUp;
    }
    [self presentViewController:menu animated:YES completion:nil];
}

- (void)deleteReplyInGroup:(MAXQuickReplyGroup *)group itemIndex:(NSInteger)itemIndex {
    if (!group || itemIndex < 0 || itemIndex >= (NSInteger)group.items.count) {
        return;
    }

    __weak typeof(self) weakSelf = self;
    MAXQuickReplyItem *item = group.items[itemIndex];
    if (item.serverId) {
        QuickReplyApi *api = [[QuickReplyApi alloc] init];
        [api deleteQuickReplyId:item.serverId completion:^(BOOL success, NSError * _Nullable error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (success) {
                    if (itemIndex < (NSInteger)group.items.count && group.items[itemIndex] == item) {
                        [group.items removeObjectAtIndex:itemIndex];
                    } else {
                        NSUInteger currentIndex = [group.items indexOfObjectIdenticalTo:item];
                        if (currentIndex != NSNotFound) {
                            [group.items removeObjectAtIndex:currentIndex];
                        }
                    }
                    [weakSelf saveStore];
                    [weakSelf reloadContentState];
                } else {
                    [weakSelf showError:error.localizedDescription ?: NSLocalizedString(@"quick_reply_op_failed", nil)];
                }
            });
        }];
    } else {
        [group.items removeObjectAtIndex:itemIndex];
        [weakSelf saveStore];
        [weakSelf reloadContentState];
    }
}

- (void)renameGroupAtIndex:(NSInteger)groupIndex {
    if (groupIndex < 0 || groupIndex >= (NSInteger)self.store.groups.count) {
        return;
    }
    MAXQuickReplyGroup *group = self.store.groups[groupIndex];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"quick_reply_edit_group_title", nil) message:nil preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField * _Nonnull textField) {
        textField.text = group.name;
    }];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"quick_reply_cancel", nil) style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"quick_reply_save", nil) style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        NSString *name = [alert.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (name.length == 0) {
            return;
        }
        [weakSelf updateGroup:group name:name];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)updateGroup:(MAXQuickReplyGroup *)group name:(NSString *)name {
    if (!group || name.length == 0) {
        return;
    }
    if ([group.name isEqualToString:name]) {
        return;
    }

    NSArray<MAXQuickReplyItem *> *items = [group.items copy];
    NSMutableArray<MAXQuickReplyItem *> *remoteItems = [NSMutableArray array];
    for (MAXQuickReplyItem *item in items) {
        if (item.serverId) {
            [remoteItems addObject:item];
        }
    }

    if (remoteItems.count == 0) {
        group.name = name;
        for (MAXQuickReplyItem *item in items) {
            item.group = name;
        }
        [self saveStore];
        [self reloadContentState];
        return;
    }

    QuickReplyApi *api = [[QuickReplyApi alloc] init];
    dispatch_group_t updateGroup = dispatch_group_create();
    __block NSError *updateError = nil;

    for (MAXQuickReplyItem *item in remoteItems) {
        dispatch_group_enter(updateGroup);
        [api updateQuickReplyId:item.serverId group:name text:item.content completion:^(BOOL success, NSError * _Nullable error) {
            if (!success && !updateError) {
                updateError = error ?: [NSError errorWithDomain:@"MAXQuickReplyRenameGroup"
                                                           code:-1
                                                       userInfo:@{NSLocalizedDescriptionKey: NSLocalizedString(@"quick_reply_op_failed", nil)}];
            }
            dispatch_group_leave(updateGroup);
        }];
    }

    __weak typeof(self) weakSelf = self;
    dispatch_group_notify(updateGroup, dispatch_get_main_queue(), ^{
        if (updateError) {
            [weakSelf showError:updateError.localizedDescription ?: NSLocalizedString(@"quick_reply_op_failed", nil)];
            return;
        }
        group.name = name;
        for (MAXQuickReplyItem *item in items) {
            item.group = name;
        }
        [weakSelf saveStore];
        [weakSelf reloadContentState];
    });
}

- (void)confirmDeleteGroupAtIndex:(NSInteger)groupIndex {
    if (groupIndex < 0 || groupIndex >= (NSInteger)self.store.groups.count) {
        return;
    }
    MAXQuickReplyGroup *group = self.store.groups[groupIndex];
    UIAlertController *confirm = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"quick_reply_delete_confirm_title", nil)
                                                                     message:group.name
                                                              preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) weakSelf = self;
    [confirm addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"quick_reply_cancel", nil) style:UIAlertActionStyleCancel handler:nil]];
    [confirm addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"quick_reply_confirm", nil) style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
        [weakSelf deleteGroupAtIndex:groupIndex];
    }]];
    [self presentViewController:confirm animated:YES completion:nil];
}

- (void)deleteGroupAtIndex:(NSInteger)groupIndex {
    if (groupIndex < 0 || groupIndex >= (NSInteger)self.store.groups.count) {
        return;
    }
    MAXQuickReplyGroup *group = self.store.groups[groupIndex];
    NSArray<MAXQuickReplyItem *> *items = [group.items copy];
    NSMutableArray<NSNumber *> *serverIds = [NSMutableArray array];
    for (MAXQuickReplyItem *item in items) {
        if (item.serverId) {
            [serverIds addObject:item.serverId];
        }
    }

    if (serverIds.count > 0) {
        QuickReplyApi *api = [[QuickReplyApi alloc] init];
        dispatch_group_t deleteGroup = dispatch_group_create();
        __block NSError *deleteError = nil;

        for (NSNumber *serverId in serverIds) {
            dispatch_group_enter(deleteGroup);
            [api deleteQuickReplyId:serverId completion:^(BOOL success, NSError * _Nullable error) {
                if (!success && !deleteError) {
                    deleteError = error ?: [NSError errorWithDomain:@"MAXQuickReplyDeleteGroup"
                                                               code:-1
                                                           userInfo:@{NSLocalizedDescriptionKey: NSLocalizedString(@"quick_reply_op_failed", nil)}];
                }
                dispatch_group_leave(deleteGroup);
            }];
        }

        __weak typeof(self) weakSelf = self;
        dispatch_group_notify(deleteGroup, dispatch_get_main_queue(), ^{
            if (deleteError) {
                [weakSelf showError:deleteError.localizedDescription ?: NSLocalizedString(@"quick_reply_op_failed", nil)];
                return;
            }
            [weakSelf removeLocalGroup:group fallbackIndex:groupIndex];
        });
        return;
    }

    [self removeLocalGroup:group fallbackIndex:groupIndex];
}

- (void)removeLocalGroup:(MAXQuickReplyGroup *)group fallbackIndex:(NSInteger)groupIndex {
    NSUInteger currentIndex = [self.store.groups indexOfObjectIdenticalTo:group];
    if (currentIndex == NSNotFound) {
        if (groupIndex < 0 || groupIndex >= (NSInteger)self.store.groups.count) {
            return;
        }
        currentIndex = groupIndex;
    }
    [self.store.groups removeObjectAtIndex:currentIndex];
    if (self.store.groups.count == 0) {
        self.selectedGroupIndex = NSNotFound;
    } else if (self.selectedGroupIndex >= self.store.groups.count) {
        self.selectedGroupIndex = self.store.groups.count - 1;
    } else if (self.selectedGroupIndex > (NSInteger)currentIndex) {
        self.selectedGroupIndex -= 1;
    }
    [self saveStore];
    [self reloadContentState];
}

- (void)handleGroupLongPress:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state != UIGestureRecognizerStateBegan) {
        return;
    }
    NSIndexPath *indexPath = [self.groupTableView indexPathForRowAtPoint:[gesture locationInView:self.groupTableView]];
    if (!indexPath || indexPath.row >= self.store.groups.count) {
        return;
    }
    [self showGroupActionMenuAtIndex:indexPath.row sourceView:self.groupTableView sourceRect:[self.groupTableView rectForRowAtIndexPath:indexPath]];
}

- (void)showGroupActionMenuAtIndex:(NSInteger)groupIndex sourceView:(UIView *)sourceView sourceRect:(CGRect)sourceRect {
    if (groupIndex < 0 || groupIndex >= (NSInteger)self.store.groups.count) {
        return;
    }
    MAXQuickReplyGroup *group = self.store.groups[groupIndex];
    UIAlertController *menu = [UIAlertController alertControllerWithTitle:group.name message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [menu addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"quick_reply_rename_group", nil) style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        [self renameGroupAtIndex:groupIndex];
    }]];
    [menu addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"quick_reply_delete_group", nil) style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *action) {
        [self confirmDeleteGroupAtIndex:groupIndex];
    }]];
    [menu addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"quick_reply_cancel", nil) style:UIAlertActionStyleCancel handler:nil]];

    UIPopoverPresentationController *popover = menu.popoverPresentationController;
    if (popover) {
        popover.sourceView = sourceView;
        popover.sourceRect = sourceRect;
        popover.permittedArrowDirections = UIPopoverArrowDirectionAny;
    }
    [self presentViewController:menu animated:YES completion:nil];
}

- (void)handleReplyLongPress:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state != UIGestureRecognizerStateBegan) {
        return;
    }
    NSIndexPath *indexPath = [self.replyTableView indexPathForRowAtPoint:[gesture locationInView:self.replyTableView]];
    MAXQuickReplyGroup *group = [self currentGroup];
    if (!indexPath || indexPath.row >= group.items.count) {
        return;
    }
    [self presentEditorForGroupIndex:self.selectedGroupIndex itemIndex:indexPath.row];
}

- (void)presentEditorForGroupIndex:(NSInteger)groupIndex itemIndex:(NSUInteger)itemIndex {
    if (groupIndex < 0 || groupIndex >= (NSInteger)self.store.groups.count) {
        return;
    }
    MAXQuickReplyGroup *group = self.store.groups[groupIndex];
    if (itemIndex != NSNotFound && itemIndex >= group.items.count) {
        return;
    }
    group.items = group.items ? [group.items mutableCopy] : [NSMutableArray array];
    MAXQuickReplyItem *editingItem = itemIndex == NSNotFound ? nil : group.items[itemIndex];
    __weak typeof(self) weakSelf = self;
    MAXQuickReplyEditorViewController *editor = [[MAXQuickReplyEditorViewController alloc] initWithGroups:self.store.groups selectedGroup:group editingItem:editingItem saveHandler:^(MAXQuickReplyGroup *selectedGroup, NSString *title, NSString *content) {
        MAXQuickReplyItem *targetItem = editingItem;
        BOOL moveToAnotherGroup = editingItem && ![selectedGroup.identifier isEqualToString:group.identifier];
        group.items = group.items ? [group.items mutableCopy] : [NSMutableArray array];
        selectedGroup.items = selectedGroup.items ? [selectedGroup.items mutableCopy] : [NSMutableArray array];

        if (!targetItem) {
            // 新建：先请求 API，成功后再写本地
            QuickReplyApi *api = [[QuickReplyApi alloc] init];
            [api createQuickReplyWithGroup:selectedGroup.name text:content completion:^(BOOL success, MAXQuickReplyItem * _Nullable item, NSError * _Nullable error) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (success && item) {
                        [selectedGroup.items addObject:item];
                        [weakSelf saveStore];
                        [weakSelf reloadContentState];
                    } else {
                        [weakSelf showError:error.localizedDescription ?: NSLocalizedString(@"quick_reply_op_failed", nil)];
                    }
                });
            }];
        } else {
            // 更新：先请求 API，成功后再写本地
            if (targetItem.serverId) {
                QuickReplyApi *api = [[QuickReplyApi alloc] init];
                [api updateQuickReplyId:targetItem.serverId group:selectedGroup.name text:content completion:^(BOOL success, NSError * _Nullable error) {
                    dispatch_async(dispatch_get_main_queue(), ^{
                        if (success) {
                            targetItem.title = title;
                            targetItem.content = content;
                            if (moveToAnotherGroup) {
                                NSUInteger currentIndex = [group.items indexOfObjectIdenticalTo:targetItem];
                                if (currentIndex != NSNotFound) {
                                    [group.items removeObjectAtIndex:currentIndex];
                                }
                                [selectedGroup.items addObject:targetItem];
                            }
                            weakSelf.selectedGroupIndex = [weakSelf.store.groups indexOfObject:selectedGroup];
                            [weakSelf saveStore];
                            [weakSelf reloadContentState];
                        } else {
                            [weakSelf showError:error.localizedDescription ?: NSLocalizedString(@"quick_reply_op_failed", nil)];
                        }
                    });
                }];
            } else {
                // 无 serverId（本地数据），直接更新本地
                targetItem.title = title;
                targetItem.content = content;
                if (moveToAnotherGroup) {
                    NSUInteger currentIndex = [group.items indexOfObjectIdenticalTo:targetItem];
                    if (currentIndex != NSNotFound) {
                        [group.items removeObjectAtIndex:currentIndex];
                    }
                    [selectedGroup.items addObject:targetItem];
                }
                weakSelf.selectedGroupIndex = [weakSelf.store.groups indexOfObject:selectedGroup];
                [weakSelf saveStore];
                [weakSelf reloadContentState];
            }
        }
    } deleteHandler:^{
        [weakSelf deleteReplyInGroup:group itemIndex:itemIndex];
    }];
    [self.navigationController pushViewController:editor animated:YES];
}

- (void)importAction {
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initWithDocumentTypes:@[@"public.comma-separated-values-text", @"public.text"] inMode:UIDocumentPickerModeOpen];
    picker.delegate = self;
    picker.modalPresentationStyle = UIModalPresentationFullScreen;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)exportAction {
    NSString *csv = [MAXQuickReplyCSVSerializer CSVStringFromStore:self.store];
    NSString *filePath = [NSTemporaryDirectory() stringByAppendingPathComponent:@"quick_reply.csv"];
    NSError *writeError = nil;
    [csv writeToFile:filePath atomically:YES encoding:NSUTF8StringEncoding error:&writeError];
    if (writeError) {
        [self showError:writeError.localizedDescription];
        return;
    }
    UIActivityViewController *activityVC = [[UIActivityViewController alloc] initWithActivityItems:@[[NSURL fileURLWithPath:filePath]] applicationActivities:nil];
    [self presentViewController:activityVC animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentAtURL:(NSURL *)url {
    BOOL fileUrlAuthorized = [url startAccessingSecurityScopedResource];
    if (!fileUrlAuthorized) {
        return;
    }
    NSError *error = nil;
    NSData *data = [NSData dataWithContentsOfURL:url options:NSDataReadingMappedIfSafe error:&error];
    [url stopAccessingSecurityScopedResource];
    if (error) {
        [self showError:error.localizedDescription];
        return;
    }
    NSString *csv = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    NSError *parseError = nil;
    MAXQuickReplyStore *store = [MAXQuickReplyCSVSerializer storeFromCSVString:csv error:&parseError];
    if (!store) {
        [self showError:parseError.localizedDescription ?: NSLocalizedString(@"quick_reply_op_failed", nil)];
        return;
    }
    [self importStoreToRemote:store];
}

- (void)importStoreToRemote:(MAXQuickReplyStore *)importedStore {
    NSArray<NSNumber *> *existingServerIds = [self existingServerIdsForStore:self.store];
    QuickReplyApi *api = [[QuickReplyApi alloc] init];
    dispatch_group_t deleteGroup = dispatch_group_create();
    __block NSError *syncError = nil;

    for (NSNumber *serverId in existingServerIds) {
        dispatch_group_enter(deleteGroup);
        [api deleteQuickReplyId:serverId completion:^(BOOL success, NSError * _Nullable error) {
            if (!success && !syncError) {
                syncError = error ?: [NSError errorWithDomain:@"MAXQuickReplyImport"
                                                         code:-1
                                                     userInfo:@{NSLocalizedDescriptionKey: NSLocalizedString(@"quick_reply_op_failed", nil)}];
            }
            dispatch_group_leave(deleteGroup);
        }];
    }

    __weak typeof(self) weakSelf = self;
    dispatch_group_notify(deleteGroup, dispatch_get_main_queue(), ^{
        if (syncError) {
            [weakSelf showError:syncError.localizedDescription ?: NSLocalizedString(@"quick_reply_op_failed", nil)];
            return;
        }
        [weakSelf createImportedStoreOnRemote:importedStore api:api];
    });
}

- (NSArray<NSNumber *> *)existingServerIdsForStore:(MAXQuickReplyStore *)store {
    NSMutableArray<NSNumber *> *serverIds = [NSMutableArray array];
    for (MAXQuickReplyGroup *group in store.groups) {
        for (MAXQuickReplyItem *item in group.items) {
            if (item.serverId) {
                [serverIds addObject:item.serverId];
            }
        }
    }
    return [serverIds copy];
}

- (void)createImportedStoreOnRemote:(MAXQuickReplyStore *)importedStore api:(QuickReplyApi *)api {
    dispatch_group_t createGroup = dispatch_group_create();
    __block NSError *syncError = nil;

    for (MAXQuickReplyGroup *group in importedStore.groups) {
        for (MAXQuickReplyItem *item in group.items) {
            dispatch_group_enter(createGroup);
            [api createQuickReplyWithGroup:group.name text:item.content completion:^(BOOL success, MAXQuickReplyItem * _Nullable createdItem, NSError * _Nullable error) {
                if (success && createdItem) {
                    item.serverId = createdItem.serverId;
                    item.group = createdItem.group.length > 0 ? createdItem.group : group.name;
                    item.title = createdItem.title.length > 0 ? createdItem.title : item.content;
                    item.content = createdItem.content.length > 0 ? createdItem.content : item.content;
                } else if (!syncError) {
                    syncError = error ?: [NSError errorWithDomain:@"MAXQuickReplyImport"
                                                             code:-1
                                                         userInfo:@{NSLocalizedDescriptionKey: NSLocalizedString(@"quick_reply_op_failed", nil)}];
                }
                dispatch_group_leave(createGroup);
            }];
        }
    }

    __weak typeof(self) weakSelf = self;
    dispatch_group_notify(createGroup, dispatch_get_main_queue(), ^{
        if (syncError) {
            [weakSelf showError:syncError.localizedDescription ?: NSLocalizedString(@"quick_reply_op_failed", nil)];
            return;
        }
        weakSelf.store = importedStore;
        weakSelf.selectedGroupIndex = weakSelf.store.groups.count > 0 ? 0 : NSNotFound;
        [weakSelf saveStore];
        [weakSelf reloadContentState];
    });
}

- (void)saveStore {
    self.store = [self.store normalizedStore];
    [QuickReplyStorage saveObject:self.store];
}

- (void)reloadContentState {
    if (self.store.groups.count == 0) {
        self.selectedGroupIndex = NSNotFound;
    } else if (self.selectedGroupIndex == NSNotFound || self.selectedGroupIndex >= self.store.groups.count) {
        self.selectedGroupIndex = 0;
    }
    [self.groupTableView reloadData];
    [self.replyTableView reloadData];

    BOOL hasGroup = self.store.groups.count > 0;
    BOOL hasReply = [self currentGroup].items.count > 0;
    self.groupTableView.hidden = !hasGroup;
    self.replyTableView.hidden = !hasGroup || !hasReply;
    self.replyEmptyView.hidden = !hasGroup || hasReply;

    if (!hasGroup) {
        UILabel *emptyLabel = [self.replyEmptyView viewWithTag:301];
        UIButton *emptyActionButton = [self.replyEmptyView viewWithTag:302];
        emptyLabel.text = NSLocalizedString(@"quick_reply_empty_no_group", nil);
        self.replyEmptyView.hidden = NO;
        self.replyEmptyView.frame = CGRectMake(0, 0, self.contentContainer.bmx_width, self.contentContainer.bmx_height);
        emptyLabel.frame = CGRectMake(16, self.replyEmptyView.bmx_height / 2.0 - 42, self.replyEmptyView.bmx_width - 32, 24);
        emptyActionButton.hidden = NO;
        emptyActionButton.frame = CGRectMake((self.replyEmptyView.bmx_width - 160) / 2.0, CGRectGetMaxY(emptyLabel.frame) + 12, 160, 40);
        [emptyActionButton setTitle:NSLocalizedString(@"quick_reply_add_group", nil) forState:UIControlStateNormal];
        [emptyActionButton removeTarget:nil action:NULL forControlEvents:UIControlEventTouchUpInside];
        [emptyActionButton addTarget:self action:@selector(addGroupAction) forControlEvents:UIControlEventTouchUpInside];
    } else {
        UILabel *emptyLabel = [self.replyEmptyView viewWithTag:301];
        UIButton *emptyActionButton = [self.replyEmptyView viewWithTag:302];
        emptyLabel.text = NSLocalizedString(@"quick_reply_empty_no_reply", nil);
        self.replyEmptyView.frame = self.replyTableView.frame;
        emptyLabel.frame = CGRectMake(16, self.replyEmptyView.bmx_height / 2.0 - 42, self.replyEmptyView.bmx_width - 32, 24);
        emptyActionButton.hidden = NO;
        emptyActionButton.frame = CGRectMake((self.replyEmptyView.bmx_width - 160) / 2.0, CGRectGetMaxY(emptyLabel.frame) + 12, 160, 40);
        [emptyActionButton setTitle:NSLocalizedString(@"quick_reply_add_reply", nil) forState:UIControlStateNormal];
        [emptyActionButton removeTarget:nil action:NULL forControlEvents:UIControlEventTouchUpInside];
        [emptyActionButton addTarget:self action:@selector(addReplyAction) forControlEvents:UIControlEventTouchUpInside];
    }
}

- (MAXQuickReplyGroup *)currentGroup {
    if (self.selectedGroupIndex == NSNotFound || self.selectedGroupIndex >= self.store.groups.count) {
        return nil;
    }
    return self.store.groups[self.selectedGroupIndex];
}

- (void)showError:(NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"quick_reply_op_failed", nil) message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"quick_reply_confirm", nil) style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
