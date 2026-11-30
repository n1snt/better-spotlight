#import "RateTable.h"

// UI-facing methods and change notifications run on the main thread.
@interface CurrencyRates : NSObject
@property(nonatomic, copy) dispatch_block_t didChange;
@property(nonatomic, readonly) NSDate *lastFetched;
- (instancetype)initWithFile:(NSURL *)file session:(NSURLSession *)session;
- (NSString *)resultFor:(CurrencyAmount *)amount locale:(NSLocale *)locale;
@end
