//
//  MAXAvatarManager.m
//  MaxIM
//

#import "MAXAvatarManager.h"

#import <floo-ios/floo_proxy.h>
#import <SDWebImage/SDWebImage.h>
#import <objc/runtime.h>

static const NSUInteger MAXGroupAvatarMaximumMemberCount = 9;
static const CGFloat MAXGroupAvatarBitmapSize = 300.0;
static const CGFloat MAXGroupAvatarGap = 4.0;
static const CGFloat MAXGroupAvatarCornerRadius = 10.0;
static const CGFloat MAXGroupAvatarScale = 0.8;
static const NSUInteger MAXGroupAvatarMemoryCacheCount = 32;
static NSString * const MAXGroupAvatarCompositeDirectoryName = @"group_avatar_composite";
static const void *MAXGroupAvatarRepresentedGroupIDKey = &MAXGroupAvatarRepresentedGroupIDKey;

typedef void (^MAXGroupAvatarImageCompletion)(UIImage * _Nullable image);

@interface MAXAvatarManager ()

@property (nonatomic, strong) NSCache<NSNumber *, UIImage *> *memoryCache;
@property (nonatomic, strong) dispatch_queue_t workQueue;
@property (nonatomic, strong) NSLock *generationLock;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, NSUUID *> *generationTokens;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, NSMutableArray *> *pendingCompletions;

@end


@implementation MAXAvatarManager

+ (instancetype)sharedManager {
    static MAXAvatarManager *manager;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        manager = [[MAXAvatarManager alloc] initPrivate];
    });
    return manager;
}

- (instancetype)init {
    return [MAXAvatarManager sharedManager];
}

- (instancetype)initPrivate {
    self = [super init];
    if (self) {
        _memoryCache = [[NSCache alloc] init];
        _memoryCache.countLimit = MAXGroupAvatarMemoryCacheCount;
        _workQueue = dispatch_queue_create("top.maxim.group-avatar", DISPATCH_QUEUE_SERIAL);
        _generationLock = [[NSLock alloc] init];
        _generationTokens = [NSMutableDictionary dictionary];
        _pendingCompletions = [NSMutableDictionary dictionary];
    }
    return self;
}

- (void)showAvatarForGroup:(BMXGroup *)group inImageView:(UIImageView *)imageView {
    if (!imageView) {
        return;
    }
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showAvatarForGroup:group inImageView:imageView];
        });
        return;
    }

    [self prepareGroupAvatarImageView:imageView];
    [imageView sd_cancelCurrentImageLoad];

    if (!group) {
        objc_setAssociatedObject(imageView, MAXGroupAvatarRepresentedGroupIDKey, nil,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        imageView.image = [UIImage imageNamed:@"group_placeHo"];
        return;
    }

    NSNumber *groupID = @(group.groupId);
    objc_setAssociatedObject(imageView, MAXGroupAvatarRepresentedGroupIDKey, groupID,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    NSURL *remoteAvatarURL = [self configuredRemoteAvatarURLForGroup:group];
    if (remoteAvatarURL) {
        [imageView sd_setImageWithURL:remoteAvatarURL
                    placeholderImage:[UIImage imageNamed:@"group_placeHo"]];
        return;
    }

    UIImage *localAvatar = [self configuredLocalAvatarForGroup:group];
    if (localAvatar) {
        imageView.image = localAvatar;
        return;
    }

    UIImage *composite = [self cachedCompositeForGroupID:groupID];
    if (composite) {
        imageView.image = composite;
        return;
    }

    imageView.image = [UIImage imageNamed:@"group_placeHo"];
    __weak UIImageView *weakImageView = imageView;
    [self generateCompositeForGroup:group forceRefresh:NO completion:^(UIImage *image) {
        UIImageView *strongImageView = weakImageView;
        if (!image || !strongImageView ||
            ![self imageView:strongImageView representsGroupID:groupID]) {
            return;
        }
        strongImageView.image = image;
    }];
}

- (void)prepareRosterAvatarImageView:(UIImageView *)imageView {
    if (!imageView) {
        return;
    }
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self prepareRosterAvatarImageView:imageView];
        });
        return;
    }
    [imageView sd_cancelCurrentImageLoad];
    objc_setAssociatedObject(imageView, MAXGroupAvatarRepresentedGroupIDKey, nil,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    imageView.transform = CGAffineTransformIdentity;
    imageView.clipsToBounds = YES;
    CGFloat avatarWidth = MAX(CGRectGetWidth(imageView.bounds), CGRectGetWidth(imageView.frame));
    if (avatarWidth <= 0) {
        avatarWidth = [UIImage imageNamed:@"contact_placeholder"].size.width;
    }
    imageView.layer.cornerRadius = avatarWidth / 2.0;
}

