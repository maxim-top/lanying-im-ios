#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// UIKit renderer for ordered SDK card contents.
@interface MAXCardView : UIView

@property (class, nonatomic, readonly) CGFloat cardWidth;

+ (CGFloat)heightForContents:(NSArray<NSDictionary<NSString *, id> *> *)contents;
- (void)configureWithContents:(NSArray<NSDictionary<NSString *, id> *> *)contents
                       cardId:(NSString *)cardId;
- (NSInteger)itemIndexAtPoint:(CGPoint)point;

@end

NS_ASSUME_NONNULL_END
