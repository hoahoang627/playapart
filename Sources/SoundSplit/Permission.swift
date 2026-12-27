// The permission to press Control Center's buttons. From macOS 27.3 it can be given for single apps, so SoundSplit checks for
// Control Center alone; before, macOS only knew one permission for all apps.
import AppKit
import ApplicationServices
import SoundSplitCore

enum Permission {
    static let controlCenter = "com.apple.controlcenter"
    private static let targetOption = "kAXTrustedCheckOptionTargetBundleIdentifier"
    private static let settingsPage = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
    private static let anyLoadedLibrary = UnsafeMutableRawPointer(bitPattern: -2)   // RTLD_DEFAULT

    /// Looked up while running: the constant is missing from macOS before 27.3 and from the Xcode that builds on GitHub.
    private static let targetKey: CFString? = dlsym(anyLoadedLibrary, targetOption)?.assumingMemoryBound(to: CFString.self).pointee

    /// It can change at any time, so it is read each time.
    static var isGiven: Bool {
        var options: [CFString: Any] = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): false]
        if let targetKey { options[targetKey] = controlCenter }
        return AXIsProcessTrustedWithOptions(options as CFDictionary)
    }
    static let route = permissionRoute(knowsSingleApps: targetKey != nil)
    /// The answer comes later: see isGiven.
    static func perform(_ action: PermissionAction) {
        switch action {
        case .request:
            NSApp.activate(ignoringOtherApps: true)
            _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary)
        case .openPage: if let page = URL(string: settingsPage) { NSWorkspace.shared.open(page) }
        case .copyPlace: NSPasteboard.general.clearContents(); NSPasteboard.general.setString(Bundle.main.bundlePath, forType: .string)
        }
    }
}
