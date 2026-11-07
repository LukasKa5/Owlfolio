# Dipwise and the Apple Design Awards

_November 2026._

## How it works

There's no application form for the Apple Design Awards. Apple's own team picks finalists from apps already on the App Store, usually from apps their editors have featured and followed. So the path is:

1. Ship.
2. Get featured, through App Store Connect › Featuring Nominations (text in `Ads/ContentKit.md`).
3. Keep improving where the judges look.

The categories (2025):
- Delight and Fun
- Innovation
- Interaction
- Inclusivity
- Social Impact
- Visuals and Graphics

Apple says winners aren't chosen by downloads or revenue.

## What winners have in common

| Trait | Examples | What it means for Dipwise |
|---|---|---|
| One idea, done completely | Flighty (flights), Crouton (recipes), CARROT Weather | The plan per stock, watched for you. Everything else serves it. |
| The system's own surfaces, used natively | Flighty's Live Activities, Things on every device | Widgets, Live Activities, Dynamic Island, Watch, Mac menu bar, Siri, iPhone Duo Desk Mode |
| Personality that's earned | (Not Boring) apps, CARROT, Duolingo-style characters | Dippy reacts to what really happens, sleeps when markets close, and never blocks a task |
| Inclusivity you can test | Apps with full VoiceOver, Dynamic Type, Audio Graphs | See the checklist below |
| Calm, clear hierarchy | Apple Stocks, Things | The most important number first; one action per card |
| No dark patterns | Award winners rarely run aggressive paywalls | Generous free tier, honest trial text, no pulsing buy buttons |

## Changed in this round

- **Home puts your money first.** The portfolio value and chart are now at the top, followed by alerts that need a decision, then the daily brief. Before, two cards pushed the value below the fold.
- **1D charts match the day.** A day that's up draws a green line, even if the stock opened higher than it closed.
- **Audio Graphs on every price chart.** VoiceOver can play the line as sound and read the range, the trend and the start and end values. The portfolio-vs-market chart now says who's ahead.
- **The stock price grows with Dynamic Type.**
- **The Pro button no longer pulses.** It was distracting, ignored Reduce Motion, and read as pushy.
- **VoiceOver details:** the Pro page dots say which one is selected, and the intro says it can be skipped.
- **European investors feel at home.** In Germany, Austria and Switzerland the "Popular" list starts with iShares MSCI World, Vanguard All-World and SAP on Xetra, and types read in their language ("Aktie", "Fonds").
- **Every promise is real.** Earnings and crypto are gone, because the data plan can't back them. What's left all works.

## Accessibility checklist before submitting

| Check | Status |
|---|---|
| Every button has a VoiceOver name, including icon-only ones | ✅ Checked across the app |
| Charts: VoiceOver value, scrubbing by swiping, Audio Graphs | ✅ |
| Dynamic Type: text grows to the largest sizes without being cut off | ✅ in code; check by eye at AX5 on iPhone SE size |
| Reduce Motion: Dippy, flights, the Pro card, the intro | ✅ |
| Colour is never the only signal: changes carry + or −, zones carry labels | ✅ |
| Contrast in light and dark mode | ✅ Earlier review; recheck any new screen |
| Voice Control: every control reachable by name | Test once on a device |
| Switch Control and Full Keyboard Access (Mac: ⌘N, ⌘R, ⌘1–3) | Test once |
| Localised in 8 languages, including VoiceOver strings | ✅ |

## What would still lift it

1. **A real Flock at launch.** A social feature with empty rooms hurts the Social Impact and Delight case. Seed it with TestFlight users.
2. **Sound design.** Award apps often have a small, signature sound, like a soft chime when an alert fires. Use a licensed one, played only with notifications on.
3. **App Store product page video.** 30 seconds, no voice, the real product (storyboard in `Ads/ContentKit.md`).
4. **A short accessibility statement** on the website. Judges and editors read them.
