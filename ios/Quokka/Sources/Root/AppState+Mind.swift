import Foundation
import QuokkaEngine

/// The Mind, as the views read it (`docs/CONTRACTS.md` §3).
///
/// Stub stage: reads come from `TasteProfile`, the only bet is the first one made from the
/// onboarding answers, and "not me" is kept in one defaults key. Mind v1 moves bets and
/// corrections into `mind_bet` / `mind_event` and settles bets on in-app events; the shape the
/// views read does not change.
@MainActor
extension AppState {

    private static let notMeKey = "quokkaMindNotMe"

    /// Rebuilds `mind`. Called on launch, every foreground, and when a transcript lands.
    func refreshMind() {
        guard store != nil else {
            mind = nil
            return
        }
        let bets = userProfile().map {
            CreativeMind.firstBets(from: $0.selections, now: $0.onboardedAt ?? Date())
        } ?? []
        mind = CreativeMind.build(profile: tasteProfile(), bets: bets, withdrawn: withdrawnFromMind)
    }

    /// Withdraws a read or a bet. The person knows themselves better than a count does, so this
    /// is remembered and becomes evidence, rather than just hiding a row.
    func notMe(_ readOrBetID: String) {
        var withdrawn = withdrawnFromMind
        withdrawn.insert(readOrBetID)
        UserDefaults.standard.set(Array(withdrawn).sorted(), forKey: Self.notMeKey)
        refreshMind()
    }

    private var withdrawnFromMind: Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: Self.notMeKey) ?? [])
    }

    /// The onboarding answers, for screens that echo them back.
    func userProfile() -> UserProfile? {
        guard let store else { return nil }
        do { return try store.profile() } catch { report(error); return nil }
    }
}
