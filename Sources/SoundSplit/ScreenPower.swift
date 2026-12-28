// Whether a TV is switched on, asked from the TV itself: connecting to one in standby would turn it on.
import Foundation
import Network
import SoundSplitCore

enum ScreenPower {
    private static let samsungPort: NWEndpoint.Port = 8001, question = "GET /api/v2/ HTTP/1.0\r\nHost: tv\r\n\r\n"
    private static let seconds = 6.0, longest = 65_536   // the whole question; bytes of the answer
    private static let line = DispatchQueue(label: "soundsplit.screenpower")

    /// Nil when the TV doesn't say (other makers) or doesn't answer. Waits: not on the main thread.
    static func isOn(_ name: String) -> Bool? {
        let done = DispatchSemaphore(value: 0); var answer: Bool?, connections: [NWConnection] = [], asked = false
        let browser = NWBrowser(for: .bonjour(type: AirPlayService.airplay.rawValue, domain: nil), using: .tcp)
        browser.browseResultsChangedHandler = { results, _ in
            guard !asked, let tv = results.first(where: { if case .service(let found, _, _, _) = $0.endpoint { return found == name }; return false }) else { return }
            asked = true
            let finder = NWConnection(to: tv.endpoint, using: .tcp)   // only to learn its address
            connections.append(finder)
            finder.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    guard case .hostPort(let host, _)? = finder.currentPath?.remoteEndpoint else { done.signal(); return }
                    let samsung = NWConnection(host: host, port: samsungPort, using: .tcp)
                    connections.append(samsung)
                    samsung.stateUpdateHandler = { if case .failed = $0 { done.signal() } else if case .waiting = $0 { done.signal() } }
                    samsung.start(queue: line)
                    samsung.send(content: Data(question.utf8), completion: .idempotent)
                    read(samsung, Data()) { answer = screenIsOn(answer: $0); done.signal() }
                case .failed, .waiting: done.signal()
                default: break
                }
            }
            finder.start(queue: line)
        }
        browser.start(queue: line)
        let inTime = done.wait(timeout: .now() + seconds) == .success
        return line.sync { browser.cancel(); connections.forEach { $0.cancel() }; return inTime ? answer : nil }
    }
    private static func read(_ connection: NWConnection, _ soFar: Data, _ whole: @escaping (String) -> Void) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: longest) { data, _, ended, error in
            let all = soFar + (data ?? Data())
            if ended || error != nil || all.count >= longest || screenIsOn(answer: String(decoding: all, as: UTF8.self)) != nil { whole(String(decoding: all, as: UTF8.self)) }
            else { read(connection, all, whole) }
        }
    }
}
