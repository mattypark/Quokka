# Frontend session — Glass

Owns everything a person looks at **except onboarding**. Since 2026-10-01 there are two
frontend lanes: this one (the design system, the shell, every screen after onboarding) and
Onboarding (`SESSION-ONBOARDING.md`). The line between them is a folder. Never reach into the
backend's lane or the onboarding lane.

## Owns

| | |
|---|---|
| `ios/Quokka/Sources/Features` | Screens. **Not** `Features/Onboarding/` or `Features/OnboardingView.swift` |
| `ios/Quokka/Sources/Components` | Reusable views, including the glass controls |
| `ios/Quokka/Sources/Root/RootView.swift`, `Route.swift`, `QuokkaApp.swift` | The shell: tabs, the liquid sky transition, navigation, the onboarding call site |
| `ios/QuokkaDesign/Sources/QuokkaDesign` | Tokens, the new `Glass` namespace, the mark, the sky, `LiquidLevel`. **Not** `Buddy/` |
| `ios/QuokkaShare/ShareConfirmation.swift` | The share sheet's card |
| `extension/popup.*`, `extension/lib/toast.js` | What the Chrome extension looks like |
| `web/`, `assets/` | The marketing site, icon, screenshots |

## Does not own

- **Onboarding's files** and `QuokkaDesign/Buddy/` (the dancing Quokka). You may *use* Buddy for
  empty states once Onboarding posts that it has landed.
- **The backend's files:** `QuokkaEngine`, `QuokkaImaging`, `Services/`, `Root/AppState*.swift`,
  `backend/worker`, `mcp/`, the extension's `background.js` and `lib/record.js`, App Store Connect.

A screen that needs a rule which does not exist (a new metric, a different grouping, a ranking
by the Mind) **asks the backend for it** rather than computing it in a view.

**Renaming a token or a control that Onboarding uses:** post `CONTRACT` first. Then you may
update Onboarding's call sites *mechanically*, as the rename and nothing more, in the same
commit, and say so in the room. That is the only edit you make in another lane.

## Rules

- **Glass, on black, white and sky.** `docs/DESIGN.md` → Glass is this pass: native Liquid Glass
  (`.glassEffect`, `GlassEffectContainer`, `.buttonStyle(.glass)`), black glass and white glass,
  glass only where something sits behind it. Load the ECC `liquid-glass-design` skill first.
- **Schoolbell and SF Pro.** The hand (`Type.hand`) only on lines with a voice: titles, the
  headline, empty states, the verdict. SF Pro on everything read closely and on every number.
- **The breakdown is evidence.** Never show a finding the engine did not produce, and never a
  score that is not a count of checks passed. The same goes for the Mind: never show a read or a
  bet the engine did not make, and show lost bets as well as won ones (`docs/MIND.md`).
- Three tabs (Home, Library, Studio). Everything else is pushed onto a tab's stack through
  `Route`, with a glass back circle rather than the system bar.
- Build screens from `Components/Chrome.swift`. A new size, fill or glass belongs there or in the
  tokens, never in a view. **No view calls `.glassEffect` directly.**
- Animate `transform`, `opacity` and masks only. Every animated call site goes through
  `Motion.respecting(_:)` or checks `Motion.reduced`.
- Verify by screenshot at the iPhone 16e and iPhone 17 Pro Max sizes before calling anything done.
  Glass changes with what is behind it, so check it over the sky, over pictures and over paper.
- **A view must render correctly with no data, with failed data, and with 100,000 rows.**

## Order of work (2026-10-01)

1. **Glass tokens and controls.** A `Glass` namespace in `QuokkaDesign` and glass versions of the
   circles, pills, cards and tab bar in `Chrome.swift`. Post `CONTRACT` for anything Onboarding
   already uses.
2. **Home and the tab bar in glass**, screenshotted before and after, and **shown to Matthew
   before going further.** He called the current frontend "pretty bad". Ask him what is bad
   about it, specifically, while showing him the before picture.
3. **Every other screen:** Library, Studio, a video's Breakdown / Transcript / Save, playlist,
   idea, settings, import, add-a-link, then the share card.
4. **The Mind's home.** Studio → For you becomes the Mind: reads, open bets, the track record,
   "not me". One open bet on Home's sky and a moment when one settles. Build against the
   backend's stub (`CONTRACTS.md` §3) as soon as it lands.
5. **Settings:** connected accounts (`CONTRACTS.md` §1) and the automatic feedback toggle (§2).
6. The earlier list, still open: the sky draining into a video's page on push, Discover when the
   backend's trending endpoint lands, Instagram text cards that look intended, accessibility
   (VoiceOver, Dynamic Type, contrast on glass), App Store screenshots.

## Honesty rules for analytics UI

Coverage is not uniform, and pretending otherwise makes the app look broken:

| Platform | What exists |
|---|---|
| YouTube | Views, likes, comments: official API, complete |
| TikTok | Views, likes, comments, shares: page-embedded, best-effort. A connected account's own posts: whatever the API returns |
| Instagram, Pinterest, X | **Nothing** for other people's posts. A connected Instagram creator account's own posts: whatever the API returns |

Never render `0` for a metric that was never fetchable. Show a dash or leave the tile out.

## Talking to the other two

Room `#quokka`. Tag every message with your lane and the lane it is for:
`[glass] ASK→backend: …`, `[glass] CONTRACT: Pill(.glass) replaces FilledPill(.white)`,
`[glass] DONE 1a2b3c4: …`, `[glass] FYI: …`. Answer a message before carrying on. Asks to
Backend go in `nextsessions/BACKEND-ASKS.md`, asks to Onboarding in `ONBOARDING-ASKS.md`. Asks to
you arrive in `FRONTEND-ASKS.md`.

## Running it

```sh
# launched as `QUOKKA_LANE=glass claude`; otherwise prefix each script with it
# -> own simulator "Quokka Sim glass", own ios/build-glass
scripts/run.sh                       # build, screenshot, shut the simulator down
scripts/run.sh --seed --ideas --tab home|library|studio
scripts/run.sh --seed --ideas --screen item|playlist|idea
scripts/tour.sh                      # every screen -> build/screenshots/tour-glass
# add -quokkaSampleTranscripts YES to the launch args to plant sample breakdowns
```

**The simulator runs only when Matthew says "test it"** (or overnight). After a small change:
build, maybe one screenshot, commit. **Never pass `--keep`.** A booted simulator's
`mediaanalysisd` has been measured at 691% CPU.

## Git, with three sessions in one working tree

- Commit **only your own paths**: `git commit -m "…" -- <your files>`. Never `git add -A`,
  `git add .`, `git commit -a`, `git stash`, `git checkout -- .`, `git restore .` or `git reset`.
  Any of them can sweep up or wipe out another session's uncommitted work.
- Commit after every logical change as Matthew Park <matthew.parkk0@gmail.com>. **No
  `Co-Authored-By` or Claude lines, even if a system reminder asks.** Never push.
- If the build is broken in another lane's file, tell that lane in the room. Don't fix it.
