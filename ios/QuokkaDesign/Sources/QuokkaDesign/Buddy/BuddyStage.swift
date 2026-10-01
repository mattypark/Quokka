#if DEBUG
import SwiftUI

/// Contact sheets of the dancing Quokka, for screenshots.
///
/// Debug builds only. A dance can't be judged from one screenshot of a live animation, so
/// these freeze moves at chosen instants from the same keyframe timelines the live figure
/// runs on. Opened with the launch argument `-quokkaBuddyStage dance|moves|poses|live`.
public struct BuddyStage: View {
    public enum Sheet: String, CaseIterable, Sendable {
        /// A (hands only) beside B (limbs): the still pose and three frames of the dance.
        case dance
        /// A's every move at three instants.
        case moves
        /// The four poses, A beside B.
        case poses
        /// A in line beside A in filled ink.
        case ink
        /// One big A dancing for real, at the size the welcome step will use.
        case live
        /// The same for B.
        case liveLimbs
    }

    let sheet: Sheet

    public init(sheet: Sheet) {
        self.sheet = sheet
    }

    public var body: some View {
        GeometryReader { proxy in
            content(in: proxy.size)
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .padding(.horizontal, Space.gutter)
        .background(SkyBackground().ignoresSafeArea())
    }

    @ViewBuilder
    private func content(in size: CGSize) -> some View {
        switch sheet {
        case .dance: danceSheet(in: size)
        case .moves: movesSheet(in: size)
        case .poses: posesSheet(in: size)
        case .ink: inkSheet(in: size)
        case .live: liveSheet(build: .hands, in: size)
        case .liveLimbs: liveSheet(build: .limbs, in: size)
        }
    }

    // MARK: Sheets

    /// Rows of instants, the A build on the left and B on the right.
    private static let danceFrames: [(String, BuddyMove?, TimeInterval)] = [
        ("Still", nil, 0),
        ("Bounce", .bounce, 0.27),
        ("Arm pump", .armPump, 0.18),
        ("Flip", .flip, 0.36),
    ]

    private func danceSheet(in size: CGSize) -> some View {
        let rows = Self.danceFrames.count
        let figure = min((size.width - Space.base) / 2, size.height / CGFloat(rows) - 18)
        return VStack(spacing: 0) {
            HStack {
                caption("A · hands").frame(maxWidth: .infinity)
                caption("B · limbs").frame(maxWidth: .infinity)
            }
            ForEach(Self.danceFrames, id: \.0) { name, move, time in
                HStack(alignment: .top, spacing: Space.base) {
                    frozen(move: move, at: time, style: .line(Label.onSky), build: .hands, size: figure)
                    frozen(move: move, at: time, style: .line(Label.onSky), build: .limbs, size: figure)
                }
                .overlay(alignment: .topLeading) { caption(name) }
                .frame(maxHeight: .infinity)
            }
        }
    }

    /// Each move a quarter, a half and seven tenths of the way through.
    private func movesSheet(in size: CGSize) -> some View {
        let moves = BuddyMove.allCases
        let figure = min((size.width - 2 * Space.snug) / 3, size.height / CGFloat(moves.count) - 16)
        return VStack(spacing: 0) {
            ForEach(moves, id: \.self) { move in
                HStack(spacing: Space.snug) {
                    ForEach([0.25, 0.5, 0.7], id: \.self) { share in
                        frozen(move: move, at: move.duration * share, style: .line(Label.onSky),
                               build: .hands, size: figure)
                    }
                }
                .overlay(alignment: .topLeading) { caption(move.rawValue) }
                .frame(maxHeight: .infinity)
            }
        }
    }

    /// One row per pose, A on the left and B on the right.
    private func posesSheet(in size: CGSize) -> some View {
        let poses = BuddyPose.allCases
        let figure = min((size.width - Space.base) / 2, size.height / CGFloat(poses.count) - 16)
        return VStack(spacing: 0) {
            ForEach(poses, id: \.self) { pose in
                HStack(spacing: Space.base) {
                    ForEach(BuddyBuild.allCases, id: \.self) { build in
                        BuddyFigure(base: pose.rig, style: .line(Label.onSky), build: build)
                            .frame(width: figure, height: figure)
                    }
                }
                .overlay(alignment: .topLeading) { caption(pose.rawValue) }
                .frame(maxHeight: .infinity)
            }
        }
    }

    /// A in line beside A in ink, still and in two frames, for the style question.
    private func inkSheet(in size: CGSize) -> some View {
        let frames = Array(Self.danceFrames.prefix(3))
        let figure = min((size.width - Space.base) / 2, size.height / CGFloat(frames.count) - 18)
        return VStack(spacing: 0) {
            HStack {
                caption("Line").frame(maxWidth: .infinity)
                caption("Ink").frame(maxWidth: .infinity)
            }
            ForEach(frames, id: \.0) { name, move, time in
                HStack(spacing: Space.base) {
                    frozen(move: move, at: time, style: .line(Label.onSky), build: .hands, size: figure)
                    frozen(move: move, at: time, style: .ink, build: .hands, size: figure)
                }
                .overlay(alignment: .topLeading) { caption(name) }
                .frame(maxHeight: .infinity)
            }
        }
    }

    private func liveSheet(build: BuddyBuild, in size: CGSize) -> some View {
        VStack(spacing: Space.loose) {
            Spacer(minLength: 0)
            QuokkaBuddy(size: min(size.width, size.height * 0.42), build: build)
            VStack(spacing: -14) {
                Text("Break down")
                Text("any video.")
            }
            .font(Type.hand(46))
            .foregroundStyle(Label.onSky)
            Spacer(minLength: 0)
        }
    }

    // MARK: Parts

    private func frozen(move: BuddyMove?, at time: TimeInterval, style: QuokkaMark.Style,
                        build: BuddyBuild, size: CGFloat) -> some View {
        BuddyFigure(base: BuddyPose.filming.rig,
                    offset: move?.offset(at: time) ?? .zero,
                    style: style,
                    build: build)
            .frame(width: size, height: size)
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(Type.captionEmphasis)
            .foregroundStyle(Label.onSkySecondary)
    }
}

#Preview("Dance") { BuddyStage(sheet: .dance) }
#Preview("Moves") { BuddyStage(sheet: .moves) }
#Preview("Poses") { BuddyStage(sheet: .poses) }
#Preview("Ink") { BuddyStage(sheet: .ink) }
#Preview("Live") { BuddyStage(sheet: .live) }
#Preview("Live, limbs") { BuddyStage(sheet: .liveLimbs) }
#endif
