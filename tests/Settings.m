#import "../native/SettingsWindow.h"

static NSControl *control(NSView *parent, NSString *name) {
    for (NSView *child in parent.subviews) {
        if ([child isKindOfClass:NSControl.class] &&
            ([child.accessibilityLabel isEqualToString:name] ||
             ([child isKindOfClass:NSButton.class] && [((NSButton *)child).title isEqualToString:name]))) {
            return (NSControl *)child;
        }
        NSControl *nested = control(child, name);
        if (nested) return nested;
    }
    return nil;
}

int main(void) {
    @autoreleasepool {
        [NSApplication.sharedApplication setActivationPolicy:NSApplicationActivationPolicyAccessory];
        [NSApp finishLaunching];
        NSString *suite = [@"test.better-spotlight." stringByAppendingString:NSUUID.UUID.UUIDString];
        NSUserDefaults *store = [[NSUserDefaults alloc] initWithSuiteName:suite];
        [store setObject:@{@"width":@0, @"radius":@99, @"placeholder":@[], @"calculator":@"maybe"}
                  forKey:@"LauncherSettings"];
        LauncherSettings *initial = [[LauncherSettings alloc] initWithDefaults:store];
        assert(initial.width == DefaultWidth && initial.radius == DefaultRadius);
        assert(initial.resultHeight == DefaultResultHeight);
        assert(initial.placeholder.length == 0 && initial.calculator && initial.glass);

        __block LauncherSettings *applied = nil;
        SettingsWindow *window = [[SettingsWindow alloc] initWithDefaults:store
            onSave:^(LauncherSettings *settings) { applied = settings; }];
        NSString *finder = @"/System/Library/CoreServices/Finder.app";
        window.appPaths = @[finder, @"/Applications/Safari.app"];
        [window present];
        NSView *view = window.window.contentView;
        NSTabView *tabs = nil;
        for (NSView *child in view.subviews) if ([child isKindOfClass:NSTabView.class]) tabs = (NSTabView *)child;
        assert(tabs.numberOfTabViewItems == 3);
        [tabs selectTabViewItemWithIdentifier:@"Appearance"];
        NSControl *prompt = control(view, @"Search field placeholder");
        NSControl *width = control(view, @"Panel width");
        NSControl *radius = control(view, @"Corner radius");
        NSControl *height = control(view, @"Result row height");
        NSButton *save = (NSButton *)control(view, @"Save");
        NSButton *restore = (NSButton *)control(view, @"Restore Defaults");
        assert([width isKindOfClass:NSTextField.class]);
        width.stringValue = @"398";
        [NSNotificationCenter.defaultCenter postNotificationName:NSControlTextDidChangeNotification object:width];
        NSStepper *stepper = (NSStepper *)control(view, @"Adjust panel width");
        assert(stepper.integerValue == 398 && stepper.increment == 1);
        stepper.integerValue++;
        [stepper sendAction:stepper.action to:stepper.target];
        assert(width.integerValue == 399);
        width.stringValue = @"398.5";
        [tabs selectTabViewItemWithIdentifier:@"Search"];
        [save performClick:nil];
        assert(!applied && [tabs.selectedTabViewItem.identifier isEqual:@"Appearance"]);
        width.integerValue = 398;
        [tabs selectTabViewItemWithIdentifier:@"Search"];
        NSButton *calc = (NSButton *)control(view, @"Evaluate arithmetic as you type");
        NSButton *currency = (NSButton *)control(view, @"Convert to my region’s currency");
        assert(currency && currency.state == NSControlStateValueOn);
        NSButton *browse = (NSButton *)control(view, @"Show apps with ↓ in an empty search");
        assert(browse && browse.state == NSControlStateValueOn);
        assert(prompt && width && radius && height && calc && save && restore);
        [tabs selectTabViewItemWithIdentifier:@"Excluded Apps"];
        NSSearchField *filter = (NSSearchField *)control(view, @"Filter apps to exclude");
        assert(filter);
        [window.window makeFirstResponder:filter];
        [(NSTextView *)filter.currentEditor insertText:@"find" replacementRange:NSMakeRange(0, 0)];
        [window.window displayIfNeeded];
        NSButton *hideFinder = (NSButton *)control(view, @"Finder");
        assert(hideFinder && !control(view, @"Safari"));
        [hideFinder performClick:nil];
        prompt.stringValue = @"Start typing";
        width.integerValue = 800;
        radius.integerValue = 0;
        height.integerValue = 66;
        calc.state = NSControlStateValueOff;
        browse.state = NSControlStateValueOff;
        if (@available(macOS 26.0, *)) {
            [tabs selectTabViewItemWithIdentifier:@"Appearance"];
            NSButton *glass = (NSButton *)control(view, @"Use Liquid Glass");
            assert(glass.enabled);
            glass.state = NSControlStateValueOff;
        }
        [save performClick:nil];
        assert(window.window.isVisible && applied && !applied.calculator && applied.radius == 0);
        LauncherSettings *loaded = [[LauncherSettings alloc] initWithDefaults:store];
        assert(loaded.width == 800 && [loaded.placeholder isEqualToString:@"Start typing"]);
        assert(loaded.resultHeight == 66);
        assert(loaded.currency && !loaded.calculator);
        assert(!loaded.browseOnDown);
        assert([loaded.excludedPaths containsObject:finder]);
        if (@available(macOS 26.0, *)) { assert(!loaded.glass); }
        [window present];
        [restore performClick:nil];
        [window close];
        [window present];
        assert(width.integerValue == 800 && !calc.state);
        assert(!browse.state);
        [window.window displayIfNeeded];
        [tabs selectTabViewItemWithIdentifier:@"Excluded Apps"];
        [window.window displayIfNeeded];
        hideFinder = (NSButton *)control(view, @"Finder");
        assert(hideFinder.state == NSControlStateValueOn);
        [hideFinder performClick:nil];
        currency.state = NSControlStateValueOff;
        [save performClick:nil];
        assert(window.window.isVisible && !applied.excludedPaths.count);
        assert(![[LauncherSettings alloc] initWithDefaults:store].currency);
        [window present];
        [restore performClick:nil];
        [save performClick:nil];
        assert(applied.width == DefaultWidth && applied.radius == DefaultRadius && applied.calculator && applied.glass);
        assert(applied.resultHeight == DefaultResultHeight);
        assert(applied.currency);
        assert(applied.browseOnDown && window.window.isVisible);
        [store removePersistentDomainForName:suite];
        puts("Settings persistence, validation, save, discard and restore passed.");
    }
    return 0;
}
