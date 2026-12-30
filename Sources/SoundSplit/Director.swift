// Carries out the steps, one after the other, off the main thread.
import AppKit
import SoundSplitCore
import os

/// The output that a screen left in the list when SoundSplit stopped its picture.
private let emptyScreen = OSAllocatedUnfairLock<UInt32?>(initialState: nil)

struct Director {
    let choice: Choice
    var mover: NSRunningApplication?              // whose window goes to a second screen, or back to it
    private static let connectSeconds = 30.0      // a TV took up to 12 s to come back (measured 2026-12-27)
    private static let dropSeconds = 5.0          // macOS drops the screen within 1 s of choosing another device
    private static let leaveSeconds = 4.0         // a stopped screen's output is gone within 1 s, or stays (measured 2026-12-30)
    private static let followSeconds = 5.0        // macOS moves the sound to a screen just after it connects
    private static let settleSeconds = 1.0        // after that move, before the sound is moved again
    private static let pollSeconds = 0.3
    private static let extendSeconds = 15.0       // for the second screen to appear
    private static let restartSeconds = 8.0       // after AirPlay restarted, until its devices are offered again (8 s was enough, 2026-12-28)

    var now: Situation {
        let outputs = AudioOutputs.all()
        let empty = emptyScreen.withLock { id in if !outputs.contains(where: { $0.id == id }) { id = nil }; return id }
        return Situation(outputs: outputs, currentID: AudioOutputs.currentID(), choice: choice, emptyScreen: empty)
    }

