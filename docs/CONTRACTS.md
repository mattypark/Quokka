# Contracts between the three sessions

Three sessions work at once (`nextsessions/README.md`). They share four seams. **The backend
lands each one as a stub first** — real types, honest placeholder values, tests — and posts
`DONE <hash>` in `#quokka`, so the two frontend lanes build against code that exists rather than
against this page. The shapes below are the starting proposal. The backend may change them, but
it has to post `CONTRACT` before it does.

| # | Seam | Backend lands | Read by |
|---|---|---|---|
| 1 | Connect Instagram / TikTok | `AccountConnection` + `AppState.connections` | Onboarding, Glass (Settings) |
| 2 | Automatic feedback | `AppState.autoBreakdown` | Onboarding (toggle), Glass (Settings, Home) |
| 3 | The Mind | `CreativeMind`, `Bet`, `AppState.mind` | Onboarding (first bet), Glass (For you, Home) |
| 4 | Onboarding answers | `UserProfile` + store conformance to `OnboardingAnswerSink` | Onboarding |

---

## 1. Connect

Matthew, 2026-10-01: onboarding offers **both** routes. The working one, saving anyone's video
through the share sheet or a link, comes first. **Connecting your own Instagram and TikTok**
comes second and stays switched off until each platform approves the app.

```swift
// QuokkaEngine/AccountConnection.swift
public enum ConnectablePlatform: String, CaseIterable, Sendable {
    case instagram, tiktok
}

public enum ConnectionState: Equatable, Sendable {
    /// Not offered yet. The sentence says why, in plain words ("Instagram is still reviewing Quokka").
    case unavailable(String)
    case notConnected
    case connecting
    /// `handle` without the @. `posts` is nil until the first fetch, never a made-up 0.
    case connected(handle: String, posts: Int?)
    /// What went wrong and what to do next, in one sentence.
    case failed(String)
}

// Root/AppState+Connect.swift
extension AppState {
    var connections: [ConnectablePlatform: ConnectionState] { get }
    func connect(_ platform: ConnectablePlatform) async
    func disconnect(_ platform: ConnectablePlatform)
}
```

**Stub behaviour:** both platforms return `.unavailable("…")` until the worker's config says that
platform's connect is on. That is the same fail-closed switch as the transcript ladder
(`ResolverConfig`), so turning connect on or off never needs an App Review. Onboarding renders
`.unavailable` as an honest "opening soon" row with Skip, never a fake button.

**What connecting gets you, once live** (backend writes the details in `docs/CONNECT.md` after
the research in its order of work): your own posts appear as items, get transcribed and broken
down like anyone else's, and the platform's **real** numbers (plays, likes, where the API gives
them) settle the Mind's bets. A number the API did not give is absent, never `0`.

## 2. Automatic feedback

```swift
extension AppState {
    /// Every save with a route to its words gets transcribed and broken down without a tap.
    /// Persisted. Default on.
    var autoBreakdown: Bool { get set }
}
```

The queue already exists (`TranscriptQueue`). This makes it run on save rather than on tap, with
the backend's own limits: one at a time, and pausing on Low Power Mode. Each video's page shows
its usual queued, working, and failed states. Nothing new is needed on screen beyond the toggle.

## 3. The Mind

The product is described in [`MIND.md`](MIND.md). The types:

```swift
// QuokkaEngine/CreativeMind.swift
public struct Read: Identifiable, Sendable, Equatable {
    public let id: String          // stable, e.g. "hook.question"
    public let sentence: String    // "You save hooks that open on a question — 7 of your last 10."
    public let evidence: [Int64]    // item ids
}

public struct Bet: Identifiable, Codable, Sendable, Equatable {
    public enum Status: String, Codable, Sendable { case open, won, lost, expired, withdrawn }
    public enum Settlement: Codable, Sendable, Equatable {
        case nextSave                       // decided by the next thing saved
        case within(days: Int)              // decided by an in-app event inside the window
        case nextConnectedPost              // decided by the platform's real numbers
    }
    public let id: UUID
    public let claim: String
    public let evidence: [String]           // the counts, as sentences
    public let settlement: Settlement
    public var status: Status
    public let madeAt: Date
    public var settledAt: Date?
}

public struct CreativeMind: Sendable, Equatable {
    public var reads: [Read]
    public var bets: [Bet]
    public var won: Int
    public var lost: Int
    public var isEarly: Bool
    public static func firstBets(from answers: [String: Set<String>]) -> [Bet]
}

// Root/AppState+Mind.swift
extension AppState {
    var mind: CreativeMind? { get }
    func notMe(_ readOrBetID: String)      // withdraws it and records the correction
}
```

**Stub behaviour:** `mind` returns `isEarly: true` with reads built from the existing
`TasteProfile.notes`, and `firstBets(from:)` returns one bet derived from the craft and intent
answers. That is enough for onboarding and For you to be built in full on day one.

## 4. Onboarding answers

Already specified in `nextsessions/BACKEND-ASKS.md` §1 (`UserProfile`, `profile()`,
`saveProfile(_:)`). Until it lands, onboarding keeps writing through `LocalAnswerSink`, and the
swap is one line at the call site.

## The onboarding call site

`RootView` (Glass) shows `OnboardingView { … }` (Onboarding). **That signature is the seam
between the two frontend lanes.** Onboarding keeps `OnboardingView(onStart:)` working. If it
needs more passed in, it asks Glass for the one-line change at the call site and does not edit
`RootView` itself.
