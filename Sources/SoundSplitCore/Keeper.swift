// Keeping the connection as the person left it: rules only. Nothing here touches the Mac.
import Foundation

public enum Care: Equatable {
    case nothing
    case moveSoundBack(Goal)    // macOS took the sound along to a screen that has just connected
    case reconnectScreen(Goal)  // the picture dropped. Only when the screen is known to be switched on
}

/// Watches what is connected. What the person does in Control Center counts as their wish and is not undone. A picture stopped
/// elsewhere looks like a drop: it comes back once, and only if SoundSplit had connected it.
public struct Keeper {
    public static let followSeconds = 10.0   // macOS moves the sound to a new screen within 1 s; later it was a person
    public static let againSeconds = 120.0   // a second drop this soon after a repair: somebody wants it off
    /// How the person left it; only the speaker and the screen are kept.
    public private(set) var wanted: Goal?
    private var isOurs = false        // SoundSplit's own steps reached what is connected now
    private var declined: UInt32?     // the speaker output the person doesn't want repaired; a new connection has a new id
    private var hadScreen = false
    private var screenCame: Date?
    private var repaired: Date?
    private var choice: Choice?       // the devices this is about
    /// What the screen shows while there is one. Anything but .same is never brought back by itself, because it would come back
    /// as a copy of the whole screen. It stays so until the person asks for something else with no screen there: a look
    /// without the screen can be a passing one.
    public private(set) var shows = Showing.same

    public init() {}
    /// The person has just asked for this. Without a picture, the one there now is not wanted back, also when a step fails.
    public mutating func starting(_ goal: Goal, from now: Situation) {
        if goal.picture == .secondScreen || goal.picture == .oneApp { shows = goal.picture } else if now.screen == nil, !now.outputs.isEmpty { shows = .same }
        if goal.picture != .same { forget() }
    }
    /// The steps ended before anything else was shown: "shown" is what the screen showed when they began. After any other
    /// problem it may show the new choice, and that stays noted.
    public mutating func failed(_ outcome: Outcome, shown: Showing) {
        if outcome.isBeforeTheChoice { shows = shown }
    }
    /// The Mac goes to sleep, or the person switched this off: what drops from here on is no accident.
    public mutating func forget() { wanted = nil; isOurs = false; hadScreen = false; screenCame = nil }

    /// What the Mac's displays say, at every change of them; see "shown". A second screen made by hand is the person's too.
    public mutating func displays(isSecondScreen: Bool?) {
        shows = shown(shows, isSecondScreen: isSecondScreen)
        if shows != .same { isOurs = false }
    }

    /// SoundSplit's own steps have just reached this, for the person or for a repair.
    /// "connectedScreen": these steps connected it. Else it may show something the person chose in Control Center.
    public mutating func reached(_ goal: Goal, connectedScreen: Bool) {
        let wasOurs = isOurs
        forget(); declined = nil
        shows = goal.picture == .nothing ? .same : goal.picture
        guard goal.sound == .speaker || goal.sound == .screen else { return }
        wanted = goal; hadScreen = goal.picture != .nothing
        isOurs = goal.picture == .same && (connectedScreen || wasOurs || goal.chosen == .picture)
    }
    /// "Not Now": no second question about this connection.
    public mutating func decline(_ now: Situation) { declined = now.speaker?.id }

    /// "personAtControls": Control Center is open, so the change was somebody's click.
    public mutating func see(_ now: Situation, personAtControls: Bool, at time: Date) -> Care {
        if now.outputs.isEmpty { return .nothing }   // CoreAudio didn't answer: nobody knows
        if let choice, choice != now.choice { forget(); shows = .same }
        choice = now.choice
        let hasScreen = now.screen != nil
        defer { hadScreen = hasScreen }
        guard hasScreen else {
            guard hadScreen, let goal = wanted, goal.picture != .nothing else {
                if wanted == nil || wanted?.picture == .nothing { wanted = now.place == .speaker ? Goal(.nothing, .speaker, chosen: .sound) : nil }
                return .nothing
            }
            let wasOurs = isOurs
            isOurs = false   // until the repair has reached it again
            if !wasOurs || personAtControls || isWithin(Self.againSeconds, of: repaired, time) { wanted = nil; return .nothing }
            repaired = time
            return .reconnectScreen(goal)
        }
        if !hadScreen { screenCame = time }
        let onSpeaker = Goal(shows, .speaker, chosen: .sound)
        switch now.place {
        case .speaker: wanted = onSpeaker
        case .screen:
            if wanted?.sound == .speaker, wanted?.picture != .nothing, now.speaker != nil, isWithin(Self.followSeconds, of: screenCame, time) {
                screenCame = nil   // one try
                return .moveSoundBack(onSpeaker)
            }
            wanted = Goal(shows, .screen, chosen: .sound)
        case .elsewhere: wanted = nil
        }
        return .nothing
    }
    /// Whether to look if the speaker still takes sound: a dead connection keeps its name in the list (found 2026-12-28).
    public func shouldCheckSpeaker(_ now: Situation, isPlaying: Bool) -> Bool {
        wanted?.sound == .speaker && (now.screen != nil) == (wanted?.picture != .nothing) && now.place == .speaker && !isPlaying && now.speaker?.id != declined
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
