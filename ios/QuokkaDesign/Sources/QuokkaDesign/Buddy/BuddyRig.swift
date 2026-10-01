import SwiftUI

/// Every way the dancing Quokka can move, as plain numbers.
///
/// A pose is one of these, and a dance move is a timeline of offsets added on top of it, so
/// "filming while doing a two-step" is `pose + move` and nothing more. Lengths are in units of
/// the body's side, angles in degrees, so the same rig draws the same figure at 40pt and 300pt.
///
/// Limb angles are measured from straight down and turn outward, away from the body, so 90 is
/// out to the side and 180 is straight up on either side; the drawing mirrors the right side.
/// An elbow carries the forearm further round the same way; a knee folds the shin back under.
public struct BuddyRig: Equatable, Sendable {
    /// Whole figure up (negative) or down, in body sides.
    public var lift: CGFloat = 0
    /// Whole figure left (negative) or right, in body sides.
    public var sway: CGFloat = 0
    /// Lean about the feet, clockwise positive.
    public var tilt: CGFloat = 0
    /// 0 faces you, 1 is turned all the way round. The width scales through zero on the way.
    public var turn: CGFloat = 0
    /// Added to the vertical scale about the feet: negative squashes, positive stretches.
    public var squash: CGFloat = 0

    /// The free arm, which ends in a bare square hand.
    public var freeShoulder: CGFloat = 0
    public var freeElbow: CGFloat = 0
    /// The arm holding the phone.
    public var phoneShoulder: CGFloat = 0
    public var phoneElbow: CGFloat = 0

    public var freeHip: CGFloat = 0
    public var freeKnee: CGFloat = 0
    public var phoneHip: CGFloat = 0
    public var phoneKnee: CGFloat = 0

    /// The phone's lean relative to the forearm.
    public var phoneTilt: CGFloat = 0
    /// 0 shows its back and the lens, 1 shows the screen; side-on in between.
    public var phoneTurn: CGFloat = 0
    /// Where the eyes look, -1...1 across and down.
    public var lookX: CGFloat = 0
    public var lookY: CGFloat = 0
    /// How far the lines on the screen have scrolled, in body sides.
    public var scroll: CGFloat = 0

    public init() {}

    /// Every channel in one fixed order. The single place a new channel has to be added for
    /// the arithmetic below to carry it.
    private var channels: [CGFloat] {
        [lift, sway, tilt, turn, squash,
         freeShoulder, freeElbow, phoneShoulder, phoneElbow,
         freeHip, freeKnee, phoneHip, phoneKnee,
         phoneTilt, phoneTurn, lookX, lookY, scroll]
    }

    private init(channels c: [CGFloat]) {
        (lift, sway, tilt, turn, squash) = (c[0], c[1], c[2], c[3], c[4])
        (freeShoulder, freeElbow, phoneShoulder, phoneElbow) = (c[5], c[6], c[7], c[8])
        (freeHip, freeKnee, phoneHip, phoneKnee) = (c[9], c[10], c[11], c[12])
        (phoneTilt, phoneTurn, lookX, lookY, scroll) = (c[13], c[14], c[15], c[16], c[17])
    }

    private func combined(with other: BuddyRig, _ op: (CGFloat, CGFloat) -> CGFloat) -> BuddyRig {
        BuddyRig(channels: zip(channels, other.channels).map(op))
    }
}

/// Arithmetic over the channels, so SwiftUI can interpolate one pose into the next and a
/// keyframe timeline can animate the rig as a single value.
extension BuddyRig: VectorArithmetic, Animatable {
    public static var zero: BuddyRig { BuddyRig() }

    public static func + (lhs: BuddyRig, rhs: BuddyRig) -> BuddyRig {
        lhs.combined(with: rhs, +)
    }

    public static func - (lhs: BuddyRig, rhs: BuddyRig) -> BuddyRig {
        lhs.combined(with: rhs, -)
    }

    public mutating func scale(by rhs: Double) {
        self = combined(with: self) { value, _ in value * rhs }
    }

    public var magnitudeSquared: Double {
        channels.reduce(0) { $0 + Double($1 * $1) }
    }

    public var animatableData: BuddyRig {
        get { self }
        set { self = newValue }
    }
}
