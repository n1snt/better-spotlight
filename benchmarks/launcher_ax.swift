// Run one launcher at a time, with its window dismissed and its ⌘ Space shortcut enabled.
// Observes the accessibility tree, not pixels or display presentation timestamps.
import AppKit
import ApplicationServices

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

func attribute(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success else { return nil }
    return value
}

func key(_ code: CGKeyCode, flags: CGEventFlags = [], text: String? = nil) {
    for down in [true, false] {
        guard let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down) else {
            fail("Cannot create keyboard event")
        }
        event.flags = flags
        if let text {
            let chars = Array(text.utf16)
            event.keyboardSetUnicodeString(stringLength: chars.count, unicodeString: chars)
        }
        event.post(tap: .cghidEventTap)
    }
}

func waitFor(_ description: String, _ condition: () -> Bool) {
    let deadline = ProcessInfo.processInfo.systemUptime + 3
    repeat {
        if condition() { return }
        Thread.sleep(forTimeInterval: 0.004)
    } while ProcessInfo.processInfo.systemUptime < deadline
    fail("Timed out: \(description). Trial discarded; no further keys will be sent.")
}

let args = Array(CommandLine.arguments.dropFirst())
guard args.count == 2, let trials = Int(args[1]), trials > 0,
      let app = NSRunningApplication.runningApplications(withBundleIdentifier: args[0]).first else {
    fail("Usage: launcher-ax RUNNING_LAUNCHER_BUNDLE_ID TRIALS")
}
guard AXIsProcessTrusted(), CGPreflightPostEventAccess() else { fail("Requires Accessibility permission") }
let ax = AXUIElementCreateApplication(app.processIdentifier)
AXUIElementSetMessagingTimeout(ax, 0.25)

func visibleWindowIDs() -> Set<Int> {
    guard let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                   kCGNullWindowID) as? [[String: Any]] else {
        fail("Cannot enumerate visible windows")
    }
    return Set(windows.compactMap { info in
        guard info[kCGWindowOwnerPID as String] as? Int32 == app.processIdentifier,
              (info[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 0 > 0 else { return nil }
        return info[kCGWindowNumber as String] as? Int
    })
}

func focusedField() -> AXUIElement? {
    guard let value = attribute(ax, kAXFocusedUIElementAttribute),
          CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
    let element = value as! AXUIElement
    guard ["AXTextField", "AXComboBox", "AXTextArea"].contains(attribute(element, kAXRoleAttribute) as? String ?? "") else { return nil }
    return element
}

func hasSafariResult(_ node: AXUIElement, depth: Int = 0) -> Bool {
    guard depth < 14 else { return false }
    let role = attribute(node, kAXRoleAttribute) as? String ?? ""
    if ["AXTextField", "AXTextArea", "AXComboBox"].contains(role) { return false }
    if role == "AXStaticText", let label = attribute(node, kAXValueAttribute) as? String {
        return label == "Safari" || label == "Safari.app"
    }
    return (attribute(node, kAXChildrenAttribute) as? [AXUIElement] ?? [])
        .contains { hasSafariResult($0, depth: depth + 1) }
}

let now = { ProcessInfo.processInfo.systemUptime }
print("trial,shortcut_to_field_ms,input_to_result_ms,shortcut_to_result_ms")
for trial in 0...trials {
    let baseline = visibleWindowIDs()
    let start = now()
    key(49, flags: .maskCommand)
    var field: AXUIElement?
    waitFor("new launcher window with a focused empty search field") {
        guard !visibleWindowIDs().subtracting(baseline).isEmpty,
              let candidate = focusedField(), (attribute(candidate, kAXValueAttribute) as? String) == "" else { return false }
        field = candidate
        return true
    }
    guard let field, let parent = attribute(field, kAXWindowAttribute) else { fail("No search window") }
    let window = parent as! AXUIElement
    let input = now()
    key(0, text: "saf")
    waitFor("saf field value and Safari result in that window") {
        (attribute(field, kAXValueAttribute) as? String) == "saf" && hasSafariResult(window)
    }
    let result = now()
    if trial > 0 {
        print(String(format: "%d,%.2f,%.2f,%.2f", trial, (input-start)*1000, (result-input)*1000, (result-start)*1000))
    }
    guard focusedField().map({ CFEqual($0, field) }) == true else { fail("Focus changed before dismiss") }
    // Apple can retain the previous query. Give both launchers an empty next trial.
    key(0, flags: .maskCommand)
    key(51)
    waitFor("search field cleared") { (attribute(field, kAXValueAttribute) as? String) == "" }
    Thread.sleep(forTimeInterval: 0.25)
    key(49, flags: .maskCommand)
    waitFor("launcher dismissed") { visibleWindowIDs().subtracting(baseline).isEmpty }
    Thread.sleep(forTimeInterval: 0.75)
}
