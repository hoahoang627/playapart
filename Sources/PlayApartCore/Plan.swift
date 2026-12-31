// What to do to get the sound where it is wanted: rules only, nothing here touches the Mac.
import Foundation

/// The AirPlay names of the devices the person chose.
public struct Choice: Equatable {
    public static let noScreen = "soundsplit:no-screen"   // chosen as the screen: only sound, no TV. Saved on people's Macs, so it keeps the first name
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
    public static let macSpeakers = "BuiltInSpeakerDevice"   // the whole uid of the Mac's own speakers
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

/// What the screen shows. The menu's first group.
public enum Showing: Equatable {
    case nothing        // no AirPlay picture
    case same           // everything on the Mac's screen
    case secondScreen   // a desktop of its own, beside the Mac's
    case oneApp         // the window or app that the person picks
}
/// Where the sound goes. The menu's second group.
public enum Sound: Equatable {
    case speaker, screen
    case output(uid: String, name: String)   // another of the Mac's outputs
}
/// How it should be. The person chooses one of the two; the other one is as it was.
public struct Goal: Equatable {
    public enum Part { case picture, sound }
    public let picture: Showing
    public let sound: Sound?   // nil: wherever macOS puts it
    public let chosen: Part
    /// How it is already: a click on it does nothing.
    public var changesNothing: Bool { chosen == .sound && sound == nil }
    public init(_ picture: Showing, _ sound: Sound?, chosen: Part) { self.picture = picture; self.sound = sound; self.chosen = chosen }
}

public enum Step: Equatable {
    case chooseSpeaker     // in Control Center's Sound: macOS drops the screen when this is done
    case connectScreen     // in Control Center's Screen Mirroring: macOS moves the sound to the screen when this is done
    case disconnectScreen  // there too
    case chooseContent(Showing)   // there too, in macOS's own window for what the screen shows
    case moveSoundToSpeaker
    case moveSoundToScreen
    case moveSoundTo(uid: String, name: String)
    case moveWindow        // to the second screen: the front app's, or the one that was there before
    public var needsControlCenter: Bool {
        switch self {
        case .chooseSpeaker, .connectScreen, .disconnectScreen, .chooseContent: return true
        case .moveSoundToSpeaker, .moveSoundToScreen, .moveSoundTo, .moveWindow: return false
        }
    }
}

extension Situation {
    var mayHavePicture: Bool { screen != nil || hasEmptyScreen }
    /// Where the sound is, to put it back there.
    var sound: Sound? {
        switch place {
        case .speaker: return .speaker
        case .screen: return .screen
        case .elsewhere: return current.map { .output(uid: $0.uid, name: $0.name) }
        }
    }
}

/// What the person last chose for the sound; it counts when the screen is connected anew.
public enum SoundHabit: String { case speaker, screen, other }
extension Sound {
    public var habit: SoundHabit {
        switch self {
        case .speaker: return .speaker
        case .screen: return .screen
        case .output: return .other
        }
    }
}

/// What a choice says about that; nil: nothing.
public func habit(after goal: Goal) -> SoundHabit? { goal.chosen == .sound ? goal.sound?.habit : nil }

/// The person chose what the screen shows. The sound stays where it is; but a screen that is connected anew takes it along,
/// and from the Mac's own speakers it then goes where the person usually wants it.
public func goal(picture: Showing, _ now: Situation, habit: SoundHabit) -> Goal {
    var sound = now.sound
    if picture == .nothing {
        if sound == .screen { sound = now.speaker == nil ? nil : .speaker }
    } else if now.screen == nil, now.current == nil || now.current?.uid == UIDEnding.macSpeakers {
        switch habit {
        case .speaker: sound = .speaker
        case .screen: sound = .screen
        case .other: break
        }
    }
    return Goal(picture, sound, chosen: .picture)
}
/// The person chose where the sound goes. The screen goes on showing what it shows.
public func goal(sound: Sound, _ now: Situation, shows: Showing) -> Goal { Goal(now.screen == nil ? .nothing : shows, sound, chosen: .sound) }

/// The steps in the order that works: the speaker before the screen (choosing it drops the screen), the sound after the
/// screen (it follows it), a window last.
public func steps(to goal: Goal, from now: Situation) -> [Step] {
    let speakerFirst: [Step] = goal.sound == .speaker && now.speaker == nil ? [.chooseSpeaker] : []
    let move: [Step]
    switch goal.sound {
    case .speaker: move = [.moveSoundToSpeaker]
    case .screen: move = goal.picture == .nothing ? [] : [.moveSoundToScreen]
    case .output(let uid, let name): move = [.moveSoundTo(uid: uid, name: name)]
    case nil: move = []
    }
    if goal.picture == .nothing {
        // The picture first: when the sound is on the Mac's own speakers while it stops, the screen's output stays in the
        // list (macOS 27.3.1, 2026-12-30). Sound that is there already stays: nobody's headphones go to the TV for that.
        // To the speaker it goes before that too, so that it isn't heard from the Mac meanwhile.
        let stops = goal.chosen == .picture && now.mayHavePicture
        return speakerFirst + (stops ? (goal.sound == .speaker ? move : []) + [.disconnectScreen] : []) + move
    }
    let connects = now.screen == nil || !speakerFirst.isEmpty, isChosen = goal.chosen == .picture
    // Connected anew it shows what macOS remembers, everything or a second screen: what it should show comes at once.
    let chooses = connects || isChosen
    return speakerFirst + (connects ? [.connectScreen] : []) + (chooses ? [.chooseContent(goal.picture)] : [])
        + (connects || !isChosen ? move : []) + (goal.picture == .secondScreen && (connects || isChosen) ? [.moveWindow] : [])   // macOS took it back to the Mac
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

/// What to put back when a step failed, so that nobody is left with a dark screen, with silence, or with more on the screen than
/// they asked for. "before": how it was when the steps began.
public func recovery(from failed: Step, to goal: Goal, now: Situation, before: Situation) -> [Step] {
    let isNew = now.screen != nil && now.screen?.id != before.screen?.id   // connected by these steps
    switch failed {
    case .chooseSpeaker: return goal.picture == .same && now.screen == nil ? [.connectScreen] : []   // the picture at least
    case .connectScreen, .chooseContent:
        guard isNew else { return [] }
        guard goal.picture == .same else { return [.disconnectScreen] }   // it shows everything
        switch goal.sound {   // an empty desktop, but the sound goes where it was wanted
        case .speaker: return now.speaker != nil ? [.moveSoundToSpeaker] : []
        case .output(let uid, let name): return [.moveSoundTo(uid: uid, name: name)]
        case .screen, nil: return []
        }
    case .moveSoundToSpeaker:
        if before.place == .elsewhere, let old = before.current { return [.moveSoundTo(uid: old.uid, name: old.name)] }
        return now.screen != nil ? [.moveSoundToScreen] : []
    case .disconnectScreen:   // the picture can't be stopped, but the sound can go where it is wanted
        if case .output(let uid, let name) = goal.sound { return [.moveSoundTo(uid: uid, name: name)] }
        return []
    case .moveSoundToScreen, .moveSoundTo, .moveWindow: return []
    }
}

/// An open app that can go to the screen alone. "id": its process.
public struct OpenApp: Equatable {
    public let id: Int32, name: String
    public init(id: Int32, name: String) { self.id = id; self.name = name }
}
/// A line of the menu that changes something.
public struct Line: Equatable {
    public let title: String
    public let goal: Goal
    public let isOn: Bool        // this is how it is now
    public var app: Int32? = nil // the one that goes to the screen
}
/// What the screen shows; none without a TV. "there": the app that fills a second screen now. Behind the line of the second
/// screen is the list of apps (appLines): PlayApart never guesses one. That one app is mirrored isn't offered (a window in full
/// screen or behind another one leaves the TV empty), and has no tick: macOS doesn't say it.
public func pictureLines(_ now: Situation, shows: Showing, there: OpenApp?, habit: SoundHabit) -> [Line] {
    guard now.choice.screen != nil else { return [] }
    let shown = now.screen == nil ? Showing.nothing : shows, isSecond = shown == .secondScreen
    func line(_ picture: Showing, _ title: String) -> Line { Line(title: title, goal: goal(picture: picture, now, habit: habit), isOn: picture == shown) }
    return [line(.nothing, Texts.nothing), line(.same, Texts.wholeDesktop), line(.secondScreen, isSecond ? Texts.oneApp(there?.name) : Texts.oneApp)]
}
/// The apps to choose from, by name. The one that is there already changes nothing.
public func appLines(_ now: Situation, shows: Showing, apps: [OpenApp], there: OpenApp?, habit: SoundHabit) -> [Line] {
    let there = now.screen != nil && shows == .secondScreen ? there : nil, missing = there.map { apps.contains($0) ? [] : [$0] } ?? []
    return (apps + missing).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }.map { app in
        let isOn = app == there
        return Line(title: app.name, goal: isOn ? Goal(.secondScreen, nil, chosen: .sound) : goal(picture: .secondScreen, now, habit: habit), isOn: isOn, app: app.id)
    }
}
/// Where the sound goes: the speaker, also while it isn't connected, the screen while it shows something, then the Mac's
/// other outputs. One with the speaker's name is the same device connected in another way.
/// "delay": how much later the output that plays now does so.
public func soundLines(_ now: Situation, shows: Showing, delay: Double = 0) -> [Line] {
    func line(_ sound: Sound, _ title: String) -> Line { Line(title: title + (now.sound == sound ? Texts.later(delay) : ""), goal: goal(sound: sound, now, shows: shows), isOn: now.sound == sound) }
    return [line(.speaker, now.choice.speaker + (now.speaker == nil && now.screen != nil ? Texts.meanwhile(shows) : ""))] + (now.screen.map { [line(.screen, $0.name)] } ?? [])
        + now.others.map { line(.output(uid: $0.uid, name: $0.name), $0.name == now.choice.speaker ? Texts.notByAirPlay($0.name) : $0.name) }
}

/// Goals by the words of "--go"; an output by its line in the menu, without what follows in brackets for the first with that name.
public enum Target {
    public static let tv = "tv", sound = "sound", none = "none"
    public static let pictures: [String: Showing] = ["nothing": .nothing, "same": .same, "second-screen": .secondScreen, "one-app": .oneApp]
}
public func goal(_ words: [String], _ now: Situation, shows: Showing, habit: SoundHabit) -> Goal? {
    guard words.count == 2 else { return nil }
    switch words[0] {
    case Target.tv: return now.choice.screen == nil ? nil : Target.pictures[words[1]].map { goal(picture: $0, now, habit: habit) }
    case Target.sound: return soundLines(now, shows: shows).first { $0.title == words[1] || $0.title.hasPrefix(words[1] + Texts.bracket) }?.goal
    default: return nil
    }
}

/// The name of a case without what it carries: what the log may say, because it names no device and no app.
public func kind(_ value: Any) -> String { String(describing: value).prefix { $0 != "(" }.description }
