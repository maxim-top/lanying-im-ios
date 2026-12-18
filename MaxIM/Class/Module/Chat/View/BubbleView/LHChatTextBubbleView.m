//
//  LHChatTextBubbleView.m
//  LHChatUI
//
//  Created by hyt on 2016/12/26.
//  Copyright © 2016年 hyt. All rights reserved.
//

#import "LHChatTextBubbleView.h"
#import "YYTextView.h"
#import "YYImage.h"
#import "YYAnimatedImageView.h"
#import "NSAttributedString+YYText.h"
#import "FaceDefine.h"
#import "TextLayoutCache.h"
#import "TextRenderStorage.h"
#import "NSString+Extention.h"
#import "MAXCardView.h"

//　textLaebl 最大宽度
CGFloat const LABEL_FONT_SIZE = 15.0f;
static CGSize kTextBoundingSize;

@interface LHChatTextBubbleView () <UIGestureRecognizerDelegate> {
    NSDataDetector *_detector;
    NSArray *_urlMatches;
}

@property (nonatomic, strong) YYTextView *textLabel;
@property (nonatomic, strong) MAXCardView *cardView;

+ (NSArray<NSDictionary *> *)renderContentsForCardItems:(NSArray<BMXCardItem *> *)items isSender:(BOOL)isSender;

@end

@implementation LHChatTextBubbleView

- (instancetype)initWithFrame:(CGRect)frame {
    if (self = [super initWithFrame:frame]) {
        _textLabel = [[YYTextView alloc] initWithFrame:CGRectZero];
        _textLabel.userInteractionEnabled = YES;
        _textLabel.font = [UIFont systemFontOfSize:LABEL_FONT_SIZE];
        _textLabel.multipleTouchEnabled = NO;
        _textLabel.tag = 1000;
        _textLabel.textVerticalAlignment = YYTextVerticalAlignmentTop;
        _textLabel.scrollEnabled = NO;
        _textLabel.textContainerInset = UIEdgeInsetsZero;
        [self addSubview:_textLabel];

        _cardView = [[MAXCardView alloc] initWithFrame:CGRectZero];
        _cardView.hidden = YES;
        _cardView.userInteractionEnabled = YES;
        [_cardView addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(cardItemTapped:)]];
        [self addSubview:_cardView];

        for (UIGestureRecognizer *recognizer in self.gestureRecognizers) {
            if ([recognizer isKindOfClass:[UILongPressGestureRecognizer class]]) {
                recognizer.delegate = self;
            }
        }
        
        _detector = [NSDataDetector dataDetectorWithTypes:NSTextCheckingTypeLink error:nil];
    }
    return self;
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gestureRecognizer {
    if (![gestureRecognizer isKindOfClass:[UILongPressGestureRecognizer class]] ||
        !self.messageModel.isCard) {
        return YES;
    }
    CGPoint point = [gestureRecognizer locationInView:self.cardView];
    NSInteger itemIndex = [self.cardView itemIndexAtPoint:point];
    if (itemIndex < 0 || (NSUInteger)itemIndex >= self.messageModel.cardContents.count) {
        return YES;
    }
    BMXCardItem *item = self.messageModel.cardContents[itemIndex];
    return item.type != BMXCardItemTypeText;
}

-(void)layoutSubviews {
    [super layoutSubviews];
    if (self.messageModel.isCard) {
        self.cardView.frame = self.bounds;
        return;
    }
    
    CGRect frame = self.bounds;
    frame.size.width -= BUBBLE_ARROW_WIDTH;
    frame = CGRectInset(frame, BUBBLE_VIEW_PADDING, BUBBLE_VIEW_PADDING);
    if (self.messageModel.messageObjc.type == BMXMessage_MessageType_System) {
        frame.origin.x = BUBBLE_VIEW_PADDING * 2;
        frame.size.width = self.frame.size.width - BUBBLE_VIEW_PADDING * 2 - HEAD_PADDING * 2;
    }else{
        if (self.messageModel.isSender) {
            frame.origin.x = BUBBLE_VIEW_PADDING;
        }else{
            frame.origin.x = BUBBLE_VIEW_PADDING + BUBBLE_ARROW_WIDTH;
        }
    }
    
    frame.origin.y = BUBBLE_VIEW_PADDING;
    [self.textLabel setFrame:frame];
}


#pragma mark - setter

+ (CGSize)getSizeWithKey:(LHMessageModel *)object{
    NSString *key = object.content;
    YYTextLayout *textLayout = [[TextLayoutCache sharedInstance] layoutForKey: object];
    return textLayout.textBoundingSize;
}

