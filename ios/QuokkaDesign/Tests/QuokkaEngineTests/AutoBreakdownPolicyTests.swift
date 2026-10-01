import Testing
import Foundation
@testable import QuokkaEngine

/// Automatic feedback must reach the reel somebody just shared and never wake a web view for
/// every row of an import, or for a post the config gives no route to.
struct AutoBreakdownPolicyTests {

    private let live = ResolverConfig(
        version: 1,
        enabledRungs: [.sharedFile, .resolveOnDevice],
        rules: [
            ResolverRule(platform: .tiktok, strategy: .webView, requestTemplate: "{rawurl}"),
            ResolverRule(platform: .instagram, strategy: .webView, requestTemplate: "{rawurl}"),
        ])

    private func item(_ platform: Platform, origin: Item.Origin, url: String = "https://www.tiktok.com/@a/video/1") -> Item {
        Item(url: url, platform: platform, origin: origin)
    }

    @Test("A shared video file always queues, whatever the config says")
    func fileAlwaysQueues() {
        let movie = item(.web, origin: .shareSheet, url: "quokka://movie/x")
        #expect(AutoBreakdownPolicy.shouldQueue(movie, hasFile: true, config: .failClosed))
    }

    @Test("A shared or pasted TikTok queues when rung 2 is live with a rule")
    func linkWithRoute() {
        #expect(AutoBreakdownPolicy.shouldQueue(item(.tiktok, origin: .shareSheet), hasFile: false, config: live))
        #expect(AutoBreakdownPolicy.shouldQueue(item(.instagram, origin: .manual), hasFile: false, config: live))
    }

    @Test("Imports never queue on their own")
    func importsStayTapOnly() {
        for origin in [Item.Origin.instagramSaved, .instagramLiked, .instagramDM] {
            #expect(!AutoBreakdownPolicy.shouldQueue(item(.instagram, origin: origin), hasFile: false, config: live))
        }
    }

    @Test("No rung 2, or no rule for the platform, means no queue")
    func noRoute() {
        #expect(!AutoBreakdownPolicy.shouldQueue(item(.tiktok, origin: .shareSheet), hasFile: false, config: .failClosed))
        #expect(!AutoBreakdownPolicy.shouldQueue(item(.youtube, origin: .shareSheet), hasFile: false, config: live))
        var off = live
        off.enabledRungs = [.sharedFile]
        #expect(!AutoBreakdownPolicy.shouldQueue(item(.tiktok, origin: .shareSheet), hasFile: false, config: off))
    }

    @Test("A rule that cannot build a request for this post does not queue it")
    func unbuildableRequest() {
        var config = live
        config.rules = [ResolverRule(platform: .tiktok, requestTemplate: "https://x.example/{id}")]
        // No content id on the item, so `{id}` cannot be filled.
        #expect(!AutoBreakdownPolicy.shouldQueue(item(.tiktok, origin: .shareSheet), hasFile: false, config: config))
    }
}
