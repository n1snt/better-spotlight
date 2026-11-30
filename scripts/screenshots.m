#import "../native/Launcher.h"
#import "../native/SearchSurface.h"
#import "../native/SettingsWindow.h"
#import <ImageIO/ImageIO.h>

void catalog_free(Catalog *__unused catalog) {}
void catalog_configure(Catalog *__unused catalog, void *__unused context,
                       bool (*__unused excluded)(void *, const char *)) {}
void launcher_query(const Catalog *__unused catalog, const char *input, bool calculator,
                    void *context, void (*show)(void *, const char *, const char *)) {
    NSString *query = [NSString stringWithUTF8String:input];
    if (calculator && [query isEqualToString:@"2+2"]) {
        show(context, "4", NULL);
        return;
    }
    NSArray *apps = @[
        @[@"Safari", @"/Applications/Safari.app"],
        @[@"System Settings", @"/System/Applications/System Settings.app"],
        @[@"Shortcuts", @"/System/Applications/Shortcuts.app"],
        @[@"Stocks", @"/System/Applications/Stocks.app"],
        @[@"Messages", @"/System/Applications/Messages.app"],
        @[@"Photos", @"/System/Applications/Photos.app"],
    ];
    for (NSArray *app in apps)
        if (!query.length || [app[0] localizedCaseInsensitiveContainsString:query])
            show(context, NULL, [app[1] fileSystemRepresentation]);
}

static void saveView(NSView *view, NSString *path) {
    [view layoutSubtreeIfNeeded];
    NSBitmapImageRep *image = [view bitmapImageRepForCachingDisplayInRect:view.bounds];
    [view cacheDisplayInRect:view.bounds toBitmapImageRep:image];
    NSData *png = [image representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    NSCAssert([png writeToFile:path atomically:YES], @"Could not write %@", path);
}

static void type(SearchSurface *surface, NSString *text) {
    NSTextView *editor = (NSTextView *)surface.input.currentEditor;
    [editor insertText:text replacementRange:NSMakeRange(0, editor.string.length)];
    [surface layoutSubtreeIfNeeded];
}

static void settle(void) {
    NSDate *until = [NSDate dateWithTimeIntervalSinceNow:1.5];
    while (until.timeIntervalSinceNow > 0)
        [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
}

int main(int argc, const char **argv) {
    @autoreleasepool {
        NSCAssert(argc == 2, @"Usage: screenshots OUTPUT_DIRECTORY");
        NSString *out = [NSString stringWithUTF8String:argv[1]];
        [NSApplication.sharedApplication setActivationPolicy:NSApplicationActivationPolicyAccessory];
        [NSApp finishLaunching];

        LauncherPanel *panel = [[LauncherPanel alloc] init];
        [panel replaceCatalog:(Catalog *)1];
        [panel present];
        SearchSurface *surface = [panel.contentView isKindOfClass:NSGlassEffectView.class]
            ? ((NSGlassEffectView *)panel.contentView).contentView : (SearchSurface *)panel.contentView;
        type(surface, @"s");
        settle();
        saveView(panel.contentView, [out stringByAppendingPathComponent:@"launcher-search.png"]);
        type(surface, @"2+2");
        saveView(panel.contentView, [out stringByAppendingPathComponent:@"launcher-calculator.png"]);
        type(surface, @"£100");
        settle();
        saveView(panel.contentView, [out stringByAppendingPathComponent:@"launcher-currency.png"]);
        [panel orderOut:nil];

        NSString *suite = [@"docs.better-spotlight.screenshots." stringByAppendingString:NSUUID.UUID.UUIDString];
        NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:suite];
        [defaults setObject:@{@"excludedPaths":@[
            @"/Applications/Safari.app", @"/System/Applications/Stocks.app"
        ]} forKey:@"LauncherSettings"];
        SettingsWindow *settings = [[SettingsWindow alloc] initWithDefaults:defaults onSave:^(__unused LauncherSettings *s) {}];
        settings.window.contentView.wantsLayer = YES;
        settings.window.contentView.layer.backgroundColor = NSColor.windowBackgroundColor.CGColor;
        settings.appPaths = @[
            @"/Applications/Safari.app",
            @"/System/Applications/Messages.app",
            @"/System/Applications/Photos.app",
            @"/System/Applications/Shortcuts.app",
            @"/System/Applications/Stocks.app",
            @"/System/Applications/System Settings.app",
            @"/System/Library/CoreServices/Finder.app",
        ];
        [settings present];
        NSTabView *tabs = nil;
        for (NSView *child in settings.window.contentView.subviews)
            if ([child isKindOfClass:NSTabView.class]) tabs = (NSTabView *)child;
        [tabs selectTabViewItemWithIdentifier:@"Appearance"];
        [settings.window displayIfNeeded];
        settle();
        NSView *appearance = tabs.selectedTabViewItem.view;
        appearance.wantsLayer = YES;
        appearance.layer.backgroundColor = settings.window.backgroundColor.CGColor;
        saveView(appearance, [out stringByAppendingPathComponent:@"settings-appearance.png"]);
        [tabs selectTabViewItemWithIdentifier:@"Excluded Apps"];
        [settings.window displayIfNeeded];
        settle();
        NSView *excluded = tabs.selectedTabViewItem.view;
        excluded.wantsLayer = YES;
        excluded.layer.backgroundColor = settings.window.backgroundColor.CGColor;
        saveView(excluded, [out stringByAppendingPathComponent:@"settings-excluded-apps.png"]);
        [settings.window close];
        [defaults removePersistentDomainForName:suite];
    }
    return 0;
}
