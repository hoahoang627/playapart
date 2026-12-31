// The sound held back until it matches the picture on the TV: the rules, and the line in which it waits.
import Foundation

public enum DelayLimit {
    public static let mostSeconds = 5.0, stepSeconds = 0.05
    public static let channels = 1...2        // a tap mixes more down to two
    public static let quietSeconds = 60.0     // nothing plays: the output is let go, so that the Mac can sleep
    public static let silentSeconds = 20.0    // an app plays, but nothing arrives
    public static let stoppedSeconds = 5.0    // the output doesn't ask for sound any more; Bluetooth needs a while to start
    /// The step nearest to where the slider is.
    public static func nearest(_ seconds: Double) -> Double { min(max((seconds / stepSeconds).rounded() * stepSeconds, 0), mostSeconds) }
}

/// Whether the sound of an output can be held back, and if not, why.
public enum DelayOffer: Equatable {
    case offered(String), airPlay(String), screen, tooManyChannels(String), nothing
}
/// Why a saved delay is off now, when the person could wonder.
public func delayPause(saved: Double, offer: DelayOffer, hasPicture: Bool, recording: [String], nothingArrives: Bool = false) -> DelayPause? {
    guard case .offered = offer, saved > 0 else { return nil }
    if !hasPicture { return .noPicture }
    return recording.first(where: isCall).map(DelayPause.call) ?? (nothingArrives ? .nothingArrives : nil)
}
public enum DelayPause: Equatable { case noPicture, nothingArrives, call(String)   // the app's bundle id
}
public func delayOffer(_ output: Output?, channels: Int) -> DelayOffer {
    guard let output else { return .nothing }
    if output.uid.hasSuffix(UIDEnding.screen) { return .screen }
    if output.uid.hasSuffix(UIDEnding.speaker) { return .airPlay(output.name) }   // the apps wait for it already
    return DelayLimit.channels.contains(channels) ? .offered(output.name) : .tooManyChannels(output.name)
}

/// The delay that is right now; 0: none. Without a picture on the TV nothing is late, and nobody can talk with seconds of delay.
public func delayNow(saved: Double, offer: DelayOffer, hasPicture: Bool, stepsRun: Bool, recording: [String]) -> Double {
    guard case .offered = offer, hasPicture, !stepsRun, !recording.contains(where: isCall) else { return 0 }
    return min(max(saved, 0), DelayLimit.mostSeconds)
}
/// Whether an app that listens to the microphone is one people talk through or record with. Parts of macOS listen all the time
/// (com.apple.MediaRemoteUIService did on macOS 27.3.1), and so does PlayApart while it holds the sound back.
public func isCall(_ bundle: String) -> Bool { bundle != Helper.app && !bundle.isEmpty && (!bundle.hasPrefix(Listeners.apple) || Listeners.people.contains { bundle.hasPrefix($0) }) }
enum Listeners {
    static let apple = "com.apple."
    static let people = ["com.apple.avconferenced", "com.apple.FaceTime", "com.apple.WebKit", "com.apple.Safari", "com.apple.VoiceMemos", "com.apple.QuickTimePlayerX", "com.apple.garageband", "com.apple.logic"]
}

/// Decides when the sound is held back. It only listens at first, while the apps play directly: nobody is left in silence when
/// macOS doesn't allow it, or while its question is still open. Once sound has arrived, it takes over.
public struct DelayWatch {
    public enum Finding: Equatable { case stay, hold, listen, quiet, stopped }
    public private(set) var holds = false
    /// An app plays, and it has never arrived here: most likely macOS doesn't allow it.
    public private(set) var nothingArrives = false
    private var playedAt: Date, askedAt: Date, silentSince: Date?
    public init(at time: Date) { playedAt = time; askedAt = time }
    /// "othersPlay": an app plays to this output. "heard": sound arrived since the last look. "asked": so did the output ask.
    public mutating func see(othersPlay: Bool, heard: Bool, asked: Bool, at time: Date) -> Finding {
        if asked { askedAt = time } else if time.timeIntervalSince(askedAt) >= DelayLimit.stoppedSeconds { return .stopped }
        if othersPlay || heard { playedAt = time } else if time.timeIntervalSince(playedAt) >= DelayLimit.quietSeconds { return .quiet }
        if heard { silentSince = nil; nothingArrives = false; if holds { return .stay }; holds = true; return .hold }
        guard othersPlay else { silentSince = nil; return .stay }
        silentSince = silentSince ?? time
        guard time.timeIntervalSince(silentSince!) >= DelayLimit.silentSeconds else { return .stay }
        if holds { holds = false; silentSince = time; return .listen }   // a silent scene, or macOS took the permission away
        nothingArrives = true; return .stay
    }
}

