import Foundation

/// Which body the Quokka has.
///
/// Matthew, 2026-10-01: the Quokka is the square with its hands, holding a phone; no arms, no
/// legs. The limbed figure stays as the other side of an A/B test, so onboarding can show
/// either and the two can be compared.
public enum BuddyBuild: String, CaseIterable, Sendable {
    /// A: the square and two square hands floating beside it. Nothing joins them.
    case hands
    /// B: line arms and legs at the mark's stroke weight, square hands and feet.
    case limbs
}
