//
//  LHTools.h
//  LHChatUI
//
//  Created by hyt on 2016/12/23.
//  Copyright © 2016年 hyt. All rights reserved.
//

#import <Foundation/Foundation.h>

@class UIViewController;

@interface LHTools : NSObject


/**
 相机权限

 @return YES or NO
 */
+ (BOOL)cameraLimit;

/**
 相册权限
 
 @return YES or NO
 */
+ (BOOL)photoLimit;

/**
 麦克风权限
 
 @return YES or NO
 */
+ (BOOL)microphoneLimit;

/**
 权限受限提示，确认后跳转到系统设置

 @param message 提示内容
 @param viewController 弹窗所在控制器
 */
+ (void)showPermissionSettingAlertWithMessage:(NSString *)message
                      presentingViewController:(UIViewController *)viewController;


/**
 时间处理
 @param date 时间戳
 @return 处理后的格式
 */
+ (NSString *)dayStringWithDate:(NSString *)date;

/**
 时间处理
 @param date 时间戳
 @return 处理后的格式
 */
+ (NSString *)dayStringOnConversationListWithDate:(NSString *)date;

@end
