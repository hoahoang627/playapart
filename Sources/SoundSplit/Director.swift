// Carries out the steps, one after the other, off the main thread.
import Foundation
import SoundSplitCore

struct Director {
    let choice: Choice
    private static let connectSeconds = 30.0      // a TV took up to 12 s to come back (measured 2026-12-27)
    private static let dropSeconds = 5.0          // macOS drops the screen within 1 s of choosing another device
    private static let followSeconds = 5.0        // macOS moves the sound to a screen just after it connects
    private static let settleSeconds = 1.0        // after that move, before the sound is moved again
    private static let pollSeconds = 0.3
    private static let restartSeconds = 8.0       // after AirPlay restarted, until its devices are offered again (8 s was enough, 2026-12-28)

    var now: Situation { Situation(outputs: AudioOutputs.all(), currentID: AudioOutputs.currentID(), choice: choice) }

    /// Restarts a stuck AirPlay and tries once more. The picture goes dark meanwhile: only when the person asked for the steps.
    func runRepairing(_ goal: Goal, log: (String) -> Void = { _ in }) -> Outcome {
        let first = run(goal, log: log)
        guard first == .stuck else { return first }
        log("restarting AirPlay")
        guard AirPlayReset.restart() == .restarted else { return first }
        Thread.sleep(forTimeInterval: Self.restartSeconds)
        let second = run(goal, log: log)
        return second == .stuck ? .stillStuck : second
    }
    func run(_ goal: Goal, log: (String) -> Void = { _ in }) -> Outcome {
        let before = now, plan = steps(to: goal, from: before)
        let usesControlCenter = plan.contains(where: \.needsControlCenter)
        if usesControlCenter, !Permission.isGiven { return .needsPermission }
        defer { if usesControlCenter { ControlCenter.close(); AirPlayMessages.close(about: choice) } }
        for step in plan {
            log("\(step)")
            let outcome = perform(step)
            guard outcome == .done else {
                for repair in recovery(from: step, now: now, screenWasOn: before.screen != nil) { log("putting back: \(repair)"); _ = perform(repair) }
                return outcome
            }
        }
        return .done
    }
    /// Opens both pages and says what is offered; presses no device.
    func look(log: (String) -> Void) {
        guard Permission.isGiven else { log("no accessibility permission"); return }
        for page in [Page.sound(device: choice.speaker), .screenMirroring(device: choice.screen)] {
            log("\(page): " + describe(ControlCenter.find(on: page)))
        }
        ControlCenter.close()
    }

    private func describe(_ finding: ControlCenter.Finding) -> String {
        switch finding {
        case .found(let control, _): return "offered, " + (control.isOn ? "on" : "off")
        case .notOffered: return "not offered"
        case .lost: return "page not reached"
        }
    }
    private func perform(_ step: Step) -> Outcome {
        switch step {
        case .chooseSpeaker:
            let outcome = connect(.sound(device: choice.speaker), choice.speaker) { now.speaker != nil }
            // Else the screen, on its way out, would look connected to the next step.
            if outcome == .done { _ = wait(Self.dropSeconds) { now.screen == nil } }
            return outcome
        case .connectScreen:
            let outcome = connect(.screenMirroring(device: choice.screen), choice.screen) { now.screen != nil }
            if outcome == .done { _ = wait(Self.followSeconds) { now.place == .screen }; Thread.sleep(forTimeInterval: Self.settleSeconds) }
            return outcome
        case .moveSoundToSpeaker: return move(to: { now.speaker }, choice.speaker)
        case .moveSoundToScreen: return move(to: { now.screen }, choice.screen)
        }
    }
    private func connect(_ page: Page, _ name: String, _ isConnected: () -> Bool) -> Outcome {
        if isConnected() { return .done }
        switch ControlCenter.find(on: page) {
        case .notOffered: return .notFound(name)
        case .lost: return .lost
        case .found(let control, let element):
            let way = approach(isConnected: isConnected(), switchIsOn: control.isOn)
            if way == .press { ControlCenter.press(element) }
            return wait(Self.connectSeconds, for: isConnected) ? .done : failure(after: way, device: name)
        }
    }
    private func move(to output: () -> Output?, _ name: String) -> Outcome {
        guard let target = output(), AudioOutputs.choose(target),
              wait(Self.connectSeconds, for: { AudioOutputs.currentID() == target.id }) else { return .notConnected(name) }
        switch AudioOutputs.start(target) {
        case .plays: return .done
        case .silent: return .notConnected(name)
        case .refused: return .stuck
        }
    }
    private func wait(_ seconds: Double, for happened: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(seconds)
        while !happened() { if Date() > end { return false }; Thread.sleep(forTimeInterval: Self.pollSeconds) }
        return true
    }
}
