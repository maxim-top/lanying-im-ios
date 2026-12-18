#import "LHChatWebBrowserController.h"
#import <WebKit/WebKit.h>
#import "GetDomainAccessibility.h"
#import "MainViewController.h"
#import "AppDelegate.h"

typedef NS_ENUM(NSUInteger, LHChatBrowserDomainStatus) {
    LHChatBrowserDomainStatusForbidden,
    LHChatBrowserDomainStatusWarning,
    LHChatBrowserDomainStatusSafe,
};

@interface LHChatWebBrowserController () <WKNavigationDelegate, WKUIDelegate>

@property (nonatomic, copy) NSString *initialURLString;
@property (nonatomic, strong) WKWebView *webView;
@property (nonatomic, strong) NSString *pendingAllowedURLString;
@property (nonatomic, assign) BOOL shouldAllowNextNavigation;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSString *> *domainStatusCache;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSNumber *> *recentWarningTimestamps;
@property (nonatomic, assign) BOOL domainVerificationEnabled;
@property (nonatomic, assign) BOOL openingClient;
@property (nonatomic, assign) NSUInteger domainVerificationGeneration;

@end

@implementation LHChatWebBrowserController

- (instancetype)initWithURLString:(NSString *)urlString {
    return [self initWithURLString:urlString domainVerificationEnabled:YES];
}

- (instancetype)initWithURLString:(NSString *)urlString domainVerificationEnabled:(BOOL)domainVerificationEnabled {
    if (self = [super init]) {
        _initialURLString = [urlString copy];
        _domainStatusCache = [NSMutableDictionary dictionary];
        _recentWarningTimestamps = [NSMutableDictionary dictionary];
        _domainVerificationEnabled = domainVerificationEnabled;
    }
    return self;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.openingClient = NO;
    self.navigationController.navigationBarHidden = NO;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    self.title = @"";
    [self setupBackBarButtonItem];

    WKWebViewConfiguration *configuration = [[WKWebViewConfiguration alloc] init];
    configuration.preferences.javaScriptCanOpenWindowsAutomatically = YES;
    WKUserContentController *userContentController = [[WKUserContentController alloc] init];
    NSString *windowOpenScript = @"window.open=function(url,name,specs){if(url&&url!=='about:blank'){window.location.href=url;}return window;};";
    WKUserScript *userScript = [[WKUserScript alloc] initWithSource:windowOpenScript injectionTime:WKUserScriptInjectionTimeAtDocumentStart forMainFrameOnly:NO];
    [userContentController addUserScript:userScript];
    configuration.userContentController = userContentController;

    self.webView = [[WKWebView alloc] initWithFrame:CGRectZero configuration:configuration];
    self.webView.navigationDelegate = self;
    self.webView.UIDelegate = self;
    self.webView.allowsBackForwardNavigationGestures = YES;
    self.webView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.webView];
    [NSLayoutConstraint activateConstraints:@[
        [self.webView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.webView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.webView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.webView.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor]
    ]];
    [self.webView addObserver:self forKeyPath:@"title" options:NSKeyValueObservingOptionNew context:nil];

    if (self.initialURLString.length) {
        [self verifyAndLoadURLString:self.initialURLString];
    }
}

- (void)setupBackBarButtonItem {
    UIImage *backImage = self.navigationController.navigationBar.backIndicatorImage;
    if (!backImage) {
        if (@available(iOS 13.0, *)) {
            backImage = [UIImage systemImageNamed:@"chevron.backward"];
        }
    }
    if (backImage) {
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithImage:backImage style:UIBarButtonItemStylePlain target:self action:@selector(backOrClose:)];
    } else {
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:NSLocalizedString(@"Back", @"返回") style:UIBarButtonItemStylePlain target:self action:@selector(backOrClose:)];
    }
}

- (void)backOrClose:(id)sender {
    if ([self.webView canGoBack]) {
        [self.webView goBack];
        return;
    }
    if (self.navigationController.viewControllers.count > 1) {
        [self.navigationController popViewControllerAnimated:YES];
    } else {
        [self dismissViewControllerAnimated:YES completion:nil];
    }
}

- (void)goBack:(id)sender {
    if ([self.webView canGoBack]) {
        [self.webView goBack];
    }
}

- (BOOL)canGoBack {
    return [self.webView canGoBack];
}


