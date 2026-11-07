# Dipwise: the honest plan to 1,000 and 3,000 paying users

_November 6, 2026. Estimates, not promises: Dipwise has no real users yet. Prices were read on the vendors' own pages today; get the license terms confirmed in writing before paying._

## 1. Where the app stands

**What's genuinely strong**
- One clear idea most competitors don't have: a *plan per stock* (buy zone, sell zone) that watches itself, instead of yet another portfolio tracker.
- Native depth few indie apps reach: widgets, Live Activity, Dynamic Island, Apple Watch, Mac menu bar, Siri, iPhone Duo Desk Mode, 8 languages, VoiceOver.
- A character (Dippy) that makes a dry category friendly. That's what makes short videos and featuring possible.
- A generous free tier, no login and no ads: exactly what users of Stock Events and getquin complain about losing.

**What blocks paying users, in order**
1. **No licensed, live data yet.** The app still uses Yahoo's unofficial API. That's not allowed for a commercial app, and without the server, alerts depend on background refresh and can arrive late. One late alert means a one-star review. *This is the only thing that must be fixed before launch.*
2. **No European ETFs during the day.** German investors mostly hold ETFs on Xetra. Cheap data plans cover US stocks intraday only (see section 2). Lead with US stocks, the ones German retail investors buy the dips of anyway (Apple, Nvidia, Microsoft), and add Xetra later.
3. **The Flock starts empty.** Seed it with a TestFlight group of 100–300 people before launch, or keep it out of the first screenshots.
4. **No earnings data at launch** with the cheap plans. Remove earnings from the screenshots and listing until it's licensed.
5. **Too many features to explain.** 28 alerts, odds, crash test, income planner, flock, profile… Marketing should sell *one* thing: "Set your buy zone. Dippy tells you when it's there." Everything else is discovered later.

**My rating today:** design and platform depth 9/10, product focus 7/10, launch readiness 5/10, because of data and the server.

## 2. Market data: Marketstack and the better option

> **Update, November 7:** the app and `Backend/quote-proxy` now run on **Marketstack Professional ($49.99)**. Earnings, crypto and live index levels are gone, US stocks get a 1D chart, and every other exchange gets its latest price and daily history. See `Backend/quote-proxy/README.md` for the request budget. Tiingo below remains the upgrade path if you want real-time US prices with a clearer display license.

### What Marketstack gives you ([pricing](https://marketstack.com/pricing), [FAQ](https://marketstack.com/faq))

| Plan | Price | Requests / month | Intraday | Fits Dipwise? |
|---|---|---|---|---|
| Free | $0 | 100 | No | Non-commercial only |
| Basic | $9.99 ($8.99 yearly) | 10,000 | US only (IEX), 15-min bars and slower | Too few requests for a few hundred users |
| Professional | $49.99 ($43.99 yearly) | 100,000 | US only, down to 1-min, updated every 60 s | About 150–200 stocks checked every 15 min |
| Business | $149.99 ($127.99 yearly) | 500,000 | US only | About 800 stocks every 15 min, plus company data |

**Requests are counted per stock:** one request for 5 stocks uses 5. Overages are billed, not blocked.

**What you could show with Marketstack**
- ✅ End-of-day prices for about 70 exchanges, including Xetra, London and Vienna. That covers the 1W–5Y charts, the watchlist and alerts at the close.
- ✅ US intraday prices: the 1D chart, alerts during the day and the Live Activity, for US stocks only.
- ✅ Splits, dividends, indices, ETF holdings, ticker search.
- ❌ No intraday prices for European stocks or ETFs: a SAP or VWCE alert fires only after the close.
- ❌ No earnings, no logos, no news. Company data only on Business.
- ⚠️ **The license is unclear.** The pricing page says "Commercial Use" from Basic up, but nothing about showing data to *your* users. The terms on ideracorp.com don't answer it either. Marketstack's US prices come from Tiingo, which itself forbids that without a separate license, so ask apilayer in writing before building on it.

### The better option at a similar price: Tiingo with a display license ([pricing](https://www.tiingo.com/about/pricing))

