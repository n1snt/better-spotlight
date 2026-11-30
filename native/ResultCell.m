#import "ResultCell.h"

@implementation ResultCell {
    NSOperation *_pending;
    NSTextField *_date;
}

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    NSImageView *icon = [NSImageView new];
    icon.imageScaling = NSImageScaleProportionallyUpOrDown;
    [icon setAccessibilityElement:NO];
    [self addSubview:icon];
    self.imageView = icon;
    NSTextField *label = [NSTextField labelWithString:@""];
    label.font = [NSFont systemFontOfSize:15 weight:NSFontWeightMedium];
    label.lineBreakMode = NSLineBreakByTruncatingTail;
    [self addSubview:label];
    self.textField = label;
    return self;
}

- (void)layout {
    [super layout];
    CGFloat iconSize = MIN(32, NSHeight(self.bounds) - 8);
    self.imageView.frame = NSMakeRect(10, floor((NSHeight(self.bounds) - iconSize) / 2), iconSize, iconSize);
    CGFloat height = self.textField.intrinsicContentSize.height;
    CGFloat textX = self.imageView.hidden ? 10 : NSMaxX(self.imageView.frame) + 11;
    CGFloat end = NSWidth(self.bounds) - 10;
    if (_date && !_date.hidden) {
        NSSize size = _date.intrinsicContentSize;
        CGFloat width = ceil(size.width) + 6;
        CGFloat rightEdge = NSWidth(self.bounds) - 16;
        _date.frame = NSMakeRect(rightEdge - width, floor((NSHeight(self.bounds) - size.height) / 2),
                                 width, size.height);
        end = NSMinX(_date.frame) - 12;
    }
    self.textField.frame = NSMakeRect(textX, floor((NSHeight(self.bounds) - height) / 2),
                                      MAX(0, end - textX), height);
}

- (void)showTitle:(NSString *)title symbol:(NSString *)symbol fetched:(NSDate *)fetched {
    [_pending cancel];
    _pending = nil;
    self.textField.stringValue = title;
    self.toolTip = title;
    self.imageView.hidden = !symbol;
    self.imageView.image = symbol ? [NSImage imageWithSystemSymbolName:symbol accessibilityDescription:nil] : nil;
    if (fetched) {
        if (!_date) {
            _date = [NSTextField labelWithString:@""];
            _date.font = [NSFont systemFontOfSize:12];
            _date.textColor = NSColor.secondaryLabelColor;
            [_date setAccessibilityLabel:@"Rates last fetched"];
            [self addSubview:_date];
        }
        static NSDateFormatter *format;
        if (!format) {
            format = [NSDateFormatter new];
            format.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
            format.dateFormat = @"dd/MM/yyyy";
        }
        format.timeZone = NSTimeZone.localTimeZone;
        _date.stringValue = [format stringFromDate:fetched];
        _date.toolTip = [@"Last fetched: " stringByAppendingString:_date.stringValue];
        self.toolTip = [NSString stringWithFormat:@"%@\n%@", title, _date.toolTip];
    }
    _date.hidden = !fetched;
    self.needsLayout = YES;
}

- (void)loadIconForURL:(NSURL *)url cache:(NSCache<NSURL *, NSImage *> *)cache
                 queue:(NSOperationQueue *)queue {
    NSImage *cached = [cache objectForKey:url];
    if (cached) {
        self.imageView.image = cached;
        return;
    }
    NSBlockOperation *request = [NSBlockOperation new];
    _pending = request;
    __weak NSOperation *token = request;
    __weak ResultCell *cell = self;
    [request addExecutionBlock:^{
        NSOperation *operation = token;
        NSImage *icon = nil;
        if (![url getResourceValue:&icon forKey:NSURLEffectiveIconKey error:nil] || !icon) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (operation.cancelled) return;
            [cache setObject:icon forKey:url];
            cell.imageView.image = icon;
        });
    }];
    [queue addOperation:request];
}
@end
