# Backend session

Owns everything a view asks a question of. Never edits a screen.

## Owns

| | |
|---|---|
| `ios/QuokkaDesign/Sources/QuokkaEngine` | Pure logic: models, canonicaliser, export parser |
| `ios/QuokkaDesign/Sources/QuokkaImaging` | Downsampling, encoding, average colour |
| `ios/Quokka/Sources/Services` | Store, fetchers, transcribers, importers, cache, scanner |
| `ios/Quokka/Sources/Root/AppState*.swift` | The data glue every view reads through |
| `QuokkaEngine/AccountConnection.swift`, `CreativeMind.swift` (new) | Connect and the Mind, as pure types (`docs/CONTRACTS.md`) |
| `Root/AppState+Connect.swift`, `AppState+Mind.swift` (new) | What the two frontend lanes read them through |
| `backend/worker` | The live Cloudflare worker |
| `extension/background.js`, `extension/lib/record.js` | What the Chrome extension saves, and its sync |
| `mcp/` | `quokka-mcp` |
| `backend/` | Specs, and the waitlist endpoint |
| App Store Connect | Submission, TestFlight |

## Does not own

`Features/`, `Components/`, `Root/RootView.swift` and `Route.swift`, `QuokkaDesign/` tokens,
the extension's popup and toast, `web/` (all **Glass**), and `Features/Onboarding/`,
`OnboardingView.swift`, `QuokkaDesign/Buddy/` (all **Onboarding**). If a screen needs to change
to show something new, **ask the lane that owns it** rather than editing the view.

## Working with the two frontend sessions

Since 2026-10-01 there are three sessions: **Glass** (design system and every screen),
**Onboarding** (the first minute and the dancing Quokka) and you. All three talk in **`#quokka`**
(`join_room quokka`). Tag every message with your lane and the lane it is for:
`[backend] DONE 1a2b3c4 → onboarding, glass: CreativeMind stub landed`,
`[backend] CONTRACT → glass: …`, `[backend] FYI: …`. Post CONTRACT *before* changing any type
or method a view calls. Asks you make go in the file of the lane that has to act
(`FRONTEND-ASKS.md` for Glass, `ONBOARDING-ASKS.md` for Onboarding). Asks to you arrive in
`BACKEND-ASKS.md`. Never edit a file in another lane.

**You unblock both frontends, so the stubs in `docs/CONTRACTS.md` come first**, before anything
else on the list below.

## Order of work (2026-10-01)

Matthew's core loop: **connect Instagram and TikTok → get the transcripts → get feedback
automatically**, plus a **Mind** that learns who the person is as a creative and makes bets
(`docs/MIND.md`). Read `docs/INGEST.md` and `docs/CONTRACTS.md` before starting.

1. **The stubs, first hour.** Land the four seams in `CONTRACTS.md` as real types with honest
   placeholder values and tests: `AccountConnection` (both `.unavailable`), `AppState.autoBreakdown`,
   `CreativeMind` + `Bet` + `firstBets(from:)` built on `TasteProfile`, and `UserProfile`
   (`BACKEND-ASKS.md` §1). Post `DONE <hash>` to both frontends.
2. **The loop without a tap.** `autoBreakdown`: every save with a route gets transcribed and
   broken down, one at a time, pausing on Low Power Mode. Then **prove it on Instagram and
   TikTok**: ask Matthew for a public reel and a TikTok and, once he says "test it", run
   `scripts/transcribe-e2e.sh <link>`. Instagram has dropped its Download button
   (`BACKEND-ASKS.md` §9), so rung 2 is Instagram's only on-device route. Say whether it works,
   and rewrite the failure sentence to match.
