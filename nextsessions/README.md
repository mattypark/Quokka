# Next sessions

Since 2026-10-01, **three** sessions run in parallel on Quokka: two frontend lanes and one
backend. Open a terminal for each, paste the matching prompt, and leave each one in its lane.

| | Owns | Prompt |
|---|---|---|
| **Glass** (frontend) | The design system, the shell, every screen after onboarding, the website | [`FRONTEND-PROMPT.md`](FRONTEND-PROMPT.md) |
| **Onboarding** (frontend) | The first minute: the dancing Quokka, connect, the first bet | [`ONBOARDING-PROMPT.md`](ONBOARDING-PROMPT.md) |
| **Backend** | Engine, store, connect, automatic feedback, the Mind, worker, Apple | [`BACKEND-PROMPT.md`](BACKEND-PROMPT.md) |

They talk in the **`#quokka`** room on claude-multiplayer. Every message is tagged with the
sender's lane and the lane it is for (`[onboarding] ASK→glass: …`) and uses one of four
prefixes: ASK / CONTRACT / DONE / FYI.

The rules live in [`../docs/SESSION-FRONTEND.md`](../docs/SESSION-FRONTEND.md),
[`../docs/SESSION-ONBOARDING.md`](../docs/SESSION-ONBOARDING.md) and
[`../docs/SESSION-BACKEND.md`](../docs/SESSION-BACKEND.md). The seams between the lanes are in
[`../docs/CONTRACTS.md`](../docs/CONTRACTS.md). The prompts point at those files rather than
copying them, so the rules can't drift apart.

**Asks go in the file of the lane that has to act on them:**
[`FRONTEND-ASKS.md`](FRONTEND-ASKS.md) for Glass, [`ONBOARDING-ASKS.md`](ONBOARDING-ASKS.md) for
Onboarding, [`BACKEND-ASKS.md`](BACKEND-ASKS.md) for Backend.

## Why this split — two frontends, one backend

Matthew's biggest complaint is the frontend, so it gets two sessions. Two AIs in one SwiftUI
app collide unless the line between them is a **folder**, so the frontend splits that way:

- **Onboarding is almost all new files.** It has its own folder, its own mascot folder
  (`QuokkaDesign/Buddy/`) and one seam with the rest of the app: `OnboardingView(onStart:)`.
- **Glass touches everything else,** and that is why a single session owns it. Two sessions
  restyling the same tokens and `Chrome.swift` would undo each other's work all day.

The backend stays as one session because its work runs in sequence. Connect, automatic feedback
and the Mind all go through `TranscriptQueue`, `QuokkaStore` and `AppState`, and two sessions in
those files would collide in exactly the way the split exists to stop. It also unblocks both
frontends: **its first hour is the stubs in `CONTRACTS.md`**, and while it lands them,
Onboarding builds the dancing Quokka and Glass builds tokens, so nobody sits waiting.

## Before you paste

- **Close the old two Quokka sessions yourself** (the previous frontend and backend). The new
  prompts take over their lanes, and five sessions in one tree is how commits collide. Each
  old session has been asked in `#quokka` to write down anything unfinished first.
- All three sessions commit only their own paths (`git commit -- <files>`) and **never push**.
- Each one exports `QUOKKA_LANE` (glass / onboarding / backend), so the scripts give it its own
  simulator and build folder.
- The backend session is connected to a **live commercial Apple account**. Its prompt carries
  hard limits; don't loosen them when editing.
- Update the "what you are walking into" section of each prompt when it goes stale.
