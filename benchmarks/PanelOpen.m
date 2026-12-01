#import "../native/Launcher.h"
#import <QuartzCore/QuartzCore.h>

// Keep the displayed rows identical across Macs to isolate panel rendering.
void catalog_free(Catalog *catalog) { assert(catalog == NULL); }
void catalog_configure(Catalog *__unused catalog, void *__unused context, bool (*__unused excluded)(void *, const char *)) {}
void launcher_query(const Catalog *__unused catalog, const char *input, bool __unused calculator,
                    void *context, void (*show)(void *, const char *, const char *)) {
    NSString *query = [NSString stringWithUTF8String:input];
    for (NSString *name in @[@"Safari", @"Shortcuts", @"Siri", @"Stickies", @"Stocks", @"Messages", @"Photos"]) {
        if (![name localizedCaseInsensitiveContainsString:query]) continue;
        NSString *path = [@"/System/Applications" stringByAppendingPathComponent:
                              [name stringByAppendingPathExtension:@"app"]];
        show(context, NULL, path.fileSystemRepresentation);
    }
}

static double finishFrame(LauncherPanel *panel, CFTimeInterval start) {
    [panel displayIfNeeded];
    [CATransaction flush];
    return (CACurrentMediaTime() - start) * 1000;
}

static void report(NSString *label, NSMutableArray<NSNumber *> *samples) {
    [samples sortUsingSelector:@selector(compare:)];
    printf("%s (40 samples): median %.2f ms, p95 %.2f ms\n", label.UTF8String,
           (samples[19].doubleValue + samples[20].doubleValue) / 2, samples[37].doubleValue);
}

int main(void) {
    @autoreleasepool {
        [NSApplication.sharedApplication setActivationPolicy:NSApplicationActivationPolicyAccessory];
        [NSApp finishLaunching];
        LauncherSettings *settings = [LauncherSettings new];
        settings.width = 398;
        LauncherPanel *panel = [[LauncherPanel alloc] initWithSettings:settings];
        NSMutableArray<NSNumber *> *warm = [NSMutableArray array];
        NSMutableArray<NSNumber *> *expansions = [NSMutableArray array];
        NSMutableArray<NSNumber *> *unchanged = [NSMutableArray array];
        for (int i = 0; i <= 40; i++) {
            @autoreleasepool {
                CFTimeInterval start = CACurrentMediaTime();
                [panel present];
                double ms = finishFrame(panel, start);
                if (!panel.isKeyWindow || !panel.isVisible || ![panel.firstResponder isKindOfClass:NSTextView.class]) {
                    fprintf(stderr, "The panel did not open with a text editor.\n");
                    return 1;
                }
                if (i == 0) printf("First prepared panel open: %.2f ms\n", ms);
                else [warm addObject:@(ms)];
                NSTextView *editor = (NSTextView *)panel.firstResponder;
                assert(editor.string.length == 0);
                CGFloat collapsed = NSHeight(panel.frame);
                start = CACurrentMediaTime();
                [editor insertText:@"s" replacementRange:NSMakeRange(0, 0)];
                ms = finishFrame(panel, start);
                assert(NSHeight(panel.frame) > collapsed);
                if (i > 0) [expansions addObject:@(ms)];
                [editor insertText:@"a" replacementRange:NSMakeRange(1, 0)];
                [panel displayIfNeeded];
                [CATransaction flush];
                start = CACurrentMediaTime();
                [editor insertText:@"f" replacementRange:NSMakeRange(2, 0)];
                ms = finishFrame(panel, start);
                if (i > 0) [unchanged addObject:@(ms)];
                // Leave a populated list for the next timed reopen.
                [panel orderOut:nil];
                [CATransaction flush];
                [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.03]];
            }
        }
        report(@"Reopen after dismissing Safari", warm);
        report(@"Seven-row expansion", expansions);
        report(@"Same Safari row (sa → saf)", unchanged);
    }
    return 0;
}
