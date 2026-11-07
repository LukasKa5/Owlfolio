# What Dipwise needs to run, and what it costs

> **Decided, November 7:** Dipwise launches on Marketstack Professional ($49.99 a month) through the rewritten quote proxy. Total running cost is about **$55–60 a month** (Marketstack, Cloudflare $5, everything else free), paid off by roughly 20 yearly subscribers. The Twelve Data rows below are kept for comparison.

_November 2026. Prices come from vendor pages and third-party reviews that sometimes disagree. Get the data license quote in writing before relying on it._

| Need | Provider | Monthly cost | Status |
|---|---|---|---|
| Prices, charts, search, dividends, exchange rates, earnings | Twelve Data Venture, with external display | About $499 (listings range from $149 to $499) | Worker built, never run live |
| Server: proxy, alert checks, accounts | Cloudflare Workers Paid | $5, about $20–100 with many devices | Built, not deployed |
| Instant alerts | Apple Push Notification service | Free, through the Developer Program | Needs the key and entitlement |
| Flock | CloudKit public database | Free up to Apple's quotas | Connected; Production deploy needed |
| Logos | Brandfetch free tier, up to 500,000 requests a month | $0 | App still uses Parqet and FMP; needs changing |
| Password reset email | Resend free tier, 3,000 emails a month | $0, then $20 | Not built |
| Privacy policy, domain | Cloudflare Pages, any registrar | About €1–2 | Not done |
| Apple Developer Program | Apple | $99 a year | Needed to publish |

Budget about **$520–550 a month**. At about €42 a year per subscriber after Apple's cut, before VAT, that's roughly 150 yearly subscribers to break even.

## The low-budget launch (recommended first try)

About **$65 a month**, if the data vendor confirms the license in writing. Everything stays 15 minutes delayed.

| Need | Provider | Monthly cost |
|---|---|---|
| US prices, charts, search, dividends | Marketstack Professional | $49.99 |
| Server | Cloudflare Workers | $5 |
| Exchange rates | A free European Central Bank feed, such as Frankfurter | $0 |
| Flock, push, logos, email | CloudKit, Apple, Brandfetch, Resend free tiers | $0 |
| Apple Developer Program, domain | Apple, any registrar | About $10 |

Trade-offs:
- **No earnings at launch.** Earnings are the one feature to drop, because I found no cheap licensed source with analyst estimates. Release builds hide the screens when the server has no data. Remove the Mac store image "See earnings coming" and the earnings lines from the listing and paywall.
- **Intraday prices are US only, from one exchange (IEX).** They can differ slightly from the consolidated price. Other markets would update less often.
- **The worker must be rewritten for Marketstack**, using multi-stock requests and 15-minute bars to stay within the plan's monthly requests.

**Don't build this until the vendor answers.** Commercial use is not the same as showing data to paying users, and Marketstack's public pages don't say. Ask apilayer in writing: may a paid iOS and Mac app show this data to its users, cached and shared between them, with figures calculated from it? Are there exchange fees? What's the monthly request limit, and how many symbols fit in one request?

If they say no: ask Twelve Data for its startup rate (20% off the first year makes $499 about $399) and whether a cheaper display tier exists. A review lists one at $149, but its own page says $499. MarketData.app's commercial plan starts at $333. If nothing fits, launch later or pay for the license from your own funds, but don't ship with Yahoo or an unlicensed feed.

## Fix before growth
- **Alert checks (`checkAlerts` in `worker.js`)** read every device from KV each minute. Cloudflare limits operations per run, so this will likely stop working at around 1,000 devices, and it gets expensive. Move devices to a database or shards, and group alerts by symbol.
- **Flock** downloads members' records onto each device. That gets slow and may hit CloudKit quotas with thousands of members. Move the crowd numbers to a summary the server computes, and check Apple's current quotas in the CloudKit Console.
- **Earnings** cost extra vendor credits per stock. Confirm the endpoint is in the plan and test it live.

## Ask Twelve Data, in writing
1. Does the plan allow showing 15-minute delayed prices in a paid iOS and Mac app, with caching shared between users?
2. Are the earnings, dividends and exchange-rate endpoints included?
3. Are there per-user or exchange fees for delayed US data? Which non-US exchanges are included?
4. Does it cover derived figures such as odds and risk scores?

Backup quote: EODHD, which advertises commercial plans from €399 with redistribution rights, though at least one review reads the terms differently.

Real-time prices stay off: exchange fees per user make them a later decision.
