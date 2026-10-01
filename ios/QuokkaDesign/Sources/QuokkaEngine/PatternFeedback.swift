import Foundation

/// One sentence about a video, said against what this person usually saves.
public struct PatternNote: Identifiable, Sendable, Equatable {
    /// Stable per kind of note, e.g. `pace.faster`, so a screen can animate or dismiss it.
    public let id: String
    public let sentence: String
}

/// Automatic feedback phrased against the person's own pattern (`docs/MIND.md` §3).
///
/// A breakdown on its own says what a video does; this says how that compares with what *you*
/// keep saving -- "faster than you usually save" rather than "fast". Rules over `Breakdown` and
/// `TasteProfile`, every sentence a count. Silent while the profile is early: comparing one video
/// with two others is noise, and saying nothing beats saying something made up.
public enum PatternFeedback {

    /// How far a pace has to sit from the person's median before it is called different.
    public static let paceTolerance = 0.15
    public static let maximumNotes = 3

    public static func notes(for breakdown: Breakdown, against profile: TasteProfile) -> [PatternNote] {
        guard !profile.isEarly else { return [] }
        var out: [PatternNote] = []

        if let note = hookNote(breakdown, profile) { out.append(note) }
        if let note = paceNote(breakdown, profile) { out.append(note) }
        out += checkNotes(breakdown, profile)

        return Array(out.prefix(maximumNotes))
    }

    private static func hookNote(_ breakdown: Breakdown, _ profile: TasteProfile) -> PatternNote? {
        guard let top = profile.hooks.first, top.count >= TasteProfile.breakdownsToMatter,
              !breakdown.hook.kinds.isEmpty
        else { return nil }
        let usual = "\(top.count) of the \(profile.breakdowns) you broke down \(TasteProfile.verb(for: top.kind))"
        if breakdown.hook.kinds.contains(top.kind) {
            return PatternNote(id: "hook.usual", sentence: "Opens the way you like — \(usual).")
        }
        let this = breakdown.hook.kinds[0].label.lowercased()
        return PatternNote(id: "hook.different", sentence: "A different opening from your usual: it \(this), where \(usual).")
    }

    private static func paceNote(_ breakdown: Breakdown, _ profile: TasteProfile) -> PatternNote? {
        guard let pace = breakdown.pacing.wordsPerMinute, let usual = profile.medianPace, usual > 0 else {
            return nil
        }
        let ratio = Double(pace) / Double(usual)
        if ratio >= 1 + paceTolerance {
            return PatternNote(
                id: "pace.faster",
                sentence: "Faster than you usually save: \(pace) words a minute against your \(usual).")
        }
        if ratio <= 1 - paceTolerance {
            return PatternNote(
                id: "pace.slower",
                sentence: "Slower than you usually save: \(pace) words a minute against your \(usual).")
        }
        // Inside the tolerance it is the person's usual pace, and agreement is not news.
        return nil
    }

    /// Where this video breaks from the person's habit: a check their saves usually pass that it
    /// fails, or one they usually fail that it passes. Agreement is not news, so it is not said.
    ///
    /// Something the person's saves rarely manage comes before something this video skips --
    /// it is the more useful surprise -- and within each, the stronger habit first.
    static func checkNotes(_ breakdown: Breakdown, _ profile: TasteProfile) -> [PatternNote] {
        let rates = Dictionary(profile.checks.map { ($0.title, $0) }, uniquingKeysWith: { first, _ in first })
        var rare: [(strength: Double, note: PatternNote)] = []
        var missing: [(strength: Double, note: PatternNote)] = []
        for check in breakdown.checks {
            guard let rate = rates[check.title], rate.of >= TasteProfile.breakdownsToMatter else { continue }
            if check.passed && rate.rate <= 0.4 {
                rare.append((1 - rate.rate, PatternNote(
                    id: "check.rare.\(check.id)",
                    sentence: "It does what most of your saves don’t: “\(check.title)” — only \(rate.passed) of \(rate.of) do.")))
            } else if !check.passed && rate.rate >= 0.6 {
                missing.append((rate.rate, PatternNote(
                    id: "check.missing.\(check.id)",
                    sentence: "It skips “\(check.title)”, which \(rate.passed) of your \(rate.of) saves do.")))
            }
        }
        return strongestFirst(rare) + strongestFirst(missing)
    }

    /// Strongest habit first; equal ones keep the breakdown's own check order, which `sorted`
    /// does not promise on its own.
    private static func strongestFirst(_ notes: [(strength: Double, note: PatternNote)]) -> [PatternNote] {
        notes.enumerated()
            .sorted { a, b in
                a.element.strength != b.element.strength ? a.element.strength > b.element.strength : a.offset < b.offset
            }
            .map(\.element.note)
    }
}
