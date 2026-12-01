#import "Launcher.h"
#import "SearchSurface.h"
#import "CurrencyRates.h"

@interface LauncherPanel () <NSTextFieldDelegate, NSWindowDelegate>
@end

@implementation LauncherPanel {
    SearchSurface *_surface;
    Catalog *_catalog;
    LauncherSettings *_settings;
    BOOL _browsing;
    CurrencyRates *_rates;
}

- (instancetype)init {
    return [self initWithSettings:[LauncherSettings new]];
}

- (instancetype)initWithSettings:(LauncherSettings *)settings {
    NSRect frame = NSMakeRect(0, 0, settings.width, searchBarHeight);
    self = [super initWithContentRect:frame
                            styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
                              backing:NSBackingStoreBuffered defer:NO];
    if (!self) return nil;
    self.title = @"Better Spotlight";
    self.level = NSFloatingWindowLevel;
    self.hidesOnDeactivate = NO;
    self.hasShadow = YES;
    self.opaque = NO;
    self.backgroundColor = NSColor.clearColor;
    self.animationBehavior = NSWindowAnimationBehaviorNone;
    self.collectionBehavior = NSWindowCollectionBehaviorMoveToActiveSpace |
                              NSWindowCollectionBehaviorFullScreenAuxiliary;
    self.delegate = self;

    _surface = [[SearchSurface alloc] initWithFrame:frame];
    _surface.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    [self applySettings:settings];
    _surface.input.delegate = self;
    self.initialFirstResponder = _surface.input;
    __weak LauncherPanel *panel = self;
    _surface.results.openSelection = ^{ [panel openSelectedApp]; };
    return self;
}

- (void)applySettings:(LauncherSettings *)settings {
    BOOL updateCatalog = ![_settings.excludedPaths isEqualToSet:settings.excludedPaths];
    _settings = settings;
    if (updateCatalog && _catalog) [self configureCatalog];
    _surface.input.placeholderString = settings.placeholder;
    _surface.results.rowHeight = settings.resultHeight;
    _surface.cornerRadius = settings.radius;
    BOOL solid = YES;
    if (@available(macOS 26.0, *)) {
        NSGlassEffectView *glass = [self.contentView isKindOfClass:NSGlassEffectView.class] ?
                                    (NSGlassEffectView *)self.contentView : nil;
        if (settings.glass) {
            if (!glass) {
                glass = [[NSGlassEffectView alloc] initWithFrame:_surface.bounds];
                self.contentView = glass;
                glass.contentView = _surface;
            }
            glass.cornerRadius = settings.radius;
            solid = NO;
        } else if (glass) {
            glass.contentView = nil;
        }
    }
    if (solid) self.contentView = _surface;
    else _surface.layer.masksToBounds = NO;
    // The scroll view and glass backdrop must share the window's rounded silhouette.
    self.contentView.wantsLayer = YES;
    self.contentView.layer.cornerRadius = settings.radius;
    self.contentView.layer.masksToBounds = YES;
    _surface.solidBackground = solid;
    _surface.needsDisplay = YES;
    [self invalidateShadow];
}

- (BOOL)canBecomeKeyWindow { return YES; }

- (BOOL)performKeyEquivalent:(NSEvent *)event {
    if ((event.modifierFlags & NSEventModifierFlagDeviceIndependentFlagsMask) == NSEventModifierFlagCommand) {
        NSString *key = event.charactersIgnoringModifiers;
        if ([key isEqualToString:@","] && self.openSettings) {
            self.openSettings();
            return YES;
        }
        if ([key isEqualToString:@"q"]) {
            [NSApp terminate:nil];
            return YES;
        }
        NSText *editor = _surface.input.currentEditor;
        if (editor) {
            if ([key isEqualToString:@"v"]) { [editor paste:nil]; return YES; }
            if ([key isEqualToString:@"a"]) { [editor selectAll:nil]; return YES; }
            if ([key isEqualToString:@"c"]) { [editor copy:nil]; return YES; }
            if ([key isEqualToString:@"x"]) { [editor cut:nil]; return YES; }
        }
    }
    return [super performKeyEquivalent:event];
}

- (void)present {
    NSScreen *screen = NSScreen.mainScreen;
    for (NSScreen *candidate in NSScreen.screens) {
        if (NSMouseInRect(NSEvent.mouseLocation, candidate.frame, NO)) {
            screen = candidate;
            break;
        }
    }
    NSRect area = screen.visibleFrame;
    CGFloat width = MIN(_settings.width, NSWidth(area) - 24);
    [self setFrame:NSMakeRect(round(NSMidX(area) - width / 2),
                               round(NSMinY(area) + NSHeight(area) * 0.60), width, searchBarHeight)
           display:NO];
    [self makeKeyAndOrderFront:nil];
    [self makeFirstResponder:_surface.input];
}

- (void)orderOut:(id)sender {
    [super orderOut:sender];
    if (!_browsing && !_surface.input.stringValue.length) return;
    _browsing = NO;
    _surface.input.stringValue = @"";
    _surface.showsNoMatches = NO;
    _surface.results.hidden = YES;
    [_surface.results showApps:@[] message:nil symbol:nil fetched:nil keepSelection:NO];
    // present sets the collapsed frame on the target screen without painting an intermediate size.
    _surface.needsDisplay = YES;
}

