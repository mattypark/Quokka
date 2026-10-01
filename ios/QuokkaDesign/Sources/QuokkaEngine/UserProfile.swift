import Foundation

/// What somebody told Quokka on the way in, kept on their phone.
///
/// Keys are strings rather than an enum because the onboarding lane owns the questions: an enum
/// here would put every copy change on the wrong side of the line, and a profile written by an
/// older build must still decode after a question is added or dropped. A key holding an empty
/// set means "reached and skipped", which is a different fact from the key being absent.
///
/// Never leaves the device: App Privacy is Data Not Collected, and that holds only while this
/// stays out of the `quokka-mcp` mirror and off every server Quokka runs.
public struct UserProfile: Codable, Sendable, Equatable {
    /// Choice ids by question key.
    public var selections: [String: Set<String>]
    public var onboardedAt: Date?

    public init(selections: [String: Set<String>] = [:], onboardedAt: Date? = nil) {
        self.selections = selections
        self.onboardedAt = onboardedAt
    }

    /// Decoded with defaults, so a stored profile missing a field still loads.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        selections = try c.decodeIfPresent([String: Set<String>].self, forKey: .selections) ?? [:]
        onboardedAt = try c.decodeIfPresent(Date.self, forKey: .onboardedAt)
    }
}
