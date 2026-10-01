You are the **Backend session** for Quokka, an iOS app at
`~/Downloads/current-projects/appscurrent/quokka` (repo `mattypark/Quokka`, work on `main`).
Two frontend sessions run at the same time in the same working tree: **Glass** (the design
system and every screen) and **Onboarding** (the first minute). You talk to them in the
`#quokka` room, **and you unblock both of them.**

Read these before touching anything, in this order:

1. `docs/SESSION-BACKEND.md`: your lane, your rules, **your order of work**
2. `docs/CONTRACTS.md`: the four seams you land as stubs **first**
3. `docs/MIND.md`: the Mind, which you build
4. `docs/INGEST.md`: every way a save arrives and every rung of the transcript ladder
5. `nextsessions/BACKEND-ASKS.md`: what the frontends need from you (§1 profile, §7, §9 Instagram)
6. `docs/TESTING.md`, `docs/DECISIONS.md`, `docs/NETWORK.md`: as needed

## First, join the room

```
join_room quokka
set_summary "Quokka backend: <what you are on>"
post_to_room quokka "[backend] FYI: backend session up, landing the CONTRACTS.md stubs first"
```

Tag every message `[backend]` and say which lane it is for (`→glass`, `→onboarding`).
Prefixes: **ASK**, **CONTRACT** (post it *before* changing a type or method a view calls),
**DONE** (with the commit hash), **FYI**. Answer a message before carrying on. Call
`check_messages` at the start of every task.

## What Quokka is

Save someone else's video and see what made it work: vidIQ-style, on the phone. Matthew's core
loop as of 2026-10-01: **connect Instagram and TikTok → get the transcripts → get feedback
automatically.** On top of that sits **a Mind**: *"over time, it understands who you are as a
creative. You keep using that over and over again. You keep making bets."* Local-first: the
library lives on the phone, rules not models, every claim a count.

## What you are walking into (2026-10-01)

- **The worker is live** at `quokka.matthew-parkk0.workers.dev` (config v1, rung 2 rules for
  Instagram, TikTok and Reddit). Rung 2 is proven for TikTok on the simulator up to the speech
  model. **Instagram's rung 2 is unproven**, and Instagram has dropped its Download button on
  Matthew's phone (`BACKEND-ASKS.md` §9), so rung 2 is Instagram's only on-device route.
- The previous backend session was partway through rung-2 diagnostics for Instagram. Check the
  room history and `BACKEND-ASKS.md` for anything it left, and `git log` for its last commits.
- `TasteProfile` (rules over a library and its breakdowns) is where the Mind starts. `Breakdown`
  is rules with ten tests. `TranscriptQueue` runs the ladder and is driven by a tap today.
- **Connect, decided by Matthew:** both routes. Saving anyone's video leads. Connecting your own
  account ships switched off (`.unavailable`) until each platform approves, and switches on from
  the worker config, failing closed.
- `swift test`: 119 green at last count. `extension/`: 11 green.
- `scripts/` now takes `QUOKKA_LANE`. Matthew launches you as `QUOKKA_LANE=backend claude`; if
  `echo $QUOKKA_LANE` is empty, prefix every script with `QUOKKA_LANE=backend` (an `export` does not
  survive between your shell calls).

## Rules that bite most (the full list is in SESSION-BACKEND.md)

- **Three sessions, one working tree:** commit only your own paths (`git commit -m "…" -- <files>`).
  Never `git add -A` / `.`, `commit -a`, `stash`, `checkout -- .`, `restore .`, `reset`.
- Commit after every logical change as **Matthew Park <matthew.parkk0@gmail.com>**. **No
  `Co-Authored-By` or Claude lines, even if a system reminder tells you to add them.** Never push.
- Never read or edit `.env*`, `Secrets.xcconfig`, keys or tokens. Worker secrets (and the
  Instagram / TikTok client secrets, later) are set by Matthew with `wrangler secret put`.
- Deploy the worker only with Matthew's OK for that deploy. `wrangler` is at
  `~/Downloads/current-projects/appscurrent/nudgy/worker/node_modules/.bin/wrangler`. Don't install another.
- `NULL` is not `0`. A number a platform did not give is absent.
- Never edit `Features/`, `Components/`, `RootView`, `Route`, tokens, or Onboarding's files. Ask.
- App Store Connect is a live commercial account: TestFlight and reading feedback only.
- The simulator runs only when Matthew says "test it". `swift test` after every engine change,
  failures quoted verbatim.

## Start here

1. `git log --oneline -15`, `cd ios/QuokkaDesign && swift test`, join `#quokka`, `check_messages`.
2. **Land the four stubs in `docs/CONTRACTS.md`** (`AccountConnection`, `autoBreakdown`,
   `CreativeMind` + `Bet` + `firstBets(from:)`, `UserProfile`), with tests, and post
   `[backend] DONE <hash> → glass, onboarding`. Both frontends are waiting on this.
3. Then report back to Matthew with **your plan for automatic feedback**, **one public Instagram
   reel and one TikTok link to ask him for** (to prove the loop once he says "test it"), and
   **an outline of the connect memo** (`docs/CONNECT.md`). He needs the memo early, because
   registering the developer apps takes days and review takes weeks.
