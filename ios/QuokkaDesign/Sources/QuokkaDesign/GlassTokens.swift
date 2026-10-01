import SwiftUI

/// Liquid Glass in Quokka's two colours.
///
/// Matthew (2026-10-01): wherever the interface is black or white, it becomes black glass or
/// white glass. Clear glass on the sky is the system's `.clear`, deepened toward the sky's top.
/// They extend SwiftUI's `Glass` rather than declaring a type of the same name, which would make
/// `Glass` ambiguous in every file that imports both -- so a call site reads `.glassEffect(.smoke)`.
///
/// Glass needs something behind it: the sky, pictures, content scrolling under a bar. On flat
/// paper it reads as a grey card, so paper keeps solid white.
@available(iOS 26.0, macOS 26.0, *)
public extension Glass {
    /// Black glass: the tab bar. The grid and the sky show through it, smoked.
    static var smoke: Glass { .regular.tint(Ink.black.opacity(GlassTint.smoke)) }
    /// White glass: cards with the sky or pictures behind them. Ink text sits on it.
    static var frost: Glass { .regular.tint(Ink.white.opacity(GlassTint.frost)) }
    /// Clear glass on the sky: the pills and circles over the header. The system's `.clear`
    /// alone lifts the blue behind it until white type on it falls to 3.2:1, so it carries a
    /// little of the sky's top stop back in.
    static var sky: Glass { .clear.tint(Sky.top.opacity(GlassTint.sky)) }
}

/// How much colour each glass carries. Tuned on screenshots over the worst background behind
/// it -- the bright bottom of the sky, the sun, a white picture -- never the average one.
public enum GlassTint {
    public static let smoke: Double = 0.7
    public static let frost: Double = 0.7
    public static let sky: Double = 0.6
    /// The open tab's highlight inside the smoked bar. A fill, not more glass: glass inside a
    /// glass container merges into the one shape and the highlight would vanish.
    public static let highlight: Double = 0.16
}
