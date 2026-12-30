// Pressing Control Center's buttons through accessibility: the only way macOS lets an app connect an AirPlay device.
import ApplicationServices
import AppKit
import SoundSplitCore

struct ControlCenter {
    private static let toggleAction = "AXToggleUI"        // Control Center's own; opens it without the menu bar icon
    private static let customAction = "Name:"             // an opener's one custom action shows its page; its words follow the Mac's language
    private static let deepest = 30                       // levels of the control tree looked at
    private static let answerSeconds: Float = 2           // how long one question to it may take
    private static let mostMoves = 20                     // looks and clicks before giving up on a page
    private static let settle: UInt32 = 1_200_000         // µs for the panel to open or a page to slide in
    private static let look: UInt32 = 1_000_000           // µs between looks at a list that is filling
    private static let levelsUpToDetails = 2              // the details action sits on the control or just above it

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
            case .openOrClose: looksOnPage = 0; toggle(); usleep(settle)
            }
        }
        return .lost
    }
    /// Only a switch that was really read as off, twice: a page that is still filling may say so once.
    static func isOff(_ page: Page) -> Bool {
        for _ in 0..<2 {
            guard case .found(_, let element) = find(on: page), (value(element, kAXValueAttribute) as? NSNumber)?.boolValue == false else { return false }
            usleep(look)
        }
        return true
    }
    static func isOn(_ page: Page) -> Bool { if case .found(let control, _) = find(on: page) { return control.isOn }; return false }
    /// The result says nothing useful: macOS may answer "cannot complete" for a press that worked. See what it did instead.
    static func press(_ element: AXUIElement) { _ = AXUIElementPerformAction(element, kAXPressAction as CFString) }
    static func close() { if isOpen { toggle() } }

    /// Opens macOS's window for what a connected screen shows and answers it. False: the window didn't open. It stays open
    /// for the person where a button in it has another name.
    static func choose(_ picture: Showing, on device: String) -> Bool {
        guard let presses = ContentWords.presses(for: picture), case .found(let control, _) = find(on: .screenMirroring(device: device)), let panel = app() else { return false }
        var opener: AXUIElement?
        for _ in 0..<mostLooksOnPage {   // just after the device connected its button can come a moment later
            opener = button(ContentWords.open, ContentWords.page, in: panel, where: { text($0, kAXIdentifierAttribute) == control.identifier })
            if opener != nil { break }
            usleep(look)
        }
        guard let opener else { return false }
        press(opener)
        for _ in 0..<mostLooksOnPage {
            usleep(look)
            guard let asker = NSRunningApplication.runningApplications(withBundleIdentifier: helper).first.map({ AXUIElementCreateApplication($0.processIdentifier) }),
                  let choice = button([presses.choice], ContentWords.question, in: asker) else { continue }
            close()   // before the picker opens
            press(choice); usleep(settle)
            if let confirm = button([presses.confirm], ContentWords.question, in: asker) { press(confirm) }
            return true
        }
        return false
    }
    private static let helper = "com.apple.controlcenter.helper"   // shows that window
    private static func button(_ keys: [String], _ file: String, in root: AXUIElement, where isRight: (AXUIElement) -> Bool = { _ in true }) -> AXUIElement? {
        guard let table = NSDictionary(contentsOfFile: ContentWords.folder + file) as? [String: Any] else { return nil }
        let words = ContentWords.all(keys, in: table); var found: AXUIElement?
        walk(root) { element in
            let isIt = text(element, kAXRoleAttribute) == kAXButtonRole && !words.isDisjoint(with: [text(element, kAXTitleAttribute), text(element, kAXDescriptionAttribute)]) && isRight(element)
            if isIt { found = element }
            return !isIt
        }
        return found
    }

    static var isOpen: Bool { app().map { children($0).contains { text($0, kAXRoleAttribute) == kAXWindowRole } } ?? false }
    /// Opens it, or closes it when it is open. The answer says "not supported" even when it worked: see isOpen instead.
    private static func toggle() { if let panel = app() { _ = AXUIElementPerformAction(panel, toggleAction as CFString) } }
    private static func controls() -> [(control: Control, element: AXUIElement)] {
        guard let panel = app() else { return [] }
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

    private static func app() -> AXUIElement? {
        NSRunningApplication.runningApplications(withBundleIdentifier: Permission.controlCenter).first.map { AXUIElementCreateApplication($0.processIdentifier) }
    }
    static func value(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var found: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &found) == .success ? found : nil
    }
    static func text(_ element: AXUIElement, _ name: String) -> String { value(element, name) as? String ?? "" }
    static func children(_ element: AXUIElement) -> [AXUIElement] { value(element, kAXChildrenAttribute) as? [AXUIElement] ?? [] }
    static func actions(_ element: AXUIElement) -> [String] {
        var names: CFArray?
        return AXUIElementCopyActionNames(element, &names) == .success ? names as? [String] ?? [] : []
    }
    @discardableResult
    static func walk(_ element: AXUIElement, depth: Int = 0, _ visit: (AXUIElement) -> Bool) -> Bool {
        guard visit(element) else { return false }
        guard depth < deepest else { return true }
        for child in children(element) where !walk(child, depth: depth + 1, visit) { return false }
        return true
    }
}
