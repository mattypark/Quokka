import Testing
import Foundation
@testable import QuokkaEngine

/// Feedback said against the person's own saves. These pin that it speaks only from counts,
/// says nothing while there are too few, and calls out breaks from habit rather than echoes.
struct PatternFeedbackTests {

    private func breakdown(_ lines: [String], seconds: Double = 2) -> Breakdown {
        let segments = lines.enumerated().map { Transcript.Segment(text: $1, start: Double($0) * seconds, duration: seconds) }
        return Breakdown.analyze(Transcript(text: lines.joined(separator: " "), segments: segments, source: .sharedFile))!
    }

    /// Three saves that warn you off something and never ask for anything.
    private var profile: TasteProfile {
        TasteProfile.build(items: [], breakdowns: [
            breakdown(["Stop filming like this.", "Face the window instead.", "That is all."]),
            breakdown(["Never post at noon.", "Wait until the evening.", "That is the trick."]),
            breakdown(["Don't buy a new camera.", "Use the phone you have.", "It works."]),
        ])
    }

    @Test("An early profile gets no comparisons at all")
    func silentWhileEarly() {
        let early = TasteProfile.build(items: [], breakdowns: [breakdown(["Stop.", "Go."])])
        #expect(PatternFeedback.notes(for: breakdown(["Why does this work?", "Nobody knows."]), against: early).isEmpty)
    }

    @Test("A video that opens like the person's saves says so, with the count")
    func usualHook() {
        let notes = PatternFeedback.notes(for: breakdown(["Stop editing like that.", "Cut on the beat.", "Done."]), against: profile)
        #expect(notes.first == PatternNote(
            id: "hook.usual",
            sentence: "Opens the way you like — 3 of the 3 you broke down warn you off something."))
    }

    @Test("A different opening is named against the usual one")
    func differentHook() {
        let notes = PatternFeedback.notes(for: breakdown(["Why does nobody light like this?", "Turn around.", "Done."]), against: profile)
        #expect(notes.first?.id == "hook.different")
        #expect(notes.first?.sentence.hasPrefix("A different opening from your usual: it asks a question, where 3 of the 3") == true)
    }

    @Test("Pace is compared with the person's median, either way")
    func paceAgainstMedian() {
        let fast = breakdown([
            "Stop doing this one thing every creator keeps doing.",
            "Turn the camera around and talk to the lens instead.",
            "That is the whole trick right there for you today.",
        ], seconds: 1)
        #expect(PatternFeedback.notes(for: fast, against: profile).contains { $0.id == "pace.faster" })

        let slow = breakdown(["Stop.", "Wait.", "Breathe."], seconds: 6)
        #expect(PatternFeedback.notes(for: slow, against: profile).contains { $0.id == "pace.slower" })
    }

    @Test("Doing what the person's saves rarely do is called out, ahead of anything skipped")
    func rareCheckPassed() {
        let asks = breakdown(["Stop filming vertical.", "Turn the phone.", "Follow for more."])
        let checks = PatternFeedback.checkNotes(asks, profile)
        #expect(checks.first?.sentence == "It does what most of your saves don’t: “Ends with an ask” — only 0 of 3 do.")
        #expect(PatternFeedback.notes(for: asks, against: profile).contains { $0.id == "check.rare.ask" })
    }

    @Test("A pace near the person's own is not worth a sentence")
    func usualPaceIsQuiet() {
        let usual = breakdown(["Stop filming like that.", "Face the light instead.", "That is all."])
        #expect(!PatternFeedback.notes(for: usual, against: profile).contains { $0.id.hasPrefix("pace") })
    }

    @Test("Skipping what the person's saves usually do is called out")
    func usualCheckMissed() {
        let asking = TasteProfile.build(items: [], breakdowns: [
            breakdown(["Stop filming like this.", "Face the window.", "Follow for more."]),
            breakdown(["Never post at noon.", "Wait.", "Comment your time."]),
            breakdown(["Don't buy a camera.", "Use your phone.", "Save this for later."]),
        ])
        let checks = PatternFeedback.checkNotes(breakdown(["Stop scrolling.", "Look up.", "That is it."]), asking)
        #expect(checks.contains { $0.sentence == "It skips “Ends with an ask”, which 3 of your 3 saves do." })
    }

    @Test("Never more than three notes")
    func capped() {
        let video = breakdown(["Why does this keep working on every platform?", "Nobody knows.", "Follow for more."], seconds: 1)
        #expect(PatternFeedback.notes(for: video, against: profile).count <= PatternFeedback.maximumNotes)
    }
}
