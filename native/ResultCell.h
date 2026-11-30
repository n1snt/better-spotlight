#import <AppKit/AppKit.h>

@interface ResultCell : NSTableCellView
- (void)showTitle:(NSString *)title symbol:(NSString *)symbol fetched:(NSDate *)fetched;
- (void)loadIconForURL:(NSURL *)url cache:(NSCache<NSURL *, NSImage *> *)cache
                 queue:(NSOperationQueue *)queue;
@end
