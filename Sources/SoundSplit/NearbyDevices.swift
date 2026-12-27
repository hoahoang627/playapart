// The AirPlay devices on the network, by the name they announce.
import Foundation
import Network

final class NearbyDevices {
    private static let service = "_airplay._tcp"   // also in Info.plist's NSBonjourServices (build.sh)
    private let browser = NWBrowser(for: .bonjour(type: service, domain: nil), using: .tcp)
    private(set) var names: Set<String> = []       // read and written on the main queue

    func start() {
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            self?.names = Set(results.compactMap { if case .service(let name, _, _, _) = $0.endpoint { return name }; return nil })
        }
        browser.start(queue: .main)
    }
}
