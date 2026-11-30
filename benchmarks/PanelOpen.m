#import "../native/Launcher.h"
#import <QuartzCore/QuartzCore.h>

// Keep the displayed rows identical across Macs to isolate panel rendering.
void catalog_free(Catalog *catalog) { assert(catalog == NULL); }
void catalog_configure(Catalog *__unused catalog, void *__unused context, bool (*__unused excluded)(void *, const char *)) {}
void launcher_query(const Catalog *__unused catalog, const char *input, bool __unused calculator,
                    void *context, void (*show)(void *, const char *, const char *)) {
    assert(strcmp(input, "s") == 0);
    for (NSString *name in @[@"Safari", @"Shortcuts", @"Siri", @"Stickies", @"Stocks", @"Messages", @"Photos"]) {
        NSString *path = [@"/System/Applications" stringByAppendingPathComponent:
                              [name stringByAppendingPathExtension:@"app"]];
        show(context, NULL, path.fileSystemRepresentation);
    }
}

int main(void) {
    @autoreleasepool {
        [NSApplication.sharedApplication setActivationPolicy:NSApplicationActivationPolicyAccessory];
        [NSApp finishLaunching];
        LauncherPanel *panel = [[LauncherPanel alloc] init];
        NSMutableArray<NSNumber *> *warm = [NSMutableArray array];
        NSMutableArray<NSNumber *> *expansions = [NSMutableArray array];
        for (int i = 0; i <= 40; i++) {
            @autoreleasepool {
                CFTimeInterval start = CACurrentMediaTime();
                [panel present];
                [panel displayIfNeeded];
                [CATransaction flush];
                double ms = (CACurrentMediaTime() - start) * 1000;
                if (!panel.isKeyWindow || !panel.isVisible || ![panel.firstResponder isKindOfClass:NSTextView.class]) {
                    fprintf(stderr, "The panel did not open with a text editor.\n");
                    return 1;
                }
                if (i == 0) printf("First prepared panel open: %.2f ms\n", ms);
                else [warm addObject:@(ms)];
                NSTextView *editor = (NSTextView *)panel.firstResponder;
                CGFloat collapsed = NSHeight(panel.frame);
                start = CACurrentMediaTime();
                [editor insertText:@"s" replacementRange:NSMakeRange(0, 0)];
                [panel displayIfNeeded];
                [CATransaction flush];
                ms = (CACurrentMediaTime() - start) * 1000;
                assert(NSHeight(panel.frame) > collapsed);
                if (i > 0) [expansions addObject:@(ms)];
                [editor insertText:@"" replacementRange:NSMakeRange(0, 1)];
                [panel orderOut:nil];
                [CATransaction flush];
                [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.03]];
            }
        }
        [warm sortUsingSelector:@selector(compare:)];
        printf("Warm panel open p95 (40 samples): %.2f ms\n", warm[37].doubleValue);
        [expansions sortUsingSelector:@selector(compare:)];
        printf("Seven-row expansion p95 (40 samples): %.2f ms\n", expansions[37].doubleValue);
    }
    return 0;
}
