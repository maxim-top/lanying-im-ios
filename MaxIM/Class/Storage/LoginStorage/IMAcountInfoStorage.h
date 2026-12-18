//
//  IMAcountInfoStorage.h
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
//

#import <Foundation/Foundation.h>
#import "BaseStorage.h"

@class IMAcount;

@interface IMAcountInfoStorage : BaseStorage

+ (BOOL)isHaveLocalData;
+ (void)recordSuccessfulLoginForUserName:(NSString *)userName appID:(NSString *)appID;
+ (NSTimeInterval)historyRefreshGenerationForAccount:(IMAcount *)account conversationID:(long long)conversationID type:(NSInteger)type;
+ (void)completeHistoryRefreshForAccount:(IMAcount *)account conversationID:(long long)conversationID type:(NSInteger)type generation:(NSTimeInterval)generation;
+ (void)debugLogSaveRequest:(IMAcount *)account source:(NSString *)source;

@end
