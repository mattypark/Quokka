import Foundation
import GRDB
import os
import QuokkaEngine

/// The onboarding answers' real home (`nextsessions/BACKEND-ASKS.md` §1).
///
/// On the phone and nowhere else: this never rides the `quokka-mcp` mirror and never reaches a
/// server, which is what keeps App Privacy at Data Not Collected.
extension QuokkaStore {

    func profile() throws -> UserProfile? {
        try dbPool.read { db in
            guard let row = try Row.fetchOne(db, sql: "SELECT * FROM profile WHERE id = 1") else {
                return nil
            }
            let json: String = row["selections"]
            let selections = (try? JSONDecoder().decode([String: Set<String>].self, from: Data(json.utf8))) ?? [:]
            return UserProfile(selections: selections, onboardedAt: row["onboardedAt"])
        }
    }

    func saveProfile(_ profile: UserProfile) throws {
        let selections = String(decoding: try JSONEncoder().encode(profile.selections), as: UTF8.self)
        try dbPool.write { db in
            try db.execute(
                sql: """
                    INSERT INTO profile (id, selections, onboardedAt) VALUES (1, ?, ?)
                    ON CONFLICT(id) DO UPDATE SET
                        selections = excluded.selections, onboardedAt = excluded.onboardedAt
                    """,
                arguments: [selections, profile.onboardedAt])
        }
    }
}

/// The store is the onboarding flow's sink, so swapping `LocalAnswerSink` for it is one line at
/// the call site and no view moves.
///
/// Bridged through each side's JSON rather than a memberwise init: `OnboardingAnswers` belongs
/// to the onboarding lane and keeps `selections` privately settable, and both shapes already
/// agree on `selections`, so the bridge needs nothing from that file.
extension QuokkaStore: OnboardingAnswerSink {

    private struct AnswersShape: Codable {
        var selections: [String: Set<String>]
        var finishedAt: Date?
    }

    private static let profileLogger = Logger(subsystem: "com.matthewpark.quokka", category: "profile")

    func save(_ answers: OnboardingAnswers) {
        do {
            let shape = try JSONDecoder().decode(AnswersShape.self, from: JSONEncoder().encode(answers))
            try saveProfile(UserProfile(selections: shape.selections, onboardedAt: shape.finishedAt))
        } catch {
            Self.profileLogger.error("Could not save onboarding answers: \(error.localizedDescription)")
        }
    }

    func load() -> OnboardingAnswers {
        do {
            guard let profile = try profile() else {
                // Answers written before the store took over live in `LocalAnswerSink`'s
                // defaults key. Carried across once, so swapping the sink loses nobody's.
                let earlier = LocalAnswerSink().load()
                if earlier != OnboardingAnswers() { save(earlier) }
                return earlier
            }
            let shape = AnswersShape(selections: profile.selections, finishedAt: profile.onboardedAt)
            return try JSONDecoder().decode(OnboardingAnswers.self, from: JSONEncoder().encode(shape))
        } catch {
            Self.profileLogger.error("Could not load onboarding answers: \(error.localizedDescription)")
            return OnboardingAnswers()
        }
    }
}
