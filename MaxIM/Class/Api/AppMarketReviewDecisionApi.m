#import "AppMarketReviewDecisionApi.h"

@interface AppMarketReviewDecisionApi ()

@property (nonatomic, copy) NSString *vendor;

@end

@implementation AppMarketReviewDecisionApi

- (instancetype)initWithVendor:(NSString *)vendor {
    if (self = [super init]) {
        self.vendor = vendor;
    }
    return self;
}

- (nullable NSString *)apiPath  {
    return @"app/app_market_review_decision";
}

- (NSDictionary *)requestParams {
    return @{@"vendor": self.vendor ?: @""};
}

- (HQRequestMethod)requestMethod {
    return HQRequestMethodGet;
}

@end
