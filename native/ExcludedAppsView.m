#import "ExcludedAppsView.h"

@interface ExcludedAppsView () <NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate>
@end

@implementation ExcludedAppsView {
    NSSearchField *_filter;
    NSTableView *_table;
    NSArray<NSString *> *_sorted;
    NSArray<NSString *> *_visible;
}

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.orientation = NSUserInterfaceLayoutOrientationVertical;
    self.alignment = NSLayoutAttributeLeading;
    self.spacing = 6;
    _filter = [NSSearchField new];
    _filter.placeholderString = @"Filter apps to exclude";
    _filter.delegate = self;
    [_filter setAccessibilityLabel:@"Filter apps to exclude"];
    [self addArrangedSubview:_filter];
    _table = [NSTableView new];
    _table.headerView = nil;
    _table.rowHeight = 24;
    _table.style = NSTableViewStylePlain;
    _table.selectionHighlightStyle = NSTableViewSelectionHighlightStyleNone;
    NSTableColumn *column = [[NSTableColumn alloc] initWithIdentifier:@"app"];
    column.width = 248;
    [_table addTableColumn:column];
    _table.columnAutoresizingStyle = NSTableViewLastColumnOnlyAutoresizingStyle;
    _table.delegate = self;
    _table.dataSource = self;
    [_table setAccessibilityLabel:@"Check apps to exclude from launcher results"];
    NSScrollView *scroll = [NSScrollView new];
    scroll.hasVerticalScroller = YES;
    scroll.autohidesScrollers = YES;
    scroll.borderType = NSBezelBorder;
    scroll.documentView = _table;
    [self addArrangedSubview:scroll];
    [NSLayoutConstraint activateConstraints:@[
        [scroll.heightAnchor constraintGreaterThanOrEqualToConstant:120],
        [scroll.widthAnchor constraintEqualToAnchor:self.widthAnchor],
        [_filter.widthAnchor constraintEqualToAnchor:scroll.widthAnchor],
    ]];
    return self;
}

- (void)setAppPaths:(NSArray<NSString *> *)paths {
    _appPaths = [paths copy];
    [self rebuild];
}

- (void)setExcludedPaths:(NSSet<NSString *> *)paths {
    _excludedPaths = [paths copy];
    _filter.stringValue = @"";
    [self rebuild];
}

- (void)rebuild {
    NSMutableSet *all = [NSMutableSet setWithArray:_appPaths ?: @[]];
    if (_excludedPaths) [all unionSet:_excludedPaths]; // Keep missing apps available to unhide.
    _sorted = [all.allObjects sortedArrayUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        NSComparisonResult order = [a.lastPathComponent localizedStandardCompare:b.lastPathComponent];
        return order == NSOrderedSame ? [a compare:b] : order;
    }];
    [self filter];
}

- (void)filter {
    NSString *query = _filter.stringValue;
    if (query.length) {
        _visible = [_sorted filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:
            ^BOOL(NSString *path, NSDictionary *__unused bindings) {
                return [path.lastPathComponent.stringByDeletingPathExtension localizedCaseInsensitiveContainsString:query];
            }]];
    } else {
        _visible = _sorted;
    }
    [_table reloadData];
}

- (void)controlTextDidChange:(NSNotification *__unused)note { [self filter]; }

- (NSInteger)numberOfRowsInTableView:(NSTableView *__unused)table { return _visible.count; }

- (NSView *)tableView:(NSTableView *)table viewForTableColumn:(NSTableColumn *__unused)column
                  row:(NSInteger)row {
    NSButton *check = [table makeViewWithIdentifier:@"exclude" owner:self];
    if (!check) {
        check = [NSButton checkboxWithTitle:@"" target:self action:@selector(toggle:)];
        check.identifier = @"exclude";
    }
    NSString *path = _visible[row];
    check.title = path.lastPathComponent.stringByDeletingPathExtension;
    check.toolTip = path;
    check.state = [_excludedPaths containsObject:path] ? NSControlStateValueOn : NSControlStateValueOff;
    return check;
}

- (void)toggle:(NSButton *)sender {
    NSInteger row = [_table rowForView:sender];
    if (row < 0) return;
    NSMutableSet *paths = [_excludedPaths mutableCopy];
    if (sender.state == NSControlStateValueOn) [paths addObject:_visible[row]];
    else [paths removeObject:_visible[row]];
    _excludedPaths = [paths copy];
}
@end
