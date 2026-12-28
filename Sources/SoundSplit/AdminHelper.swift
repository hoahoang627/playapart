// SoundSplit's side of the admin helper: having it allowed, and asking it.
import Foundation
import ServiceManagement
import SoundSplitCore

enum AdminHelper {
    private static let answerSeconds = 15.0
    private static var item: SMAppService { .daemon(plistName: Helper.plist) }

    /// Not in a build signed ad hoc: its helper serves nobody.
    static let isPossible: Bool = {
        #if DEBUG
        return true   // for the picture of the Settings window
        #else
        return Helper.ownTeam() != nil
        #endif
    }()
    static var isAllowed: Bool { item.status == .enabled }
    /// Registers it, and opens the page where the person allows it. macOS asks for their password there.
    static func ask() {
        do { try item.register() } catch { NSLog("helper: \(error)") }   // "not permitted" is the normal answer until it is allowed
        if !isAllowed { SMAppService.openSystemSettingsLoginItems() }
    }
    static func remove() { do { try item.unregister() } catch { NSLog("helper: \(error)") } }

    /// Waits for the answer: not on the main thread. False also when it doesn't answer.
    static func restartAirPlay() -> Bool {
        guard isAllowed else { return false }
        let connection = NSXPCConnection(machServiceName: Helper.service, options: .privileged)
        connection.remoteObjectInterface = NSXPCInterface(with: HelperRequests.self)
        if let rule = Helper.rule(identifier: Helper.service, team: Helper.ownTeam()) { connection.setCodeSigningRequirement(rule) }
        connection.resume(); defer { connection.invalidate() }
        let answered = DispatchSemaphore(value: 0); var restarted = false
        let helper = connection.remoteObjectProxyWithErrorHandler { NSLog("helper: \($0)"); answered.signal() } as? HelperRequests
        helper?.restartAirPlay { restarted = $0; answered.signal() }
        return answered.wait(timeout: .now() + answerSeconds) == .success && restarted
    }
}
