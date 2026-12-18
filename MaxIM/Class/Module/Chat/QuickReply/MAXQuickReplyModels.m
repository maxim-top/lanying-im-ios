#import "MAXQuickReplyModels.h"

// ---------------------------------------------------------------------------
#pragma mark - MAXQuickReplyItem

@implementation MAXQuickReplyItem

+ (instancetype)itemWithTitle:(NSString *)title content:(NSString *)content {
    MAXQuickReplyItem *item = [[MAXQuickReplyItem alloc] init];
    item.title = title ?: @"";
    item.content = content ?: @"";
    item.group = @"";
    return item;
}

- (instancetype)initWithCoder:(NSCoder *)coder {
    self = [super init];
    if (self) {
        _serverId = [coder decodeObjectForKey:@"serverId"];
        _title    = [coder decodeObjectForKey:@"title"] ?: @"";
        _content  = [coder decodeObjectForKey:@"content"] ?: @"";
        _group    = [coder decodeObjectForKey:@"group"] ?: @"";
    }
    return self;
}

- (void)encodeWithCoder:(NSCoder *)coder {
    [coder encodeObject:_serverId forKey:@"serverId"];
    [coder encodeObject:_title   forKey:@"title"];
    [coder encodeObject:_content forKey:@"content"];
    [coder encodeObject:_group   forKey:@"group"];
}

@end

// ---------------------------------------------------------------------------
#pragma mark - MAXQuickReplyGroup

@implementation MAXQuickReplyGroup

+ (instancetype)groupWithName:(NSString *)name {
    MAXQuickReplyGroup *group = [[MAXQuickReplyGroup alloc] init];
    group.identifier = [[NSUUID UUID] UUIDString];
    group.name = name ?: @"";
    group.items = [NSMutableArray array];
    return group;
}

- (instancetype)initWithCoder:(NSCoder *)coder {
    self = [super init];
    if (self) {
        _identifier = [coder decodeObjectForKey:@"identifier"] ?: [[NSUUID UUID] UUIDString];
        _name       = [coder decodeObjectForKey:@"name"] ?: @"";
        NSArray *items = [coder decodeObjectForKey:@"items"];
        _items      = items ? [items mutableCopy] : [NSMutableArray array];
    }
    return self;
}

- (void)encodeWithCoder:(NSCoder *)coder {
    [coder encodeObject:_identifier forKey:@"identifier"];
    [coder encodeObject:_name       forKey:@"name"];
    [coder encodeObject:_items      forKey:@"items"];
}

@end

// ---------------------------------------------------------------------------
#pragma mark - MAXQuickReplyStore

@implementation MAXQuickReplyStore

- (instancetype)init {
    self = [super init];
    if (self) {
        _groups = [NSMutableArray array];
    }
    return self;
}

- (instancetype)initWithCoder:(NSCoder *)coder {
    self = [super init];
    if (self) {
        NSArray *groups = [coder decodeObjectForKey:@"groups"];
        _groups = groups ? [groups mutableCopy] : [NSMutableArray array];
    }
    return self;
}

- (void)encodeWithCoder:(NSCoder *)coder {
    [coder encodeObject:_groups forKey:@"groups"];
}

- (MAXQuickReplyStore *)normalizedStore {
    NSMutableArray *cleaned = [NSMutableArray array];
    for (MAXQuickReplyGroup *g in self.groups) {
        if (g.name.length > 0) {
            g.items = g.items ? [g.items mutableCopy] : [NSMutableArray array];
            [cleaned addObject:g];
        }
    }
    self.groups = cleaned;
    return self;
}

@end

// ---------------------------------------------------------------------------
#pragma mark - MAXQuickReplyCSVSerializer

@implementation MAXQuickReplyCSVSerializer

+ (NSString *)CSVStringFromStore:(MAXQuickReplyStore *)store {
    NSMutableString *csv = [NSMutableString stringWithString:@"group,content\n"];
    for (MAXQuickReplyGroup *group in store.groups) {
        for (MAXQuickReplyItem *item in group.items) {
            NSString *groupField   = [self p_escapeCSVField:group.name];
            NSString *contentField = [self p_escapeCSVField:item.content];
            [csv appendFormat:@"%@,%@\n", groupField, contentField];
        }
    }
    return [csv copy];
}