- (void)showAvatarForRoster:(BMXRosterItem *)roster inImageView:(UIImageView *)imageView {
    if (!imageView) {
        return;
    }
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showAvatarForRoster:roster inImageView:imageView];
        });
        return;
    }

    [self prepareRosterAvatarImageView:imageView];
    imageView.image = [UIImage imageNamed:@"contact_placeholder"];
    if (!roster) {
        return;
    }

    NSString *requestToken = [NSString stringWithFormat:@"roster_%lld", roster.rosterId];
    objc_setAssociatedObject(imageView, MAXGroupAvatarRepresentedGroupIDKey, requestToken,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    NSString *localPath = [self firstExistingPath:@[roster.avatarThumbnailPath ?: @"",
                                                    roster.avatarPath ?: @""]];
    if (localPath.length > 0) {
        imageView.image = [UIImage imageWithContentsOfFile:localPath];
        return;
    }

    NSString *remoteURLString = roster.avatarThumbnailUrl.length > 0
        ? roster.avatarThumbnailUrl : roster.avatarUrl;
    NSURL *remoteURL = [NSURL URLWithString:remoteURLString];
    if (remoteURL) {
        [imageView sd_setImageWithURL:remoteURL
                    placeholderImage:[UIImage imageNamed:@"contact_placeholder"]];
        return;
    }

    __weak UIImageView *weakImageView = imageView;
    [[[BMXClient sharedClient] rosterService]
     downloadAvatarWithItem:roster
     thumbnail:YES
     callback:^(int progress) {}
     completion:^(BMXError *error) {
        if (![self operationSucceededWithError:error]) {
            return;
        }
        NSString *downloadedPath = [self firstExistingPath:@[roster.avatarThumbnailPath ?: @"",
                                                             roster.avatarPath ?: @""]];
        UIImage *downloadedImage = downloadedPath.length > 0
            ? [UIImage imageWithContentsOfFile:downloadedPath] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            UIImageView *strongImageView = weakImageView;
            id representedToken = objc_getAssociatedObject(strongImageView,
                                                             MAXGroupAvatarRepresentedGroupIDKey);
            if (downloadedImage && [representedToken isEqual:requestToken]) {
                strongImageView.image = downloadedImage;
            }
        });
    }];
}

- (void)refreshCompositeIfCachedForGroup:(BMXGroup *)group {
    if (!group) {
        return;
    }
    NSNumber *groupID = @(group.groupId);
    BOOL hasMemoryCache = [self.memoryCache objectForKey:groupID] != nil;
    BOOL hasDiskCache = [[NSFileManager defaultManager]
                         fileExistsAtPath:[self compositeFileURLForGroupID:groupID].path];
    if (!hasMemoryCache && !hasDiskCache) {
        return;
    }
    [self generateCompositeForGroup:group forceRefresh:YES completion:nil];
}

