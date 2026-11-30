#import "CurrencyAmount.h"

@interface RateTable : NSObject
@property(nonatomic, readonly) NSString *dateLabel;
+ (instancetype)tableFromJSON:(id)json now:(NSDate *)now;
- (BOOL)usableAt:(NSDate *)now;
- (NSString *)convert:(CurrencyAmount *)input locale:(NSLocale *)locale;
@end
