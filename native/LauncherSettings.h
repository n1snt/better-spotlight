#import <Foundation/Foundation.h>

enum { MinWidth = 320, DefaultWidth = 560, MaxWidth = 1200,
       DefaultRadius = 15, MaxRadius = 30,
       MinResultHeight = 36, DefaultResultHeight = 48, MaxResultHeight = 72 };

@interface LauncherSettings : NSObject
@property(nonatomic, copy) NSString *placeholder;
@property(nonatomic) NSInteger width;
@property(nonatomic) NSInteger radius;
@property(nonatomic) NSInteger resultHeight;
@property(nonatomic) BOOL calculator;
@property(nonatomic) BOOL currency;
@property(nonatomic) BOOL browseOnDown;
@property(nonatomic) BOOL glass;
@property(nonatomic, copy) NSSet<NSString *> *excludedPaths;
- (instancetype)initWithDefaults:(NSUserDefaults *)defaults;
- (void)saveToDefaults:(NSUserDefaults *)defaults;
@end
