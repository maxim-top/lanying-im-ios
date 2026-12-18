#import "GroupPinnedMessageApi.h"

@implementation MAXGroupPinnedMessage

+ (instancetype)itemWithDictionary:(NSDictionary *)dictionary {
    if (![dictionary isKindOfClass:[NSDictionary class]]) return nil;
    id rawMessageId = dictionary[@"message_id"];
    NSString *messageId = [rawMessageId isKindOfClass:[NSString class]] ? rawMessageId :
        ([rawMessageId respondsToSelector:@selector(stringValue)] ? [rawMessageId stringValue] : nil);
    if (messageId.length == 0) return nil;

    MAXGroupPinnedMessage *item = [[MAXGroupPinnedMessage alloc] init];
    item.messageId = messageId;
    item.senderName = [dictionary[@"sender_name"] isKindOfClass:[NSString class]] ? dictionary[@"sender_name"] : @"";
    item.operatorName = [dictionary[@"operator_name"] isKindOfClass:[NSString class]] ? dictionary[@"operator_name"] : @"";
    item.messageType = [dictionary[@"message_type"] isKindOfClass:[NSString class]] ? dictionary[@"message_type"] : @"";
    item.summary = [dictionary[@"summary"] isKindOfClass:[NSString class]] ? dictionary[@"summary"] : @"";
    item.pinnedAt = [dictionary[@"pinned_at"] respondsToSelector:@selector(longLongValue)] ? [dictionary[@"pinned_at"] longLongValue] : 0;
    return item.messageId.length > 0 ? item : nil;
}

@end

NSArray<MAXGroupPinnedMessage *> *MAXPinnedMessagesFromResponseData(id data) {
    if (![data isKindOfClass:[NSDictionary class]]) return nil;
    id rawItems = ((NSDictionary *)data)[@"pinned_messages"];
    if (![rawItems isKindOfClass:[NSArray class]]) return nil;
    NSMutableArray<MAXGroupPinnedMessage *> *items = [NSMutableArray array];
    for (id rawItem in (NSArray *)rawItems) {
        if (![rawItem isKindOfClass:[NSDictionary class]]) return nil;
        MAXGroupPinnedMessage *item = [MAXGroupPinnedMessage itemWithDictionary:rawItem];
        if (!item) return nil;
        [items addObject:item];
    }
    return [items copy];
}

NSDictionary *MAXPinnedMessageEnvelopeFromResponse(NSString *response) {
    if (![response isKindOfClass:[NSString class]] || response.length == 0) return nil;
    NSData *data = [response dataUsingEncoding:NSUTF8StringEncoding];
    id object = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
    return [object isKindOfClass:[NSDictionary class]] ? object : nil;
}

NSInteger MAXPinnedMessageResponseCodeFromResponse(NSString *response) {
    id code = MAXPinnedMessageEnvelopeFromResponse(response)[@"code"];
    return [code respondsToSelector:@selector(integerValue)] ? [code integerValue] : NSNotFound;
}

@implementation MAXChatPinConfigurationApi

- (nullable NSString *)apiPath { return @"app/config"; }

- (nullable NSDictionary *)requestParams { return @{@"platform": @1}; }

- (HQRequestMethod)requestMethod { return HQRequestMethodGet; }

@end
