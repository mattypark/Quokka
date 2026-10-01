import Foundation

/// Which saves get transcribed, and so broken down, without anyone tapping.
///
/// Matthew's loop is save → words → feedback with no tap in between. The limit is rung 2: it
/// renders the post in a web view and downloads its video, which is fine for the one reel
/// somebody just shared and wrong for every row of a 4,000-item Instagram import. So this asks
/// two questions -- did a person save this one thing just now, and is there a live route to its
/// words -- and callers ask it only from single-save paths (the share sheet, Add a link), never
/// from an import or a pasted board.
public enum AutoBreakdownPolicy {

    /// Whether a save should join the transcript queue on its own.
    ///
    /// A shared video file always does: rung 0 is free, private and on device, and the file is
    /// deleted if nobody uses it. A link does only when the person saved it themselves and the
    /// worker's config has rung 2 on with a rule that can build a request for this post --
    /// otherwise the queue would spend three attempts discovering there is no route.
    public static func shouldQueue(_ item: Item, hasFile: Bool, config: ResolverConfig) -> Bool {
        if hasFile { return true }
        guard item.origin == .shareSheet || item.origin == .manual else { return false }
        guard config.isEnabled(.resolveOnDevice), let rule = config.rule(for: item.platform) else {
            return false
        }
        return rule.requestURL(contentID: item.contentID, postURL: item.url) != nil
    }
}
