// The AirPlay devices on the network, by the name they announce.
import Foundation
import Network
import SoundSplitCore

final class NearbyDevices {
    private let browsers = AirPlayService.allCases.map { ($0, NWBrowser(for: .bonjour(type: $0.rawValue, domain: nil), using: .tcp)) }
    private var found: [AirPlayService: Set<String>] = [:]   // main queue only
    var names: Set<String> { found.values.reduce(into: []) { $0.formUnion($1) } }

    func start() {
        for (service, browser) in browsers {
            browser.browseResultsChangedHandler = { [weak self] results, _ in
                self?.found[service] = Set(results.compactMap {
                    if case .service(let name, _, _, _) = $0.endpoint { return service.deviceName(announced: name) }
                    return nil
                })
            }
            browser.start(queue: .main)
        }
    }
}
