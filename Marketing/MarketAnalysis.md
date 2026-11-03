# Dipwise: market and pricing analysis

_October 2026. Sources are listed at the end; most are vendor blogs, so treat exact figures as estimates._

## The goal in numbers

10,000 paying users at about €5 a month is roughly **€50,000 a month (€600,000 a year) before Apple's cut**. Apple takes 15% under the Small Business Program, so about €42,500 lands with you.

Typical funnel for a well-made finance utility:

| Step | Typical rate | Needed for 10,000 payers |
|---|---|---|
| Install → finishes onboarding | 60–75% | |
| Onboarded → starts trial or buys | 4–8% | |
| Trial → paid | 35–55% | |
| **Install → paid** | **≈2–4%** | **250,000–500,000 installs** |

So the target is realistic only with sustained installs: about 15,000–30,000 a month for 18–24 months, plus churn replacement. Indie trackers have done it (Stock Events, Delta, Snowball, Parqet, getquin all passed this scale), but none did it on organic search alone.

## Competitors and prices

| App | Price | Strength | Weakness users mention |
|---|---|---|---|
| Delta (eToro) | ~$54 / yr Pro, ~$108 PRO+ | Multi-asset, broker sync | Free tier cut to 10 assets in 2026 |
| getquin | ~€90 / yr | Community, EU brokers, AI | Data accuracy, sync bugs, paywall creep, noisy social feed |
| Snowball Analytics | from $80 / yr | Dividends | No tax lots, weak EU broker coverage |
| Sharesight | from ~$110 / yr | Tax reports | Spreadsheet feel, expensive |
| Stock Events | ~$5 / mo | Calendar of events | Not plan-oriented |
| Broker apps (eToro, Trade Republic, Robinhood) | free | Price alerts | Single-broker, single price, no plan |

**What people clearly pay for:** an accurate portfolio across brokers, dividends (calendar and income), alerts that are smarter than a single price, beating-the-market comparisons, and, on eToro, seeing what other investors do (CopyTrader and Popular Investors are its core product).

**Where nobody is good:** calm, plan-based buying (zones instead of single prices), probability of a plan triggering, and crowd data without the noise of a social feed. Those are exactly Dipwise's differentiators.

## Why Dipwise can win

1. **A clear promise.** "Buy the dip with a plan" is easier to understand than "portfolio tracker #47".
2. **The Flock is eToro's best idea without the casino.** eToro shows who owns what and lets you follow people. Dipwise now does the same across any broker, anonymously: top investors with 12-month results and risk scores, what the crowd owns, what it's buying and selling this week, what it does when a stock dips, and notifications when an investor you follow makes a move. No other independent tracker has this.
3. **Dippy.** A memorable mascot drives word of mouth and retention (Duolingo is the model), and the streak and daily brief create a habit.
4. **Apple-native depth.** Widgets, Apple Watch, and complications are things getquin and Delta do poorly.

## Free and Pro: the plan for 5,000 paying users

5,000 payers needs about **125,000–250,000 installs** at the 2–4% install-to-paid rate above, so roughly 7,000–14,000 installs a month for 18 months, and more to replace churn. Installs come mostly from search, featuring and ratings, so free users' reviews are part of the revenue plan. At about €42 a year after Apple's cut, and before VAT, 5,000 yearly subscribers is roughly €17,500 a month. Treat all of this as an estimate: Dipwise has no real conversion data yet.

**The rule: free does the job people came for. Pro answers the next question.**

| Free, so people recommend it | Pro, so serious investors pay |
|---|---|
| Unlimited watchlist, 10 alerts (was 3) | Unlimited alerts |
| Buy and sell zones, heads-up when close (was Pro) | Your own heads-up distance |
| 4 everyday smart alerts: big drop, big day, stop loss, profit target (was none) | 24 technical and crowd alerts, with thresholds |
| Portfolio, CSV import, widgets, Apple Watch, Mac app and menu bar | Portfolio vs any index, risk, income planner, dividend calendar |
| Earnings dates, 30-day odds, a Live Activity for one stock | All odds, what earnings mean for you, the whole portfolio live |
| Flock mood and crowd zones on stocks you watch | Full crowd report, top investors, follow their moves |

Why it should work:
- The old limit of 3 alerts meant one and a half stocks. That's the kind of limit that earns one-star reviews, and it stopped people before they built a habit.
- People pay after they've come to rely on something. Ten alerts lets the habit form, and alert number eleven arrives when they already trust Dippy.
- Every lock is a moment with a live demo behind it rather than a wall.
- The rating prompt now appears once, after the first alert fires, the moment the app has just proved itself. It never appears during setup.

Watch once it's live: install to trial, trial to paid, and rating. If trials drop below about 4% of onboarded users, try 7 alerts before moving anything else behind Pro. Don't tighten free features people already have, because that's what turns reviews bad.

