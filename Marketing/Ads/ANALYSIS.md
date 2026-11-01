# Dipwise: paying users, realistically

Written before launch, so there is no real data yet. Every figure here is an estimate built on the assumptions listed. Replace them with real numbers after month one.

## Assumptions

- Prices: €6.99 a month, €49.99 a year with a 7-day trial, €149.99 lifetime.
- After Apple's 15% and about 20% VAT, one payer brings about €3.45 a month on a 75/25 yearly/monthly mix.
- Download to paid: 2.5%, slightly above the roughly 2.2% RevenueCat reports for freemium apps. It has a good character and a trial, but finance apps are a hard sell against free broker apps.
- Yearly plans renew at about 40 to 50% and monthly plans lose about 10% a month. These are typical ranges from memory, not measured.
- About 15 minutes of promotion a day from you, one person, no big budget.

## Month by month

Base case, the one I'd plan around:

| Month | Downloads | Active payers | Net per month |
|---|---:|---:|---:|
| 1 | 2,500 | 60 | €200 |
| 2 | 1,200 | 80 | €275 |
| 3 | 1,500 | 110 | €380 |
| 4 | 1,800 | 140 | €480 |
| 5 | 2,000 | 175 | €600 |
| 6 | 2,500 | 220 | €760 |
| 7 | 2,500 | 260 | €900 |
| 8 | 3,000 | 310 | €1,070 |
| 9 | 3,000 | 355 | €1,225 |
| 10 | 3,500 | 410 | €1,415 |
| 11 | 3,500 | 460 | €1,590 |
| 12 | 4,000 | 520 | €1,800 |

| Scenario at month 12 | Active payers | Net per month | My rough odds |
|---|---:|---:|---:|
| Low: little reach, most indie apps end here | 100 to 150 | €350 to €500 | 55% |
| Base: steady posting, decent search rank | 400 to 700 | €1,400 to €2,400 | 35% |
| High: Dippy takes off, or Apple features it | 2,000 to 3,000 | €7,000 to €10,000 | 10% |

€10,000 a month after one year is the top of the range, not the expectation. The odds are my judgment, not statistics. Year two is usually stronger if retention holds, because payers add up.

Running costs: data €20 to €100 a month, Apple $99 a year, the Cloudflare worker small. You risk more time than money, as long as ad spend stays capped.

## Why people would pay, and why they wouldn't

For:
- Zones and plain-language alerts are easier than TradingView or a broker's alerts.
- No login, no ads.
- The character makes it memorable and shareable. Finance apps rarely have one.
- Odds, Desk Mode and widgets are visible, easy-to-demo features.

Against:
- Broker apps and Yahoo Finance give free price alerts.
- Beginners don't pay much, and professionals want real-time data, which you don't offer.
- 15-minute delayed data is a real weakness. Be open about it.
- The Flock is empty at launch.
- Long-term investors check rarely, so they may not feel they need a subscription.

## What moves paying users most, in order

1. **Reliability of alerts.** If one alert fails, people leave and review badly. Finish push and licensed data first. Nothing else matters if this breaks.
2. **Getting to the first alert in the first session.** Measure it. Someone with a live plan has a reason to come back.
3. **Paywall.** Show it after onboarding (done) and at the moment of need. Test the free limit: too generous and no one pays. RevenueCat's data shows hard paywalls convert far better than freemium, so test a stricter version once you have traffic.
4. **Yearly plan with a trial as the default,** and the reminder before it ends, which reduces refunds and bad reviews.
5. **Ratings.** Ask right after a good moment, such as an alert firing in a zone. Use Apple's rating prompt.
6. **Short videos.** Dippy as a series. Volume and hooks count more than polish. See `PLAN.md`.
7. **App Store search.** Full name "Dipwise: Stock Alert & Tracker", keywords in all 8 languages, header, search image.
8. **Featuring.** Nominate in App Store Connect well before launch. iPhone Duo support is your best angle, while few apps have it.
9. **Lifecycle.** Morning brief and streaks keep people in the app through the trial.
10. **Apple Ads.** Small and only on exact searches, after the above works.

## What not to do

- Don't buy installs at scale before the conversion rate is known.
- Don't add features instead of marketing after launch.
- Don't require login. It costs users and contradicts "No login".
- Don't promise returns anywhere.
- Don't launch without testing a real purchase and a real push notification on a real iPhone.

## First 90 days

- Weeks 1 to 2: finish the launch list in `README.md`, TestFlight with 10 to 20 people.
- Week 3: submit, nominate for featuring, line up videos.
- Launch week: Reddit post, daily videos, ask early users for reviews.
- Weeks 5 to 8: read the funnel. Fix the worst step. Test price and paywall.
- Weeks 9 to 12: small Apple Ads test, more of the video format that worked.

Decide at day 90 from three numbers: first-session alert rate, trial start rate, trial-to-paid rate.

## What people pay for, from competitors and reviews

Sources are App Store listings, vendor sites and affiliate reviews, so read them as signals. No source ranks "most wanted" features.

| Use case | Who | Willingness to pay | Dipwise today |
|---|---|---|---|
| Automatic broker sync | Everyone with several accounts | High: Stock Events sells it as an extra, Snowball includes it in paid plans | Missing, CSV only |
| Unlimited stocks and watchlists | Most serious users | High: the most common free limit | Has it, check the free limit |
| Dividend income tracking | Income investors | High, but often free elsewhere | Has it |
| Advanced analytics and risk | Engaged investors | Medium to high | Has risk and profile |
| Real-time prices | Active traders | High, and costly to license | Delayed only, on purpose |
| Earnings and event alerts | Everyone | Basic version usually free, so it's expected | Missing |
| Buy zones with odds | Dip buyers | Unproven, and Dipwise's own angle | Has it |
| Anonymous crowd data | Curious investors | Unproven, needs members first | Built, not live |

Competitor prices are about $3 to $10 a month or $40 to $100 a year, so €6.99 and €49.99 are in range.

**Next, in order:** earnings and dividend-date alerts, because users expect them. Then broker sync. Then a Live Activity while a stock is near a zone, plus Siri and Shortcuts.

## Broker connection

Possible through SnapTrade (read and trade) or Plaid Investments (read only). Both use a hosted sign-in, so Dipwise never sees broker passwords. Third-party listings put SnapTrade at about $1 to $2 per connected user a month; confirm with the vendors. At €3.45 net per payer, that's a large cut, so it should be Pro only, or a paid extra as Stock Events does. It also ends the "never connects to your broker" promise, requires a vendor contract and a server, and coverage outside the US needs checking.

## Featuring

Apple publishes no checklist. Sources cite UI design, user experience, innovation, uniqueness, accessibility and localization, and early use of new iOS features. Nominate 6 to 12 weeks ahead in App Store Connect. Dipwise's best story: an owl that makes investing calmer, and a true iPhone Duo Desk Mode.

Sources: https://developer.apple.com/app-store/getting-featured, https://stockevents.app/pricing, https://snaptrade.com/snaptrade-vs-plaid, https://plaid.com/docs/account/billing
