// The permission to press Control Center's buttons. From macOS 27.3 it can be asked for Control Center alone; before, macOS
// only knew one permission for all apps.
import AppKit
import ApplicationServices
import SoundSplitCore

enum Permission {
    static let controlCenter = "com.apple.controlcenter"
    static let controlCenterPlace = "/System/Library/CoreServices/ControlCenter.app"
    private static let targetOption = "kAXTrustedCheckOptionTargetBundleIdentifier"
    private static let settingsPage = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
    private static let anyLoadedLibrary = UnsafeMutableRawPointer(bitPattern: -2)   // RTLD_DEFAULT

    /// Looked up while running: the constant is missing from macOS before 27.3 and from the Xcode that builds on GitHub.
    private static let targetKey: CFString? = dlsym(anyLoadedLibrary, targetOption)?.assumingMemoryBound(to: CFString.self).pointee

    /// It can change at any time, so it is read each time.
    static var isGiven: Bool { check(asking: false) }
    static let route = permissionRoute(knowsSingleApps: targetKey != nil)
    /// Starts it the way this macOS has. The answer comes later: see isGiven.
    static func ask() {
        switch route {
        case .question: NSApp.activate(ignoringOtherApps: true); _ = check(asking: true)
        case .settingsPage:
            NSPasteboard.general.clearContents(); NSPasteboard.general.setString(controlCenterPlace, forType: .string)   // for step 3 of the steps shown
            openSettings()
        }
    }
    static func openSettings() { if let page = URL(string: settingsPage) { NSWorkspace.shared.open(page) } }

    private static func check(asking: Bool) -> Bool {
        var options: [CFString: Any] = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): asking]
        if let targetKey { options[targetKey] = controlCenter }
        return AXIsProcessTrustedWithOptions(options as CFDictionary)
    }
}
