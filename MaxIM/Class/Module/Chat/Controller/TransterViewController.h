//
//  TransterViewController.h
//  MaxIM
//
//  Created by hyt on 2019/1/11.
//  Copyright © 2019年 hyt. All rights reserved.
//

#import <UIKit/UIKit.h>
#import <floo-ios/floo_proxy.h>

@protocol TransterContactProtocol <NSObject>

@optional
- (void)transterSlectedRoster:(BMXRosterItem *)roster;
- (void)transterSlectedGroup:(BMXGroup *)group;
- (void)transterSlectedRosters:(NSArray<BMXRosterItem *> *)rosters groups:(NSArray<BMXGroup *> *)groups;

@end

NS_ASSUME_NONNULL_BEGIN

@interface TransterViewController : UIViewController

@property (nonatomic,assign) id<TransterContactProtocol> delegate;

@end

NS_ASSUME_NONNULL_END
