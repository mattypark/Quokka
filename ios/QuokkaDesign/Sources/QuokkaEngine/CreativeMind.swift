import Foundation

/// A standing observation about the past: "You save hooks that open on a question — 7 of your
/// last 10." Always a count someone could check (`docs/MIND.md` §2).
public struct Read: Identifiable, Sendable, Equatable {
    /// Stable while the observation holds, e.g. `hook.question`. "Not me" is remembered by it.
    public let id: String
    public let sentence: String
    /// The items behind the count. Empty until the Mind keeps ids per observation (v1).
    public let evidence: [Int64]

    public init(id: String, sentence: String, evidence: [Int64] = []) {
        self.id = id
        self.sentence = sentence
        self.evidence = evidence
    }
}

/// Something the person did in the app that the Mind learns from, and that settles bets.
public struct MindEvent: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable, CaseIterable {
        /// One thing saved by a person -- the share sheet or Add a link, never an import.
        case saved
        case wroteScript
        case usedHook
        case addedToPlaylist
        /// The person said a read or bet is not them. `subject` is its id.
        case notMe
    }

    public var kind: Kind
    public var at: Date
    public var itemID: Int64?
    /// What the event is about when it is not an item: the read or bet id for `notMe`.
    public var subject: String?

    public init(kind: Kind, at: Date = Date(), itemID: Int64? = nil, subject: String? = nil) {
        self.kind = kind
        self.at = at
        self.itemID = itemID
        self.subject = subject
    }
}

/// A prediction about the person that will come out right or wrong.
///
/// A Mind that only shows its wins is a horoscope, so a bet is never deleted: it is won, lost,
/// expired (nothing happened in the window) or withdrawn (the person said "not me").
public struct Bet: Identifiable, Codable, Sendable, Equatable {
    public enum Status: String, Codable, Sendable {
        case open, won, lost, expired, withdrawn
    }

    public enum Settlement: Codable, Sendable, Equatable {
        /// Decided by the next thing saved, against `prediction`.
        case nextSave
        /// Won when `event` happens inside the window, lost when the window closes without it.
        case within(days: Int, event: MindEvent.Kind)
        /// Decided by the platform's real numbers for the person's next connected post.
        case nextConnectedPost
    }

    /// What the deciding save has to be for the bet to win. Nil for a `within` bet, where the
    /// event happening is the whole claim.
    public enum Prediction: Codable, Sendable, Equatable {
        case savesFrom(Platform)
        case savesCreator(String)
        case opensWith(Breakdown.HookKind)
    }

    /// Which part of the person a bet is about. A lost or withdrawn bet makes the next one in
    /// the same area need more evidence; one open bet per area at a time.
    public enum Area: String, Sendable {
        case platform, creator, hook, habit, posting
    }

    public var area: Area {
        switch prediction {
        case .savesFrom: return .platform
        case .savesCreator: return .creator
        case .opensWith: return .hook
        case nil: return settlement == .nextConnectedPost ? .posting : .habit
        }
    }

    public let id: UUID
    /// One sentence, second person, plain.
    public let claim: String
    /// The counts it rests on, as sentences.
    public let evidence: [String]
    public let settlement: Settlement
    public let prediction: Prediction?
    public var status: Status
    public let madeAt: Date
    public var settledAt: Date?

    public init(
        id: UUID = UUID(),
        claim: String,
        evidence: [String],
        settlement: Settlement,
        prediction: Prediction? = nil,
        status: Status = .open,
        madeAt: Date = Date(),
        settledAt: Date? = nil
    ) {
        self.id = id
        self.claim = claim
        self.evidence = evidence
        self.settlement = settlement
        self.prediction = prediction
        self.status = status
        self.madeAt = madeAt
        self.settledAt = settledAt
    }
}

/// Who this person is as a creative, rebuilt from evidence and never typed in by hand.
///
/// `TasteProfile` is one library's snapshot; the Mind adds memory (bets kept across time), the
/// person's own answers, and corrections. Rules, like `Breakdown`: a model may add a labelled
/// opinion on top one day, but it never changes a read or settles a bet.
public struct CreativeMind: Sendable, Equatable {
    public var reads: [Read]
    /// Open bets first, newest first, then the settled ones.
    public var bets: [Bet]
    public var won: Int
    public var lost: Int
    /// Too little evidence for patterns. The Mind says so and makes at most one bet.
    public var isEarly: Bool