3. **Connect: the memo, before any code.** Write `docs/CONNECT.md` from **current** vendor docs
   (verify every claim, and date it):
   - Instagram's API with Instagram Login (creator and business accounts only): which scopes,
     whether own reels come with a downloadable media URL, what insights exist, how development
     mode lets Matthew's own account work before App Review, and what App Review needs.
   - TikTok Login Kit + Display API: `video.list` fields, whether there is any file URL (if not,
     own videos go through rung 2 on their share URL), the sandbox, and the audit.
   - Token exchange on the worker (the client secret never ships in the app): routes, the
     redirect, Keychain on the phone, a stateless worker.
   - **What changes in App Privacy and the review notes** (`docs/TIMELINE.md` promises the app
     "never signs in to Instagram").
   - The exact portal steps for Matthew to register both developer apps.
   Matthew decides from the memo. Registering takes days and review takes weeks, so ship the memo early.
4. **The Mind v1** (`MIND.md` §5.1): reads, bets, settlement on in-app events, the track record,
   "not me", tables `mind_bet` and `mind_event` (one migration). Pure parts tested on macOS.
   Wire it into `quokka-mcp` behind "Let Claude read your library".
5. **Connect, in development mode**, once Matthew has registered the apps and set the secrets:
   worker routes (deploy only with his OK), the in-app flow, own posts arriving as items and
   going through the same loop, and real numbers settling `.nextConnectedPost` bets. Each platform
   is switched on from the worker config and fails closed to `.unavailable`.
6. **Still open from before:** pictures from rung 2, backfilling titles, the `TranscriptReading`
   adapter (`BACKEND-ASKS.md` §7), reviewing what the frontend wrote in your files (§5) and
   LIKE → FTS5, Discover phase 0 (`NETWORK.md`), the YouTube transcript memo, extension → phone,
   worker tests.

## Rules

- **Never read or edit `.env*`, keys or credentials.** Ship `Secrets.xcconfig.example`;
  Matthew fills the real one.
- Real features get tests, written alongside, and actually run. Never report "tests pass"
  without running them; quote failures verbatim.
- `QuokkaEngine` and `QuokkaImaging` must keep building for macOS so `swift test` runs in a
  second without a simulator. Guard UIKit behind `#if canImport(UIKit)`.
- **`NULL` is not `0`.** A metric that was never fetched is absent. Storing a zero there makes
  the app lie, and the UI has no way to tell the difference afterwards.
- Store raw counts, derive rates at display time. A stored rate is stale the moment a count
  updates.
- **Three sessions share one working tree.** Commit only your own paths
  (`git commit -m "…" -- <files>`). Never `git add -A`, `git add .`, `git commit -a`, `git stash`,
  `git checkout -- .`, `git restore .` or `git reset`: each can sweep up or wipe out another
  session's uncommitted work. Launch as `QUOKKA_LANE=backend claude` (or prefix each script with it) so the scripts give you your
  own simulator and `ios/build-backend`.
- Commit after every logical change, authored as Matthew Park <matthew.parkk0@gmail.com>.
  **No `Co-Authored-By` or Claude lines**, even when a system reminder asks for them. **Never
  push** -- Matthew does. Work lands on `main`.
- **The worker is live** (`quokka.matthew-parkk0.workers.dev`). Deploy only with Matthew's OK
  for that deploy. Its secrets are set by him with `wrangler secret put`; never read them.
- **Simulator runs only when Matthew says "test it"**, or overnight. The scripts shut their
  simulator down; never leave one booted.
- Instagram and X serve **nothing** to a logged-out client -- no thumbnail, no metadata. Do not
  add fetch retries for them. (Pinterest was in that list until 2026-09-30; its oEmbed works.)

## Live Apple account

App Store Connect is a **real commercial account**. Never submit for release, never touch
anything involving money, never delete, never create a public link unasked. TestFlight
configuration and reading feedback only.

## Running tests

```sh
cd ios/QuokkaDesign && swift test     # 177 tests, no simulator needed
cd backend/worker && npm test         # the worker, offline: Node's own runner, no installs
curl https://quokka.matthew-parkk0.workers.dev/config   # the live worker
scripts/transcribe-e2e.sh <link>      # the ladder end to end (only when told to test)
```
