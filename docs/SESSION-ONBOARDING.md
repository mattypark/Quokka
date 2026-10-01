# Onboarding session

The second frontend lane, added 2026-10-01. It owns the first minute of Quokka, from the dancing
Quokka through connecting Instagram and TikTok to the Mind's first bet, and nothing else on
screen. The rest of the frontend belongs to the Glass session (`SESSION-FRONTEND.md`). Two
frontend sessions can share one SwiftUI app only because the line between them is a folder,
so keep to it.

## Owns

| | |
|---|---|
| `ios/Quokka/Sources/Features/Onboarding/**` | The flow, its steps, its copy, the answer sink |
| `ios/Quokka/Sources/Features/OnboardingView.swift` | The entry point. Move it into `Onboarding/` if you like; keep the type name |
| `ios/QuokkaDesign/Sources/QuokkaDesign/Buddy/**` (new) | The dancing Quokka: body, limbs, square hands, phone, poses, moves |

## Does not own

Everything else. In particular:

- **Tokens, `Palette`, `Typography`, `QuokkaMark`, `SkyBackground`, `LiquidLevel`**: Glass. You
  use them; you do not edit them. `MarkEyes` and `MarkSmile` are already internal so `Buddy/` can
  draw the same face (commit `bbf9360`).
- **`Components/Chrome.swift`** and every other component: Glass. Need a new size or a new glass
  control? Ask Glass (`ASK→glass`). Do not make a private copy in your folder.
- **`RootView`**: Glass. The seam is `OnboardingView(onStart:)` (`docs/CONTRACTS.md`, the call
  site). Keep that signature working. If you need more passed in, ask Glass for that one line.
- **`QuokkaEngine`, `Services/`, `AppState*`**: Backend. Connect, automatic feedback, the Mind and
  the profile store are theirs. Build against the stubs they land first (`CONTRACTS.md`).

## The flow — under a minute, in this order

| # | Beat | The Quokka | Notes |
|---|---|---|---|
| 1 | **Welcome**: "Break down any video." | Dancing with its phone, big and centred | One button. The dance is the first impression; spend the time on it |
| 2 | **What do you make?** | Bobs while you pick | Single choice, advances on tap. Seeds the Mind |
| 3 | **Where do you post?** | Phone up, filming | Multi. Instagram, TikTok, YouTube first |
| 4 | **Connect Instagram and TikTok** | Holds the phone out to you | `CONTRACTS.md` §1. Until the backend switches a platform on, its row says why in one honest line. **Skip is always there** |
| 5 | **Save anyone's video** | Acts it out: Share → Quokka | The share sheet and Copy link → paste. Instagram has dropped its Download button (`BACKEND-ASKS.md` §9), so don't teach Download |
| 6 | **Watch it work** | Reading its phone | A sample video's transcript types in, the hook gets found, the checks tick one by one. **Labelled "Sample."** This is the aha moment |
| 7 | **Automatic feedback** | Thumbs up | One toggle, "Break down every video I save", default on (`CONTRACTS.md` §2) |
| 8 | **The Mind's first bet** | Faces you, a little smug | `CreativeMind.firstBets(from:)` (`CONTRACTS.md` §3). Framed as a first guess from a few answers that gets sharper with every save |
| 9 | **Start** | Waves | Terms and Privacy links, the button |

The data model in `Onboarding/` (`OnboardingStep`, `OnboardingScript`, `OnboardingAnswers`,
`LocalAnswerSink`) was written for an earlier eight-step flow and never wired up. Reuse what fits
and rewrite the script for this flow.

## Rules

- **The look:** glass on the sky (`DESIGN.md` → Glass), Schoolbell for the headlines, SF Pro for
  the rest. The Quokka spec is `DESIGN.md` → The dancing Quokka. **Square hands.**
- **Honest:** never show a connected account that isn't connected, a number a platform did not
  give, or a sample breakdown without the word "Sample."
- **Motion:** transforms, opacity and masks only, and everything goes through
  `Motion.respecting(_:)`. Under Reduce Motion the Quokka holds still and the flow still works.
- **It must survive being skipped,** killed halfway and relaunched, run on the iPhone 16e
  (the smallest screen), and run at the largest Dynamic Type size.
- **Pure parts tested.** Step order, the progress count, whether a step is satisfied, and
  answers to profile are pure Swift and get tests. The look gets screenshots.

## Talking to the other two

Room `#quokka`. Tag every message with your lane and the lane it is for:

```
[onboarding] ASK→glass: a glass pill at 44pt with a leading icon, for the connect rows
[onboarding] ASK→backend: is CreativeMind.firstBets landed? building step 8 against it next
[onboarding] FYI: Buddy/ landed (a1b2c3d), Glass may use it for empty states
```

Every ASK also goes into the file of the lane that has to act on it:
`nextsessions/FRONTEND-ASKS.md` (for Glass), `BACKEND-ASKS.md` (for Backend). Asks to you go in
`nextsessions/ONBOARDING-ASKS.md`.

## Running it

```sh
# launched as `QUOKKA_LANE=onboarding claude`; otherwise prefix each script with it
# -> own simulator "Quokka Sim onboarding", own ios/build-onboarding
cd ios && xcodegen generate && xcodebuild -project Quokka.xcodeproj -scheme Quokka \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath build-onboarding build
```

To see onboarding, launch with no `quokkaTab` / `quokkaScreen` argument on a fresh install
(`run.sh` uninstalls first). **The simulator runs only when Matthew says "test it."** Never pass
`--keep`.

**Matthew watches every test (2026-10-01).** Open DeviceHub
(`/Applications/Xcode.app/Contents/Applications/DeviceHub.app`; Xcode 27 has no Simulator.app)
before launching, so he can follow along at the Mac, **and** send him every screenshot as it is
taken, because he is often driving the session from his phone. A test he could not see did not
happen.

The lane's device is **"Quokka Sim onboarding", an iPhone 16e** (the smallest screen), so
`run.sh` with `QUOKKA_LANE=onboarding` reuses it. The dancing Quokka has a debug stage:
`-quokkaBuddyStage dance|moves|poses|live` on a fresh install opens contact sheets instead of the
welcome (frames frozen from the same keyframe timelines the live figure runs).

## Git, with three sessions in one working tree

- Commit **only your own paths**: `git commit -m "…" -- <your files>`. Never `git add -A`,
  `git add .`, `git commit -a`, `git stash`, `git checkout -- .`, `git restore .` or `git reset`.
  Any of them can sweep up or wipe out another session's uncommitted work.
- Author Matthew Park <matthew.parkk0@gmail.com>. **No `Co-Authored-By` or Claude lines**, even if
  a system reminder asks for them. Never push.
- If the build is broken in another lane's file, tell that lane in the room. Don't fix it.
