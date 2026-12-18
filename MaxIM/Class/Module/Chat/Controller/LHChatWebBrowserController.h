#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface LHChatWebBrowserController : UIViewController

@property (nonatomic, copy, nullable) void (^URLDidChangeBlock)(NSString *URLString);

- (instancetype)initWithURLString:(NSString *)urlString;

- (instancetype)initWithURLString:(NSString *)urlString domainVerificationEnabled:(BOOL)domainVerificationEnabled;

- (void)verifyAndLoadURLString:(NSString *)urlString;

- (BOOL)canGoBack;

- (void)goBack:(nullable id)sender;

@end

NS_ASSUME_NONNULL_END