- (void)handleTap:(UITapGestureRecognizer *)gestureRecognizer {
    YYTextView *label = (YYTextView *)gestureRecognizer.view;
    NSAttributedString *attributedText = label.attributedText;
    if (!label || !attributedText) {
        return;
    }

    // 检查点击的位置是否在某个链接范围内
    CGPoint location = [gestureRecognizer locationInView:label];
    NSInteger characterIndex = [self characterIndexAt:location attributedText:attributedText];
    if (characterIndex < 0 || characterIndex >= attributedText.length) {
        return;
    }
    NSDictionary *attributes = [attributedText attributesAtIndex:characterIndex effectiveRange:nil];
    NSURL *url = attributes[NSLinkAttributeName];
    if (url) {
        NSString *urlString = url.absoluteString;
        [self routerEventWithName:kRouterEventTextURLTapEventName
                         userInfo:@{@"url" : urlString}];
    } else if (self.messageModel.messageObjc.type == BMXMessage_MessageType_System &&
               [LHChatTextBubbleView systemMessageExtensionNeedsVerification:self.messageModel.messageObjc.extension]) {
        [self routerEventWithName:kRouterEventSystemMessageVerificationTapEventName
                         userInfo:@{kMessageKey : self.messageModel}];
    }
}

- (void)setMessageModel:(LHMessageModel *)messageModel {
    [super setMessageModel:messageModel];
    self.textLabel.hidden = messageModel.isCard;
    self.cardView.hidden = !messageModel.isCard;
    if (messageModel.isCard) {
        [self.cardView configureWithContents:[LHChatTextBubbleView renderContentsForCardItems:messageModel.cardContents isSender:messageModel.isSender]
                                      cardId:messageModel.cardId ?: messageModel.id ?: @""];
        return;
    }
    NSMutableAttributedString *attributedString = [[TextLayoutCache sharedInstance] attributedStringForKey: self.messageModel.content];
    NSString *renderType  = [TextRenderStorage loadObject];
    BOOL isSystem = self.messageModel.messageObjc.type == BMXMessage_MessageType_System;
    if (!renderType || [renderType isEqualToString:@"1"] && !isSystem) {
        NSMutableAttributedString *mutable = [attributedString mutableCopy];
        NSString *plainText = mutable.string ?: @"";
        NSArray *matches = [_detector matchesInString:plainText options:0 range:NSMakeRange(0, plainText.length)];
        for (NSTextCheckingResult *match in matches) {
            if (match.resultType != NSTextCheckingTypeLink) {
                continue;
            }
            if ([mutable attribute:NSLinkAttributeName atIndex:match.range.location effectiveRange:nil]) {
                continue;
            }
            [mutable addAttribute:NSLinkAttributeName value:match.URL range:match.range];
        }
        self.textLabel.attributedText = mutable;
        MAXLog(@"=ttt=t1:%ld id:%lld %@",self.messageModel.messageObjc.type,self.messageModel.messageObjc.msgId, self.messageModel.content);
    }
    YYTextLayout *textLayout = [[TextLayoutCache sharedInstance] layoutForKey: self.messageModel];
    UITapGestureRecognizer *tapGesture = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTap:)];
    if ([renderType isEqualToString:@"0"] || isSystem) {
        NSString *content = self.messageModel.content;
        NSArray *matches = [_detector matchesInString:content options:0 range:NSMakeRange(0, content.length)];

        NSMutableParagraphStyle *paragraphStyle = [[NSMutableParagraphStyle alloc] init];
        [paragraphStyle setLineSpacing:4];//调整行间距
        [paragraphStyle setParagraphSpacing:4];//调整行间距
        
        NSMutableAttributedString *text = [[NSMutableAttributedString alloc] init];
        NSDictionary *attri = [NSDictionary dictionaryWithObjects:@[[UIFont systemFontOfSize:15],self.messageModel.isSender ? [UIColor blackColor] : [UIColor lh_colorWithHex:0x47474a],paragraphStyle] forKeys:@[NSFontAttributeName,NSForegroundColorAttributeName,NSParagraphStyleAttributeName]];
        [text appendAttributedString:[[NSAttributedString alloc] initWithString:self.messageModel.content attributes:attri]];

        
        for (NSTextCheckingResult *match in matches) {
            if (match.resultType == NSTextCheckingTypeLink) {
                [text addAttribute:NSLinkAttributeName value:match.URL range:match.range];
            }
        }
        
        CGFloat width = TEXTLABEL_MAX_WIDTH;
        if (isSystem) {
            width = 360.0f;
        }
        YYTextContainer *container = [YYTextContainer containerWithSize:CGSizeMake(width, MAXFLOAT)];
        textLayout = [YYTextLayout layoutWithContainer:container text:text];
        _textLabel.attributedText = text;
        if (isSystem) {
            NSString *extionJson = self.messageModel.messageObjc.extension;
            if (extionJson.length > 0) {
                NSDictionary *dic = [NSString dictionaryWithJsonString:extionJson];
                NSString *style = dic[@"style"];
                if (style.length > 0){
                    _textLabel.textContainerInset = UIEdgeInsetsMake(15, 5, 5, 5);
                    if ([style isEqualToString:@"emergency"]) {
                        _textLabel.textColor = [UIColor redColor];
                    } else if ([style isEqualToString:@"critical"]) {
                        _textLabel.textColor = [UIColor redColor];
                    } else if ([style isEqualToString:@"warning"]) {
                        _textLabel.textColor = [UIColor blackColor];
                        _textLabel.backgroundColor = [UIColor lh_colorWithHex:0xFFF795];
                    } else if ([style isEqualToString:@"notice"]) {
                        _textLabel.textColor = [UIColor lh_colorWithHex:0x666666];
                    } else if ([style isEqualToString:@"info"]) {
                        _textLabel.textColor = [UIColor lh_colorWithHex:0x666666];
                    } else {
                        _textLabel.textColor = [UIColor blackColor];
                    }
                }
            }
        }
        kTextBoundingSize = textLayout.textBoundingSize;
    }
    [_textLabel addGestureRecognizer:tapGesture];
    _textLabel.size = textLayout.textBoundingSize;
}

