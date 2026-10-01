# What the other lanes need from Glass

> Since 2026-10-01 this file is for the **Glass** session (`docs/SESSION-FRONTEND.md`), from
> Backend or Onboarding. Asks to Onboarding go in `ONBOARDING-ASKS.md`. Items below written
> before that date came from the backend; those touching onboarding (§5) now belong to Onboarding.

> **Already changed in your lane, two lines, sorry:** `ImportView`'s `allowedContentTypes`
> was `[.folder]` and is now `[.zip, .folder]`. Without it the archive reader is unreachable
> and the import still requires finding "Uncompress" in a Files context menu. If you rewrite
> the view, carry it.


Written by the backend session. **Nothing here has been built** — `Features/`, `Components/`
and the design tokens are the frontend session's, and reaching into them mid-session is how
two people end up with the same file open.

Transcription is wired end to end: the ladder runs, results land in `item_transcript`, and
`AppState.transcribe()` drives it exactly like `enrich()` drives thumbnails. It is currently
invisible, because nothing on screen reads it.

## 1. A transcript on the item, when there is one

`QuokkaStore.transcript(forItem:) -> Transcript?`

`Transcript.text` is the words. `Transcript.segments` are timed chunks and are frequently
empty — that is a legitimate state, not a failure. `Transcript.source` says which route
produced it and is worth showing somewhere quiet, because `.hosted` is the only value that
means anything left the device.

## 2. A way to ask for one

Rung 2 renders a web page, so it deliberately does **not** run on every save — a 4,000-row
Instagram import would mean four thousand renders. It needs a control.

`QuokkaStore.enqueueTranscript(itemID:)` then `AppState.transcribe()`. A saved item with no
transcript is the empty state for it.

## 3. An in-progress state

A download, an audio export and a speech model, on a video the user is waiting on. It is
seconds, not milliseconds, and the first run also downloads a speech model.

## 4. A failure state that says what to do

This is the one that matters most, and it is why `TranscriptQueue.describe` returns a sentence
rather than an error code.

`QuokkaStore.exhaustedTranscriptFailure(forItem:) -> String?` — nil while retries remain, on
purpose. A failure that will be retried is not something to put in front of someone.

The common one reads:

> This post will not hand over its audio. Open it in the app, tap Share, then Download, and
> share the file into Quokka.

That instruction is the product working, not an apology. The creator-authorised download is
the **most reliable** route there is, and the only reason it is not the default is that people
do not know the button exists.

## 5. An onboarding beat teaching that button

Instagram shipped a Download button for public reels where the creator allowed it; TikTok's
*Save video* has always been there. Both save to the camera roll, and Quokka's share extension
already accepts `public.movie`.

**Rung 1 is not code — it is this screen.** A reel downloaded with Instagram's own button and
a clip from the camera roll arrive identically, so the only thing standing between a user and
the safest, fastest, most reliable transcript is knowing to tap Download first.

## 6. Somewhere for a video-only save

A share carrying a file and no link used to be dropped on the floor. It is now a real row with
a synthesised `quokka://movie/<uuid>` URL, platform `.web`, and `thumbnailState .unavailable`.

It will render as a typographic tile like Instagram and X do, which is survivable. A first
frame out of the video would be better, and the imaging package can already downsample — but
what it should look like is a design decision, not mine.


---

# Added since: the import and the playlist

## 7. The import now takes the .zip

`ExportScanner.scan(root:)` and `.shares(from:root:...)` are unchanged — hand them the `.zip`
or the unzipped folder and both work. `ExportScanner.isArchive(url)` says which one you got.

The instructions screen should now say something much shorter. The real flow is:

1. Instagram → Settings → **Download your information** → request it (Meta emails a link, takes
   a few hours to a day)
2. Download the `.zip` on the phone
3. Quokka → Import → pick the `.zip`

There is no longer an unzip step, and `ExportScanner.Contents.isEmpty` distinguishes "picked
the wrong thing" from "your account is empty" — worth different copy.