- (void)verifyAndLoadURLString:(NSString *)urlString {
    if (self.openingClient) return;
    NSURL *url = [NSURL URLWithString:urlString];
    if ([self handleClientUniversalLink:url]) {
        return;
    }
    if (!url || !url.host || ![self isSupportedWebScheme:url.scheme]) {
        [self showForbiddenAlertForURL:url];
        return;
    }

    if (!self.domainVerificationEnabled) {
        [self loadURL:url];
        return;
    }

    NSString *domain = url.host.lowercaseString;
    NSString *cachedAction = self.domainStatusCache[domain];
    if (cachedAction.length) {
        MAXLog(@"[WebView][Domain] verify_cache domain=%@ path=%@ action=%@", domain, url.path, cachedAction);
        [self handleDomainAction:cachedAction forURL:url domain:domain];
        return;
    }

    GetDomainAccessibility *api = [[GetDomainAccessibility alloc] initWithDomain:domain];
    NSUInteger generation = self.domainVerificationGeneration;
    MAXLog(@"[WebView][Domain] verify_start domain=%@ path=%@ generation=%lu", domain, url.path, (unsigned long)generation);
    __weak typeof(self) weakSelf = self;
    [api startWithSuccessBlock:^(ApiResult * _Nullable result) {
        NSString *action = @"forbidden";
        if (result.isOK) {
            NSDictionary *configDic = result.resultData;
            action = [configDic[@"action"] ?: @"forbidden" copy];
        }
        if (!action.length) {
            action = @"forbidden";
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf || strongSelf.openingClient || strongSelf.domainVerificationGeneration != generation) {
                MAXLog(@"[WebView][Domain] verify_ignored domain=%@ path=%@ action=%@ generation=%lu", domain, url.path, action, (unsigned long)generation);
                return;
            }
            MAXLog(@"[WebView][Domain] verify_result domain=%@ path=%@ action=%@ apiCode=%@", domain, url.path, action, result.code);
            strongSelf.domainStatusCache[domain] = action;
            [strongSelf handleDomainAction:action forURL:url domain:domain];
        });
    } failureBlock:^(NSError * _Nullable error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf || strongSelf.openingClient || strongSelf.domainVerificationGeneration != generation) {
                MAXLog(@"[WebView][Domain] verify_ignored domain=%@ path=%@ errorDomain=%@ errorCode=%ld generation=%lu", domain, url.path, error.domain, (long)error.code, (unsigned long)generation);
                return;
            }
            MAXLog(@"[WebView][Domain] verify_failed domain=%@ path=%@ errorDomain=%@ errorCode=%ld", domain, url.path, error.domain, (long)error.code);
            strongSelf.domainStatusCache[domain] = @"forbidden";
            [strongSelf handleDomainAction:@"forbidden" forURL:url domain:domain];
        });
    }];
}

- (void)handleDomainAction:(NSString *)action forURL:(NSURL *)url domain:(NSString *)domain {
    LHChatBrowserDomainStatus status = [self domainStatusFromAction:action];
    switch (status) {
        case LHChatBrowserDomainStatusSafe:
            [self loadURL:url];
            break;
        case LHChatBrowserDomainStatusWarning:
            if ([self shouldBypassWarningForDomain:domain]) {
                [self loadURL:url];
                break;
            }
            [self showRiskWarningForURL:url domain:domain];
            break;
        case LHChatBrowserDomainStatusForbidden:
        default:
            [self showForbiddenAlertForURL:url];
            break;
    }
}

- (LHChatBrowserDomainStatus)domainStatusFromAction:(NSString *)action {
    if ([action isEqualToString:@"safe"]) {
        return LHChatBrowserDomainStatusSafe;
    }
    if ([action isEqualToString:@"warning"]) {
        return LHChatBrowserDomainStatusWarning;
    }
    return LHChatBrowserDomainStatusForbidden;
}

- (BOOL)isSupportedWebScheme:(NSString *)scheme {
    if (!scheme.length) {
        return NO;
    }
    NSString *lowercasedScheme = scheme.lowercaseString;
    return [lowercasedScheme isEqualToString:@"http"] || [lowercasedScheme isEqualToString:@"https"];
}

- (BOOL)handleClientUniversalLink:(NSURL *)url {
    if (![url.scheme.lowercaseString isEqualToString:@"https"] ||
        ![url.host.lowercaseString isEqualToString:@"package.maximtop.com"] ||
        (![url.path isEqualToString:@"/sc"] && ![url.path isEqualToString:@"/gc"])) {
        return NO;
    }

    NSURLComponents *components = [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO];
    BOOL hasLink = NO;
    for (NSURLQueryItem *item in components.queryItems) {
        if ([item.name isEqualToString:@"link"] && item.value.length > 0) {
            hasLink = YES;
            break;
        }
    }
    if (!hasLink) return NO;

    UITabBarController *tabBarController = self.tabBarController;
    for (UIViewController *controller in tabBarController.viewControllers) {
        if (![controller isKindOfClass:UINavigationController.class]) continue;
        UINavigationController *navigationController = (UINavigationController *)controller;
        if (![navigationController.viewControllers.firstObject isKindOfClass:MainViewController.class]) continue;

        // Ignore outstanding verification results and browser fallback navigations after handing off.
        self.openingClient = YES;
        self.domainVerificationGeneration++;
        MAXLog(@"[WebView][Domain] open_client domain=%@ path=%@ generation=%lu", url.host, url.path, (unsigned long)self.domainVerificationGeneration);
        self.shouldAllowNextNavigation = NO;
        self.pendingAllowedURLString = nil;
        [self.webView stopLoading];
        dispatch_async(dispatch_get_main_queue(), ^{
            [self.view endEditing:YES];
            [navigationController popToRootViewControllerAnimated:NO];
            tabBarController.selectedViewController = navigationController;
            AppDelegate *appDelegate = (AppDelegate *)UIApplication.sharedApplication.delegate;
            [appDelegate processEmbeddedClientLink:url];
        });
        return YES;
    }
    return NO;
}

