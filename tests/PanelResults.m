#import "../native/Launcher.h"
#import "../native/SearchSurface.h"
#import "../native/ResultCell.h"

// A fixed set makes the row counts independent of which apps this Mac has installed.
void catalog_free(Catalog *__unused catalog) {}
void catalog_configure(Catalog *__unused catalog, void *__unused context, bool (*__unused excluded)(void *, const char *)) {}
void launcher_query(const Catalog *__unused catalog, const char *input, bool calculator, void *context,
                    void (*show)(void *, const char *, const char *)) {
    if (calculator && !strcmp(input, "2+2")) { show(context, "4", NULL); return; }
    for (NSString *name in @[@"Safari", @"Settings", @"Shortcuts", @"Siri", @"Stickies",
                             @"Stocks", @"System Information", @"Messages", @"Photos"]) {
        if (*input && ![name.lowercaseString containsString:@(input)]) continue;
        NSString *path = [NSString stringWithFormat:@"/System/Applications/%@.app", name];
        show(context, NULL, path.fileSystemRepresentation);
    }
}

static void typeQuery(SearchSurface *surface, NSString *text) {
    NSTextView *editor = (NSTextView *)surface.input.currentEditor;
    assert(editor);
    [editor insertText:text replacementRange:NSMakeRange(0, editor.string.length)];
    [surface layoutSubtreeIfNeeded];
}

