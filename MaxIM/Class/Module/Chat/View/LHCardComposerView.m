#import "LHCardComposerView.h"
#import "LHContentModel.h"
#import <floo-ios/floo_proxy.h>

static CGFloat const LHComposerMinimumHeight = 44.0;
static CGFloat const LHComposerTextMinimumHeight = 40.0;

@interface LHCardComposerTextView : UITextView
@property (nonatomic, strong) NSLayoutConstraint *composerHeightConstraint;
@property (nonatomic, weak) UIResponder *overrideNextResponder;
@property (nonatomic, copy) BOOL (^deleteAttachmentAtStart)(void);
@end

@implementation LHCardComposerTextView
- (UIResponder *)nextResponder {
    return self.overrideNextResponder ?: [super nextResponder];
}

- (void)deleteBackward {
    if (!self.markedTextRange && self.selectedRange.location == 0 && self.selectedRange.length == 0 &&
        self.deleteAttachmentAtStart && self.deleteAttachmentAtStart()) return;
    [super deleteBackward];
}

- (BOOL)canPerformAction:(SEL)action withSender:(id)sender {
    return self.overrideNextResponder ? NO : [super canPerformAction:action withSender:sender];
}
@end

@interface LHCardComposerAttachmentView : UIView
@property (nonatomic, copy) dispatch_block_t previewHandler;
@property (nonatomic, copy) dispatch_block_t movePreviousHandler;
@property (nonatomic, copy) dispatch_block_t moveNextHandler;
@end

@implementation LHCardComposerAttachmentView

- (BOOL)accessibilityMovePrevious {
    if (self.movePreviousHandler) self.movePreviousHandler();
    return YES;
}

- (BOOL)accessibilityMoveNext {
    if (self.moveNextHandler) self.moveNextHandler();
    return YES;
}

@end

@interface LHCardComposerView () <UITextViewDelegate, UIGestureRecognizerDelegate>
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIStackView *stackView;
@property (nonatomic, strong) LHCardAttachmentModel *draft;
@property (nonatomic, strong, readwrite) UITextView *activeTextView;
@property (nonatomic, assign, readwrite) CGFloat desiredHeight;
@property (nonatomic, strong) NSMapTable<UIView *, LHCardDraftItem *> *itemByView;
@property (nonatomic, strong) LHCardComposerTextView *pendingInsertionTextView;
@property (nonatomic, strong) NSNumber *pendingInsertionIndex;
- (BOOL)deleteAttachmentBeforeTextView:(UITextView *)textView;
@end

@implementation LHCardComposerView

@synthesize overrideNextResponder = _overrideNextResponder;

- (void)setOverrideNextResponder:(UIResponder *)overrideNextResponder {
    _overrideNextResponder = overrideNextResponder;
    if ([self.activeTextView isKindOfClass:[LHCardComposerTextView class]]) {
        ((LHCardComposerTextView *)self.activeTextView).overrideNextResponder = overrideNextResponder;
    }
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (self = [super initWithFrame:frame]) {
        self.layer.cornerRadius = 8;
        self.layer.borderWidth = 0.5;
        self.layer.borderColor = [UIColor lightGrayColor].CGColor;
        self.backgroundColor = UIColor.whiteColor;

        _scrollView = [UIScrollView new];
        _scrollView.translatesAutoresizingMaskIntoConstraints = NO;
        _scrollView.alwaysBounceVertical = NO;
        _scrollView.showsVerticalScrollIndicator = YES;
        [self addSubview:_scrollView];

        _stackView = [UIStackView new];
        _stackView.translatesAutoresizingMaskIntoConstraints = NO;
        _stackView.axis = UILayoutConstraintAxisVertical;
        _stackView.alignment = UIStackViewAlignmentLeading;
        _stackView.spacing = 4;
        [_scrollView addSubview:_stackView];

        [NSLayoutConstraint activateConstraints:@[
            [_scrollView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:4],
            [_scrollView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-4],
            [_scrollView.topAnchor constraintEqualToAnchor:self.topAnchor constant:2],
            [_scrollView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-2],
            [_stackView.leadingAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.leadingAnchor],
            [_stackView.trailingAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.trailingAnchor],
            [_stackView.topAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.topAnchor],
            [_stackView.bottomAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.bottomAnchor],
            [_stackView.widthAnchor constraintEqualToAnchor:_scrollView.frameLayoutGuide.widthAnchor]
        ]];
        UITapGestureRecognizer *insertionTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(attachmentTrailingSpaceTapped:)];
        insertionTap.delegate = self;
        insertionTap.cancelsTouchesInView = NO;
        [_scrollView addGestureRecognizer:insertionTap];
        [self reset];
    }
    return self;
}

