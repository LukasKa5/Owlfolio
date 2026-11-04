# Is Dipwise ready, and how does it get to €10,000 a month?

_November 2026. Estimates, not promises: Dipwise has no real users yet._

## Ready for the App Store?

The app is close, the business isn't yet. Before submitting:

1. Licensed market data and the backend running (quotes, push alerts, earnings). Without it the core promise, "Dippy taps you the moment it dips", depends on background refresh and is not instant.
2. The steps in `PUBLISHING.md`: App Store record, support email, hosted privacy policy, Pro products, CloudKit schema deployed to Production (now needed for both the Flock and iCloud sync).
3. A week on real devices: notifications, widgets, Live Activity, Watch, iCloud sync between two devices, and a Sandbox purchase on iPhone and Mac.

## What users of similar apps say

- Stock Events is rated 4.8, and the most common complaint is its free watchlist cap, which got stricter after it moved to subscriptions. Free limits that feel stingy cost reviews. Dipwise's free tier (unlimited watchlist, 10 alerts) is deliberately generous for this reason. ([Coolcuration](https://coolcuration.com/stock-events-app-review), [AppFollow](https://apps.appfollow.io/ios/stock-events-portfolio-tracker/1488720155?country=us))
- Getquin reviews mention data mismatches, wrong prices and slow support. Accurate, licensed data and a visible support path matter more than features. ([Benzinga](https://benzinga.com/money/getquin-review), [Product Hunt](https://www.producthunt.com/products/getquin/reviews))
- Stock alert apps get asked for in-app support and broader coverage, like crypto and overnight trading. ([Stock Alarm on AppFollow](https://apps.appfollow.io/ios/stock-alarm-alerts-tracker/1465535138?country=br))
- More features don't by themselves make people subscribe. They pay for what they come to rely on: alerts that fire on time, odds, and knowing they're beating the market.

## What award-winning and featured apps have in common

The 2025 Apple Design Award categories are Delight and Fun, Innovation, Interaction, Inclusivity, Social Impact, and Visuals and Graphics, and Apple says winners aren't chosen by downloads or revenue. Most winners were small, independent teams, and many ran on several Apple devices. ([Apple Newsroom](https://www.apple.com/newsroom/2025/06/apple-unveils-winners-and-finalists-of-the-2025-apple-design-awards/), [TechCrunch](https://techcrunch.com/2025/06/04/apple-names-2025-design-awards-winners), [9to5Mac](https://9to5mac.com/2025/06/03/apple-announces-2025-apple-design-award-winners/))

For Dipwise that means: one clear idea (a plan per stock, an owl that watches it); native depth on every device (widgets, Live Activities, Siri, Watch, Mac menu bar, iPhone Duo); accessibility that holds up in an audit; and delight that's earned (Dippy), not decoration.

## Why there's no login before buying Pro

App Review rejects apps that make people register before buying a purchase that isn't tied to an account (Guideline 5.1.1), and has said that forcing an account just to sync a subscription across devices isn't acceptable. ([Apple Developer Forums](https://developer.apple.com/forums/thread/747700), [another case](https://developer.apple.com/forums/thread/731471))

Dipwise doesn't need it anyway. Pro belongs to the Apple Account, so it already works on every iPhone, iPad and Mac signed in to it, and stocks and alerts now sync through the user's private iCloud. Sign in with Apple stays optional.

## How realistic is €10,000 a month?

- **What it takes:** €10,000 a month is €120,000 a year. After Apple's 15% (Small Business Program) and VAT, a yearly subscriber at €49.99 brings roughly €35. That's about 3,400 paying subscribers at any time.
- **How many installs:** at 2–4% of installs becoming paying users, that's 85,000–170,000 installs a year, plus enough extra to replace people who cancel.
- **Timeline:** a well-made indie finance app usually needs 12–24 months to get there. One App Store feature can bring tens of thousands of installs in a week. Without featuring, plan for the longer end.

## What raises the odds the most

1. **Ship reliable alerts first.** One late alert means a one-star review, and ratings drive search ranking.
2. **Ask Apple for featuring 2–3 weeks before launch** (App Store Connect › Featuring Nominations). Lead with the Mac menu bar, iPhone Duo Desk Mode, Live Activities and accessibility.
3. **Keep free generous and fast.** A rating prompt after the first alert fires is already built in.
4. **Push the yearly plan with the 7-day trial.** Most revenue in apps like this comes from yearly plans started on the paywall at the end of onboarding.
5. **Use short videos and finance communities.** Short "Dippy caught the dip" videos on TikTok, Instagram and YouTube Shorts, plus Reddit (r/dividends, r/investing) and investing newsletters. The marketing plan is in `Marketing/Ads/PLAN.md`.
6. **Localize the listing per country.** It's already in 8 languages; Germany, Spain and Brazil have big retail investing communities.
7. **Track trial starts and conversion weekly**, then test the paywall and the free limits.

## What still stands between Dipwise and its first 1,000 paying users

1. **Alerts that arrive on time.** The backend (licensed quotes plus push) is the single biggest gap. Without it, an alert can arrive late, and late alerts drive one-star reviews in this category.
2. **A real Flock.** It starts empty. Seed it before launch: the daily brief now asks every user about the stocks on their own watchlist, so even a few hundred users produce a useful view, but the first week needs friends, beta testers or a TestFlight group.
3. **A trial that shows Pro's value inside 7 days.** Pro's best moments (odds, crash test, earnings) should appear on day one for every trial user, not only when they open Settings.
4. **Being findable.** App Store search terms in 8 languages are ready; the featuring nomination and a launch video aren't done yet.
5. **Trust signals.** A real support email, a public privacy page, and visible "15-minute delayed" labels until real-time data is licensed.