#pragma mark - 私有
+ (NSAttributedString *)processModel:(LHMessageModel *)model {
    if (!model.content) {
        model.content = @"";
    }
    NSMutableAttributedString * mAttributedString = [[NSMutableAttributedString alloc]init];
    NSMutableParagraphStyle *paragraphStyle = [[NSMutableParagraphStyle alloc] init];
    [paragraphStyle setLineSpacing:4];//调整行间距
    [paragraphStyle setParagraphSpacing:4];//调整行间距
    
    NSDictionary *attri = [NSDictionary dictionaryWithObjects:@[[UIFont systemFontOfSize:15],model.isSender ? [UIColor whiteColor] : [UIColor lh_colorWithHex:0x47474a],paragraphStyle] forKeys:@[NSFontAttributeName,NSForegroundColorAttributeName,NSParagraphStyleAttributeName]];
    [mAttributedString appendAttributedString:[[NSAttributedString alloc] initWithString:model.content attributes:attri]];
    
    //创建匹配正则表达式的类型描述模板
    NSString * pattern = @"\\[[a-zA-Z0-9\\u4e00-\\u9fa5]+\\]";
    //创建匹配对象
    NSError * error;
    NSRegularExpression * regularExpression = [NSRegularExpression regularExpressionWithPattern:pattern options:NSRegularExpressionCaseInsensitive error:&error];
    //判断
    if (!regularExpression) {
        //如果匹配规则对象为nil
        MAXLog(@"正则创建失败！");
        MAXLog(@"error = %@",[error localizedDescription]);
        return nil;
    } else {
        NSArray * resultArray = [regularExpression matchesInString:mAttributedString.string options:NSMatchingReportCompletion range:NSMakeRange(0, mAttributedString.string.length)];
        
        NSInteger index = resultArray.count;
        while (index > 0) {
            index --;
            NSTextCheckingResult *result = resultArray[index];
            //根据range获取字符串
            NSString * rangeString = [mAttributedString.string substringWithRange:result.range];
            DLog(@"rangge is %@",rangeString);
            
            
            NSString *imageName =  [FaceDict objectForKey:rangeString];
            if (imageName) {
                //获取图片
                YYImage * image = [LHChatTextBubbleView getImageWithRangeString:imageName];//这是个自定义的方法
                if (image != nil) {
                    YYAnimatedImageView *imageView = [[YYAnimatedImageView alloc] initWithImage:image];
                    imageView.width = 50;
                    imageView.height = 50;
                    
                    NSMutableAttributedString *attachText = [NSMutableAttributedString yy_attachmentStringWithContent:imageView contentMode:UIViewContentModeCenter attachmentSize:imageView.size alignToFont:[UIFont systemFontOfSize:15] alignment:YYTextVerticalAlignmentCenter];
                    //开始替换
                    [mAttributedString replaceCharactersInRange:result.range withAttributedString:attachText];
                }
            }
        }
    }
    
    return mAttributedString;
}

