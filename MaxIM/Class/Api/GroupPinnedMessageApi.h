#import "BaseApi.h"

NS_ASSUME_NONNULL_BEGIN

@interface MAXGroupPinnedMessage : NSObject
@property (nonatomic, copy) NSString *messageId;
@property (nonatomic, copy) NSString *senderName;
@property (nonatomic, copy) NSString *operatorName;
@property (nonatomic, copy) NSString *messageType;
@property (nonatomic, copy) NSString *summary;
@property (nonatomic, assign) long long pinnedAt;
+ (nullable instancetype)itemWithDictionary:(NSDictionary *)dictionary;
@end

@interface MAXChatPinConfigurationApi : BaseApi
@end

FOUNDATION_EXPORT NSArray<MAXGroupPinnedMessage *> * _Nullable MAXPinnedMessagesFromResponseData(id _Nullable data);
FOUNDATION_EXPORT NSDictionary * _Nullable MAXPinnedMessageEnvelopeFromResponse(NSString * _Nullable response);
FOUNDATION_EXPORT NSInteger MAXPinnedMessageResponseCodeFromResponse(NSString * _Nullable response);

NS_ASSUME_NONNULL_END
