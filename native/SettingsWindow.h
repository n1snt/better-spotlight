#import <AppKit/AppKit.h>
#import "LauncherSettings.h"

@interface SettingsWindow : NSWindowController
@property(nonatomic, copy) NSArray<NSString *> *appPaths;
- (instancetype)initWithDefaults:(NSUserDefaults *)defaults onSave:(void (^)(LauncherSettings *))save;
- (void)present;
@end
