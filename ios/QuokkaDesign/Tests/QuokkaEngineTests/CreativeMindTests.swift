import Testing
import Foundation
@testable import QuokkaEngine

/// The Mind commits to bets and keeps its record. These pin the parts a person would catch it
/// lying about: a first bet that ignores what they said, a "not me" that does not stick, a
/// lost bet that quietly vanishes, and confidence it has not earned.
struct CreativeMindTests {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }()

    private let now = Date(timeIntervalSince1970: 1_790_000_000)

    private func breakdown(_ lines: [String]) -> Breakdown {
        let segments = lines.enumerated().map { Transcript.Segment(text: $1, start: Double($0) * 2, duration: 2) }
        return Breakdown.analyze(Transcript(text: lines.joined(separator: " "), segments: segments, source: .sharedFile))!
    }

    private var warningProfile: TasteProfile {
        TasteProfile.build(items: [], breakdowns: [
            breakdown(["Stop filming like this.", "First, face the window.", "Follow for more."]),
            breakdown(["Never post at noon.", "Here is why you should wait.", "Save this for later."]),
            breakdown(["Don't buy a new camera.", "Use your phone.", "Comment what you use."]),
        ], calendar: calendar)
    }

    private func bet(_ status: Bet.Status, madeDaysAgo days: Double) -> Bet {
        Bet(claim: "claim \(status)", evidence: [], settlement: .nextSave, status: status,
            madeAt: now.addingTimeInterval(-days * 86_400))
    }

    // MARK: - First bet

    @Test("Wanting scripts bets on a script within a week, with their answers as the evidence")
    func scriptsIntent() {
        let bets = CreativeMind.firstBets(from: ["craft": ["video"], "intent": ["scripts"]], now: now)
        #expect(bets.count == 1)
        #expect(bets[0].claim == "I bet you’ll turn one of your saves into a script within 7 days.")
        #expect(bets[0].evidence == ["You make short-form video.", "You said you want scripts you can actually shoot."])
        #expect(bets[0].settlement == .within(days: 7, event: .wroteScript))
        #expect(bets[0].status == .open)
        #expect(bets[0].madeAt == now)
    }

    @Test("Each intent makes a different, settleable bet")
    func everyIntent() {
        let today = CreativeMind.firstBets(from: ["intent": ["today"]], now: now)
        #expect(today.first?.settlement == .within(days: 3, event: .wroteScript))
        let library = CreativeMind.firstBets(from: ["intent": ["library"]], now: now)
        #expect(library.first?.settlement == .within(days: 3, event: .saved))
    }

    @Test("No intent falls back to where the next save comes from")
    func platformFallback() {
        let bets = CreativeMind.firstBets(from: ["platforms": ["tiktok", "instagram"]], now: now)
        // Platform order, not set order, so the same answers always make the same bet.
        #expect(bets.first?.claim == "I bet your next save comes from TikTok.")
        #expect(bets.first?.settlement == .nextSave)
    }

    @Test("No answers, or only unknown ones, make no bet rather than a guess")
    func nothingToGoOn() {
        #expect(CreativeMind.firstBets(from: [:]).isEmpty)
        #expect(CreativeMind.firstBets(from: ["intent": ["somethingNew"], "craft": ["juggling"]]).isEmpty)
    }

    @Test("A first bet keeps its id when rebuilt, so not me sticks")
    func stableFirstBetID() {
        let a = CreativeMind.firstBets(from: ["intent": ["scripts"]], now: now)
        let b = CreativeMind.firstBets(from: ["intent": ["scripts"]], now: now.addingTimeInterval(60))
        #expect(a.first?.id == b.first?.id)
    }

    // MARK: - Building

    @Test("Reads come from the taste profile, keyed by what they observe")
    func readsFromProfile() {
        let mind = CreativeMind.build(profile: warningProfile, bets: [], calendar: calendar)
        #expect(mind.reads.first?.id == "hook.warning")
        #expect(mind.reads.first?.sentence == "3 of the 3 hooks you broke down warn you off something.")
        #expect(mind.isEarly == false)
    }

    @Test("Not me removes a read")
    func notMeRemovesRead() {
        let mind = CreativeMind.build(profile: warningProfile, bets: [], withdrawn: ["hook.warning"], calendar: calendar)
        #expect(!mind.reads.contains { $0.id == "hook.warning" })
    }

    @Test("Not me withdraws a bet but keeps it on the record")
    func notMeWithdrawsBet() {
        let open = bet(.open, madeDaysAgo: 1)
        let mind = CreativeMind.build(profile: warningProfile, bets: [open], withdrawn: [open.id.uuidString])
        #expect(mind.bets.count == 1)
        #expect(mind.bets[0].status == .withdrawn)
    }

    @Test("Won and lost are counted from the record, and lost bets stay visible")
    func trackRecord() {
        let bets = [bet(.won, madeDaysAgo: 5), bet(.lost, madeDaysAgo: 4), bet(.won, madeDaysAgo: 3), bet(.open, madeDaysAgo: 1)]
        let mind = CreativeMind.build(profile: warningProfile, bets: bets)
        #expect(mind.won == 2)
        #expect(mind.lost == 1)
        #expect(mind.bets.first?.status == .open)
        #expect(mind.bets.contains { $0.status == .lost })
    }

    @Test("An early Mind holds at most one open bet, the newest")
    func earlyCapsOpenBets() {
        let empty = TasteProfile.build(items: [], breakdowns: [])
        let older = bet(.open, madeDaysAgo: 3)
        let newer = bet(.open, madeDaysAgo: 1)
        let mind = CreativeMind.build(profile: empty, bets: [older, newer])
        #expect(mind.isEarly)
        #expect(mind.bets.filter { $0.status == .open } == [newer])
    }

    @Test("A bet survives being stored and read back, settlement and all")
    func betRoundTrip() throws {
        let original = Bet(claim: "c", evidence: ["e"], settlement: .within(days: 7, event: .usedHook), madeAt: now)
        let decoded = try JSONDecoder().decode(Bet.self, from: JSONEncoder().encode(original))
        #expect(decoded == original)
    }
}
