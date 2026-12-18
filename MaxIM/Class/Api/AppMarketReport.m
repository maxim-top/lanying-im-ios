#import "AppMarketReport.h"

@interface AppMarketReport ()

@property (nonatomic,copy) NSString *vendor;
@property (nonatomic,copy) NSString *clicked;

@end

@implementation AppMarketReport

- (instancetype)initWithVendor:(NSString *)vendor clicked:(NSString *)clicked {
    if (self = [super init]) {
        self.vendor = vendor;
        self.clicked = clicked;
    }
    return self;
}

- (nullable NSString *)apiPath  {
    return @"app/app_market_report";
}

-  (NSDictionary *)requestParams {
    return @{@"vendor": self.vendor,
             @"clicked": self.clicked };
}

- (HQRequestMethod)requestMethod {
    return HQRequestMethodPost;
}

@end
