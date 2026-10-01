import SwiftUI

/// The dancing Quokka: the mark and its square hands, holding a phone, dancing at random.
///
/// Matthew's brief (2026-10-01): "dancing animations in the beginning … content creating,
/// like a phone … square hands instead of circles", then "just a square and his hand, holding
/// a phone". It lives in the design system rather than in onboarding so empty states and the
/// share card can use it too.
///
/// ```swift
/// QuokkaBuddy(size: 220)                                  // filming, dancing
/// QuokkaBuddy(size: 96, pose: .reading, dances: [])       // still
/// QuokkaBuddy(size: 96, pose: .scrolling, dances: [.bounce])  // bobs while you pick
/// QuokkaBuddy(size: 220, build: .limbs)                   // the B side of the A/B test
/// ```
///
/// The figure fills a square `size` on a side. Under Reduce Motion it holds its pose: no
/// dance, no blink, no scrolling, and a change of pose is a cut rather than a glide.
public struct QuokkaBuddy: View {
    var size: CGFloat
    var pose: BuddyPose
    var dances: Set<BuddyMove>
    var style: QuokkaMark.Style
    var build: BuddyBuild

    public init(size: CGFloat = 200,
                pose: BuddyPose = .filming,
                dances: Set<BuddyMove> = Set(BuddyMove.allCases),
                style: QuokkaMark.Style = .line(Label.onSky),
                build: BuddyBuild = .hands) {
        self.size = size
        self.pose = pose
        self.dances = dances
        self.style = style
        self.build = build
    }

    /// The move in progress and when it started. Nil between moves, when nothing has to redraw.
    @State private var beat: Beat?
    @State private var shut = false
    /// The clock the scrolling thumb runs on.
    @State private var since = Date.now

    private struct Beat {
        let move: BuddyMove
        let start: Date
    }

    public var body: some View {
        // The timeline only ticks while something is actually moving, so a Quokka standing
        // between moves costs nothing.
        TimelineView(.animation(paused: !isMoving)) { context in
            BuddyFigure(base: pose.rig,
                        offset: offset(at: context.date),
                        openness: shut ? 0.12 : 1,
                        style: style,
                        build: build)
        }
        .frame(width: size, height: size)
        .animation(Motion.respecting(.spring(response: 0.45, dampingFraction: 0.72)), value: pose)
        .accessibilityElement()
        .accessibilityLabel(pose.accessibilityLabel)
        .accessibilityAddTraits(.isImage)
        .task(id: dances) { await dance() }
        .task { await blink() }
    }

    private var scrolls: Bool { pose == .scrolling && !Motion.reduced }

    private var isMoving: Bool { beat != nil || scrolls }

    private func offset(at date: Date) -> BuddyRig {
        var offset = beat.map { $0.move.offset(at: date.timeIntervalSince($0.start)) } ?? .zero
        if scrolls {
            offset.scroll = Self.scrolled(after: date.timeIntervalSince(since))
        }
        return offset
    }

    /// A thumb flick every so often: two lines go by quickly, then it reads for a moment.
    private static func scrolled(after elapsed: TimeInterval) -> CGFloat {
        let every = 1.4
        let flick = 0.35
        let linesPerFlick: CGFloat = 2
        let pitch: CGFloat = 0.0627 * 2.4
        let flicks = (elapsed / every).rounded(.down)
        let into = min(elapsed.truncatingRemainder(dividingBy: every) / flick, 1)
        let eased = 1 - pow(1 - into, 3)
        return (CGFloat(flicks) + CGFloat(eased)) * linesPerFlick * pitch
    }

    private func dance() async {
        defer { beat = nil }
        guard !dances.isEmpty, !Motion.reduced else { return }
        var generator = SystemRandomNumberGenerator()
        var last: BuddyMove?
        var gap = BuddyMove.firstGap
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(Double.random(in: gap)))
            guard !Task.isCancelled,
                  let move = BuddyMove.next(after: last, from: dances, using: &generator)
            else { return }
            beat = Beat(move: move, start: .now)
            try? await Task.sleep(for: .seconds(move.duration))
            beat = nil
            last = move
            gap = BuddyMove.gap
        }
    }

    /// The mark's blink, on the mark's cadence, so the two never feel like different creatures.
    private func blink() async {
        guard !Motion.reduced else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(Double.random(in: 2.8...5.5)))
            withAnimation(.easeIn(duration: 0.07)) { shut = true }
            try? await Task.sleep(for: .milliseconds(120))
            withAnimation(.easeOut(duration: 0.11)) { shut = false }
        }
    }
}

#Preview("Dancing") {
    QuokkaBuddy(size: 300)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SkyBackground().ignoresSafeArea())
}

#Preview("Poses") {
    LazyVGrid(columns: [GridItem(), GridItem()]) {
        ForEach(BuddyPose.allCases, id: \.self) { pose in
            QuokkaBuddy(size: 160, pose: pose, dances: [])
        }
    }
    .padding()
    .background(SkyBackground().ignoresSafeArea())
}

#Preview("A and B") {
    HStack {
        QuokkaBuddy(size: 170)
        QuokkaBuddy(size: 170, build: .limbs)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(SkyBackground().ignoresSafeArea())
}