## Lessons from successful indie apps (November 2026)

The target of **2,000 paying users** needs about 50,000–100,000 installs at 2–4% install-to-paid, and is about €7,000 a month after Apple's cut, before VAT and yearly-plan churn. These are estimates; Dipwise has no real data yet. Most of the sources below are secondary, and the figures disagree with each other.

- **Most apps don't get there.** One guide reports that only 3.5% of subscription apps reach $10K a month, and that the median indie iOS app earns under $500. Distribution matters as much as design.
- **Price like a quality product.** A tracker lists Flighty at $59.99 a year; another article reports Structured at $12 a year with a generous free tier. Dipwise's €49.99 sits with apps that sell seriousness. Keep it, and don't compete on price.
- **Lead with yearly.** One source reports 44% of yearly subscribers staying over 12 months, against 17% of monthly. The paywall already defaults to yearly.
- **The paywall in onboarding earns its place.** RevenueCat summaries report that about a third to a half of conversions happen on day 0. Keep it after the demo, always closable. Hard paywalls are reported to convert far better (about 11% against 2%), but they would cost the reviews and free word of mouth this plan relies on.
- **Trial length is worth testing.** RevenueCat's 17,000-app study found yearly-plan renewals keep rising up to 17–32 day trials. Launch with 7 days, then test 14 once there's traffic. There's no finance-specific data here.
- **Ask for ratings after success.** Apple's guidance is to ask after real engagement, and the system shows the prompt at most three times a year. Never filter who gets asked by asking "are you happy?" first. Dipwise asks once, after the first alert fires.
- **Answer every review** in the first months, especially bad ones. This is common advice, not a measured result.
- **Turn on Family Sharing** for the yearly and lifetime plans in App Store Connect. It's an easy thing to offer and suits households investing together.

**Featuring:** it's editorial and can't be guaranteed. Reported criteria are design, originality, accessibility, localization and use of new Apple technology. Submit the nomination form in App Store Connect (Featuring) about three months ahead of launch, tied to a story: "the stock tracker that lets you stop watching stocks", on iPhone Duo, Mac, Apple Watch, Live Activities and a Control Center button. Dippy and the iPhone Duo Desk Mode are the original parts. Test on older iPhones first.

