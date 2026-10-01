import Testing
import Foundation
@testable import QuokkaEngine

/// A bet is only worth showing if it can come out wrong. These pin how each kind is decided,
/// that misses count as misses, and that the Mind needs more evidence after it has been wrong.
struct MindBetsTests {

    private let t0 = Date(timeIntervalSince1970: 1_790_000_000)
    private func days(_ n: Double) -> Date { t0.addingTimeInterval(n * 86_400) }

    private func item(_ id: Int64, _ platform: Platform = .tiktok, author: String? = nil) -> Item {
        var item = Item(url: "https://example.com/\(id)", platform: platform, author: author, origin: .shareSheet)
        item.id = id
        return item
    }

    private func saved(_ id: Int64, at date: Date) -> MindEvent {
        MindEvent(kind: .saved, at: date, itemID: id)
    }

    // MARK: - Within

    @Test("A within bet wins on its event inside the window")
    func withinWins() {
        let bet = Bet(claim: "c", evidence: [], settlement: .within(days: 7, event: .wroteScript), madeAt: t0)
        let settled = MindBets.settle(bet, with: .init(events: [MindEvent(kind: .wroteScript, at: days(2))], now: days(3)))
        #expect(settled.status == .won)
        #expect(settled.settledAt == days(2))
    }

    @Test("A within bet whose window closes without the event is lost, not expired")
    func withinLoses() {
        let bet = Bet(claim: "c", evidence: [], settlement: .within(days: 3, event: .wroteScript), madeAt: t0)
        let late = MindEvent(kind: .wroteScript, at: days(5))
        let settled = MindBets.settle(bet, with: .init(events: [late], now: days(6)))
        #expect(settled.status == .lost)
        #expect(settled.settledAt == days(3))
    }

    @Test("A within bet stays open while its window is open, and ignores events before it")
    func withinOpen() {
        let bet = Bet(claim: "c", evidence: [], settlement: .within(days: 7, event: .saved), madeAt: t0)
        let before = MindEvent(kind: .saved, at: days(-1))
        #expect(MindBets.settle(bet, with: .init(events: [before], now: days(2))).status == .open)
    }

    // MARK: - Next save

    @Test("A platform bet is decided by the first save after it, right or wrong")
    func platformBet() {
        let bet = Bet(claim: "c", evidence: [], settlement: .nextSave, prediction: .savesFrom(.tiktok), madeAt: t0)
        let evidence = MindBets.Evidence(
            events: [saved(2, at: days(2)), saved(1, at: days(1))],
            items: [1: item(1, .instagram), 2: item(2, .tiktok)],
            now: days(3))
        let settled = MindBets.settle(bet, with: evidence)
        #expect(settled.status == .lost)
        #expect(settled.settledAt == days(1))
    }

    @Test("A creator bet matches the author regardless of case")
    func creatorBet() {
        let bet = Bet(claim: "c", evidence: [], settlement: .nextSave, prediction: .savesCreator("MrBeast"), madeAt: t0)
        let evidence = MindBets.Evidence(events: [saved(1, at: days(1))], items: [1: item(1, author: "mrbeast")], now: days(1))
        #expect(MindBets.settle(bet, with: evidence).status == .won)
    }

    @Test("A hook bet waits for the save's breakdown, then decides")
    func hookBetWaits() {
        let bet = Bet(claim: "c", evidence: [], settlement: .nextSave, prediction: .opensWith(.question), madeAt: t0)
        let waiting = MindBets.Evidence(events: [saved(1, at: days(1))], items: [1: item(1)], now: days(2))
        #expect(MindBets.settle(bet, with: waiting).status == .open)

        var decided = waiting
        decided.hooks = [1: [.question, .you]]
        #expect(MindBets.settle(bet, with: decided).status == .won)
    }

    @Test("A hook bet whose save never gets words expires rather than counting as a miss")
    func hookBetExpires() {
        let bet = Bet(claim: "c", evidence: [], settlement: .nextSave, prediction: .opensWith(.question), madeAt: t0)
        let evidence = MindBets.Evidence(events: [saved(1, at: days(1))], items: [1: item(1)], now: days(10))
        #expect(MindBets.settle(bet, with: evidence).status == .expired)
    }

    @Test("A next-save bet with no save for a month expires")
    func nextSaveExpires() {
        let bet = Bet(claim: "c", evidence: [], settlement: .nextSave, prediction: .savesFrom(.tiktok), madeAt: t0)
        #expect(MindBets.settle(bet, with: .init(events: [], now: days(29))).status == .open)
        #expect(MindBets.settle(bet, with: .init(events: [], now: days(31))).status == .expired)
    }

