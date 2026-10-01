import SwiftUI

/// The dancing Quokka at one instant: the mark for a head and body, line limbs, square hands
/// and feet, and a phone.
///
/// One `Canvas`, so the whole figure is a single vector drawing that stays sharp from 40pt to
/// 300pt and redraws cheaply every frame of a dance. The base pose is animatable, so a change
/// of pose glides; the dance offset is not, because it already arrives once per frame.
struct BuddyFigure: View, Animatable {
    var base: BuddyRig
    var offset: BuddyRig = .zero
    /// 1 is open, near 0 is shut, exactly as `MarkEyes`.
    var openness: CGFloat = 1
    var style: QuokkaMark.Style

    nonisolated var animatableData: AnimatablePair<BuddyRig, CGFloat> {
        get { AnimatablePair(base, openness) }
        set {
            base = newValue.first
            openness = newValue.second
        }
    }

    var body: some View {
        Canvas { context, size in
            BuddyDrawing(rig: base + offset, openness: openness, style: style)
                .draw(in: &context, size: size)
        }
    }
}

/// The geometry, kept apart from the view so every proportion lives in one place.
///
/// Everything is measured in body sides (`s`), the mark's own unit, and every line is the
/// mark's stroke: 6.27% of the side. Caps are square and joins mitred, so the eyes and the
/// smile's ends are the only round things in the drawing.
private struct BuddyDrawing {
    let rig: BuddyRig
    let openness: CGFloat
    let style: QuokkaMark.Style

    // The body's side as a share of the frame. Chosen so the phone held straight up, a jump
    // and the feet all fit inside a square frame without clipping.
    static let bodyShare: CGFloat = 0.39
    static let floorInset: CGFloat = 0.02

    static let strokeShare: CGFloat = 0.0627
    static let upperArm: CGFloat = 0.34
    static let forearm: CGFloat = 0.30
    static let thigh: CGFloat = 0.28
    static let shin: CGFloat = 0.26
    /// About the eyes' diameter (13.3%), so the square hands rhyme with the round eyes.
    static let hand: CGFloat = 0.14
    static let foot: CGFloat = 0.15
    /// Shoulders sit below the smile, hips just in from the corners.
    static let shoulderDrop: CGFloat = 0.68
    static let hipInset: CGFloat = 0.27
    static let phoneWidth: CGFloat = 0.29
    static let phoneHeight: CGFloat = 0.58
    /// Where the hand grips the phone, as a share of its height below the middle: low enough
    /// that most of the phone shows above the fist, high enough that the square hand never
    /// sits on the end like a plug.
    static let grip: CGFloat = 0.26
    /// How far the eyes travel when the Quokka looks somewhere, as a share of the side.
    static let lookReach = CGSize(width: 0.045, height: 0.035)

    /// The phone is held on the right of the drawing, the free hand on the left.
    static let phoneSide: CGFloat = 1
    static let freeSide: CGFloat = -1

    func draw(in context: inout GraphicsContext, size: CGSize) {
        let side = min(size.width, size.height) * Self.bodyShare
        let stroke = side * Self.strokeShare
        let ink = BuddyInk(style: style)

        // Origin on the floor under the middle of the figure; every whole-body move happens
        // about that point, so a squash keeps the feet on the ground.
        context.translateBy(
            x: size.width / 2 + rig.sway * side,
            y: size.height * (1 - Self.floorInset) + rig.lift * side)
        context.rotate(by: .degrees(rig.tilt))
        context.scaleBy(x: flipScale, y: 1 + rig.squash)

        // The longer leg is the one standing, so the body rides on it: bend both knees and the
        // body sinks instead of the feet lifting off the floor.
        let freeLeg = legReach(hip: rig.freeHip, knee: rig.freeKnee)
        let phoneLeg = legReach(hip: rig.phoneHip, knee: rig.phoneKnee)
        let bodyBottom = -(Self.foot + max(freeLeg, phoneLeg)) * side
        let bodyRect = CGRect(x: -side / 2, y: bodyBottom - side, width: side, height: side)

        let limb = StrokeStyle(lineWidth: stroke, lineCap: .square, lineJoin: .miter)

        // Back to front: legs, the free arm, the body, then the phone and the hand holding it.
        for (sign, hip, knee) in [(Self.freeSide, rig.freeHip, rig.freeKnee),
                                  (Self.phoneSide, rig.phoneHip, rig.phoneKnee)] {
            drawLeg(sign: sign, hip: hip, knee: knee, bodyBottom: bodyBottom,
                    side: side, stroke: stroke, ink: ink, limb: limb, in: &context)
        }

        let freeArm = arm(sign: Self.freeSide, shoulder: rig.freeShoulder, elbow: rig.freeElbow,
                          bodyRect: bodyRect, side: side, stroke: stroke)
        context.stroke(freeArm.path, with: .color(ink.limb), style: limb)
        context.fill(square(at: freeArm.handCentre, side: Self.hand * side, angle: freeArm.angle),
                     with: .color(ink.limb))

        drawBody(in: bodyRect, stroke: stroke, side: side, ink: ink, context: &context)

        let phoneArm = arm(sign: Self.phoneSide, shoulder: rig.phoneShoulder, elbow: rig.phoneElbow,
                           bodyRect: bodyRect, side: side, stroke: stroke)
        context.stroke(phoneArm.path, with: .color(ink.limb), style: limb)
        drawPhone(heldBy: phoneArm, side: side, stroke: stroke, ink: ink, in: &context)
        context.fill(square(at: phoneArm.handCentre, side: Self.hand * side, angle: phoneArm.angle),
                     with: .color(ink.limb))
    }

