import Foundation
import QuokkaEngine

/// The Mind, as the views read it (`docs/CONTRACTS.md` §3, `docs/MIND.md`).
///
/// Bets live in `mind_bet` and are never deleted; what the person does lands in `mind_event`
/// and settles them. Each refresh settles what the evidence decides, proposes what the counts
/// support, and rebuilds `mind` -- the shape the views read has not changed since the stub.
@MainActor
extension AppState {

    /// Where the stub kept "not me" before `mind_event` existed. Moved across once.
    private static let legacyNotMeKey = "quokkaMindNotMe"

    /// Rebuilds `mind`. Called on launch, every foreground, when a transcript lands, and (via
    /// `scheduleMindRefresh`) after anything that records an event.
    func refreshMind() {
        guard let store else {
            mind = nil
            return
        }
        do {
            try moveLegacyNotMe(into: store)
            if let profile = userProfile() {
                try store.insertBetsIfAbsent(
                    CreativeMind.firstBets(from: profile.selections, now: profile.onboardedAt ?? Date()))
            }

            var bets = try settleOpenBets(try store.mindBets(), in: store)
            let taste = tasteProfile()
            tasteSnapshot = taste
            let fresh = MindBets.propose(
                recentSaves: try recentSavesForMind(store),
                recentHooks: recentHooksForMind(),
                record: bets,
                isEarly: taste.isEarly)
            try store.insertBetsIfAbsent(fresh)
            bets += fresh

            mind = CreativeMind.build(profile: taste, bets: bets, withdrawn: try store.mindWithdrawals())
        } catch {
            report(error)
        }
    }

    /// Withdraws a read or a bet. The person knows themselves better than a count does, so this
    /// is recorded as evidence -- a withdrawn bet stays on the record, and its claim is never
    /// made again.
    func notMe(_ readOrBetID: String) {
        guard let store else { return }
        do {
            try store.recordMindEvent(MindEvent(kind: .notMe, subject: readOrBetID))
            if var bet = try store.mindBets().first(where: { $0.id.uuidString == readOrBetID }), bet.status == .open {
                bet.status = .withdrawn
                bet.settledAt = Date()
                try store.saveBets([bet])
            }
        } catch {
            report(error)
        }
        refreshMind()
    }

    /// The onboarding answers, for screens that echo them back.
    func userProfile() -> UserProfile? {
        guard let store else { return nil }
        do { return try store.profile() } catch { report(error); return nil }
    }

    // MARK: - Events

    /// Records something the person did, then refreshes the Mind shortly after -- coalesced, so
    /// adding ten videos to a playlist rebuilds it once.
    func recordMind(_ event: MindEvent) {
        guard let store else { return }
        do {
            try store.recordMindEvent(event)
        } catch {
            report(error)
            return
        }
        scheduleMindRefresh()
    }

    /// Records a `saved` event for each of these just-inserted single saves.
    func recordSaves(_ items: [Item]) {
        guard let store, !items.isEmpty else { return }
        do {
            for item in items {
                guard let id = try store.itemID(forURL: item.url) else { continue }
                try store.recordMindEvent(MindEvent(kind: .saved, at: item.savedAt, itemID: id))
            }
        } catch {
            report(error)
        }
        scheduleMindRefresh()
    }

    func scheduleMindRefresh() {
        mindRefresh?.cancel()
        mindRefresh = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            self?.refreshMind()
        }
    }

    // MARK: - Evidence

    private func settleOpenBets(_ bets: [Bet], in store: QuokkaStore) throws -> [Bet] {
        guard let oldest = bets.filter({ $0.status == .open }).map(\.madeAt).min() else { return bets }
        let events = try store.mindEvents(since: oldest)

        var items: [Int64: Item] = [:]
        var hooks: [Int64: Set<Breakdown.HookKind>] = [:]
        for id in Set(events.filter { $0.kind == .saved }.compactMap(\.itemID)) {
            if let item = try store.item(id: id) { items[id] = item }
            if let breakdown = breakdown(forItem: id) { hooks[id] = Set(breakdown.hook.kinds) }
        }

        let evidence = MindBets.Evidence(events: events, items: items, hooks: hooks)
        let settled = bets.map { MindBets.settle($0, with: evidence) }
        try store.saveBets(zip(bets, settled).filter { $0 != $1 }.map(\.1))
        return settled
    }

    /// The newest single saves. Topped up from share-sheet rows already in the library, so a
    /// person who saved plenty before the Mind existed is not treated as brand new.
    private func recentSavesForMind(_ store: QuokkaStore) throws -> [Item] {
        var saves = try store.recentlySavedItems(limit: MindBets.window)
        guard saves.count < MindBets.window else { return saves }
        let known = Set(saves.compactMap(\.id))
        let earlier = try store.page(limit: MindBets.window * 5).items
            .filter { $0.origin == .shareSheet && !known.contains($0.id ?? -1) }
        saves += earlier.prefix(MindBets.window - saves.count)
        return saves
    }

    private func recentHooksForMind() -> [Set<Breakdown.HookKind>] {
        transcribedItems(limit: MindBets.window).compactMap { item in
            item.id.flatMap(breakdown(forItem:)).map { Set($0.hook.kinds) }
        }
    }

    private func moveLegacyNotMe(into store: QuokkaStore) throws {
        let defaults = UserDefaults.standard
        guard let ids = defaults.stringArray(forKey: Self.legacyNotMeKey) else { return }
        for id in ids { try store.recordMindEvent(MindEvent(kind: .notMe, subject: id)) }
        defaults.removeObject(forKey: Self.legacyNotMeKey)
    }
}
