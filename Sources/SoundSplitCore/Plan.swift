// What to do to get the sound where it is wanted: rules only, nothing here touches the Mac.
import Foundation

/// The AirPlay names of the devices the person chose.
public struct Choice: Equatable {
    public static let noScreen = "soundsplit:no-screen"   // chosen as the screen, and no device's name: only sound, no TV
    public let speaker: String        // gets the sound
    public let screen: String?        // keeps the picture; nil = only sound, no TV
    public init(speaker: String, screen: String?) { self.speaker = speaker; self.screen = screen }
    /// Nil until both are chosen ("no TV" is a choice too), and for one device chosen twice (then there is nothing to split).
    public init?(chosenSpeaker speaker: String?, chosenScreen screen: String?) {
        guard let speaker, let screen, !speaker.isEmpty, !screen.isEmpty, speaker != screen else { return nil }
        self.init(speaker: speaker, screen: screen == Self.noScreen ? nil : screen)
    }
    public var names: [String] { [speaker, screen].compactMap { $0 } }
}

/// One of the Mac's sound outputs.
public struct Output: Equatable {
    public let id: UInt32
    public let name: String
    public let uid: String
    public let canBeChosen: Bool   // macOS keeps some apps' own outputs off its list
    public init(id: UInt32, name: String, uid: String, canBeChosen: Bool = true) { self.id = id; self.name = name; self.uid = uid; self.canBeChosen = canBeChosen }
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
    public let hasEmptyScreen: Bool
    /// "emptyScreen": an output that a screen left in the list when its picture stopped. It counts as not there, though a new
    /// picture may use it again.
    public init(outputs: [Output], currentID: UInt32?, choice: Choice, emptyScreen: UInt32? = nil) {
        self.outputs = outputs.filter { $0.id != emptyScreen }; self.currentID = currentID; self.choice = choice
        hasEmptyScreen = self.outputs.count < outputs.count
    }
    public var current: Output? { outputs.first { $0.id == currentID } }
    public var speaker: Output? { outputs.first { $0.name == choice.speaker && $0.uid.hasSuffix(UIDEnding.speaker) } }
    public var screen: Output? { outputs.first { $0.name == choice.screen && $0.uid.hasSuffix(UIDEnding.screen) } }
    /// Besides the chosen speaker, what can play without a TV: the Mac's own speakers, headphones and the like.
    public var others: [Output] {
        outputs.filter { $0.canBeChosen && !$0.uid.hasSuffix(UIDEnding.screen) && !($0.uid.hasSuffix(UIDEnding.speaker) && choice.names.contains($0.name)) }
    }
    public var place: Place {
        guard let currentID else { return .elsewhere }
        if currentID == speaker?.id { return .speaker }
        if currentID == screen?.id { return .screen }
        return .elsewhere
    }
}

/// What a screen shows instead of everything on the Mac's screen.
public enum Content: Equatable {
    case oneApp         // the window or app that the person picks
    case secondScreen   // a desktop of its own, beside the Mac's
}

public enum Goal: Equatable {
    case soundOnSpeaker    // the picture stays on, or goes to, the screen
    case soundOnScreen
    case show(Content)     // on the screen; the sound stays where it is
    case soundOnly         // on the speaker, with no picture on the screen
    case soundOnlyOn(uid: String, name: String)   // the same on one of the Mac's other outputs
    public var needsScreen: Bool { [.soundOnSpeaker, .soundOnScreen].contains(self) || content != nil }
    public var content: Content? { if case .show(let content) = self { return content }; return nil }
}

public enum Step: Equatable {
    case chooseSpeaker     // in Control Center's Sound: macOS drops the screen when this is done
    case connectScreen     // in Control Center's Screen Mirroring: macOS moves the sound to the screen when this is done
    case moveSoundToSpeaker
    case moveSoundToScreen
    case moveSoundTo(uid: String, name: String)
    case disconnectScreen  // in Control Center's Screen Mirroring
    case chooseContent(Content)   // there too, in macOS's own window for what the screen shows
    case moveWindow        // the front app's window goes to the second screen
    public var needsControlCenter: Bool { [.chooseSpeaker, .connectScreen, .disconnectScreen, .chooseContent(.oneApp), .chooseContent(.secondScreen)].contains(self) }
}

