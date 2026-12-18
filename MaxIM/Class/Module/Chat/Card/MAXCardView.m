#import "MAXCardView.h"

static CGFloat const MAXCardConsecutiveMediaSpacing = 8.0;
static CGFloat const MAXCardMediaHeight = 160.0;
static CGFloat const MAXCardRowHeight = 58.0;
static CGFloat const MAXCardTextFontSize = 15.0;

@interface MAXCardView ()
@property (nonatomic, strong, nullable) UIStackView *contentStackView;
+ (BOOL)isMediaType:(NSInteger)type;
+ (CGFloat)textItemHeight:(NSString *)text;
+ (NSString *)abbreviatedName:(NSString *)name;
- (NSString *)stringValue:(id)value fallback:(NSString *)fallback;
- (NSInteger)integerValue:(id)value;
- (nullable UIImage *)imageValue:(id)value;
- (UIView *)imageItemView:(NSDictionary<NSString *, id> *)item;
- (UIView *)videoItemView:(NSDictionary<NSString *, id> *)item;
- (UIView *)voiceRowWithDuration:(NSInteger)duration
                        isSender:(BOOL)isSender
                    placeholder:(BOOL)placeholder
               placeholderImage:(nullable UIImage *)placeholderImage;
- (UIView *)fileRowWithType:(NSInteger)type
                       name:(NSString *)name
                   duration:(NSInteger)duration
                placeholder:(BOOL)placeholder
           placeholderImage:(nullable UIImage *)placeholderImage;
@end

@implementation MAXCardView

+ (CGFloat)cardWidth {
    return 240.0;
}

+ (CGFloat)heightForContents:(NSArray<NSDictionary<NSString *,id> *> *)contents {
    CGFloat bodyHeight = 0.0;
    NSNumber *previousType = nil;
    for (NSDictionary<NSString *,id> *item in contents) {
        NSInteger type = [item[@"type"] respondsToSelector:@selector(integerValue)]
            ? [item[@"type"] integerValue] : 0;
        if ([self isMediaType:type] && previousType && [self isMediaType:previousType.integerValue]) {
            bodyHeight += MAXCardConsecutiveMediaSpacing;
        }

        switch (type) {
            case 0:
                bodyHeight += [self textItemHeight:([item[@"text"] isKindOfClass:NSString.class] ? item[@"text"] : @"")];
                break;
            case 1:
            case 3:
                bodyHeight += MAXCardMediaHeight;
                break;
            default:
                bodyHeight += MAXCardRowHeight;
                break;
        }
        previousType = @(type);
    }
    return MAX(bodyHeight + 16.0, 52.0);
}

