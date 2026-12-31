// The menu bar icon and its menu.
import AppKit
import PlayApartCore
import os

final class StatusMenu: NSObject, NSMenuDelegate {
    private static let icons: [Place: String] = [.speaker: "hifispeaker.fill", .screen: "tv", .elsewhere: "hifispeaker"]
    private static let workingIcon = "hourglass", appName = "PlayApart"
    private static let placeName = "SoundSplit"   // macOS keeps the icon's place under the app's first name
    private static let iconSize = 16.0   // points, as in macOS's own menus
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let worker = DispatchQueue(label: "playapart.steps")
    private let reader = DispatchQueue(label: "playapart.outputs")   // CoreAudio can answer slowly while AirPlay connects
    private var situation: Situation?                                 // as last read; main thread only
    private lazy var settings = SettingsWindow { [weak self] in self?.outcome = .done; self?.refresh() }
    private var working = false
    private var outcome = Outcome.done
    private var keeper = Keeper(), lid = LidWatch(), checks: Timer?, asking = false
    private var choices = 0   // the person's; a newer one ends a repair that is still waiting
    private lazy var delayer = SoundDelayer { [weak self] in self?.heard($0) }
    private var delay = 0.0, delayFailedAt: (uid: String, seconds: Double)?, delayLooks: Timer?, delayRestsUntil = Date.distantPast, delayGetsNothing = false   // the delay that is on; the one that didn't work, until the person moves the slider
    private static let wakeSeconds = 10.0        // Bluetooth and AirPlay come back first
    private static let sleepSeconds = 30.0       // a sleep that is called off tells nobody
    private static let delayLookSeconds = 1.0    // for a call that begins, and a slider that moves
    private static let checkSeconds = 120.0      // between two looks at a speaker nothing plays to
    private static let switchOffSeconds = 10.0   // for a TV that is being switched off to say so
    private static let log = Logger(subsystem: "com.hoahoang.soundsplit", category: "menu")   // no names in it
    private var director: Director? { Settings.choice.map { Director(choice: $0) } }

