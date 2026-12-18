#import "BaseApi.h"

NS_ASSUME_NONNULL_BEGIN

@interface AppMarketReport : BaseApi

- (instancetype)initWithVendor:(NSString *)vendor clicked:(NSString *)clicked;

@end

NS_ASSUME_NONNULL_END