    public init(reads: [Read], bets: [Bet], won: Int, lost: Int, isEarly: Bool) {
        self.reads = reads
        self.bets = bets
        self.won = won
        self.lost = lost
        self.isEarly = isEarly
    }

    /// Open bets while the Mind is early.
    public static let earlyOpenBetLimit = 1

    /// Builds the Mind from a taste profile, the bets it has made, and every "not me".
    ///
    /// A withdrawn read disappears. A withdrawn bet stays, marked withdrawn, because the record
    /// of what the Mind got wrong about someone is part of what it has learned.
    public static func build(
        profile: TasteProfile,
        bets: [Bet],
        withdrawn: Set<String> = [],
        calendar: Calendar = .current
    ) -> CreativeMind {
        let reads = TasteProfile.observations(for: profile, calendar: calendar)
            .filter { !withdrawn.contains($0.id) }
            .map { Read(id: $0.id, sentence: $0.sentence) }

        let marked = bets.map { bet -> Bet in
            guard bet.status == .open, withdrawn.contains(bet.id.uuidString) else { return bet }
            var bet = bet
            bet.status = .withdrawn
            return bet
        }
        var open = marked.filter { $0.status == .open }.sorted { $0.madeAt > $1.madeAt }
        if profile.isEarly { open = Array(open.prefix(earlyOpenBetLimit)) }
        let settled = marked.filter { $0.status != .open }
            .sorted { ($0.settledAt ?? $0.madeAt) > ($1.settledAt ?? $1.madeAt) }

        return CreativeMind(
            reads: reads,
            bets: open + settled,
            won: marked.filter { $0.status == .won }.count,
            lost: marked.filter { $0.status == .lost }.count,
            isEarly: profile.isEarly)
    }

    // MARK: - The first bet

    /// The one bet the Mind can make from onboarding answers alone, before a single save.
    ///
    /// Keys and choice ids are the onboarding script's (`craft`, `platforms`, `intent`). Unknown
    /// ids are skipped rather than guessed at, so a question added or renamed later costs a
    /// sentence of evidence, never a crash. Ids are fixed per kind of first bet, so "not me" on
    /// one survives the Mind being rebuilt.
    public static func firstBets(from answers: [String: Set<String>], now: Date = Date()) -> [Bet] {
        var evidence: [String] = []
        if let craft = answers["craft"]?.first, let sentence = craftSentence[craft] {
            evidence.append(sentence)
        }

        switch answers["intent"]?.first {
        case "scripts":
            return [Bet(
                id: FirstBet.scripts.id,
                claim: "I bet you’ll turn one of your saves into a script within 7 days.",
                evidence: evidence + ["You said you want scripts you can actually shoot."],
                settlement: .within(days: 7, event: .wroteScript),
                madeAt: now)]
        case "today":
            return [Bet(
                id: FirstBet.today.id,
                claim: "I bet you’ll make something off your pile within 3 days.",
                evidence: evidence + ["You said you want something to make today."],
                settlement: .within(days: 3, event: .wroteScript),
                madeAt: now)]
        case "library":
            return [Bet(
                id: FirstBet.library.id,
                claim: "I bet you’ll save something new within 3 days.",
                evidence: evidence + ["You said you want a library you can search."],
                settlement: .within(days: 3, event: .saved),
                madeAt: now)]
        default:
            break
        }

        // No intent: bet on where the next save comes from, if they named anywhere.
        let named = answers["platforms"] ?? []
        guard let platform = Platform.allCases.first(where: { named.contains($0.rawValue) }) else {
            return []
        }
        return [Bet(
            id: FirstBet.platform.id,
            claim: "I bet your next save comes from \(platform.displayName).",
            evidence: evidence + ["You said you save from \(platform.displayName)."],
            settlement: .nextSave,
            prediction: .savesFrom(platform),
            madeAt: now)]
    }

    private static let craftSentence: [String: String] = [
        "video": "You make short-form video.",
        "photo": "You make photographs.",
        "design": "You design.",
        "writing": "You write.",
        "music": "You make music.",
        "collecting": "You said you’re just collecting, for now.",
    ]

    private enum FirstBet: String {
        case scripts = "00000000-0000-4000-8000-000000000001"
        case today = "00000000-0000-4000-8000-000000000002"
        case library = "00000000-0000-4000-8000-000000000003"
        case platform = "00000000-0000-4000-8000-000000000004"

        var id: UUID { UUID(uuidString: rawValue)! }
    }
}
