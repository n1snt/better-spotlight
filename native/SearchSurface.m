#import "SearchSurface.h"

@implementation SearchSurface {
    NSImageView *_lens;
    NSTextField *_noMatches;
}

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    _lens = [NSImageView imageViewWithImage:[NSImage imageWithSystemSymbolName:@"magnifyingglass"
                                                     accessibilityDescription:nil]];
    _lens.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize:19
                                                                                weight:NSFontWeightMedium];
    _lens.contentTintColor = NSColor.secondaryLabelColor;
    [_lens setAccessibilityElement:NO];
    [self addSubview:_lens];

    _input = [NSTextField new];
    _input.font = [NSFont systemFontOfSize:23 weight:NSFontWeightRegular];
    _input.bordered = NO;
    _input.drawsBackground = NO;
    _input.usesSingleLineMode = YES;
    ((NSTextFieldCell *)_input.cell).scrollable = YES;
    _input.lineBreakMode = NSLineBreakByClipping;
    _input.focusRingType = NSFocusRingTypeNone;
    [_input setAccessibilityLabel:@"App name or calculation"];
    [self addSubview:_input];
    _noMatches = [NSTextField labelWithString:@"No matches"];
    _noMatches.font = [NSFont systemFontOfSize:12 weight:NSFontWeightRegular];
    _noMatches.textColor = NSColor.secondaryLabelColor;
    _noMatches.hidden = YES;
    [self addSubview:_noMatches];
    _results = [[ResultsList alloc] initWithFrame:NSMakeRect(0, 0, NSWidth(frame), 0)];
    _results.hidden = YES;
    [self addSubview:_results];
    return self;
}

- (BOOL)isFlipped { return YES; }

- (BOOL)showsNoMatches { return !_noMatches.hidden; }
- (void)setShowsNoMatches:(BOOL)show {
    if (self.showsNoMatches == show) return;
    _noMatches.hidden = !show;
    self.needsLayout = YES;
}

- (void)layout {
    [super layout];
    CGFloat width = NSWidth(self.bounds);
    _lens.frame = NSMakeRect(18, 18, 24, 24);
    CGFloat fieldHeight = _input.intrinsicContentSize.height;
    CGFloat end = width - 18;
    if (self.showsNoMatches) {
        NSSize size = _noMatches.intrinsicContentSize;
        _noMatches.frame = NSMakeRect(end - size.width, floor((searchBarHeight - size.height) / 2),
                                      size.width, size.height);
        end = NSMinX(_noMatches.frame) - 12;
    }
    _input.frame = NSMakeRect(52, floor((searchBarHeight - fieldHeight) / 2),
                               MAX(0, end - 52), fieldHeight);
    _results.frame = NSMakeRect(8, searchBarHeight + resultsPadding, width - 16,
                                 MAX(0, NSHeight(self.bounds) - searchBarHeight - 2 * resultsPadding));
}

- (void)drawRect:(NSRect)__unused rect {
    if (self.solidBackground) {
        NSBezierPath *outline = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, 0.5, 0.5)
                                                               xRadius:self.cornerRadius yRadius:self.cornerRadius];
        [NSColor.windowBackgroundColor setFill];
        [outline fill];
        [NSColor.separatorColor setStroke];
        [outline stroke];
    }
    if (!_results.hidden) {
        [NSColor.separatorColor setFill];
        [NSBezierPath fillRect:NSMakeRect(16, searchBarHeight, NSWidth(self.bounds) - 32, 0.5)];
    }
}
@end
