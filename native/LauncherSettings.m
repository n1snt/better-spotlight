#import "LauncherSettings.h"

static NSInteger numberInRange(id value, NSInteger low, NSInteger high, NSInteger fallback) {
    if (![value isKindOfClass:NSNumber.class]) return fallback;
    double n = [value doubleValue];
    return n >= low && n <= high && n == floor(n) ? (NSInteger)n : fallback;
}

@implementation LauncherSettings
- (instancetype)init {
    self = [super init];
    if (!self) return nil;
    _placeholder = @"";
    _width = DefaultWidth;
    _radius = DefaultRadius;
    _resultHeight = DefaultResultHeight;
    _calculator = YES;
    _currency = YES;
    _browseOnDown = YES;
    _glass = YES;
    _excludedPaths = [NSSet set];
    return self;
}

- (instancetype)initWithDefaults:(NSUserDefaults *)defaults {
    self = [self init];
    if (!self) return nil;
    NSDictionary *values = [defaults dictionaryForKey:@"LauncherSettings"];
    if ([values[@"placeholder"] isKindOfClass:NSString.class]) self.placeholder = values[@"placeholder"];
    _width = numberInRange(values[@"width"], MinWidth, MaxWidth, _width);
    _radius = numberInRange(values[@"radius"], 0, MaxRadius, _radius);
    _resultHeight = numberInRange(values[@"resultHeight"], MinResultHeight, MaxResultHeight, _resultHeight);
    _calculator = numberInRange(values[@"calculator"], 0, 1, _calculator);
    _currency = numberInRange(values[@"currency"], 0, 1, _currency);
    _browseOnDown = numberInRange(values[@"browseOnDown"], 0, 1, _browseOnDown);
    _glass = numberInRange(values[@"glass"], 0, 1, _glass);
    NSArray *paths = values[@"excludedPaths"];
    if ([paths isKindOfClass:NSArray.class]) {
        NSMutableSet *valid = [NSMutableSet set];
        for (id path in paths) {
            if ([path isKindOfClass:NSString.class] && [path isAbsolutePath]) [valid addObject:path];
        }
        self.excludedPaths = valid;
    }
    return self;
}

- (void)saveToDefaults:(NSUserDefaults *)defaults {
    [defaults setObject:@{@"placeholder":self.placeholder, @"width":@(self.width),
                          @"radius":@(self.radius), @"resultHeight":@(self.resultHeight), @"calculator":@(self.calculator),
                          @"currency":@(self.currency), @"glass":@(self.glass), @"browseOnDown":@(self.browseOnDown),
                          @"excludedPaths":self.excludedPaths.allObjects}
                 forKey:@"LauncherSettings"];
}
@end