- (UIImage *)cachedAvatarForGroup:(BMXGroup *)group {
    if (!group) {
        return nil;
    }
    NSURL *remoteURL = [self configuredRemoteAvatarURLForGroup:group];
    if (remoteURL) {
        NSString *cacheKey = [[SDWebImageManager sharedManager] cacheKeyForURL:remoteURL];
        UIImage *remoteImage = [[SDImageCache sharedImageCache] imageFromCacheForKey:cacheKey];
        if (remoteImage) {
            return remoteImage;
        }
    }
    UIImage *localAvatar = [self configuredLocalAvatarForGroup:group];
    return localAvatar ?: [self cachedCompositeForGroupID:@(group.groupId)];
}

#pragma mark - Loading

- (void)generateCompositeForGroup:(BMXGroup *)group
                     forceRefresh:(BOOL)forceRefresh
                        completion:(nullable MAXGroupAvatarImageCompletion)completion {
    if (!group) {
        [self completeOnMainQueue:completion image:nil];
        return;
    }
    NSNumber *groupID = @(group.groupId);
    NSUUID *generationToken = [NSUUID UUID];
    [self.generationLock lock];
    if (completion) {
        NSMutableArray *completions = self.pendingCompletions[groupID];
        if (!completions) {
            completions = [NSMutableArray array];
            self.pendingCompletions[groupID] = completions;
        }
        [completions addObject:[completion copy]];
    }
    if (self.generationTokens[groupID] && !forceRefresh) {
        [self.generationLock unlock];
        return;
    }
    self.generationTokens[groupID] = generationToken;
    [self.generationLock unlock];
    [self generateCompositeForGroup:group
                            groupID:groupID
                    generationToken:generationToken
                       forceRefresh:forceRefresh];
}

- (void)generateCompositeForGroup:(BMXGroup *)group
                           groupID:(NSNumber *)groupID
                   generationToken:(NSUUID *)generationToken
                      forceRefresh:(BOOL)forceRefresh {
    [[[BMXClient sharedClient] groupService]
     getMembers:group
     forceRefresh:forceRefresh
     completion:^(BMXGroupMemberList *memberList, BMXError *error) {
        if (![self operationSucceededWithError:error] || memberList.size == 0) {
            if (!forceRefresh) {
                [self generateCompositeForGroup:group
                                        groupID:groupID
                                generationToken:generationToken
                                   forceRefresh:YES];
            } else {
                [self finishGenerationToken:generationToken forGroupID:groupID image:nil];
            }
            return;
        }
        [self loadRostersForGroupID:groupID
                        memberList:memberList
                   generationToken:generationToken
                      forceRefresh:forceRefresh];
    }];
}

- (void)loadRostersForGroupID:(NSNumber *)groupID
                   memberList:(BMXGroupMemberList *)memberList
              generationToken:(NSUUID *)generationToken
                 forceRefresh:(BOOL)forceRefresh {
    ListOfLongLong *memberIDs = [[ListOfLongLong alloc] init];
    NSMutableArray<NSNumber *> *orderedMemberIDs = [NSMutableArray array];
    NSUInteger count = MIN((NSUInteger)memberList.size, MAXGroupAvatarMaximumMemberCount);
    for (NSUInteger index = 0; index < count; index++) {
        BMXGroupMember *member = [memberList get:(int)index];
        if (!member) {
            continue;
        }
        long long memberID = member.getMUid;
        [memberIDs addWithX:&memberID];
        [orderedMemberIDs addObject:@(memberID)];
    }
    if (orderedMemberIDs.count == 0) {
        [self finishGenerationToken:generationToken forGroupID:groupID image:nil];
        return;
    }

    [[[BMXClient sharedClient] rosterService]
     searchWithRosterIdList:memberIDs
     forceRefresh:forceRefresh
     completion:^(BMXRosterItemList *rosterItems, BMXError *error) {
        if (![self operationSucceededWithError:error] || !rosterItems) {
            if (!forceRefresh) {
                [self loadRostersForGroupID:groupID
                                 memberList:memberList
                            generationToken:generationToken
                               forceRefresh:YES];
            } else {
                [self finishGenerationToken:generationToken forGroupID:groupID image:nil];
            }
            return;
        }

        NSMutableDictionary<NSNumber *, BMXRosterItem *> *rosterMap = [NSMutableDictionary dictionary];
        for (NSUInteger index = 0; index < (NSUInteger)rosterItems.size; index++) {
            BMXRosterItem *roster = [rosterItems get:(int)index];
            if (roster) {
                rosterMap[@(roster.rosterId)] = roster;
            }
        }
        NSMutableArray *orderedRosters = [NSMutableArray arrayWithCapacity:orderedMemberIDs.count];
        for (NSNumber *memberID in orderedMemberIDs) {
            BMXRosterItem *roster = rosterMap[memberID];
            [orderedRosters addObject:roster ?: (BMXRosterItem *)[NSNull null]];
        }
        [self loadImagesForGroupID:groupID
                           rosters:orderedRosters
                   generationToken:generationToken];
    }];
}

