// Finding the way through Control Center: what to do next from what it shows. Rules only.
import Foundation

/// A control as Control Center describes it to accessibility.
public struct Control: Equatable {
    public let title: String
    public let identifier: String
    public let isSwitch: Bool   // a device's own switch; its list, name label, "Change" and "Stop" share its identifier
    public let isOn: Bool
    public init(title: String, identifier: String, isSwitch: Bool, isOn: Bool) {
        self.title = title; self.identifier = identifier; self.isSwitch = isSwitch; self.isOn = isOn
    }
}

/// Identifiers seen on macOS 27.3; they don't depend on the Mac's language.
public enum Page: Equatable {
    case sound(device: String)
    case screenMirroring(device: String)

    /// The controls on Control Center's first page whose details are this page.
    public var openers: [String] {
        switch self {
        case .sound: return ["controlcenter-airplay", "controlcenter-volume-slider"]
        case .screenMirroring: return ["controlcenter-screen-mirroring"]
        }
    }
    /// Starts an identifier only on the page itself, also while its device list is still empty.
    var mark: String {
        switch self {
        case .sound: return Self.soundDevice
        case .screenMirroring: return Self.mirroringPart
        }
    }
    private static let soundDevice = "sound-device-", mirroringPart = "screen-mirroring-", mirroringDevice = "screen-mirroring-device-"

    public func isTarget(_ control: Control) -> Bool {
        guard control.isSwitch else { return false }
        switch self {
        case .sound(let device): return control.identifier == Self.soundDevice + device
        case .screenMirroring(let device): return control.identifier.hasPrefix(Self.mirroringDevice) && control.title == device
        }
    }
}

public enum Move: Equatable { case ready, openPage, clickMenuBarIcon, wait, giveUp }

/// Looks a page's device list may take to fill before the device counts as not there.
public let mostLooksOnPage = 10

public func nextMove(to page: Page, seeing controls: [Control], looksOnPage: Int) -> Move {
    if controls.contains(where: page.isTarget) { return .ready }
    if controls.contains(where: { $0.identifier.hasPrefix(page.mark) }) { return looksOnPage < mostLooksOnPage ? .wait : .giveUp }
    if controls.contains(where: { page.openers.contains($0.identifier) }) { return .openPage }
    return .clickMenuBarIcon
}
