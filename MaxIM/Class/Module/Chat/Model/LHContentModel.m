//
//  LHContentModel.m
//  LHChatUI
//
//  Created by hyt on 2016/12/23.
//  Copyright © 2016年 hyt. All rights reserved.
//

#import "LHContentModel.h"

@implementation LHPhotosModel

- (instancetype)initWitiPhotos:(NSArray *)photos originalPhoto:(BOOL)originalPhoto {
    if (self = [super init]) {
        self.photos = photos;
        self.originalPhoto = originalPhoto;
    }
    return self;
}

+ (instancetype)photosModelWitiPhotos:(NSArray *)photos originalPhoto:(BOOL)originalPhoto {
    return [[self alloc] initWitiPhotos:photos originalPhoto:originalPhoto];
}

@end

@implementation LHCardDraftItem

+ (instancetype)textItemWithText:(NSString *)text {
    LHCardDraftItem *item = [self new];
    item.kind = LHCardDraftItemKindText;
    item.text = text ?: @"";
    return item;
}

+ (instancetype)imageItemWithImage:(UIImage *)image {
    if (!image) return nil;
    LHCardDraftItem *item = [self new];
    item.kind = LHCardDraftItemKindImage;
    item.image = image;
    item.displayName = @"image.jpg";
    item.mimeType = @"image/jpeg";
    item.mediaSize = CGSizeMake(image.size.width * image.scale, image.size.height * image.scale);
    return item;
}

+ (instancetype)voiceItemWithPath:(NSString *)localPath
                      displayName:(NSString *)displayName
                         mimeType:(NSString *)mimeType
                         duration:(NSInteger)duration {
    if (localPath.length == 0) return nil;
    LHCardDraftItem *item = [self new];
    item.kind = LHCardDraftItemKindVoice;
    item.localPath = localPath;
    item.displayName = displayName.length ? displayName : localPath.lastPathComponent;
    item.mimeType = mimeType.length ? mimeType : @"audio/mp4";
    item.duration = duration;
    return item;
}

+ (instancetype)videoItemWithPath:(NSString *)localPath
                    thumbnailPath:(NSString *)thumbnailPath
                   thumbnailImage:(UIImage *)thumbnailImage
                      displayName:(NSString *)displayName
                         mimeType:(NSString *)mimeType
                         duration:(NSInteger)duration
                             size:(CGSize)size {
    if (localPath.length == 0) return nil;
    LHCardDraftItem *item = [self new];
    item.kind = LHCardDraftItemKindVideo;
    item.localPath = localPath;
    item.thumbnailPath = thumbnailPath;
    item.image = thumbnailImage;
    item.displayName = displayName.length ? displayName : localPath.lastPathComponent;
    item.mimeType = mimeType.length ? mimeType : @"video/mp4";
    item.duration = duration;
    item.mediaSize = size;
    return item;
}

+ (instancetype)fileItemWithData:(NSData *)data displayName:(NSString *)displayName {
    if (!data) return nil;
    LHCardDraftItem *item = [self new];
    item.kind = LHCardDraftItemKindFile;
    item.data = data;
    item.displayName = displayName.length ? displayName : @"file";
    item.mimeType = @"application/octet-stream";
    return item;
}

- (BOOL)isFileItem {
    return self.kind != LHCardDraftItemKindText;
}

- (id)copyWithZone:(NSZone *)zone {
    LHCardDraftItem *copy = [[[self class] allocWithZone:zone] init];
    copy.kind = self.kind;
    copy.text = self.text;
    copy.image = self.image;
    copy.data = self.data;
    copy.localPath = self.localPath;
    copy.displayName = self.displayName;
    copy.mimeType = self.mimeType;
    copy.duration = self.duration;
    copy.mediaSize = self.mediaSize;
    copy.thumbnailPath = self.thumbnailPath;
    return copy;
}
@end

@implementation LHCardAttachmentModel

- (void)appendItem:(LHCardDraftItem *)item {
    if (!item) return;
    NSMutableArray *items = [NSMutableArray arrayWithArray:self.items ?: @[]];
    NSUInteger fileCount = [items indexesOfObjectsPassingTest:^BOOL(LHCardDraftItem *value, NSUInteger idx, BOOL *stop) {
        return value.kind != LHCardDraftItemKindText;
    }].count;
    if (item.kind != LHCardDraftItemKindText && fileCount >= 10) return;
    [items addObject:item];
    self.items = items.copy;
}

- (NSUInteger)fileItemCount {
    return [self.items indexesOfObjectsPassingTest:^BOOL(LHCardDraftItem *item, NSUInteger idx, BOOL *stop) {
        return item.isFileItem;
    }].count;
}

- (BOOL)hasAttachments {
    return self.fileItemCount > 0;
}

- (BOOL)insertItems:(NSArray<LHCardDraftItem *> *)items atIndex:(NSUInteger)index {
    if (items.count == 0) return YES;
    NSUInteger incomingFiles = [items indexesOfObjectsPassingTest:^BOOL(LHCardDraftItem *item, NSUInteger idx, BOOL *stop) {
        return item.isFileItem;
    }].count;
    if (self.fileItemCount + incomingFiles > 10) return NO;
    NSMutableArray<LHCardDraftItem *> *result = [NSMutableArray arrayWithArray:self.items ?: @[]];
    NSIndexSet *indexes = [NSIndexSet indexSetWithIndexesInRange:NSMakeRange(MIN(index, result.count), items.count)];
    [result insertObjects:items atIndexes:indexes];
    self.items = result.copy;
    return YES;
}

