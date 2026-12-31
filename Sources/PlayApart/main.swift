// No argument: the menu bar icon. For tests from Terminal: see usage; --look opens Control Center's pages but presses no device.
import AppKit
import PlayApartCore

enum Option { static let status = "--status", look = "--look", devices = "--devices", apps = "--apps", permission = "--permission", go = "--go", choose = "--choose", login = "--login", helper = "--helper", restart = "--restart-airplay", power = "--tv-power", delay = "--delay", drawSettings = "--draw-settings", prefix = "--" }
enum Switch { static let on = "on", off = "off" }
enum ExitCode { static let done: Int32 = 0, failed: Int32 = 1, usage: Int32 = 2 }
func show(_ now: Situation) {
    let shows = shown(.same, isSecondScreen: now.choice.screen.map(SecondScreen.isThere) ?? false)   // one app: only the menu bar's copy knows
    if let screen = now.choice.screen {
        print(Texts.showOn(screen)); show(pictureLines(now, shows: shows, there: OpenApps.mostlyFilling(screen), habit: Settings.habit))
    }
    print(Texts.playOn); show(soundLines(now, shows: shows))
}
func show(_ lines: [Line]) { lines.forEach { print(($0.isOn ? "✓ " : "  ") + $0.title) } }
let usage = "PlayApart [\(Option.status) | \(Option.look) | \(Option.devices) | \(Option.apps) | \(Option.permission) | \(Option.go) \(Target.tv) \(Target.pictures.keys.sorted().joined(separator: "|")) [<app>] | \(Option.go) \(Target.sound) <output> | \(Option.choose) <sound device> <picture device or \(Target.none)> | \(Option.login) \(Switch.on) | \(Option.login) \(Switch.off) | \(Option.helper) [\(Switch.on) | \(Switch.off)] | \(Option.restart) | \(Option.power) | \(Option.delay) [<seconds>]]"
let searchSeconds = 3.0   // devices at home answered within 1 s
let arguments = Array(CommandLine.arguments.dropFirst()), values = Array(arguments.dropFirst())

func chosen() -> Director {
    guard let choice = Settings.choice else { fputs(Texts.chooseBoth + "\n", stderr); exit(ExitCode.failed) }
    return Director(choice: choice)
}

switch arguments.first {
case Option.status:
    show(chosen().now); exit(ExitCode.done)
case Option.devices:
    let nearby = NearbyDevices(); var names: Set<String> = []
    nearby.start { names = $0 }; RunLoop.main.run(until: Date().addingTimeInterval(searchSeconds))
    offered(nearby: names, chosen: nil, thisMac: nil).forEach { print($0) }; exit(ExitCode.done)
case Option.apps: OpenApps.all().map(\.name).sorted().forEach { print($0) }; exit(ExitCode.done)   // not in --status, which people paste into reports
case Option.permission: print(Permission.isGiven ? Texts.permissionGiven : Texts.permissionMissing); exit(Permission.isGiven ? ExitCode.done : ExitCode.failed)
case Option.look: chosen().look { print($0) }; exit(ExitCode.done)
case Option.go where values.count == 2 || values.count == 3:   // the third: the app that goes to a second screen
    _ = NSApplication.shared   // without it macOS doesn't say how the screens are arranged
    var director = chosen()
    if values.count == 3, Target.pictures[values[1]] == .secondScreen {
        director.mover = NSWorkspace.shared.runningApplications.first { $0.localizedName == values[2] && $0.activationPolicy == .regular }
        guard director.mover != nil else { print(Texts.message(.noWindow(values[2]))!); exit(ExitCode.failed) }
    }
    let now = director.now, shows = shown(.same, isSecondScreen: now.choice.screen.map(SecondScreen.isThere) ?? false)
    guard let goal = goal(Array(values.prefix(2)), now, shows: shows, habit: Settings.habit) else { fputs(usage + "\n", stderr); exit(ExitCode.usage) }
    let outcome = director.runRepairing(goal) { print($0) }
    print(Texts.message(outcome) ?? "done"); show(director.now); exit(outcome == .done ? ExitCode.done : ExitCode.failed)
case Option.choose where values.count == 2:
    Settings.speaker = values[0]; Settings.screen = values[1] == Target.none ? Choice.noScreen : values[1]; show(chosen().now); exit(ExitCode.done)
case Option.login where values == [Switch.on] || values == [Switch.off]:
    let wanted = values == [Switch.on], isOn = LoginItem.set(wanted)
    print("\(Texts.openAtLogin): \(isOn ? Switch.on : Switch.off)"); exit(isOn == wanted ? ExitCode.done : ExitCode.failed)
case Option.helper where values.isEmpty || values == [Switch.on] || values == [Switch.off]:
    if values == [Switch.on] { AdminHelper.ask() } else if values == [Switch.off] { AdminHelper.remove() }
    print("\(Texts.helperLabel): \(AdminHelper.isAllowed ? Texts.permissionGiven : Texts.permissionMissing)"); exit(AdminHelper.isAllowed ? ExitCode.done : ExitCode.failed)
case Option.restart: let result = AirPlayReset.restart(); print(Texts.note(result)); exit(result == .restarted ? ExitCode.done : ExitCode.failed)
case Option.power:
    let isOn = chosen().choice.screen.flatMap(ScreenPower.isOn); print(isOn.map { $0 ? Switch.on : Switch.off } ?? "unknown"); exit(isOn == nil ? ExitCode.failed : ExitCode.done)
case Option.delay where values.count <= 1:   // for the output that plays now; the menu bar's copy does it
    let now = AudioOutputs.all().first { $0.id == AudioOutputs.currentID() }, offer = delayOffer(now, channels: now.map { AudioOutputs.channels($0.id) } ?? 0)
    if let word = values.first { guard let seconds = Double(word), let now, case .offered = offer else { print(Texts.delayExplained(offer, isPossible: SoundDelayer.isPossible)); exit(ExitCode.failed) }; Settings.setDelay(seconds, for: now) }
    print("\(now?.name ?? "-"): \(Texts.delay(Settings.delay(for: now))), \(offer)")
    print("plays: \(now.map(AudioProcesses.play) ?? false), listens: \(AudioProcesses.recording()), a call: \(AudioProcesses.recording().contains(where: isCall))"); exit(ExitCode.done)
#if DEBUG
case Option.drawSettings where (1...2).contains(values.count):   // a picture of the Settings window, without showing it, also as on a low screen
    _ = NSApplication.shared
    exit(SettingsWindow(changed: {}).draw(to: URL(fileURLWithPath: values[0]), after: searchSeconds, room: values.count > 1 ? Double(values[1]) : nil) ? ExitCode.done : ExitCode.failed)
#endif
case let unknown? where unknown.hasPrefix(Option.prefix): fputs(usage + "\n", stderr); exit(ExitCode.usage)
default:
    let app = NSApplication.shared
    // Another copy, for example under the app's first name: two would press the same buttons.
    NSRunningApplication.runningApplications(withBundleIdentifier: Helper.app).filter { $0 != .current }.forEach { $0.terminate() }
    app.setActivationPolicy(.accessory)
    let menu = StatusMenu()
    withExtendedLifetime(menu) { app.run() }
}
