//
//  MAXVoIPPushManager.m
//  MaxIM
//
//  Created by Codex on 2026/6/30.
//  Copyright © 2026 hyt. All rights reserved.
//

#import "MAXVoIPPushManager.h"
#import <PushKit/PushKit.h>
#import <UIKit/UIKit.h>

NSString * const MAXVoIPPushTokenDidUpdateNotification = @"MAXVoIPPushTokenDidUpdateNotification";
NSString * const MAXVoIPIncomingCallNotification = @"MAXVoIPIncomingCallNotification";

@interface MAXVoIPPushManager () <PKPushRegistryDelegate>

@property (nonatomic, strong) PKPushRegistry *pushRegistry;

@end

@implementation MAXVoIPPushManager

+ (instancetype)sharedManager {
    static MAXVoIPPushManager *manager;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        manager = [[MAXVoIPPushManager alloc] init];
    });
    return manager;
}

- (void)start {
    if (self.pushRegistry) {
        return;
    }

    self.pushRegistry = [[PKPushRegistry alloc] initWithQueue:dispatch_get_main_queue()];
    self.pushRegistry.delegate = self;
    self.pushRegistry.desiredPushTypes = [NSSet setWithObject:PKPushTypeVoIP];
}

- (void)pushRegistry:(PKPushRegistry *)registry didUpdatePushCredentials:(PKPushCredentials *)pushCredentials forType:(PKPushType)type {
    if (![type isEqualToString:PKPushTypeVoIP]) {
        return;
    }

    NSString *token = [self hexStringFromDeviceToken:pushCredentials.token];
    if (token.length == 0) {
        return;
    }

    [[NSUserDefaults standardUserDefaults] setObject:token forKey:@"voipDeviceToken"];
    [[NSNotificationCenter defaultCenter] postNotificationName:MAXVoIPPushTokenDidUpdateNotification
                                                        object:self
                                                      userInfo:@{@"token": token}];
}

- (void)pushRegistry:(PKPushRegistry *)registry didInvalidatePushTokenForType:(PKPushType)type {
    if (![type isEqualToString:PKPushTypeVoIP]) {
        return;
    }

    [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"voipDeviceToken"];
}

- (void)pushRegistry:(PKPushRegistry *)registry
didReceiveIncomingPushWithPayload:(PKPushPayload *)payload
             forType:(PKPushType)type
  withCompletionHandler:(void (^)(void))completion {
    [self handleIncomingPushWithPayload:payload forType:type completion:completion];
}

- (void)pushRegistry:(PKPushRegistry *)registry didReceiveIncomingPushWithPayload:(PKPushPayload *)payload forType:(PKPushType)type {
    [self handleIncomingPushWithPayload:payload forType:type completion:nil];
}

- (void)handleIncomingPushWithPayload:(PKPushPayload *)payload forType:(PKPushType)type completion:(nullable void (^)(void))completion {
    if (![type isEqualToString:PKPushTypeVoIP]) {
        if (completion) {
            completion();
        }
        return;
    }

    NSDictionary *userInfo = payload.dictionaryPayload ?: @{};
    if (![self isRTCCallPayload:userInfo]) {
        if (completion) {
            completion();
        }
        return;
    }

    [self reportIncomingCallWithPayload:userInfo];

    if (completion) {
        completion();
    }
}

- (BOOL)isRTCCallPayload:(NSDictionary *)payload {
    id contentType = payload[@"content_type"];
    if ([contentType isKindOfClass:[NSString class]] && [contentType isEqualToString:@"RTC"]) {
        return YES;
    }

    NSDictionary *aps = [payload[@"aps"] isKindOfClass:[NSDictionary class]] ? payload[@"aps"] : nil;
    id voip = aps[@"voip"];
    return [voip respondsToSelector:@selector(boolValue)] && [voip boolValue];
}

- (void)reportIncomingCallWithPayload:(NSDictionary *)payload {
    NSMutableDictionary *callInfo = [NSMutableDictionary dictionaryWithDictionary:payload];
    NSString *callId = [self stringValueFromPayload:payload keys:@[@"callId", @"call_id", @"callID"]];
    NSString *callerName = [self stringValueFromPayload:payload keys:@[@"callerName", @"caller_name", @"title"]];

    if (callId.length > 0) {
        callInfo[@"callId"] = callId;
    }
    if (callerName.length > 0) {
        callInfo[@"callerName"] = callerName;
    }

    [[NSNotificationCenter defaultCenter] postNotificationName:MAXVoIPIncomingCallNotification
                                                        object:self
                                                      userInfo:callInfo];

    if (@available(iOS 17.4, *)) {
        [self reportIncomingCallToLiveCommunicationKitWithInfo:callInfo];
    }
}

- (void)reportIncomingCallToLiveCommunicationKitWithInfo:(NSDictionary *)callInfo {
    Class conversationManagerClass = NSClassFromString(@"LiveCommunicationKit.ConversationManager");
    if (!conversationManagerClass) {
        NSLog(@"LiveCommunicationKit is unavailable to Objective-C runtime, fallback to app RTC notification: %@", callInfo);
        return;
    }

    NSLog(@"LiveCommunicationKit Objective-C bridge is required for incoming call: %@", callInfo);
}

- (NSString *)hexStringFromDeviceToken:(NSData *)deviceToken {
    const unsigned char *bytes = deviceToken.bytes;
    NSMutableString *token = [NSMutableString stringWithCapacity:deviceToken.length * 2];
    for (NSUInteger index = 0; index < deviceToken.length; index++) {
        [token appendFormat:@"%02x", bytes[index]];
    }
    return token;
}

- (NSString *)stringValueFromPayload:(NSDictionary *)payload keys:(NSArray<NSString *> *)keys {
    for (NSString *key in keys) {
        id value = payload[key];
        if ([value isKindOfClass:[NSString class]] && [value length] > 0) {
            return value;
        }
    }

    NSDictionary *aps = [payload[@"aps"] isKindOfClass:[NSDictionary class]] ? payload[@"aps"] : nil;
    NSDictionary *alert = [aps[@"alert"] isKindOfClass:[NSDictionary class]] ? aps[@"alert"] : nil;
    NSString *title = alert[@"title"];
    if ([title isKindOfClass:[NSString class]] && title.length > 0) {
        return title;
    }

    return @"";
}

@end
