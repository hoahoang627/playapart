// Getting the permission to press Control Center's buttons: rules only.
import Foundation

/// How macOS lets an app get it.
public enum PermissionRoute: Equatable {
    case question       // macOS asks by itself
    case settingsPage   // the person adds SoundSplit in System Settings
}

/// macOS that knows a permission for single apps (27.3 and later) doesn't show its question for an app that is new to it:
/// waiting for the question there leaves the person with nothing to click (found 2026-12-27).
public func permissionRoute(knowsSingleApps: Bool) -> PermissionRoute { knowsSingleApps ? .settingsPage : .question }

public enum PermissionAction: Equatable {
    case request    // macOS notes that SoundSplit wants it, and shows its question if it still has one
    case openPage   // in System Settings
    case copyPlace  // where SoundSplit is, to paste in the page's list
}
/// What to do each time the permission is needed. "asked" stays true when the window is closed: the person may be on the page.
public struct PermissionProgress {
    public private(set) var asked = false
    public init() {}
    /// "pressed": the person pressed Allow. Only then is the clipboard replaced; a menu choice leaves it alone.
    public mutating func next(route: PermissionRoute, pressed: Bool) -> [PermissionAction] {
        defer { asked = true }
        switch route {
        case .question: return asked ? [.openPage] : [.request]   // the question comes once at most
        case .settingsPage: return pressed ? [.request, .copyPlace, .openPage] : [.request, .openPage]
        }
    }
}

/// The names on macOS 27.3's page, word for word: a test compares them with macOS's own.
public enum PermissionWords {
    public static let page = "System & App Protection Override"
    public static let wholeMac = "Override System Protections"
    public static let confirm = "Allow System & App Protection Override"
    public static let loginItems = "Login Items & Extensions"      // the helper's page
    public static let backgroundApps = "Background App Activity"   // and its list there
}

/// What the app shows after a menu choice.
public enum Reaction: Equatable {
    case nothing
    case askForPermission   // the Settings window with the steps
    case showMessage        // the menu, with what went wrong
}
public func reaction(to outcome: Outcome) -> Reaction {
    switch outcome {
    case .done: return .nothing
    case .needsPermission: return .askForPermission
    case .notFound, .notConnected, .notStopped, .noContentChoice, .windowNotMoved, .noWindow, .needsLid, .stuck, .stillStuck, .lost: return .showMessage
    }
}
