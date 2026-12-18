//
//  TextLayoutCache.m
//  MaxIM
//
//  Created by lhr on 2023/10/20.
//  Copyright © 2023 hyt. All rights reserved.
//

#import "TextLayoutCache.h"
#import <cmark-gfm.h>
#include <stdlib.h>
#import "LHMessageModel.h"
#import <CommonCrypto/CommonDigest.h>
#import "TextRenderStorage.h"

@implementation TextLayoutCache

static TextLayoutCache *sharedInstance = nil;
static const int CACHE_CAPACITY = 100000;
CGFloat const TEXTLABEL_MAX_WIDTH = 260.0f;

+ (NSString *)htmlByExpandingListMarkers:(NSString *)html {
    if (!html || html.length == 0) {
        return html ?: @"";
    }
    NSMutableString *result = [NSMutableString stringWithCapacity:html.length];
    NSUInteger i = 0;
    BOOL inOrderedList = NO;
    BOOL inUnorderedList = NO;
    BOOL inListItem = NO;
    BOOL atListItemStart = NO;
    NSInteger index = 1;
    while (i < html.length) {
        if ([html characterAtIndex:i] == '<') {
            NSUInteger remaining = html.length - i;
            NSString *lower = [[html substringWithRange:NSMakeRange(i, MIN(6, remaining))] lowercaseString];
            if ([lower hasPrefix:@"<ol"]) {
                NSRange end = [html rangeOfString:@">" options:0 range:NSMakeRange(i, remaining)];
                if (end.location != NSNotFound) {
                    inOrderedList = YES;
                    inUnorderedList = NO;
                    index = 1;
                    i = end.location + 1;
                    continue;
                }
            } else if ([lower hasPrefix:@"<ul"]) {
                NSRange end = [html rangeOfString:@">" options:0 range:NSMakeRange(i, remaining)];
                if (end.location != NSNotFound) {
                    inUnorderedList = YES;
                    inOrderedList = NO;
                    i = end.location + 1;
                    continue;
                }
            } else if ([lower hasPrefix:@"</ol"]) {
                NSRange end = [html rangeOfString:@">" options:0 range:NSMakeRange(i, remaining)];
                if (end.location != NSNotFound) {
                    inOrderedList = NO;
                    i = end.location + 1;
                    [result appendString:@"<br/>"];
                    continue;
                }
            } else if ([lower hasPrefix:@"</ul"]) {
                NSRange end = [html rangeOfString:@">" options:0 range:NSMakeRange(i, remaining)];
                if (end.location != NSNotFound) {
                    inUnorderedList = NO;
                    i = end.location + 1;
                    [result appendString:@"<br/>"];
                    continue;
                }
            } else if (inOrderedList && [lower hasPrefix:@"<li"]) {
                NSRange end = [html rangeOfString:@">" options:0 range:NSMakeRange(i, remaining)];
                if (end.location != NSNotFound) {
                    [result appendFormat:@"%ld. ", (long)index];
                    index += 1;
                    inListItem = YES;
                    atListItemStart = YES;
                    i = end.location + 1;
                    continue;
                }
            } else if (inUnorderedList && [lower hasPrefix:@"<li"]) {
                NSRange end = [html rangeOfString:@">" options:0 range:NSMakeRange(i, remaining)];
                if (end.location != NSNotFound) {
                    [result appendString:@"• "];
                    inListItem = YES;
                    atListItemStart = YES;
                    i = end.location + 1;
                    continue;
                }
            } else if (inOrderedList && [lower hasPrefix:@"</li"]) {
                NSRange end = [html rangeOfString:@">" options:0 range:NSMakeRange(i, remaining)];
                if (end.location != NSNotFound) {
                    [result appendString:@"<br/>"];
                    inListItem = NO;
                    atListItemStart = NO;
                    i = end.location + 1;
                    continue;
                }
            } else if (inUnorderedList && [lower hasPrefix:@"</li"]) {
                NSRange end = [html rangeOfString:@">" options:0 range:NSMakeRange(i, remaining)];
                if (end.location != NSNotFound) {
                    [result appendString:@"<br/>"];
                    inListItem = NO;
                    atListItemStart = NO;
                    i = end.location + 1;
                    continue;
                }
            } else if ((inOrderedList || inUnorderedList) && [lower hasPrefix:@"<p"]) {
                NSRange end = [html rangeOfString:@">" options:0 range:NSMakeRange(i, remaining)];
                if (end.location != NSNotFound) {
                    i = end.location + 1;
                    continue;
                }
            } else if ((inOrderedList || inUnorderedList) && [lower hasPrefix:@"</p"]) {
                NSRange end = [html rangeOfString:@">" options:0 range:NSMakeRange(i, remaining)];
                if (end.location != NSNotFound) {
                    i = end.location + 1;
                    continue;
                }
            }
        }
        unichar character = [html characterAtIndex:i];
        if (inListItem && atListItemStart && [[NSCharacterSet whitespaceAndNewlineCharacterSet] characterIsMember:character]) {
            i += 1;
            continue;
        }
        if (inListItem) {
            atListItemStart = NO;
        }
        [result appendFormat:@"%C", character];
        i += 1;
    }
    return result;
}

