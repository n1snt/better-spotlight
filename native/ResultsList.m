#import "ResultsList.h"
#import "ResultCell.h"

@interface ResultTable : NSTableView
@end

@implementation ResultTable
// Clicking a row must not take the field editor away from the search bar.
- (BOOL)acceptsFirstResponder { return NO; }
@end

@interface ResultHighlight : NSTableRowView
@end

@implementation ResultHighlight
- (void)drawSelectionInRect:(NSRect)__unused rect {
    [NSColor.selectedContentBackgroundColor setFill];
    [[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, 0, 1)
                                     xRadius:8 yRadius:8] fill];
}
@end

@interface ResultsList () <NSTableViewDataSource, NSTableViewDelegate>
@end

@implementation ResultsList {
    NSTableView *_table;
    NSArray<NSURL *> *_apps;
    NSString *_message;
    NSString *_messageSymbol;
    NSDate *_fetched;
    NSCache<NSURL *, NSImage *> *_icons;
    NSOperationQueue *_iconQueue;
}

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    _icons = [NSCache new];
    _icons.countLimit = 96;
    _iconQueue = [NSOperationQueue new];
    _iconQueue.maxConcurrentOperationCount = 2;
    _iconQueue.qualityOfService = NSQualityOfServiceUtility;
    self.drawsBackground = NO;
    self.hasVerticalScroller = YES;
    self.autohidesScrollers = YES;
    self.automaticallyAdjustsContentInsets = NO;
    _table = [[ResultTable alloc] initWithFrame:self.bounds];
    _table.autoresizingMask = NSViewWidthSizable;
    _table.headerView = nil;
    _table.style = NSTableViewStylePlain;
    _table.intercellSpacing = NSZeroSize;
    _table.backgroundColor = NSColor.clearColor;
    NSTableColumn *column = [[NSTableColumn alloc] initWithIdentifier:@"result"];
    column.width = NSWidth(frame);
    column.resizingMask = NSTableColumnAutoresizingMask;
    [_table addTableColumn:column];
    _table.columnAutoresizingStyle = NSTableViewLastColumnOnlyAutoresizingStyle;
    _table.dataSource = self;
    _table.delegate = self;
    _table.target = self;
    _table.action = @selector(clicked:);
    [_table setAccessibilityLabel:@"Search results"];
    self.documentView = _table;
    return self;
}

- (void)tile {
    [super tile];
    NSTableColumn *column = _table.tableColumns.firstObject;
    CGFloat width = NSWidth(self.contentView.bounds);
    if (column && width > 0 && column.width != width) column.width = width;
}

- (void)showApps:(NSArray<NSURL *> *)apps message:(NSString *)message symbol:(NSString *)symbol fetched:(NSDate *)fetched
   keepSelection:(BOOL)keepSelection {
    BOOL sameRows = [_apps isEqualToArray:apps] &&
        (_message == message || [_message isEqualToString:message]) &&
        (_messageSymbol == symbol || [_messageSymbol isEqualToString:symbol]) &&
        (_fetched == fetched || [_fetched isEqualToDate:fetched]);
    NSURL *previous = keepSelection && !sameRows ? self.selectedApp : nil;
    if (!sameRows) {
        _apps = [apps copy];
        _message = message;
        _messageSymbol = symbol;
        _fetched = fetched;
        [_table reloadData];
    }
    if (sameRows && keepSelection) return;
    if (_apps.count) {
        NSUInteger index = previous ? [_apps indexOfObject:previous] : 0;
        if (index == NSNotFound) index = 0;
        if (_table.selectedRow != (NSInteger)index) {
            [_table selectRowIndexes:[NSIndexSet indexSetWithIndex:index] byExtendingSelection:NO];
        }
        if (!NSContainsRect(_table.visibleRect, [_table rectOfRow:(NSInteger)index])) {
            [_table scrollRowToVisible:(NSInteger)index];
        }
    } else if (_table.selectedRow >= 0) {
        [_table deselectAll:nil];
    }
}

- (NSInteger)numberOfRowsInTableView:(NSTableView *__unused)table {
    return _apps.count ? (NSInteger)_apps.count : (_message.length ? 1 : 0);
}

- (CGFloat)rowHeight { return _table.rowHeight; }
- (void)setRowHeight:(CGFloat)height { _table.rowHeight = height; }
- (CGFloat)desiredHeight { return MIN(7, _table.numberOfRows) * self.rowHeight; }

- (NSURL *)selectedApp {
    NSInteger row = _table.selectedRow;
    return row >= 0 && row < (NSInteger)_apps.count ? _apps[row] : nil;
}

- (void)clicked:(id)__unused sender {
    if (self.selectedApp && _table.clickedRow >= 0 && self.openSelection) self.openSelection();
}

- (void)moveSelectionBy:(NSInteger)delta {
    if (!_apps.count) return;
    NSInteger row = MAX(0, MIN(_table.selectedRow + delta, (NSInteger)_apps.count - 1));
    [_table selectRowIndexes:[NSIndexSet indexSetWithIndex:row] byExtendingSelection:NO];
    [_table scrollRowToVisible:row];
}

- (BOOL)tableView:(NSTableView *__unused)table shouldSelectRow:(NSInteger)__unused row {
    return _apps.count > 0;
}

- (NSTableRowView *)tableView:(NSTableView *)table rowViewForRow:(NSInteger)__unused row {
    ResultHighlight *highlight = [table makeViewWithIdentifier:@"highlight" owner:self];
    if (!highlight) {
        highlight = [ResultHighlight new];
        highlight.identifier = @"highlight";
    }
    return highlight;
}

- (NSView *)tableView:(NSTableView *)table viewForTableColumn:(NSTableColumn *__unused)column
                  row:(NSInteger)row {
    ResultCell *cell = [table makeViewWithIdentifier:@"cell" owner:self];
    if (!cell) {
        cell = [[ResultCell alloc] initWithFrame:NSMakeRect(0, 0, NSWidth(table.bounds), self.rowHeight)];
        cell.identifier = @"cell";
    }
    if (_apps.count) {
        NSURL *url = _apps[row];
        [cell showTitle:url.lastPathComponent.stringByDeletingPathExtension symbol:@"app" fetched:nil];
        [cell loadIconForURL:url cache:_icons queue:_iconQueue];
    } else {
        [cell showTitle:_message symbol:_messageSymbol fetched:_fetched];
    }
    return cell;
}
@end