    /// `turn` 0...1 becomes a horizontal scale 1...-1, through zero. Never exactly zero, which
    /// would make the transform singular for the frame that lands on it.
    private var flipScale: CGFloat {
        let scale = 1 - 2 * rig.turn
        return abs(scale) < 0.001 ? 0.001 : scale
    }

    // MARK: Body

    private func drawBody(in rect: CGRect, stroke: CGFloat, side: CGFloat, ink: BuddyInk,
                          context: inout GraphicsContext) {
        switch style {
        case .ink, .paper:
            context.fill(Path(rect), with: .color(ink.body))
        case .line:
            // Inset by half a stroke, as `strokeBorder` does on the mark, so the outline sits
            // inside the square rather than straddling its edge.
            context.stroke(Path(rect.insetBy(dx: stroke / 2, dy: stroke / 2)),
                           with: .color(ink.body),
                           style: StrokeStyle(lineWidth: stroke, lineJoin: .miter))
        }

        let look = CGAffineTransform(translationX: rig.lookX * Self.lookReach.width * side,
                                     y: rig.lookY * Self.lookReach.height * side)
        context.fill(MarkEyes(openness: openness).path(in: rect).applying(look),
                     with: .color(ink.face))
        context.stroke(MarkSmile().path(in: rect), with: .color(ink.face),
                       style: StrokeStyle(lineWidth: stroke, lineCap: .round))
    }

    // MARK: Limbs

    private struct Arm {
        let path: Path
        let wrist: CGPoint
        let handCentre: CGPoint
        /// The forearm's direction in degrees from straight down, turning outward.
        let forearm: CGFloat
        /// The forearm's direction as a screen angle, for turning the square hand with it.
        let angle: Angle
    }

    private func arm(sign: CGFloat, shoulder: CGFloat, elbow: CGFloat,
                     bodyRect: CGRect, side: CGFloat, stroke: CGFloat) -> Arm {
        // A short stub from the outline straight out, mitred into the upper arm, so the arm
        // grows out of the square instead of leaving a notch where a rotated cap meets it.
        let anchor = CGPoint(x: sign * (side / 2 - stroke / 2),
                             y: bodyRect.minY + Self.shoulderDrop * side)
        let start = CGPoint(x: sign * (side / 2 + stroke / 2), y: anchor.y)
        let upper = direction(shoulder, sign: sign)
        let joint = start + upper * (Self.upperArm * side)
        let forearm = shoulder + elbow
        let lower = direction(forearm, sign: sign)
        let wrist = joint + lower * (Self.forearm * side)

        var path = Path()
        path.move(to: anchor)
        path.addLine(to: start)
        path.addLine(to: joint)
        path.addLine(to: wrist)
        return Arm(path: path,
                   wrist: wrist,
                   handCentre: wrist + lower * (Self.hand * side * 0.3),
                   forearm: forearm,
                   angle: .radians(atan2(lower.y, lower.x)))
    }

    private func drawLeg(sign: CGFloat, hip: CGFloat, knee: CGFloat, bodyBottom: CGFloat,
                         side: CGFloat, stroke: CGFloat, ink: BuddyInk, limb: StrokeStyle,
                         in context: inout GraphicsContext) {
        let anchor = CGPoint(x: sign * Self.hipInset * side, y: bodyBottom - stroke / 2)
        let start = CGPoint(x: anchor.x, y: bodyBottom + stroke / 2)
        let joint = start + direction(hip, sign: sign) * (Self.thigh * side)
        let ankle = joint + direction(hip - knee, sign: sign) * (Self.shin * side)

        var path = Path()
        path.move(to: anchor)
        path.addLine(to: start)
        path.addLine(to: joint)
        path.addLine(to: ankle)
        context.stroke(path, with: .color(ink.limb), style: limb)

        // Feet stay square to the floor whatever the shin is doing, and step a little outward.
        let foot = Self.foot * side
        let centre = CGPoint(x: ankle.x + sign * foot * 0.15, y: ankle.y + foot / 2)
        context.fill(square(at: centre, side: foot, angle: .zero), with: .color(ink.limb))
    }

    /// Vertical reach of one leg, hip to ankle, in body sides.
    private func legReach(hip: CGFloat, knee: CGFloat) -> CGFloat {
        Self.thigh * cos(radians(hip)) + Self.shin * cos(radians(hip - knee))
    }

    // MARK: Phone