- (NSUInteger)fileItemCount {
    [self syncTextItems];
    return self.draft.fileItemCount;
}

- (BOOL)hasAttachments {
    return self.fileItemCount > 0;
}

- (NSArray<LHCardDraftItem *> *)orderedItems {
    [self syncTextItems];
    return self.draft.normalizedItems;
}

- (NSArray<LHCardDraftItem *> *)draftItemsWithoutSync {
    return self.draft.normalizedItems;
}

- (void)setDraftItems:(NSArray<LHCardDraftItem *> *)items {
    NSMutableArray<LHCardDraftItem *> *restoredItems = [NSMutableArray array];
    for (LHCardDraftItem *item in items) {
        if ([item isKindOfClass:[LHCardDraftItem class]]) {
            [restoredItems addObject:[item copy]];
        }
    }
    if (restoredItems.count == 0) {
        [restoredItems addObject:[LHCardDraftItem textItemWithText:@""]];
    }
    self.draft.items = restoredItems.copy;

    NSUInteger focusIndex = restoredItems.count - 1;
    [self reloadBlocksFocusingIndex:focusIndex selection:NSMakeRange(NSUIntegerMax, 0)];
    if (restoredItems.lastObject.isFileItem) {
        [self positionCursorAfterAttachmentView:self.stackView.arrangedSubviews[focusIndex]];
    }
}

- (void)setPlainText:(NSString *)text {
    self.draft.items = @[[LHCardDraftItem textItemWithText:text ?: @""]];
    [self reloadBlocksFocusingIndex:0 selection:NSMakeRange(text.length, 0)];
}

- (void)appendTextAtCursor:(NSString *)text {
    if (text.length == 0) return;
    LHCardComposerTextView *textView = (LHCardComposerTextView *)self.activeTextView;
    if (!textView) {
        [self setPlainText:text];
        return;
    }
    NSRange range = textView.selectedRange;
    textView.text = [textView.text stringByReplacingCharactersInRange:range withString:text];
    textView.selectedRange = NSMakeRange(range.location + text.length, 0);
    [self textViewDidChange:textView];
}

- (void)notifyActiveTextChanged {
    if (self.activeTextView) {
        [self textViewDidChange:self.activeTextView];
    }
}

- (BOOL)insertDraftItemsAtCursor:(NSArray<LHCardDraftItem *> *)items {
    if (items.count == 0) return YES;
    [self syncTextItems];
    NSUInteger incomingFiles = [items indexesOfObjectsPassingTest:^BOOL(LHCardDraftItem *item, NSUInteger idx, BOOL *stop) {
        return item.isFileItem;
    }].count;
    if (self.draft.fileItemCount + incomingFiles > 10) return NO;
    [self materializePendingInsertion];

    NSUInteger activeIndex = [self indexForView:self.activeTextView];
    if (activeIndex == NSNotFound) activeIndex = self.draft.items.count;
    LHCardDraftItem *activeItem = activeIndex < self.draft.items.count ? self.draft.items[activeIndex] : nil;
    NSString *text = activeItem.kind == LHCardDraftItemKindText ? activeItem.text ?: @"" : @"";
    NSRange selection = self.activeTextView ? self.activeTextView.selectedRange : NSMakeRange(text.length, 0);
    selection.location = MIN(selection.location, text.length);
    selection.length = MIN(selection.length, text.length - selection.location);
    NSString *before = [text substringToIndex:selection.location];
    NSString *after = [text substringFromIndex:NSMaxRange(selection)];

    NSMutableArray *updated = [NSMutableArray arrayWithArray:self.draft.items ?: @[]];
    if (activeIndex < updated.count) [updated removeObjectAtIndex:activeIndex];
    NSMutableArray *replacement = [NSMutableArray array];
    if (before.length > 0) [replacement addObject:[LHCardDraftItem textItemWithText:before]];
    [replacement addObjectsFromArray:items];
    if (after.length > 0) [replacement addObject:[LHCardDraftItem textItemWithText:after]];
    NSIndexSet *indexes = [NSIndexSet indexSetWithIndexesInRange:NSMakeRange(MIN(activeIndex, updated.count), replacement.count)];
    [updated insertObjects:replacement atIndexes:indexes];
    NSIndexSet *emptyTextIndexes = [updated indexesOfObjectsPassingTest:^BOOL(LHCardDraftItem *item, NSUInteger index, BOOL *stop) {
        return item.kind == LHCardDraftItemKindText && item.text.length == 0;
    }];
    [updated removeObjectsAtIndexes:emptyTextIndexes];
    self.draft.items = updated.copy;
    NSUInteger focusIndex = [updated indexOfObjectIdenticalTo:items.lastObject];
    [self reloadBlocksFocusingIndex:focusIndex selection:NSMakeRange(NSUIntegerMax, 0)];
    if (items.lastObject.isFileItem && focusIndex != NSNotFound) {
        [self positionCursorAfterAttachmentView:self.stackView.arrangedSubviews[focusIndex]];
    }
    return YES;
}

