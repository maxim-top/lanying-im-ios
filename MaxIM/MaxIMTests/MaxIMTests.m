//
//  MaxIMTests.m
//  MaxIMTests
//
//  Created by hyt on 2018/11/8.
//  Copyright © 2018年 hyt. All rights reserved.
//

#if __has_include(<XCTest/XCTest.h>)
#import <XCTest/XCTest.h>
#else
#warning XCTest is unavailable for this target/build context. MaxIMTests will be skipped.
#endif

#import "IMAcount.h"
#import "IMAcountInfoStorage.h"
#import "ApiResult.h"

#if __has_include(<XCTest/XCTest.h>)

@interface MaxIMTests : XCTestCase

@end

@implementation MaxIMTests

- (void)setUp {
    [super setUp];
    // Put setup code here. This method is called before the invocation of each test method in the class.
}

- (void)tearDown {
    // Put teardown code here. This method is called after the invocation of each test method in the class.
    [super tearDown];
}

- (void)testExample {
    // This is an example of a functional test case.
    // Use XCTAssert and related functions to verify your tests produce the correct results.
}

- (void)testPerformanceExample {
    // This is an example of a performance test case.
    [self measureBlock:^{
        // Put the code you want to measure the time of here.
    }];
}

- (void)testIMAcountPasswordPreservedWhenSavingWithoutPassword {
    [IMAcountInfoStorage clearObject];

    IMAcount *first = [[IMAcount alloc] init];
    first.userName = @"u1";
    first.password = @"p1";
    first.isLogin = YES;
    [IMAcountInfoStorage saveObject:first];

    IMAcount *second = [[IMAcount alloc] init];
    second.userName = @"u1";
    second.isLogin = YES;
    [IMAcountInfoStorage saveObject:second];

    IMAcount *loaded = [IMAcountInfoStorage loadObject];
    XCTAssertEqualObjects(loaded.password, @"p1");
}

- (void)testApiResultLocalizedErrorMessageUsesLocalizedAppErrorCode {
    ApiResult *result = [[ApiResult alloc] initWithDictionary:@{
        @"code": @11027,
        @"message": @"raw backend message"
    }];

    XCTAssertEqualObjects([result localizedErrorMessage], @"Service is not enabled.");
}

- (void)testApiResultLocalizedErrorMessageFallsBackToBackendMessage {
    ApiResult *result = [[ApiResult alloc] initWithDictionary:@{
        @"code": @99999,
        @"message": @"backend fallback"
    }];

    XCTAssertEqualObjects([result localizedErrorMessage], @"backend fallback");
}

- (void)testApiResultLocalizedErrorMessageFallsBackToUnknownError {
    ApiResult *result = [[ApiResult alloc] initWithDictionary:@{
        @"code": @99999
    }];

    XCTAssertEqualObjects([result localizedErrorMessage], NSLocalizedString(@"unknown_error", @"Unknown Error"));
}

@end
#endif
