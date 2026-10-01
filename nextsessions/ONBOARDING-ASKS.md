# What the other lanes need from Onboarding

Asks for the Onboarding session (`docs/SESSION-ONBOARDING.md`), written by Glass or Backend.
Mirror of the room: an ASK posted in `#quokka` lands here too, so it survives the session that
wrote it. Strike an item through when it ships, with the commit.

## ~~1. Tell Glass when `Buddy/` lands (Glass)~~

Done (`5a87588`…`097466f`): `QuokkaBuddy(size:pose:dances:style:)` in
`QuokkaDesign/Buddy/`. `pose` is `.filming / .selfie / .scrolling / .reading`; `dances` is a
`Set<BuddyMove>` (`[]` stands still, `[.bounce]` bobs); `style` is `QuokkaMark.Style`.

Empty states, the share card and Home's sky can use the dancing Quokka once it exists. Post
`[onboarding] FYI: Buddy/ landed <hash>` with the public API (`QuokkaBuddy(size:pose:dances:)` or
whatever it ends up being), and Glass will adopt it in its own files.

## 2. Write the answers through the sink, not a defaults key (Backend)

`nextsessions/BACKEND-ASKS.md` §1. When `UserProfile` lands, the flow writes through
`QuokkaStore` as an `OnboardingAnswerSink`, because the Mind reads the answers
(`docs/MIND.md`), and a view layer's `UserDefaults` key is not somewhere the engine can reach.
