// The AirPlay devices on the network, by the name they announce.
import Foundation
import Network
import SoundSplitCore

final class NearbyDevices {
    private var browsers: [NWBrowser] = []
    private var found: [AirPlayService: Set<String>] = [:]   // main queue only

    /// Tells the names on the main queue at every change. Called again it looks afresh: a search macOS refused (Local
    /// Network switched off) doesn't go on by itself once it is allowed.
    func start(_ changed: @escaping (Set<String>) -> Void) {
        browsers.forEach { $0.cancel() }
        found = [:]
        browsers = AirPlayService.allCases.map { service in
            let browser = NWBrowser(for: .bonjour(type: service.rawValue, domain: nil), using: .tcp)
            browser.browseResultsChangedHandler = { [weak self] results, _ in
                guard let self else { return }
                self.found[service] = Set(results.compactMap {
                    if case .service(let name, _, _, _) = $0.endpoint { return service.deviceName(announced: name) }
                    return nil
                })
                changed(self.found.values.reduce(into: []) { $0.formUnion($1) })
            }
            browser.start(queue: .main)
            return browser
        }
    }
}
