//  ************************************************************************
//
//  NetworkStatusMonitor.m
//  MaxIMDemo
//
//  Created by hyt on 2017/9/30.
//  ----------------------------------------------------------------------
//
//                    Copyright (C) 2018-2019   MaxIM.Top
//
// You may obtain a copy of the licence at http://www.maxim.top/LICENCE-MAXIM.md
//
//  ----------------------------------------------------------------------


#import "NetworkStatusMonitor.h"
#import "AFNetworkReachabilityManager.h"
#import <Network/Network.h>

@interface NetworkStatusMonitor()

@property (nonatomic, strong) NSPointerArray *delegateArray;
@property (nonatomic, strong) dispatch_queue_t pathMonitorQueue;

@end

@implementation NetworkStatusMonitor

+ (instancetype)shared {
    static dispatch_once_t onceToken;
    static NetworkStatusMonitor *instance;
    dispatch_once(&onceToken, ^{
        instance = [[NetworkStatusMonitor alloc] init];
    });
    return instance;
}

- (instancetype)init {
    if (self = [super init]) {
        [self p_startMonitor];
    }
    return self;
}

- (void)p_startMonitor {
    AFNetworkReachabilityManager *mgr = [AFNetworkReachabilityManager sharedManager];
    [mgr setReachabilityStatusChangeBlock:^(AFNetworkReachabilityStatus status) {
        switch (status) {
            case AFNetworkReachabilityStatusUnknown:
                MAXLog(@"未知网络");
                break;
            case AFNetworkReachabilityStatusNotReachable:
                MAXLog(@"没有网络(断网)");
                [self p_postNotificationWithStatus:NotReachable];
                break;
            case AFNetworkReachabilityStatusReachableViaWWAN:
                MAXLog(@"手机自带网络");
                [self p_postNotificationWithStatus:ReachableViaWWAN];
                break;
            case AFNetworkReachabilityStatusReachableViaWiFi:
                MAXLog(@"WIFI");
                [self p_postNotificationWithStatus:ReachableViaWiFi];
                break;
        }
    }];
    // 3.开始监控
    [mgr startMonitoring];
}

- (void)waitForStableReachablePathWithTimeout:(NSTimeInterval)timeout
                                   completion:(NetworkPathStableCompletion)completion {
    if (!completion) {
        return;
    }
    if (@available(iOS 12.0, *)) {
        nw_path_monitor_t monitor = nw_path_monitor_create();
        __block BOOL completed = NO;
        __block NSString *lastSignature = nil;
        __block dispatch_block_t pendingStableBlock = nil;
        dispatch_queue_t queue = self.pathMonitorQueue;

        void (^finish)(BOOL, NetworkStatus) = ^(BOOL reachable, NetworkStatus status) {
            if (completed) {
                return;
            }
            completed = YES;
            if (pendingStableBlock) {
                dispatch_block_cancel(pendingStableBlock);
                pendingStableBlock = nil;
            }
            nw_path_monitor_cancel(monitor);
            dispatch_async(dispatch_get_main_queue(), ^{
                completion(reachable, status);
            });
        };

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MAX(timeout, 0.1) * NSEC_PER_SEC)), queue, ^{
            finish(self.networkStatus != NotReachable, self.networkStatus);
        });

        nw_path_monitor_set_update_handler(monitor, ^(nw_path_t path) {
            if (completed) {
                return;
            }
            if (nw_path_get_status(path) != nw_path_status_satisfied) {
                lastSignature = nil;
                if (pendingStableBlock) {
                    dispatch_block_cancel(pendingStableBlock);
                    pendingStableBlock = nil;
                }
                return;
            }

            NetworkStatus status = NotReachable;
            NSString *interface = nil;
            if (nw_path_uses_interface_type(path, nw_interface_type_wifi)) {
                status = ReachableViaWiFi;
                interface = @"wifi";
            } else if (nw_path_uses_interface_type(path, nw_interface_type_cellular)) {
                status = ReachableViaWWAN;
                interface = @"cellular";
            } else if (nw_path_uses_interface_type(path, nw_interface_type_wired)) {
                status = ReachableViaWiFi;
                interface = @"wired";
            } else if (nw_path_uses_interface_type(path, nw_interface_type_loopback)) {
                status = ReachableViaWiFi;
                interface = @"loopback";
            }
            if (!interface) {
                return;
            }

            BOOL constrained = NO;
            if (@available(iOS 13.0, *)) {
                constrained = nw_path_is_constrained(path);
            }
            NSString *signature = [NSString stringWithFormat:@"%@-%d", interface, constrained];
            lastSignature = signature;
            if (pendingStableBlock) {
                dispatch_block_cancel(pendingStableBlock);
            }

            pendingStableBlock = dispatch_block_create(0, ^{
                if ([lastSignature isEqualToString:signature]) {
                    MAXLog(@"NWPath stable, interface=%@, constrained=%d", interface, constrained);
                    finish(YES, status);
                }
            });
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), queue, pendingStableBlock);
        });
        nw_path_monitor_set_queue(monitor, queue);
        nw_path_monitor_start(monitor);
    } else {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            completion(self.networkStatus != NotReachable, self.networkStatus);
        });
    }
}

- (void)p_postNotificationWithStatus:(NetworkStatus)status{
    if (_networkStatus == status) {
        return;
    }
    for (id delegate in self.delegateArray) {
        if ([delegate respondsToSelector:@selector(networkStatusMonitorOldStatus:currentStatus:)]) {
            [delegate networkStatusMonitorOldStatus:_networkStatus
                                      currentStatus:status];
        }
    }
    _networkStatus = status;
    if (status == ReachableViaWWAN) {
//        [[NSNotificationCenter defaultCenter] postNotificationName:kNotifationConnectingiPhoneNetwork object:nil];
    } else if (status == ReachableViaWiFi) {
//        [[NSNotificationCenter defaultCenter] postNotificationName:kNotifationConnectingInWifiNetwork object:nil];
    } else if (status == NotReachable) {
//        [[NSNotificationCenter defaultCenter] postNotificationName:kNotifationDisConnectionNetwork object:nil];
    }
}

#pragma mark - Setter
- (void)setDelegate:(id<NetworkStatusMonitorDelegate>)delegate {
    if ([delegate respondsToSelector:@selector(networkStatusMonitorOldStatus:currentStatus:)]) {
        for (id target in self.delegateArray) {
            if ([delegate isKindOfClass:[target class]]) {
                return;
            }
        }
        [self.delegateArray addPointer:(__bridge void *)delegate];
    }
}

-(NSPointerArray *)delegateArray {
    if (!_delegateArray) {
        _delegateArray = [NSPointerArray weakObjectsPointerArray];
    }
    return _delegateArray;
}

- (dispatch_queue_t)pathMonitorQueue {
    if (!_pathMonitorQueue) {
        _pathMonitorQueue = dispatch_queue_create("com.maxim.network.path.monitor", DISPATCH_QUEUE_SERIAL);
    }
    return _pathMonitorQueue;
}

@end
