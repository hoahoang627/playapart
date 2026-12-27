// What to do to get the sound where it is wanted: rules only, nothing here touches the Mac.
import Foundation

/// The AirPlay names of the two devices the person chose.
public struct Choice: Equatable {
    public let speaker: String   // gets the sound
    public let screen: String    // keeps the picture
    public init(speaker: String, screen: String) { self.speaker = speaker; self.screen = screen }
    /// Nil until both are chosen, and for one device chosen twice (then there is nothing to split).
    public init?(speaker: String?, screen: String?) {
        guard let speaker, let screen, !speaker.isEmpty, !screen.isEmpty, speaker != screen else { return nil }
        self.init(speaker: speaker, screen: screen)
    }
}

/// One of the Mac's sound outputs.
public struct Output: Equatable {
    public let id: UInt32
    public let name: String
    public let uid: String
    public init(id: UInt32, name: String, uid: String) { self.id = id; self.name = name; self.uid = uid }
}

/// How macOS ends an AirPlay output's uid (seen on macOS 27.3; the number before it changes with every connection).
public enum UIDEnding {
    public static let screen = "-screen"     // the sound of a connected AirPlay screen: there only while the screen is
    public static let speaker = "-airplay"   // a device chosen for sound only
}

public enum Place: Equatable { case speaker, screen, elsewhere }

public struct Situation: Equatable {
    public let outputs: [Output]
    public let currentID: UInt32?
    public let choice: Choice
    public init(outputs: [Output], currentID: UInt32?, choice: Choice) {
        self.outputs = outputs; self.currentID = currentID; self.choice = choice
    }
    public var speaker: Output? { outputs.first { $0.name == choice.speaker && $0.uid.hasSuffix(UIDEnding.speaker) } }
    public var screen: Output? { outputs.first { $0.name == choice.screen && $0.uid.hasSuffix(UIDEnding.screen) } }
    public var place: Place {
        guard let currentID else { return .elsewhere }
        if currentID == speaker?.id { return .speaker }
        if currentID == screen?.id { return .screen }
        return .elsewhere
    }
}

public enum Goal: Equatable {
    case soundOnSpeaker    // the picture stays on, or goes to, the screen
    case soundOnScreen
}

public enum Step: Equatable {
    case chooseSpeaker     // in Control Center's Sound: macOS drops the screen when this is done
    case connectScreen     // in Control Center's Screen Mirroring: macOS moves the sound to the screen when this is done
    case moveSoundToSpeaker
    case moveSoundToScreen
    public var needsControlCenter: Bool { self == .chooseSpeaker || self == .connectScreen }
}

/// The steps in the order that works: the speaker before the screen (choosing it drops the screen), the sound last (it follows the screen).
public func steps(to goal: Goal, from now: Situation) -> [Step] {
    switch goal {
    case .soundOnSpeaker:
        if now.speaker == nil { return [.chooseSpeaker, .connectScreen, .moveSoundToSpeaker] }
        return now.screen == nil ? [.connectScreen, .moveSoundToSpeaker] : [.moveSoundToSpeaker]
    case .soundOnScreen:
        return now.screen == nil ? [.connectScreen, .moveSoundToScreen] : [.moveSoundToScreen]
    }
}

/// How to connect a device from what the outputs and Control Center's switch say; the two can disagree.
public enum Approach: Equatable {
    case nothingToDo     // connected already
    case press
    case onlyWait        // the switch is on but there is no output: connecting, or stuck. A press would switch it off
}
public func approach(isConnected: Bool, switchIsOn: Bool) -> Approach {
    if isConnected { return .nothingToDo }
    return switchIsOn ? .onlyWait : .press
}
/// What it means when the device still isn't connected after the wait.
public func failure(after approach: Approach, device: String) -> Outcome { approach == .onlyWait ? .stuck : .notConnected(device) }

/// What to put back when a step failed, so that nobody is left with a dark screen or with silence.
public func recovery(from failed: Step, now: Situation, screenWasOn: Bool) -> [Step] {
    switch failed {
    case .chooseSpeaker: return screenWasOn && now.screen == nil ? [.connectScreen] : []
    case .moveSoundToSpeaker: return now.screen != nil ? [.moveSoundToScreen] : []
    case .connectScreen, .moveSoundToScreen: return []
    }
}