/// "content": what the screen shows now. Connected anew it shows everything, so that is chosen again at once.
public func steps(to goal: Goal, from now: Situation, content: Content?) -> [Step] {
    let plan = steps(to: goal, from: now)
    guard let content, goal.content == nil else { return plan }
    return plan.flatMap { $0 == .connectScreen ? [$0, .chooseContent(content)] : [$0] }
}
/// The steps in the order that works: the speaker before the screen (choosing it drops the screen), the sound last (it follows the screen).
public func steps(to goal: Goal, from now: Situation) -> [Step] {
    switch goal {
    case .soundOnSpeaker:
        if now.speaker == nil { return [.chooseSpeaker, .connectScreen, .moveSoundToSpeaker] }
        return now.screen == nil ? [.connectScreen, .moveSoundToSpeaker] : [.moveSoundToSpeaker]
    case .soundOnScreen:
        return now.screen == nil ? [.connectScreen, .moveSoundToScreen] : [.moveSoundToScreen]
    case .show(let content):
        let show = [Step.chooseContent(content)], window: [Step] = content == .secondScreen ? [.moveWindow] : []
        guard now.screen == nil else { return show + window }
        // The choice at once: until then the screen shows everything. The sound follows the screen: back where it was.
        let back = now.place == .speaker ? .moveSoundToSpeaker : now.current.map { Step.moveSoundTo(uid: $0.uid, name: $0.name) } ?? .moveSoundToScreen
        return [.connectScreen] + show + [back] + window
    case .soundOnly:
        let connect: [Step] = now.speaker == nil ? [.chooseSpeaker] : []
        // Once more at the end, in case macOS moves the sound when the screen goes.
        return connect + (now.mayHavePicture ? [.moveSoundToSpeaker, .disconnectScreen, .moveSoundToSpeaker] : [.moveSoundToSpeaker])
    case .soundOnlyOn(let uid, let name):
        let move = Step.moveSoundTo(uid: uid, name: name)
        // The picture first: when the sound is on the Mac's own speakers while it stops, the screen's output stays in the
        // list (macOS 27.3.1, 2026-12-30). Sound that is there already stays: nobody's headphones go to the TV for that.
        return now.mayHavePicture ? [.disconnectScreen, move] : [move]
    }
}
extension Situation { var mayHavePicture: Bool { screen != nil || hasEmptyScreen } }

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

/// What to put back when a step failed, so that nobody is left with a dark screen, with silence, or with more on the screen than
/// they asked for. "before": how it was when the steps began.
public func recovery(from failed: Step, to goal: Goal, now: Situation, before: Situation) -> [Step] {
    func toScreen() -> [Step] { now.screen != nil ? [.moveSoundToScreen] : [] }
    // Nobody picked an app, and the screen was connected just now: it shows everything.
    if case .chooseContent = failed { return now.screen != nil && now.screen?.id != before.screen?.id ? [.disconnectScreen] : [] }
    switch goal {
    case .soundOnlyOn(let uid, let name):   // the picture can't be stopped, but the sound can go where it is wanted
        let move = Step.moveSoundTo(uid: uid, name: name)
        return failed == move ? [] : [move]
    case .soundOnly:
        guard failed == .moveSoundToSpeaker else { return [] }   // the person wants no picture there
        if before.place == .elsewhere, let old = before.current { return [.moveSoundTo(uid: old.uid, name: old.name)] }
        return toScreen()
    case .show:
        if failed == .connectScreen { return before.screen == nil && now.screen != nil ? [.disconnectScreen] : [] }
        return failed == .moveSoundToSpeaker ? toScreen() : []
    case .soundOnSpeaker, .soundOnScreen:
        switch failed {
        case .chooseSpeaker: return before.screen != nil && now.screen == nil ? [.connectScreen] : []
        case .moveSoundToSpeaker: return toScreen()
        case .connectScreen, .moveSoundToScreen, .moveSoundTo, .disconnectScreen, .chooseContent, .moveWindow: return []
        }
    }
}

/// A line of the menu that connects something.
public struct Line: Equatable {
    public let title: String
    public let goal: Goal
    public let isOn: Bool   // this is how it is now
}
/// Sound and picture; none without a TV.
/// "content": what the screen shows; "front": the app whose window would go to a second screen.
public func lines(_ now: Situation, content: Content? = nil, front: String? = nil) -> [Line] {
    guard now.choice.screen != nil else { return [] }
    return [Line(title: Texts.soundOnSpeaker(now, content: content), goal: .soundOnSpeaker, isOn: now.place == .speaker && now.screen != nil),
            Line(title: Texts.soundOnScreen(now), goal: .soundOnScreen, isOn: now.place == .screen),
            Line(title: Texts.secondScreen(now, front: front), goal: .show(.secondScreen), isOn: false),
            Line(title: Texts.oneApp(now), goal: .show(.oneApp), isOn: false)]   // no ticks: macOS doesn't say what is shown
}
/// Only sound: the speaker, also while it isn't connected, then the Mac's other outputs. One with the speaker's name is the
/// same device connected in another way.
public func soundOnlyLines(_ now: Situation) -> [Line] {
    let alone = now.screen == nil
    return [Line(title: now.choice.speaker, goal: .soundOnly, isOn: alone && now.place == .speaker)]
        + now.others.map { Line(title: $0.name == now.choice.speaker ? Texts.notByAirPlay($0.name) : $0.name, goal: .soundOnlyOn(uid: $0.uid, name: $0.name), isOn: alone && now.currentID == $0.id) }
}

/// Goals by the words of "--go"; an output by its line in the menu.
public enum Target { public static let speaker = "speaker", screen = "screen", soundOnly = "sound-only", oneApp = "one-app", secondScreen = "second-screen", none = "none" }
public func goal(_ words: [String], _ now: Situation) -> Goal? {
    let hasScreen = now.choice.screen != nil
    switch words {
    case [Target.speaker]: return hasScreen ? .soundOnSpeaker : nil
    case [Target.screen]: return hasScreen ? .soundOnScreen : nil
    case [Target.oneApp]: return hasScreen ? .show(.oneApp) : nil
    case [Target.secondScreen]: return hasScreen ? .show(.secondScreen) : nil
    case [Target.soundOnly]: return .soundOnly
    case let words where words.count == 2 && words[0] == Target.soundOnly: return soundOnlyLines(now).first { $0.title == words[1] }?.goal
    default: return nil
    }
}
