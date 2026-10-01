import Foundation

/// How the Mind decides its bets and when it dares to make new ones (`docs/MIND.md` §2).
///
/// Rules, like `Breakdown`. A bet is settled only by something the person did in the app or a
/// number a platform gave; confidence is a count ("9 of your last 12"), and every lost or
/// withdrawn bet in an area raises the count the next bet there needs.
public enum MindBets {

    /// What settlement looks at.
    public struct Evidence: Sendable {
        /// In-app events, any order.
        public var events: [MindEvent]
        /// The items `saved` events point at, by id.
        public var items: [Int64: Item]
        /// The hook kinds of each item's breakdown, by id. Absent while it has no transcript.
        public var hooks: [Int64: Set<Breakdown.HookKind>]
        public var now: Date

        public init(
            events: [MindEvent],
            items: [Int64: Item] = [:],
            hooks: [Int64: Set<Breakdown.HookKind>] = [:],
            now: Date = Date()
        ) {
            self.events = events
            self.items = items
            self.hooks = hooks
            self.now = now
        }
    }

    /// A next-save bet with no save to decide it after this long is expired, not lost: nothing
    /// happened, so nothing was learned.
    public static let nextSaveHorizon: TimeInterval = 30 * 86_400
    /// How long a save gets to produce the breakdown a hook bet needs before it expires.
    public static let breakdownHorizon: TimeInterval = 7 * 86_400

    // MARK: - Settling

    /// The bet, decided if the evidence decides it, otherwise unchanged.
    ///
    /// A `within` bet is won when its event lands in the window and **lost** when the window
    /// closes without it -- "I bet you'll write a script this week" not happening is the Mind
    /// being wrong, and calling that "expired" would hide every miss. Expired is kept for bets
    /// nothing could decide.
    public static func settle(_ bet: Bet, with evidence: Evidence) -> Bet {
        guard bet.status == .open else { return bet }
        var bet = bet

        switch bet.settlement {
        case .within(let days, let kind):
            let deadline = bet.madeAt.addingTimeInterval(TimeInterval(days) * 86_400)
            let hit = evidence.events
                .filter { $0.kind == kind && $0.at > bet.madeAt && $0.at <= deadline }
                .min { $0.at < $1.at }
            if let hit {
                bet.status = .won
                bet.settledAt = hit.at
            } else if evidence.now > deadline {
                bet.status = .lost
                bet.settledAt = deadline
            }

        case .nextSave:
            let next = evidence.events
                .filter { $0.kind == .saved && $0.at > bet.madeAt && $0.itemID != nil }
                .min { $0.at < $1.at }
            guard let next, let id = next.itemID else {
                if evidence.now.timeIntervalSince(bet.madeAt) > nextSaveHorizon {
                    bet.status = .expired
                    bet.settledAt = evidence.now
                }
                return bet
            }
            switch decide(bet.prediction, item: evidence.items[id], hooks: evidence.hooks[id]) {
            case .some(true):
                bet.status = .won
                bet.settledAt = next.at
            case .some(false):
                bet.status = .lost
                bet.settledAt = next.at
            case nil:
                if evidence.now.timeIntervalSince(next.at) > breakdownHorizon {
                    bet.status = .expired
                    bet.settledAt = evidence.now
                }
            }

        case .nextConnectedPost:
            // Settled from the platforms' real numbers once connect is live (docs/CONNECT.md).
            break
        }
        return bet
    }

    /// Whether the deciding save matches, or nil while it cannot be told yet.
    private static func decide(
        _ prediction: Bet.Prediction?, item: Item?, hooks: Set<Breakdown.HookKind>?
    ) -> Bool? {
        switch prediction {
        case nil:
            return true
        case .savesFrom(let platform):
            return item.map { $0.platform == platform }
        case .savesCreator(let name):
            guard let item else { return nil }
            return item.author?.caseInsensitiveCompare(name) == .orderedSame
        case .opensWith(let kind):
            return hooks.map { $0.contains(kind) }
        }
    }

    // MARK: - Proposing

    /// How many recent saves and breakdowns a pattern is read over.
    public static let window = 12
    /// Fewest recent saves before a save-pattern bet is made at all.
    public static let minimumSaves = 5
    /// Open bets at once, so the Mind is a few sharp claims rather than a feed of them.
    public static let maximumOpen = 3