- (void)loadImagesForGroupID:(NSNumber *)groupID
                     rosters:(NSArray *)rosters
             generationToken:(NSUUID *)generationToken {
    UIImage *placeholder = [UIImage imageNamed:@"contact_placeholder"];
    NSMutableArray *images = [NSMutableArray arrayWithCapacity:rosters.count];
    for (NSUInteger index = 0; index < rosters.count; index++) {
        [images addObject:placeholder ?: (UIImage *)[NSNull null]];
    }

    __block NSUInteger finishedCount = 0;
    for (NSUInteger index = 0; index < rosters.count; index++) {
        id value = rosters[index];
        BMXRosterItem *roster = [value isKindOfClass:[BMXRosterItem class]] ? value : nil;
        [self loadImageForRoster:roster completion:^(UIImage *image) {
            __block BOOL allFinished = NO;
            @synchronized (images) {
                if (image) {
                    images[index] = image;
                }
                finishedCount++;
                allFinished = finishedCount == rosters.count;
            }
            if (!allFinished) {
                return;
            }
            NSArray *finalImages = [images copy];
            dispatch_async(self.workQueue, ^{
                if (![self isCurrentGenerationToken:generationToken forGroupID:groupID]) {
                    return;
                }
                UIImage *composite = [self composeImages:finalImages];
                if (!composite) {
                    [self finishGenerationToken:generationToken forGroupID:groupID image:nil];
                    return;
                }
                if ([self commitComposite:composite
                               forGroupID:groupID
                          generationToken:generationToken]) {
                    [self finishGenerationToken:generationToken
                                     forGroupID:groupID
                                          image:composite];
                }
            });
        }];
    }
}

- (void)loadImageForRoster:(nullable BMXRosterItem *)roster
                 completion:(MAXGroupAvatarImageCompletion)completion {
    if (!roster) {
        completion(nil);
        return;
    }
    NSString *remoteURLString = roster.avatarThumbnailUrl.length > 0
        ? roster.avatarThumbnailUrl : roster.avatarUrl;
    NSURL *remoteURL = [NSURL URLWithString:remoteURLString];
    if (remoteURL) {
        [[SDWebImageManager sharedManager]
         loadImageWithURL:remoteURL
         options:0
         progress:nil
         completed:^(UIImage *image, NSData *data, NSError *error,
                     SDImageCacheType cacheType, BOOL finished, NSURL *imageURL) {
            if (finished) {
                completion(image);
            }
        }];
        return;
    }

    NSString *localPath = [self firstExistingPath:@[roster.avatarThumbnailPath ?: @"",
                                                    roster.avatarPath ?: @""]];
    completion(localPath.length > 0 ? [UIImage imageWithContentsOfFile:localPath] : nil);
}

#pragma mark - Composition and cache

