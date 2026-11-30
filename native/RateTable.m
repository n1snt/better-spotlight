#import "RateTable.h"

@implementation RateTable {
    NSDate *_published;
    NSDictionary<NSString *, NSNumber *> *_rates;
}

+ (instancetype)tableFromJSON:(id)json now:(NSDate *)now {
    if (![json isKindOfClass:NSDictionary.class]) return nil;
    NSString *label = json[@"date"];
    NSDictionary *rates = json[@"usd"];
    if (![label isKindOfClass:NSString.class] || label.length != 10 ||
        ![rates isKindOfClass:NSDictionary.class] || rates.count < 2 || ![rates[@"usd"] isEqual:@1]) return nil;
    NSDateFormatter *format = [NSDateFormatter new];
    format.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    format.timeZone = [NSTimeZone timeZoneForSecondsFromGMT:0];
    format.dateFormat = @"yyyy-MM-dd";
    NSDate *date = [format dateFromString:label];
    if (!date || ![[format stringFromDate:date] isEqual:label] || [date compare:now] == NSOrderedDescending) return nil;
    NSMutableDictionary *valid = [NSMutableDictionary dictionary];
    for (NSString *code in rates) {
        NSNumber *rate = rates[code];
        if (![code isKindOfClass:NSString.class] || code.length != 3 || ![rate isKindOfClass:NSNumber.class] ||
            CFGetTypeID((__bridge CFTypeRef)rate) == CFBooleanGetTypeID() || !isfinite(rate.doubleValue) ||
            rate.doubleValue <= 0) continue;
        valid[code.uppercaseString] = rate;
    }
    if (!valid[@"USD"] || valid.count < 2) return nil;
    RateTable *table = [self new];
    table->_rates = valid;
    table->_published = date;
    table->_dateLabel = [label copy];
    return table;
}

- (BOOL)usableAt:(NSDate *)now {
    NSTimeInterval age = [now timeIntervalSinceDate:_published];
    return age >= 0 && age < 7 * 86400;
}

- (NSString *)convert:(CurrencyAmount *)input locale:(NSLocale *)locale {
    NSString *target = locale.currencyCode;
    if (!target) return @"No currency for this region";
    NSNumber *from = _rates[input.code], *to = _rates[target];
    if (!from || !to) return @"Rate unavailable";
    double value = input.amount.doubleValue * (to.doubleValue / from.doubleValue);
    if (!isfinite(value)) return @"Amount out of range";
    NSNumberFormatter *format = [NSNumberFormatter new];
    format.locale = locale;
    format.numberStyle = NSNumberFormatterCurrencyStyle;
    format.currencyCode = target;
    return [format stringFromNumber:@(value)] ?: @"Amount out of range";
}
@end