    /// New bets the evidence supports, one per area that has no open bet.
    ///
    /// - Parameters:
    ///   - recentSaves: newest first.
    ///   - recentHooks: the hook kinds of the newest breakdowns, newest first.
    ///   - record: every bet made so far, any status.
    public static func propose(
        recentSaves: [Item],
        recentHooks: [Set<Breakdown.HookKind>],
        record: [Bet],
        isEarly: Bool,
        now: Date = Date()
    ) -> [Bet] {
        let open = record.filter { $0.status == .open }
        let limit = isEarly ? CreativeMind.earlyOpenBetLimit : maximumOpen
        var room = limit - open.count
        guard room > 0 else { return [] }
        let busy = Set(open.map(\.area))
        // "Not me" is the person overruling a count. The same claim is never made to them again.
        let refused = Set(record.filter { $0.status == .withdrawn }.compactMap(\.prediction))

        var out: [Bet] = []
        for candidate in candidates(recentSaves: recentSaves, recentHooks: recentHooks, record: record, now: now)
        where room > 0 && !busy.contains(candidate.area) && !(candidate.prediction.map(refused.contains) ?? false) {
            out.append(candidate)
            room -= 1
        }
        return out
    }

    /// Strongest first: hook (the product is about hooks), then platform, then creator.
    private static func candidates(
        recentSaves: [Item], recentHooks: [Set<Breakdown.HookKind>], record: [Bet], now: Date
    ) -> [Bet] {
        var out: [Bet] = []

        let hooks = Array(recentHooks.prefix(window))
        if hooks.count >= TasteProfile.breakdownsToMatter,
           let top = topCount(hooks.flatMap { $0 }),
           ratio(top.count, hooks.count) >= threshold(base: 0.5, area: .hook, record: record) {
            out.append(Bet(
                claim: "I bet the next video you save \(opening(top.value)).",
                evidence: ["\(top.count) of the last \(hooks.count) you broke down did."],
                settlement: .nextSave,
                prediction: .opensWith(top.value),
                madeAt: now))
        }

        let saves = Array(recentSaves.prefix(window))
        guard saves.count >= minimumSaves else { return out }

        if let top = topCount(saves.map(\.platform)),
           ratio(top.count, saves.count) >= threshold(base: 0.6, area: .platform, record: record) {
            out.append(Bet(
                claim: "I bet your next save comes from \(top.value.displayName).",
                evidence: ["\(top.count) of your last \(saves.count) saves did."],
                settlement: .nextSave,
                prediction: .savesFrom(top.value),
                madeAt: now))
        }

        if let top = topCount(saves.compactMap(\.author).filter { !$0.isEmpty }),
           top.count >= 3,
           ratio(top.count, saves.count) >= threshold(base: 0.35, area: .creator, record: record) {
            out.append(Bet(
                claim: "I bet your next save is another \(top.value).",
                evidence: ["\(top.count) of your last \(saves.count) saves were theirs."],
                settlement: .nextSave,
                prediction: .savesCreator(top.value),
                madeAt: now))
        }
        return out
    }

    /// The share of evidence a bet in this area needs: the base, plus a tenth for each of the
    /// last five settled bets there that were lost or withdrawn. Capped below certainty, so a
    /// Mind that has been wrong can still be right again.
    public static func threshold(base: Double, area: Bet.Area, record: [Bet]) -> Double {
        let misses = record
            .filter { $0.area == area && $0.status != .open && $0.status != .expired }
            .sorted { ($0.settledAt ?? $0.madeAt) > ($1.settledAt ?? $1.madeAt) }
            .prefix(5)
            .filter { $0.status == .lost || $0.status == .withdrawn }
            .count
        return min(base + 0.1 * Double(misses), 0.9)
    }

    private static func ratio(_ count: Int, _ of: Int) -> Double {
        of == 0 ? 0 : Double(count) / Double(of)
    }

    /// The most common value, ties broken by the order values first appear (newest first).
    private static func topCount<T: Hashable>(_ values: [T]) -> (value: T, count: Int)? {
        var counts: [T: Int] = [:]
        var order: [T] = []
        for value in values {
            if counts[value] == nil { order.append(value) }
            counts[value, default: 0] += 1
        }
        return order.max { (counts[$0] ?? 0) < (counts[$1] ?? 0) }.map { ($0, counts[$0] ?? 0) }
    }

    private static func opening(_ kind: Breakdown.HookKind) -> String {
        switch kind {
        case .question: "opens on a question"
        case .number: "puts a number up front"
        case .warning: "opens by warning you off something"
        case .claim: "opens on a bold claim"
        case .you: "talks straight to you from the first line"
        case .story: "opens on a story"
        }
    }
}