- (void)configureWithContents:(NSArray<NSDictionary<NSString *,id> *> *)contents
                       cardId:(NSString *)cardId {
    (void)cardId;
    [self resetContent];
    [self configureAppearance];

    UIStackView *stack = [[UIStackView alloc] initWithFrame:CGRectZero];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 0.0;
    stack.distribution = UIStackViewDistributionFill;
    [self addSubview:stack];
    self.contentStackView = stack;

    NSNumber *previousType = nil;
    for (NSDictionary<NSString *,id> *item in contents) {
        NSInteger type = [item[@"type"] respondsToSelector:@selector(integerValue)]
            ? [item[@"type"] integerValue] : 0;
        if ([MAXCardView isMediaType:type] && previousType &&
            [MAXCardView isMediaType:previousType.integerValue] && stack.arrangedSubviews.lastObject) {
            [stack setCustomSpacing:MAXCardConsecutiveMediaSpacing afterView:stack.arrangedSubviews.lastObject];
        }

        UIView *itemView = nil;
        switch (type) {
            case 0: {
                NSString *text = [self stringValue:item[@"text"] fallback:@""];
                BOOL isSender = [item[@"isSender"] respondsToSelector:@selector(boolValue)] &&
                    [item[@"isSender"] boolValue];
                UITextView *textView = [[UITextView alloc] initWithFrame:CGRectZero];
                textView.editable = NO;
                textView.selectable = YES;
                textView.scrollEnabled = NO;
                textView.backgroundColor = UIColor.clearColor;
                textView.font = [UIFont systemFontOfSize:MAXCardTextFontSize];
                textView.textColor = [UIColor colorWithWhite:0.12 alpha:1.0];
                textView.text = text;
                textView.textAlignment = isSender ? NSTextAlignmentRight : NSTextAlignmentLeft;
                textView.textContainerInset = UIEdgeInsetsMake(10.0, 8.0, 10.0, 8.0);
                textView.textContainer.lineFragmentPadding = 0.0;
                [textView.heightAnchor constraintEqualToConstant:[MAXCardView textItemHeight:text]].active = YES;
                itemView = textView;
                break;
            }
            case 1:
                itemView = [self imageItemView:item];
                [itemView.heightAnchor constraintEqualToConstant:MAXCardMediaHeight].active = YES;
                break;
            case 3:
                itemView = [self videoItemView:item];
                [itemView.heightAnchor constraintEqualToConstant:MAXCardMediaHeight].active = YES;
                break;
            case 2:
                itemView = [self voiceRowWithDuration:[self integerValue:item[@"duration"]]
                                               isSender:[item[@"isSender"] boolValue]
                                           placeholder:[item[@"placeholder"] boolValue]
                                      placeholderImage:[self imageValue:item[@"placeholderImage"]]];
                [itemView.heightAnchor constraintEqualToConstant:MAXCardRowHeight].active = YES;
                break;
            default:
                itemView = [self fileRowWithType:type
                                            name:[self stringValue:item[@"name"] fallback:@"file"]
                                        duration:[self integerValue:item[@"duration"]]
                                     placeholder:[item[@"placeholder"] boolValue]
                                placeholderImage:[self imageValue:item[@"placeholderImage"]]];
                [itemView.heightAnchor constraintEqualToConstant:MAXCardRowHeight].active = YES;
                break;
        }
        [stack addArrangedSubview:itemView];
        previousType = @(type);
    }
    [self setNeedsLayout];
}

- (NSInteger)itemIndexAtPoint:(CGPoint)point {
    UIStackView *stack = self.contentStackView;
    if (!stack) return -1;
    CGPoint stackPoint = [stack convertPoint:point fromView:self];
    NSInteger index = 0;
    for (UIView *itemView in stack.arrangedSubviews) {
        if (!itemView.hidden && CGRectContainsPoint(itemView.frame, stackPoint)) return index;
        index++;
    }
    return -1;
}

+ (BOOL)isMediaType:(NSInteger)type {
    return type == 1 || type == 3;
}

+ (CGFloat)textItemHeight:(NSString *)text {
    UIFont *font = [UIFont systemFontOfSize:MAXCardTextFontSize];
    CGRect bounds = [text boundingRectWithSize:CGSizeMake(self.cardWidth - 32.0, CGFLOAT_MAX)
                                       options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingUsesFontLeading
                                    attributes:@{NSFontAttributeName: font}
                                       context:nil];
    return MAX(36.0, ceil(bounds.size.height) + 20.0);
}

- (UIView *)imageItemView:(NSDictionary<NSString *,id> *)item {
    UIImageView *imageView = [[UIImageView alloc] initWithFrame:CGRectZero];
    imageView.contentMode = UIViewContentModeScaleAspectFill;
    imageView.clipsToBounds = YES;
    NSString *path = [self stringValue:item[@"localPath"] fallback:@""];
    BOOL placeholder = [item[@"placeholder"] boolValue];
    imageView.image = !placeholder && path.length > 0 ? [UIImage imageWithContentsOfFile:path] : nil;
    if (!imageView.image) {
        imageView.image = [self imageValue:item[@"placeholderImage"]] ?: [UIImage systemImageNamed:@"photo"];
        imageView.tintColor = [UIColor colorWithWhite:0.62 alpha:1.0];
        imageView.contentMode = UIViewContentModeCenter;
        imageView.backgroundColor = [UIColor colorWithWhite:0.94 alpha:1.0];
    }
    return imageView;
}

