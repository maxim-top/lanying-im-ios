#import "BaseStorage.h"
#import "MAXQuickReplyModels.h"

NS_ASSUME_NONNULL_BEGIN

@interface QuickReplyStorage : BaseStorage

+ (MAXQuickReplyStore *)defaultStore;

@end

NS_ASSUME_NONNULL_END