| | Tiingo | Twelve Data |
|---|---|---|
| Plan for an app that shows data to users | Commercial $50/mo + Display Redistribution **$250/mo for start-ups** ≈ **$300/mo** | Venture **$499/mo** (20% off the first year for start-ups) ([commercial pricing](https://twelvedata.com/pricing-business)) |
| US prices during the day | **24x5 consolidated real-time**, not just IEX, and no per-user exchange fees | Real-time US |
| European prices | ❌ (US and China only) | ✅ Real-time EU |
| Earnings | ❌ | ✅ |
| License clarity | ✅ Written on the page | ✅ "External display" on the page, plus required "Source: Twelve Data" attribution |

**My recommendation**
- **Launch with Tiingo (~$300/mo):** licensed for display, real-time US prices, no per-user fees, 150,000 requests a day. That means "Dippy tells you the moment it dips" becomes literally true for US stocks, which no €10 plan can promise legally.
- **Switch to Twelve Data Venture once you pass ~400 payers,** when you want Xetra ETFs and earnings.
- **If you really must start under $100:** Marketstack Professional, but only after apilayer confirms display rights in writing, and with "15-min delayed" labels.

Other providers I checked don't fit:
- **EODHD:** the plans on its pricing page are personal-use only; commercial use is through sales ([terms](https://eodhd.com/financial-apis/commercial-vs-personal-license-use)).
- **FMP:** the standard license forbids commercial use ([terms](https://site.financialmodelingprep.com/terms-of-service)).
- **Alpha Vantage:** the page publishes no display license.

### How much work it is to connect

The app already talks only to its own server (`Backend/quote-proxy`), so the app itself barely changes. It's mostly a rewrite of the server's data calls:

| Step | Who | Time |
|---|---|---|
| Buy the plan, confirm the license in writing | You | 1–3 days of waiting |
| Rewrite `worker.js` for Tiingo (or Marketstack): quotes, charts, search, dividends | Claude | 1 session |
| Deploy the worker on Cloudflare: KV, APNs key, data key as secrets | You + Claude | 1 hour |
| Set `MarketData.proxyURL`, remove Yahoo from release builds | Claude | Minutes |
| Group alert checks by stock so 1,000+ users stay inside the limits | Claude | 1 session |
| Test on real devices for a week | You | 1 week |

**Running costs:**
- Tiingo route: about **$330/mo** (data $300, Cloudflare $5–25, Apple Developer Program ~$8).
- Marketstack route: about **$60–160/mo**.
- At ~€3 net per payer a month, Tiingo is paid off from about **110 payers**.

## 3. Pricing

| Plan | Price | Why |
|---|---|---|
| Yearly with 7-day free trial | **€49.99** | Most revenue comes from here. Make it the default on the paywall. |
| Monthly | **€6.99** | It exists mostly to make the yearly plan look good: 40% cheaper per month. |
| Lifetime | **Remove at launch** | See below. |

**Should you keep Lifetime? No, not at launch.**
- **The cost keeps running.** Data costs $300+ every month, forever, while a lifetime buyer pays once. A lifetime buyer is worth about 3 years of yearly payments, and many would otherwise have paid every year.
- **If you stop in 2 years, lifetime buyers feel cheated.** EU consumer law reads "lifetime" as the lifetime of the product. They lose access and write angry reviews, but you won't legally owe refunds if the terms say so.
- **Lifetime takes revenue from your best customers,** who would otherwise renew year after year.
- **Better: a limited "Founding Flock" offer later**, if you need cash. €99 one-time, at most 500 people, for 2 weeks after launch. The terms say "for as long as Dipwise is offered", and the reason is visible: supporting an indie app. Remove `dipwise.pro.lifetime` from the paywall until then. The product ID can stay in App Store Connect, unsold.

**Free vs Pro:** keep free as generous as it is today: watchlist, buy zones, 30-day buy odds, widgets.

Pro is:
- Everything beyond the free limits.
- Real-time alerts, once the data plan allows it. The free tier keeps the same alerts, checked every 15 minutes. That gives people a clear reason to upgrade without making the free tier worse.
- Odds and crash test.
- Profile, income planner and Flock alerts.

## 4. What you'd actually earn

**Per payer (Germany, 19% VAT, Apple Small Business Program 15%):**
- Yearly €49.99 → €42.01 without VAT → **€35.71 a year (€2.98 a month)** to you.
- Monthly €6.99 → **€4.99 a month** to you.
- Mix of 75% yearly and 25% monthly → **about €3.48 a month per payer**.

**What €5,000 net after taxes means in Germany (single, self-employed, Munich):**

| | Per year |
|---|---|
| Net in your pocket | €60,000 |
| Health and long-term care insurance | ≈ €11,000–12,000 |
| Income tax + solidarity surcharge + extra Munich trade tax | ≈ €36,000–38,000 |
| Data, server, tools, small ad budget | ≈ €8,000–12,000 |
| **Needed from Apple** | **≈ €115,000–122,000 (≈ €10,000 a month)** |

That's about **2,900 paying users at the same time**. Check the exact numbers with a *Steuerberater*: a UG or GmbH or a lower personal tax situation can change them. **1,000 payers ≈ €3,500 a month from Apple ≈ €1,700–2,000 net.**

**Realistic forecast** (install → paid 2–4%, payers who cancel are replaced):

| | Month 3 | Month 6 | Month 12 | Month 24 |
|---|---|---|---|---|
| Pessimistic: no featuring, no video takes off | 30 | 80 | 200 | 400 |
| **Base: steady short videos, good reviews, DACH + US** | **120** | **350** | **900** | **2,000** |
| Optimistic: Apple features it, one video goes viral | 500 | 1,200 | 2,500 | 4,500 |

**My honest chances:**
- **1,000 paying users within 12 months:** about **30–35%**. Within 24 months: about 55–60%, if you post consistently.
- **€5,000 net a month (≈ 2,900 payers) within 24 months:** about **15–20%**.
- **Keep your job or income until you pass ~1,500 payers.** Don't quit for this before then.

**What decides it:**
1. Reliable alerts, because they drive reviews.
2. One video format that works and is repeated 50 times.
3. An Apple feature, most likely for iPhone Duo Desk Mode, since Apple currently promotes apps that use the Duo well.

## 5. Where to launch: DACH first, but not DACH only

**Why DACH is strong**
- Germany has a record **14.1 million** people owning stocks, funds or ETFs, about **5 million of them under 40** ([DAI 2025](https://www.dai.de/fileadmin/user_upload/Pressemitteilung___Aktionaerszahlen_2025__Aktienanlage_weiter_im_Aufwind.pdf), [biallo](https://www.biallo.de/fonds/news/aktionaerszahlen-dai-2026/)).
- **15 million ETF savings plans** run every month ([Deutsche Börse](https://live.deutsche-boerse.com/nachrichten/etfs-2025-wieder-ein-jahr-der-superlative)).
- Germans pay for privacy-friendly apps, and "no account, data stays on your device" is a real selling point here.
- Add Austria and Switzerland and it's roughly 100 million German speakers.

**Why DACH is hard**
- Parqet, getquin and Finanzfluss Copilot are strong German portfolio trackers. Trade Republic and Scalable Capital have free price alerts.
- Dipwise must *not* look like another portfolio tracker. Its angle: **"Your savings plan runs on its own. Dipwise tells you when it's worth buying a little extra."** That fits German ETF investors who buy extra on dips.
- German retail investors are cautious. Avoid trading language ("signals", "trading"). Speak about plans, calm and discipline.

**Why start here:**
- **You live in Munich.** You can be the face of the app in German, which almost no competitor's founder does on TikTok.
- **Being German-language makes you rare.** English stock-app content on TikTok is extremely crowded; German finance TikTok (#finanztok, #aktien, #etf) is much smaller, so one good video reaches further.
- **Local press is reachable.** iPhone-Ticker.de, iFun.de, Caschys Blog, Macwelt and t3n regularly cover German indie apps. A "Munich founder builds an owl that watches your stocks" story is easy to place.

**The plan:**
- **Launch worldwide on the same day**: the App Store is global and English costs nothing extra.
- **Spend all marketing effort in DACH for the first 3 months.**
- **From month 4, add the US with English videos.** It's the bigger market, and the data covers it fully.

## 6. The 12-week launch plan

| Week | What |
|---|---|
| 1–2 | Data license + server live. Remove Lifetime and earnings from the paywall and listing. TestFlight with 100–300 people (r/Finanzen, friends, colleagues) to seed the Flock. |
| 3 | Featuring nomination in App Store Connect (text in `Ads/ContentKit.md`). Start posting short videos daily, 4–6 weeks before launch, so the account has an audience on launch day. |
| 4 | Pitch German tech press under embargo. Set up a website with the press kit and waitlist. |
| 5 | **Launch.** Press, Reddit launch post, Product Hunt, all videos and every friend asked for an honest rating. |
| 6–8 | Daily videos. Apple Ads on exact search terms only (€10–20 a day). Reply to every review. |
| 9–12 | Contact 10–20 small German finfluencers (5k–50k followers) with paid sponsorships, €100–400 each. Measure cost per trial, then double what works. |

**Weekly numbers to watch:**
- Installs
- Install → trial: aim for 8%+
- Trial → paid: aim for 40%+
- Day-7 retention
- Rating

The marketing content itself is in `Marketing/Ads/ContentKit.md`.
