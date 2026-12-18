//
//  ----------------------------------------------------------------------
//   File    :  GroupCollectionView.m
//   Author  : shaohui.yang shaohui@bmxlabs.com
//   Purpose :
//   Created : 2018/12/26 by shaohui.yang shaohui@bmxlabs.com
//
//  ----------------------------------------------------------------------
//
//                    Copyright (C) 2018-2019   MaxIM.Top
//
// You may obtain a copy of the licence at http://www.maxim.top/LICENCE-MAXIM.md
//
//  ----------------------------------------------------------------------
    

#import "GroupCollectionView.h"
#import <UIImageView+WebCache.h>

#import "GroupAddMemberController.h"

#import <floo-ios/floo_proxy.h>
#import "MAXUtils.h"

@interface GroupMemberCollectionCell : UICollectionViewCell
@property (nonatomic, strong) UIImageView* avatar;
@property (nonatomic, strong) UILabel* textLabel;
@end
@implementation GroupMemberCollectionCell
-(instancetype)initWithFrame:(CGRect)frame
{
    if(self = [super initWithFrame:frame]) {
        self.backgroundColor = [UIColor whiteColor];
        [self initCell];
    }
    return self;
}

-(void) initCell
{
    self.avatar = [[UIImageView alloc] initWithFrame:CGRectMake(15, 15, 40, 40)];
    [self.contentView addSubview:self.avatar];
    self.textLabel = [[UILabel alloc] initWithFrame:CGRectMake(3, 60, 64, 20)];
    self.textLabel.textAlignment = NSTextAlignmentCenter;
    self.textLabel.font = [UIFont fontWithName:@"PingFangSC-Regular" size:12];
    self.textLabel.textColor = [UIColor colorWithRed:51/255.0 green:51/255.0 blue:51/255.0 alpha:1/1.0];
    [self.contentView addSubview:self.textLabel];
}
-(void) cellContentWithAvatar:(NSString*) url Name:(NSString*) name
{
    [self.avatar sd_setImageWithURL:[NSURL URLWithString:url]];
    self.textLabel.text = name;
}
-(void) cellContentWIthRoster:(BMXRosterItem*) roster
{
    self.avatar.image = [UIImage imageNamed:@"contact_placeholder"];
    UIImage* image = [UIImage imageWithContentsOfFile:roster.avatarThumbnailPath];
    if(!image){
        [[[BMXClient sharedClient] rosterService] downloadAvatarWithItem:roster thumbnail:YES callback:^(int progress) {
        }  completion:^(BMXError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                UIImage *downloadedImage = [UIImage imageWithContentsOfFile:roster.avatarThumbnailPath];
                self.avatar.image = downloadedImage ?: [UIImage imageNamed:@"contact_placeholder"];
            });
        }];
    }else {
        self.avatar.image = image;
    }
    
    NSString* name = [MAXUtils getRosterDisplayName:roster];
    self.textLabel.text = name;
}
-(void) setLast
{
    self.textLabel.text = @"";
    self.avatar.image = [UIImage imageNamed:@"default_add_icon"];
}

-(void) setRemove
{
    self.textLabel.text = @"";
    self.avatar.image = [UIImage imageNamed:@"default_remove_icon"];
}
@end

//////////////////////////////////////////////

@interface GroupCollectionView()<UICollectionViewDataSource, UICollectionViewDelegate, UICollectionViewDelegateFlowLayout>
{
    UICollectionView* _collectionView;
    NSInteger _avaliableCount;
    BOOL _hasAddAndRemoveItems;
}
@property (nonatomic, strong) NSArray* memberList;
@property (nonatomic, assign) BOOL limit;
@end

@implementation GroupCollectionView

static const CGFloat kMemberCellWidth = 64.0f;
static const CGFloat kMemberCellHeight = 80.0f;
static const CGFloat kMemberAvatarSize = 40.0f;

- (instancetype)initWithFrame:(CGRect)frame
{
    if(self = [super initWithFrame:frame]) {
        self.backgroundColor = [UIColor whiteColor];
        [self prepareDataSource];
        [self initViews];
    }
    return self;
}

-(void) prepareDataSource
{
    _hasAddAndRemoveItems = NO;
    _avaliableCount = self.memberList == nil ? 0 : self.memberList.count;
    if(self.limit) {
        NSInteger perLineCount = MAXScreenW / kMemberCellWidth;
        NSInteger max = perLineCount * 2; //  2行最大数量
        if(self.memberList == nil) {
            _avaliableCount = 2;
            _hasAddAndRemoveItems = YES;
        }else if(self.memberList.count >= max-2) {
            _avaliableCount = max;
            _hasAddAndRemoveItems = YES;
        }else {
            _avaliableCount = self.memberList.count+2;
            _hasAddAndRemoveItems = YES;
        }
        
        CGRect frame = self.frame;
        if(_avaliableCount <= perLineCount) { // 1行
            frame.size.height = 65+30;
        }else {
            frame.size.height = 65*2 + 45;
        }
        self.frame = frame;
        _collectionView.frame = frame;
    }else {
        _collectionView.frame = self.frame;
        _avaliableCount = self.memberList.count;
    }
}