- (void)reset {
    self.draft = [LHCardAttachmentModel new];
    self.draft.items = @[[LHCardDraftItem textItemWithText:@""]];
    [self reloadBlocksFocusingIndex:0 selection:NSMakeRange(0, 0)];
}

- (void)syncTextItems {
    for (UIView *view in self.stackView.arrangedSubviews) {
        LHCardDraftItem *item = [self.itemByView objectForKey:view];
        if (item.kind == LHCardDraftItemKindText && [view isKindOfClass:[UITextView class]]) {
            item.text = ((UITextView *)view).text ?: @"";
        }
    }
}

- (NSUInteger)indexForView:(UIView *)view {
    if (!view) return NSNotFound;
    NSUInteger index = [self.stackView.arrangedSubviews indexOfObject:view];
    return index == NSNotFound ? NSNotFound : index;
}

- (void)reloadBlocksFocusingIndex:(NSUInteger)focusIndex selection:(NSRange)selection {
    BOOL restoreFirstResponder = self.activeTextView.isFirstResponder;
    [self.pendingInsertionTextView removeFromSuperview];
    self.pendingInsertionTextView = nil;
    self.pendingInsertionIndex = nil;
    for (UIView *view in self.stackView.arrangedSubviews.copy) {
        [self.stackView removeArrangedSubview:view];
        [view removeFromSuperview];
    }
    self.itemByView = [NSMapTable weakToStrongObjectsMapTable];
    self.activeTextView = nil;

    [self.draft.items enumerateObjectsUsingBlock:^(LHCardDraftItem *item, NSUInteger idx, BOOL *stop) {
        UIView *block = item.kind == LHCardDraftItemKindText
            ? [self textBlockForItem:item]
            : [self attachmentBlockForItem:item];
        [self.stackView addArrangedSubview:block];
        if (item.kind == LHCardDraftItemKindText) {
            [block.widthAnchor constraintEqualToAnchor:self.stackView.widthAnchor].active = YES;
        } else {
            [block.widthAnchor constraintLessThanOrEqualToAnchor:self.stackView.widthAnchor constant:-32].active = YES;
        }
        [self.itemByView setObject:item forKey:block];
        if (idx == focusIndex && [block isKindOfClass:[UITextView class]]) {
            self.activeTextView = (UITextView *)block;
        }
    }];
    if (!self.activeTextView) {
        for (UIView *view in self.stackView.arrangedSubviews.reverseObjectEnumerator) {
            if ([view isKindOfClass:[UITextView class]]) {
                self.activeTextView = (UITextView *)view;
                break;
            }
        }
    }
    NSUInteger length = self.activeTextView.text.length;
    NSUInteger location = selection.location == NSUIntegerMax ? length : MIN(selection.location, length);
    self.activeTextView.selectedRange = NSMakeRange(location, MIN(selection.length, length - location));
    [self updateDesiredHeight];
    if (restoreFirstResponder) [self.activeTextView becomeFirstResponder];
    if (self.contentDidChange) self.contentDidChange(self);
}

