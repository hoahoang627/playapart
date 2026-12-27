// Opening SoundSplit together with the Mac.
import ServiceManagement

enum LoginItem {
    static var isOn: Bool { SMAppService.mainApp.status == .enabled }
    /// What it is afterwards: macOS can refuse, for example when it was switched off in System Settings.
    static func set(_ on: Bool) -> Bool {
        do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } } catch { NSLog("login item: \(error)") }
        return isOn
    }
}
