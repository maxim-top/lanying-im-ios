//
//  MAXVoIPPushManager.h
//  MaxIM
//
//  Created by Codex on 2026/6/30.
//  Copyright © 2026 hyt. All rights reserved.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

extern NSString * const MAXVoIPPushTokenDidUpdateNotification;
extern NSString * const MAXVoIPIncomingCallNotification;

@interface MAXVoIPPushManager : NSObject

+ (instancetype)sharedManager;

- (void)start;

@end

NS_ASSUME_NONNULL_END
