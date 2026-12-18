#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface ScanLoginStorage : NSObject

+ (instancetype)shared;
- (void)saveWithAppId:(NSString *)appId user:(NSString *)user password:(NSString *)password;
- (nullable NSDictionary *)consume;
- (BOOL)hasData;
- (void)clear;

@end

NS_ASSUME_NONNULL_END
