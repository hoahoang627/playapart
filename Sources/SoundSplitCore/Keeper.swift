// Keeping the connection as the person left it: rules only. Nothing here touches the Mac.
import Foundation

public enum Care: Equatable {
    case nothing
    case moveSoundBack          // macOS took the sound along to a screen that has just connected
    case reconnectScreen(Goal)  // the picture dropped. Only when the screen is known to be switched on
}

/// Watches what is connected. What the person does in Control Center counts as their wish and is not undone. A picture stopped
/// elsewhere looks like a drop: it comes back once, and only if SoundSplit had connected it.
public struct Keeper {
    public static let followSeconds = 10.0   // macOS moves the sound to a new screen within 1 s; later it was a person
    public static let againSeconds = 120.0   // a second drop this soon after a repair: somebody wants it off
    public private(set) var wanted: Goal?
    private var isOurs = false        // SoundSplit's own steps reached what is connected now
    private var declined: UInt32?     // the speaker output the person doesn't want repaired; a new connection has a new id
    private var hadScreen = false
    private var screenCame: Date?
    private var repaired: Date?
    private var choice: Choice?       // the devices this is about
    /// What the screen shows, nil = everything. With something else it is never brought back by itself, because it would come
    /// back as the whole screen. It stays so until the person asks for something else with no screen there: a look without
    /// the screen can be a passing one.
    public private(set) var content: Content?

    public init() {}
    /// The person has just asked for this. Without a picture, the one there now is not wanted back, also when a step fails.
    public mutating func starting(_ goal: Goal, from now: Situation) {
        if let shown = goal.content { content = shown } else if now.screen == nil, !now.outputs.isEmpty { content = nil }
        if !goal.needsScreen || goal.content != nil { forget() }
    }
    /// The Mac goes to sleep, or the person switched this off: what drops from here on is no accident.
    public mutating func forget() { wanted = nil; isOurs = false; hadScreen = false; screenCame = nil }

    /// SoundSplit's own steps have just reached this, for the person or for a repair.
    /// "connectedScreen": these steps connected it. Else it may show something the person chose in Control Center.
    public mutating func reached(_ goal: Goal, connectedScreen: Bool) {
        if let shown = goal.content { content = shown; return forget() }
        if !goal.needsScreen { content = nil }
        wanted = goal; isOurs = goal.needsScreen && content == nil && (connectedScreen || isOurs); declined = nil; hadScreen = goal.needsScreen; screenCame = nil
    }
    /// "Not Now": no second question about this connection.
    public mutating func decline(_ now: Situation) { declined = now.speaker?.id }

    /// "personAtControls": Control Center is open, so the change was somebody's click.
    public mutating func see(_ now: Situation, personAtControls: Bool, at time: Date) -> Care {
        if now.outputs.isEmpty { return .nothing }   // CoreAudio didn't answer: nobody knows
        if let choice, choice != now.choice { forget(); content = nil }
        choice = now.choice
        let hasScreen = now.screen != nil
        defer { hadScreen = hasScreen }
        guard hasScreen else {
            guard hadScreen, let goal = wanted, goal.needsScreen else {
                if wanted?.needsScreen != true { wanted = now.place == .speaker ? .soundOnly : nil }
                return .nothing
            }
            let wasOurs = isOurs
            isOurs = false   // until the repair has reached it again
            if !wasOurs || personAtControls || isWithin(Self.againSeconds, of: repaired, time) { wanted = nil; return .nothing }
            repaired = time
            return .reconnectScreen(goal)
        }
        if !hadScreen { screenCame = time }
        switch now.place {
        case .speaker: wanted = .soundOnSpeaker
        case .screen:
            if wanted == .soundOnSpeaker, now.speaker != nil, isWithin(Self.followSeconds, of: screenCame, time) {
                screenCame = nil   // one try
                return .moveSoundBack
            }
            wanted = .soundOnScreen
        case .elsewhere: wanted = nil
        }
        return .nothing
    }
    /// Whether to look if the speaker still takes sound: a dead connection keeps its name in the list (found 2026-12-28).
    public func shouldCheckSpeaker(_ now: Situation, isPlaying: Bool) -> Bool {
        let isKept = now.screen != nil ? wanted == .soundOnSpeaker : wanted == .soundOnly
        return isKept && now.place == .speaker && !isPlaying && now.speaker?.id != declined
    }
    private func isWithin(_ seconds: Double, of start: Date?, _ time: Date) -> Bool { start.map { time.timeIntervalSince($0) <= seconds } ?? false }
}

private let powerAnswer = #/"PowerState"\s*:\s*"([^"]*)"/#, powerOn = "on"
/// From a Samsung TV's own description of itself. Nil: the TV doesn't say, so nobody knows.
public func screenIsOn(answer: String) -> Bool? { answer.firstMatch(of: powerAnswer).map { $0.1 == powerOn } }

/// macOS's "Could not connect to …", one for each try: only about our devices, and only when there is nothing to decide or type.
public func isOnlyANotice(texts: [String], buttons: Int, fields: Int, about names: [String]) -> Bool {
    buttons == 1 && fields == 0 && texts.contains { text in names.contains { !$0.isEmpty && text.contains($0) } }
}
