#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface MAXQuickReplyItem : NSObject <NSCoding>

@property (nonatomic, strong, nullable) NSNumber *serverId;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *content;
@property (nonatomic, copy) NSString *group;

+ (instancetype)itemWithTitle:(NSString *)title content:(NSString *)content;

@end

// ---------------------------------------------------------------------------

@interface MAXQuickReplyGroup : NSObject <NSCoding>

@property (nonatomic, copy) NSString *identifier;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, strong) NSMutableArray<MAXQuickReplyItem *> *items;

+ (instancetype)groupWithName:(NSString *)name;

@end

// ---------------------------------------------------------------------------

@interface MAXQuickReplyStore : NSObject <NSCoding>

@property (nonatomic, strong) NSMutableArray<MAXQuickReplyGroup *> *groups;

- (MAXQuickReplyStore *)normalizedStore;

@end

// ---------------------------------------------------------------------------

@interface MAXQuickReplyCSVSerializer : NSObject

+ (NSString *)CSVStringFromStore:(MAXQuickReplyStore *)store;
+ (nullable MAXQuickReplyStore *)storeFromCSVString:(NSString *)csv error:(NSError **)error;

@end

NS_ASSUME_NONNULL_END
