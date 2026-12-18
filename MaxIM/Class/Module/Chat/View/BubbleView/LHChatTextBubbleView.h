//
//  LHChatTextBubbleView.h
//  LHChatUI
//
//  Created by hyt on 2016/12/26.
//  Copyright © 2016年 hyt. All rights reserved.
//

#import "LHChatBaseBubbleView.h"

@interface

LHChatTextBubbleView : LHChatBaseBubbleView

+ (UIFont *)textLabelFont;
+ (NSLineBreakMode)textLabelLineBreakModel;
+ (BOOL)systemMessageExtensionNeedsVerification:(NSString *)extension;

@end
