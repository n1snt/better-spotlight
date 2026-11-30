#import "Launcher.h"
#import <Carbon/Carbon.h>

static EventHotKeyRef hotKey;
static EventHandlerRef handler;
static dispatch_block_t togglePanel;
static BOOL shortcutHeld;
static const EventHotKeyID shortcutID = {'BSpL', 1};

static OSStatus handleKey(EventHandlerCallRef __unused next, EventRef event,
                          void *__unused context) {
    EventHotKeyID key;
    OSStatus status = GetEventParameter(event, kEventParamDirectObject, typeEventHotKeyID,
                                         NULL, sizeof(key), NULL, &key);
    if (status != noErr || key.signature != shortcutID.signature || key.id != shortcutID.id)
        return eventNotHandledErr;

    BOOL pressed = GetEventKind(event) == kEventHotKeyPressed;
    if (pressed && !shortcutHeld) togglePanel();
    shortcutHeld = pressed;
    return noErr;
}

BOOL installHotKey(dispatch_block_t toggle) {
    EventTypeSpec events[] = {{kEventClassKeyboard, kEventHotKeyPressed},
                              {kEventClassKeyboard, kEventHotKeyReleased}};
    EventTargetRef target = GetApplicationEventTarget();
    if (InstallEventHandler(target, handleKey, 2, events, NULL, &handler) != noErr)
        return NO;
    togglePanel = [toggle copy];
    if (RegisterEventHotKey(kVK_Space, cmdKey, shortcutID, target, kEventHotKeyExclusive, &hotKey) == noErr)
        return YES;
    removeHotKey();
    return NO;
}

void removeHotKey(void) {
    if (hotKey) UnregisterEventHotKey(hotKey);
    if (handler) RemoveEventHandler(handler);
    hotKey = NULL;
    handler = NULL;
    togglePanel = nil;
    shortcutHeld = NO;
}
