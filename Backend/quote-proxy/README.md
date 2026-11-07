# Dipwise quote proxy

A Cloudflare Worker between the app and [Marketstack](https://marketstack.com/pricing) (Professional plan, $49.99 a month, 100,000 requests a month). It keeps the Marketstack key off devices and caches every stock once for all users, so data costs grow with the number of distinct stocks people look at, not with people.

## What Dipwise gets from the Professional plan

| Data | Where | How fresh |
|---|---|---|
| US stocks and ETFs: price, 1D chart, alerts | `/v2/intraday`, 5-minute bars | Refreshed every 15 minutes |
| Stocks and ETFs on other exchanges (Xetra, London, Amsterdam, Paris, Zurich, Milan, Tokyo, …): price and alerts | `/v2/stockprice` | Refreshed every 15 minutes |
| Charts from 1W to 5Y, 52-week highs and lows, every technical alert | `/v2/eod`, split-adjusted here | Twice a day |
| Dividends and yield | The `dividend` field of the same end-of-day bars | Twice a day, no extra requests |
| Search | `/v2/tickerslist` | Cached for a week per search |
| Exchange rates | European Central Bank via [Frankfurter](https://frankfurter.dev) (free, no key) | Every 6 hours |

Not available on this plan, so not in the app: earnings, crypto, live index levels (the app follows SPY, QQQ and DIA instead), intraday charts outside the US, and company logos (those come from Brandfetch, set up separately).

## Request budget

Each stock costs about 30 requests on a trading day while people look at it: 26 price refreshes (every 15 minutes) plus 2 history refreshes. 100,000 a month is about 3,300 a day, so the plan carries roughly **100 stocks watched all day**. Popular stocks are shared by everyone, so that's typically a few hundred active users.

`DAILY_BUDGET` (3,000) protects the month: once it's used up, the worker serves the last cached answers until midnight UTC instead of asking Marketstack again. Check `https://…workers.dev/usage` and Marketstack's dashboard, which emails at 75%, 90% and 100%.

**When to upgrade:** if `/usage` reaches the budget most days, move to the Business plan ($149.99, 500,000 requests) and set `DAILY_BUDGET` to 15000. That's usually around 300–500 paying users, when revenue easily covers it.

## Set up (about 15 minutes)

1. **Marketstack.** Subscribe to the Professional plan and copy your access key. Ask apilayer in writing to confirm that a paid iOS and Mac app may show the data to its users, cached and shared between them (see `Marketing/Strategy.md`).
2. **Cloudflare.** Create a free account at [dash.cloudflare.com](https://dash.cloudflare.com), then in Terminal:
   ```
   cd Backend/quote-proxy
   npx wrangler login
   npx wrangler kv namespace create CACHE      # paste the id into wrangler.toml
   npx wrangler kv namespace create DEVICES    # paste the id into wrangler.toml
   npx wrangler secret put MARKETSTACK_KEY     # paste the key
   npx wrangler deploy
   ```
   Wrangler prints your URL, such as `https://dipwise-quotes.yourname.workers.dev`.
3. **App.** Set `MarketData.proxyURL` in `Shared/MarketData.swift` to that URL and rebuild. Release builds read prices only through the proxy.

Check it in a browser: `https://…workers.dev/quote?symbol=AAPL`, `/quote?symbol=SAP.DE`, `/search?q=vanguard`.

## Instant alerts (push)

The cron runs every 15 minutes on weekdays. It prices every stock with an alert once, from the same cache, and sends the notification the moment a price crosses a buy zone, sell zone or price level, even with the app closed. It never fires on a price older than an hour.

This needs the paid Apple Developer Program.

1. **App ID and capability.** Add the `aps-environment` entitlement to the app target in `Project.json`.
2. **APNs key.** On developer.apple.com → Certificates, IDs & Profiles → Keys, create a key with Apple Push Notifications service. Download the `.p8` file, and note its Key ID and your Team ID.
3. **Cloudflare.**
   ```
   npx wrangler secret put APNS_KEY             # paste the whole .p8 file
   npx wrangler secret put APNS_KEY_ID
   npx wrangler secret put APNS_TEAM_ID
   npx wrangler deploy
   ```

## What it costs

| Piece | Cost |
|---|---|
| Marketstack Professional | $49.99 a month ($43.99 billed yearly) |
| Cloudflare Workers Paid | $5 a month, which includes enough KV for the cache and alerts |
| Exchange rates | Free (ECB) |

## Notes

- Symbols follow Yahoo style in the app (`SAP.DE`, `VOD.L`, `NESN.SW`); `EXCHANGES` in `worker.js` maps each suffix to the exchange Marketstack prices it on. `^GSPC`, `^IXIC` and `^DJI` from older app data map to SPY, QQQ and DIA.
- London prices in pence are converted to pounds.
- Development builds without a proxy read Yahoo Finance directly. Release builds never do.
