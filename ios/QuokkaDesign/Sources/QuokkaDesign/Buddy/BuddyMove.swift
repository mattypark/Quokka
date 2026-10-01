import SwiftUI

/// The dances, each a timeline of offsets laid over whatever pose the Quokka is in.
///
/// Every timeline starts and ends at `.zero`, so a move always hands the figure back exactly
/// where it found it and the next one can start from anywhere. Moves use the free arm and the
/// legs; the phone hand keeps doing its job, which is what makes it read as dancing *while*
/// making content rather than putting the phone down to dance.
public enum BuddyMove: String, CaseIterable, Sendable {
    case bounce
    case twoStep
    case armPump
    case flip
    case wave

    /// Where the move has got to `time` seconds in. Past the end it is `.zero` again.
    @MainActor
    public func offset(at time: TimeInterval) -> BuddyRig {
        guard time < duration else { return .zero }
        return timeline.value(time: max(time, 0))
    }

    @MainActor
    public var duration: TimeInterval { timeline.duration }

    /// The next move: any of `moves` except the one just danced, so nothing repeats back to
    /// back. Nil when there is nothing to dance.
    public static func next<G: RandomNumberGenerator>(
        after last: BuddyMove?, from moves: Set<BuddyMove>, using generator: inout G
    ) -> BuddyMove? {
        let fresh = moves.subtracting(last.map { [$0] } ?? [])
        let pool = fresh.isEmpty ? moves : fresh
        // Sorted first, so the same generator always gives the same choice: a Set's order is
        // not stable between runs.
        return pool.sorted { $0.rawValue < $1.rawValue }.randomElement(using: &generator)
    }

    /// The pause between moves, uneven on purpose like the blink, so the loop never feels like
    /// a loop. The first move comes quickly: the dance is the first impression.
    public static let gap: ClosedRange<Double> = 0.25...1.4
    public static let firstGap: ClosedRange<Double> = 0.2...0.6

    @MainActor
    private var timeline: KeyframeTimeline<BuddyRig> {
        switch self {
        case .bounce: Self.bounceTimeline
        case .twoStep: Self.twoStepTimeline
        case .armPump: Self.armPumpTimeline
        case .flip: Self.flipTimeline
        case .wave: Self.waveTimeline
        }
    }

    // MARK: The moves

    /// Crouch, jump, land, a smaller jump, land. Knees spread on each crouch and the free arm
    /// flies up on the first jump.
    @MainActor
    private static let bounceTimeline = KeyframeTimeline(initialValue: BuddyRig.zero) {
        KeyframeTrack(\.lift) {
            CubicKeyframe(0, duration: 0.12)
            CubicKeyframe(-0.18, duration: 0.18)
            CubicKeyframe(0, duration: 0.16)
            CubicKeyframe(0, duration: 0.08)
            CubicKeyframe(-0.12, duration: 0.18)
            CubicKeyframe(0, duration: 0.16)
            CubicKeyframe(0, duration: 0.24)
        }
        KeyframeTrack(\.squash) {
            CubicKeyframe(-0.10, duration: 0.12)
            CubicKeyframe(0.06, duration: 0.18)
            CubicKeyframe(0, duration: 0.16)
            CubicKeyframe(-0.08, duration: 0.08)
            CubicKeyframe(0.04, duration: 0.18)
            CubicKeyframe(0, duration: 0.16)
            CubicKeyframe(-0.05, duration: 0.08)
            CubicKeyframe(0, duration: 0.16)
        }
        // Both legs crouch together, so the same keyframes drive each side.
        KeyframeTrack(\.freeHip) { keys(bounceHips) }
        KeyframeTrack(\.phoneHip) { keys(bounceHips) }
        KeyframeTrack(\.freeKnee) { keys(bounceKnees) }
        KeyframeTrack(\.phoneKnee) { keys(bounceKnees) }
        KeyframeTrack(\.freeShoulder) {
            CubicKeyframe(0, duration: 0.12)
            CubicKeyframe(80, duration: 0.18)
            CubicKeyframe(20, duration: 0.24)
            CubicKeyframe(60, duration: 0.18)
            CubicKeyframe(0, duration: 0.4)
        }
        KeyframeTrack(\.freeElbow) {
            CubicKeyframe(0, duration: 0.12)
            CubicKeyframe(85, duration: 0.18)
            CubicKeyframe(30, duration: 0.24)
            CubicKeyframe(70, duration: 0.18)
            CubicKeyframe(0, duration: 0.4)
        }
    }

    /// Side to side on the beat, lifting the opposite foot each time, leaning into it.
    @MainActor
    private static let twoStepTimeline = KeyframeTimeline(initialValue: BuddyRig.zero) {
        // Eight 0.2s counts. Left on 1 and 5, right on 3 and 7, back to the middle between.
        KeyframeTrack(\.sway) { beats([-0.07, 0, 0.07, 0, -0.07, 0, 0.07, 0]) }
        KeyframeTrack(\.tilt) { beats([-5, 0, 5, 0, -5, 0, 5, 0]) }
        KeyframeTrack(\.lift) { beats([-0.03, 0, -0.03, 0, -0.03, 0, -0.03, 0]) }
        KeyframeTrack(\.phoneHip) { beats([12, 0, 0, 0, 12, 0, 0, 0]) }
        KeyframeTrack(\.phoneKnee) { beats([45, 0, 0, 0, 45, 0, 0, 0]) }
        KeyframeTrack(\.freeHip) { beats([0, 0, 12, 0, 0, 0, 12, 0]) }
        KeyframeTrack(\.freeKnee) { beats([0, 0, 45, 0, 0, 0, 45, 0]) }
    }

