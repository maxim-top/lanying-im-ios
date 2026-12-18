//
//  ApiResult.m
//  MaxIMDemo
//
//  Created by hanyutong on 16/8/9.
//  ----------------------------------------------------------------------
//
//                    Copyright (C) 2018-2019   MaxIM.Top
//
// You may obtain a copy of the licence at http://www.maxim.top/LICENCE-MAXIM.md
//
//  ----------------------------------------------------------------------
//

#import "ApiResult.h"

@interface ApiResult ()

@property (nonatomic, strong) NSDictionary *dict;

@end

@implementation ApiResult


- (instancetype)initWithDictionary:(NSDictionary*)dic {
    if (self = [super init]) {
        [self setValuesForKeysWithDictionary:dic];
        self.responseObject = dic;
        self.resultData = dic[@"data"];
        self.code = [self p_normalizedString:dic[@"code"]];
        self.errmsg = [self p_normalizedString:dic[@"message"]];
        
    }
    return self;
}

- (BOOL)isOK {
    return [self.code isEqualToString:@"200"];
}

- (BOOL)isSuccess {
    return YES;
}

- (NSString *)localizedErrorMessage {
    NSString *code = [self p_normalizedString:self.code];
    if (code.length > 0) {
        NSString *key = [NSString stringWithFormat:@"app_error_code_%@", code];
        NSString *localized = NSLocalizedString(key, nil);
        if (localized.length > 0 && ![localized isEqualToString:key]) {
            return localized;
        }
    }

    NSString *message = [self p_normalizedString:self.errmsg];
    if (message.length > 0) {
        return message;
    }

    return NSLocalizedString(@"unknown_error", @"未知错误");
}

- (void)setValue:(id)value forUndefinedKey:(NSString *)key {
    
}

- (void)encodeWithCoder:(NSCoder *)aCoder {
    [aCoder encodeObject:self.code forKey:@"code"];
    [aCoder encodeObject:self.errmsg forKey:@"errmsg"];
}

- (nullable instancetype)initWithCoder:(NSCoder *)aDecoder {
    ApiResult* r = [[ApiResult alloc] init];
    r.code = [aDecoder decodeObjectForKey:@"code"];
    r.errmsg = [aDecoder decodeObjectForKey:@"errmsg"];
    return r;
}

- (NSString *)p_normalizedString:(id)value {
    if (!value || value == [NSNull null]) {
        return @"";
    }

    NSString *string = [NSString stringWithFormat:@"%@", value];
    if ([string isEqualToString:@"(null)"] || [string isEqualToString:@"<null>"]) {
        return @"";
    }
    return string;
}

@end