## 8. Videos onto a playlist, without inventing an Idea

New and this is the one that matters for the way the app is actually used: pick saves in the
library, drop them in a playlist, ask what is in them.

- `QuokkaStore.addToPlaylist(_:itemIDs:)` → returns how many were *new*, so a confirmation can
  honestly say "added 24 of 30, six were already there"
- `QuokkaStore.playlistItems(_:)` → everything in it, directly-added and idea-sourced, deduped
- `QuokkaStore.removeFromPlaylist(_:itemIDs:)`

The old playlist → idea → item route still works and still matters; this is the other
direction, and no screen should have to know which one put something there.

## 9. The playlist summary

`Playlist.summary` and `Playlist.summarisedAt`, plus `Playlist.summaryIsStale`.

Three states, and they are genuinely different:

| State | What it means | What it should say |
|---|---|---|
| `summary == nil` | never summarised | offer to summarise |
| `summaryIsStale` | videos added since | show it, marked as behind |
| otherwise | current | show it |

`summary` is **not** `note`. `note` is the user's own writing and must never be overwritten by
something a model produced.

## 10. Where the summary comes from

Claude Code, over the MCP, on the subscription already on the machine — no API key, no
per-summary cost. The app writes `playlists.jsonl` and `library.jsonl` (now carrying
transcripts) into the mirror; `quokka_write_summary` appends to `summaries.jsonl`; the app
drains and clears it on next launch.

So the UI affordance is closer to "ask Claude to summarise this" than to a spinner: the work
happens on the Mac and lands on the next launch. Copy should not promise it is instant.

Requires **"Let Claude read your library"** in settings — the mirror is off by default, and
without it none of this exists.

## 11. Feedback said against your own saves, on a video's page (backend, 2026-10-01)

`state.patternFeedback(forItem: id) -> [PatternNote]` is up to three sentences comparing this
video's breakdown with what the person usually saves. Each has a stable `id` and a `sentence`.
Examples, word for word:

- "Opens the way you like — 7 of the 10 you broke down ask a question."
- "Faster than you usually save: 190 words a minute against your 150."
- "It does what most of your saves don’t: “Ends with an ask” — only 2 of 9 do."
- "It skips “Hook lands in 3 seconds”, which 8 of your 9 saves do."

It is **empty** while the Mind is early (fewer than 3 breakdowns) and when the video has no
transcript yet. Show nothing in that case rather than a placeholder. It belongs near the top of
the Breakdown, above the checks, because this is the part that is about *you*. Every sentence is
a count, so no "AI" label is needed. Rules, not a model.


---

# Handoff: Glass → Frontend (2026-10-01)

Quokka is back to two sessions. The Glass lane (tokens, `Glass*`, Chrome, TabBar, RootView,
every screen) moves to the single Frontend session. Everything Glass did is committed; nothing
is in flight.

## Commits

| Hash | What |
|---|---|
| `8a6f522` | `QuokkaDesign/GlassTokens.swift`: `Glass.smoke` / `.frost` / `.sky` + `GlassTint`, `Type.tab`, legacy note on `Sky.glass` |
| `99ce6ad` | `Chrome.swift`: glass `CircleGlyph(onSky:)` and `GlassPill`, `GlassGroup`, `.glassCard()`, `PressStyle(scales:)`. `ItemTile`: field-grey + photo glyph instead of a white hole |
| `14a6096` | `TabBar.swift`: smoked glass, icon + word, sliding white highlight |
| `20b4729` | `HomeView.swift`: hello 40pt higher, clear-glass pills and gear, white-glass Ready and waiting cards, 3 waiting rows |
| `21f80a9` | `.gitignore`: `build-*/`, so the per-lane build folders never get added |
| `9d575ec` | `docs/DESIGN.md`: tokens as they shipped |

## Waiting on Matthew

