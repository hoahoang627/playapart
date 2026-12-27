// The menu bar icon and its menu.
import AppKit
import ServiceManagement
import SoundSplitCore
import SystemConfiguration

final class StatusMenu: NSObject, NSMenuDelegate {
    private static let icons: [Place: String] = [.speaker: "hifispeaker.fill", .screen: "tv", .elsewhere: "hifispeaker"]
    private static let workingIcon = "hourglass", appName = "SoundSplit"
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let worker = DispatchQueue(label: "soundsplit.steps")
    private let reader = DispatchQueue(label: "soundsplit.outputs")   // CoreAudio can answer slowly while AirPlay connects
    private var situation: Situation?                                 // as last read; main thread only
    private let nearby = NearbyDevices()
    private var working = false
    private var outcome = Outcome.done
    private var director: Director? { Settings.choice.map(Director.init) }

    override init() {
        super.init()
        item.autosaveName = Self.appName
        let menu = NSMenu(); menu.delegate = self; menu.autoenablesItems = false
        item.menu = menu
        nearby.start()
        AudioOutputs.onChange(on: reader) { [weak self] in DispatchQueue.main.async { self?.refresh() } }
        refresh()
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
            if !working, outcome == .stuck { add(menu, Texts.copyReset, #selector(copyReset)) }
            menu.addItem(.separator())
            add(menu, Texts.soundOnSpeaker(now), working ? nil : #selector(soundOnSpeaker), on: now.place == .speaker)
            add(menu, Texts.soundOnScreen(now), working ? nil : #selector(soundOnScreen), on: now.place == .screen)
        } else {
            add(menu, Texts.chooseBoth, nil)
        }
        menu.addItem(.separator())
        addDevices(menu, Texts.speakerMenu, chosen: Settings.speaker, #selector(chooseSpeaker))
        addDevices(menu, Texts.screenMenu, chosen: Settings.screen, #selector(chooseScreen))
        menu.addItem(.separator())
        add(menu, Texts.openAtLogin, #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        add(menu, Texts.quit, #selector(quit))
    }
    @discardableResult
    private func add(_ menu: NSMenu, _ title: String, _ action: Selector?, on: Bool = false) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
        entry.target = self; entry.isEnabled = action != nil; entry.state = on ? .on : .off
        menu.addItem(entry)
        return entry
    }
    private func addDevices(_ menu: NSMenu, _ title: String, chosen: String?, _ action: Selector) {
        let entry = add(menu, title, nil), list = NSMenu()
        list.autoenablesItems = false
        let names = offered(nearby: nearby.names, chosen: chosen, thisMac: SCDynamicStoreCopyComputerName(nil, nil) as String?)
        if names.isEmpty { add(list, Texts.searching, nil) }
        for name in names { add(list, name, working ? nil : action, on: name == chosen).representedObject = name }
        entry.isEnabled = true; entry.submenu = list
    }
    private func showIcon() {
        let symbol = working ? Self.workingIcon : Self.icons[situation?.place ?? .elsewhere]!
        item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: Self.appName)
        item.button?.setAccessibilityTitle(Self.appName)
    }
    private func start(_ goal: Goal) {
        guard !working, let director else { return }
        working = true; showIcon()
        worker.async {
            let result = director.run(goal)
            DispatchQueue.main.async {
                self.working = false; self.outcome = result; self.refresh()
                if result != .done { self.item.button?.performClick(nil) }   // shows the message
            }
        }
    }
    @objc private func soundOnSpeaker() { start(.soundOnSpeaker) }
    @objc private func soundOnScreen() { start(.soundOnScreen) }
    @objc private func chooseSpeaker(_ entry: NSMenuItem) { Settings.speaker = entry.representedObject as? String; outcome = .done; refresh() }
    @objc private func chooseScreen(_ entry: NSMenuItem) { Settings.screen = entry.representedObject as? String; outcome = .done; refresh() }
    @objc private func copyReset() { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(Texts.resetCommand, forType: .string) }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func toggleLogin() {
        let login = SMAppService.mainApp
        do { if login.status == .enabled { try login.unregister() } else { try login.register() } } catch { NSLog("login item: \(error)") }
    }
}
