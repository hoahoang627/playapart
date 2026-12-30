// What is on the TV when it is a second screen: rules only.

/// What the screen shows. A second screen is seen among the Mac's displays, also one made in Control Center; that it shows
/// only one app is known from the person's last choice alone.
public func shown(_ known: Showing, isSecondScreen: Bool) -> Showing {
    if isSecondScreen { return .secondScreen }
    return known == .oneApp ? .oneApp : .same
}

/// With the lid closed the TV is the Mac's only screen. macOS then shows the usual desktop on it, and the film, in full screen
/// on a desktop of its own, is hidden behind that (macOS 27.3.1, 2026-12-30).
public struct LidWatch {
    private var wasBeside = false   // the TV was a second screen beside another one
    public init() {}
    /// True once, when the second screen has just become the only one: the window that was moved there has to come forward.
    public mutating func see(screens: Int, isSecondScreen: Bool) -> Bool {
        if screens == 0 { return false }   // while the displays change
        defer { wasBeside = isSecondScreen && screens > 1 }
        return wasBeside && isSecondScreen && screens == 1
    }
}