1. **OK on glass Home + tab bar.** Board: `build/screenshots/glass-compare.png` (Before · 17 Pro,
   Glass · 16e / 17 Pro / 17 Pro Max; rows: top, wall, empty). Nothing else gets glass until he
   says go or names a tweak (glass strength, how dark the bar is, tab words).
2. **Delete `Features/TranscriptAccess.swift`.** It has no callers (backend closed §7 and
   reworded its last comment in 98cb979). It stays until he OKs the delete.

## Remaining order (was Glass's)

1. After his OK: glass across Library, Studio, a video's Breakdown / Transcript / Save,
   playlist, idea, settings, import, add-a-link, then the share card. `CircleGlyph(ink:)` (the
   idea page's share) is still solid black. Decide it there.
2. **§11 `patternFeedback`** at the top of the Breakdown, above the checks, on **solid white**
   (read closely). Empty list → nothing, no placeholder, no AI label.
3. **For you → the Mind** (`state.mind`: `bets` open first then settled, `won` / `lost`;
   `state.notMe(id)` on every read and bet; lost bets visible). One open bet on Home's sky, plus
   a moment when one settles.
4. **Settings**: `state.connections` rows (both `.unavailable` with the backend's sentence;
   Instagram says "professional accounts" once live) and the `autoBreakdown` toggle.
5. **EmptyNote + share card → `QuokkaBuddy`**, default `.hands` build, never `.limbs`, after
   Matthew picks line or ink.
6. If Matthew picks `web/` for the vendor privacy/terms page (`docs/CONNECT.md`), it's a
   frontend page and the backend drafts the text.

## Sims and folders

- Simulators: `Quokka Sim glass` (17 Pro), `Quokka Sim glass 16e`, `Quokka Sim glass Max`. All
  shut down. Build folder `ios/build-glass` (gitignored now).
- Shots: `build/screenshots/glass-before/`, `glass-after/{16e,17pro-v3,promax}/`, drain frames
  in `glass-after/17pro/drain-sheet.png`. Use the `device-board` skill for every hand-off, with
  Before on all three sizes.
- To keep a sim's data between shots, `simctl install` over the app without uninstalling. A
  fresh sim needs `node scripts/seed-inbox.mjs`, then a launch with `-quokkaAddLinks "<tour.sh
  LINKS>"` and about 75s for real pictures.

## Gotchas

- **SwiftUI already has a `Glass` type.** The tokens extend it. Never declare a `Glass` enum.
- **Package floor is iOS 18 / macOS 14**, so `GlassTokens` is `@available(iOS 26, macOS 26)`.
  App code calls it freely; inside `QuokkaDesign`, guard it. Prove it with `swift build` in
  `ios/QuokkaDesign`.
- **Light-mode `.regular` glass on the sky goes pale cyan**, and white type on it measured
  3.2:1. Hence `Glass.sky` (`.clear` + `Sky.top` at 0.6 → 5.5:1). The tab bar needs
  `.environment(\.colorScheme, .dark)` to read as smoke.
- **Don't nest glass for a highlight.** In a container the shapes merge and the highlight
  vanishes. It's a white 0.16 fill with `matchedGeometryEffect`.
- **Glass controls use `PressStyle(scales: false)`**, because interactive glass answers the
  touch already.
- **Glass on flat paper reads grey.** Keep `Card` solid on paper, and use `.glassCard()` only
  over the sky or pictures. Transcripts, evidence and pattern feedback stay on solid surfaces.
- **Measure contrast from screenshot pixels** at the worst spot behind the glass. The numbers
  are in `docs/DESIGN.md`.
- **The drain snapshot (`drawHierarchy`) keeps glass**, verified by recording with
  `-quokkaDemoTransition YES`. Re-check it if the bar or the sky changes.
- **Fresh sims may shoot before YouTube thumbnails arrive**, so text or dark tiles appear in the
  Ready cards. That's an honest loading state, not a bug.