    override init() {
        super.init()
        item.autosaveName = Self.placeName
        let menu = NSMenu(); menu.delegate = self; menu.autoenablesItems = false
        item.menu = menu
        checks = Timer.scheduledTimer(withTimeInterval: Self.checkSeconds, repeats: true) { [weak self] _ in self?.checkSpeaker() }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in self?.keeper.forget(); self?.delayRestsUntil = Date().addingTimeInterval(Self.sleepSeconds); self?.setDelay(0, nil); self?.delayer.stopNow() }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in self?.delayRestsUntil = Date().addingTimeInterval(Self.wakeSeconds) }
        delayLooks = Timer.scheduledTimer(withTimeInterval: Self.delayLookSeconds, repeats: true) { [weak self] _ in self?.lookAtDelay() }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in self?.screensChanged() }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in self?.screensChanged() }
        lookAtScreens()
        AudioOutputs.onChange(on: reader) { [weak self] in DispatchQueue.main.async { self?.refresh() } }
        refresh()
        if Settings.choice == nil { DispatchQueue.main.async { self.settings.show() } }   // the first start
    }
    private func refresh() {
        showIcon()
        guard let director else { situation = nil; return }
        reader.async {
            let now = director.now, personAtControls = now.screen == nil && Permission.isGiven && ControlCenter.isOpen
            DispatchQueue.main.async { self.situation = now; self.settings.pictureIs(now.screen != nil); self.showIcon(); self.keep(now, personAtControls) }
        }
    }

    /// The rules are in SoundDelay. Costs nothing without a picture on the TV.
    private func lookAtDelay() {
        guard SoundDelayer.isPossible, Date() >= delayRestsUntil, let now = situation else { return }
        let output = now.current, saved = Settings.delay(for: output), stepsRun = working
        if let failed = delayFailedAt, now.screen == nil || failed != (output?.uid ?? "", saved) { delayFailedAt = nil; settings.delayFailed(nil) }
        guard delayFailedAt == nil, delay > 0 || saved > 0 && now.screen != nil else { return }
        reader.async {
            let wanted = delayNow(saved: saved, offer: delayOffer(output, channels: output.map { AudioOutputs.channels($0.id) } ?? 0), hasPicture: now.screen != nil, stepsRun: stepsRun, recording: AudioProcesses.recording())
            DispatchQueue.main.async { if stepsRun == self.working, Date() >= self.delayRestsUntil, self.situation?.current == output { self.setDelay(wanted, output) } }
        }
    }
    private func setDelay(_ seconds: Double, _ output: Output?) { delay = seconds; delayer.apply(seconds, to: output) }
    /// In the menu and under the slider: no window jumps up in front of a film.
    private func heard(_ news: SoundDelayer.News) {
        switch news {
        case .nothingArrives(let now): delayGetsNothing = now; settings.delayGetsNothing(now)
        case .failed:
            delayFailedAt = situation?.current.map { ($0.uid, Settings.delay(for: $0)) }; delay = 0
            settings.delayFailed(Texts.delayNotStarted)
        }
    }

    private func screensChanged() {
        lookAtScreens()
        DispatchQueue.main.asyncAfter(deadline: .now() + LidWatch.lookAgainSeconds) { [weak self] in self?.lookAtScreens() }
    }
    private func lookAtScreens() {
        guard let screen = Settings.choice?.screen, !SecondScreen.all().isEmpty else { return }
        let isThere = SecondScreen.isThere(screen)
        keeper.displays(isSecondScreen: isThere)
        guard let app = lid.see(isSecondScreen: isThere, filledBy: SecondScreen.filledBy(on: screen), at: Date()), Permission.isGiven else { return }
        worker.async {
            let seconds = SecondScreen.keepInFront(app, on: screen)
            Self.log.notice("lid closed: the app is back after \(seconds ?? -1, format: .fixed(precision: 1), privacy: .public) s")
        }
    }

    // Keeping it connected. The rules are in Keeper; a dark picture is never made without asking.
    private var mayRepair: Bool { Settings.keepsConnected && !working && !asking && !settings.isRestarting }
    private func keep(_ now: Situation, _ personAtControls: Bool) {
        guard Settings.keepsConnected else { return keeper.forget() }
        guard mayRepair else { return }
        switch keeper.see(now, personAtControls: personAtControls, at: Date()) {
        case .nothing: break
        case .moveSoundBack(let goal): start(goal, asked: false)
        case .reconnectScreen(let goal):
            let choicesBefore = choices
            worker.asyncAfter(deadline: .now() + Self.switchOffSeconds) { [weak self] in
                guard now.choice.screen.flatMap(ScreenPower.isOn) == true else { return }   // off, or nobody knows: the person's click
                DispatchQueue.main.async { if let self, self.mayRepair, self.choices == choicesBefore, Settings.choice == now.choice, self.situation?.screen == nil { self.start(goal, asked: false) } }
            }
        }
    }
    private func checkSpeaker() {
        guard mayRepair, let director, let goal = keeper.wanted else { return }
        let keeper = keeper
        reader.async {
            let now = director.now
            guard let speaker = now.speaker, keeper.shouldCheckSpeaker(now, isPlaying: AudioOutputs.isPlaying(speaker)), AudioOutputs.start(speaker) == .refused else { return }
            DispatchQueue.main.async { if self.mayRepair { self.offerRepair(goal, now) } }
        }
    }
    /// "goal": what it should be like afterwards.
    private func offerRepair(_ goal: Goal, _ now: Situation) {
        guard mayRepair else { return }
        asking = true
        let question = NSAlert()
        question.messageText = Texts.deadSpeaker(now.choice.speaker); question.informativeText = Texts.repairExplained(hasPicture: goal.picture != .nothing)
        question.addButton(withTitle: Texts.repair); question.addButton(withTitle: Texts.notNow)
        NSApp.activate(ignoringOtherApps: true)
        let isWanted = question.runModal() == .alertFirstButtonReturn
        asking = false
        if isWanted { start(goal, asked: true) } else { keeper.decline(now); refresh() }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === item.menu else { return }
        menu.removeAllItems()
        if let now = situation {
            if let note = working ? Texts.working : Texts.message(outcome) { add(menu, note, nil); menu.addItem(.separator()) }
            lookAtScreens()
            let shows = keeper.shows
            if let screen = now.choice.screen {
                if now.screen != nil, SecondScreen.isThere(screen) == nil { add(menu, Texts.onlyScreen(screen), nil); menu.addItem(.separator()) }
                menu.addItem(.sectionHeader(title: Texts.showOn(screen)))
                for line in pictureLines(now, shows: shows, there: OpenApps.mostlyFilling(screen), habit: Settings.habit) {
                    let entry = add(menu, line)
                    guard line.goal.picture == .secondScreen, !working else { continue }
                    entry.action = nil   // only an app in the list is a choice
                    entry.submenu = appList(appLines(now, shows: shows, apps: OpenApps.all(), there: OpenApps.filling(screen), habit: Settings.habit))
                }
            }
            menu.addItem(.sectionHeader(title: Texts.playOn))
            soundLines(now, shows: shows, delay: delayGetsNothing ? 0 : delay).forEach { add(menu, $0) }
            if delayGetsNothing { add(menu, Texts.delayGetsNothing, nil) }
            if delayFailedAt != nil { add(menu, Texts.delayNotStarted, nil) }
        } else {
            add(menu, Texts.chooseBoth, nil)
        }
        menu.addItem(.separator())
        add(menu, Texts.settings, #selector(openSettings))
        add(menu, Texts.quit, #selector(quit))
    }
    @discardableResult private func add(_ menu: NSMenu, _ line: Line) -> NSMenuItem {
        let entry = add(menu, line.title, working ? nil : #selector(go(_:)))
        entry.representedObject = line; entry.state = line.isOn ? .on : .off
        return entry
    }
    private func appList(_ lines: [Line]) -> NSMenu {
        let list = NSMenu(); list.autoenablesItems = false
        for line in lines {
            let icon = line.app.flatMap(NSRunningApplication.init)?.icon
            icon?.size = NSSize(width: Self.iconSize, height: Self.iconSize)
            add(list, line).image = icon
        }
        if lines.isEmpty { add(list, Texts.noApps, nil) }
        return list
    }
    @discardableResult private func add(_ menu: NSMenu, _ title: String, _ action: Selector?) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
        entry.target = self; entry.isEnabled = action != nil
        menu.addItem(entry)
        return entry
    }
    private static func write(_ step: String) { log.notice("step: \(kind(step), privacy: .public)") }
    private func showIcon() {
        let symbol = working ? Self.workingIcon : Self.icons[situation?.place ?? .elsewhere]!
        item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: Self.appName)
        item.button?.setAccessibilityTitle(Self.appName)
    }
    /// "asked": the person's own click. Else a repair: it never restarts AirPlay and opens no window by itself.
    private func start(_ goal: Goal, asked: Bool, app: pid_t? = nil) {
        guard !working, !settings.isRestarting, var director else { return }
        let filling = director.choice.screen.flatMap(SecondScreen.filledBy)   // when the screen is connected anew, that goes back there
        director.mover = (goal.chosen == .picture ? app : filling).flatMap(NSRunningApplication.init)
        if asked { choices += 1 }
        let shown = keeper.shows
        keeper.starting(goal, from: situation ?? director.now)
        working = true; settings.connecting(true); showIcon(); setDelay(0, nil)   // the outputs change meanwhile
        worker.async {
            let before = director.now
            Self.log.notice("start: \(kind(goal.picture), privacy: .public), chosen \(kind(goal.chosen), privacy: .public), asked \(asked), only screen \(before.choice.screen.map { SecondScreen.isThere($0) == nil } ?? false)")
            let result = asked ? director.runRepairing(goal, log: Self.write) : director.run(goal, log: Self.write), after = director.now
            Self.log.notice("end: \(kind(result), privacy: .public)")
            DispatchQueue.main.async {
                self.working = false; self.settings.connecting(false); self.outcome = result
                if asked, result == .done, let habit = habit(after: goal) { Settings.habit = habit }
                if result == .done { self.keeper.reached(goal, connectedScreen: after.screen != nil && after.screen?.id != before.screen?.id) } else { self.keeper.failed(result, shown: shown) }
                self.lookAtScreens()
                guard asked else { if result == .stuck { self.offerRepair(goal, after) }; return self.refresh() }
                self.refresh()
                switch reaction(to: result) {
                case .nothing: break
                case .askForPermission: self.settings.askPermission()
                case .showMessage: self.item.button?.performClick(nil)
                }
            }
        }
    }
    @objc private func go(_ entry: NSMenuItem) {
        guard let line = entry.representedObject as? Line, !line.goal.changesNothing else { return }
        if let app = line.app, NSRunningApplication(processIdentifier: app) == nil {   // it quit while the menu was open
            outcome = .noWindow(line.title); DispatchQueue.main.async { self.item.button?.performClick(nil) }
            return
        }
        start(line.goal, asked: true, app: line.app)
    }
    @objc private func openSettings() { settings.show() }
    @objc private func quit() { delayer.stopNow(); NSApp.terminate(nil) }
}