    /// The free fist punched up three times, a bob on each.
    @MainActor
    private static let armPumpTimeline = KeyframeTimeline(initialValue: BuddyRig.zero) {
        KeyframeTrack(\.freeShoulder) {
            CubicKeyframe(115, duration: 0.18)
            CubicKeyframe(60, duration: 0.16)
            CubicKeyframe(115, duration: 0.16)
            CubicKeyframe(60, duration: 0.16)
            CubicKeyframe(115, duration: 0.16)
            CubicKeyframe(0, duration: 0.38)
        }
        KeyframeTrack(\.freeElbow) {
            CubicKeyframe(100, duration: 0.18)
            CubicKeyframe(60, duration: 0.16)
            CubicKeyframe(100, duration: 0.16)
            CubicKeyframe(60, duration: 0.16)
            CubicKeyframe(100, duration: 0.16)
            CubicKeyframe(0, duration: 0.38)
        }
        KeyframeTrack(\.lift) {
            CubicKeyframe(-0.04, duration: 0.18)
            CubicKeyframe(0, duration: 0.16)
            CubicKeyframe(-0.04, duration: 0.16)
            CubicKeyframe(0, duration: 0.16)
            CubicKeyframe(-0.04, duration: 0.16)
            CubicKeyframe(0, duration: 0.38)
        }
        KeyframeTrack(\.tilt) {
            CubicKeyframe(-5, duration: 0.18)
            CubicKeyframe(-5, duration: 0.64)
            CubicKeyframe(0, duration: 0.38)
        }
    }

    /// A hop and a turn all the way round (the width scales through zero), a beat facing the
    /// other way with the phone in the other hand, then a hop back.
    @MainActor
    private static let flipTimeline = KeyframeTimeline(initialValue: BuddyRig.zero) {
        // Linear with an ease rather than cubic: a cubic through the hold overshoots past 1,
        // and past 1 the square comes out wider than it is tall.
        KeyframeTrack(\.turn) {
            LinearKeyframe(0, duration: 0.1)
            LinearKeyframe(1, duration: 0.32, timingCurve: .easeInOut)
            LinearKeyframe(1, duration: 0.4)
            LinearKeyframe(0, duration: 0.32, timingCurve: .easeInOut)
            LinearKeyframe(0, duration: 0.16)
        }
        KeyframeTrack(\.lift) {
            CubicKeyframe(0, duration: 0.1)
            CubicKeyframe(-0.14, duration: 0.16)
            CubicKeyframe(0, duration: 0.16)
            CubicKeyframe(0, duration: 0.4)
            CubicKeyframe(-0.14, duration: 0.16)
            CubicKeyframe(0, duration: 0.16)
            CubicKeyframe(0, duration: 0.16)
        }
        KeyframeTrack(\.squash) {
            CubicKeyframe(-0.07, duration: 0.1)
            CubicKeyframe(0.05, duration: 0.16)
            CubicKeyframe(0, duration: 0.16)
            CubicKeyframe(0, duration: 0.4)
            CubicKeyframe(0.05, duration: 0.16)
            CubicKeyframe(0, duration: 0.16)
            CubicKeyframe(0, duration: 0.16)
        }
    }

    /// The free hand up high, waving from the elbow, eyes turned to you.
    @MainActor
    private static let waveTimeline = KeyframeTimeline(initialValue: BuddyRig.zero) {
        KeyframeTrack(\.freeShoulder) {
            CubicKeyframe(110, duration: 0.22)
            CubicKeyframe(110, duration: 1.0)
            CubicKeyframe(0, duration: 0.28)
        }
        KeyframeTrack(\.freeElbow) {
            CubicKeyframe(100, duration: 0.22)
            CubicKeyframe(70, duration: 0.2)
            CubicKeyframe(115, duration: 0.2)
            CubicKeyframe(70, duration: 0.2)
            CubicKeyframe(115, duration: 0.2)
            CubicKeyframe(100, duration: 0.2)
            CubicKeyframe(0, duration: 0.28)
        }
        KeyframeTrack(\.tilt) {
            CubicKeyframe(-4, duration: 0.22)
            CubicKeyframe(-4, duration: 1.0)
            CubicKeyframe(0, duration: 0.28)
        }
        KeyframeTrack(\.lookX) {
            CubicKeyframe(-0.6, duration: 0.22)
            CubicKeyframe(-0.6, duration: 1.0)
            CubicKeyframe(0, duration: 0.28)
        }
        KeyframeTrack(\.lookY) {
            CubicKeyframe(0.5, duration: 0.22)
            CubicKeyframe(0.5, duration: 1.0)
            CubicKeyframe(0, duration: 0.28)
        }
    }

    private static let bounceHips: [(CGFloat, TimeInterval)] = [
        (18, 0.12), (0, 0.18), (0, 0.16), (14, 0.08), (0, 0.18), (0, 0.16), (8, 0.08), (0, 0.16)
    ]
    private static let bounceKnees: [(CGFloat, TimeInterval)] = [
        (30, 0.12), (0, 0.18), (0, 0.16), (24, 0.08), (0, 0.18), (0, 0.16), (12, 0.08), (0, 0.16)
    ]

    /// One cubic keyframe per 0.2s count.
    private static func beats(_ values: [CGFloat]) -> some KeyframeTrackContent<CGFloat> {
        keys(values.map { ($0, 0.2) })
    }

    /// Cubic keyframes from (value, duration) pairs. A track's builder takes an array where a
    /// timeline's builder will not take a loop, so shared steps go through here.
    private static func keys(_ steps: [(CGFloat, TimeInterval)]) -> some KeyframeTrackContent<CGFloat> {
        KeyframeTrackContentBuilder<CGFloat>.buildArray(
            steps.map { CubicKeyframe($0.0, duration: $0.1) })
    }
}
