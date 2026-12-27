// What the menu says.
import Foundation

public enum Outcome: Equatable {
    case done
    case needsPermission
    case notFound(String)     // the device wasn't offered in Control Center
    case notConnected(String) // chosen, but macOS didn't connect it in time
    case stuck                // connected by name, but macOS can't start sound on it
    case lost                 // Control Center doesn't look as expected
}

public enum Texts {
    public static let resetCommand = "sudo killall -9 AirPlayXPCHelper"
    public static let chooseBoth = "Choose where the sound and the picture go"
    public static let speakerMenu = "Sound device"
    public static let screenMenu = "Picture device"
    public static let searching = "Looking for AirPlay devices…"
    public static let openAtLogin = "Open at login"
    public static let copyReset = "Copy the reset command"
    public static let quit = "Quit SoundSplit"
    public static let working = "Connecting…"
    private static let noOutput = "none"

    public static func state(_ now: Situation) -> String {
        let sound = now.outputs.first { $0.id == now.currentID }?.name ?? noOutput
        return "Sound: \(sound)   Picture on \(now.choice.screen): \(now.screen == nil ? "no" : "yes")"
    }
    public static func soundOnSpeaker(_ now: Situation) -> String {
        let blinks = now.screen != nil && steps(to: .soundOnSpeaker, from: now).contains(.chooseSpeaker)
        return "Sound on \(now.choice.speaker), picture on \(now.choice.screen)" + (blinks ? " (the picture goes dark for a moment)" : "")
    }
    public static func soundOnScreen(_ now: Situation) -> String { "Sound and picture on \(now.choice.screen)" }
    public static func message(_ outcome: Outcome) -> String? {
        switch outcome {
        case .done: return nil
        case .needsPermission: return "Turn on SoundSplit in System Settings › Privacy & Security › Accessibility, then try again"
        case .notFound(let name): return "“\(name)” isn't in the Mac's list. Is it on, and on the same network?"
        case .notConnected(let name): return "The Mac couldn't connect to “\(name)”. Try again"
        case .lost: return "SoundSplit couldn't find its way in Control Center. Close it and try again"
        case .stuck: return "The Mac's AirPlay is stuck. Run the reset command in Terminal, then try again"
        }
    }
}

/// How AirPlay devices announce themselves. Also in Info.plist's NSBonjourServices (build.sh).
public enum AirPlayService: String, CaseIterable {
    case airplay = "_airplay._tcp"
    case sound = "_raop._tcp"        // the only one of speakers from before AirPlay 2; its names are "<id>@<name>"
    private static let idEnd: Character = "@"

    public func deviceName(announced: String) -> String {
        guard self == .sound, let end = announced.firstIndex(of: Self.idEnd) else { return announced }
        return String(announced[announced.index(after: end)...])
    }
}

/// The devices to offer: those on the network now and the one already chosen, by name, without this Mac itself.
public func offered(nearby: Set<String>, chosen: String?, thisMac: String?) -> [String] {
    var names = nearby
    if let chosen, !chosen.isEmpty { names.insert(chosen) }
    if let thisMac { names.remove(thisMac) }
    return names.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
}