    private func drawPhone(heldBy arm: Arm, side: CGFloat, stroke: CGFloat, ink: BuddyInk,
                           in context: inout GraphicsContext) {
        let sign = Self.phoneSide
        // The phone's long axis follows the forearm, then leans by `phoneTilt`.
        let lean = Angle.degrees(sign * (180 - arm.forearm + rig.phoneTilt))
        let up = CGPoint(x: sin(lean.radians), y: -cos(lean.radians))
        let height = Self.phoneHeight * side
        // Turning the phone narrows it, to a sliver side-on; it never vanishes.
        let facing = abs(1 - 2 * rig.phoneTurn)
        let width = Self.phoneWidth * side * max(facing, 0.14)
        let centre = arm.handCentre + up * (height * Self.grip)

        var phone = context
        phone.translateBy(x: centre.x, y: centre.y)
        phone.rotate(by: lean)

        let body = CGRect(x: -width / 2, y: -height / 2, width: width, height: height)
        phone.fill(Path(body), with: .color(ink.phoneGlass))
        phone.stroke(Path(body.insetBy(dx: stroke / 2, dy: stroke / 2)),
                     with: .color(ink.limb),
                     style: StrokeStyle(lineWidth: stroke, lineJoin: .miter))

        guard facing > 0.45 else { return }
        if rig.phoneTurn < 0.5 {
            // The back: one square lens in the top corner.
            let lens = stroke * 2
            phone.fill(square(at: CGPoint(x: body.minX + stroke * 2.4, y: body.minY + stroke * 2.4),
                              side: lens, angle: .zero),
                       with: .color(ink.limb))
        } else {
            drawScreen(in: body.insetBy(dx: stroke * 1.9, dy: stroke * 1.9), stroke: stroke,
                       side: side, ink: ink, context: &phone)
        }
    }

    /// Lines of text on the screen, scrolling with `scroll` and clipped to the glass.
    private func drawScreen(in rect: CGRect, stroke: CGFloat, side: CGFloat, ink: BuddyInk,
                            context: inout GraphicsContext) {
        var screen = context
        screen.clip(to: Path(rect))
        let pitch = stroke * 2.4
        let widths: [CGFloat] = [0.9, 0.55, 0.75, 0.4]
        let pattern = pitch * CGFloat(widths.count)
        let travel = (rig.scroll * side).truncatingRemainder(dividingBy: pattern)
        var y = rect.minY + stroke / 2 - travel - pattern
        var index = 0
        while y < rect.maxY + pitch {
            var line = Path()
            let length = rect.width * widths[index % widths.count]
            line.move(to: CGPoint(x: rect.minX + stroke / 2, y: y))
            line.addLine(to: CGPoint(x: rect.minX + max(length - stroke / 2, stroke / 2), y: y))
            screen.stroke(line, with: .color(ink.limb),
                          style: StrokeStyle(lineWidth: stroke * 0.8, lineCap: .square))
            y += pitch
            index += 1
        }
    }

    // MARK: Helpers

    /// A limb's direction from an angle measured from straight down, turning outward on `sign`'s side.
    private func direction(_ degrees: CGFloat, sign: CGFloat) -> CGPoint {
        let r = radians(degrees)
        return CGPoint(x: sign * sin(r), y: cos(r))
    }

    private func radians(_ degrees: CGFloat) -> CGFloat { degrees * .pi / 180 }

    private func square(at centre: CGPoint, side: CGFloat, angle: Angle) -> Path {
        Path(CGRect(x: -side / 2, y: -side / 2, width: side, height: side))
            .applying(CGAffineTransform(rotationAngle: angle.radians)
                .concatenating(CGAffineTransform(translationX: centre.x, y: centre.y)))
    }
}

/// The colours one style draws with.
private struct BuddyInk {
    let body: Color
    let face: Color
    let limb: Color
    /// The phone's glass. The sky's existing glass wash until the Glass session's tokens land,
    /// after which this one line moves to them.
    let phoneGlass: Color

    init(style: QuokkaMark.Style) {
        switch style {
        case .ink:
            (body, face, limb) = (Ink.black, Ink.white, Ink.black)
        case .paper:
            (body, face, limb) = (Ink.white, Ink.black, Ink.white)
        case .line(let color):
            (body, face, limb) = (color, color, color)
        }
        phoneGlass = Sky.glass
    }
}

private extension CGPoint {
    static func + (lhs: CGPoint, rhs: CGPoint) -> CGPoint {
        CGPoint(x: lhs.x + rhs.x, y: lhs.y + rhs.y)
    }

    static func * (lhs: CGPoint, rhs: CGFloat) -> CGPoint {
        CGPoint(x: lhs.x * rhs, y: lhs.y * rhs)
    }
}

#Preview("Poses") {
    HStack(spacing: 0) {
        ForEach(BuddyPose.allCases, id: \.self) { pose in
            BuddyFigure(base: pose.rig, style: .line(.white))
                .frame(width: 160, height: 160)
        }
    }
    .padding()
    .background(Sky.top)
}
