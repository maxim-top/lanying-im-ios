//  ************************************************************************
//
//  IMAcountInfoStorage.m
//  MaxIMDemo
//
//  Created by hanyutong on 16/11/21.
//  ----------------------------------------------------------------------
//
//                    Copyright (C) 2018-2019   MaxIM.Top
//
// You may obtain a copy of the licence at http://www.maxim.top/LICENCE-MAXIM.md
//
//  ----------------------------------------------------------------------

#import "IMAcountInfoStorage.h"
#import "IMAcount.h"
#import "HostConfigManager.h"

static NSString *IMAcountSafeString(NSString *value) {
    return value ?: @"<nil>";
}

@implementation IMAcountInfoStorage

// Keep login history separate from the current account archive so account switches
// and logout do not discard another account's pending conversation refreshes.
+ (NSString *)loginHistoryKeyForUserName:(NSString *)userName appID:(NSString *)appID {
    if (userName.length == 0 || appID.length == 0) return nil;
    NSData *data = [NSJSONSerialization dataWithJSONObject:@[appID, userName] options:0 error:nil];
    return [@"MAXLoginHistory." stringByAppendingString:[[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding]];
}

+ (void)recordSuccessfulLoginForUserName:(NSString *)userName appID:(NSString *)appID {
    NSString *key = [self loginHistoryKeyForUserName:userName appID:appID];
    if (!key) return;
    @synchronized (self) {
        NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
        NSMutableDictionary *record = [[defaults dictionaryForKey:key] mutableCopy] ?: [NSMutableDictionary dictionary];
        NSTimeInterval now = NSDate.date.timeIntervalSince1970;
        NSTimeInterval lastLogin = [record[@"lastLogin"] doubleValue];
        if (lastLogin <= 0 || now - lastLogin > 7 * 24 * 60 * 60) {
            record[@"refreshGeneration"] = @(now);
            [record removeObjectForKey:@"conversations"];
        }
        record[@"lastLogin"] = @(now);
        [defaults setObject:record forKey:key];
    }
}

+ (NSTimeInterval)historyRefreshGenerationForAccount:(IMAcount *)account conversationID:(long long)conversationID type:(NSInteger)type {
    NSString *key = [self loginHistoryKeyForUserName:account.userName appID:account.appid];
    if (!key) return 0;
    @synchronized (self) {
        NSDictionary *record = [NSUserDefaults.standardUserDefaults dictionaryForKey:key];
        NSString *conversationKey = [NSString stringWithFormat:@"%ld:%lld", (long)type, conversationID];
        NSTimeInterval generation = [record[@"refreshGeneration"] doubleValue];
        return [record[@"conversations"][conversationKey] doubleValue] < generation ? generation : 0;
    }
}

+ (void)completeHistoryRefreshForAccount:(IMAcount *)account conversationID:(long long)conversationID type:(NSInteger)type generation:(NSTimeInterval)generation {
    NSString *key = [self loginHistoryKeyForUserName:account.userName appID:account.appid];
    if (!key || generation <= 0) return;
    @synchronized (self) {
        NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
        NSMutableDictionary *record = [[defaults dictionaryForKey:key] mutableCopy];
        if ([record[@"refreshGeneration"] doubleValue] != generation) return;
        NSMutableDictionary *conversations = [record[@"conversations"] mutableCopy] ?: [NSMutableDictionary dictionary];
        conversations[[NSString stringWithFormat:@"%ld:%lld", (long)type, conversationID]] = @(generation);
        record[@"conversations"] = conversations;
        [defaults setObject:record forKey:key];
    }
}

+ (NSString *)modelPath {
    return @"IMAcountInfoStorage";
}

+ (BOOL)isHaveLocalData {
    IMAcount *a = [self loadObject];
    return a.isLogin;
}

+ (void)debugLogSaveRequest:(IMAcount *)account source:(NSString *)source {
    if (!account) {
        MAXLog(@"[IMAcountSaveRequest][%@] account=nil", source ?: @"<unknown>");
        return;
    }
    MAXLog(@"[IMAcountSaveRequest][%@] userName=%@ usedId=%@ password=%@ token=%@ appid=%@ isLogin=%d",
           source ?: @"<unknown>",
           IMAcountSafeString(account.userName),
           IMAcountSafeString(account.usedId),
           IMAcountSafeString(account.password),
           IMAcountSafeString(account.token),
           IMAcountSafeString(account.appid),
           account.isLogin);
}

+ (void)saveObject:(nonnull id)object {
    
    if (object == nil) {
        return;
    }
    
    if ([object isKindOfClass:[IMAcount class]]) {
        
        IMAcount *account = (IMAcount *)object;
        IMAcount *localAccount = [self loadObject];

        NSString *oldUserName = IMAcountSafeString(localAccount.userName);
        NSString *oldUsedId = IMAcountSafeString(localAccount.usedId);
        NSString *oldPassword = IMAcountSafeString(localAccount.password);
        NSString *oldToken = IMAcountSafeString(localAccount.token);
        NSString *oldAppid = IMAcountSafeString(localAccount.appid);
        NSString *oldIMServer = IMAcountSafeString(localAccount.IMServer);
        NSString *oldIMPort = IMAcountSafeString(localAccount.IMPort);
        NSString *oldRestServer = IMAcountSafeString(localAccount.restServer);
        BOOL oldIsLogin = localAccount.isLogin;

        NSString *incomingUserName = IMAcountSafeString(account.userName);
        NSString *incomingUsedId = IMAcountSafeString(account.usedId);
        NSString *incomingPassword = IMAcountSafeString(account.password);
        NSString *incomingToken = IMAcountSafeString(account.token);
        NSString *incomingAppid = IMAcountSafeString(account.appid);
        BOOL incomingIsLogin = account.isLogin;

        if (localAccount) {
            if (account.password.length == 0) {
                account.password = localAccount.password;
            }
            if (account.userName.length == 0) {
                account.userName = localAccount.userName;
            }
            if (account.usedId.length == 0) {
                account.usedId = localAccount.usedId;
            }
            if (account.token.length == 0) {
                account.token = localAccount.token;
            }
            if (account.appid.length == 0) {
                account.appid = localAccount.appid;
            }
        }
        account.IMServer = [HostConfigManager sharedManager].IMServer;
        account.IMPort = [HostConfigManager sharedManager].IMPort;
        account.restServer = [HostConfigManager sharedManager].restServer;

        NSMutableArray<NSString *> *changed = [NSMutableArray array];
        if (oldIsLogin != account.isLogin) {
            [changed addObject:@"isLogin"];
        }
        if (![oldUserName isEqualToString:IMAcountSafeString(account.userName)]) {
            [changed addObject:@"userName"];
        }
        if (![oldUsedId isEqualToString:IMAcountSafeString(account.usedId)]) {
            [changed addObject:@"usedId"];
        }
        if (![oldPassword isEqualToString:IMAcountSafeString(account.password)]) {
            [changed addObject:@"password"];
        }
        if (![oldToken isEqualToString:IMAcountSafeString(account.token)]) {
            [changed addObject:@"token"];
        }
        if (![oldAppid isEqualToString:IMAcountSafeString(account.appid)]) {
            [changed addObject:@"appid"];
        }
        if (![oldIMServer isEqualToString:IMAcountSafeString(account.IMServer)]) {
            [changed addObject:@"IMServer"];
        }
        if (![oldIMPort isEqualToString:IMAcountSafeString(account.IMPort)]) {
            [changed addObject:@"IMPort"];
        }
        if (![oldRestServer isEqualToString:IMAcountSafeString(account.restServer)]) {
            [changed addObject:@"restServer"];
        }

        MAXLog(@"[IMAcountSaveObject] incoming={isLogin:%d,userName:%@,usedId:%@,password:%@,token:%@,appid:%@} localBefore={isLogin:%d,userName:%@,usedId:%@,password:%@,token:%@,appid:%@,IMServer:%@,IMPort:%@,restServer:%@} final={isLogin:%d,userName:%@,usedId:%@,password:%@,token:%@,appid:%@,IMServer:%@,IMPort:%@,restServer:%@} changed=%@",
               incomingIsLogin,
               incomingUserName,
               incomingUsedId,
               incomingPassword,
               incomingToken,
               incomingAppid,
               oldIsLogin,
               oldUserName,
               oldUsedId,
               oldPassword,
               oldToken,
               oldAppid,
               oldIMServer,
               oldIMPort,
               oldRestServer,
               account.isLogin,
               IMAcountSafeString(account.userName),
               IMAcountSafeString(account.usedId),
               IMAcountSafeString(account.password),
               IMAcountSafeString(account.token),
               IMAcountSafeString(account.appid),
               IMAcountSafeString(account.IMServer),
               IMAcountSafeString(account.IMPort),
               IMAcountSafeString(account.restServer),
               changed.count > 0 ? [changed componentsJoinedByString:@","] : @"<none>");
    }
    
    [super saveObject:object];
}

@end