- (UIImage *)composeImages:(NSArray *)images {
    if (images.count == 0) {
        return nil;
    }
    NSUInteger count = MIN(images.count, MAXGroupAvatarMaximumMemberCount);
    NSUInteger columns = count == 1 ? 1 : count == 2 ? 2 : count <= 4 ? 2 : 3;
    NSUInteger rows = (count + columns - 1) / columns;
    CGFloat cellSize = floor((MAXGroupAvatarBitmapSize - MAXGroupAvatarGap * (columns - 1)) / columns);
    CGFloat contentHeight = rows * cellSize + (rows - 1) * MAXGroupAvatarGap;
    CGFloat startY = floor((MAXGroupAvatarBitmapSize - contentHeight) / 2.0);

    UIGraphicsBeginImageContextWithOptions(CGSizeMake(MAXGroupAvatarBitmapSize,
                                                       MAXGroupAvatarBitmapSize),
                                           YES, 1.0);
    [[UIColor colorWithWhite:0.898 alpha:1.0] setFill];
    UIRectFill(CGRectMake(0, 0, MAXGroupAvatarBitmapSize, MAXGroupAvatarBitmapSize));

    NSUInteger firstRowCount = count % columns == 0 ? columns : count % columns;
    NSUInteger imageIndex = 0;
    for (NSUInteger row = 0; row < rows; row++) {
        NSUInteger itemsInRow = row == 0 ? firstRowCount : columns;
        CGFloat rowWidth = itemsInRow * cellSize + (itemsInRow - 1) * MAXGroupAvatarGap;
        CGFloat startX = floor((MAXGroupAvatarBitmapSize - rowWidth) / 2.0);
        for (NSUInteger column = 0; column < itemsInRow && imageIndex < count;
             column++, imageIndex++) {
            id value = images[imageIndex];
            UIImage *image = [value isKindOfClass:[UIImage class]]
                ? value : [UIImage imageNamed:@"contact_placeholder"];
            if (!image) {
                continue;
            }
            CGRect targetRect = CGRectMake(startX + column * (cellSize + MAXGroupAvatarGap),
                                           startY + row * (cellSize + MAXGroupAvatarGap),
                                           cellSize, cellSize);
            [self drawCenterCroppedImage:image inRect:targetRect];
        }
    }
    UIImage *result = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return result;
}

- (void)drawCenterCroppedImage:(UIImage *)image inRect:(CGRect)targetRect {
    CGFloat scale = MAX(CGRectGetWidth(targetRect) / image.size.width,
                        CGRectGetHeight(targetRect) / image.size.height);
    CGSize drawSize = CGSizeMake(image.size.width * scale, image.size.height * scale);
    CGRect drawRect = CGRectMake(CGRectGetMidX(targetRect) - drawSize.width / 2.0,
                                 CGRectGetMidY(targetRect) - drawSize.height / 2.0,
                                 drawSize.width, drawSize.height);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextSaveGState(context);
    CGContextClipToRect(context, targetRect);
    [image drawInRect:drawRect];
    CGContextRestoreGState(context);
}

- (UIImage *)cachedCompositeForGroupID:(NSNumber *)groupID {
    UIImage *cached = [self.memoryCache objectForKey:groupID];
    if (cached) {
        return cached;
    }
    UIImage *diskImage = [UIImage imageWithContentsOfFile:[self compositeFileURLForGroupID:groupID].path];
    if (diskImage) {
        [self.memoryCache setObject:diskImage forKey:groupID];
    }
    return diskImage;
}

- (void)saveComposite:(UIImage *)image forGroupID:(NSNumber *)groupID {
    NSURL *directoryURL = [self compositeDirectoryURL];
    [[NSFileManager defaultManager] createDirectoryAtURL:directoryURL
                             withIntermediateDirectories:YES
                                              attributes:nil
                                                   error:nil];
    NSData *data = UIImagePNGRepresentation(image);
    [data writeToURL:[self compositeFileURLForGroupID:groupID]
             options:NSDataWritingAtomic
               error:nil];
}

- (BOOL)isCurrentGenerationToken:(NSUUID *)generationToken forGroupID:(NSNumber *)groupID {
    [self.generationLock lock];
    BOOL isCurrent = [self.generationTokens[groupID] isEqual:generationToken];
    [self.generationLock unlock];
    return isCurrent;
}

