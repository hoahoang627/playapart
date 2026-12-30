// The TV as a second screen, and moving a window there.
import AppKit
import ApplicationServices
import SoundSplitCore
import os

/// The display of a TV that is a second screen: the one that appeared when SoundSplit made it so, else one with its name.
enum SecondScreen {
    private static let most: UInt32 = 16
    private static let made = OSAllocatedUnfairLock<CGDirectDisplayID?>(initialState: nil)

    static func all() -> Set<CGDirectDisplayID> {
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(most)), count: UInt32 = 0
        guard CGGetActiveDisplayList(most, &ids, &count) == .success else { return [] }
        return Set(ids.prefix(Int(count)))
    }
    static func found(after before: Set<CGDirectDisplayID>) -> Bool {
        let now = all()
        guard let new = appeared(now, after: before, builtIn: now.filter { CGDisplayIsBuiltin($0) != 0 }) else { return false }
        made.withLock { $0 = new }
        return true
    }
    /// Where it is, in the coordinates that windows use; nil when it isn't there or shows the same as another display.
    static func bounds(of device: String) -> CGRect? { display(of: device).map(CGDisplayBounds) }
    /// Whether it is a desktop of its own. nil: it is the Mac's only display (the lid is closed), and nobody can tell.
    static func isThere(_ device: String) -> Bool? {
        guard display(of: device) != nil else { return false }
        return online() > 1 ? true : nil
    }
    private static func display(of device: String) -> CGDirectDisplayID? {
        let there = all(), known = made.withLock { $0 }
        guard let id = named(device) ?? known.flatMap({ there.contains($0) ? $0 : nil }), there.contains(id), CGDisplayIsInMirrorSet(id) == 0 else { return nil }
        return id
    }
    /// All displays, also those that only repeat another one.
    private static func online() -> Int {
        var count: UInt32 = 0
        return CGGetOnlineDisplayList(0, nil, &count) == .success ? Int(count) : 0
    }
    /// The app that fills the screen, also when the person moved it there.
    static func filledBy(on device: String) -> pid_t? {
        bounds(of: device).flatMap { screen in ordinary(owners { $0 == screen }) }
    }
    /// Whether some displays show the same.
    static func isMirrored() -> Bool {
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(most)), count: UInt32 = 0
        return CGGetOnlineDisplayList(most, &ids, &count) == .success && ids.prefix(Int(count)).contains { CGDisplayIsInMirrorSet($0) != 0 }
    }
    /// The app has a window on it that shows now.
    static func shows(_ app: pid_t, on device: String) -> Bool { bounds(of: device).map { screen in owners { screen.contains(CGPoint(x: $0.midX, y: $0.midY)) }.contains(app) } ?? false }
    /// The app that takes up most of it, also when it has left full screen.
    static func mostlyFilledBy(on device: String) -> pid_t? {
        bounds(of: device).flatMap { screen in ordinary(owners { isMostOf(screen, $0) }) }
    }
    private static func ordinary(_ apps: [pid_t]) -> pid_t? { apps.first { NSRunningApplication(processIdentifier: $0)?.activationPolicy == .regular } }
    /// Shows that app's window again when another desktop covers it. Off the main thread: it waits. Answers after how many seconds
    /// it was seen for good, nil when it isn't.
    static func keepInFront(_ id: pid_t, on device: String) -> Double? {
        guard let app = NSRunningApplication(processIdentifier: id), !app.isTerminated else { return nil }
        let start = Date()
        var watch = FrontWatch(at: start), seenAt: Date?
        while true {
            let isSeen = bounds(of: device).map { screen in owners { $0 == screen }.contains(id) } ?? false, now = Date()
            seenAt = isSeen ? seenAt ?? now : nil
            switch watch.see(isSeen: isSeen, isOnlyScreen: isThere(device) == nil, at: now) {
            case .finished: return seenAt.map { $0.timeIntervalSince(start) }
            case .wait: break
            case .askAgain: DispatchQueue.main.sync { NSApp.activate(ignoringOtherApps: true) }; OpenApps.bringForward(id)   // it was the front app already
            case .ask: OpenApps.bringForward(id)
            }
            Thread.sleep(forTimeInterval: FrontWatch.lookSeconds)
        }
    }
    /// The apps with a window at such a place, on the desktops that show now, from front to back.
    private static func owners(_ fits: (CGRect) -> Bool) -> [pid_t] {
        let seen = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[CFString: Any]] ?? []
        return seen.compactMap { window in
            guard window[kCGWindowLayer] as? Int == 0, let bounds = window[kCGWindowBounds] as? NSDictionary, let place = CGRect(dictionaryRepresentation: bounds), fits(place) else { return nil }
            return window[kCGWindowOwnerPID] as? pid_t
        }
    }
    private static func named(_ device: String) -> CGDirectDisplayID? {
        func look() -> CGDirectDisplayID? {   // macOS adds "(AirPlay)" to the name
            NSScreen.screens.first { $0.localizedName.hasPrefix(device) }?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
        }
        return Thread.isMainThread ? look() : DispatchQueue.main.sync(execute: look)
    }
}