/// The line in which the sound waits. Two threads know it: the output's own moves the sound, and may neither wait nor allocate;
/// the other one only sets "wanted" and "plays" and reads the marks, one word each. Whoever made it frees it, after the output has stopped.
public struct DelayLine {
    struct State { var written = 0, used = 0, wanted = 0, fade = 0; var turns = 0, heard = 0, plays = 0, since = DelayLine.never }
    /// Where a turn's sound comes from or goes to: right is nil for one channel; "step" is the distance between two samples.
    public struct Place {
        let left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>?, step: Int
        public init(left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>?, step: Int) { self.left = left; self.right = right; self.step = step }
    }
    static let never = Int.max
    static let fadeFrames = 2048, spareSeconds = 1.0   // a turn is far shorter
    private static let channels = 2
    private let size: Int, rate: Double, samples: UnsafeMutablePointer<Float>, state: UnsafeMutablePointer<State>

    public init(rate: Double, seconds: Double) {
        self.rate = rate; size = Int(rate * (DelayLimit.mostSeconds + Self.spareSeconds))
        samples = .allocate(capacity: size * Self.channels); samples.initialize(repeating: 0, count: size * Self.channels)
        state = .allocate(capacity: 1); state.initialize(to: State())
        set(seconds); state.pointee.used = state.pointee.wanted
    }
    public func free() { samples.deallocate(); state.deallocate() }
    public func set(_ seconds: Double) { state.pointee.wanted = Int(min(max(seconds, 0), DelayLimit.mostSeconds) * rate) }
    /// Whether the held-back sound is given out. Until then it is only taken in, and the output gets silence. What came in before
    /// is never given out: the person has heard it directly.
    public func play(_ on: Bool) { state.pointee.plays = on ? 1 : 0 }
    public var turns: Int { state.pointee.turns }   // how often the output asked
    public var heard: Int { state.pointee.heard }   // in how many of them something could be heard

    /// Takes this turn's sound in and gives out what came in "wanted" earlier. A new delay fades in: a jump would crackle.
    public func turn(_ from: Place, _ to: Place, frames: Int) {
        var loud = false
        if state.pointee.plays == 0 { state.pointee.since = Self.never } else if state.pointee.since == Self.never { state.pointee.since = state.pointee.written }
        for frame in 0..<frames {
            let place = (state.pointee.written + frame) % size * Self.channels, left = from.left[frame * from.step], right = from.right?[frame * from.step] ?? left
            samples[place] = left; samples[place + 1] = right
            if left != 0 || right != 0 { loud = true }
        }
        if state.pointee.fade == 0, state.pointee.wanted != state.pointee.used { state.pointee.fade = Self.fadeFrames }
        for frame in 0..<frames {
            let now = state.pointee.written + frame
            if state.pointee.plays == 0 { to.left[frame * to.step] = 0; to.right?[frame * to.step] = 0; continue }
            var left = sample(now - state.pointee.used, 0), right = sample(now - state.pointee.used, 1)
            if state.pointee.fade > 0 {
                let old = Float(state.pointee.fade) / Float(Self.fadeFrames), target = state.pointee.wanted
                left = left * old + sample(now - target, 0) * (1 - old); right = right * old + sample(now - target, 1) * (1 - old)
                state.pointee.fade -= 1
                if state.pointee.fade == 0 { state.pointee.used = target }
            }
            if let second = to.right { to.left[frame * to.step] = left; second[frame * to.step] = right } else { to.left[frame * to.step] = (left + right) / 2 }
        }
        state.pointee.written += frames; state.pointee.turns += 1
        if loud { state.pointee.heard += 1 }
    }
    private func sample(_ frame: Int, _ channel: Int) -> Float { frame < state.pointee.since || frame < 0 ? 0 : samples[frame % size * Self.channels + channel] }
}
