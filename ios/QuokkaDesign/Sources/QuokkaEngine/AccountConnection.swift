import Foundation

/// A platform a person can connect their own account from.
///
/// Two, on purpose. Connecting is what lets Quokka read someone's *own* posts and the
/// platform's real numbers for them -- never anyone else's -- and Instagram and TikTok are the
/// two whose APIs hand that over (see `docs/CONNECT.md`).
public enum ConnectablePlatform: String, Codable, CaseIterable, Sendable {
    case instagram
    case tiktok

    public var displayName: String {
        switch self {
        case .instagram: "Instagram"
        case .tiktok: "TikTok"
        }
    }

    /// The library's platform for the posts this connection brings in.
    public var platform: Platform {
        switch self {
        case .instagram: .instagram
        case .tiktok: .tiktok
        }
    }
}

/// Where one connection stands, as a view renders it.
public enum ConnectionState: Equatable, Sendable {
    /// Not offered yet. The sentence says why, in plain words.
    case unavailable(String)
    case notConnected
    case connecting
    /// `handle` without the @. `posts` is nil until the first fetch, never a made-up 0.
    case connected(handle: String, posts: Int?)
    /// What went wrong and what to do next, in one sentence.
    case failed(String)

    /// What a platform's connection starts as on this device.
    ///
    /// Gated on the worker's config rather than compiled in, for the same reason the transcript
    /// ladder is: each platform approves the app on its own schedule, and turning connect on
    /// (or off again, if a platform objects) must not wait three days for App Review. A device
    /// that never reached the worker runs `ResolverConfig.failClosed`, which offers neither.
    public static func offered(_ platform: ConnectablePlatform, config: ResolverConfig) -> ConnectionState {
        guard config.connections.contains(platform) else {
            return .unavailable(
                "\(platform.displayName) hasn’t approved Quokka yet. Share any post to Quokka meanwhile.")
        }
        return .notConnected
    }

    public var isUnavailable: Bool {
        if case .unavailable = self { return true }
        return false
    }
}
