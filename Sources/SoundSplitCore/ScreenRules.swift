// What is on the TV when it is a second screen: rules only.
import CoreGraphics
import Foundation

/// What the screen shows, from what was known and what the Mac's displays say. "isSecondScreen" is nil when nobody can tell:
/// with the lid closed the TV is the Mac's only display, whatever it was before. That the screen shows only one app is known
/// from the person's last choice alone.
public func shown(_ known: Showing, isSecondScreen: Bool?) -> Showing {
    guard let isSecondScreen else { return known }
    if isSecondScreen { return .secondScreen }
    return known == .oneApp ? .oneApp : .same
}

/// The TV among the displays when it has just become a second screen, for the time until macOS gives its name. While it shows
/// the same as the Mac, the TV can be the only active display, and the one that then appears is the Mac's own (macOS 27.3.1,
/// 2026-12-30). nil: nobody can tell, so its name has to.
public func appeared(_ now: Set<UInt32>, after before: Set<UInt32>, builtIn: Set<UInt32>) -> UInt32? {
    let new = now.subtracting(before)
    return new.count == 1 && new.isDisjoint(with: builtIn) ? new.first : nil
}

/// With the lid closed the TV is the Mac's only screen. macOS then shows the usual desktop on it, and the film, in full screen
/// on a desktop of its own, is hidden behind that (macOS 27.3.1, 2026-12-30).
public struct LidWatch {
    public static let lookAgainSeconds = 3.0   // after a change of the displays: windows arrive later
    public static let passingSeconds = 2 * lookAgainSeconds   // meanwhile a look can miss the second screen or its app
    private var app: Int32?   // fills the second screen, by its process
    private var missedAt: Date?
    public init() {}
    /// "filledBy": the app that fills the screen now. Answers, once for each closing, the app that has to come forward.
    public mutating func see(isSecondScreen: Bool?, filledBy: Int32?, at time: Date) -> Int32? {
        if isSecondScreen == true, let filledBy { app = filledBy; missedAt = nil; return nil }
        if let missedAt, time.timeIntervalSince(missedAt) > Self.passingSeconds { app = nil }   // it left the screen long ago
        guard isSecondScreen == nil else { missedAt = missedAt ?? time; return nil }
        defer { app = nil; missedAt = nil }
        return app
    }
}

/// Brings the film back as soon as the desktop covers it. macOS shows the desktop at once, but can change the app in front a little
/// later, and takes no notice of a wish for the app that is in front already: so SoundSplit looks for a while and asks again.
public struct FrontWatch {
    public static let watchSeconds = 3.0, againSeconds = 0.6, lookSeconds = 0.1, plainAsks = 2   // it took 1.6 s to ask and 0.7 s to change before
    public enum Move { case wait, ask, askAgain, finished }
    private let start: Date
    private var askedAt: Date?, asked = 0
    public init(at time: Date) { start = time }
    /// "isOnlyScreen": the lid is still closed. "askAgain" also takes the front away from the app for a moment: only when asking
    /// twice didn't help.
    public mutating func see(isSeen: Bool, isOnlyScreen: Bool, at time: Date) -> Move {
        if !isOnlyScreen || time.timeIntervalSince(start) >= Self.watchSeconds { return .finished }   // the person goes on
        if isSeen { return .wait }
        if let askedAt, time.timeIntervalSince(askedAt) < Self.againSeconds { return .wait }
        askedAt = time; asked += 1
        return asked <= Self.plainAsks ? .ask : .askAgain
    }
}

/// Whether these steps would leave the Mac without any screen: with the lid closed it would fall asleep half way.
public func needsLid(_ plan: [Step], from now: Situation, isOnlyScreen: Bool) -> Bool { isOnlyScreen && now.screen != nil && plan.contains(.chooseSpeaker) }

/// Whether a window in macOS's list is one that a person sees as a window: apps also keep bars and empty stand-ins there
/// (1920 x 30 and exactly 500 x 500, seen on macOS 27.3.1).
public func isRealWindow(width: Double, height: Double, alpha: Double) -> Bool {
    alpha > 0 && width >= WindowSize.leastWidth && height >= WindowSize.leastHeight && !(width == WindowSize.standIn && height == WindowSize.standIn)
}
public enum WindowSize { public static let leastWidth = 300.0, leastHeight = 200.0, standIn = 500.0, most = 0.8 }

/// The app that gets the keyboard back after another one was sent to the screen, so that the person goes on where they were. Not
/// one that was on the screen itself, and none when the screen isn't known to be one of its own: it would cover what has just
/// been put there. When nothing was sent, everything is as before.
public func returnsTo(_ before: Int32?, sent: Int32?, wasOnScreen: Bool, isSecondScreen: Bool?, done: Bool) -> Int32? {
    guard sent != nil, before != sent else { return nil }
    return !done || (isSecondScreen == true && !wasOnScreen) ? before : nil
}

/// How a screen shows itself after it connected. macOS connects one as a second screen again when it was one before.
public enum Arrival { case notYet, showsEverything, secondScreen }
/// "isSecondScreen" is nil with the lid closed: it is the only screen, and shows everything there is.
public func arrival(isSecondScreen: Bool?, isMirrored: Bool) -> Arrival {
    guard let isSecondScreen else { return .showsEverything }
    return isSecondScreen ? .secondScreen : isMirrored ? .showsEverything : .notYet
}

/// Whether a window takes up most of a screen: a film that has left full screen is still the app on the TV (1920 x 1050 of 1080).
public func isMostOf(_ screen: CGRect, _ window: CGRect) -> Bool {
    let common = window.intersection(screen)
    return !common.isNull && common.width * common.height >= WindowSize.most * screen.width * screen.height
}
