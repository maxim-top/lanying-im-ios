//
//  MAXAvatarManager.h
//  MaxIM
//

#import <UIKit/UIKit.h>

@class BMXGroup;
@class BMXRosterItem;

NS_ASSUME_NONNULL_BEGIN

@interface MAXAvatarManager : NSObject

+ (instancetype)sharedManager;

- (void)showAvatarForGroup:(nullable BMXGroup *)group
               inImageView:(nullable UIImageView *)imageView;
- (void)showAvatarForRoster:(nullable BMXRosterItem *)roster
                inImageView:(nullable UIImageView *)imageView;
- (void)prepareRosterAvatarImageView:(nullable UIImageView *)imageView;
- (void)refreshCompositeIfCachedForGroup:(nullable BMXGroup *)group;
- (nullable UIImage *)cachedAvatarForGroup:(nullable BMXGroup *)group;

@end

NS_ASSUME_NONNULL_END
