#import "CurrencyAmount.h"

// Codes always win; an ambiguous localized name/symbol needs an explicit alias or ISO code.
static void addAlias(NSMutableDictionary *map, NSString *name, NSString *code) {
    if (!name.length) return;
    NSString *key = name.lowercaseString;
    if (!map[key]) map[key] = code;
    else if (![map[key] isEqual:code]) map[key] = NSNull.null;
}

static NSDictionary *currencyNames(NSLocale *locale) {
    static NSLocale *previous;
    static NSDictionary *names;
    if ([previous isEqual:locale]) return names;
    NSLocale *english = [[NSLocale alloc] initWithLocaleIdentifier:@"en_US"];
    NSMutableDictionary *map = [NSMutableDictionary dictionary];
    for (NSString *code in NSLocale.ISOCurrencyCodes) {
        for (NSLocale *language in @[english, locale]) {
            NSString *name = [language localizedStringForCurrencyCode:code];
            addAlias(map, name, code);
            addAlias(map, [language displayNameForKey:NSLocaleCurrencySymbol value:code], code);
            if (language == english && name.length && ![name hasSuffix:@"s"])
                addAlias(map, [name stringByAppendingString:@"s"], code);
        }
    }
    [map addEntriesFromDictionary:@{@"$":@"USD", @"dollar":@"USD", @"dollars":@"USD",
        @"£":@"GBP", @"pound":@"GBP", @"pounds":@"GBP", @"sterling":@"GBP",
        @"€":@"EUR", @"euros":@"EUR", @"¥":@"JPY", @"yen":@"JPY", @"yuan":@"CNY",
        @"₹":@"INR", @"rs":@"INR", @"rupee":@"INR", @"rupees":@"INR",
        @"₩":@"KRW", @"₽":@"RUB", @"₺":@"TRY", @"₫":@"VND", @"฿":@"THB",
        @"₱":@"PHP", @"₪":@"ILS", @"₦":@"NGN", @"₴":@"UAH", @"₡":@"CRC",
        @"₲":@"PYG", @"₸":@"KZT", @"₾":@"GEL", @"֏":@"AMD", @"₼":@"AZN"}];
    for (NSString *code in NSLocale.ISOCurrencyCodes) map[code.lowercaseString] = code;
    previous = [locale copy];
    names = [map copy];
    return names;
}

@implementation CurrencyAmount
+ (instancetype)parse:(NSString *)query locale:(NSLocale *)locale {
    if (query.length < 2 || query.length > 256) return nil;
    NSCharacterSet *digits = [NSCharacterSet characterSetWithCharactersInString:@"0123456789"];
    NSRange first = [query rangeOfCharacterFromSet:digits];
    if (first.location == NSNotFound) return nil;
    NSRange last = [query rangeOfCharacterFromSet:digits options:NSBackwardsSearch];
    NSCharacterSet *spaces = NSCharacterSet.whitespaceAndNewlineCharacterSet;
    NSString *prefix = [[query substringToIndex:first.location] stringByTrimmingCharactersInSet:spaces];
    NSString *suffix = [[query substringFromIndex:NSMaxRange(last)] stringByTrimmingCharactersInSet:spaces];
    NSString *decimal = locale.decimalSeparator ?: @".";
    NSString *group = locale.groupingSeparator ?: @",";
    NSString *sign = @"";
    if ([prefix hasPrefix:@"-"] || [prefix hasPrefix:@"+"]) {
        sign = [prefix substringToIndex:1];
        prefix = [[prefix substringFromIndex:1] stringByTrimmingCharactersInSet:spaces];
    }
    BOOL fractionOnly = [prefix hasSuffix:decimal];
    if (fractionOnly) prefix = [prefix substringToIndex:prefix.length - decimal.length];
    if (!sign.length && ([prefix hasSuffix:@"-"] || [prefix hasSuffix:@"+"])) {
        sign = [prefix substringFromIndex:prefix.length - 1];
        prefix = [[prefix substringToIndex:prefix.length - 1] stringByTrimmingCharactersInSet:spaces];
    }
    if ((prefix.length == 0) == (suffix.length == 0)) return nil;
    NSString *token = prefix.length ? prefix : suffix;
    if ([token rangeOfCharacterFromSet:NSCharacterSet.letterCharacterSet].location == NSNotFound &&
        [token rangeOfCharacterFromSet:NSCharacterSet.symbolCharacterSet].location == NSNotFound) return nil;
    NSString *code = currencyNames(locale)[token.lowercaseString];
    if (![code isKindOfClass:NSString.class]) return nil;

    NSString *number = [query substringWithRange:NSMakeRange(first.location, NSMaxRange(last) - first.location)];
    if (fractionOnly) number = [[@"0" stringByAppendingString:decimal] stringByAppendingString:number];
    NSArray<NSString *> *parts = [number componentsSeparatedByString:decimal];
    if (parts.count > 2) return nil;
    NSArray<NSString *> *groups = [parts.firstObject componentsSeparatedByString:group];
    NSCharacterSet *notDigits = digits.invertedSet;
    for (NSUInteger i = 0; i < groups.count; i++) {
        NSString *piece = groups[i];
        if (!piece.length || [piece rangeOfCharacterFromSet:notDigits].location != NSNotFound) return nil;
        if (groups.count > 1 && ((!i && piece.length > 3) ||
            (i && piece.length != 3 && !(i + 1 < groups.count && piece.length == 2 &&
              [locale.countryCode isEqualToString:@"IN"])))) return nil;
    }
    if (parts.count == 2 && [parts.lastObject rangeOfCharacterFromSet:notDigits].location != NSNotFound) return nil;
    NSString *normalized = [sign stringByAppendingString:[groups componentsJoinedByString:@""]];
    if (parts.count == 2) normalized = [normalized stringByAppendingFormat:@".%@", parts.lastObject];
    NSDecimalNumber *amount = [NSDecimalNumber decimalNumberWithString:normalized locale:@{NSLocaleDecimalSeparator:@"."}];
    if ([amount isEqual:NSDecimalNumber.notANumber] || !isfinite(amount.doubleValue)) return nil;
    CurrencyAmount *result = [self new];
    result->_code = code;
    result->_amount = amount;
    return result;
}
@end
