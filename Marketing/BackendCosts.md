# What Dipwise needs to run, and what it costs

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