- (BOOL)isJavaScriptScheme:(NSString *)scheme {
    if (!scheme.length) {
        return NO;
    }
    return [scheme.lowercaseString isEqualToString:@"javascript"];
}

- (void)loadURL:(NSURL *)url {
    if (!url || self.openingClient) return;
    self.pendingAllowedURLString = url.absoluteString;
    self.shouldAllowNextNavigation = YES;
    [self notifyURLDidChange:url.absoluteString];
    NSURLRequest *request = [NSURLRequest requestWithURL:url];
    [self.webView loadRequest:request];
}

- (void)notifyURLDidChange:(NSString *)URLString {
    if (URLString.length && self.URLDidChangeBlock) {
        self.URLDidChangeBlock(URLString);
    }
}

- (void)showRiskWarningForURL:(NSURL *)url domain:(NSString *)domain {
    if (self.openingClient) {
        MAXLog(@"[WebView][Domain] alert_suppressed type=warning domain=%@ path=%@ reason=opening_client", domain, url.path);
        return;
    }
    MAXLog(@"[WebView][Domain] alert_show type=warning domain=%@ path=%@", domain, url.path);
    [self markWarningShownForDomain:domain];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"risk_notice", @"Risk Notice")
                                                                   message:NSLocalizedString(@"risk_notice_open_browser", @"Please keep your account and property safe. You will open this website with a built-in web browser.")
                                                            preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) weakSelf = self;
    UIAlertAction *confirm = [UIAlertAction actionWithTitle:NSLocalizedString(@"Confirm", @"Confirm")
                                                      style:UIAlertActionStyleDefault
                                                    handler:^(UIAlertAction * _Nonnull action) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf.domainStatusCache[domain] = @"safe";
        [strongSelf loadURL:url];
    }];
    UIAlertAction *cancel = [UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel", @"Cancel") style:UIAlertActionStyleCancel handler:nil];
    [alert addAction:confirm];
    [alert addAction:cancel];
    [self presentViewController:alert animated:YES completion:nil];
}

- (NSString *)baseDomainForHost:(NSString *)host {
    if (!host.length) {
        return @"";
    }
    NSArray<NSString *> *parts = [host componentsSeparatedByString:@"."];
    if (parts.count <= 2) {
        return host;
    }
    NSString *last = parts[parts.count - 1];
    NSString *secondLast = parts[parts.count - 2];
    return [NSString stringWithFormat:@"%@.%@", secondLast, last];
}

- (void)markWarningShownForDomain:(NSString *)domain {
    NSString *baseDomain = [self baseDomainForHost:domain];
    if (!baseDomain.length) {
        return;
    }
    self.recentWarningTimestamps[baseDomain] = @(CFAbsoluteTimeGetCurrent());
}

- (BOOL)shouldBypassWarningForDomain:(NSString *)domain {
    NSString *baseDomain = [self baseDomainForHost:domain];
    if (!baseDomain.length) {
        return NO;
    }
    NSNumber *timestamp = self.recentWarningTimestamps[baseDomain];
    if (!timestamp) {
        return NO;
    }
    return (CFAbsoluteTimeGetCurrent() - timestamp.doubleValue) <= 10.0;
}

- (void)showForbiddenAlertForURL:(NSURL *)url {
    if (self.openingClient) {
        MAXLog(@"[WebView][Domain] alert_suppressed type=forbidden domain=%@ path=%@ reason=opening_client", url.host, url.path);
        return;
    }
    MAXLog(@"[WebView][Domain] alert_show type=forbidden domain=%@ path=%@ scheme=%@", url.host, url.path, url.scheme);
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"risk_notice", @"Risk Notice")
                                                                   message:NSLocalizedString(@"risk_notice_url_cannot_verified", @"After security inspection, the website is suspected of containing malicious content and has been blocked.")
                                                            preferredStyle:UIAlertControllerStyleAlert];
    UIAlertAction *ok = [UIAlertAction actionWithTitle:NSLocalizedString(@"Confirm", @"Confirm") style:UIAlertActionStyleDefault handler:nil];
    UIAlertAction *cancel = [UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel", @"Cancel") style:UIAlertActionStyleCancel handler:nil];
    [alert addAction:ok];
    [alert addAction:cancel];
    [self presentViewController:alert animated:YES completion:nil];
}