+ (nullable MAXQuickReplyStore *)storeFromCSVString:(NSString *)csv error:(NSError **)error {
    NSArray<NSArray<NSString *> *> *records = [self p_parseCSVRecords:csv ?: @""];
    if (records.count < 2) {
        if (error) {
            *error = [NSError errorWithDomain:@"MAXQuickReplyCSV" code:1
                                     userInfo:@{NSLocalizedDescriptionKey: @"CSV 格式错误"}];
        }
        return nil;
    }

    MAXQuickReplyStore *store = [[MAXQuickReplyStore alloc] init];
    NSMutableDictionary<NSString *, MAXQuickReplyGroup *> *groupMap = [NSMutableDictionary dictionary];

    // skip header line
    for (NSInteger i = 1; i < records.count; i++) {
        NSArray<NSString *> *fields = records[i];
        if (fields.count < 2) continue;

        NSString *groupName = fields[0];
        NSString *content   = fields[1];
        if (content.length == 0) continue;

        MAXQuickReplyGroup *group = groupMap[groupName];
        if (!group) {
            group = [MAXQuickReplyGroup groupWithName:groupName];
            groupMap[groupName] = group;
            [store.groups addObject:group];
        }
        MAXQuickReplyItem *item = [MAXQuickReplyItem itemWithTitle:content content:content];
        item.group = groupName;
        [group.items addObject:item];
    }
    return store;
}

+ (NSString *)p_escapeCSVField:(NSString *)field {
    field = field ?: @"";
    if ([field containsString:@","] || [field containsString:@"\""] || [field containsString:@"\n"] || [field containsString:@"\r"]) {
        NSString *escaped = [field stringByReplacingOccurrencesOfString:@"\"" withString:@"\"\""];
        return [NSString stringWithFormat:@"\"%@\"", escaped];
    }
    return field;
}

+ (NSArray<NSArray<NSString *> *> *)p_parseCSVRecords:(NSString *)csv {
    NSMutableArray<NSArray<NSString *> *> *records = [NSMutableArray array];
    NSMutableArray<NSString *> *fields = [NSMutableArray array];
    NSMutableString *field = [NSMutableString string];
    BOOL inQuotes = NO;
    BOOL fieldStarted = NO;
    NSUInteger len = csv.length;

    for (NSUInteger i = 0; i < len; i++) {
        unichar c = [csv characterAtIndex:i];
        if (inQuotes) {
            if (c == '"') {
                if (i + 1 < len && [csv characterAtIndex:i + 1] == '"') {
                    [field appendString:@"\""];
                    i++;
                } else {
                    inQuotes = NO;
                }
            } else {
                [field appendFormat:@"%C", c];
            }
            continue;
        }

        if (c == '"' && !fieldStarted) {
            inQuotes = YES;
            fieldStarted = YES;
        } else if (c == ',') {
            [fields addObject:[field copy]];
            [field setString:@""];
            fieldStarted = NO;
        } else if (c == '\n' || c == '\r') {
            [fields addObject:[field copy]];
            if (![self p_isEmptyCSVRecord:fields]) {
                [records addObject:[fields copy]];
            }
            [fields removeAllObjects];
            [field setString:@""];
            fieldStarted = NO;
            if (c == '\r' && i + 1 < len && [csv characterAtIndex:i + 1] == '\n') {
                i++;
            }
        } else {
            [field appendFormat:@"%C", c];
            fieldStarted = YES;
        }
    }

    if (field.length > 0 || fields.count > 0 || fieldStarted) {
        [fields addObject:[field copy]];
        if (![self p_isEmptyCSVRecord:fields]) {
            [records addObject:[fields copy]];
        }
    }
    return [records copy];
}

+ (BOOL)p_isEmptyCSVRecord:(NSArray<NSString *> *)fields {
    for (NSString *field in fields) {
        if (field.length > 0) {
            return NO;
        }
    }
    return YES;
}

@end