Sources: [theswiftk.it.com](https://theswiftk.it.com/blog/zero-to-10k-mrr-indie-ios-app), [recurdash.com](https://recurdash.com/subscription-pricing/flighty), [appopportunity.com](https://appopportunity.com/blog/indie-app-revenue-models-2026), [RevenueCat State of Subscription Apps](https://www.revenuecat.com/state-of-subscription-apps), [RevenueCat on trial length](https://www.revenuecat.com/blog/growth/free-trial-length), [theapplaunchpad.com](https://theapplaunchpad.com/blog/how-to-get-featured-on-the-app-store), [TechCrunch on nominations](https://techcrunch.com/2024/06/13/apple-gives-developers-a-way-to-nominate-their-apps-for-editorial-consideration-on-the-app-store), [Apple HIG on ratings](https://developer-mdn.apple.com/design/human-interface-guidelines/patterns/ratings-and-reviews)

## What to add next (November 2026)

### Easy with Marketstack data, and worth money
Marketstack offers end-of-day and intraday prices, dividends, splits, ticker search and exchanges. I found no sector or earnings data, and that's secondhand, so check its documentation. All of these come from prices Dipwise already has:
- **Big portfolio days (built, free):** a notification when the whole portfolio moves 3% or more in a day. It's the alert people miss most in plain watchlists.
- **Weekly report card (Pro):** each Friday, a shareable card with your week against the S&P 500, your best and worst stock, and plans that came closer. It builds the habit and spreads by word of mouth.
- **Dividend calendar push (free, with a Pro full calendar):** "MSFT pays you about $14 on Thursday." It turns an existing feature into a reason to open the app.
- **Split alerts and adjusted plans (free):** when a stock splits, Dippy moves your zones to match and says so. Other apps leave alerts at prices that no longer make sense.
- **Drawdown guard (Pro):** "Your portfolio is 10% below its high." It works from the history Dipwise already calculates.
- **Best day to have bought (Pro):** for each plan, the lowest price since you added it and whether your zone caught it. It reports honestly on your own discipline.

### What users ask for
Searching found reviews rather than real Reddit threads, so treat this as a light signal. Reviewers ask for alerts first, then home-screen widgets, then alerts on portfolio value. Dipwise has all three. It's still missing news per stock and insider and filing alerts, which need other data sources.

### Broker connections
- **SnapTrade:** one API for many brokers, mostly US and Canadian. It's billed per connected user: one directory lists $1 per user a month, and commercial plans for established companies start at $500 a month. Trading 212 appears in its list. I couldn't confirm Interactive Brokers, Trade Republic, Scalable Capital or Swissquote.
- **Germany and Austria:** Trade Republic has no open API. One aggregator, Powens, reportedly reads it. brokerize offers an API for German online brokers, but its broker list isn't public.
- **Switzerland:** I found nothing for Swissquote.
- **My advice:** don't connect brokers at launch. It adds cost, reviews of how you handle account data, and support load, and the CSV import already covers most brokers. Revisit when about 500 users ask for it, starting with SnapTrade for US users.

### Unrot and other apps that grew fast
Unrot (rated 4.7 from about 30,000 ratings) opens with a story people recognize, not a feature list. Its mascot does things, progress is visible, and the paywall comes at the end of onboarding, the screen where one source says over 80% of purchases happen. Dipwise already follows this pattern with Dippy, missions and the paywall at the end of the intro. The one thing worth taking: open the intro with the feeling ("You sold too early. Again."), then Dippy, then features.

## What's in Pro (≈€5 a month)

| Feature | Why people pay |
|---|---|
| Unlimited alerts (free: 10) | Five stocks with a buy and sell zone is plenty to love the app; serious investors outgrow it |
| 24 more smart alerts (RSI, MACD, golden cross, trailing stops…) | Replaces paid tools like TradingView alerts |
| Odds for every plan | Unique; nobody else shows the chance a level is reached |
| Top investors, their portfolios and moves, follow with notifications | eToro's most valuable feature, broker-independent |
| What the flock owns, buys, and sells; what it does on dips | Crowd data people currently pay $50–60 a year for (insider and Congress trackers) |
| Your portfolio vs the S&P 500 | The question every investor asks; Pro in Delta and Parqet |
| Dividend calendar, heads-up distance | Strong for dividend investors, a huge segment |

## Pricing

- **Monthly €4.99**, **yearly €39.99** with a 7-day free trial (shown first, as "save 33%"), and **lifetime €119.99** as a price anchor.
- Expect about 70% of payers to choose yearly. At that mix, 10,000 payers ≈ €40,000 MRR equivalent.
- Don't go lower: €2.99 tiers attract churn-prone users, and finance users read price as quality.

## The biggest risks

1. **The Flock's cold start.** Crowd views need members, so they stay hidden until at least 20 people share (50 for Top Investors). Ask users to share their mix during onboarding and in the Flock tab, and launch in one or two markets first (Germany and the U.S.) so the crowd forms faster.
2. **Market data licensing.** Yahoo Finance's unofficial API isn't licensed for commercial use. Budget $20–80 a month for a licensed feed before marketing spend scales.
3. **Broker sync.** Users expect automatic sync, but CSV import is the honest v1. Adding read-only sync for Trade Republic, Scalable, and Robinhood later would be the biggest conversion lever.
4. **Regulation.** Keep "not investment advice" everywhere (already in the app), and never rank investors as "best to copy". Dipwise shows statistics, not recommendations.

## Go-to-market (where installs come from)

1. **ASO in eight languages** (done in the app; store text is in Listing.md). German-speaking markets are the strongest for paid portfolio trackers.
2. **TikTok, Instagram Reels, and YouTube Shorts with Dippy.** Short "Dippy caught the dip" clips. A mascot makes faceless content possible.
3. **Finance creators and communities** (r/eupersonalfinance, r/dividends, Finanzfluss-style creators): give them free Pro codes.
4. **Apple features**: widgets, Watch, and localization are what Apple editors feature. Pitch through the App Store "Get featured" form.
5. **Referral**: "Give a month, get a month" via offer codes once you have 1,000 users.

## Sources

- [AppFollow: ASO screenshots 2026](https://appfollow.io/blog/aso-screenshots-best-practices)
- [Delta Portfolio Tracker review 2026](https://www.euinvestinghub.com/articles/delta-portfolio-tracker-review/)
- [getquin review 2026](https://www.euinvestinghub.com/articles/getquin-portfolio-tracker-review/)
- [getquin vs Capitally](https://www.mycapitally.com/blog/getquin-review)
- [Sharesight vs Snowball Analytics](https://www.portfolioglance.com/investing-apps/sharesight-vs-snowball-analytics)
- [Snowball Analytics alternatives](https://stockunlock.com/snowball-analytics-alternatives.html)
- [eToro copy trading (Finder)](https://www.finder.com/investments/etoro-copy-trading)
- [eToro Popular Investor marketplace (Sacra)](https://sacra.com/chat/h/d9dcbcc5-e54d-4699-b54a-c12461eb1977/)
- [Mimic (insider and Congress trades) pricing](https://trustmrr.com/startup/mimic-app?metric=mrr)
- [Capitol Gains pricing](https://marlvel.ai/apps/capitol-gains-stock-tracker)
