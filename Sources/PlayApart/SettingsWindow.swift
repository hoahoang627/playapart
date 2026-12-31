// The Settings window: the two devices, opening with the Mac, and restarting AirPlay. Every change is saved at once.
import AppKit
import PlayApartCore
import SwiftUI
import SystemConfiguration

final class SettingsModel: ObservableObject {
    @Published private(set) var speaker = Settings.speaker
    @Published private(set) var screen = Settings.screen
    @Published private(set) var opensAtLogin = LoginItem.isOn
    @Published private(set) var permitted = Permission.isGiven
    @Published private(set) var permissionProgress = PermissionProgress()
    @Published private(set) var keepsConnected = Settings.keepsConnected
    @Published private(set) var helperAllowed = AdminHelper.isAllowed
    @Published private(set) var helperAsked = false
    @Published private(set) var loginRefused = false
    @Published private(set) var restarting = false
    @Published var connecting = false               // the menu's steps are running
    @Published private(set) var restartNote: String?
    @Published private(set) var output: Output?     // where the sound goes now
    @Published private(set) var delayOffer = DelayOffer.nothing
    @Published private(set) var delay = 0.0
    @Published private(set) var delayPause: DelayPause?
    @Published var room = Double.infinity          // how high the window's content may be on this screen
    @Published var delayTrouble: String?
    var delayGetsNothing = false, hasPicture = false   // what the menu knows; looked at with the output
    @Published private var nearby: Set<String> = []
    private static let permissionPause = 1.0        // s between looks at the permission while the window is open
    private let devices = NearbyDevices()
    private var permissionTimer: Timer?
    private let changed: () -> Void
    private let thisMac = SCDynamicStoreCopyComputerName(nil, nil) as String?   // Host.current() can wait on name lookups

    init(changed: @escaping () -> Void) { self.changed = changed }

    private func lookAtOutput() {
        let now = AudioOutputs.all().first { $0.id == AudioOutputs.currentID() }, offer = PlayApartCore.delayOffer(now, channels: now.map { AudioOutputs.channels($0.id) } ?? 0), saved = Settings.delay(for: now)
        if now != output { output = now }; if offer != delayOffer { delayOffer = offer }; if saved != delay { delay = saved }
        let pause = PlayApartCore.delayPause(saved: saved, offer: offer, hasPicture: hasPicture, recording: AudioProcesses.recording(), nothingArrives: delayGetsNothing); if pause != delayPause { delayPause = pause }
    }
    var delayWords: String {
        if let delayTrouble { return delayTrouble }
        guard let delayPause else { return Texts.delayExplained(delayOffer, isPossible: SoundDelayer.isPossible) }
        var name: String?
        if case .call(let id) = delayPause { name = NSRunningApplication.runningApplications(withBundleIdentifier: id).first?.localizedName }
        return Texts.delayPaused(delayPause, name: name)
    }
    var canDelay: Bool { if case .offered = delayOffer { return SoundDelayer.isPossible } else { return false } }
    func setDelay(_ place: Double) {
        let seconds = DelayLimit.nearest(place)
        guard let output, seconds != delay else { return }
        delay = seconds; delayTrouble = nil; Settings.setDelay(seconds, for: output); changed()
    }
    func opened() {
        lookAtOutput()
        opensAtLogin = LoginItem.isOn; loginRefused = false; restartNote = nil
        devices.start { [weak self] in self?.nearby = $0 }
        permitted = Permission.isGiven; helperAllowed = AdminHelper.isAllowed
        permissionTimer?.invalidate()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: Self.permissionPause, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.lookAtOutput()
            let helper = AdminHelper.isAllowed; if helper != self.helperAllowed { self.helperAllowed = helper }
            let now = Permission.isGiven
            if now != self.permitted { self.permitted = now; if now { self.changed() } }
        }
    }
    func closed() { permissionTimer?.invalidate(); permissionTimer = nil }
    func askPermission(pressed: Bool) { permissionProgress.next(route: Permission.route, pressed: pressed).forEach(Permission.perform) }
    func keepConnected(_ on: Bool) { keepsConnected = on; Settings.keepsConnected = on; changed() }
    func askHelper() { helperAsked = true; AdminHelper.ask(); helperAllowed = AdminHelper.isAllowed }
    func names(with chosen: String?) -> [String] { offered(nearby: nearby, chosen: chosen, thisMac: thisMac) }
    func choose(speaker name: String?) { speaker = name; Settings.speaker = name; changed() }
    func choose(screen name: String?) { screen = name; Settings.screen = name; changed() }
    func openAtLogin(_ on: Bool) { opensAtLogin = LoginItem.set(on); loginRefused = on && !opensAtLogin }
    func restartAirPlay() {
        restarting = true; restartNote = nil
        AirPlayReset.run { [weak self] in self?.restarting = false; self?.restartNote = Texts.note($0) }
    }
}

/// As high as its content, but never higher than "most": the content scrolls then.
struct AtMost: Layout {
    let most: Double
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let whole = subviews.first?.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil)) ?? .zero
        return CGSize(width: whole.width, height: min(whole.height, most))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

