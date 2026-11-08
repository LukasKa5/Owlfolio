# Dipwise: honest rating and earnings forecast

_November 8, 2026. These numbers are a planning model, not a promise. They use the conversion and price assumptions from `Pricing.md`; replace them with real App Store Connect numbers after launch._

## Rating

| | Score | Why |
|---|---|---|
| **Idea** | **8/10** | "Set a buy zone, the owl tells you when it dips" fits in one sentence and solves a real pain: buying too late and checking prices all day. Most trackers show what happened; Dipwise helps you decide ahead of time. Price alerts on their own exist everywhere, so it only wins as a calm, plan-first habit with Dippy as the face. |
| **Design and craft** | **8/10** | One dark-navy look on iPhone, iPad, Duo, Watch and Mac; real 3D Duo guide; Dippy as a character; widgets, Live Activity, menu bar. The remaining risk is density: some screens still show many cards. Every new screen should pass the "one idea per card" test. |
| **Accessibility** | **8/10** | VoiceOver labels, Audio Graph charts, chart rotor jumps, row actions, Dynamic Type, Reduce Motion. Real-device testing with VoiceOver users is what turns this into a 9–10. |
| **Uniqueness** | **7/10 → 8/10 with Portfolio Twins** | Buy zones plus crowd data (Flock, Dip Radar, most-added, most-alerts) plus comparing your mix with anonymous investors is a combination no German competitor has. |
| **Business readiness** | **6/10** | Strong product, but no users, reviews or proven paid channel yet, and the quote proxy, purchases and sync still need testing on real devices. |
| **Overall today** | **7.5/10** | A 9 needs three things only users can provide: reviews above 4.7, a week-1 retention you can show Apple, and a featuring. |

## What makes it worth paying for (and what competitors lack)

- **Buy and sell zones with odds:** Parqet, getquin and Finanzfluss Copilot track what you own. None of them tells you the chance that a stock reaches your price this month.
- **Portfolio Twins and "You vs" (new):** Dipwise finds the anonymous members whose mix is most like yours. It shows how alike you are, how their mix did over 12 months next to yours, and what they own that you don't. getquin shows other people's portfolios, but not this side-by-side gap analysis. It only needs end-of-day prices, so Marketstack's $49.99 plan covers it, and the cost doesn't grow with users, because the comparison is worked out on the phone.
- **Today's Market on Home (new):** winners and losers among popular stocks, plus what Dipwise investors are adding and setting alerts on this week. It's a reason to open the app every day, and the crowd lists exist nowhere else.
- **Dippy:** a character makes a finance app shareable. That's your cheapest marketing.

## Monthly forecast

**Assumptions:**
- Installs → paying: 3.2% (8% start a trial, 40% of trials pay).
- About 3% of payers lost per month, across yearly and monthly plans.
- About €33 net per payer per year after VAT and Apple's 15% (€2.75 a month).
- "Net" below is what Apple pays you, before your costs.
- Fixed costs are about €65 a month: Marketstack, Cloudflare and the developer account.

### Slow: organic only, no featuring

| Month | Installs that month | Paying users | Net per month |
|---|---|---|---|
| 1 | 600 | 19 | €50 |
| 3 | 800 | 65 | €180 |
| 6 | 1,100 | 153 | €420 |
| 12 | 1,700 | 387 | €1,070 |
| 18 | 1,800 | 643 | €1,770 |
| 24 | 1,800 | 857 | €2,360 |

### Base: €500–1,500 a month in ads, steady social content in German and English

| Month | Installs that month | Paying users | Net per month |
|---|---|---|---|
| 1 | 1,500 | 48 | €130 |
| 3 | 3,000 | 209 | €580 |
| 6 | 4,500 | 565 | €1,550 |
| 9 | 6,000 | 1,029 | €2,830 |
| 12 | 7,500 | 1,592 | €4,380 |
| 15 | 8,000 | 2,198 | €6,040 |
| 18 | 8,000 | 2,751 | €7,570 |
| 24 | 8,000 | 3,717 | €10,220 |

After subtracting about €1,000 in ads and €65 in costs, **€5,000 net a month arrives around month 15–16** in this scenario.

### Strong: an App Store feature in month 4, plus one video that goes viral

| Month | Installs that month | Paying users | Net per month |
|---|---|---|---|
| 1 | 2,000 | 64 | €180 |
| 3 | 4,500 | 297 | €820 |
| 4 (featured) | 25,000 | 1,088 | €2,990 |
| 6 | 8,000 | 1,559 | €4,290 |
| 12 | 14,000 | 3,364 | €9,250 |
| 18 | 15,000 | 5,474 | €15,050 |
| 24 | 15,000 | 7,232 | €19,890 |

**5,000 paying users takes about 16–17 months, and only in the strong case.** The base case gets there in roughly 3 years. 10,000 needs worldwide reach plus a second featuring or a lasting paid channel.

### What moves the numbers most

1. **Trial → paid** (40% assumed). Every +5 points adds about 12% revenue. The first alert that fires is the moment people decide.
2. **Monthly churn** (3% assumed). At 2%, the base case reaches about €12,000 a month by month 24.
3. **Installs.** Ratings above 4.7 and a featuring do more than any ad. Ask for a review right after an alert worked, as the app already does.
4. **Price.** Testing €59.99 in DACH adds about 5% revenue (see `Pricing.md`).

## Featuring checklist (what Apple's editors look at)

- One clear idea per screen, native controls, and nothing cut off at large text sizes. The new sign-in, the calm last Pro page and the plain "Added" confirmation follow this.
- Newest platform features done well: iPhone Duo Desk Mode (landscape only, from the tent), widgets, Live Activity, Watch and the Mac menu bar.
- Accessibility you can demo: Audio Graph, chart jumps and VoiceOver actions.
- Localized screenshots and an App Store story in German and English.
- Submit a featuring nomination in App Store Connect › Featuring Nominations 6–8 weeks before launch and before each big update.
