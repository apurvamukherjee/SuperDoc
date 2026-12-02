import AppKit
import Carbon.HIToolbox
import os

private let log = Logger(subsystem: "dev.superdock.SuperDock", category: "quick-actions")

enum QuickAction: String, Codable, CaseIterable, Sendable {
    case lock, sleepDisplays, screenshot, emptyTrash, hiddenFiles, darkMode

    var title: String {
        switch self {
        case .lock: String(localized: "Lock Screen")
        case .sleepDisplays: String(localized: "Sleep Displays")
        case .screenshot: String(localized: "Screenshot")
        case .emptyTrash: String(localized: "Empty Trash")
        case .hiddenFiles: String(localized: "Show/Hide Hidden Files")
        case .darkMode: String(localized: "Toggle Dark Mode")
        }
    }

    var symbol: String {
        switch self {
        case .lock: "lock"
        case .sleepDisplays: "display"
        case .screenshot: "camera"
        case .emptyTrash: "trash"
        case .hiddenFiles: "eye"
        case .darkMode: "circle.lefthalf.filled"
        }
    }

    /// The toggles whose setting is on right now; their buttons light up.
    static func lit() -> Set<QuickAction> {
        var lit = Set<QuickAction>()
        if UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark" { lit.insert(.darkMode) }
        if CFPreferencesGetAppBooleanValue("AppleShowAllFiles" as CFString, "com.apple.finder" as CFString, nil) {
            lit.insert(.hiddenFiles)
        }
        return lit
    }

    @MainActor
    func run() {
        switch self {
        case .lock:
            // Same as pressing ⌃⌘Q; there's no public lock API.
            for isDown in [true, false] {
                let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_Q), keyDown: isDown)
                event?.flags = [.maskControl, .maskCommand]
                event?.post(tap: .cghidEventTap)
            }
        case .sleepDisplays:
            Self.launch("/usr/bin/pmset", ["displaysleepnow"])
        case .screenshot:
            NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Screenshot.app"))
        case .emptyTrash:
            let alert = NSAlert()
            alert.messageText = String(localized: "Empty the Trash?")
            alert.informativeText = String(localized: "Items in the Trash will be deleted permanently.")
            alert.addButton(withTitle: String(localized: "Empty Trash"))
            alert.addButton(withTitle: String(localized: "Cancel"))
            NSApp.activate()
            guard alert.runModal() == .alertFirstButtonReturn else { return }
            // Finder does the deleting, so SuperDock itself never removes files (hard rule 8).
            Self.appleScript(#"tell application "Finder" to empty trash"#)
        case .hiddenFiles:
            let domain = "com.apple.finder" as CFString
            let key = "AppleShowAllFiles" as CFString
            let shown = CFPreferencesGetAppBooleanValue(key, domain, nil)
            CFPreferencesSetAppValue(key, (!shown) as CFBoolean, domain)
            CFPreferencesAppSynchronize(domain)
            Self.launch("/usr/bin/killall", ["Finder"])   // Finder only rereads this on launch; launchd restarts it
        case .darkMode:
            Self.appleScript(#"tell application "System Events" to tell appearance preferences to set dark mode to not dark mode"#)
        }
    }

    private static func launch(_ path: String, _ arguments: [String]) {
        do {
            try Process.run(URL(fileURLWithPath: path), arguments: arguments)
        } catch {
            log.error("\(path) failed: \(error)")
        }
    }

    /// The first run asks for Automation permission for the target app (Finder or System Events).
    private static func appleScript(_ source: String) {
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let error { log.error("AppleScript failed: \(error)") }
    }
}
