//
//  LHContentModel.h
//  LHChatUI
//
//  Created by hyt on 2016/12/23.
//  Copyright © 2016年 hyt. All rights reserved.
//

#import <UIKit/UIKit.h>

@interface LHPhotosModel : NSObject

@property (nonatomic, strong) NSArray *photos;
@property (nonatomic, assign, getter=isOriginalPhoto) BOOL originalPhoto;

- (instancetype)initWitiPhotos:(NSArray *)photos originalPhoto:(BOOL)originalPhoto;
+ (instancetype)photosModelWitiPhotos:(NSArray *)photos originalPhoto:(BOOL)originalPhoto;

@end

typedef NS_ENUM(NSInteger, LHCardAttachmentKind) {
    LHCardAttachmentKindNone = 0,
    LHCardAttachmentKindImage,
    LHCardAttachmentKindFile,
};

typedef NS_ENUM(NSInteger, LHCardDraftItemKind) {
    LHCardDraftItemKindText = 0,
    LHCardDraftItemKindImage,
    LHCardDraftItemKindVoice,
    LHCardDraftItemKindVideo,
    LHCardDraftItemKindFile,
};

@interface LHCardDraftItem : NSObject <NSCopying>
@property (nonatomic, assign) LHCardDraftItemKind kind;
@property (nonatomic, copy) NSString *text;
@property (nonatomic, strong) UIImage *image;
@property (nonatomic, strong) NSData *data;
@property (nonatomic, copy) NSString *localPath;
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic, copy) NSString *mimeType;
@property (nonatomic, assign) NSInteger duration;
@property (nonatomic, assign) CGSize mediaSize;
@property (nonatomic, copy) NSString *thumbnailPath;
@property (nonatomic, assign, readonly, getter=isFileItem) BOOL fileItem;

+ (instancetype)textItemWithText:(NSString *)text;
+ (instancetype)imageItemWithImage:(UIImage *)image;
+ (instancetype)voiceItemWithPath:(NSString *)localPath
                      displayName:(NSString *)displayName
                         mimeType:(NSString *)mimeType
                         duration:(NSInteger)duration;
+ (instancetype)videoItemWithPath:(NSString *)localPath
                    thumbnailPath:(NSString *)thumbnailPath
                   thumbnailImage:(UIImage *)thumbnailImage
                      displayName:(NSString *)displayName
                         mimeType:(NSString *)mimeType
                         duration:(NSInteger)duration
                             size:(CGSize)size;
+ (instancetype)fileItemWithData:(NSData *)data displayName:(NSString *)displayName;
@end

@interface LHCardAttachmentModel : NSObject

@property (nonatomic, assign) LHCardAttachmentKind kind;
@property (nonatomic, strong) UIImage *image;
@property (nonatomic, copy) NSArray<UIImage *> *images;
@property (nonatomic, strong) NSData *fileData;
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic, copy) NSArray<LHCardDraftItem *> *items;

+ (instancetype)imageAttachmentWithImage:(UIImage *)image;
+ (instancetype)imageAttachmentWithImages:(NSArray<UIImage *> *)images;
+ (instancetype)fileAttachmentWithData:(NSData *)data displayName:(NSString *)displayName;
- (void)appendText:(NSString *)text;
- (void)appendImages:(NSArray<UIImage *> *)images;
- (void)appendVoicePath:(NSString *)localPath
            displayName:(NSString *)displayName
               mimeType:(NSString *)mimeType
               duration:(NSInteger)duration;
- (void)appendVideoPath:(NSString *)localPath
          thumbnailPath:(NSString *)thumbnailPath
            displayName:(NSString *)displayName
               mimeType:(NSString *)mimeType
               duration:(NSInteger)duration
                   size:(CGSize)size;
- (void)appendFileData:(NSData *)data displayName:(NSString *)displayName;
- (NSUInteger)fileItemCount;
- (BOOL)hasAttachments;
- (BOOL)insertItems:(NSArray<LHCardDraftItem *> *)items atIndex:(NSUInteger)index;
- (void)removeItemAtIndex:(NSUInteger)index;
- (void)moveItemAtIndex:(NSUInteger)sourceIndex toIndex:(NSUInteger)destinationIndex;
- (NSArray<LHCardDraftItem *> *)normalizedItems;

@end

@interface LHContentModel : NSObject

@property (nonatomic, strong) LHPhotosModel *photos;
@property (nonatomic, strong) NSString *words;
@property (nonatomic, strong) LHCardAttachmentModel *cardAttachment;

- (instancetype)initWitiPhotos:(LHPhotosModel *)photos words:(NSString *)words;
+ (instancetype)contentModelWitiPhotos:(LHPhotosModel *)photos words:(NSString *)words;

@end