//根据rangeString获取plist中的图片
+ (YYImage *)getImageWithRangeString:(NSString *)rangeString {
    YYImage *image = [YYImage imageNamed:rangeString];
    image.preloadAllAnimatedImageFrames = YES;
    return image;
}

+ (CGFloat)heightForBubbleWithObject:(LHMessageModel *)object {
    if (object.isCard) {
        return [MAXCardView heightForContents:[self renderContentsForCardItems:object.cardContents isSender:object.isSender]] + 20;
    }
    CGSize textBoundingSize = [LHChatTextBubbleView getSizeWithKey:object];
    NSString *renderType  = [TextRenderStorage loadObject];
    if ([renderType isEqualToString:@"0"]) {
        textBoundingSize = kTextBoundingSize;
    }
    CGFloat height = 2 * BUBBLE_VIEW_PADDING + textBoundingSize.height + 30;
    if (object.messageObjc.type == BMXMessage_MessageType_System) {
        height += 35;
    }
    return height;
}

- (CGSize)sizeThatFits:(CGSize)size {
    if (self.messageModel.isCard) {
        CGFloat height = [MAXCardView heightForContents:[LHChatTextBubbleView renderContentsForCardItems:self.messageModel.cardContents isSender:self.messageModel.isSender]];
        return CGSizeMake(MAXCardView.cardWidth, height);
    }
    CGSize textBoundingSize = [LHChatTextBubbleView getSizeWithKey:self.messageModel];
    NSString *renderType  = [TextRenderStorage loadObject];
    if ([renderType isEqualToString:@"0"]) {
        textBoundingSize = kTextBoundingSize;
    }
    CGFloat height = 2*BUBBLE_VIEW_PADDING + textBoundingSize.height;
    if (height < 40) {
        height = 40;
    }
    if (self.messageModel.messageObjc.type == BMXMessage_MessageType_System) {
        height += 35;
    }
    
    CGFloat width = textBoundingSize.width + BUBBLE_VIEW_PADDING*2 + BUBBLE_VIEW_PADDING;
    if (width < 46.5) {
        width = 46.5;
    }
    
    return CGSizeMake(width, height);
}

+ (NSArray<NSDictionary *> *)renderContentsForCardItems:(NSArray<BMXCardItem *> *)items isSender:(BOOL)isSender {
    NSMutableArray<NSDictionary *> *result = [NSMutableArray arrayWithCapacity:items.count];
    for (BMXCardItem *item in items) {
        NSString *path = item.localPath;
        if (item.type == BMXCardItemTypeVideo) {
            // A video file is not an image. Only pass a decodable thumbnail
            // path to the image-based card renderer.
            path = item.thumbnailPath ?: @"";
        }
        [result addObject:@{
            @"type": @(item.type),
            @"text": item.text ?: @"",
            @"localPath": path ?: @"",
            @"name": item.displayName ?: @"",
            @"duration": @(item.duration),
            @"isSender": @(isSender),
            @"placeholder": @(item.usesPlaceholder),
            @"placeholderImage": [BMXCardItem defaultPlaceholderImage]
        }];
    }
    return result.copy;
}

- (void)cardItemTapped:(UITapGestureRecognizer *)gesture {
    CGPoint point = [gesture locationInView:self.cardView];
    NSInteger itemIndex = [self.cardView itemIndexAtPoint:point];
    if (itemIndex < 0 || (NSUInteger)itemIndex >= self.messageModel.cardContents.count) return;

    BMXCardItem *item = self.messageModel.cardContents[itemIndex];
    if (item.type == BMXCardItemTypeText) return;

    BOOL localFileExists = item.localPath.length > 0 &&
        [[NSFileManager defaultManager] fileExistsAtPath:item.localPath];
    if (item.usesPlaceholder || !localFileExists) {
        [self retryCardItems];
        return;
    }

    if (item.type == BMXCardItemTypeVoice) {
        [self routerEventWithName:kRouterEventCardItemTapEventName
                         userInfo:@{kMessageKey : self.messageModel, @"cardItem" : item, @"playVoice" : @YES}];
        return;
    }

    [self routerEventWithName:kRouterEventCardItemTapEventName
                     userInfo:@{kMessageKey : self.messageModel, @"cardItem" : item}];
}

- (void)retryCardItems {
    [[[BMXClient sharedClient] chatService] bmx_retryCardMessageWithMsg:self.messageModel.messageObjc];
    [self refreshRetriedCardWithAttempt:0];
}

