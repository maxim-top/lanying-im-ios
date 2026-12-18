#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef void(^MAXQuickReplySelectionHandler)(NSString *content);

@interface MAXQuickReplyViewController : UIViewController

- (instancetype)initWithSelectionHandler:(nullable MAXQuickReplySelectionHandler)selectionHandler;

@end

NS_ASSUME_NONNULL_END
