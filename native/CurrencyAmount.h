#import <Foundation/Foundation.h>

@interface CurrencyAmount : NSObject
@property(nonatomic, readonly) NSString *code;
@property(nonatomic, readonly) NSDecimalNumber *amount;
+ (instancetype)parse:(NSString *)query locale:(NSLocale *)locale;
@end
