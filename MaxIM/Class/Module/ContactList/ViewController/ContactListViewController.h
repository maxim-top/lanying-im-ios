//
//  ContactListViewController.h
//  MaxIM
//
//  Created by hyt on 2018/11/17.
//  Copyright © 2018年 hyt. All rights reserved.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface ContactListViewController : UIViewController

- (void)stopAccountActivity;

- (void)contactRefreshIfNeededToast:(BOOL)isNeed;

@end

NS_ASSUME_NONNULL_END
