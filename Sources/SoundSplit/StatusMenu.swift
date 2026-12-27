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
    private var director: Director? { Settings.choice.map(Director.init) }

    override init() {
        super.init()
        item.autosaveName = Self.appName
        let menu = NSMenu(); menu.delegate = self; menu.autoenablesItems = false
        item.menu = menu
        AudioOutputs.onChange(on: reader) { [weak self] in DispatchQueue.main.async { self?.refresh() } }
        refresh()
        if Settings.choice == nil { DispatchQueue.main.async { self.settings.show() } }   // the first start
    }
    private func refresh() {
        showIcon()
        guard let director else { situation = nil; return }
        reader.async { let now = director.now; DispatchQueue.main.async { self.situation = now; self.showIcon() } }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === item.menu else { return }
        menu.removeAllItems()
        if let now = situation {
            add(menu, working ? Texts.working : Texts.state(now), nil)
            if !working, let message = Texts.message(outcome) { add(menu, message, nil) }
            menu.addItem(.separator())
            add(menu, Texts.soundOnSpeaker(now), working ? nil : #selector(soundOnSpeaker), on: now.place == .speaker)
            add(menu, Texts.soundOnScreen(now), working ? nil : #selector(soundOnScreen), on: now.place == .screen)
        } else {
            add(menu, Texts.chooseBoth, nil)
        }
        menu.addItem(.separator())
        add(menu, Texts.settings, #selector(openSettings))
        add(menu, Texts.quit, #selector(quit))
    }
    private func add(_ menu: NSMenu, _ title: String, _ action: Selector?, on: Bool = false) {
        let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
        entry.target = self; entry.isEnabled = action != nil; entry.state = on ? .on : .off
        menu.addItem(entry)
    }
    private func showIcon() {
        let symbol = working ? Self.workingIcon : Self.icons[situation?.place ?? .elsewhere]!
        item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: Self.appName)
        item.button?.setAccessibilityTitle(Self.appName)
    }
    private func start(_ goal: Goal) {
        guard !working, !settings.isRestarting, let director else { return }
        working = true; settings.connecting(true); showIcon()
        worker.async {
            let result = director.run(goal)
            DispatchQueue.main.async {
                self.working = false; self.settings.connecting(false); self.outcome = result; self.refresh()
                switch reaction(to: result) {
                case .nothing: break
                case .askForPermission: self.settings.askPermission()
                case .showMessage: self.item.button?.performClick(nil)
                }
            }
        }
    }
    @objc private func soundOnSpeaker() { start(.soundOnSpeaker) }
    @objc private func soundOnScreen() { start(.soundOnScreen) }
    @objc private func openSettings() { settings.show() }
    @objc private func quit() { NSApp.terminate(nil) }
}
