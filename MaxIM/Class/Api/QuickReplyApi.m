#import "QuickReplyApi.h"
#import "AFHTTPSessionManager.h"
#import "IMAcountInfoStorage.h"
#import "IMAcount.h"
#import "AppIDManager.h"

static NSString * const kQuickReplyBaseURL = @"https://api.maximtop.com/";
static NSString * const kQuickReplyPath    = @"app/quick_replies";

@interface QuickReplyApi ()
@property (nonatomic, strong) AFHTTPSessionManager *sessionManager;
@end

@implementation QuickReplyApi

- (instancetype)init {
    self = [super init];
    if (self) {
        _sessionManager = [[AFHTTPSessionManager alloc] initWithBaseURL:[NSURL URLWithString:kQuickReplyBaseURL]];
        _sessionManager.requestSerializer  = [AFJSONRequestSerializer serializer];
        _sessionManager.responseSerializer = [AFJSONResponseSerializer serializer];
        _sessionManager.responseSerializer.acceptableContentTypes =
            [NSSet setWithObjects:@"application/json", @"text/json", @"text/javascript", @"text/plain", nil];
        [self p_setAuthHeaders];
    }
    return self;
}

- (void)p_setAuthHeaders {
    IMAcount *account = [IMAcountInfoStorage loadObject];
    if (account.token.length > 0) {
        [_sessionManager.requestSerializer setValue:account.token forHTTPHeaderField:@"access-token"];
    }
    NSString *appId = [AppIDManager sharedManager].appid.appId;
    if (appId.length > 0) {
        [_sessionManager.requestSerializer setValue:appId forHTTPHeaderField:@"app_id"];
    }
}

// ---------------------------------------------------------------------------
#pragma mark - Public

- (void)fetchQuickReplyListWithCompletion:(void(^)(BOOL, NSArray<MAXQuickReplyItem *> *, NSError *))completion {
    NSString *url = [kQuickReplyBaseURL stringByAppendingString:kQuickReplyPath];
    [_sessionManager GET:url parameters:nil headers:nil progress:nil
                 success:^(NSURLSessionDataTask *task, id responseObject) {
        NSArray<MAXQuickReplyItem *> *items = [self p_parseListResponse:responseObject];
        if (completion) completion(YES, items, nil);
    } failure:^(NSURLSessionDataTask *task, NSError *error) {
        if (completion) completion(NO, nil, error);
    }];
}

- (void)createQuickReplyWithGroup:(NSString *)group
                             text:(NSString *)text
                       completion:(void(^)(BOOL, MAXQuickReplyItem *, NSError *))completion {
    NSString *url = [kQuickReplyBaseURL stringByAppendingString:kQuickReplyPath];
    NSDictionary *params = @{@"group": group ?: @"", @"text": text ?: @""};
    [_sessionManager POST:url parameters:params headers:nil progress:nil
                  success:^(NSURLSessionDataTask *task, id responseObject) {
        MAXQuickReplyItem *item = [self p_parseSingleItemResponse:responseObject];
        if (completion) completion(item != nil, item, nil);
    } failure:^(NSURLSessionDataTask *task, NSError *error) {
        if (completion) completion(NO, nil, error);
    }];
}

- (void)updateQuickReplyId:(NSNumber *)itemId
                     group:(NSString *)group
                      text:(NSString *)text
                completion:(void(^)(BOOL, NSError *))completion {
    NSString *url = [NSString stringWithFormat:@"%@%@/%@", kQuickReplyBaseURL, kQuickReplyPath, itemId];
    NSDictionary *params = @{@"group": group ?: @"", @"text": text ?: @""};
    [_sessionManager PUT:url parameters:params headers:nil success:^(NSURLSessionDataTask *task, id responseObject) {
        BOOL ok = [self p_isResponseOK:responseObject];
        if (completion) completion(ok, ok ? nil : [self p_errorFromResponse:responseObject]);
    } failure:^(NSURLSessionDataTask *task, NSError *error) {
        if (completion) completion(NO, error);
    }];
}

- (void)deleteQuickReplyId:(NSNumber *)itemId
                completion:(void(^)(BOOL, NSError *))completion {
    NSString *url = [NSString stringWithFormat:@"%@%@/%@", kQuickReplyBaseURL, kQuickReplyPath, itemId];
    [_sessionManager DELETE:url parameters:nil headers:nil success:^(NSURLSessionDataTask *task, id responseObject) {
        NSHTTPURLResponse *httpResponse = (NSHTTPURLResponse *)task.response;
        BOOL httpOK = httpResponse.statusCode >= 200 && httpResponse.statusCode < 300;
        BOOL hasResponseBody = [responseObject isKindOfClass:[NSDictionary class]];
        BOOL ok = httpOK && (!hasResponseBody || [self p_isResponseOK:responseObject]);
        if (completion) completion(ok, ok ? nil : [self p_errorFromResponse:responseObject]);
    } failure:^(NSURLSessionDataTask *task, NSError *error) {
        if (completion) completion(NO, error);
    }];
}

// ---------------------------------------------------------------------------
#pragma mark - Private helpers

- (BOOL)p_isResponseOK:(id)responseObject {
    if (![responseObject isKindOfClass:[NSDictionary class]]) return NO;
    id code = responseObject[@"code"];
    return [code isEqual:@0] || [code isEqual:@"0"] || [code isEqual:@200] || [code isEqual:@"200"];
}

- (NSError *)p_errorFromResponse:(id)responseObject {
    NSString *msg = @"Unknown error";
    if ([responseObject isKindOfClass:[NSDictionary class]]) {
        msg = responseObject[@"message"] ?: msg;
    }
    return [NSError errorWithDomain:@"QuickReplyApi" code:-1
                           userInfo:@{NSLocalizedDescriptionKey: msg}];
}

- (NSArray<MAXQuickReplyItem *> *)p_parseListResponse:(id)responseObject {
    if (![responseObject isKindOfClass:[NSDictionary class]]) return @[];
    NSDictionary *data = responseObject[@"data"];
    if (![data isKindOfClass:[NSDictionary class]]) return @[];
    NSArray *list = data[@"list"];
    if (![list isKindOfClass:[NSArray class]]) return @[];

    NSMutableArray<MAXQuickReplyItem *> *items = [NSMutableArray array];
    for (NSDictionary *dict in list) {
        MAXQuickReplyItem *item = [self p_itemFromDict:dict];
        if (item) [items addObject:item];
    }
    return [items copy];
}

- (nullable MAXQuickReplyItem *)p_parseSingleItemResponse:(id)responseObject {
    if (![responseObject isKindOfClass:[NSDictionary class]]) return nil;
    NSDictionary *data = responseObject[@"data"];
    if (![data isKindOfClass:[NSDictionary class]]) return nil;
    return [self p_itemFromDict:data];
}

- (nullable MAXQuickReplyItem *)p_itemFromDict:(NSDictionary *)dict {
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    NSString *text = dict[@"text"];
    if (text.length == 0) return nil;
    MAXQuickReplyItem *item = [MAXQuickReplyItem itemWithTitle:text content:text];
    item.group = dict[@"group"] ?: @"";
    id itemId = dict[@"id"];
    if ([itemId isKindOfClass:[NSNumber class]]) {
        item.serverId = itemId;
    } else if ([itemId isKindOfClass:[NSString class]]) {
        item.serverId = @([itemId integerValue]);
    }
    return item;
}

@end
