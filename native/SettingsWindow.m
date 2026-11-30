#import "SettingsWindow.h"
#import "ExcludedAppsView.h"
#import "PointField.h"
#import "SettingsPage.h"

static NSTextField *label(NSString *text) {
    return [NSTextField labelWithString:text];
}

@implementation SettingsWindow {
    NSUserDefaults *_defaults;
    LauncherSettings *_draft;
    void (^_save)(LauncherSettings *);
    NSTextField *_placeholder;
    PointField *_width, *_radius, *_height;
    NSTabView *_tabs;
    NSButton *_glass, *_calculator, *_currency, *_browse;
    ExcludedAppsView *_excluded;
}

- (instancetype)initWithDefaults:(NSUserDefaults *)defaults onSave:(void (^)(LauncherSettings *))save {
    NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 510, 385)
        styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable
        backing:NSBackingStoreBuffered defer:NO];
    self = [super initWithWindow:window];
    if (!self) return nil;
    _defaults = defaults;
    _save = [save copy];
    window.title = @"Better Spotlight Settings";
    window.contentMinSize = NSMakeSize(470, 360);
    _placeholder = [NSTextField textFieldWithString:@""];
    _placeholder.placeholderString = @"Leave blank for no prompt";
    [_placeholder setAccessibilityLabel:@"Search field placeholder"];
    _width = [[PointField alloc] initWithLabel:@"Panel width" minimum:MinWidth maximum:MaxWidth];
    _radius = [[PointField alloc] initWithLabel:@"Corner radius" minimum:0 maximum:MaxRadius];
    _height = [[PointField alloc] initWithLabel:@"Result row height" minimum:MinResultHeight maximum:MaxResultHeight];
    _glass = [NSButton checkboxWithTitle:@"Use Liquid Glass" target:nil action:nil];
    _calculator = [NSButton checkboxWithTitle:@"Evaluate arithmetic as you type" target:nil action:nil];
    _currency = [NSButton checkboxWithTitle:@"Convert to my region’s currency" target:nil action:nil];
    _browse = [NSButton checkboxWithTitle:@"Show apps with ↓ in an empty search" target:nil action:nil];
    if (@available(macOS 26.0, *)) {} else {
        _glass.enabled = NO;
        _glass.title = @"Liquid Glass requires macOS 26";
    }
    _excluded = [[ExcludedAppsView alloc] initWithFrame:NSZeroRect];
    NSGridView *grid = [NSGridView gridViewWithViews:@[
        @[label(@"Search prompt"), _placeholder],
        @[label(@"Panel width"), _width],
        @[label(@"Result row height"), _height],
        @[label(@"Corner radius"), _radius],
        @[label(@"Material"), _glass],
    ]];
    grid.rowSpacing = 16;
    grid.columnSpacing = 20;
    grid.yPlacement = NSGridCellPlacementCenter;
    [grid columnAtIndex:0].xPlacement = NSGridCellPlacementLeading;
    [grid columnAtIndex:1].xPlacement = NSGridCellPlacementLeading;
    [grid cellAtColumnIndex:1 rowIndex:0].xPlacement = NSGridCellPlacementFill;

    NSStackView *features = [NSStackView stackViewWithViews:@[_browse, _calculator, _currency]];
    features.orientation = NSUserInterfaceLayoutOrientationVertical;
    features.alignment = NSLayoutAttributeLeading;
    features.spacing = 18;
    _tabs = [NSTabView new];
    [_tabs addTabViewItem:settingsPage(@"Appearance", @"Launcher appearance", grid, NO)];
    [_tabs addTabViewItem:settingsPage(@"Search", @"Search behavior", features, NO)];
    [_tabs addTabViewItem:settingsPage(@"Excluded Apps", @"Hide apps from search", _excluded, YES)];

    NSButton *restore = [NSButton buttonWithTitle:@"Restore Defaults" target:self action:@selector(restore:)];
    NSButton *apply = [NSButton buttonWithTitle:@"Save" target:self action:@selector(apply:)];
    apply.keyEquivalent = @"\r";
    NSView *content = window.contentView;
    for (NSView *view in @[_tabs, restore, apply]) {
        view.translatesAutoresizingMaskIntoConstraints = NO;
        [content addSubview:view];
    }
    [NSLayoutConstraint activateConstraints:@[
        [_tabs.topAnchor constraintEqualToAnchor:content.topAnchor constant:16],
        [_tabs.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:16],
        [_tabs.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-16],
        [restore.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:20],
        [restore.topAnchor constraintEqualToAnchor:_tabs.bottomAnchor constant:12],
        [restore.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-16],
        [apply.centerYAnchor constraintEqualToAnchor:restore.centerYAnchor],
        [apply.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-24],
    ]];
    [window center];
    return self;
}

- (void)fill:(LauncherSettings *)settings {
    _draft = settings;
    _placeholder.stringValue = settings.placeholder;
    _width.value = settings.width;
    _radius.value = settings.radius;
    _height.value = settings.resultHeight;
    _glass.state = settings.glass && _glass.enabled ? NSControlStateValueOn : NSControlStateValueOff;
    _calculator.state = settings.calculator ? NSControlStateValueOn : NSControlStateValueOff;
    _currency.state = settings.currency ? NSControlStateValueOn : NSControlStateValueOff;
    _browse.state = settings.browseOnDown ? NSControlStateValueOn : NSControlStateValueOff;
    _excluded.excludedPaths = settings.excludedPaths;
}

- (void)restore:(id)__unused sender { [self fill:[LauncherSettings new]]; }

- (void)apply:(id)__unused sender {
    for (PointField *field in @[_width, _height, _radius]) {
        if (!field.valid) {
            [_tabs selectTabViewItemWithIdentifier:@"Appearance"];
            [field.input selectText:nil];
            NSBeep();
            return;
        }
    }
    _draft.placeholder = _placeholder.stringValue;
    _draft.width = _width.value;
    _draft.radius = _radius.value;
    _draft.resultHeight = _height.value;
    if (_glass.enabled) _draft.glass = _glass.state == NSControlStateValueOn;
    _draft.calculator = _calculator.state == NSControlStateValueOn;
    _draft.currency = _currency.state == NSControlStateValueOn;
    _draft.browseOnDown = _browse.state == NSControlStateValueOn;
    _draft.excludedPaths = _excluded.excludedPaths;
    [_draft saveToDefaults:_defaults];
    _save(_draft);
    // The launcher retains the saved settings; keep the next edit independent.
    _draft = [[LauncherSettings alloc] initWithDefaults:_defaults];
}

- (void)present {
    if (!self.window.isVisible) [self fill:[[LauncherSettings alloc] initWithDefaults:_defaults]];
    [self showWindow:nil];
    [self.window makeKeyAndOrderFront:nil];
}

- (void)setAppPaths:(NSArray<NSString *> *)appPaths {
    _excluded.appPaths = appPaths;
}

- (NSArray<NSString *> *)appPaths { return _excluded.appPaths; }
@end
