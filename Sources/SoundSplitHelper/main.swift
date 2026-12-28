// The admin helper: restarts the Mac's AirPlay without a password, once the person has allowed it in System Settings.
// macOS starts it as root when SoundSplit asks, and it goes away again. It serves one request, from SoundSplit only.
import Foundation
import SoundSplitCore

private let idleSeconds = 30.0

private final class Service: NSObject, NSXPCListenerDelegate, HelperRequests {
    private let line = DispatchQueue(label: "soundsplit.helper")   // one request at a time
    private var last: Date?

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        connection.exportedInterface = NSXPCInterface(with: HelperRequests.self); connection.exportedObject = self
        connection.resume()
        return true
    }
    func restartAirPlay(_ answer: @escaping (Bool) -> Void) {
        line.async {
            guard Helper.mayRestart(last: self.last, now: Date()) else { return answer(false) }
            self.last = Date()
            let process = Process(), errors = Pipe()
            process.executableURL = URL(fileURLWithPath: Helper.command); process.arguments = Helper.arguments
            process.standardOutput = FileHandle.nullDevice; process.standardError = errors
            guard (try? process.run()) != nil else { return answer(false) }
            let said = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            process.waitUntilExit()
            answer(resetResult(status: process.terminationStatus, said: said) == .restarted)
        }
    }
    func leaveWhenIdle() {
        line.asyncAfter(deadline: .now() + idleSeconds) {
            if self.last.map({ Date().timeIntervalSince($0) < idleSeconds }) ?? false { self.leaveWhenIdle() } else { exit(EXIT_SUCCESS) }
        }
    }
}

guard let rule = Helper.rule(identifier: Helper.app, team: Helper.ownTeam()) else { NSLog("SoundSplit's helper has no developer signature: it serves nobody"); exit(EXIT_FAILURE) }
private let service = Service()
let listener = NSXPCListener(machServiceName: Helper.service)
listener.setConnectionCodeSigningRequirement(rule)
listener.delegate = service
listener.resume()
service.leaveWhenIdle()
dispatchMain()