- (LHCardComposerTextView *)textBlockForItem:(LHCardDraftItem *)item {
    LHCardComposerTextView *textView = [LHCardComposerTextView new];
    textView.translatesAutoresizingMaskIntoConstraints = NO;
    textView.backgroundColor = UIColor.clearColor;
    textView.font = [UIFont systemFontOfSize:16];
    textView.text = item.text ?: @"";
    textView.delegate = self;
    __weak typeof(self) weakSelf = self;
    __weak LHCardComposerTextView *weakTextView = textView;
    textView.deleteAttachmentAtStart = ^BOOL {
        return [weakSelf deleteAttachmentBeforeTextView:weakTextView];
    };
    textView.scrollEnabled = NO;
    textView.textContainerInset = UIEdgeInsetsMake(8, 6, 8, 6);
    textView.composerHeightConstraint = [textView.heightAnchor constraintEqualToConstant:LHComposerTextMinimumHeight];
    textView.composerHeightConstraint.active = YES;
    return textView;
}

- (LHCardComposerAttachmentView *)attachmentBlockForItem:(LHCardDraftItem *)item {
    BOOL visual = item.kind == LHCardDraftItemKindImage || item.kind == LHCardDraftItemKindVideo;
    CGFloat height = visual ? 76 : 56;
    LHCardComposerAttachmentView *container = [LHCardComposerAttachmentView new];
    container.translatesAutoresizingMaskIntoConstraints = NO;
    container.backgroundColor = [UIColor colorWithWhite:0.96 alpha:1];
    container.layer.cornerRadius = 8;
    container.layer.masksToBounds = YES;
    [container.heightAnchor constraintEqualToConstant:height].active = YES;
    container.isAccessibilityElement = YES;

    UIImageView *icon = [UIImageView new];
    icon.translatesAutoresizingMaskIntoConstraints = NO;
    icon.contentMode = visual ? UIViewContentModeScaleAspectFill : UIViewContentModeCenter;
    icon.clipsToBounds = YES;
    UIImage *image = item.image;
    if (!image && item.thumbnailPath.length) image = [UIImage imageWithContentsOfFile:item.thumbnailPath];
    if (!image && visual && item.localPath.length) image = [UIImage imageWithContentsOfFile:item.localPath];
    if (item.kind == LHCardDraftItemKindVoice) {
        UIImage *wave3 = [UIImage imageNamed:@"right-3"];
        icon.image = wave3;
    } else if (item.kind == LHCardDraftItemKindFile) {
        icon.image = [UIImage systemImageNamed:@"doc.fill"] ?: [UIImage imageNamed:@"file"];
        icon.tintColor = [UIColor lh_colorWithHex:0x0079F4];
    } else {
        if (!image) image = [BMXCardItem defaultPlaceholderImage];
        icon.image = image;
    }
    [container addSubview:icon];

    UIImageView *playIcon = nil;
    if (item.kind == LHCardDraftItemKindVideo) {
        playIcon = [UIImageView new];
        playIcon.translatesAutoresizingMaskIntoConstraints = NO;
        playIcon.tintColor = UIColor.whiteColor;
        if (@available(iOS 13.0, *)) {
            playIcon.image = [UIImage systemImageNamed:@"play.circle.fill"];
        }
        [icon addSubview:playIcon];
    }

    UILabel *label = [UILabel new];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    label.textColor = [UIColor colorWithWhite:0.18 alpha:1];
    label.lineBreakMode = NSLineBreakByTruncatingMiddle;
    label.hidden = visual;
    [label setContentHuggingPriority:UILayoutPriorityDefaultHigh forAxis:UILayoutConstraintAxisHorizontal];
    if (item.kind == LHCardDraftItemKindVoice) {
        label.text = item.duration > 0
            ? [NSString stringWithFormat:@"  %ld s", (long)item.duration]
            : @"  0 s";
    } else {
        label.text = item.displayName.length ? [self abbreviatedAttachmentName:item.displayName] : NSLocalizedString(@"Card_attachment", @"附件");
    }
    [container addSubview:label];

    [NSLayoutConstraint activateConstraints:@[
        [icon.leadingAnchor constraintEqualToAnchor:container.leadingAnchor constant:4],
        [icon.topAnchor constraintEqualToAnchor:container.topAnchor constant:4],
        [icon.bottomAnchor constraintEqualToAnchor:container.bottomAnchor constant:-4],
        [icon.widthAnchor constraintEqualToConstant:visual ? 68 : 48],
        [label.leadingAnchor constraintEqualToAnchor:icon.trailingAnchor constant:10],
        [label.centerYAnchor constraintEqualToAnchor:container.centerYAnchor],
        [(visual ? icon.trailingAnchor : label.trailingAnchor) constraintEqualToAnchor:container.trailingAnchor constant:-6]
    ]];
    if (playIcon) {
        [NSLayoutConstraint activateConstraints:@[
            [playIcon.centerXAnchor constraintEqualToAnchor:icon.centerXAnchor],
            [playIcon.centerYAnchor constraintEqualToAnchor:icon.centerYAnchor],
            [playIcon.widthAnchor constraintEqualToConstant:28],
            [playIcon.heightAnchor constraintEqualToConstant:28]
        ]];
    }

    __weak typeof(self) weakSelf = self;
    __weak LHCardComposerAttachmentView *weakContainer = container;
    container.previewHandler = ^{ if (weakSelf.previewItem) weakSelf.previewItem(item); };
    container.movePreviousHandler = ^{ [weakSelf moveAttachmentView:weakContainer offset:-1]; };
    container.moveNextHandler = ^{ [weakSelf moveAttachmentView:weakContainer offset:1]; };

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(attachmentTapped:)];
    tap.delegate = self;
    [container addGestureRecognizer:tap];
    UILongPressGestureRecognizer *longPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(attachmentLongPressed:)];
    longPress.delegate = self;
    [container addGestureRecognizer:longPress];

    NSString *type = [self accessibilityTypeForItem:item];
    container.accessibilityLabel = item.displayName.length
        ? [NSString stringWithFormat:@"%@, %@", type, item.displayName]
        : type;
    container.accessibilityHint = NSLocalizedString(@"Attachment_preview_hint", @"双击预览，长按拖动排序");
    container.accessibilityCustomActions = @[
        [[UIAccessibilityCustomAction alloc] initWithName:NSLocalizedString(@"Move_attachment_forward", @"向前移动") target:container selector:@selector(accessibilityMovePrevious)],
        [[UIAccessibilityCustomAction alloc] initWithName:NSLocalizedString(@"Move_attachment_backward", @"向后移动") target:container selector:@selector(accessibilityMoveNext)]
    ];
    return container;
}