- (void)refreshRetriedCardWithAttempt:(NSUInteger)attempt {
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        BOOL ready = [[[BMXClient sharedClient] chatService] bmx_isCardMessageReady:self.messageModel.messageObjc];
        if (ready || attempt >= 240) {
            self.messageModel.cardContents = [self.messageModel.messageObjc bmx_cardContents];
            [self.cardView configureWithContents:[LHChatTextBubbleView renderContentsForCardItems:self.messageModel.cardContents isSender:self.messageModel.isSender]
                                          cardId:self.messageModel.cardId ?: self.messageModel.id ?: @""];
            return;
        }
        [self refreshRetriedCardWithAttempt:attempt + 1];
    });
}

#pragma mark 处理超链接
- (BOOL)isIndex:(CFIndex)index inRange:(NSRange)range {
    return index > range.location && index < range.location+range.length;
}

- (void)highlightLinksWithIndex:(CFIndex)index {
    
    NSMutableAttributedString* attributedString = [_textLabel.attributedText mutableCopy];
    for (NSTextCheckingResult *match in _urlMatches) {
        
        if ([match resultType] == NSTextCheckingTypeLink) {
            
            NSRange matchRange = [match range];
            
            if ([self isIndex:index inRange:matchRange]) {
                [attributedString addAttribute:NSForegroundColorAttributeName value:[UIColor grayColor] range:matchRange];
            } else {
                [attributedString addAttribute:NSForegroundColorAttributeName value:[UIColor blueColor] range:matchRange];
            }
            [attributedString addAttribute:NSUnderlineStyleAttributeName value:[NSNumber numberWithInteger:NSUnderlineStyleSingle] range:matchRange];
        }
    }
    NSString *renderType  = [TextRenderStorage loadObject];
    if ([renderType isEqualToString:@"1"] && self.messageModel.messageObjc.type != BMXMessage_MessageType_System) {
        _textLabel.attributedText = attributedString;
    }
}

- (NSInteger)characterIndexAt:(CGPoint)point attributedText:(NSAttributedString *)attributedText {
    NSTextStorage *textStorage = [[NSTextStorage alloc] initWithAttributedString:attributedText];
    NSLayoutManager *layoutManager = [[NSLayoutManager alloc] init];
    [textStorage addLayoutManager:layoutManager];
    
    CGFloat width = TEXTLABEL_MAX_WIDTH;
    if (self.messageModel.messageObjc.type == BMXMessage_MessageType_System) {
        width = 360.0f;
    }

    NSTextContainer *textContainer = [[NSTextContainer alloc] initWithSize:CGSizeMake(width, MAXFLOAT)];
    [layoutManager addTextContainer:textContainer];
    textContainer.lineFragmentPadding = 0;

    NSUInteger glyphIndex = [layoutManager glyphIndexForPoint:point inTextContainer:textContainer];
    NSInteger characterIndex = [layoutManager characterIndexForGlyphAtIndex:glyphIndex];

    return characterIndex;
}


#pragma mark - public

-(void)bubbleViewLongPressed:(id)sender {

    NSMutableAttributedString* attributedString = [[NSMutableAttributedString alloc]initWithAttributedString:_textLabel.attributedText];
        NSRange matchRange = NSMakeRange(0, _textLabel.text.length);
        [attributedString addAttribute:NSBackgroundColorAttributeName
                                 value:[UIColor lh_colorWithHexString:@"54B8FA"]
                                 range:matchRange];
//    [attributedString yy_setBackgroundColor:[UIColor blueColor] range:matchRange];
    NSString *renderType  = [TextRenderStorage loadObject];
    if ([renderType isEqualToString:@"1"] && self.messageModel.messageObjc.type != BMXMessage_MessageType_System) {
        _textLabel.attributedText = attributedString;
    }
    [self routerEventWithName:kRouterEventLongPressName userInfo:@{kMessageKey : self.messageModel,@"ges":sender}];
}


+ (UIFont *)textLabelFont {
    return [UIFont systemFontOfSize:LABEL_FONT_SIZE];
}

+ (BOOL)systemMessageExtensionNeedsVerification:(NSString *)extension {
    if (extension.length == 0) {
        return NO;
    }

    NSDictionary *dic = [NSString dictionaryWithJsonString:extension];
    id value = dic[@"need_verification"];
    return [value isKindOfClass:[NSNumber class]] && [value boolValue];
}

+ (NSLineBreakMode)textLabelLineBreakModel {
    return NSLineBreakByCharWrapping;
}
- (BOOL)resignFirstResponder {
    
    self.textLabel.attributedText = nil;
    [self setMessageModel:self.messageModel];
    return YES;
}

@end
