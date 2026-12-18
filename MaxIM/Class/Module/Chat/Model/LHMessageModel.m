//
//  LHMessageModel.m
//  LHChatUI
//
//  Created by hyt on 2016/12/26.
//  Copyright © 2016年 hyt. All rights reserved.
//

#import "LHMessageModel.h"
#import <objc/runtime.h>

static const void *LHIsCardKey = &LHIsCardKey;
static const void *LHCardIdKey = &LHCardIdKey;
static const void *LHCardContentsKey = &LHCardContentsKey;

@implementation LHMessageModel

- (NSArray<BMXCardItem *> *)cardContents {
    return objc_getAssociatedObject(self, LHCardContentsKey) ?: @[];
}

- (void)setCardContents:(NSArray<BMXCardItem *> *)cardContents {
    objc_setAssociatedObject(self, LHCardContentsKey, [cardContents copy], OBJC_ASSOCIATION_COPY_NONATOMIC);
}

- (BOOL)isCard {
    return [objc_getAssociatedObject(self, LHIsCardKey) boolValue];
}

- (void)setIsCard:(BOOL)isCard {
    objc_setAssociatedObject(self, LHIsCardKey, @(isCard), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

- (NSString *)cardId {
    return objc_getAssociatedObject(self, LHCardIdKey);
}

- (void)setCardId:(NSString *)cardId {
    objc_setAssociatedObject(self, LHCardIdKey, [cardId copy], OBJC_ASSOCIATION_COPY_NONATOMIC);
}

- (void)resetCardMetadata {
    self.isCard = NO;
    self.cardId = nil;
    self.cardContents = @[];
}

- (void)applyCardExtensionFromMessage:(BMXMessage *)message {
    [self resetCardMetadata];
    if ([message bmx_isCardMessage]) {
        self.isCard = YES;
        self.cardId = message.msgId > 0 ? [NSString stringWithFormat:@"%lld", message.msgId] : [NSString stringWithFormat:@"%lld", message.clientMsgId];
        self.cardContents = [message bmx_cardContents];
    }
}

- (NSString *)id {
    if ([_id isKindOfClass:[NSString class]]) {
        return _id;
    } else if (!_id) {
        return nil;
    }
    return [NSString stringWithFormat:@"%@", _id];
}

@end
