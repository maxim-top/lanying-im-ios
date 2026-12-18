//
//  AppDelegate.h
//  MaxIM
//
//  Created by hyt on 2018/11/14.
//  Copyright © 2018年 hyt. All rights reserved.
//

#import <UIKit/UIKit.h>

@class MAXTabBarController;

@interface AppDelegate : UIResponder <UIApplicationDelegate>

@property (strong, nonatomic) UIWindow *window;
@property (nonatomic, assign) BOOL accountSwitchInProgress;
@property(nonatomic, assign) BOOL isDisconnected; //disconnected because the app entered the background

@property (nonatomic, assign) CGFloat statusBarHeight;
- (void)userLogin;
- (void)beginAccountSwitchTrace;
- (void)logAccountSwitchStage:(NSString *)stage;
- (void)finishAccountSwitchTrace;

- (void)removeIMListenerAndLogout;

- (void)setupMainViewController;

- (void)reloadAppID:(NSString *)appid;

- (BOOL)processSchemeWithURL:(NSString *)url;

- (BOOL)processExternalLinkWithPath:(NSString *)path;
- (void)processEmbeddedClientLink:(NSURL *)url;
@end

