#import <UIKit/UIKit.h>

@class LHCardComposerView;
@class LHCardDraftItem;

NS_ASSUME_NONNULL_BEGIN

@interface LHCardComposerView : UIView

@property (nonatomic, strong, readonly) UITextView *activeTextView;
@property (nonatomic, weak, nullable) UIResponder *overrideNextResponder;
@property (nonatomic, assign, readonly) CGFloat desiredHeight;
@property (nonatomic, assign, readonly) NSUInteger fileItemCount;
@property (nonatomic, assign, readonly) BOOL hasAttachments;

@property (nonatomic, copy, nullable) void (^contentDidChange)(LHCardComposerView *composer);
@property (nonatomic, copy, nullable) BOOL (^shouldChangeText)(UITextView *textView, NSRange range, NSString *replacementText);
@property (nonatomic, copy, nullable) void (^didBeginEditing)(UITextView *textView);
@property (nonatomic, copy, nullable) void (^didEndEditing)(UITextView *textView);
@property (nonatomic, copy, nullable) void (^previewItem)(LHCardDraftItem *item);

- (NSArray<LHCardDraftItem *> *)orderedItems;
- (NSArray<LHCardDraftItem *> *)draftItemsWithoutSync;
- (void)setDraftItems:(NSArray<LHCardDraftItem *> *)items;
- (BOOL)insertDraftItemsAtCursor:(NSArray<LHCardDraftItem *> *)items;
- (void)setPlainText:(NSString *)text;
- (void)appendTextAtCursor:(NSString *)text;
- (void)notifyActiveTextChanged;
- (void)reset;

@end

NS_ASSUME_NONNULL_END
