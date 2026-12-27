// Pressing Control Center's buttons through accessibility: the only way macOS lets an app connect an AirPlay device.
import ApplicationServices
import AppKit
import SoundSplitCore

struct ControlCenter {
    private static let menuBarProcess = "MenuBarAgent", panelProcess = "ControlCenter"
    private static let icon = "com.apple.menuextra.controlcenter"
    private static let customAction = "Name:"             // an opener's one custom action shows its page; its words follow the Mac's language
    private static let deepest = 30                       // levels of the control tree looked at
    private static let answerSeconds: Float = 2           // how long one question to it may take
    private static let mostMoves = 20                     // looks and clicks before giving up on a page
    private static let settle: UInt32 = 1_200_000         // µs for the panel to open or a page to slide in
    private static let look: UInt32 = 1_000_000           // µs between looks at a list that is filling
    private static let levelsUpToDetails = 2              // the details action sits on the control or just above it

    static func allowed(asking: Bool) -> Bool {
        AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: asking] as CFDictionary)
    }

    enum Finding {
        case found(Control, AXUIElement)
        case notOffered   // the page is open, without the device
        case lost         // the page can't be reached
    }
    /// Opens the page and finds the device's switch.
    static func find(on page: Page) -> Finding {
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), answerSeconds)   // for every element, not only the app's
        var looksOnPage = 0
        for _ in 0..<mostMoves {
            let shown = controls()
            switch nextMove(to: page, seeing: shown.map(\.control), looksOnPage: looksOnPage) {
            case .ready:
                guard let target = shown.first(where: { page.isTarget($0.control) }) else { return .lost }
                return .found(target.control, target.element)
            case .giveUp: return .notOffered
            case .wait: looksOnPage += 1; usleep(look)
            case .openPage:
                guard shown.contains(where: { page.openers.contains($0.control.identifier) && showDetails($0.element) }) else { return .lost }
                usleep(settle)
            case .clickMenuBarIcon: looksOnPage = 0; clickIcon(); usleep(settle)
            }
        }
        return .lost
    }
    /// The result says nothing useful: macOS may answer "cannot complete" for a press that worked. See what it did instead.
    static func press(_ element: AXUIElement) { _ = AXUIElementPerformAction(element, kAXPressAction as CFString) }
    static func close() { if isOpen { clickIcon() } }

    private static var isOpen: Bool { app(panelProcess).map { children($0).contains { text($0, kAXRoleAttribute) == kAXWindowRole } } ?? false }
    private static func clickIcon() {
        guard let menuBar = app(menuBarProcess) else { return }
        if let found = first(in: menuBar, where: { text($0, kAXIdentifierAttribute) == icon && actions($0).contains(kAXPressAction) }) { press(found) }
    }
    private static func controls() -> [(control: Control, element: AXUIElement)] {
        guard let panel = app(panelProcess) else { return [] }
        var found: [(Control, AXUIElement)] = []
        walk(panel) { element in
            let identifier = text(element, kAXIdentifierAttribute)
            if !identifier.isEmpty {
                let title = text(element, kAXTitleAttribute), described = text(element, kAXDescriptionAttribute)
                let on = (value(element, kAXValueAttribute) as? NSNumber)?.boolValue ?? false
                let isSwitch = text(element, kAXRoleAttribute) == kAXCheckBoxRole && actions(element).contains(kAXPressAction)
                found.append((Control(title: title.isEmpty ? described : title, identifier: identifier, isSwitch: isSwitch, isOn: on), element))
            }
            return true
        }
        return found
    }
    private static func showDetails(_ element: AXUIElement) -> Bool {
        var candidate: AXUIElement? = element
        for _ in 0...levelsUpToDetails {
            guard let here = candidate else { return false }
            if let action = actions(here).first(where: { $0.hasPrefix(customAction) }) { return AXUIElementPerformAction(here, action as CFString) == .success }
            candidate = value(here, kAXParentAttribute).map { $0 as! AXUIElement }
        }
        return false
    }

    private static func app(_ process: String) -> AXUIElement? {
        guard let running = NSWorkspace.shared.runningApplications.first(where: { $0.executableURL?.lastPathComponent == process }) else { return nil }
        return AXUIElementCreateApplication(running.processIdentifier)
    }
    private static func value(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var found: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &found) == .success ? found : nil
    }
    private static func text(_ element: AXUIElement, _ name: String) -> String { value(element, name) as? String ?? "" }
    private static func children(_ element: AXUIElement) -> [AXUIElement] { value(element, kAXChildrenAttribute) as? [AXUIElement] ?? [] }
    private static func actions(_ element: AXUIElement) -> [String] {
        var names: CFArray?
        return AXUIElementCopyActionNames(element, &names) == .success ? names as? [String] ?? [] : []
    }
    @discardableResult
    private static func walk(_ element: AXUIElement, depth: Int = 0, _ visit: (AXUIElement) -> Bool) -> Bool {
        guard visit(element) else { return false }
        guard depth < deepest else { return true }
        for child in children(element) where !walk(child, depth: depth + 1, visit) { return false }
        return true
    }
    private static func first(in root: AXUIElement, where matches: (AXUIElement) -> Bool) -> AXUIElement? {
        var found: AXUIElement?
        walk(root) { if matches($0) { found = $0; return false }; return true }
        return found
    }
}
