#import <AppKit/AppKit.h>

@interface PointField : NSStackView
@property(nonatomic) NSInteger value;
@property(nonatomic, readonly) BOOL valid;
@property(nonatomic, readonly) NSTextField *input;
- (instancetype)initWithLabel:(NSString *)name minimum:(NSInteger)minimum maximum:(NSInteger)maximum;
@end