- (void)removeItemAtIndex:(NSUInteger)index {
    if (index >= self.items.count) return;
    NSMutableArray *result = [self.items mutableCopy];
    [result removeObjectAtIndex:index];
    self.items = result.copy;
}

- (void)moveItemAtIndex:(NSUInteger)sourceIndex toIndex:(NSUInteger)destinationIndex {
    if (sourceIndex >= self.items.count || destinationIndex >= self.items.count || sourceIndex == destinationIndex) return;
    NSMutableArray *result = [self.items mutableCopy];
    LHCardDraftItem *item = result[sourceIndex];
    [result removeObjectAtIndex:sourceIndex];
    [result insertObject:item atIndex:destinationIndex];
    self.items = result.copy;
}

- (NSArray<LHCardDraftItem *> *)normalizedItems {
    NSMutableArray<LHCardDraftItem *> *result = [NSMutableArray array];
    for (LHCardDraftItem *source in self.items ?: @[]) {
        LHCardDraftItem *item = [source copy];
        if (item.kind == LHCardDraftItemKindText) {
            if (item.text.length == 0) continue;
            LHCardDraftItem *last = result.lastObject;
            if (last && last.kind == LHCardDraftItemKindText) {
                last.text = [last.text stringByAppendingString:item.text];
                continue;
            }
        }
        [result addObject:item];
    }
    return result.copy;
}

- (void)appendText:(NSString *)text {
    if (text.length == 0) return;
    [self appendItem:[LHCardDraftItem textItemWithText:text]];
}

- (void)appendImages:(NSArray<UIImage *> *)images {
    for (UIImage *image in images) {
        if (![image isKindOfClass:[UIImage class]]) continue;
        [self appendItem:[LHCardDraftItem imageItemWithImage:image]];
    }
    self.kind = LHCardAttachmentKindImage;
    NSArray<LHCardDraftItem *> *imageItems = [self.items filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(LHCardDraftItem *item, NSDictionary *bindings) {
        return item.kind == LHCardDraftItemKindImage;
    }]];
    self.images = [imageItems valueForKey:@"image"];
    self.image = self.images.firstObject;
}

- (void)appendFileData:(NSData *)data displayName:(NSString *)displayName {
    if (!data) return;
    LHCardDraftItem *item = [LHCardDraftItem fileItemWithData:data displayName:displayName];
    [self appendItem:item];
    self.kind = LHCardAttachmentKindFile;
    self.fileData = data;
    self.displayName = item.displayName;
}

- (void)appendVoicePath:(NSString *)localPath
            displayName:(NSString *)displayName
               mimeType:(NSString *)mimeType
               duration:(NSInteger)duration {
    if (localPath.length == 0) return;
    LHCardDraftItem *item = [LHCardDraftItem voiceItemWithPath:localPath displayName:displayName mimeType:mimeType duration:duration];
    [self appendItem:item];
}

- (void)appendVideoPath:(NSString *)localPath
          thumbnailPath:(NSString *)thumbnailPath
            displayName:(NSString *)displayName
               mimeType:(NSString *)mimeType
               duration:(NSInteger)duration
                   size:(CGSize)size {
    if (localPath.length == 0) return;
    LHCardDraftItem *item = [LHCardDraftItem videoItemWithPath:localPath thumbnailPath:thumbnailPath thumbnailImage:nil displayName:displayName mimeType:mimeType duration:duration size:size];
    [self appendItem:item];
}

+ (instancetype)imageAttachmentWithImage:(UIImage *)image {
    return image ? [self imageAttachmentWithImages:@[image]] : nil;
}

+ (instancetype)imageAttachmentWithImages:(NSArray<UIImage *> *)images {
    NSMutableArray<UIImage *> *validImages = [NSMutableArray arrayWithCapacity:MIN(images.count, 10)];
    for (id image in images) {
        if ([image isKindOfClass:[UIImage class]]) {
            [validImages addObject:image];
            if (validImages.count == 10) {
                break;
            }
        }
    }
    if (validImages.count == 0) {
        return nil;
    }
    LHCardAttachmentModel *model = [self new];
    [model appendImages:validImages];
    return model;
}

+ (instancetype)fileAttachmentWithData:(NSData *)data displayName:(NSString *)displayName {
    LHCardAttachmentModel *model = [self new];
    [model appendFileData:data displayName:displayName];
    return model;
}

@end

@implementation LHContentModel

- (instancetype)initWitiPhotos:(LHPhotosModel *)photos words:(NSString *)words {
    if (self = [super init]) {
        self.photos = photos;
        self.words = words;
    }
    return self;
}

+ (instancetype)contentModelWitiPhotos:(LHPhotosModel *)photos words:(NSString *)words {
    return [[self alloc] initWitiPhotos:photos words:words];
}

@end