+ (NSString *)htmlByReplacingBlockquotes:(NSString *)html {
    if (!html || html.length == 0) {
        return html ?: @"";
    }
    NSMutableString *mutable = [html mutableCopy];
    NSRegularExpression *open = [NSRegularExpression regularExpressionWithPattern:@"<blockquote[^>]*>" options:NSRegularExpressionCaseInsensitive error:nil];
    [open replaceMatchesInString:mutable options:0 range:NSMakeRange(0, mutable.length) withTemplate:@"&gt; "];
    NSRegularExpression *close = [NSRegularExpression regularExpressionWithPattern:@"</blockquote>" options:NSRegularExpressionCaseInsensitive error:nil];
    [close replaceMatchesInString:mutable options:0 range:NSMakeRange(0, mutable.length) withTemplate:@"<br/>"];
    return mutable;
}

+ (NSString *)htmlByReplacingLinks:(NSString *)html {
    if (!html || html.length == 0) {
        return html ?: @"";
    }
    NSMutableString *mutable = [html mutableCopy];
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"<a\\s+[^>]*href=[\"']([^\"']+)[\"'][^>]*>(.*?)</a>" options:NSRegularExpressionCaseInsensitive | NSRegularExpressionDotMatchesLineSeparators error:nil];
    [re replaceMatchesInString:mutable options:0 range:NSMakeRange(0, mutable.length) withTemplate:@"$2 ($1)"];
    return mutable;
}

+ (NSString *)htmlByReplacingCodeBlocks:(NSString *)html {
    if (!html || html.length == 0) {
        return html ?: @"";
    }
    NSMutableString *mutable = [html mutableCopy];
    NSRegularExpression *open = [NSRegularExpression regularExpressionWithPattern:@"<pre[^>]*>\\s*<code[^>]*>" options:NSRegularExpressionCaseInsensitive error:nil];
    [open replaceMatchesInString:mutable options:0 range:NSMakeRange(0, mutable.length) withTemplate:@"<br/><code>"];
    NSRegularExpression *close = [NSRegularExpression regularExpressionWithPattern:@"</code>\\s*</pre>" options:NSRegularExpressionCaseInsensitive error:nil];
    [close replaceMatchesInString:mutable options:0 range:NSMakeRange(0, mutable.length) withTemplate:@"</code><br/>"];
    return mutable;
}