struct SettingsView: View {
    private static let width = 480.0, secondsWidth = 52.0
    @ObservedObject var model: SettingsModel

    var body: some View { AtMost(most: model.room) { form } }
    private var form: some View {
        Form {
            Section {
                devicePicker(Texts.speakerLabel, model.speaker, model.choose(speaker:))
                devicePicker(Texts.screenLabel, model.screen, none: Texts.noScreen, model.choose(screen:))
            } footer: {
                explanation(Texts.advice(speaker: model.speaker, screen: model.screen))
            }
            Section {
                LabeledContent(Texts.permissionLabel) {
                    if model.permitted { Label(Texts.permissionGiven, systemImage: "checkmark.circle.fill").foregroundStyle(.green) }
                    else { Button(Texts.permissionButton) { model.askPermission(pressed: true) } }
                }
            } footer: {
                explanation(Texts.permission(given: model.permitted, asked: model.permissionProgress.asked, route: Permission.route))
            }
            Section {
                LabeledContent(Texts.delayLabel) {
                    Slider(value: Binding(get: { model.delay }, set: model.setDelay), in: 0...DelayLimit.mostSeconds).labelsHidden().accessibilityLabel(Texts.delayLabel)
                    Text(Texts.delay(model.delay)).monospacedDigit().frame(width: Self.secondsWidth, alignment: .trailing)
                }.disabled(!model.canDelay)
            } footer: {
                explanation(model.delayWords)
            }
            Section {
                Toggle(Texts.keepLabel, isOn: Binding(get: { model.keepsConnected }, set: model.keepConnected))
            } footer: {
                explanation(Texts.keepExplained)
            }
            Section {
                Toggle(Texts.openAtLogin, isOn: Binding(get: { model.opensAtLogin }, set: model.openAtLogin))
            } footer: {
                if model.loginRefused { explanation(Texts.loginRefused) }
            }
            Section {
                LabeledContent(Texts.restartLabel) { Button(Texts.restartButton, action: model.restartAirPlay).disabled(model.restarting || model.connecting) }
            } footer: {
                explanation(model.restartNote ?? Texts.restartExplained)
            }
            if AdminHelper.isPossible {
                Section {
                    LabeledContent(Texts.helperLabel) {
                        if model.helperAllowed { Label(Texts.permissionGiven, systemImage: "checkmark.circle.fill").foregroundStyle(.green) }
                        else { Button(Texts.permissionButton, action: model.askHelper) }
                    }
                } footer: {
                    explanation(Texts.helper(allowed: model.helperAllowed, asked: model.helperAsked))
                }
            }
        }
        .formStyle(.grouped).frame(width: Self.width)
    }
    private func explanation(_ text: String) -> some View {
        Text(text).foregroundStyle(.secondary).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
    }
    /// "none": the words for choosing no device, where that is possible.
    private func devicePicker(_ label: String, _ chosen: String?, none: String? = nil, _ choose: @escaping (String?) -> Void) -> some View {
        Picker(label, selection: Binding(get: { chosen }, set: choose)) {
            if chosen == nil { Text(Texts.chooseDevice).tag(String?.none) }
            if let none { Text(none).tag(String?.some(Choice.noScreen)) }
            ForEach(model.names(with: chosen), id: \.self) { Text($0).tag(String?.some($0)) }
        }
    }
}

final class SettingsWindow: NSObject, NSWindowDelegate {
    private let model: SettingsModel
    private lazy var window: NSWindow = {
        let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(model: model)))
        window.title = Texts.settingsTitle
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        return window
    }()

    init(changed: @escaping () -> Void) { model = SettingsModel(changed: changed) }
    var isRestarting: Bool { model.restarting }
    func connecting(_ now: Bool) { model.connecting = now }
    func delayFailed(_ why: String?) { model.delayTrouble = why }
    func delayGetsNothing(_ now: Bool) { model.delayGetsNothing = now }
    func pictureIs(_ there: Bool) { model.hasPicture = there }
    func windowWillClose(_ notification: Notification) { model.closed() }
    func askPermission() { show(); model.askPermission(pressed: false) }
    func show() {
        if let screen = window.screen ?? NSScreen.main { model.room = window.contentRect(forFrameRect: screen.visibleFrame).height }
        model.opened()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
    #if DEBUG
    /// "room": as on a screen of that height.
    func draw(to file: URL, after seconds: Double, room: Double? = nil) -> Bool {
        if let room { model.room = room }
        model.opened()
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))   // the devices answer meanwhile
        guard let view = window.contentView else { return false }
        view.layoutSubtreeIfNeeded()
        let sharp = 2, size = view.bounds.size   // pixels a point, as on a Retina screen
        guard let picture = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * sharp, pixelsHigh: Int(size.height) * sharp,
                                             bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                             colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return false }
        picture.size = size
        view.cacheDisplay(in: view.bounds, to: picture)
        return (try? picture.representation(using: .png, properties: [:])?.write(to: file)) != nil
    }
    #endif
}