- (NSString *)abbreviatedAttachmentName:(NSString *)name {
    NSString *extension = name.pathExtension;
    NSString *basename = extension.length > 0 ? name.stringByDeletingPathExtension : name;
    NSMutableArray<NSString *> *characters = [NSMutableArray array];
    [basename enumerateSubstringsInRange:NSMakeRange(0, basename.length)
                                options:NSStringEnumerationByComposedCharacterSequences
                             usingBlock:^(NSString *substring, NSRange substringRange, NSRange enclosingRange, BOOL *stop) {
        [characters addObject:substring];
    }];
    if (characters.count <= 15) return name;
    NSString *prefix = [[characters subarrayWithRange:NSMakeRange(0, 9)] componentsJoinedByString:@""];
    NSString *suffix = [[characters subarrayWithRange:NSMakeRange(characters.count - 3, 3)] componentsJoinedByString:@""];
    NSString *shortName = [NSString stringWithFormat:@"%@…%@", prefix, suffix];
    return extension.length > 0 ? [shortName stringByAppendingPathExtension:extension] : shortName;
}

- (void)attachmentTrailingSpaceTapped:(UITapGestureRecognizer *)gesture {
    CGPoint point = [gesture locationInView:self.stackView];
    for (UIView *view in self.stackView.arrangedSubviews) {
        if (![view isKindOfClass:[LHCardComposerAttachmentView class]]) continue;
        CGRect frame = view.frame;
        if (point.y < CGRectGetMinY(frame) || point.y > CGRectGetMaxY(frame) || point.x <= CGRectGetMaxX(frame)) continue;
        [self syncTextItems];
        [self positionCursorAfterAttachmentView:view];
        return;
    }
}

- (void)positionCursorAfterAttachmentView:(UIView *)view {
    [self.pendingInsertionTextView removeFromSuperview];
    self.pendingInsertionIndex = @([self indexForView:view] + 1);
    self.pendingInsertionTextView = [self textBlockForItem:[LHCardDraftItem textItemWithText:@""]];
    self.pendingInsertionTextView.textContainerInset = UIEdgeInsetsMake(8, 0, 8, 0);
    self.pendingInsertionTextView.textContainer.lineFragmentPadding = 0;
    [self.stackView addSubview:self.pendingInsertionTextView];
    [NSLayoutConstraint activateConstraints:@[
        [self.pendingInsertionTextView.leadingAnchor constraintEqualToAnchor:view.trailingAnchor],
        [self.pendingInsertionTextView.trailingAnchor constraintEqualToAnchor:self.stackView.trailingAnchor],
        [self.pendingInsertionTextView.centerYAnchor constraintEqualToAnchor:view.centerYAnchor]
    ]];
    self.activeTextView = self.pendingInsertionTextView;
    [self.activeTextView becomeFirstResponder];
    if (self.contentDidChange) self.contentDidChange(self);
}