+ (NSString *)htmlBySimplifyingTables:(NSString *)html {
    if (!html || html.length == 0) {
        return html ?: @"";
    }
    NSMutableString *mutable = [html mutableCopy];
    NSArray<NSString *> *patterns = @[
        @"<table[^>]*>",
        @"</table>",
        @"</tr>"
    ];
    for (NSString *pattern in patterns) {
        NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:pattern options:NSRegularExpressionCaseInsensitive error:nil];
        [re replaceMatchesInString:mutable options:0 range:NSMakeRange(0, mutable.length) withTemplate:@""];
    }
    NSRegularExpression *trOpen = [NSRegularExpression regularExpressionWithPattern:@"<tr[^>]*>" options:NSRegularExpressionCaseInsensitive error:nil];
    [trOpen replaceMatchesInString:mutable options:0 range:NSMakeRange(0, mutable.length) withTemplate:@"<br/>"];
    NSRegularExpression *thOpen = [NSRegularExpression regularExpressionWithPattern:@"<th[^>]*>" options:NSRegularExpressionCaseInsensitive error:nil];
    [thOpen replaceMatchesInString:mutable options:0 range:NSMakeRange(0, mutable.length) withTemplate:@""];
    NSRegularExpression *thClose = [NSRegularExpression regularExpressionWithPattern:@"</th>" options:NSRegularExpressionCaseInsensitive error:nil];
    [thClose replaceMatchesInString:mutable options:0 range:NSMakeRange(0, mutable.length) withTemplate:@" | "];
    NSRegularExpression *tdOpen = [NSRegularExpression regularExpressionWithPattern:@"<td[^>]*>" options:NSRegularExpressionCaseInsensitive error:nil];
    [tdOpen replaceMatchesInString:mutable options:0 range:NSMakeRange(0, mutable.length) withTemplate:@""];
    NSRegularExpression *tdClose = [NSRegularExpression regularExpressionWithPattern:@"</td>" options:NSRegularExpressionCaseInsensitive error:nil];
    [tdClose replaceMatchesInString:mutable options:0 range:NSMakeRange(0, mutable.length) withTemplate:@" | "];
    NSRegularExpression *cleanup = [NSRegularExpression regularExpressionWithPattern:@"\\s*\\|\\s*<br/>" options:0 error:nil];
    [cleanup replaceMatchesInString:mutable options:0 range:NSMakeRange(0, mutable.length) withTemplate:@"<br/>"];
    return mutable;
}

+ (BOOL)isXMLDocument:(NSString *)content {
    NSString *trimmedContent = [content stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (![trimmedContent hasPrefix:@"<"]) {
        return NO;
    }

    NSString *xmlCuePattern = @"<\\?xml\\b|xmlns(?::[A-Za-z_][A-Za-z0-9_.:-]*)?\\s*=|mediaType\\s*=|<[A-Za-z_][A-Za-z0-9_.:-]*(?:\\s+[^<>]*?)?\\s*/>";
    NSRegularExpression *xmlCueExpression = [NSRegularExpression regularExpressionWithPattern:xmlCuePattern options:NSRegularExpressionCaseInsensitive error:nil];
    if ([xmlCueExpression firstMatchInString:trimmedContent options:0 range:NSMakeRange(0, trimmedContent.length)]) {
        return YES;
    }

    NSString *tagPattern = @"<([A-Za-z_][A-Za-z0-9_.:-]*)(?:\\s+[^<>]*?)?\\s*/?>";
    NSRegularExpression *tagExpression = [NSRegularExpression regularExpressionWithPattern:tagPattern options:0 error:nil];
    NSArray<NSTextCheckingResult *> *tagMatches = [tagExpression matchesInString:trimmedContent options:0 range:NSMakeRange(0, trimmedContent.length)];
    NSMutableSet<NSString *> *elementNames = [NSMutableSet set];
    NSMutableDictionary<NSString *, NSNumber *> *openingCounts = [NSMutableDictionary dictionary];
    for (NSTextCheckingResult *match in tagMatches) {
        NSRange nameRange = [match rangeAtIndex:1];
        NSString *elementName = [[trimmedContent substringWithRange:nameRange] lowercaseString];
        [elementNames addObject:elementName];
        if (elementNames.count > 1) {
            return YES;
        }
        NSString *tag = [trimmedContent substringWithRange:match.range];
        if (![tag hasSuffix:@"/>"]) {
            openingCounts[elementName] = @([openingCounts[elementName] unsignedIntegerValue] + 1);
        }
    }

    NSString *closingTagPattern = @"</([A-Za-z_][A-Za-z0-9_.:-]*)\\s*>";
    NSRegularExpression *closingTagExpression = [NSRegularExpression regularExpressionWithPattern:closingTagPattern options:0 error:nil];
    NSArray<NSTextCheckingResult *> *closingTagMatches = [closingTagExpression matchesInString:trimmedContent options:0 range:NSMakeRange(0, trimmedContent.length)];
    NSMutableDictionary<NSString *, NSNumber *> *closingCounts = [NSMutableDictionary dictionary];
    for (NSTextCheckingResult *match in closingTagMatches) {
        NSString *elementName = [[trimmedContent substringWithRange:[match rangeAtIndex:1]] lowercaseString];
        closingCounts[elementName] = @([closingCounts[elementName] unsignedIntegerValue] + 1);
    }
    for (NSString *elementName in openingCounts) {
        if ([openingCounts[elementName] unsignedIntegerValue] > [closingCounts[elementName] unsignedIntegerValue]) {
            return YES;
        }
    }
    return NO;
}

+ (NSString *)htmlEscapedXML:(NSString *)xml {
    NSString *escaped = [xml stringByReplacingOccurrencesOfString:@"&" withString:@"&amp;"];
    escaped = [escaped stringByReplacingOccurrencesOfString:@"<" withString:@"&lt;"];
    return [escaped stringByReplacingOccurrencesOfString:@">" withString:@"&gt;"];
}

+ (TextLayoutCache *)sharedInstance {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sharedInstance = [[self alloc] initWithCapacity:CACHE_CAPACITY];
    });
    return sharedInstance;
}

