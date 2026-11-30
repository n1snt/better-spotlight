#import "ResultsList.h"

@interface SearchSurface : NSView
@property(nonatomic, readonly) NSTextField *input;
@property(nonatomic, readonly) ResultsList *results;
@property(nonatomic) BOOL solidBackground;
@property(nonatomic) CGFloat cornerRadius;
@property(nonatomic) BOOL showsNoMatches;
@end

static const CGFloat searchBarHeight = 60;
static const CGFloat resultsPadding = 8;
