#import "ScanLoginStorage.h"

static NSString * const kScanLoginStorageKey = @"ScanLoginStorage.pending";

@implementation ScanLoginStorage

+ (instancetype)shared {
    static ScanLoginStorage *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[ScanLoginStorage alloc] init];
    });
    return instance;
}

- (void)saveWithAppId:(NSString *)appId user:(NSString *)user password:(NSString *)password {
    if (appId.length == 0 || user.length == 0 || password.length == 0) {
        return;
    }
    NSDictionary *payload = @{
        @"appId": appId,
        @"userName": user,
        @"password": password
    };
    [[NSUserDefaults standardUserDefaults] setObject:payload forKey:kScanLoginStorageKey];
}

- (nullable NSDictionary *)consume {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSDictionary *payload = [defaults objectForKey:kScanLoginStorageKey];
    if (payload) {
        [defaults removeObjectForKey:kScanLoginStorageKey];
    }
    return payload;
}

- (BOOL)hasData {
    return [[NSUserDefaults standardUserDefaults] objectForKey:kScanLoginStorageKey] != nil;
}

- (void)clear {
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:kScanLoginStorageKey];
}

@end