#pragma mark - WKNavigationDelegate

- (nullable WKWebView *)webView:(WKWebView *)webView
         createWebViewWithConfiguration:(WKWebViewConfiguration *)configuration
                     forNavigationAction:(WKNavigationAction *)navigationAction
                          windowFeatures:(WKWindowFeatures *)windowFeatures {
    if (self.openingClient) return nil;
    if ([self handleClientUniversalLink:navigationAction.request.URL]) {
        return nil;
    }
    WKFrameInfo *targetFrame = navigationAction.targetFrame;
    if (targetFrame && targetFrame.isMainFrame) {
        return nil;
    }

    NSURL *url = navigationAction.request.URL;
    NSString *urlString = url.absoluteString ?: @"";
    if ([urlString hasPrefix:@"about:blank"]) {
        return nil;
    }

    if ([self isJavaScriptScheme:url.scheme] || [self isSupportedWebScheme:url.scheme]) {
        [webView loadRequest:navigationAction.request];
        return nil;
    }
    return nil;
}

- (void)webView:(WKWebView *)webView decidePolicyForNavigationAction:(WKNavigationAction *)navigationAction decisionHandler:(void (^)(WKNavigationActionPolicy))decisionHandler {
    if (self.openingClient) {
        decisionHandler(WKNavigationActionPolicyCancel);
        return;
    }
    NSURL *url = navigationAction.request.URL;
    NSString *urlString = url.absoluteString ?: @"";
    WKFrameInfo *targetFrame = navigationAction.targetFrame;
    if (!url) {
        decisionHandler(WKNavigationActionPolicyCancel);
        return;
    }

    if ([self handleClientUniversalLink:url]) {
        decisionHandler(WKNavigationActionPolicyCancel);
        return;
    }

    if ([urlString hasPrefix:@"about:blank"]) {
        if (!targetFrame) {
            decisionHandler(WKNavigationActionPolicyCancel);
            return;
        }
        decisionHandler(WKNavigationActionPolicyAllow);
        return;
    }

    if ([urlString hasPrefix:@"about:"]) {
        if (!targetFrame) {
            decisionHandler(WKNavigationActionPolicyCancel);
            return;
        }
        decisionHandler(WKNavigationActionPolicyAllow);
        return;
    }

    if ([self isJavaScriptScheme:url.scheme]) {
        decisionHandler(WKNavigationActionPolicyAllow);
        return;
    }

    if (![self isSupportedWebScheme:url.scheme]) {
        decisionHandler(WKNavigationActionPolicyCancel);
        return;
    }

    if (!targetFrame) {
        decisionHandler(WKNavigationActionPolicyCancel);
        [webView loadRequest:navigationAction.request];
        return;
    }

    if (!targetFrame.isMainFrame) {
        decisionHandler(WKNavigationActionPolicyAllow);
        return;
    }

    if (!self.domainVerificationEnabled) {
        decisionHandler(WKNavigationActionPolicyAllow);
        return;
    }

    if (self.shouldAllowNextNavigation && [urlString isEqualToString:self.pendingAllowedURLString]) {
        self.shouldAllowNextNavigation = NO;
        self.pendingAllowedURLString = nil;
        decisionHandler(WKNavigationActionPolicyAllow);
        return;
    }

    NSString *domain = url.host.lowercaseString;
    NSString *cachedAction = domain.length ? self.domainStatusCache[domain] : nil;
    if ([cachedAction isEqualToString:@"safe"]) {
        decisionHandler(WKNavigationActionPolicyAllow);
        return;
    }
    if (cachedAction.length) {
        decisionHandler(WKNavigationActionPolicyCancel);
        [self handleDomainAction:cachedAction forURL:url domain:domain];
        return;
    }

    decisionHandler(WKNavigationActionPolicyCancel);
    [self verifyAndLoadURLString:urlString];
}

- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation {
    if (webView.title.length) {
        self.title = webView.title;
    }
    [self notifyURLDidChange:webView.URL.absoluteString];
}

- (void)webView:(WKWebView *)webView didCommitNavigation:(WKNavigation *)navigation {
    [self notifyURLDidChange:webView.URL.absoluteString];
}

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    if (object == self.webView && [keyPath isEqualToString:@"title"]) {
        NSString *title = change[NSKeyValueChangeNewKey];
        if ([title isKindOfClass:[NSString class]] && title.length) {
            self.title = title;
        }
        return;
    }
    [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
}

- (void)dealloc {
    @try {
        [self.webView removeObserver:self forKeyPath:@"title"];
    } @catch (__unused NSException *exception) {
    }
}

@end
