#import "PointField.h"

@interface PointField () <NSTextFieldDelegate>
@end

@implementation PointField {
    NSStepper *_stepper;
    NSTextField *_range;
}

- (instancetype)initWithLabel:(NSString *)name minimum:(NSInteger)minimum maximum:(NSInteger)maximum {
    self = [super initWithFrame:NSZeroRect];
    if (!self) return nil;
    self.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    self.alignment = NSLayoutAttributeCenterY;
    self.spacing = 6;
    _input = [NSTextField textFieldWithString:@""];
    _input.alignment = NSTextAlignmentRight;
    _input.font = [NSFont monospacedDigitSystemFontOfSize:13 weight:NSFontWeightRegular];
    [_input.widthAnchor constraintEqualToConstant:60].active = YES;
    [_input setAccessibilityLabel:name];
    _input.delegate = self;
    _stepper = [NSStepper new];
    _stepper.minValue = minimum;
    _stepper.maxValue = maximum;
    _stepper.valueWraps = NO;
    _stepper.increment = 1;
    _stepper.target = self;
    _stepper.action = @selector(step:);
    [_stepper setAccessibilityLabel:[@"Adjust " stringByAppendingString:name.lowercaseString]];
    _range = [NSTextField labelWithString:[NSString stringWithFormat:@"%ld–%ld pt", (long)minimum, (long)maximum]];
    _range.font = [NSFont systemFontOfSize:12];
    [_input setAccessibilityHelp:[@"Enter a whole number: " stringByAppendingString:_range.stringValue]];
    [self addArrangedSubview:_input];
    [self addArrangedSubview:_stepper];
    [self setCustomSpacing:12 afterView:_stepper];
    [self addArrangedSubview:_range];
    return self;
}

- (BOOL)valid {
    NSString *text = _input.stringValue;
    NSCharacterSet *digits = [NSCharacterSet characterSetWithCharactersInString:@"0123456789"];
    return text.length && [text rangeOfCharacterFromSet:digits.invertedSet].location == NSNotFound &&
           self.value >= _stepper.minValue && self.value <= _stepper.maxValue;
}

- (NSInteger)value { return _input.integerValue; }
- (void)setValue:(NSInteger)value {
    _input.integerValue = value;
    [self updateState];
}
- (void)updateState {
    BOOL valid = self.valid;
    _range.stringValue = [NSString stringWithFormat:@"%@%ld–%ld pt", valid ? @"" : @"Enter ",
                          (long)_stepper.minValue, (long)_stepper.maxValue];
    _range.textColor = valid ? NSColor.secondaryLabelColor : NSColor.systemRedColor;
    _stepper.enabled = valid;
    if (valid) _stepper.integerValue = self.value;
}
- (void)step:(NSStepper *)sender { self.value = sender.integerValue; }
- (void)controlTextDidChange:(NSNotification *__unused)note { [self updateState]; }
@end
