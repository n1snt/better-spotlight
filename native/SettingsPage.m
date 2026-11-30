#import "SettingsPage.h"

NSTabViewItem *settingsPage(NSString *tab, NSString *heading, NSView *body, BOOL fill) {
    NSTabViewItem *item = [[NSTabViewItem alloc] initWithIdentifier:tab];
    item.label = tab;
    NSView *page = [NSView new];
    NSTextField *title = [NSTextField labelWithString:heading];
    title.font = [NSFont systemFontOfSize:18 weight:NSFontWeightSemibold];
    for (NSView *view in @[title, body]) {
        view.translatesAutoresizingMaskIntoConstraints = NO;
        [page addSubview:view];
    }
    [NSLayoutConstraint activateConstraints:@[
        [title.leadingAnchor constraintEqualToAnchor:page.leadingAnchor constant:20],
        [title.topAnchor constraintEqualToAnchor:page.topAnchor constant:20],
        [body.leadingAnchor constraintEqualToAnchor:title.leadingAnchor],
        [body.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:16],
        [body.trailingAnchor constraintEqualToAnchor:page.trailingAnchor constant:-20],
        fill ? [body.bottomAnchor constraintEqualToAnchor:page.bottomAnchor constant:-16]
             : [body.bottomAnchor constraintLessThanOrEqualToAnchor:page.bottomAnchor constant:-16],
    ]];
    item.view = page;
    return item;
}
