import Testing
import Foundation
@testable import QuokkaEngine

/// Connecting your own account is switched on per platform from the worker's config. These pin
/// that it fails closed: no config, an old config, or a config naming a platform this build
/// does not know must never leave a fake Connect button on screen or knock the ladder over.
struct AccountConnectionTests {

    @Test("A device that never reached the worker offers neither platform")
    func failClosedOffersNothing() {
        for platform in ConnectablePlatform.allCases {
            let state = ConnectionState.offered(platform, config: .failClosed)
            #expect(state.isUnavailable)
        }
    }

    @Test("The unavailable sentence names the platform and what to do meanwhile")
    func unavailableSentence() {
        #expect(ConnectionState.offered(.instagram, config: .failClosed)
                == .unavailable("Instagram hasn’t approved Quokka yet. Share any post to Quokka meanwhile."))
    }

    @Test("Switching one platform on leaves the other unavailable")
    func perPlatformSwitch() {
        let config = ResolverConfig(version: 2, enabledRungs: [.sharedFile], connections: [.tiktok])
        #expect(ConnectionState.offered(.tiktok, config: config) == .notConnected)
        #expect(ConnectionState.offered(.instagram, config: config).isUnavailable)
    }

    @Test("A config written before connect existed still decodes, with nothing connectable")
    func oldConfigDecodes() throws {
        let json = #"{"version":1,"enabledRungs":["sharedFile","resolveOnDevice"],"rules":[]}"#
        let config = try JSONDecoder().decode(ResolverConfig.self, from: Data(json.utf8))
        #expect(config.version == 1)
        #expect(config.isEnabled(.resolveOnDevice))
        #expect(config.connections.isEmpty)
    }

    @Test("An unknown platform in connections costs that entry, not the whole config")
    func unknownPlatformIsDropped() throws {
        let json = #"{"version":3,"enabledRungs":["sharedFile","resolveOnDevice"],"rules":[],"connections":["tiktok","youtube"]}"#
        let config = try JSONDecoder().decode(ResolverConfig.self, from: Data(json.utf8))
        #expect(config.connections == [.tiktok])
        #expect(config.isEnabled(.resolveOnDevice))
    }

    @Test("A cached config round-trips with its connections")
    func roundTrip() throws {
        let original = ResolverConfig(
            version: 4, enabledRungs: [.sharedFile], connections: [.instagram], fetchedAt: Date(timeIntervalSince1970: 0))
        let decoded = try JSONDecoder().decode(ResolverConfig.self, from: JSONEncoder().encode(original))
        #expect(decoded == original)
    }
}
