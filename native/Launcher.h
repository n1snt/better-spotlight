#import <AppKit/AppKit.h>
#import "LauncherSettings.h"

typedef struct Catalog Catalog;
Catalog *catalog_load(void);
void catalog_free(Catalog *catalog);
void catalog_configure(Catalog *catalog, void *context, bool (*excluded)(void *, const char *));
// Calls show synchronously for every ranked match, or once with a null path for arithmetic.
void launcher_query(const Catalog *catalog, const char *input, bool calculator, void *context,
                    void (*show)(void *, const char *, const char *));

@interface LauncherPanel : NSPanel
@property(nonatomic, copy) dispatch_block_t openSettings;
@property(nonatomic, readonly) NSArray<NSString *> *appPaths;
- (instancetype)init;
- (instancetype)initWithSettings:(LauncherSettings *)settings;
- (void)applySettings:(LauncherSettings *)settings;
- (void)present;
- (void)replaceCatalog:(Catalog *)catalog;
@end

BOOL installHotKey(dispatch_block_t toggle);
void removeHotKey(void);
