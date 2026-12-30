// The TV as a second screen, and moving a window there.
import AppKit
import ApplicationServices
import os

/// The display of a TV that is a second screen: the one that appeared when SoundSplit made it so, else one with its name.
enum SecondScreen {
    private static let most: UInt32 = 16
    private static let made = OSAllocatedUnfairLock<CGDirectDisplayID?>(initialState: nil)
    private static let filling = OSAllocatedUnfairLock<pid_t?>(initialState: nil)   // the app last seen in full screen there
    private static let tries = 3, lookSeconds = 1.5

    static func all() -> Set<CGDirectDisplayID> {
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(most)), count: UInt32 = 0
        guard CGGetActiveDisplayList(most, &ids, &count) == .success else { return [] }
        return Set(ids.prefix(Int(count)))
    }
    static func found(after before: Set<CGDirectDisplayID>) -> Bool {
        guard let new = all().subtracting(before).first else { return false }
        made.withLock { $0 = new }
        return true
    }
    /// Where it is, in the coordinates that windows use; nil when it isn't there.
    static func bounds(of device: String) -> CGRect? {
        let there = all(), known = made.withLock { $0 }
        guard let id = known.flatMap({ there.contains($0) ? $0 : nil }) ?? named(device), CGDisplayMirrorsDisplay(id) == kCGNullDirectDisplay else { return nil }
        return CGDisplayBounds(id)
    }
    /// Remembers which app fills the screen, also when the person moved it there. Nobody does: the last one stays, because
    /// this look can come just when the lid is closed.
    static func remember(on device: String) {
        guard let place = bounds(of: device), let id = owners(filling: place).first(where: { NSRunningApplication(processIdentifier: $0)?.activationPolicy == .regular }) else { return }
        filling.withLock { $0 = id }
    }
    /// Shows that app's window again when another desktop covers it. Off the main thread: it waits. True: it is seen.
    static func bringForward(on device: String) -> Bool {
        guard let id = filling.withLock({ $0 }), let app = NSRunningApplication(processIdentifier: id), !app.isTerminated else { return false }
        let element = AXUIElementCreateApplication(id)
        for attempt in 0..<tries {
            if let place = bounds(of: device), owners(filling: place).contains(id) { return true }
            if attempt > 0 { DispatchQueue.main.sync { NSApp.activate(ignoringOtherApps: true) } }   // it may be the front app already
            AXUIElementSetAttributeValue(element, kAXFrontmostAttribute as CFString, true as CFTypeRef)   // macOS goes to its desktop
            Thread.sleep(forTimeInterval: lookSeconds)
        }
        return bounds(of: device).map { owners(filling: $0).contains(id) } ?? false
    }
    /// The apps with a window that fills the place, on the desktop that shows now.
    private static func owners(filling place: CGRect) -> [pid_t] {
        let seen = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[CFString: Any]] ?? []
        return seen.compactMap { window in
            guard window[kCGWindowLayer] as? Int == 0, let bounds = window[kCGWindowBounds] as? NSDictionary, CGRect(dictionaryRepresentation: bounds) == place else { return nil }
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

/// The window an app had in front.
struct FrontWindow {
    private static let fullScreen = "AXFullScreen"          // no constant for it in the SDK
    private static let changeSeconds = 3.0, settle: UInt32 = 700_000, pause: UInt32 = 200_000   // µs
    private static let tries = 3   // just after a move an app can ignore the wish for full screen (Chrome, 2026-12-30)
    private let window: AXUIElement

    init?(of app: NSRunningApplication) {
        let element = AXUIElementCreateApplication(app.processIdentifier)
        guard let found = ControlCenter.value(element, kAXFocusedWindowAttribute) ?? (ControlCenter.value(element, kAXWindowsAttribute) as? [AXUIElement])?.first else { return nil }
        window = found as! AXUIElement
    }
    /// To the middle of that place, then full screen there: on a screen of its own, where the Mac's stays free.
    func move(to place: CGRect) -> Bool {
        if isFullScreen { set(false); guard wait({ !isFullScreen }) else { return false }; usleep(Self.settle) }
        var origin = place.origin, size = place.size
        guard let position = AXValueCreate(.cgPoint, &origin), let extent = AXValueCreate(.cgSize, &size) else { return false }
        AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, position)
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, extent)
        guard wait({ self.origin.map(place.contains) ?? false }) else { return false }
        usleep(Self.settle)
        guard NSScreen.screensHaveSeparateSpaces else { return true }   // full screen would darken the Mac's own screen
        for _ in 0..<Self.tries { set(true); if wait({ isFullScreen }) { break } }
        return true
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
