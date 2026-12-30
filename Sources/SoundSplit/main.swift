// No argument: the menu bar icon. For tests from Terminal: see usage; --look opens Control Center's pages but presses no device.
import AppKit
import SoundSplitCore

enum Option { static let status = "--status", look = "--look", devices = "--devices", permission = "--permission", go = "--go", choose = "--choose", login = "--login", helper = "--helper", restart = "--restart-airplay", power = "--tv-power", drawSettings = "--draw-settings", prefix = "--" }
enum Switch { static let on = "on", off = "off" }
enum ExitCode { static let done: Int32 = 0, failed: Int32 = 1, usage: Int32 = 2 }
func show(_ lines: [Line]) { lines.forEach { print(($0.isOn ? "✓ " : "  ") + $0.title) } }
let usage = "SoundSplit [\(Option.status) | \(Option.look) | \(Option.devices) | \(Option.permission) | \(Option.go) \(Target.speaker) | \(Option.go) \(Target.screen) | \(Option.go) \(Target.oneApp) | \(Option.go) \(Target.secondScreen) [<app>] | \(Option.go) \(Target.soundOnly) [<output>] | \(Option.choose) <sound device> <picture device or \(Target.none)> | \(Option.login) \(Switch.on) | \(Option.login) \(Switch.off) | \(Option.helper) [\(Switch.on) | \(Switch.off)] | \(Option.restart) | \(Option.power)]"
let searchSeconds = 3.0   // devices at home answered within 1 s
let arguments = Array(CommandLine.arguments.dropFirst()), values = Array(arguments.dropFirst())

func chosen() -> Director {
    guard let choice = Settings.choice else { fputs(Texts.chooseBoth + "\n", stderr); exit(ExitCode.failed) }
    return Director(choice: choice)
}

switch arguments.first {
case Option.status:
    let now = chosen().now
    print(Texts.state(now)); show(lines(now)); print(Texts.soundOnly(now) + ":"); show(soundOnlyLines(now)); exit(ExitCode.done)
case Option.devices:
    let nearby = NearbyDevices(); var names: Set<String> = []
    nearby.start { names = $0 }; RunLoop.main.run(until: Date().addingTimeInterval(searchSeconds))
    offered(nearby: names, chosen: nil, thisMac: nil).forEach { print($0) }; exit(ExitCode.done)
case Option.permission: print(Permission.isGiven ? Texts.permissionGiven : Texts.permissionMissing); exit(Permission.isGiven ? ExitCode.done : ExitCode.failed)
case Option.look: chosen().look { print($0) }; exit(ExitCode.done)
case Option.go where !values.isEmpty:
    var director = chosen()
    let app = values.first == Target.secondScreen && values.count == 2 ? values[1] : nil   // the app in front is Terminal
    director.front = app.flatMap { name in NSWorkspace.shared.runningApplications.first { $0.localizedName == name && $0.activationPolicy == .regular } }
    guard let goal = goal(app == nil ? values : [values[0]], director.now) else { fputs(usage + "\n", stderr); exit(ExitCode.usage) }
    let outcome = director.runRepairing(goal) { print($0) }
    print(Texts.message(outcome) ?? "done"); print(Texts.state(director.now)); exit(outcome == .done ? ExitCode.done : ExitCode.failed)
case Option.choose where values.count == 2:
    Settings.speaker = values[0]; Settings.screen = values[1] == Target.none ? Choice.noScreen : values[1]; print(Texts.state(chosen().now)); exit(ExitCode.done)
case Option.login where values == [Switch.on] || values == [Switch.off]:
    let wanted = values == [Switch.on], isOn = LoginItem.set(wanted)
    print("\(Texts.openAtLogin): \(isOn ? Switch.on : Switch.off)"); exit(isOn == wanted ? ExitCode.done : ExitCode.failed)
case Option.helper where values.isEmpty || values == [Switch.on] || values == [Switch.off]:
    if values == [Switch.on] { AdminHelper.ask() } else if values == [Switch.off] { AdminHelper.remove() }
    print("\(Texts.helperLabel): \(AdminHelper.isAllowed ? Texts.permissionGiven : Texts.permissionMissing)"); exit(AdminHelper.isAllowed ? ExitCode.done : ExitCode.failed)
case Option.restart: let result = AirPlayReset.restart(); print(Texts.note(result)); exit(result == .restarted ? ExitCode.done : ExitCode.failed)
case Option.power:
    let isOn = chosen().choice.screen.flatMap(ScreenPower.isOn); print(isOn.map { $0 ? Switch.on : Switch.off } ?? "unknown"); exit(isOn == nil ? ExitCode.failed : ExitCode.done)
#if DEBUG
case Option.drawSettings where values.count == 1:   // a picture of the Settings window, without showing it
    _ = NSApplication.shared
    exit(SettingsWindow(changed: {}).draw(to: URL(fileURLWithPath: values[0]), after: searchSeconds) ? ExitCode.done : ExitCode.failed)
#endif
case let unknown? where unknown.hasPrefix(Option.prefix): fputs(usage + "\n", stderr); exit(ExitCode.usage)
default:
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let menu = StatusMenu()
    withExtendedLifetime(menu) { app.run() }
}
