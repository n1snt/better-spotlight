#import "../native/CurrencyRates.h"

// Fixed reference quotes: 1 USD buys 80 INR or 0.8 GBP, so 100 GBP buys 10,000 INR.
static NSDictionary *payload(NSDate *date) {
    NSISO8601DateFormatter *format = [NSISO8601DateFormatter new];
    NSString *day = [[format stringFromDate:date] substringToIndex:10];
    return @{@"date":day, @"usd":@{@"usd":@1, @"inr":@80, @"gbp":@0.8}};
}

static NSInteger requests;
static NSInteger status;
@interface RateServer : NSURLProtocol
@end
@implementation RateServer
+ (BOOL)canInitWithRequest:(NSURLRequest *__unused)request { return YES; }
+ (NSURLRequest *)canonicalRequestForRequest:(NSURLRequest *)request { return request; }
- (void)startLoading {
    @synchronized (RateServer.class) { requests++; }
    NSHTTPURLResponse *response = [[NSHTTPURLResponse alloc] initWithURL:self.request.URL
        statusCode:status HTTPVersion:@"HTTP/1.1" headerFields:nil];
    [self.client URLProtocol:self didReceiveResponse:response cacheStoragePolicy:NSURLCacheStorageNotAllowed];
    NSData *data = [NSJSONSerialization dataWithJSONObject:payload(NSDate.date) options:0 error:nil];
    [self.client URLProtocol:self didLoadData:data];
    [self.client URLProtocolDidFinishLoading:self];
}
- (void)stopLoading {}
@end

static void waitFor(BOOL (^condition)(void)) {
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:4];
    while (!condition() && deadline.timeIntervalSinceNow > 0)
        [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.005]];
    assert(condition());
}

static void checkCache(NSURL *file, NSURLSession *session, NSLocale *locale,
                       NSDictionary *record, NSInteger expectedRequests, BOOL available) {
    if (record) {
        NSData *data = [NSJSONSerialization dataWithJSONObject:record options:0 error:nil];
        assert([data writeToURL:file atomically:YES]);
    }
    requests = 0;
    CurrencyAmount *amount = [CurrencyAmount parse:@"£100" locale:locale];
    CurrencyRates *rates = [[CurrencyRates alloc] initWithFile:file session:session];
    __block NSInteger changes = 0;
    __block NSString *result;
    __weak CurrencyRates *weakRates = rates;
    rates.didChange = ^{
        changes++;
        result = [weakRates resultFor:amount locale:locale];
        if (changes == 1 && record[@"fetched"])
            assert(weakRates.lastFetched.timeIntervalSince1970 == [record[@"fetched"] doubleValue]);
        if (changes == 1 && record && available) assert([result containsString:@"10,000.00"]);
    };
    assert([[rates resultFor:amount locale:locale] isEqual:@"Fetching rate…"]);
    assert(!rates.lastFetched);
    [rates resultFor:amount locale:locale];
    waitFor(^BOOL{ return changes == (expectedRequests ? 2 : 1); });
    if (available) assert([result isEqual:@"₹10,000.00"]);
    else assert([result isEqual:@"Rate unavailable"]);
    for (int i = 0; i < 5; i++) [rates resultFor:amount locale:locale];
    assert(requests == expectedRequests);
    if (expectedRequests) waitFor(^BOOL{
        NSData *data = [NSData dataWithContentsOfURL:file];
        NSDictionary *saved = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        return [saved[status == 200 ? @"fetched" : @"failed"] doubleValue] > NSDate.date.timeIntervalSince1970 - 60;
    });
}

int main(void) {
    @autoreleasepool {
        NSLocale *india = [NSLocale localeWithLocaleIdentifier:@"en_IN"];
        for (NSString *text in @[@"£100", @"100£", @"100 pounds", @"GBP 100"]) {
            CurrencyAmount *amount = [CurrencyAmount parse:text locale:india];
            assert([amount.code isEqual:@"GBP"] && amount.amount.doubleValue == 100);
        }
        for (NSString *text in @[@"£", @"USD", @"$", @"4", @"1+2", @"100safari", @"2$3", @"1,,0 GBP"])
            assert(![CurrencyAmount parse:text locale:india]);
        for (NSString *code in NSLocale.ISOCurrencyCodes)
            assert([[CurrencyAmount parse:[@"1 " stringByAppendingString:code] locale:india].code isEqual:code]);
        assert([[CurrencyAmount parse:@"100$" locale:india].code isEqual:@"USD"]);
        assert([CurrencyAmount parse:@"-₹1,23,456.75" locale:india].amount.doubleValue == -123456.75);
        assert([CurrencyAmount parse:@"2,50 €" locale:[NSLocale localeWithLocaleIdentifier:@"de_DE"]].amount.doubleValue == 2.5);
        NSDate *now = NSDate.date;
        RateTable *table = [RateTable tableFromJSON:payload(now) now:now];
        NSDate *midnight = [[NSISO8601DateFormatter new] dateFromString:
            [table.dateLabel stringByAppendingString:@"T00:00:00Z"]];
        assert([table usableAt:[midnight dateByAddingTimeInterval:7*86400 - 1]]);
        assert(![table usableAt:[midnight dateByAddingTimeInterval:7*86400]]);
        assert([[table convert:[CurrencyAmount parse:@"1 JPY" locale:india] locale:india] isEqual:@"Rate unavailable"]);
        assert((![RateTable tableFromJSON:@{@"date":@"invalid", @"usd":@[]} now:now]));
        NSURL *folder = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString]];
        assert([NSFileManager.defaultManager createDirectoryAtURL:folder withIntermediateDirectories:YES attributes:nil error:nil]);
        NSURL *file = [folder URLByAppendingPathComponent:@"rates.json"];
        NSURLSessionConfiguration *config = NSURLSessionConfiguration.ephemeralSessionConfiguration;
        config.protocolClasses = @[RateServer.class];
        NSURLSession *session = [NSURLSession sessionWithConfiguration:config];
        status = 200;
        checkCache(file, session, india, nil, 1, YES);
        NSDictionary *fresh = @{@"table":payload(now), @"fetched":@(now.timeIntervalSince1970 - 86300)};
        checkCache(file, session, india, fresh, 0, YES);
        NSDictionary *stale = @{@"table":payload([now dateByAddingTimeInterval:-2*86400]),
                                @"fetched":@(now.timeIntervalSince1970 - 86401)};
        checkCache(file, session, india, stale, 1, YES);
        status = 503;
        checkCache(file, session, india, stale, 2, YES);
        checkCache(file, session, india, nil, 0, YES); // persisted backoff on relaunch
        NSDictionary *expired = @{@"table":payload([now dateByAddingTimeInterval:-8*86400]),
             @"fetched":@(now.timeIntervalSince1970 - 60), @"failed":@(now.timeIntervalSince1970 - 901)};
        checkCache(file, session, india, expired, 2, NO);
        [session finishTasksAndInvalidate];
        [NSFileManager.defaultManager removeItemAtURL:folder error:nil];
        puts("Currency parsing, conversion, cache persistence, refresh, expiry and retry passed.");
    }
    return 0;
}
