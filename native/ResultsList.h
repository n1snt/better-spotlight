#import <AppKit/AppKit.h>

@interface ResultsList : NSScrollView
@property(nonatomic, readonly) CGFloat desiredHeight;
@property(nonatomic) CGFloat rowHeight;
@property(nonatomic, readonly) NSURL *selectedApp;
@property(nonatomic, copy) dispatch_block_t openSelection;
- (void)showApps:(NSArray<NSURL *> *)apps message:(NSString *)message symbol:(NSString *)symbol fetched:(NSDate *)fetched
   keepSelection:(BOOL)keepSelection;
- (void)moveSelectionBy:(NSInteger)delta;
@end