- (void)positionCursorBeforeAttachmentView:(UIView *)view {
    [self.pendingInsertionTextView removeFromSuperview];
    self.pendingInsertionIndex = @([self indexForView:view]);
    self.pendingInsertionTextView = [self textBlockForItem:[LHCardDraftItem textItemWithText:@""]];
    self.pendingInsertionTextView.textContainerInset = UIEdgeInsetsMake(8, 0, 8, 0);
    self.pendingInsertionTextView.textContainer.lineFragmentPadding = 0;
    [self.stackView addSubview:self.pendingInsertionTextView];
    [NSLayoutConstraint activateConstraints:@[
        [self.pendingInsertionTextView.leadingAnchor constraintEqualToAnchor:view.leadingAnchor],
        [self.pendingInsertionTextView.widthAnchor constraintEqualToConstant:4],
        [self.pendingInsertionTextView.centerYAnchor constraintEqualToAnchor:view.centerYAnchor]
    ]];
    self.activeTextView = self.pendingInsertionTextView;
    [self.activeTextView becomeFirstResponder];
    if (self.contentDidChange) self.contentDidChange(self);
}

- (void)materializePendingInsertion {
    if (!self.pendingInsertionIndex) return;
    NSUInteger index = MIN(self.pendingInsertionIndex.unsignedIntegerValue, self.draft.items.count);
    NSString *text = self.pendingInsertionTextView.text ?: @"";
    NSRange selection = self.pendingInsertionTextView.selectedRange;
    NSMutableArray<LHCardDraftItem *> *items = [self.draft.items mutableCopy];
    if (index < items.count && items[index].kind == LHCardDraftItemKindText) {
        items[index].text = [text stringByAppendingString:items[index].text ?: @""];
    } else {
        [items insertObject:[LHCardDraftItem textItemWithText:text] atIndex:index];
    }
    self.draft.items = items.copy;
    [self reloadBlocksFocusingIndex:index selection:selection];
}

- (NSString *)accessibilityTypeForItem:(LHCardDraftItem *)item {
    switch (item.kind) {
        case LHCardDraftItemKindImage: return NSLocalizedString(@"Image", @"图片");
        case LHCardDraftItemKindVoice: return NSLocalizedString(@"Voice", @"语音");
        case LHCardDraftItemKindVideo: return NSLocalizedString(@"Video", @"视频");
        case LHCardDraftItemKindFile: return NSLocalizedString(@"File", @"文件");
        default: return NSLocalizedString(@"Card_attachment", @"附件");
    }
}

- (void)removeAttachmentView:(UIView *)view {
    [self syncTextItems];
    NSUInteger index = [self indexForView:view];
    if (index == NSNotFound) return;
    NSMutableArray<LHCardDraftItem *> *items = [self.draft.items mutableCopy];
    [items removeObjectAtIndex:index];
    // Keep the insertion boundary while removing empty editor-only blocks.
    NSUInteger boundary = 0;
    NSMutableArray<LHCardDraftItem *> *remaining = [NSMutableArray array];
    for (NSUInteger i = 0; i < items.count; i++) {
        LHCardDraftItem *item = items[i];
        if (item.kind == LHCardDraftItemKindText && item.text.length == 0) continue;
        [remaining addObject:item];
        if (i < index) boundary++;
    }
    if (remaining.count == 0) {
        [self reset];
        [self.activeTextView becomeFirstResponder];
        return;
    }
    NSUInteger cursor = 0;
    if (boundary > 0 && remaining[boundary - 1].kind == LHCardDraftItemKindText) {
        LHCardDraftItem *previous = remaining[boundary - 1];
        cursor = previous.text.length;
        if (boundary < remaining.count && remaining[boundary].kind == LHCardDraftItemKindText) {
            previous.text = [previous.text stringByAppendingString:remaining[boundary].text ?: @""];
            [remaining removeObjectAtIndex:boundary];
        }
    }
    self.draft.items = remaining.copy;
    NSUInteger focus = boundary > 0 ? boundary - 1 : 0;
    [self reloadBlocksFocusingIndex:focus selection:NSMakeRange(cursor, 0)];
    if (remaining[focus].isFileItem) {
        UIView *attachment = self.stackView.arrangedSubviews[focus];
        if (boundary > 0) [self positionCursorAfterAttachmentView:attachment];
        else [self positionCursorBeforeAttachmentView:attachment];
    } else {
        [self.activeTextView becomeFirstResponder];
    }
}

