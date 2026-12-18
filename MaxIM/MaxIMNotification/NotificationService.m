//
//  NotificationService.m
//  MaxIMNotification
//
//  Created by lhr on 2023/3/16.
//  Copyright © 2023 hyt. All rights reserved.
//

#import "NotificationService.h"
#import <AudioToolbox/AudioToolbox.h>

@interface NotificationService ()

@property (nonatomic, strong) void (^contentHandler)(UNNotificationContent *contentToDeliver);
@property (nonatomic, strong) UNMutableNotificationContent *bestAttemptContent;
@property (nonatomic, strong, nullable) dispatch_source_t ringTimer;
@property (nonatomic, assign) SystemSoundID ringSoundID;
@property (nonatomic, assign) NSInteger remainingRingTimes;
@property (nonatomic, assign) BOOL didDeliverContent;
@end

@implementation NotificationService

- (void)dealloc {
    [self stopContinuousRing];
}

- (BOOL)isRTCCallNotification:(UNNotificationRequest *)request {
    id contentType = request.content.userInfo[@"content_type"];
    return [contentType isKindOfClass:[NSString class]] && [contentType isEqualToString:@"RTC"];
}

- (void)startContinuousRing {
    if (@available(iOS 12.0, *)) {
        [self stopContinuousRing];

        self.remainingRingTimes = 12;
        self.ringSoundID = 0;

        NSURL *soundURL = nil;
        NSString *path = [[NSBundle mainBundle] pathForResource:@"bell" ofType:@"mp3"];
        if (path.length > 0) {
            soundURL = [NSURL fileURLWithPath:path];
        }

        if (soundURL) {
            AudioServicesCreateSystemSoundID((__bridge CFURLRef)soundURL, &_ringSoundID);
        }

        dispatch_queue_t queue = dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0);
        self.ringTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, queue);
        dispatch_source_set_timer(self.ringTimer, DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC, 100 * NSEC_PER_MSEC);

        __weak typeof(self) weakSelf = self;
        dispatch_source_set_event_handler(self.ringTimer, ^{
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf) {
                return;
            }

            if (strongSelf.remainingRingTimes <= 0) {
                [strongSelf stopContinuousRing];
                [strongSelf deliverBestAttemptContentIfNeeded];
                return;
            }

            if (strongSelf.ringSoundID != 0) {
                AudioServicesPlaySystemSound(strongSelf.ringSoundID);
            }
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate);
            strongSelf.remainingRingTimes--;
        });

        dispatch_resume(self.ringTimer);
    } else {
        [self deliverBestAttemptContentIfNeeded];
    }
}

- (void)stopContinuousRing {
    if (self.ringTimer) {
        dispatch_source_cancel(self.ringTimer);
        self.ringTimer = nil;
    }

    if (self.ringSoundID != 0) {
        AudioServicesDisposeSystemSoundID(self.ringSoundID);
        self.ringSoundID = 0;
    }
}

- (void)deliverBestAttemptContentIfNeeded {
    if (self.didDeliverContent || !self.contentHandler || !self.bestAttemptContent) {
        return;
    }

    self.didDeliverContent = YES;
    self.contentHandler(self.bestAttemptContent);
}

- (void)ring {
    [self startContinuousRing];
}

- (void)didReceiveNotificationRequest:(UNNotificationRequest *)request withContentHandler:(void (^)(UNNotificationContent * _Nonnull))contentHandler {
    self.contentHandler = contentHandler;
    self.bestAttemptContent = [request.content mutableCopy];
    self.didDeliverContent = NO;

    if ([self isRTCCallNotification:request]) {
        self.bestAttemptContent.sound = [UNNotificationSound soundNamed:@"bell.mp3"];
        if (@available(iOS 12.0, *)) {
            [self startContinuousRing];
        } else {
            [self deliverBestAttemptContentIfNeeded];
        }
    } else {
        [self deliverBestAttemptContentIfNeeded];
    }
}

- (void)serviceExtensionTimeWillExpire {
    [self stopContinuousRing];
    [self deliverBestAttemptContentIfNeeded];
}

@end