/// The apps that can go to a screen alone: they are open and have a window, on any desktop. Not the Finder: its desktop stays.
enum OpenApps {
    private static let finder = "com.apple.finder"
    static func all() -> [OpenApp] {
        let windows = CGWindowListCopyWindowInfo([.excludeDesktopElements], kCGNullWindowID) as? [[CFString: Any]] ?? []
        let owners = Set(windows.compactMap { window -> pid_t? in
            guard window[kCGWindowLayer] as? Int == 0, let bounds = window[kCGWindowBounds] as? NSDictionary, let place = CGRect(dictionaryRepresentation: bounds),
                  isRealWindow(width: place.width, height: place.height, alpha: window[kCGWindowAlpha] as? Double ?? 0) else { return nil }
            return window[kCGWindowOwnerPID] as? pid_t
        })
        return NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && $0.bundleIdentifier != finder && owners.contains($0.processIdentifier) }.compactMap(open)
    }
    static func filling(_ device: String) -> OpenApp? { SecondScreen.filledBy(on: device).flatMap(NSRunningApplication.init).flatMap(open) }
    static func mostlyFilling(_ device: String) -> OpenApp? { SecondScreen.mostlyFilledBy(on: device).flatMap(NSRunningApplication.init).flatMap(open) }
    static func bringForward(_ id: pid_t) { AXUIElementSetAttributeValue(AXUIElementCreateApplication(id), kAXFrontmostAttribute as CFString, true as CFTypeRef) }
    private static func open(_ app: NSRunningApplication) -> OpenApp? { app.localizedName.map { OpenApp(id: app.processIdentifier, name: $0) } }
}

/// The window an app had in front, or in full screen.
struct FrontWindow {
    private static let fullScreen = "AXFullScreen"          // no constant for it in the SDK
    private static let answerSeconds: Float = 2, changeSeconds = 3.0, settle: UInt32 = 700_000, pause: UInt32 = 200_000   // µs
    private static let tries = 3
    private let window: AXUIElement

    /// The window the person used last in an app chosen from the list. The app comes forward first: macOS names no windows on a
    /// desktop that isn't shown, and of a hidden app. Off the main thread: it waits.
    static func chosen(of app: NSRunningApplication) -> FrontWindow? {
        guard Permission.isGiven else { return nil }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, answerSeconds)   // an app that hangs
        for _ in 0..<tries {
            if app.isHidden { app.unhide() }
            AXUIElementSetAttributeValue(element, kAXFrontmostAttribute as CFString, true as CFTypeRef)
            usleep(settle)
            guard let found = FrontWindow(of: app, inFullScreen: false) else { continue }
            if ControlCenter.value(found.window, kAXMinimizedAttribute) as? Bool == true { AXUIElementSetAttributeValue(found.window, kAXMinimizedAttribute as CFString, false as CFTypeRef); usleep(settle) }
            return found
        }
        return nil
    }
    init?(of app: NSRunningApplication, inFullScreen: Bool) {
        let element = AXUIElementCreateApplication(app.processIdentifier)
        let all = ControlCenter.value(element, kAXWindowsAttribute) as? [AXUIElement] ?? []
        guard let found = (inFullScreen ? all.first { ControlCenter.value($0, Self.fullScreen) as? Bool == true } : nil)
                ?? ControlCenter.value(element, kAXFocusedWindowAttribute).map({ $0 as! AXUIElement }) ?? all.first else { return nil }
        window = found
    }
    /// To that place, in full screen: on a screen of its own, where the Mac's stays free. macOS often takes a full-screen
    /// window there by itself; then it stays as it is, because a film in it would lose its own full screen.
    func move(to place: () -> CGRect?) -> Bool {
        func isThere() -> Bool { origin.flatMap { point in place().map { $0.contains(point) } } ?? false }
        for _ in 0..<Self.tries {   // the screens can still be changing, and an app can ignore a wish just after a move
            usleep(Self.settle)
            if isFullScreen {
                if isThere() { return true }
                set(false)
                guard wait({ !isFullScreen }) else { continue }
                usleep(Self.settle)
            }
            guard wait({ put(to: place()); return isThere() }) else { continue }   // Chrome ignores the first wish after full screen
            put(to: place())   // its size again: on the Mac's screen it was limited to that
            usleep(Self.settle)
            guard NSScreen.screensHaveSeparateSpaces else { return true }   // full screen would darken the Mac's own screen
            set(true)
            if wait({ isFullScreen }), isThere() { return true }
        }
        return isThere()
    }
    private func put(to place: CGRect?) {
        guard var origin = place?.origin, var size = place?.size, let position = AXValueCreate(.cgPoint, &origin), let extent = AXValueCreate(.cgSize, &size) else { return }
        AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, position)
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, extent)
    }
    private var isFullScreen: Bool { ControlCenter.value(window, Self.fullScreen) as? Bool ?? false }
    private func set(_ full: Bool) { AXUIElementSetAttributeValue(window, Self.fullScreen as CFString, full as CFTypeRef) }
    private var origin: CGPoint? {
        guard let value = ControlCenter.value(window, kAXPositionAttribute) else { return nil }
        var point = CGPoint.zero
        return AXValueGetValue(value as! AXValue, .cgPoint, &point) ? point : nil
    }
    private func wait(_ happened: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(Self.changeSeconds)
        while !happened() { if Date() > end { return false }; usleep(Self.pause) }
        return true
    }
}