- (void)moveAttachmentView:(UIView *)view offset:(NSInteger)offset {
    [self syncTextItems];
    LHCardDraftItem *focusedItem = [self.itemByView objectForKey:self.activeTextView];
    NSRange selection = self.activeTextView.selectedRange;
    NSUInteger source = [self indexForView:view];
    if (source == NSNotFound) return;
    NSInteger targetValue = (NSInteger)source + offset;
    if (targetValue < 0 || targetValue >= (NSInteger)self.draft.items.count) return;
    [self.draft moveItemAtIndex:source toIndex:(NSUInteger)targetValue];
    NSUInteger focusIndex = [self.draft.items indexOfObjectIdenticalTo:focusedItem];
    [self reloadBlocksFocusingIndex:focusIndex selection:selection];
}

- (void)attachmentTapped:(UITapGestureRecognizer *)gesture {
    LHCardComposerAttachmentView *view = (LHCardComposerAttachmentView *)gesture.view;
    if (view.previewHandler) view.previewHandler();
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch {
    if (gestureRecognizer.view == self.scrollView) {
        if (self.pendingInsertionTextView && [touch.view isDescendantOfView:self.pendingInsertionTextView]) return NO;
        CGPoint point = [touch locationInView:self.stackView];
        for (UIView *view in self.stackView.arrangedSubviews) {
            if ([view isKindOfClass:[LHCardComposerAttachmentView class]] &&
                point.y >= CGRectGetMinY(view.frame) && point.y <= CGRectGetMaxY(view.frame) &&
                point.x > CGRectGetMaxX(view.frame)) return YES;
        }
        return NO;
    }
    return ![touch.view isKindOfClass:[UIControl class]];
}

- (void)attachmentLongPressed:(UILongPressGestureRecognizer *)gesture {
    UIView *view = gesture.view;
    if (gesture.state == UIGestureRecognizerStateBegan) {
        [UIView animateWithDuration:0.15 animations:^{
            view.alpha = 0.65;
            view.transform = CGAffineTransformMakeScale(1.02, 1.02);
        }];
    } else if (gesture.state == UIGestureRecognizerStateEnded) {
        CGPoint point = [gesture locationInView:self.stackView];
        NSUInteger source = [self indexForView:view];
        __block NSUInteger target = source;
        [self.stackView.arrangedSubviews enumerateObjectsUsingBlock:^(UIView *candidate, NSUInteger idx, BOOL *stop) {
            if (point.y < CGRectGetMidY(candidate.frame)) {
                target = idx;
                *stop = YES;
            } else {
                target = idx;
            }
        }];
        view.alpha = 1;
        view.transform = CGAffineTransformIdentity;
        if (source != NSNotFound && target != source) {
            [self syncTextItems];
            LHCardDraftItem *focusedItem = [self.itemByView objectForKey:self.activeTextView];
            NSRange selection = self.activeTextView.selectedRange;
            [self.draft moveItemAtIndex:source toIndex:target];
            NSUInteger focusIndex = [self.draft.items indexOfObjectIdenticalTo:focusedItem];
            [self reloadBlocksFocusingIndex:focusIndex selection:selection];
        }
    } else if (gesture.state == UIGestureRecognizerStateCancelled || gesture.state == UIGestureRecognizerStateFailed) {
        view.alpha = 1;
        view.transform = CGAffineTransformIdentity;
    }
}

- (void)textViewDidBeginEditing:(UITextView *)textView {
    if (self.pendingInsertionTextView && textView != self.pendingInsertionTextView) {
        [self.pendingInsertionTextView removeFromSuperview];
        self.pendingInsertionTextView = nil;
        self.pendingInsertionIndex = nil;
    }
    self.activeTextView = textView;
    if ([textView isKindOfClass:[LHCardComposerTextView class]]) {
        ((LHCardComposerTextView *)textView).overrideNextResponder = self.overrideNextResponder;
    }
    if (self.didBeginEditing) self.didBeginEditing(textView);
}

- (void)textViewDidEndEditing:(UITextView *)textView {
    if (self.didEndEditing) self.didEndEditing(textView);
}

- (void)textViewDidChange:(UITextView *)textView {
    if (textView == self.pendingInsertionTextView) {
        if (textView.text.length > 0 && !textView.markedTextRange) [self materializePendingInsertion];
        return;
    }
    LHCardDraftItem *item = [self.itemByView objectForKey:textView];
    item.text = textView.text ?: @"";
    if (item.text.length == 0 && !textView.markedTextRange && self.draft.items.count > 1) {
        NSUInteger index = [self indexForView:textView];
        if (index != NSNotFound && ((index > 0 && self.draft.items[index - 1].isFileItem) ||
            (index + 1 < self.draft.items.count && self.draft.items[index + 1].isFileItem))) {
            NSMutableArray *items = [self.draft.items mutableCopy];
            [items removeObjectAtIndex:index];
            self.draft.items = items.copy;
            NSUInteger attachmentIndex = index > 0 && self.draft.items[index - 1].isFileItem ? index - 1 : index;
            [self reloadBlocksFocusingIndex:attachmentIndex selection:NSMakeRange(0, 0)];
            UIView *attachment = self.stackView.arrangedSubviews[attachmentIndex];
            if (attachmentIndex < index) [self positionCursorAfterAttachmentView:attachment];
            else [self positionCursorBeforeAttachmentView:attachment];
            return;
        }
    }
    [self updateTextViewHeight:(LHCardComposerTextView *)textView];
    [self updateDesiredHeight];
    if (self.contentDidChange) self.contentDidChange(self);
}

- (BOOL)textView:(UITextView *)textView shouldChangeTextInRange:(NSRange)range replacementText:(NSString *)text {
    if (self.shouldChangeText && !self.shouldChangeText(textView, range, text)) return NO;
    if (textView == self.pendingInsertionTextView) return YES;
    return YES;
}

- (BOOL)deleteAttachmentBeforeTextView:(UITextView *)textView {
    if (!textView) return NO;
    [self syncTextItems];
    NSUInteger index = textView == self.pendingInsertionTextView
        ? self.pendingInsertionIndex.unsignedIntegerValue : [self indexForView:textView];
    if (index == NSNotFound || index == 0 || index > self.draft.items.count) return NO;
    if (self.draft.items[index - 1].isFileItem) {
        [self removeAttachmentView:self.stackView.arrangedSubviews[index - 1]];
        return YES;
    }
    if (textView != self.pendingInsertionTextView && index < self.draft.items.count) {
        NSMutableArray<LHCardDraftItem *> *items = [self.draft.items mutableCopy];
        LHCardDraftItem *previous = items[index - 1];
        NSUInteger cursor = previous.text.length;
        previous.text = [previous.text stringByAppendingString:items[index].text ?: @""];
        [items removeObjectAtIndex:index];
        self.draft.items = items.copy;
        [self reloadBlocksFocusingIndex:index - 1 selection:NSMakeRange(cursor, 0)];
        [self.activeTextView becomeFirstResponder];
        return YES;
    }
    return NO;
}

- (void)updateTextViewHeight:(LHCardComposerTextView *)textView {
    CGFloat width = CGRectGetWidth(textView.bounds);
    if (width <= 0) width = MAX(CGRectGetWidth(self.bounds) - 8, 44);
    CGSize size = [textView sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)];
    textView.composerHeightConstraint.constant = MAX(LHComposerTextMinimumHeight, ceil(size.height));
}

- (void)updateDesiredHeight {
    for (UIView *view in self.stackView.arrangedSubviews) {
        if ([view isKindOfClass:[LHCardComposerTextView class]]) {
            [self updateTextViewHeight:(LHCardComposerTextView *)view];
        }
    }
    CGFloat fitting = [self.stackView systemLayoutSizeFittingSize:UILayoutFittingCompressedSize].height + 4;
    CGFloat maximum = UIScreen.mainScreen.bounds.size.height * 0.4;
    self.desiredHeight = MIN(MAX(fitting, LHComposerMinimumHeight), maximum);
    self.scrollView.scrollEnabled = fitting > maximum;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [self updateDesiredHeight];
}

@end
