import Foundation
import QuokkaEngine

/// Automatic feedback (`docs/CONTRACTS.md` §2): a save someone just made, with a route to its
/// words, joins the transcript queue without a tap. A breakdown is derived from a transcript on
/// read, so the transcript landing *is* the feedback arriving.
///
/// Which saves qualify is `AutoBreakdownPolicy`, tested in the engine. The limits -- one job at
/// a time, paused in Low Power Mode -- live in `TranscriptQueue`.
@MainActor
extension AppState {

    /// How many earlier saves get queued when automatic feedback is first on. Bounded because
    /// each one renders a page and downloads a video.
    private static let backfillLimit = 20
    private static let backfilledKey = "quokkaAutoBreakdownBackfilled"

    /// Queues whichever of these just-saved items have a live route, then starts the queue.
    ///
    /// Waits for the worker's config rather than reading `resolverConfig`: on a cold launch the
    /// share-sheet drain runs before the snapshot has loaded, and judging against fail-closed
    /// would skip every link saved while the app was shut.
    func autoQueue(_ saves: [Item]) {
        guard autoBreakdown, !saves.isEmpty, let store else { return }
        Task { [weak self, configStore] in
            let config = await configStore.current()
            guard let self else { return }
            var queued = 0
            do {
                for item in saves where AutoBreakdownPolicy.shouldQueue(item, hasFile: false, config: config) {
                    // Re-read the id: a save that deduped has none of its own, and the words
                    // belong on the row that survived.
                    guard let id = try store.itemID(forURL: item.url),
                          try store.transcript(forItem: id) == nil
                    else { continue }
                    try store.enqueueTranscript(itemID: id)
                    queued += 1
                }
            } catch {
                report(error)
            }
            if queued > 0 {
                logger.info("auto-queued \(queued) for breakdown")
                transcribe()
            }
        }
    }

    /// Queues the newest saves that are still waiting for words. Runs when automatic feedback
    /// is switched on, so turning it on does something visible.
    func backfillAutoBreakdown() {
        guard let store else { return }
        do {
            let waiting = try store.untranscribedVideos(limit: Self.backfillLimit * 3)
                .filter { $0.origin == .shareSheet || $0.origin == .manual }
            autoQueue(Array(waiting.prefix(Self.backfillLimit)))
        } catch {
            report(error)
        }
    }

    /// The same, once per install, for a library that existed before automatic feedback did.
    func backfillAutoBreakdownOnce() {
        guard autoBreakdown, !UserDefaults.standard.bool(forKey: Self.backfilledKey) else { return }
        UserDefaults.standard.set(true, forKey: Self.backfilledKey)
        backfillAutoBreakdown()
    }
}