int main(void) {
    @autoreleasepool {
        [NSApplication.sharedApplication setActivationPolicy:NSApplicationActivationPolicyAccessory];
        [NSApp finishLaunching];
        LauncherPanel *panel = [[LauncherPanel alloc] init];
        [panel present];
        SearchSurface *surface;
        if (@available(macOS 26.0, *)) {
            assert([panel.contentView isKindOfClass:NSGlassEffectView.class]);
            surface = ((NSGlassEffectView *)panel.contentView).contentView;
        } else {
            surface = (SearchSurface *)panel.contentView;
        }
        assert(!surface.input.placeholderString.length && surface.input.accessibilityLabel.length);
        ResultCell *cell = [[ResultCell alloc] initWithFrame:NSMakeRect(0, 0, 288, 36)];
        NSCalendar *calendar = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
        NSDate *fetched = [calendar dateWithEra:1 year:2026 month:12 day:1 hour:12 minute:0 second:0 nanosecond:0];
        [cell showTitle:@"₹10,000.00" symbol:nil fetched:fetched];
        [cell layoutSubtreeIfNeeded];
        NSTextField *date = cell.subviews.lastObject;
        assert(cell.imageView.hidden && [date.stringValue isEqual:@"01/12/2026"]);
        assert([date.textColor isEqual:NSColor.secondaryLabelColor] && !date.hidden);
        assert(NSMaxX(cell.textField.frame) < NSMinX(date.frame));
        assert(NSWidth(date.frame) >= ceil(date.intrinsicContentSize.width) + 6);
        assert(NSMaxX(date.frame) <= NSWidth(cell.bounds) - 16);
        [cell showTitle:@"4" symbol:@"equal.circle" fetched:nil];
        assert(!cell.imageView.hidden && date.hidden);
        NSTableView *table = (NSTableView *)surface.results.documentView;
        CGFloat top = NSMaxY(panel.frame);
        CGFloat collapsed = NSHeight(panel.frame);
        assert(surface.results.hidden && collapsed == searchBarHeight);
        [(NSTextView *)surface.input.currentEditor doCommandBySelector:@selector(moveDown:)];
        assert(!surface.results.hidden && table.numberOfRows == 9 && table.selectedRow == 0);
        [(NSTextView *)surface.input.currentEditor doCommandBySelector:@selector(moveDown:)];
        assert(table.selectedRow == 1);
        [panel orderOut:nil];
        assert(surface.results.hidden && surface.input.stringValue.length == 0 && !surface.results.selectedApp);
        [panel present];
        assert(surface.results.hidden && table.numberOfRows == 0);

        typeQuery(surface, @"s");
        assert(table.numberOfRows == 9 && table.selectedRow == 0);
        assert(table.rowHeight == DefaultResultHeight);
        assert(panel.contentView.layer.masksToBounds && panel.contentView.layer.cornerRadius == DefaultRadius);
        assert(NSEqualSizes(panel.contentView.layer.bounds.size, panel.frame.size));
        assert(NSMaxY(panel.frame) == top && !surface.results.hidden);
        assert(NSHeight(surface.results.frame) <= 7 * table.rowHeight);
        assert(NSHeight(surface.results.frame) >= table.rowHeight);
        NSTableCellView *first = [table viewAtColumn:0 row:0 makeIfNecessary:YES];
        assert(NSWidth(first.frame) >= NSWidth(surface.results.contentView.bounds) - 2);
        [first layoutSubtreeIfNeeded];
        assert(fabs(NSMidY(first.imageView.frame) - NSMidY(first.bounds)) <= 0.5);
        CGFloat expanded = NSHeight(panel.frame);
        for (int i = 0; i < 8; i++) [(NSTextView *)surface.input.currentEditor doCommandBySelector:@selector(moveDown:)];
        assert([surface.results.selectedApp.lastPathComponent isEqualToString:@"Photos.app"]);
        assert(NSMaxRange([table rowsInRect:table.visibleRect]) == 9);
        [panel replaceCatalog:NULL];
        assert([surface.results.selectedApp.lastPathComponent isEqualToString:@"Photos.app"]);
        typeQuery(surface, @"s ");
        assert(table.selectedRow == 0 && NSLocationInRange(0, [table rowsInRect:table.visibleRect]));

        typeQuery(surface, @"saf");
        NSTableCellView *safari = [table viewAtColumn:0 row:0 makeIfNecessary:YES];
        safari.toolTip = @"Untouched cell";
        typeQuery(surface, @"safa");
        assert([table viewAtColumn:0 row:0 makeIfNecessary:YES] == safari);
        assert([safari.toolTip isEqual:@"Untouched cell"]);
        assert(table.numberOfRows == 1 && table.selectedRow == 0);
        assert(NSHeight(panel.frame) < expanded && NSMaxY(panel.frame) == top);
        typeQuery(surface, @"2+2");
        assert(table.numberOfRows == 1 && !surface.results.selectedApp);
        NSTableCellView *answer = [table viewAtColumn:0 row:0 makeIfNecessary:YES];
        assert([answer.textField.stringValue isEqualToString:@"4"]);
        [surface.results showApps:@[] message:@"₹100" symbol:nil fetched:fetched keepSelection:NO];
        [surface.results showApps:@[] message:@"₹200" symbol:nil fetched:[fetched dateByAddingTimeInterval:86400]
                    keepSelection:NO];
        NSTableCellView *quote = [table viewAtColumn:0 row:0 makeIfNecessary:YES];
        assert([quote.textField.stringValue isEqual:@"₹200"] && [quote.toolTip containsString:@"02/12/2026"]);
        [surface.results showApps:@[] message:@"₹200" symbol:nil fetched:fetched keepSelection:YES];
        quote = [table viewAtColumn:0 row:0 makeIfNecessary:YES];
        assert([quote.toolTip containsString:@"01/12/2026"]);
        typeQuery(surface, @"unmatched");
        assert(!surface.showsNoMatches && table.numberOfRows == 1); // catalog still loading
        char ready;
        [panel replaceCatalog:(Catalog *)&ready];
        assert(surface.showsNoMatches && table.numberOfRows == 0 && NSHeight(panel.frame) == collapsed);
        assert(surface.input.currentEditor == panel.firstResponder);
        typeQuery(surface, @"saf");
        assert(!surface.showsNoMatches && table.selectedRow == 0);
        typeQuery(surface, @"unmatched");
        typeQuery(surface, @"");
        assert(!surface.showsNoMatches && surface.results.hidden && NSHeight(panel.frame) == collapsed && NSMaxY(panel.frame) == top);
        [panel orderOut:nil];

        LauncherSettings *settings = [LauncherSettings new];
        settings.placeholder = @"Search my apps";
        settings.width = 416;
        settings.radius = MaxRadius;
        settings.resultHeight = MaxResultHeight;
        settings.glass = NO;
        settings.calculator = NO;
        settings.browseOnDown = NO;
        [panel applySettings:settings];
        [panel present];
        assert(surface == panel.contentView && surface.solidBackground && surface.cornerRadius == MaxRadius);
        assert([surface.input.placeholderString isEqualToString:@"Search my apps"]);
        assert(NSWidth(panel.frame) == MIN(416, NSWidth(panel.screen.visibleFrame) - 24));
        [(NSTextView *)surface.input.currentEditor doCommandBySelector:@selector(moveDown:)];
        assert(surface.results.hidden && table.numberOfRows == 0);
        typeQuery(surface, @"2+2");
        assert(surface.showsNoMatches && table.numberOfRows == 0);
        typeQuery(surface, @"saf");
        assert(surface.layer.masksToBounds && surface.layer.cornerRadius == MaxRadius);
        assert(table.rowHeight == MaxResultHeight && [table rectOfRow:0].size.height == MaxResultHeight);
        assert(NSHeight(panel.frame) == searchBarHeight + 2 * resultsPadding + MaxResultHeight);
        assert([surface.results.selectedApp.lastPathComponent isEqualToString:@"Safari.app"]);
        [panel orderOut:nil];
        assert(surface.input.stringValue.length == 0 && table.numberOfRows == 0 && !surface.showsNoMatches);
        [panel applySettings:[LauncherSettings new]];
        [panel present];
        assert(NSHeight(panel.frame) == collapsed && surface.input.currentEditor == panel.firstResponder);
        typeQuery(surface, @"2+2");
        NSTableCellView *enabled = [table viewAtColumn:0 row:0 makeIfNecessary:YES];
        assert([enabled.textField.stringValue isEqualToString:@"4"]);
        assert(table.rowHeight == DefaultResultHeight && panel.contentView.layer.cornerRadius == DefaultRadius);
        [panel orderOut:nil];
        puts("Panel resizing, filtering and keyboard selection passed.");
    }
    return 0;
}
