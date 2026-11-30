#import "Launcher.h"
#import "SettingsWindow.h"

@interface LauncherApp : NSObject <NSApplicationDelegate>
@end

@implementation LauncherApp {
    LauncherPanel *_panel;
    NSTimeInterval _lastScan;
    BOOL _scanning;
    SettingsWindow *_preferences;
}

- (void)showSettings:(id)__unused sender {
    [_panel orderOut:nil];
    if (!_preferences) {
        __weak LauncherApp *app = self;
        _preferences = [[SettingsWindow alloc] initWithDefaults:NSUserDefaults.standardUserDefaults
            onSave:^(LauncherSettings *settings) { [app applySettings:settings]; }];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(settingsWillClose:)
            name:NSWindowWillCloseNotification object:_preferences.window];
    }
    [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
    if (@available(macOS 14.0, *)) [NSApp activate];
    else [NSApp activateIgnoringOtherApps:YES];
    _preferences.appPaths = _panel.appPaths;
    [_preferences present];
    if (_panel) [self refreshIfNeeded];
}

- (void)applySettings:(LauncherSettings *)settings {
    [_panel orderOut:nil];
    [_panel applySettings:settings];
}

- (void)settingsWillClose:(NSNotification *__unused)note {
    [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
}

- (BOOL)applicationOpenUntitledFile:(NSApplication *__unused)application {
    [self showSettings:nil];
    return YES;
}

- (BOOL)applicationShouldHandleReopen:(NSApplication *__unused)application
                    hasVisibleWindows:(BOOL)__unused visible {
    [self showSettings:nil];
    return NO;
}

- (void)refreshIfNeeded {
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    if (_scanning || (_lastScan > 0 && now - _lastScan < 300)) return;
    _scanning = YES;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        Catalog *catalog = catalog_load();
        dispatch_async(dispatch_get_main_queue(), ^{
            [self->_panel replaceCatalog:catalog];
            self->_preferences.appPaths = self->_panel.appPaths;
            self->_lastScan = NSProcessInfo.processInfo.systemUptime;
            self->_scanning = NO;
        });
    });
}

- (void)applicationDidFinishLaunching:(NSNotification *__unused)note {
    _panel = [[LauncherPanel alloc] initWithSettings:
        [[LauncherSettings alloc] initWithDefaults:NSUserDefaults.standardUserDefaults]];
    __weak LauncherApp *app = self;
    _panel.openSettings = ^{ [app showSettings:nil]; };
    [self installMainMenu];
    if (!installHotKey(^{
        if (self->_panel.isVisible) {
            [self->_panel orderOut:nil];
        } else {
            [self->_panel present];
            [self refreshIfNeeded];
        }
    })) {
        NSAlert *alert = [NSAlert new];
        alert.messageText = @"Better Spotlight couldn’t register ⌘ Space.";
        alert.informativeText = @"In System Settings → Keyboard → Keyboard Shortcuts → Spotlight, turn off “Show Spotlight search”. Check other launchers, then reopen Better Spotlight.";
        [alert addButtonWithTitle:@"Quit"];
        [alert runModal];
        [NSApp terminate:nil];
        return;
    }
    [self refreshIfNeeded];
}

- (void)installMainMenu {
    NSMenu *bar = [NSMenu new];
    NSMenu *app = [NSMenu new];
    [bar addItemWithTitle:@"" action:nil keyEquivalent:@""].submenu = app;
    [app addItemWithTitle:@"Settings…" action:@selector(showSettings:) keyEquivalent:@","].target = self;
    [app addItem:[NSMenuItem separatorItem]];
    [app addItemWithTitle:@"Close Window" action:@selector(performClose:) keyEquivalent:@"w"];
    [app addItemWithTitle:@"Quit Better Spotlight" action:@selector(terminate:) keyEquivalent:@"q"];
    NSMenu *edit = [[NSMenu alloc] initWithTitle:@"Edit"];
    [bar addItemWithTitle:@"Edit" action:nil keyEquivalent:@""].submenu = edit;
    [edit addItemWithTitle:@"Cut" action:@selector(cut:) keyEquivalent:@"x"];
    [edit addItemWithTitle:@"Copy" action:@selector(copy:) keyEquivalent:@"c"];
    [edit addItemWithTitle:@"Paste" action:@selector(paste:) keyEquivalent:@"v"];
    [edit addItemWithTitle:@"Select All" action:@selector(selectAll:) keyEquivalent:@"a"];
    NSApp.mainMenu = bar;
}

- (void)applicationWillTerminate:(NSNotification *__unused)note {
    removeHotKey();
}
@end

void run_application(void) {
    @autoreleasepool {
        NSApplication *app = NSApplication.sharedApplication;
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        __attribute__((objc_precise_lifetime)) LauncherApp *delegate = [LauncherApp new];
        app.delegate = delegate;
        [app run];
    }
}
