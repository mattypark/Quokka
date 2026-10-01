# Design — black, white and sky

**Current direction (2026-09-30).** Quokka takes someone else's video and shows what went well
in it — vidIQ-style, but on the phone. The look is about a third Nudgy's (a live-feeling sky
behind the header, big bold titles, white cards on paper) and the rest Quokka's own. It
replaces the Cosmos pass in [`DESIGN-REFS.md`](DESIGN-REFS.md), which is kept as history.

## Glass (2026-10-01) — the pass in progress

Matthew: *"the front end is honestly pretty bad … we're trying to go for that transparent glass
feel. And whenever it's black or white, then we're going for that feel."*

The structure stays: black, white and sky, the mark, Schoolbell and SF Pro, three tabs. What
changes is the **material**. Anything that floats over something else becomes glass, and the
black and white in the system become smoked glass and clear glass.

| Was | Becomes | How |
|---|---|---|
| Flat white `Sky.glass` pills on the sky | Clear Liquid Glass | `.glassEffect(.regular)` / `.buttonStyle(.glass)` |
| The black tab-bar capsule | **Black glass**: smoked, with content showing through it | `.glassEffect(.regular.tint(Ink.black.opacity(…)))` |
| White cards on paper | **White glass** wherever something scrolls under them. Solid white only where text is read at length | `.glassEffect(.regular.tint(.white.opacity(…)), in: .rect(cornerRadius: Radius.card))` |
| The white circle back button, ⋯, gear | Glass circles | `.glassEffect(.regular.interactive(), in: .circle)` |
| Pills and circles beside each other | One container, so they merge and morph like liquid | `GlassEffectContainer` + `glassEffectID` |

Rules for the pass:

- **Native first.** The deployment target is iOS 26, so Apple's Liquid Glass APIs are available.
  Hand-built blur-and-stroke imitations of glass are replaced by the native APIs, not kept beside them.
- **Glass needs something behind it.** A glass card on flat paper looks like a grey card. Put
  glass over the sky, over pictures (the wall, a video's hero), and over content scrolling under
  a bar. On plain paper use solid white.
- **Contrast is measured on the worst background behind the glass**, not on average. Transcripts,
  evidence and anything else read closely stay on solid surfaces.
- **Tokens first:** `QuokkaDesign/GlassTokens.swift` extends SwiftUI's own `Glass` (a type of
  our own by that name would make `Glass` ambiguous everywhere): `.smoke` (black glass, dark
  material + 0.7 black), `.frost` (white glass, 0.7 white) and `.sky` (clear glass on the sky,
  `.clear` deepened toward `Sky.top`). Tints in `GlassTint`, set from measured contrast: white
  on sky glass 5.5:1, ink on frost 19:1, resting tab labels 5.2:1. Glass versions of the
  controls live in `Components/Chrome.swift` (`GlassPill`, `CircleGlyph(onSky:)`, `GlassGroup`,
  `.glassCard()`). No view calls `.glassEffect` directly.
- Load the ECC `liquid-glass-design` skill before writing any of it.
- Show Matthew **Home + the tab bar** in glass before rolling it across every screen.

## The dancing Quokka (onboarding, 2026-10-01)

The mark grows a body and dances. Matthew: *"the Quokka should be doing some dancing animations
in the beginning … content creating, like a phone … square hands instead of circles."*