- (void)initViews
{
    UICollectionViewFlowLayout* layout = [[UICollectionViewFlowLayout alloc] init];
    _collectionView = [[UICollectionView alloc] initWithFrame:self.bounds collectionViewLayout:layout];
    _collectionView.backgroundColor = [UIColor whiteColor];
    _collectionView.delegate = self;
    _collectionView.dataSource = self;
    [_collectionView registerClass:[GroupMemberCollectionCell class] forCellWithReuseIdentifier:@"GroupMemberCollectionCell"];
    [self addSubview:_collectionView];
}

#pragma mark ---- UICollectionViewDataSource

- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)collectionView
{
    return 1;
}


- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section
{
    return _avaliableCount;
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath
{
    NSInteger index = indexPath.row;
    GroupMemberCollectionCell *cell = (GroupMemberCollectionCell*)[collectionView dequeueReusableCellWithReuseIdentifier:@"GroupMemberCollectionCell" forIndexPath:indexPath];
    if (self.limit && _hasAddAndRemoveItems && index == _avaliableCount-2) {
        [cell setLast];
    } else if (self.limit && _hasAddAndRemoveItems && index == _avaliableCount-1) {
        [cell setRemove];
    }else {
        BMXRosterItem* roster = [self.memberList objectAtIndex:indexPath.item];
        [cell cellContentWIthRoster:roster];
    }
    
    return cell;
}

#pragma mark ---- UICollectionViewDelegateFlowLayout

- (CGSize)collectionView:(UICollectionView *)collectionView layout:(UICollectionViewLayout*)collectionViewLayout sizeForItemAtIndexPath:(NSIndexPath *)indexPath
{
    return CGSizeMake(kMemberCellWidth, kMemberCellHeight);
}

- (UIEdgeInsets)collectionView:(UICollectionView *)collectionView layout:(UICollectionViewLayout*)collectionViewLayout insetForSectionAtIndex:(NSInteger)section
{
    return UIEdgeInsetsZero;
}

- (CGFloat)collectionView:(UICollectionView *)collectionView layout:(UICollectionViewLayout*)collectionViewLayout minimumLineSpacingForSectionAtIndex:(NSInteger)section
{
    return 0;
}

- (CGFloat)collectionView:(UICollectionView *)collectionView layout:(UICollectionViewLayout*)collectionViewLayout minimumInteritemSpacingForSectionAtIndex:(NSInteger)section
{
    return 0;
}

#pragma mark ---- UICollectionViewDelegate

- (BOOL)collectionView:(UICollectionView *)collectionView shouldHighlightItemAtIndexPath:(NSIndexPath *)indexPath
{
    return YES;
}
// 点击高亮
- (void)collectionView:(UICollectionView *)collectionView didHighlightItemAtIndexPath:(NSIndexPath *)indexPath
{
//    UICollectionViewCell *cell = [collectionView cellForItemAtIndexPath:indexPath];
//    cell.backgroundColor = [UIColor greenColor];
}
// 选中某item
- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath
{
    NSInteger index = indexPath.item;
    if(self.limit && _hasAddAndRemoveItems && index == _avaliableCount -2) {
        if([self.gmCollectionDelegate respondsToSelector:@selector(groupMemberCellTouchedAdd)]) {
            [self.gmCollectionDelegate groupMemberCellTouchedAdd];
        }
    } else if(self.limit && _hasAddAndRemoveItems && index == _avaliableCount -1) { //最后一个
        if([self.gmCollectionDelegate respondsToSelector:@selector(groupMemberCellTouchedRemove)]) {
            [self.gmCollectionDelegate groupMemberCellTouchedRemove];
        }
    } else {
        if([self.gmCollectionDelegate respondsToSelector:@selector(groupMemberCellTouchedRoster:)]) {
            BMXRosterItem* roster = (BMXRosterItem*)[self.memberList objectAtIndex:index];
            [self.gmCollectionDelegate groupMemberCellTouchedRoster:roster];
        }
    }
}

- (void)collectionView:(UICollectionView *)collectionView performAction:(SEL)action forItemAtIndexPath:(NSIndexPath *)indexPath withSender:(nullable id)sender
{

}

-(CGFloat) viewHeight
{
    return 65*2 + 45;
}

-(void) fillRosterList:(NSArray<BMXRosterItem*>*) list limit2line:(BOOL) limit
{
    self.memberList = [NSArray arrayWithArray:list];
    self.limit = limit;
    [self prepareDataSource];
    [_collectionView reloadData];
}

+ (CGFloat) calcHeightWithArrcount:(NSInteger) count limt:(BOOL) limit
{
    // 宽高 : 70 * 50，高边距 80+15， 高计算: 80*n + 15;

    NSInteger displayCount = count;
    if (limit) {
        displayCount = displayCount + 2;
    }
    NSInteger lineCount = MAXScreenW / kMemberCellWidth;
    NSInteger lines = MAX(1, (displayCount + lineCount - 1) / lineCount);
    
    if(lines > 2 && limit) {
        lines = 2;
    }
    return 80*lines + 15;
}
@end
