import SwiftUI

/// The sky as a liquid: a region anchored to the top of the screen whose bottom edge is a
/// moving wave.
///
/// `level` is how much of the screen the sky covers -- 1 is all of it, 0 is none. Animating it
/// down drains the sky upward, off the top; animating it up pours it back down. The wave is
/// tallest mid-way and flat at rest, and its phase travels with the level, so the edge ripples
/// as it moves instead of sliding like a curtain.
///
/// `fillsBelow` takes the other side of the same edge -- from the wave to the bottom -- for
/// whatever the sky is pouring down over.
///
/// `from: .leading` turns it on its side: the liquid pours in from the left and its edge is a
/// wave running down the height -- a button filling as a link goes in.
public struct LiquidLevel: Shape {
    public enum Origin: Sendable { case top, leading }

    public var level: CGFloat
    public var fillsBelow: Bool
    public var origin: Origin

    public init(level: CGFloat, fillsBelow: Bool = false, from origin: Origin = .top) {
        self.level = level
        self.fillsBelow = fillsBelow
        self.origin = origin
    }

    public var animatableData: CGFloat {
        get { level }
        set { level = newValue }
    }

    public func path(in rect: CGRect) -> Path {
        if origin == .leading { return sideways(in: rect) }
        let clamped = min(max(level, 0), 1)
        // Overshoots the height a little so a full level leaves no sliver of wave showing.
        let base = (rect.height + 60) * clamped
        let swell = sin(.pi * clamped)
        let amplitude = min(rect.height * 0.05, 42) * swell
        let phase = clamped * .pi * 3
        let wavelength = rect.width * 0.95

        let anchor = fillsBelow ? rect.maxY : rect.minY
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: anchor))
        path.addLine(to: CGPoint(x: rect.maxX, y: anchor))
        let steps = 60
        for step in stride(from: steps, through: 0, by: -1) {
            let x = rect.minX + rect.width * CGFloat(step) / CGFloat(steps)
            let angle = 2 * .pi * (x - rect.minX) / wavelength + phase
            // Two harmonics, so the edge reads as water rather than as a sine curve.
            let wave = 0.72 * sin(angle) + 0.28 * sin(angle * 2.3 + 1.1)
            path.addLine(to: CGPoint(x: x, y: rect.minY + base - 30 + amplitude * wave))
        }
        path.closeSubpath()
        return path
    }

    /// The same liquid poured from the left. The wave is scaled to the height rather than the
    /// width, so on a 52pt pill it wobbles like a meniscus instead of swallowing the label.
    private func sideways(in rect: CGRect) -> Path {
        let clamped = min(max(level, 0), 1)
        let base = (rect.width + 60) * clamped
        let amplitude = min(rect.height * 0.25, 14) * sin(.pi * clamped)
        let phase = clamped * .pi * 3
        let wavelength = rect.height * 1.6

        let anchor = fillsBelow ? rect.maxX : rect.minX
        var path = Path()
        path.move(to: CGPoint(x: anchor, y: rect.minY))
        path.addLine(to: CGPoint(x: anchor, y: rect.maxY))
        let steps = 40
        for step in stride(from: steps, through: 0, by: -1) {
            let y = rect.minY + rect.height * CGFloat(step) / CGFloat(steps)
            let angle = 2 * .pi * (y - rect.minY) / wavelength + phase
            let wave = 0.72 * sin(angle) + 0.28 * sin(angle * 2.3 + 1.1)
            path.addLine(to: CGPoint(x: rect.minX + base - 30 + amplitude * wave, y: y))
        }
        path.closeSubpath()
        return path
    }
}

#Preview {
    VStack(spacing: 12) {
        ForEach([0.25, 0.5, 0.75], id: \.self) { level in
            SkyBackground(showsSun: true)
                .mask(LiquidLevel(level: level))
                .frame(height: 200)
                .background(Color(white: 0.95))
        }
    }
}