| Part | Spec |
|---|---|
| Head and body | The mark itself: the square, the eyes (`MarkEyes`), the smile (`MarkSmile`), so it blinks the same way. Line style on the sky, following the rule below. Show Matthew the filled ink version beside it once, because a dancing figure may earn the exception |
| Arms and legs | Lines at the mark's stroke weight (6.27% of the side), with one bend each |
| **Hands and feet** | **Squares, not circles.** Square caps and mitred joins everywhere, so the eyes are the only round thing in the drawing |
| The phone | A tall glass rectangle with a lens dot, held in one square hand |
| Poses | Filming (phone up at arm's length), selfie (phone turned back at its face), scrolling (thumb moving), reading (phone held low, eyes down) |
| Moves | Bounce, two-step, arm pump, a flip (scaleX through 0), a wave. Picked at random with uneven gaps, like the blink, so the loop never feels like a loop |
| Where | Large and centred on the first screen (about 40% of the height). On later steps it shrinks to the top, carried across with `matchedGeometryEffect`, and each step sets its pose |
| Motion | `KeyframeAnimator` / `PhaseAnimator` on transforms only. Under Reduce Motion it holds one still pose and does not dance |
| Code | `QuokkaDesign/Sources/QuokkaDesign/Buddy/`, a vector drawing that is sharp from 40pt to 300pt, so empty states and the share card can reuse it later |

## The mark

Matthew's logo: a black square with two round eyes and a smile. The master is
`assets/logo/quokka-mark.png`; `QuokkaMark.swift` redraws it as vector shapes from measured
proportions, so it is sharp at 16pt and can blink.

| Part | Proportion of the side |
|---|---|
| Eyes | 13.3% across, centred at 24.95% and 74.75% across, 51.3% down |
| Smile | round-capped quadratic from 42.2% to 57.2% across at 59.6% down, dipping to 64.2%; stroke 6.27% |

It is the app icon (62% of a white canvas, as the master), the extension icons (full-bleed at
16–48px, where white margin would lose the face), the corner of the sky, the share-sheet
confirmation and every empty state. `scripts/render-icon.swift` renders all icon sizes.

Inside the app the square is never filled (Matthew, 2026-09-30): `QuokkaMark(style: .line(…))`
draws its outline, eyes and smile at one weight (the smile's 6.27%) in one colour -- white on
the sky, ink on paper. The filled black square stays for the icons only.

## Tokens

| Role | Value | Contrast |
|---|---|---|
| Brand, primary text, tab bar | `#0A0A0A` | paper 18.4:1 |
| Page | `#F3F5F8` cool paper | — |
| Cards | `#FFFFFF` | — |
| Secondary text | `#5E6573` | paper 5.4:1 |
| Tertiary text | `#646B78` | paper 4.9:1 |
| Sky gradient | `#1560D4` → `#2A7FE3` → `#4E9DEB`, with an 18% shade low down | white on top 5.6:1 |
| Sky as ink: links, passed checks, primary button | `#1A66D1` | white 5.4:1, paper 5.0:1 |
| Sky tint: chips behind blue text | `#E7F1FD` | accent on it 4.8:1 |

Blue means *this part analyses*: the sky, a passed check, the button that does something to a
video. Black is the brand and everything else.

## Type

Two faces, Matthew's pick (2026-09-30): **Schoolbell** and **SF Pro**.

| Face | Where | Why |
|---|---|---|
| **Schoolbell** (Font Diner, Apache 2.0, bundled) | Screen titles (38), the onboarding headline (46), the date on the sky, empty-state lines, "What worked", playlist and creator titles, the share sheet's "Saved to Quokka", the extension popup's wordmark | The lines with a voice -- the mark talking, the way Nudgy's hand is Mushy talking |
| **SF Pro** | Everything read for information: transcripts, hooks as said, evidence, captions, controls -- and every number | Someone else's words have to read as exact, and a hand-drawn digit next to another reads as sloppy |

`Type.hand(size)` sets Schoolbell 12% larger than asked, because its x-height runs small beside
SF Pro, and relative to `.title` so it follows Dynamic Type. Never tracked tighter -- a hand face
collides. Body is 16 regular; section labels are 12 semibold, uppercase, tracked 1.1.

## Screens

| Screen | What is on it |
|---|---|
| **Home** | Sky header: the mark, the date, a gear; three rings (saved, transcribed, waiting); glass pills to paste a link or import. Then on paper: *Ready to break down* (hook + check dots), *Needs a transcript* (Transcribe button), *Recently saved* |
| **Library** | Bold title, search pill with a colour wheel, platform chips, the masonry grid |
| **Studio** | Playlists, Ideas (the planner and script editor), Creators |
| **Breakdown** (a video) | Hero card; tabs **Breakdown** (what worked: ring + seven checks with evidence; hook with timing and *Use this hook*; pace; beats; ending), **Transcript** (timed lines, search, share), **Save** (playlists, more from the creator) |
| **Tab bar** | Smoked glass floating over the page; icon and word per tab, the open one on a white highlight that slides |
| **Onboarding** | Being rebuilt (2026-10-01, `docs/SESSION-ONBOARDING.md`): the dancing Quokka with a phone, connect Instagram / TikTok, save anyone's video, a breakdown filling in live, automatic feedback, the Mind's first bet |

## What stayed from the Cosmos pass

Pushed pages instead of sheets (`Route`), the masonry grid at native aspect ratio, search by
word and colour, the floating Organize / Add / Share / More pill on a playlist, and SF Pro as
the only face so far.
