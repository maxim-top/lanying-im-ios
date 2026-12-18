//
//  LHTools.m
//  LHChatUI
//
//  Created by hyt on 2016/12/23.
//  Copyright © 2016年 hyt. All rights reserved.
//

#import "LHTools.h"
#import <AVFoundation/AVFoundation.h>
#import <Photos/Photos.h>
#import <UIKit/UIKit.h>
#import "NSDate+Judge.h"

@implementation LHTools

+ (BOOL)photoLimit {
    if (![UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypePhotoLibrary]) {
        return NO;
    }

    PHAuthorizationStatus authStatus = [PHPhotoLibrary authorizationStatus];
    if (authStatus == PHAuthorizationStatusRestricted ||
        authStatus == PHAuthorizationStatusDenied) {

        MAXLog(@"相册权限受限");

        return NO;
    }

    return YES;
}


+ (BOOL)cameraLimit {
    
    AVAuthorizationStatus authStatus = [AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeVideo];
    
    if (authStatus == AVAuthorizationStatusRestricted ||
        authStatus == AVAuthorizationStatusDenied){
        
        MAXLog(@"相机权限受限");
        
        return NO;
        
    } else {
        return YES;
    }
}

+ (BOOL)microphoneLimit {
    AVAuthorizationStatus authStatus = [AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeAudio];
    
    if (authStatus == AVAuthorizationStatusRestricted ||
        authStatus == AVAuthorizationStatusDenied){
        
        MAXLog(@"麦克风权限受限");
        
        return NO;
        
    } else {
        return YES;
    }
}

+ (void)showPermissionSettingAlertWithMessage:(NSString *)message
                      presentingViewController:(UIViewController *)viewController {
    UIViewController *presentingViewController = viewController ?: [self lh_topViewController];
    if (!presentingViewController) {
        [self openAppSettings];
        return;
    }

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:nil
                                                                   message:message
                                                            preferredStyle:UIAlertControllerStyleAlert];
    UIAlertAction *confirm = [UIAlertAction actionWithTitle:NSLocalizedString(@"Confirm", @"确定")
                                                      style:UIAlertActionStyleDefault
                                                    handler:^(__unused UIAlertAction *action) {
        [self openAppSettings];
    }];
    [alert addAction:confirm];

    [presentingViewController presentViewController:alert animated:YES completion:nil];
}

+ (void)openAppSettings {
    NSURL *settingsURL = [NSURL URLWithString:UIApplicationOpenSettingsURLString];
    UIApplication *application = [UIApplication sharedApplication];
    if ([application respondsToSelector:@selector(openURL:options:completionHandler:)]) {
        [application openURL:settingsURL options:@{} completionHandler:nil];
    } else {
        [application openURL:settingsURL];
    }
}

+ (UIViewController *)lh_topViewController {
    UIViewController *viewController = [UIApplication sharedApplication].keyWindow.rootViewController;
    while (viewController.presentedViewController) {
        viewController = viewController.presentedViewController;
    }
    if ([viewController isKindOfClass:[UINavigationController class]]) {
        return [(UINavigationController *)viewController topViewController];
    }
    if ([viewController isKindOfClass:[UITabBarController class]]) {
        return [(UITabBarController *)viewController selectedViewController];
    }
    return viewController;
}

+ (NSString *)dayStringWithDate:(NSString *)date {
    date = date.length > 10 ? date : [NSString stringWithFormat:@"%@",[NSDate dateWithTimeIntervalSince1970:0]];
    NSTimeInterval time = [[date substringToIndex:10] doubleValue];//因为时差问题要加8小时
    NSDate *sinceDate = [NSDate dateWithTimeIntervalSince1970:time];
    return [sinceDate lh_dayString];
}

+ (NSString *)dayStringOnConversationListWithDate:(NSString *)date {
    date = date.length > 10 ? date : [NSString stringWithFormat:@"%@",[NSDate dateWithTimeIntervalSince1970:0]];
    NSTimeInterval time = [[date substringToIndex:10] doubleValue];//因为时差问题要加8小时
    NSDate *sinceDate = [NSDate dateWithTimeIntervalSince1970:time];
    return [sinceDate lh_dayStringOnConversationList];
}

@end