    @Test("A settled bet is never re-decided")
    func settledIsFinal() {
        let bet = Bet(claim: "c", evidence: [], settlement: .within(days: 1, event: .saved), status: .won, madeAt: t0, settledAt: t0)
        #expect(MindBets.settle(bet, with: .init(events: [], now: days(9))) == bet)
    }

    // MARK: - Proposing

    private var tiktokHeavy: [Item] {
        (1...12).map { item(Int64($0), $0 <= 9 ? .tiktok : .youtube) }
    }

    @Test("Nine of twelve from one platform makes a platform bet, with the count as evidence")
    func proposesPlatformBet() {
        let bets = MindBets.propose(recentSaves: tiktokHeavy, recentHooks: [], record: [], isEarly: false, now: t0)
        #expect(bets.count == 1)
        #expect(bets[0].claim == "I bet your next save comes from TikTok.")
        #expect(bets[0].evidence == ["9 of your last 12 saves did."])
        #expect(bets[0].prediction == .savesFrom(.tiktok))
    }

    @Test("A hook pattern leads, and one open bet per area")
    func hookFirstOnePerArea() {
        let hooks: [Set<Breakdown.HookKind>] = [[.question], [.question], [.number], [.question]]
        let bets = MindBets.propose(recentSaves: tiktokHeavy, recentHooks: hooks, record: [], isEarly: false, now: t0)
        #expect(bets.map(\.area) == [.hook, .platform])
        #expect(bets[0].claim == "I bet the next video you save opens on a question.")

        let again = MindBets.propose(recentSaves: tiktokHeavy, recentHooks: hooks, record: bets, isEarly: false, now: t0)
        #expect(again.isEmpty)
    }

    @Test("An early Mind proposes nothing while its one bet is open")
    func earlyCap() {
        let first = CreativeMind.firstBets(from: ["intent": ["scripts"]], now: t0)
        #expect(MindBets.propose(recentSaves: tiktokHeavy, recentHooks: [], record: first, isEarly: true).isEmpty)
    }

    @Test("Too few saves, or no clear pattern, makes no bet")
    func noPattern() {
        #expect(MindBets.propose(recentSaves: Array(tiktokHeavy.prefix(4)), recentHooks: [], record: [], isEarly: false).isEmpty)
        let even = (1...12).map { item(Int64($0), [Platform.tiktok, .youtube, .instagram][$0 % 3]) }
        #expect(MindBets.propose(recentSaves: even, recentHooks: [], record: [], isEarly: false).isEmpty)
    }

    @Test("Each recent miss in an area raises the bar there, and only there")
    func missesRaiseThreshold() {
        let lost = Bet(claim: "c", evidence: [], settlement: .nextSave, prediction: .savesFrom(.tiktok),
                       status: .lost, madeAt: t0, settledAt: days(1))
        let withdrawn = Bet(claim: "c", evidence: [], settlement: .nextSave, prediction: .savesFrom(.youtube),
                            status: .withdrawn, madeAt: t0, settledAt: days(2))
        #expect(MindBets.threshold(base: 0.6, area: .platform, record: [lost, withdrawn]) == 0.8)
        #expect(MindBets.threshold(base: 0.5, area: .hook, record: [lost, withdrawn]) == 0.5)

        // 9 of 12 is 0.75: enough at 0.6, not after two misses.
        #expect(MindBets.propose(recentSaves: tiktokHeavy, recentHooks: [], record: [lost, withdrawn], isEarly: false).isEmpty)
    }

    @Test("A claim the person withdrew is never proposed again, though another area still is")
    func withdrawnClaimStaysWithdrawn() {
        let refused = Bet(claim: "c", evidence: [], settlement: .nextSave, prediction: .savesFrom(.tiktok),
                          status: .withdrawn, madeAt: t0, settledAt: t0)
        let hooks: [Set<Breakdown.HookKind>] = [[.question], [.question], [.question]]
        let bets = MindBets.propose(recentSaves: tiktokHeavy, recentHooks: hooks, record: [refused], isEarly: false)
        #expect(bets.map(\.prediction) == [.opensWith(.question)])
    }

    @Test("A stored bet keeps its prediction")
    func predictionRoundTrip() throws {
        let bet = Bet(claim: "c", evidence: [], settlement: .nextSave, prediction: .opensWith(.story), madeAt: t0)
        #expect(try JSONDecoder().decode(Bet.self, from: JSONEncoder().encode(bet)) == bet)
    }

    @Test("A bet stored before predictions existed still decodes")
    func oldBetDecodes() throws {
        let original = Bet(claim: "c", evidence: [], settlement: .within(days: 7, event: .wroteScript), madeAt: t0)
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(original)) as! [String: Any]
        json.removeValue(forKey: "prediction")
        let decoded = try JSONDecoder().decode(Bet.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(decoded == original)
    }
}
