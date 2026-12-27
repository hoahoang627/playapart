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
    case .notFound, .notConnected, .stuck, .lost: return .showMessage
    }
}
