import Testing
import Foundation
@testable import QuokkaEngine

/// The onboarding questions will change; stored answers must not break when they do.
struct UserProfileTests {

    @Test("A profile survives being stored and read back")
    func roundTrip() throws {
        let original = UserProfile(
            selections: ["craft": ["video"], "interests": ["hooks", "editing", "lighting"], "intent": []],
            onboardedAt: Date(timeIntervalSince1970: 1_790_000_000))
        let decoded = try JSONDecoder().decode(UserProfile.self, from: JSONEncoder().encode(original))
        #expect(decoded == original)
    }

    @Test("Reached-and-skipped is kept apart from never reached")
    func skippedIsNotAbsent() throws {
        let profile = UserProfile(selections: ["intent": []])
        let decoded = try JSONDecoder().decode(UserProfile.self, from: JSONEncoder().encode(profile))
        #expect(decoded.selections["intent"] == [])
        #expect(decoded.selections["craft"] == nil)
    }

    @Test("A question the app no longer asks still decodes, and a missing date is nil")
    func toleratesDroppedQuestions() throws {
        let json = #"{"selections":{"oldQuestion":["a"],"craft":["photo"]}}"#
        let profile = try JSONDecoder().decode(UserProfile.self, from: Data(json.utf8))
        #expect(profile.selections["oldQuestion"] == ["a"])
        #expect(profile.onboardedAt == nil)
    }

    @Test("The onboarding lane's own JSON shape decodes as a profile")
    func readsOnboardingAnswersShape() throws {
        // `OnboardingAnswers` stores `selections` and `finishedAt`; the store bridges the date.
        let json = #"{"selections":{"craft":["video"]},"finishedAt":0}"#
        let profile = try JSONDecoder().decode(UserProfile.self, from: Data(json.utf8))
        #expect(profile.selections == ["craft": ["video"]])
    }
}