- (UIView *)voiceRowWithDuration:(NSInteger)duration
                        isSender:(BOOL)isSender
                    placeholder:(BOOL)placeholder
               placeholderImage:(UIImage *)placeholderImage {
    UIView *row = [[UIView alloc] initWithFrame:CGRectZero];
    row.backgroundColor = placeholder ? [UIColor colorWithWhite:0.94 alpha:1.0] : UIColor.whiteColor;

    NSString *prefix = isSender ? @"right" : @"left";
    CGFloat iconX = isSender ? self.class.cardWidth - 52.0 : 8.0;
    UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(iconX, 7.0, 44.0, 44.0)];
    icon.contentMode = UIViewContentModeCenter;
    if (placeholder) {
        icon.image = placeholderImage ?: [UIImage systemImageNamed:@"waveform"];
        icon.tintColor = UIColor.systemGrayColor;
    } else {
        icon.image = [UIImage imageNamed:[NSString stringWithFormat:@"%@-3", prefix]] ?: [UIImage systemImageNamed:@"waveform"];
    }
    [row addSubview:icon];

    CGRect labelFrame = isSender
        ? CGRectMake(8.0, 7.0, self.class.cardWidth - 68.0, 44.0)
        : CGRectMake(60.0, 7.0, self.class.cardWidth - 84.0, 44.0);
    UILabel *label = [[UILabel alloc] initWithFrame:labelFrame];
    label.font = [UIFont systemFontOfSize:11.0];
    label.textColor = [UIColor colorWithWhite:0.15 alpha:1.0];
    label.textAlignment = isSender ? NSTextAlignmentRight : NSTextAlignmentLeft;
    label.text = [NSString stringWithFormat:@"%ld s", (long)MAX(duration, 0)];
    [row addSubview:label];
    return row;
}

- (UIView *)fileRowWithType:(NSInteger)type
                       name:(NSString *)name
                   duration:(NSInteger)duration
                placeholder:(BOOL)placeholder
           placeholderImage:(UIImage *)placeholderImage {
    UIView *row = [[UIView alloc] initWithFrame:CGRectZero];
    row.backgroundColor = placeholder ? [UIColor colorWithWhite:0.94 alpha:1.0] : UIColor.whiteColor;
    NSDictionary<NSNumber *, NSString *> *symbols = @{@2: @"waveform", @3: @"video.fill", @4: @"doc.fill"};
    UIImage *iconImage = placeholder ? placeholderImage : [UIImage systemImageNamed:symbols[@(type)] ?: @"doc.fill"];
    UIImageView *icon = [[UIImageView alloc] initWithImage:iconImage];
    icon.tintColor = placeholder ? UIColor.systemGrayColor : UIColor.systemBlueColor;
    icon.contentMode = UIViewContentModeCenter;
    icon.frame = CGRectMake(8.0, 7.0, 44.0, 44.0);
    [row addSubview:icon];

    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(60.0, 7.0, self.class.cardWidth - 84.0, 44.0)];
    label.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightMedium];
    label.textColor = [UIColor colorWithWhite:0.15 alpha:1.0];
    label.lineBreakMode = NSLineBreakByTruncatingMiddle;
    NSString *suffix = duration > 0 ? [NSString stringWithFormat:@" · %.1fs", duration / 1000.0] : @"";
    label.text = [[self.class abbreviatedName:name] stringByAppendingString:suffix];
    [row addSubview:label];
    return row;
}

