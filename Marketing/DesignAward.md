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

## Habit and money apps Apple has honored

| App | Recognition | What makes it work | Taken into Dipwise |
|---|---|---|---|
| Streaks | Apple Design Award winner | One daily ritual, huge tap targets, nothing else on screen | The one-minute daily brief, and Home starts with what matters |
| Gentler Streak | Apple Design Award winner | A kind character, rest days that never break your streak, no guilt | Dippy, and weekends are now rest days for the streak |
| Copilot Money | 2024 finalist, Innovation | Money made calm: clear totals first, an inbox of things to review | Home leads with your value; fired alerts form a short "What next?" list |
| Opal | 2025 finalist, Social Impact | Turning a habit you want into a gentle daily score | Streaks and achievements tied to checking in, not to trading |
| Vocabulary | 2025 finalist, Visuals and Graphics | One beautiful card a day, living mostly in widgets | Widgets that read at a glance, with Dippy in the same corner of each one |

The common thread: one calm idea, a character or tone that's kind, the system's own surfaces (widgets, Watch), and nothing that punishes you.

Sources: [Streaks](https://apps.apple.com/us/app/streaks/id963034692), [Gentler Streak](https://go.sketch.com/blog/gentler-streak/), [Copilot Money](https://9to5mac.com/2025/06/26/copilot-money-is-the-budgeting-app-youve-been-looking-for/), [2025 winners and finalists](https://www.macstories.net/news/2025-apple-design-awards-winners-and-finalists-announced/).

## Changed in the latest round (November 12)

- **Contrast measured, not guessed.** Every text color was checked against WCAG: light-mode green deepened slightly (now 5.7:1 on the canvas, 5.4:1 on its own tinted chips), light-mode amber deepened so icons pass 3:1. The Pro badge keeps its own amber.
- **Increase Contrast supported.** Secondary text, green, red and amber have high-contrast versions that iOS switches to automatically.
- **Largest text sizes checked by eye.** Today's change no longer breaks into "+0,8 / %" and "to- / day", and alert cards stack the price under the name instead of hiding the name.
- **Nothing readable is dimmed.** Dippy's status line was a disabled button, which greyed its text; it now stays full strength.
- **One simple reward loop:** a daily streak, three daily quests (+10 XP each), levels, and achievements with stars that earn Dippy's outfits. Streak freezes, chests and weekly goals are gone.
- **Country caps** instead of tiny flags, readable even on a widget.
- **Ask Dippy** knows every screen and setting and takes the user there.

## Changed in the round before (November 8)

- **One stage for the whole intro.** Every step's hero gets the same space. The iPhone on the Home Screen step and the lock-screen step is now identical in size and place, the watch fills the same stage, and Dippy is one size on every step. Steps no longer shrink their text to fit; at very large text sizes they scroll instead, so Dynamic Type always works.
- **After buying Pro, the same devices.** "Pro, everywhere you are" now shows the real iPhone with the live Home Screen widgets, the real Apple Watch, and the Mac menu bar panel. Before, it showed outline drawings of devices.
- **Logos in the Flock pulse** on Home, as everywhere else in the Flock.
- **Honest freshness under every price:** "Updates every 15 minutes" for US stocks, and "Closing price on Xetra · Alerts checked at the close" for other exchanges.
- **Weekends are rest days for the streak,** like the market's.
- **German, Austrian and Swiss users** see the world ETFs and big German names first when picking stocks in the intro.
- **The paywall sells yearly and monthly only.**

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
| Contrast in light and dark mode | ✅ Measured November 12; high-contrast colors added |
| Voice Control: every control reachable by name | Test once on a device |
| Switch Control and Full Keyboard Access (Mac: ⌘N, ⌘R, ⌘1–3) | Test once |
| Localised in 8 languages, including VoiceOver strings | ✅ |

## What it still needs before Apple would shortlist it

Honest and in order of impact. The first four only real users and real devices can provide.

1. **Real devices, real people.** Run the whole `TESTING.md` on an iPhone, an iPad, a Mac, a Watch and an iPhone Duo. Watch five people do the intro without helping them; fix every place they hesitate. Judges notice friction no simulator shows.
2. **Performance you can measure.** Launch to Home under one second and no dropped frames when scrolling Home, a stock and the Flock (Xcode › Instruments › Animation Hitches) on a two-year-old iPhone.
3. **Native-speaker review of the seven translations.** They're machine-made. German first, since DACH is your launch market.
4. **A living Flock.** Seed it with TestFlight users so no screen launches empty.
5. **One signature moment.** Winners have one thing people show their friends. Dipwise's best candidate: the alert landing, with Dippy flapping, a soft custom haptic pattern and a short licensed chime. Make that moment feel incredible.
6. **App Store presence.** The Playful screenshots, the header video and a 30-second App Preview, plus a featuring nomination 6–8 weeks before launch (App Store Connect › Featuring Nominations).
7. **Accessibility proven, not assumed.** One full pass on a device with VoiceOver, one with Voice Control ("Tap Add Stock"), one with Full Keyboard Access on the Mac, and one at the largest text size on the smallest iPhone. Publish a short accessibility statement on the website.
8. **Small polish left from this audit.** At the very largest text sizes a few long words hyphenate inside cards (the free plan card on Alerts, "anonymous" on the Flock). Shorter copy at those sizes would read better.

## What would still lift it

1. **A real Flock at launch.** A social feature with empty rooms hurts the Social Impact and Delight case. Seed it with TestFlight users.
2. **Sound design.** Award apps often have a small, signature sound, like a soft chime when an alert fires. Use a licensed one, played only with notifications on.
3. **App Store product page video.** 30 seconds, no voice, the real product (storyboard in `Ads/ContentKit.md`).
4. **A short accessibility statement** on the website. Judges and editors read them.
