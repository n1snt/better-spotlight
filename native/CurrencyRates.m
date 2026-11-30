#import "CurrencyRates.h"

static const NSTimeInterval refreshInterval = 24 * 60 * 60;
static const NSTimeInterval failureBackoff = 15 * 60;

static id decode(NSData *data) {
    if (!data.length || data.length > 1024 * 1024) return nil;
    return [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
}

static NSDate *timestamp(id value, NSDate *now) {
    if (![value isKindOfClass:NSNumber.class]) return nil;
    double seconds = [value doubleValue];
    if (seconds <= 0 || seconds > now.timeIntervalSince1970) return nil;
    return [NSDate dateWithTimeIntervalSince1970:seconds];
}

@implementation CurrencyRates {
    NSURL *_file;
    NSURLSession *_session;
    dispatch_queue_t _disk;
    BOOL _loaded, _busy;
    RateTable *_table;
    NSDictionary *_payload;
    NSDate *_fetched, *_failed;
}

- (instancetype)init {
    NSURL *base = [NSFileManager.defaultManager URLsForDirectory:NSCachesDirectory inDomains:NSUserDomainMask].firstObject;
    NSURL *file = [base URLByAppendingPathComponent:@"local.better-spotlight/currency-rates.json"];
    NSURLSessionConfiguration *config = NSURLSessionConfiguration.ephemeralSessionConfiguration;
    config.requestCachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
    config.timeoutIntervalForResource = 12;
    return [self initWithFile:file session:[NSURLSession sessionWithConfiguration:config]];
}

- (instancetype)initWithFile:(NSURL *)file session:(NSURLSession *)session {
    self = [super init];
    if (!self) return nil;
    _file = file;
    _session = session;
    _disk = dispatch_queue_create("local.better-spotlight.currency-cache", DISPATCH_QUEUE_SERIAL);
    return self;
}

- (void)readCache {
    _busy = YES;
    dispatch_async(_disk, ^{
        id record = decode([NSData dataWithContentsOfURL:self->_file]);
        if (![record isKindOfClass:NSDictionary.class]) record = nil;
        NSDate *now = NSDate.date;
        NSDictionary *payload = record[@"table"];
        RateTable *table = [RateTable tableFromJSON:payload now:now];
        NSDate *fetched = table ? timestamp(record[@"fetched"], now) : nil;
        NSDate *failed = timestamp(record[@"failed"], now);
        dispatch_async(dispatch_get_main_queue(), ^{
            self->_table = table;
            self->_payload = table ? payload : nil;
            self->_fetched = fetched;
            self->_failed = failed;
            self->_busy = NO;
            self->_loaded = YES;
            if (self.didChange) self.didChange();
        });
    });
}

- (void)writeCache {
    NSDictionary *record = @{@"table":_payload ?: @{}, @"fetched":@(_fetched.timeIntervalSince1970),
                             @"failed":@(_failed.timeIntervalSince1970)};
    dispatch_async(_disk, ^{
        NSURL *directory = self->_file.URLByDeletingLastPathComponent;
        NSError *error = nil;
        if ([NSFileManager.defaultManager createDirectoryAtURL:directory withIntermediateDirectories:YES
                                                    attributes:nil error:&error]) {
            NSData *data = [NSJSONSerialization dataWithJSONObject:record options:0 error:&error];
            [data writeToURL:self->_file options:NSDataWritingAtomic error:&error];
        }
        if (error) NSLog(@"Could not persist currency rates: %@", error.localizedDescription);
    });
}

- (void)fetchUsingFallback:(BOOL)fallback {
    _busy = YES;
    NSURL *url = [NSURL URLWithString:fallback ?
        @"https://latest.currency-api.pages.dev/v1/currencies/usd.min.json" :
        @"https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@latest/v1/currencies/usd.min.json"];
    [[_session dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        BOOL ok = !error && [(NSHTTPURLResponse *)response statusCode] == 200;
        NSDictionary *payload = ok ? decode(data) : nil;
        NSDate *now = NSDate.date;
        RateTable *table = [RateTable tableFromJSON:payload now:now];
        dispatch_async(dispatch_get_main_queue(), ^{
            BOOL usable = [table usableAt:now] && (!self->_table ||
                [table.dateLabel compare:self->_table.dateLabel] != NSOrderedAscending);
            if (!usable && !fallback) {
                [self fetchUsingFallback:YES];
                return;
            }
            if (usable) {
                self->_table = table;
                self->_payload = payload;
                self->_fetched = now;
                self->_failed = nil;
            } else {
                self->_failed = now;
            }
            self->_busy = NO;
            [self writeCache];
            if (self.didChange) self.didChange();
        });
    }] resume];
}

- (NSDate *)lastFetched { return _fetched; }

- (NSString *)resultFor:(CurrencyAmount *)amount locale:(NSLocale *)locale {
    NSDate *now = NSDate.date;
    BOOL usable = [_table usableAt:now];
    if (!_busy) {
        if (!_loaded) [self readCache];
        else if ((!_failed || [now timeIntervalSinceDate:_failed] >= failureBackoff) &&
                 (!usable || !_fetched || [now timeIntervalSinceDate:_fetched] >= refreshInterval))
            [self fetchUsingFallback:NO];
    }
    if (usable) return [_table convert:amount locale:locale];
    return _busy ? @"Fetching rate…" : @"Rate unavailable";
}
@end