- (UIView *)videoItemView:(NSDictionary<NSString *,id> *)item {
    UIView *container = [[UIView alloc] initWithFrame:CGRectZero];
    container.backgroundColor = [UIColor colorWithWhite:0.94 alpha:1.0];
    NSString *path = [self stringValue:item[@"localPath"] fallback:@""];
    BOOL placeholder = [item[@"placeholder"] boolValue];
    UIImage *thumbnail = !placeholder && path.length > 0 ? [UIImage imageWithContentsOfFile:path] : nil;
    BOOL showsPlaceholder = placeholder || !thumbnail;
    UIImage *fallback = placeholder
        ? ([self imageValue:item[@"placeholderImage"]] ?: [UIImage systemImageNamed:@"video"])
        : [UIImage systemImageNamed:@"video.fill"];
    UIImageView *imageView = [[UIImageView alloc] initWithImage:thumbnail ?: fallback];
    imageView.translatesAutoresizingMaskIntoConstraints = NO;
    imageView.contentMode = showsPlaceholder ? UIViewContentModeCenter : UIViewContentModeScaleAspectFill;
    imageView.clipsToBounds = YES;
    imageView.tintColor = [UIColor colorWithWhite:0.62 alpha:1.0];
    imageView.layer.cornerRadius = 6.0;
    [container addSubview:imageView];
    [NSLayoutConstraint activateConstraints:@[
        [imageView.leadingAnchor constraintEqualToAnchor:container.leadingAnchor],
        [imageView.trailingAnchor constraintEqualToAnchor:container.trailingAnchor],
        [imageView.topAnchor constraintEqualToAnchor:container.topAnchor],
        [imageView.bottomAnchor constraintEqualToAnchor:container.bottomAnchor],
    ]];

    if (showsPlaceholder) return container;
    UIImageView *playView = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"recordPlay"] ?: [UIImage systemImageNamed:@"play.circle.fill"]];
    playView.translatesAutoresizingMaskIntoConstraints = NO;
    playView.contentMode = UIViewContentModeScaleAspectFit;
    playView.tintColor = UIColor.whiteColor;
    [container addSubview:playView];

    UILabel *durationLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    durationLabel.translatesAutoresizingMaskIntoConstraints = NO;
    durationLabel.text = [NSString stringWithFormat:@"%ld s", (long)[self integerValue:item[@"duration"]]];
    durationLabel.textAlignment = NSTextAlignmentRight;
    durationLabel.textColor = UIColor.blackColor;
    durationLabel.font = [UIFont systemFontOfSize:12.0];
    [container addSubview:durationLabel];
    [NSLayoutConstraint activateConstraints:@[
        [playView.centerXAnchor constraintEqualToAnchor:container.centerXAnchor],
        [playView.centerYAnchor constraintEqualToAnchor:container.centerYAnchor],
        [playView.widthAnchor constraintEqualToConstant:44.0],
        [playView.heightAnchor constraintEqualToConstant:44.0],
        [durationLabel.trailingAnchor constraintEqualToAnchor:container.trailingAnchor constant:-10.0],
        [durationLabel.bottomAnchor constraintEqualToAnchor:container.bottomAnchor constant:-8.0],
        [durationLabel.widthAnchor constraintGreaterThanOrEqualToConstant:50.0],
        [durationLabel.heightAnchor constraintEqualToConstant:20.0],
    ]];
    return container;
}

- (void)configureAppearance {
    self.layer.cornerRadius = 12.0;
    self.layer.masksToBounds = YES;
    self.layer.borderWidth = 0.5;
    self.layer.borderColor = [UIColor colorWithWhite:0 alpha:0.1].CGColor;
    self.backgroundColor = UIColor.whiteColor;
}

- (void)resetContent {
    [self.contentStackView removeFromSuperview];
    self.contentStackView = nil;
}

+ (NSString *)abbreviatedName:(NSString *)name {
    NSMutableArray<NSValue *> *ranges = [NSMutableArray array];
    [name enumerateSubstringsInRange:NSMakeRange(0, name.length)
                             options:NSStringEnumerationByComposedCharacterSequences
                          usingBlock:^(NSString *substring, NSRange substringRange, NSRange enclosingRange, BOOL *stop) {
        (void)substring;
        (void)enclosingRange;
        [ranges addObject:[NSValue valueWithRange:substringRange]];
    }];
    if (ranges.count <= 24) return name;
    NSUInteger prefixEnd = NSMaxRange(ranges[10].rangeValue);
    NSUInteger suffixStart = ranges[ranges.count - 10].rangeValue.location;
    return [NSString stringWithFormat:@"%@…%@", [name substringToIndex:prefixEnd], [name substringFromIndex:suffixStart]];
}

- (NSString *)stringValue:(id)value fallback:(NSString *)fallback {
    return [value isKindOfClass:NSString.class] ? value : fallback;
}

- (NSInteger)integerValue:(id)value {
    return [value respondsToSelector:@selector(integerValue)] ? [value integerValue] : 0;
}

- (UIImage *)imageValue:(id)value {
    return [value isKindOfClass:UIImage.class] ? value : nil;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    UIStackView *stack = self.contentStackView;
    if (stack) {
        stack.frame = CGRectMake(8.0, 8.0, MAX(0.0, CGRectGetWidth(self.bounds) - 16.0),
                                 MAX(0.0, CGRectGetHeight(self.bounds) - 16.0));
        [stack layoutIfNeeded];
    }
}

@end
