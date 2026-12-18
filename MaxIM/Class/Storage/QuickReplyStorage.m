#import "QuickReplyStorage.h"
#import "IMAcountInfoStorage.h"
#import "IMAcount.h"

@implementation QuickReplyStorage

+ (NSString *)modelPath {
    IMAcount *account = [IMAcountInfoStorage loadObject];
    if (account.usedId.length > 0) {
        return [NSString stringWithFormat:@"QuickReplyStorage_%@", account.usedId];
    }
    return @"QuickReplyStorage";
}

+ (MAXQuickReplyStore *)defaultStore {
    MAXQuickReplyStore *store = [self loadObject];
    if (![store isKindOfClass:[MAXQuickReplyStore class]]) {
        store = [[MAXQuickReplyStore alloc] init];
    }
    return [store normalizedStore];
}

@end
