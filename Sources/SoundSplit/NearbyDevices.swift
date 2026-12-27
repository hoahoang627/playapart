// The AirPlay devices on the network, by the name they announce.
import Foundation
import Network
import SoundSplitCore

final class NearbyDevices {
    private let browsers = AirPlayService.allCases.map { ($0, NWBrowser(for: .bonjour(type: $0.rawValue, domain: nil), using: .tcp)) }
    private var found: [AirPlayService: Set<String>] = [:]   // main queue only
    private var started = false

    /// Tells the names on the main queue, now and at every change.
    func start(_ changed: @escaping (Set<String>) -> Void) {
        guard !started else { return }
        started = true
        for (service, browser) in browsers {
            browser.browseResultsChangedHandler = { [weak self] results, _ in
                guard let self else { return }
                self.found[service] = Set(results.compactMap {
                    if case .service(let name, _, _, _) = $0.endpoint { return service.deviceName(announced: name) }
                    return nil
                })
                changed(self.found.values.reduce(into: []) { $0.formUnion($1) })
            }
            browser.start(queue: .main)
        }
    }
}
