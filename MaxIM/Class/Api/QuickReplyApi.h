#import <Foundation/Foundation.h>
#import "MAXQuickReplyModels.h"

NS_ASSUME_NONNULL_BEGIN

@interface QuickReplyApi : NSObject

// 拉取全部列表（进入页面时调用，覆盖本地）
- (void)fetchQuickReplyListWithCompletion:(void(^)(BOOL success, NSArray<MAXQuickReplyItem *> * _Nullable items, NSError * _Nullable error))completion;

// 创建
- (void)createQuickReplyWithGroup:(NSString *)group
                             text:(NSString *)text
                       completion:(void(^)(BOOL success, MAXQuickReplyItem * _Nullable item, NSError * _Nullable error))completion;

// 更新
- (void)updateQuickReplyId:(NSNumber *)itemId
                     group:(NSString *)group
                      text:(NSString *)text
                completion:(void(^)(BOOL success, NSError * _Nullable error))completion;

// 删除
- (void)deleteQuickReplyId:(NSNumber *)itemId
                completion:(void(^)(BOOL success, NSError * _Nullable error))completion;

@end

NS_ASSUME_NONNULL_END
