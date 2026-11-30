#import <AppKit/AppKit.h>

@interface ExcludedAppsView : NSStackView
@property(nonatomic, copy) NSArray<NSString *> *appPaths;
@property(nonatomic, copy) NSSet<NSString *> *excludedPaths;
@end