- (instancetype)initWithCapacity:(NSUInteger)capacity {
    self = [super init];
    if (self) {
        _cache = [NSMutableDictionary dictionary];
        _capacity = capacity;
        _head = [[TextLayoutCacheNode alloc] init];
        _tail = [[TextLayoutCacheNode alloc] init];
        _head.next = _tail;
        _tail.prev = _head;
    }
    return self;
}

- (void)moveNodeToHead:(TextLayoutCacheNode *)node {
    [node.prev setNext:node.next];
    [node.next setPrev:node.prev];
    [node setNext:self.head.next];
    [self.head setNext:node];
    [node setPrev:self.head];
    [node.next setPrev:node];
}

- (id)objectForKey:(id)key {
    TextLayoutCacheNode *node = self.cache[key];
    if (node) {
        [self moveNodeToHead:node];
        return node.value;
    } else {
        return nil;
    }
}

- (NSString *)MD5HashOfString:(NSString *)input {
    const char *cStr = [input UTF8String];
    unsigned char digest[CC_MD5_DIGEST_LENGTH];
    
    CC_MD5(cStr, (CC_LONG)strlen(cStr), digest);
    
    NSMutableString *output = [NSMutableString stringWithCapacity:CC_MD5_DIGEST_LENGTH * 2];
    
    for (int i = 0; i < CC_MD5_DIGEST_LENGTH; i++) {
        @try {
            [output appendFormat:@"%02x", digest[i]];
        } @catch (NSException *exception) {
            MAXLog(@"MD5HashOfString exception:%@",exception.description);
        }
    }
    
    return output;
}

- (NSMutableAttributedString *)attributedStringForKey:(NSString *)key {
    NSString *tmp = [NSString stringWithFormat:@"ATTR_STR_%@",key];
    NSString *internalKey = [self MD5HashOfString:tmp];
    NSMutableAttributedString *val = [self objectForKey:internalKey];
    if(!val){
        val = [TextLayoutCache attributedStringOfContent:key];
        [self setObject:val forKey:internalKey];
    }
    return val;
}

- (YYTextLayout *)layoutForKey:(LHMessageModel *)msg {
    NSString *key = msg.content;
    BMXMessage_MessageType type = msg.messageObjc.type;
    NSString *tmp = [NSString stringWithFormat:@"LAYOUT_%d_%@",type, key];
    NSString *internalKey = [self MD5HashOfString:tmp];
    YYTextLayout *val = [self objectForKey:internalKey];
    if(!val){
        NSMutableAttributedString *attr = [self attributedStringForKey:key];
        CGFloat width = TEXTLABEL_MAX_WIDTH;
        if (msg.messageObjc.type == BMXMessage_MessageType_System) {
            width = 360.0f;
        }
        val = [TextLayoutCache textLayoutForBubbleWithAttributedString:attr andWidth:width];
        [self setObject:val forKey:internalKey];
    }
    return val;
}