    /// Restarts a stuck AirPlay and tries once more. The picture goes dark meanwhile: only when the person asked for the steps.
    func runRepairing(_ goal: Goal, log: (String) -> Void = { _ in }) -> Outcome {
        if let refusal = refusal(goal) { return refusal }   // before an app comes forward for nothing
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier, sends = goal.picture == .secondScreen && goal.chosen == .picture
        let wasOnScreen = front.flatMap { app in choice.screen.map { SecondScreen.shows(app, on: $0) } } ?? false
        let result = repairing(goal, windowToMove(goal), log: log)
        if sends, let back = returnsTo(front, sent: mover?.processIdentifier, wasOnScreen: wasOnScreen, isSecondScreen: choice.screen.flatMap(SecondScreen.isThere), done: result == .done) { OpenApps.bringForward(back) }
        return result
    }
    private func repairing(_ goal: Goal, _ window: FrontWindow?, log: (String) -> Void) -> Outcome {
        let first = run(goal, window, log: log)
        guard first == .stuck else { return first }
        if let screen = choice.screen, now.screen != nil, SecondScreen.isThere(screen) == nil { return .needsLid(screen) }
        log("restarting AirPlay")
        guard AirPlayReset.restart() == .restarted else { return first }
        Thread.sleep(forTimeInterval: Self.restartSeconds)
        let second = run(goal, window, log: log)
        return second == .stuck ? .stillStuck : second
    }
    func run(_ goal: Goal, log: (String) -> Void = { _ in }) -> Outcome { run(goal, windowToMove(goal), log: log) }
    private func refusal(_ goal: Goal) -> Outcome? {
        let now = now, plan = steps(to: goal, from: now)
        if plan.contains(where: \.needsControlCenter), !Permission.isGiven { return .needsPermission }
        if let screen = choice.screen, needsLid(plan, from: now, isOnlyScreen: SecondScreen.isThere(screen) == nil) { return .needsLid(screen) }
        return nil
    }
    /// Looked up before the first step: later macOS's own windows are in front, or the screen is gone.
    private func windowToMove(_ goal: Goal) -> FrontWindow? {
        guard goal.picture == .secondScreen, let mover else { return nil }
        return goal.chosen == .picture ? FrontWindow.chosen(of: mover) : FrontWindow(of: mover, inFullScreen: true)
    }
    private func run(_ goal: Goal, _ window: FrontWindow?, log: (String) -> Void) -> Outcome {
        let before = now, plan = steps(to: goal, from: before), screens = SecondScreen.all()
        let usesControlCenter = plan.contains(where: \.needsControlCenter)
        if let refusal = refusal(goal) { return refusal }
        if let mover, window == nil, goal.chosen == .picture, plan.contains(.moveWindow) { return .noWindow(mover.localizedName ?? "") }
        var personPicks = false   // macOS's picker is open; it looks like an open Control Center
        var follows = false       // the sound is on its way to a screen that has just connected
        defer { if usesControlCenter { if !personPicks { ControlCenter.close() }; AirPlayMessages.close(about: choice) } }
        for step in plan {
            log("\(step)")
            if step == .moveWindow {
                guard let window, let screen = choice.screen else { continue }
                guard window.move(to: { SecondScreen.bounds(of: screen) }) else { return .windowNotMoved(screen) }
                continue
            }
            if follows, !step.needsControlCenter {   // what the screen shows comes first: until then it is everything
                _ = wait(Self.followSeconds) { now.place == .screen }
                Thread.sleep(forTimeInterval: Self.settleSeconds); follows = false
            }
            let outcome = step == .chooseContent(.same) && follows ? wholeDesktop(screens) : perform(step, screens)
            guard outcome == .done else {
                for repair in recovery(from: step, to: goal, now: now, before: before) { log("putting back: \(repair)"); _ = perform(repair, screens) }
                return outcome
            }
            if step == .connectScreen { follows = true }
            if step == .chooseContent(.oneApp) { personPicks = true }
        }
        return .done
    }
    /// Opens both pages and says what is offered; presses no device.
    func look(log: (String) -> Void) {
        guard Permission.isGiven else { log("no accessibility permission"); return }
        for page in [Page.sound(device: choice.speaker)] + (choice.screen.map { [.screenMirroring(device: $0)] } ?? []) {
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
    /// "screens": the displays before the first step; a second screen is new among them.
    private func perform(_ step: Step, _ screens: Set<CGDirectDisplayID>) -> Outcome {
        switch step {
        case .chooseSpeaker:
            let outcome = connect(.sound(device: choice.speaker), choice.speaker) { now.speaker != nil }
            // Else the screen, on its way out, would look connected to the next step.
            if outcome == .done { _ = wait(Self.dropSeconds) { now.screen == nil } }
            return outcome
        case .connectScreen:
            guard let screen = choice.screen else { return .notFound(Texts.noScreen) }
            return connect(.screenMirroring(device: screen), screen) { now.screen != nil }
        case .moveSoundToSpeaker: return move(to: { now.speaker }, choice.speaker)
        case .moveSoundToScreen: return move(to: { now.screen }, choice.screen ?? Texts.noScreen)
        case .moveSoundTo(let uid, let name):
            // Nothing to start here: a refusal would not be AirPlay's, and restarting AirPlay no help.
            guard let target = AudioOutputs.all().first(where: { $0.uid == uid }), AudioOutputs.choose(target),
                  wait(Self.connectSeconds, for: { AudioOutputs.currentID() == target.id }) else { return .notConnected(name) }
            return .done
        case .disconnectScreen: return disconnectScreen()
        case .chooseContent(let picture):
            guard let screen = choice.screen else { return .notFound(Texts.noScreen) }
            if picture == .secondScreen, SecondScreen.isThere(screen) == true { return .done }
            guard ControlCenter.choose(picture, on: screen) else { return .noContentChoice(screen) }
            if picture == .same { return wait(Self.extendSeconds) { SecondScreen.isThere(screen) != true } ? .done : .noContentChoice(screen) }
            guard picture == .secondScreen else { return .done }
            return wait(Self.extendSeconds) { SecondScreen.found(after: screens) || SecondScreen.isThere(screen) != false } ? .done : .noContentChoice(screen)
        case .moveWindow: return .done   // see run: it needs the window from before
        }
    }
    /// Just after the screen connected: it shows everything already, unless macOS remembered it as a second screen.
    private func wholeDesktop(_ screens: Set<CGDirectDisplayID>) -> Outcome {
        guard let screen = choice.screen else { return .done }
        func look() -> Arrival { _ = SecondScreen.found(after: screens); return arrival(isSecondScreen: SecondScreen.isThere(screen), isMirrored: SecondScreen.isMirrored()) }
        _ = wait(Self.extendSeconds) { look() != .notYet }
        Thread.sleep(forTimeInterval: Self.settleSeconds)   // it can still change
        return look() == .secondScreen ? perform(.chooseContent(.same), screens) : .done
    }
    private func disconnectScreen() -> Outcome {
        guard let screen = choice.screen else { return .done }
        let page = Page.screenMirroring(device: screen), left = AudioOutputs.all().first { $0.name == screen && $0.uid.hasSuffix(UIDEnding.screen) }
        guard let left else { return .done }
        guard case .found(let control, let element) = ControlCenter.find(on: page) else { return .notStopped(screen) }
        if control.isOn { ControlCenter.press(element) }
        if wait(Self.leaveSeconds, for: { !AudioOutputs.all().contains { $0.id == left.id } }) {
            Thread.sleep(forTimeInterval: Self.settleSeconds)   // macOS may move the sound now
            return .done
        }
        guard ControlCenter.isOff(page) else { return .notStopped(screen) }
        emptyScreen.withLock { $0 = left.id }
        return .done
    }
    private func connect(_ page: Page, _ name: String, _ isConnected: () -> Bool) -> Outcome {
        if isConnected() { return .done }
        switch ControlCenter.find(on: page) {
        case .notOffered: return .notFound(name)
        case .lost: return .lost
        case .found(let control, let element):
            let way = approach(isConnected: isConnected(), switchIsOn: control.isOn)
            if way == .press { ControlCenter.press(element) }
            if now.hasEmptyScreen, case .screenMirroring = page {   // the old output says nothing about the new picture: the switch does
                guard wait(Self.connectSeconds, for: { ControlCenter.isOn(page) }) else { return failure(after: way, device: name) }
                emptyScreen.withLock { $0 = nil }
            }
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