- (void)windowDidResignKey:(NSNotification *__unused)note {
    [self orderOut:nil];
}

typedef void (^ReceiveMatch)(const char *, const char *);
static void showResult(void *context, const char *name, const char *path) {
    ((__bridge ReceiveMatch)context)(name, path);
}

- (void)updateResultsKeepingSelection:(BOOL)keepSelection {
    NSString *query = [_surface.input.stringValue stringByTrimmingCharactersInSet:
                           NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSMutableArray<NSURL *> *apps = [NSMutableArray array];
    NSLocale *locale = NSLocale.currentLocale;
    CurrencyAmount *amount = _settings.currency ? [CurrencyAmount parse:query locale:locale] : nil;
    __block NSString *answer = nil;
    if (amount) {
        if (!_rates) {
            _rates = [CurrencyRates new];
            __weak LauncherPanel *panel = self;
            _rates.didChange = ^{
                if (panel.isVisible) [panel updateResultsKeepingSelection:YES];
            };
        }
        answer = [_rates resultFor:amount locale:locale];
    } else if (query.length || _browsing) {
        ReceiveMatch collect = ^(const char *name, const char *path) {
            if (path) [apps addObject:[NSURL fileURLWithFileSystemRepresentation:path
                                                                     isDirectory:YES relativeToURL:nil]];
            else answer = [NSString stringWithUTF8String:name];
        };
        launcher_query(_catalog, query.UTF8String, _settings.calculator, (__bridge void *)collect, showResult);
    }
    NSString *message = answer;
    BOOL noResults = (query.length || _browsing) && !answer && !apps.count;
    _surface.showsNoMatches = noResults && _catalog != NULL;
    if (noResults && !_catalog) message = @"Loading apps…";
    NSString *symbol = amount ? nil : (answer ? @"equal.circle" : @"magnifyingglass");
    [_surface.results showApps:apps message:message symbol:symbol fetched:amount ? _rates.lastFetched : nil
                 keepSelection:keepSelection];
    CGFloat rows = _surface.results.desiredHeight;
    _surface.results.hidden = rows == 0;
    CGFloat top = NSMaxY(self.frame);
    CGFloat height = searchBarHeight;
    if (rows) height = MAX(height, MIN(height + rows + 2 * resultsPadding,
                                      top - NSMinY(self.screen.visibleFrame) - 8));
    if (height != NSHeight(self.frame)) {
        [self setFrame:NSMakeRect(NSMinX(self.frame), top - height, NSWidth(self.frame), height)
               display:NO];
        _surface.needsLayout = YES;
        _surface.needsDisplay = YES;
        [self.contentView layoutSubtreeIfNeeded];
        [self displayIfNeeded];
        [self invalidateShadow];
    }
}

- (void)replaceCatalog:(Catalog *)catalog {
    catalog_free(_catalog);
    _catalog = catalog;
    [self configureCatalog];
    if (self.isVisible) [self updateResultsKeepingSelection:YES];
}

typedef bool (^VisitApp)(const char *);
static bool isExcluded(void *context, const char *path) {
    return ((__bridge VisitApp)context)(path);
}

- (void)configureCatalog {
    NSMutableArray *paths = [NSMutableArray array];
    NSSet *excluded = _settings.excludedPaths;
    VisitApp visit = ^bool(const char *path) {
        NSString *name = [NSFileManager.defaultManager stringWithFileSystemRepresentation:path
                                                                                   length:strlen(path)];
        if (!name) return false;
        [paths addObject:name];
        return [excluded containsObject:name];
    };
    catalog_configure(_catalog, (__bridge void *)visit, isExcluded);
    _appPaths = [paths copy];
}

- (void)controlTextDidChange:(NSNotification *__unused)note {
    _browsing = NO;
    [self updateResultsKeepingSelection:NO];
}

- (BOOL)control:(NSControl *__unused)control textView:(NSTextView *__unused)editor
        doCommandBySelector:(SEL)command {
    if (command == @selector(cancelOperation:)) {
        [self orderOut:nil];
        return YES;
    }
    if (command == @selector(moveDown:) || command == @selector(moveUp:)) {
        if (command == @selector(moveDown:) && _settings.browseOnDown && !_browsing &&
            !_surface.input.stringValue.length) {
            _browsing = YES;
            [self updateResultsKeepingSelection:NO];
            return YES;
        }
        [_surface.results moveSelectionBy:command == @selector(moveDown:) ? 1 : -1];
        return YES;
    }
    if (command != @selector(insertNewline:)) return NO;
    [self openSelectedApp];
    return YES;
}

- (void)openSelectedApp {
    NSURL *url = _surface.results.selectedApp;
    if (!url) return;
    [self orderOut:nil];
    NSWorkspaceOpenConfiguration *config = NSWorkspaceOpenConfiguration.configuration;
    [NSWorkspace.sharedWorkspace openApplicationAtURL:url configuration:config
                                    completionHandler:^(NSRunningApplication *__unused app, NSError *error) {
        if (error) dispatch_async(dispatch_get_main_queue(), ^{
            [[NSAlert alertWithError:error] runModal];
        });
    }];
}

- (void)dealloc { catalog_free(_catalog); }
@end
