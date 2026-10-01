# The Mind — Quokka learning who you are as a creative

Matthew, 2026-10-01: *"There should be a mind where, over time, it understands who you are as a
creative. You keep using that over and over again. You keep making bets."*

`TasteProfile` is the start of this: a snapshot of one library. The Mind is what it grows into.
It remembers across time, it is used everywhere in the app, and it **commits to bets** about the
person that later come out right or wrong, and it learns from which way they went.

---

## 1. What it is

One record per person, on their phone, describing them as a creative. It is rebuilt from
evidence and never typed in by hand.

| Evidence | Where it comes from | Owner |
|---|---|---|
| What they save | The library: platforms, creators, when, how often | Backend (exists) |
| What the videos they save do | Every `Breakdown`: hook kinds, pace, length, structure, the ending's ask | Backend (exists) |
| What they told us | Onboarding answers: what they make, where they post, what they want | Onboarding lane → backend store |
| What they post themselves | Connected Instagram / TikTok: their own videos, their own breakdowns, and the platform's real numbers | Backend (new, `CONTRACTS.md` §1) |
| What they do in the app | Used a hook, put a video on a playlist, wrote a script, dismissed a bet, said "not me" | Backend logs the event, views call it |

Rules, like `Breakdown` and `TasteProfile`. Every statement the Mind makes is a count somebody
could check. A model can add a written read on top later (`BACKEND-ASKS.md` §8), but it is
labelled as a model's opinion and never changes a read or settles a bet.

## 2. Reads and bets

The Mind says two kinds of thing.

**A read** is a standing observation about the past:

> You save hooks that open on a question — 7 of your last 10.

**A bet** is a prediction about the future that can be settled:

> I bet the next video you save will be under 30 seconds. *(9 of your last 12 were.)*
>
> I bet you'll use this hook within a week.
>
> I bet your next post holds better if it opens on a question than your last three did.

Every bet carries:

| Field | Meaning |
|---|---|
| `claim` | One sentence, second person, plain |
| `evidence` | The counts it rests on, as sentences, plus the item ids behind them |
| `settlement` | Exactly what decides it, and by when: *next save*, *within 7 days*, *your next connected post's plays vs your median* |
| `status` | `open`, `won`, `lost`, `expired` (nothing happened in the window), `withdrawn` (the person said "not me") |
| `madeAt`, `settledAt` | When |

**The track record is shown, not hidden.** "Won 12 of 19." A Mind that only shows its wins is a
horoscope. Lost bets stay visible, and each one makes the next bet in that area less confident.

**Confidence is a count, not a percentage the Mind made up.** "9 of your last 12" is the
confidence. If the evidence is thin (fewer than `TasteProfile.breakdownsToMatter`), the Mind
says it is early and makes at most one bet.

**"Not me"** on any read or bet withdraws it and becomes evidence: the person knows themselves
better than a count does.

## 3. Where it gets used — "over and over"

The Mind is not a screen. Each of these reads it:

| Place | What it changes | Lane |
|---|---|---|
| Onboarding's last beat | The Mind's **first bet**, from the answers alone, said by the dancing Quokka | Onboarding |
| Studio → **For you** | Becomes the Mind's home: reads, open bets, the track record | Glass |
| Home | One open bet on the sky, and a "won" moment when one settles | Glass |
| A video's Breakdown | Leads with the checks this person's saves care about most; "you usually save this kind of hook" | Glass reads, backend ranks |
| Ideas / script editor | Suggests hooks shaped like what this person saves *and* what won for them | Glass reads, backend ranks |
| Automatic feedback | Feedback on a video is phrased against the person's pattern ("faster than you usually save") | Backend |
| `quokka-mcp` | Claude can read the Mind, only when "Let Claude read your library" is on | Backend |

## 4. Privacy

Local-first like the library: stored in SQLite on the phone, never uploaded. The App Privacy
answer stays **Data Not Collected** as long as that holds. The MCP mirror carries the Mind only
behind the existing setting. Connecting an account (`CONTRACTS.md` §1) is what changes the
privacy answer, not the Mind.

## 5. Build order

1. **Backend:** `CreativeMind` in `QuokkaEngine` — reads from `TasteProfile` + breakdowns +
   answers, a `Bet` type, settlement rules, all pure and tested on macOS. Store tables
   `mind_bet` and `mind_event` (one migration). `firstBets(from: answers)` for onboarding.
2. **Onboarding:** the first bet at the end of onboarding, against the contract stub.
3. **Glass:** For you becomes the Mind; one bet on Home; the won/lost moment.
4. **Backend:** settlement from connected-account numbers once `Connect` is live.