- (BOOL)commitComposite:(UIImage *)image
             forGroupID:(NSNumber *)groupID
        generationToken:(NSUUID *)generationToken {
    [self.generationLock lock];
    BOOL isCurrent = [self.generationTokens[groupID] isEqual:generationToken];
    if (isCurrent) {
        [self saveComposite:image forGroupID:groupID];
        [self.memoryCache setObject:image forKey:groupID];
    }
    [self.generationLock unlock];
    return isCurrent;
}

- (void)finishGenerationToken:(NSUUID *)generationToken
                   forGroupID:(NSNumber *)groupID
                        image:(nullable UIImage *)image {
    __block NSArray *completions = nil;
    [self.generationLock lock];
    if ([self.generationTokens[groupID] isEqual:generationToken]) {
        [self.generationTokens removeObjectForKey:groupID];
        completions = [self.pendingCompletions[groupID] copy];
        [self.pendingCompletions removeObjectForKey:groupID];
    }
    [self.generationLock unlock];
    if (completions.count == 0) {
        return;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        for (MAXGroupAvatarImageCompletion completion in completions) {
            completion(image);
        }
    });
}

- (NSURL *)compositeDirectoryURL {
    NSURL *cachesURL = [[[NSFileManager defaultManager]
                         URLsForDirectory:NSCachesDirectory
                         inDomains:NSUserDomainMask] firstObject];
    return [cachesURL URLByAppendingPathComponent:MAXGroupAvatarCompositeDirectoryName
                                      isDirectory:YES];
}

- (NSURL *)compositeFileURLForGroupID:(NSNumber *)groupID {
    NSString *fileName = [NSString stringWithFormat:@"%@.png", groupID];
    return [[self compositeDirectoryURL] URLByAppendingPathComponent:fileName];
}

#pragma mark - Avatar source and view state

- (void)prepareGroupAvatarImageView:(UIImageView *)imageView {
    imageView.transform = CGAffineTransformMakeScale(MAXGroupAvatarScale, MAXGroupAvatarScale);
    imageView.clipsToBounds = YES;
    imageView.layer.cornerRadius = MAXGroupAvatarCornerRadius;
}

- (NSURL *)configuredRemoteAvatarURLForGroup:(BMXGroup *)group {
    NSString *URLString = group.avatarThumbnailUrl.length > 0
        ? group.avatarThumbnailUrl : group.avatarUrl;
    return URLString.length > 0 ? [NSURL URLWithString:URLString] : nil;
}

- (UIImage *)configuredLocalAvatarForGroup:(BMXGroup *)group {
    NSString *path = [self firstExistingPath:@[group.avatarThumbnailPath ?: @"",
                                               group.avatarPath ?: @""]];
    return path.length > 0 ? [UIImage imageWithContentsOfFile:path] : nil;
}

- (NSString *)firstExistingPath:(NSArray<NSString *> *)paths {
    for (NSString *path in paths) {
        BOOL isDirectory = NO;
        if (path.length > 0 &&
            [[NSFileManager defaultManager] fileExistsAtPath:path isDirectory:&isDirectory] &&
            !isDirectory) {
            return path;
        }
    }
    return nil;
}

- (BOOL)imageView:(UIImageView *)imageView representsGroupID:(NSNumber *)groupID {
    id representedGroupID = objc_getAssociatedObject(imageView,
                                                      MAXGroupAvatarRepresentedGroupIDKey);
    return [representedGroupID isEqual:groupID];
}

- (BOOL)operationSucceededWithError:(BMXError *)error {
    return !error || error.errorCode == BMXErrorCode_NoError;
}

- (void)completeOnMainQueue:(nullable MAXGroupAvatarImageCompletion)completion
                      image:(nullable UIImage *)image {
    if (!completion) {
        return;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        completion(image);
    });
}

@end
