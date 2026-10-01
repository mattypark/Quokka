import Foundation
import QuokkaEngine

/// Connecting your own Instagram and TikTok (`docs/CONTRACTS.md` §1).
///
/// Both platforms read `.unavailable` until the worker's config switches them on, which happens
/// only after each platform has approved the app. The login itself lands with
/// `docs/CONNECT.md`; until then a switched-on platform says so in words rather than showing a
/// button that does nothing.
@MainActor
extension AppState {

    var connections: [ConnectablePlatform: ConnectionState] {
        Dictionary(uniqueKeysWithValues: ConnectablePlatform.allCases.map { platform in
            let offered = ConnectionState.offered(platform, config: resolverConfig)
            // The config wins over anything the person did: a platform switched off after a
            // connect is unavailable again, not stuck on "connected".
            if offered.isUnavailable { return (platform, offered) }
            return (platform, connectionOverrides[platform] ?? offered)
        })
    }

    func connect(_ platform: ConnectablePlatform) async {
        guard connections[platform]?.isUnavailable == false else {
            logger.info("connect \(platform.rawValue, privacy: .public) ignored: not offered")
            return
        }
        connectionOverrides[platform] = .failed(
            "Connecting \(platform.displayName) isn’t built yet. Share posts to Quokka meanwhile.")
    }

    func disconnect(_ platform: ConnectablePlatform) {
        connectionOverrides[platform] = nil
    }
}
