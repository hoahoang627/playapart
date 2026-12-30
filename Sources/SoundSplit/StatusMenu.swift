// The menu bar icon and its menu.
import AppKit
import SoundSplitCore

final class StatusMenu: NSObject, NSMenuDelegate {
    private static let icons: [Place: String] = [.speaker: "hifispeaker.fill", .screen: "tv", .elsewhere: "hifispeaker"]
    private static let workingIcon = "hourglass", appName = "SoundSplit"
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let worker = DispatchQueue(label: "soundsplit.steps")
    private let reader = DispatchQueue(label: "soundsplit.outputs")   // CoreAudio can answer slowly while AirPlay connects
    private var situation: Situation?                                 // as last read; main thread only
    private lazy var settings = SettingsWindow { [weak self] in self?.outcome = .done; self?.refresh() }
    private var working = false
    private var outcome = Outcome.done
    private var keeper = Keeper(), lid = LidWatch(), checks: Timer?, asking = false
    private var choices = 0   // the person's; a newer one ends a repair that is still waiting
    private static let checkSeconds = 120.0      // between two looks at a speaker nothing plays to
    private static let switchOffSeconds = 10.0   // for a TV that is being switched off to say so
    private static let lidSeconds = 1.5          // for macOS to arrange its windows after the lid was closed
    private var director: Director? { Settings.choice.map { Director(choice: $0) } }
    /// The app the person works in: a click on the menu bar icon doesn't change it.
    private static var front: NSRunningApplication? { NSWorkspace.shared.frontmostApplication.flatMap { $0.activationPolicy == .regular ? $0 : nil } }


    override init() {
        super.init()
        item.autosaveName = Self.appName
        let menu = NSMenu(); menu.delegate = self; menu.autoenablesItems = false
        item.menu = menu
        checks = Timer.scheduledTimer(withTimeInterval: Self.checkSeconds, repeats: true) { [weak self] _ in self?.checkSpeaker() }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in self?.keeper.forget() }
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
            DispatchQueue.main.async { self.situation = now; self.showIcon(); self.keep(now, personAtControls) }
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
        worker.asyncAfter(deadline: .now() + Self.lidSeconds) { SecondScreen.bringForward(app, on: screen) }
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
                menu.addItem(.sectionHeader(title: Texts.showOn(screen)))
                let there = SecondScreen.filledBy(on: screen).flatMap { NSRunningApplication(processIdentifier: $0)?.localizedName }
                pictureLines(now, shows: shows, front: Self.front?.localizedName, there: there, habit: Settings.habit).forEach { add(menu, $0) }
            }
            menu.addItem(.sectionHeader(title: Texts.playOn))
            soundLines(now, shows: shows).forEach { add(menu, $0) }
        } else {
            add(menu, Texts.chooseBoth, nil)
        }
        menu.addItem(.separator())
        add(menu, Texts.settings, #selector(openSettings))
        add(menu, Texts.quit, #selector(quit))
    }
    private func add(_ menu: NSMenu, _ line: Line) {
        let entry = add(menu, line.title, working ? nil : #selector(go(_:)))
        entry.representedObject = line.goal; entry.state = line.isOn ? .on : .off
    }
    @discardableResult private func add(_ menu: NSMenu, _ title: String, _ action: Selector?) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
        entry.target = self; entry.isEnabled = action != nil
        menu.addItem(entry)
        return entry
    }
    private func showIcon() {
        let symbol = working ? Self.workingIcon : Self.icons[situation?.place ?? .elsewhere]!
        item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: Self.appName)
        item.button?.setAccessibilityTitle(Self.appName)
    }
    /// "asked": the person's own click. Else a repair: it never restarts AirPlay and opens no window by itself.
    private func start(_ goal: Goal, asked: Bool) {
        guard !working, !settings.isRestarting, var director else { return }
        let filling = director.choice.screen.flatMap(SecondScreen.filledBy)   // when the screen is connected anew, that goes back there
        director.mover = goal.chosen == .picture ? Self.front : filling.flatMap { NSRunningApplication(processIdentifier: $0) }
        if asked { choices += 1 }
        let shown = keeper.shows
        keeper.starting(goal, from: situation ?? director.now)
        working = true; settings.connecting(true); showIcon()
        worker.async {
            let before = director.now, result = asked ? director.runRepairing(goal) : director.run(goal), after = director.now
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
    @objc private func go(_ entry: NSMenuItem) { if let goal = entry.representedObject as? Goal, !goal.changesNothing { start(goal, asked: true) } }
    @objc private func openSettings() { settings.show() }
    @objc private func quit() { NSApp.terminate(nil) }
}
