//
//  MaxIMUITests.m
//  MaxIMUITests
//
//  Created by hyt on 2018/11/8.
//  Copyright © 2018年 hyt. All rights reserved.
//

#if __has_include(<XCTest/XCTest.h>)
#import <XCTest/XCTest.h>
#else
#warning XCTest is unavailable for this target/build context. MaxIMUITests will be skipped.
#endif

#if __has_include(<XCTest/XCTest.h>)
@interface MaxIMUITests : XCTestCase

@property (nonatomic, strong) XCUIApplication *app;

@end

@implementation MaxIMUITests

- (void)setUp {
    [super setUp];
    
    // Put setup code here. This method is called before the invocation of each test method in the class.
    
    // In UI tests it is usually best to stop immediately when a failure occurs.
    self.continueAfterFailure = NO;
    // UI tests must launch the application that they test. Doing this in setup will make sure it happens for each test method.
    self.app = [[XCUIApplication alloc] init];
    self.app.launchEnvironment = @{
        @"UITEST_ACCOUNT_USERNAME": @"uitest_user",
        @"UITEST_ACCOUNT_USER_ID": @"10086",
        @"UITEST_ACCOUNT_PASSWORD": @"Test@123456"
    };
    [self.app launch];
    
    // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
}

- (void)tearDown {
    // Put teardown code here. This method is called after the invocation of each test method in the class.
    [super tearDown];
}

- (void)testExample {
    // Use recording to get started writing UI tests.
    // Use XCTAssert and related functions to verify your tests produce the correct results.
}

- (void)testPasswordClearedAfterEditingUsernameFromStoredAccount {
    [self ensureLoginPageVisible];

    XCUIElement *usernameField = self.app.textFields[@"login_username_input"];
    XCUIElement *passwordField = self.app.secureTextFields[@"login_password_input"];
    XCUIElement *dropdownButton = self.app.buttons[@"login_account_dropdown_button"];

    if (![usernameField waitForExistenceWithTimeout:3.0] ||
        ![passwordField waitForExistenceWithTimeout:3.0] ||
        ![dropdownButton waitForExistenceWithTimeout:3.0]) {
        XCTSkip(@"Login UI not visible after pre-steps.");
    }

    [dropdownButton tap];

    XCUIElement *accountCell = self.app.tables[@"login_account_list_table"].cells[@"login_account_cell_0"];
    XCTAssertTrue([accountCell waitForExistenceWithTimeout:3.0]);
    [accountCell tap];

    NSString *selectedPasswordValue = [NSString stringWithFormat:@"%@", passwordField.value ?: @""];
    XCTAssertTrue(selectedPasswordValue.length > 0);

    [usernameField tap];
    [usernameField typeText:@"x"];

    NSPredicate *clearedPredicate = [NSPredicate predicateWithBlock:^BOOL(id evaluatedObject, NSDictionary<NSString *,id> * _Nullable bindings) {
        XCUIElement *field = (XCUIElement *)evaluatedObject;
        NSString *value = [NSString stringWithFormat:@"%@", field.value ?: @""];
        return ![value isEqualToString:selectedPasswordValue];
    }];
    [self expectationForPredicate:clearedPredicate evaluatedWithObject:passwordField handler:nil];
    [self waitForExpectationsWithTimeout:3.0 handler:nil];
}

- (void)testTripleTapBelowCaptchaRegisterRowOpensLogPage {
    [self ensureLoginPageVisible];

    XCUIElement *trigger = self.app.buttons[@"login_log_triple_tap_trigger"];
    if (![trigger waitForExistenceWithTimeout:3.0]) {
        XCTFail(@"Triple-tap trigger area not found on password login page.");
        return;
    }

    [trigger tap];
    [trigger tap];
    [trigger tap];

    XCUIElement *logTextView = self.app.textViews[@"log_text_view"];
    XCTAssertTrue([logTextView waitForExistenceWithTimeout:5.0]);
}

- (void)ensureLoginPageVisible {
    [self dismissPrivacyIfNeeded];

    XCUIElement *usernameField = self.app.textFields[@"login_username_input"];
    if ([usernameField waitForExistenceWithTimeout:2.0]) {
        [self switchToPasswordLoginIfNeeded];
        return;
    }

    XCUIElement *settingsTab = self.app.tabBars.buttons[@"设置"];
    if (!settingsTab.exists) {
        settingsTab = self.app.tabBars.buttons[@"Set"];
    }
    if (settingsTab.exists) {
        [settingsTab tap];
        XCUIElement *quitButton = self.app.buttons[@"退出"];
        if (!quitButton.exists) {
            quitButton = self.app.buttons[@"Quit"];
        }
        if ([quitButton waitForExistenceWithTimeout:2.0]) {
            [quitButton tap];
        }
    }

    if ([usernameField waitForExistenceWithTimeout:3.0]) {
        [self switchToPasswordLoginIfNeeded];
        return;
    }

    XCUIElement *appIdField = [self.app.textFields elementBoundByIndex:0];
    XCUIElement *goButton = self.app.buttons[@"继续"];
    if (!goButton.exists) {
        goButton = self.app.buttons[@"Continue"];
    }
    if ([appIdField waitForExistenceWithTimeout:2.0] && [goButton waitForExistenceWithTimeout:2.0]) {
        [appIdField tap];
        [appIdField typeText:@"welovemaxim"];
        [goButton tap];
    }

    [usernameField waitForExistenceWithTimeout:4.0];
    [self switchToPasswordLoginIfNeeded];
}

- (void)dismissPrivacyIfNeeded {
    XCUIElement *agreeButton = self.app.buttons[@"同意"];
    if (!agreeButton.exists) {
        agreeButton = self.app.buttons[@"Agree"];
    }
    if ([agreeButton waitForExistenceWithTimeout:1.5]) {
        [agreeButton tap];
    }
}

- (void)switchToPasswordLoginIfNeeded {
    XCUIElement *dropdownButton = self.app.buttons[@"login_account_dropdown_button"];
    if ([dropdownButton waitForExistenceWithTimeout:1.0]) {
        return;
    }
    XCUIElement *passwordLoginButton = self.app.buttons[@"密码登录"];
    if (!passwordLoginButton.exists) {
        passwordLoginButton = self.app.buttons[@"Login with password"];
    }
    if (!passwordLoginButton.exists) {
        passwordLoginButton = self.app.buttons[@"Password Login"];
    }
    if ([passwordLoginButton waitForExistenceWithTimeout:1.5]) {
        [passwordLoginButton tap];
        [dropdownButton waitForExistenceWithTimeout:2.0];
    }
}

@end
#endif
