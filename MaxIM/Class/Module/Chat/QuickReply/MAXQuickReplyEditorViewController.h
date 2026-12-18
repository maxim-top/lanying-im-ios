#import <UIKit/UIKit.h>

@class MAXQuickReplyGroup;
@class MAXQuickReplyItem;

NS_ASSUME_NONNULL_BEGIN

typedef void(^MAXQuickReplyEditorSaveHandler)(MAXQuickReplyGroup *group, NSString *title, NSString *content);
typedef void(^MAXQuickReplyEditorDeleteHandler)(void);

@interface MAXQuickReplyEditorViewController : UIViewController

- (instancetype)initWithGroups:(NSArray<MAXQuickReplyGroup *> *)groups
                 selectedGroup:(nullable MAXQuickReplyGroup *)selectedGroup
                   editingItem:(nullable MAXQuickReplyItem *)editingItem
                   saveHandler:(MAXQuickReplyEditorSaveHandler)saveHandler
                 deleteHandler:(nullable MAXQuickReplyEditorDeleteHandler)deleteHandler;

@end

NS_ASSUME_NONNULL_END