+ (NSMutableAttributedString *)attributedStringOfContent:(NSString *)content{
    if (!content || content.length == 0) {
        return [[NSMutableAttributedString alloc] initWithString:@""];
    }
    
    BOOL isXMLDocument = [TextLayoutCache isXMLDocument:content];
    NSString *html = @"";
    @try{
        NSString *renderType  = [TextRenderStorage loadObject];
        if (isXMLDocument) {
            NSString *escapedXML = [TextLayoutCache htmlEscapedXML:content];
            html = [NSString stringWithFormat:@"<pre style=\"white-space: pre-wrap; font-family: Arial;\">%@</pre>", escapedXML];
        } else if ([renderType isEqualToString:@"0"]) {
            html = content;
        } else {
            const char *cstr = [content UTF8String];
            if (cstr) {
                char *htmlCstr = cmark_markdown_to_html(cstr, strlen(cstr), CMARK_OPT_DEFAULT);
                if (htmlCstr) {
                    html = [NSString stringWithUTF8String:htmlCstr] ?: @"";
                    free(htmlCstr);
                } else {
                    html = @"";
                }
            } else {
                html = @"";
            }
        }
    }@catch (NSException *exception) {
        MAXLog(@"Markdown解析异常：%@ 调用栈：%@", exception.description, exception.callStackSymbols);
        html = @"";
    }
    html = [TextLayoutCache htmlByExpandingListMarkers:html];
    html = [TextLayoutCache htmlByReplacingBlockquotes:html];
    html = [TextLayoutCache htmlByReplacingLinks:html];
    html = [TextLayoutCache htmlByReplacingCodeBlocks:html];
    html = [TextLayoutCache htmlBySimplifyingTables:html];
    NSString *htmlString = [NSString stringWithFormat:@"<head> <style> body { font-family: \"Arial\", sans-serif; font-size: 15%; color: black} </style> </head> %@",html];
    NSData *htmlData = [htmlString dataUsingEncoding:NSUTF8StringEncoding];
    if (!htmlData) {
        htmlData = [htmlString dataUsingEncoding:NSStringEncodingConversionAllowLossy];
        MAXLog(@"UTF8编码失败，使用容错编码：%@", htmlString);
    }
    
    NSError *attrError = nil;
    @try{
        NSMutableAttributedString *attributedString = [[NSMutableAttributedString alloc]
                                                       initWithData:htmlData
                                                       options:@{NSDocumentTypeDocumentAttribute: NSHTMLTextDocumentType,
                                                                 NSCharacterEncodingDocumentAttribute: @(NSUTF8StringEncoding)}
                                                       documentAttributes:nil
                                                       error:&attrError];
        if (attrError) {
            MAXLog(@"富文本初始化失败：%@", attrError.localizedDescription);
            return [[NSMutableAttributedString alloc] initWithString:@""];
        }
        return attributedString ?: [[NSMutableAttributedString alloc] initWithString:@""];
    }@catch (NSException *exception) {
        MAXLog(@"富文本解析异常：%@ 调用栈：%@", exception.description, exception.callStackSymbols);
    }
    
    return [[NSMutableAttributedString alloc] initWithString:@""];
}

+ (YYTextLayout *)textLayoutForBubbleWithAttributedString:(NSMutableAttributedString *)attributedString andWidth:(CGFloat)width{
    YYTextContainer *container = [YYTextContainer containerWithSize:CGSizeMake(width, MAXFLOAT)];
    return [YYTextLayout layoutWithContainer:container text:attributedString];
}

- (void)setObject:(id)object forKey:(id)key {
    TextLayoutCacheNode *node = self.cache[key];
    if (node) {
        node.value = object;
        [self moveNodeToHead:node];
    } else {
        node = [[TextLayoutCacheNode alloc] init];
        node.key = key;
        node.value = object;
        self.cache[key] = node;
        [self moveNodeToHead:node];
        
        if (self.cache.count > self.capacity) {
            TextLayoutCacheNode *removedNode = self.tail.prev;
            [removedNode.prev setNext:self.tail];
            [self.tail setPrev:removedNode.prev];
            [self.cache removeObjectForKey:removedNode.key];
        }
    }
}

@end
