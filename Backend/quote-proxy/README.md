# Owlfolio quote proxy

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

## Bulk mode: thousands of users on the $49.99 plan

With `BULK = "1"` the worker stops asking about stocks one by one and asks for whole exchanges, 1,000 stocks per page:

| What | When | Requests a day |
|---|---|---|
| Every US stock's latest price (XNAS, XNYS, ARCX) | Every 15 minutes during US hours | ~10 pages × 26 = **~260** |
| Closing prices for every exchange people follow (US, Xetra, London, …) | Once a day, 22:15 UTC | **~100–150** |
| A stock's year of history | Once ever, the first time anyone opens it | **~1 per new stock** |
| 1D chart | Built from the 15-minute snapshots | **0** |

That's about **400 requests a day, whether 100 or 100,000 people use Dipwise**, roughly 12,000 a month of the 100,000. What users see:

- **US stocks and ETFs:** a price that updates every 15 minutes, a 1D chart, and alerts checked every 15 minutes.
- **Every other exchange:** the latest closing price, with alerts checked once a day at the close. The app says so under the price.

### Before turning it on: check how Marketstack bills it (5 minutes)

Marketstack's docs say a request with several symbols counts once per symbol, but they don't say how a whole-exchange page counts. If it counted per stock, one refresh would cost about 10,000 requests. So:

1. Note your usage in the Marketstack dashboard.
2. Open this once in a browser: `https://api.marketstack.com/v2/exchanges/XNAS/eod/latest?limit=1000&access_key=YOUR_KEY`
3. Check the dashboard again. If usage went up by 1, set `BULK = "1"` in `wrangler.toml` and run `npx wrangler deploy`. If it went up by about 1,000, leave bulk mode off and ask apilayer about a bulk option.

You can also just ask apilayer support. With bulk mode off, the worker fetches stocks one by one (about 30 requests per US stock a day, 2 per European stock), which carries a few hundred active users.

`EU_LIVE = "1"` adds live prices for European stocks through `/stockprice`, at one request per stock every 15 minutes. Leave it off on this plan.

## Set up (about 15 minutes)

1. **Marketstack.** Subscribe to the Professional plan and copy your access key. Ask apilayer in writing to confirm that a paid iOS and Mac app may show the data to its users, cached and shared between them (see `Marketing/Strategy.md`).
2. **Cloudflare.** Create a free account at [dash.cloudflare.com](https://dash.cloudflare.com), then in Terminal:
   ```
   cd Backend/quote-proxy
   npx wrangler login
   npx wrangler kv namespace create CACHE      # paste the id into wrangler.toml
   npx wrangler kv namespace create DEVICES    # paste the id into wrangler.toml
   npx wrangler d1 create owlfolio             # paste the database_id into wrangler.toml and uncomment [[d1_databases]]
   npx wrangler d1 execute owlfolio --remote --file=schema.sql
   npx wrangler secret put MARKETSTACK_KEY     # paste the key
   npx wrangler deploy
   ```
   The D1 database holds the alerts. Without it they're kept in KV, which works for a beta, but a single alert run can
   only reach about 900 devices there before Cloudflare's limit of 1,000 requests per run cuts it off. With D1 alerts
   are looked up by stock, so a run stays small however many devices there are.
   Wrangler prints your URL, such as `https://owlfolio-quotes.yourname.workers.dev`.
3. **App.** Set `MarketData.proxyURL` in `Shared/MarketData.swift` to that URL and rebuild. Release builds read prices only through the proxy.

Check it in a browser: `https://…workers.dev/quote?symbol=AAPL`, `/quote?symbol=SAP.DE`, `/search?q=vanguard`.

## Instant alerts (push)

The cron runs every 15 minutes on weekdays, but checks alerts only while the US market (or, with `EU_LIVE`, Europe) is open, plus once after the close. It prices every stock with an alert once, from the same cache, and sends the notification the moment a price crosses a buy zone, sell zone or price level, even with the app closed. Smart alerts are checked too, from the cached daily history at no extra Marketstack cost: RSI, big daily moves and gaps, weekly drops, losing streaks, golden and death crosses, trailing stops that rise with new highs, and the levels that move every day (moving averages, new 52-week lows and highs, Bollinger bands, MACD crossings), worked out fresh each run rather than frozen when the alert was set. Each fires when its condition turns true. It never fires on a price older than an hour. Volume, dividend, market-comparison and crowd alerts stay with the app.

For markets followed by their close (Xetra, London and the rest, unless `EU_LIVE`), a price level counts as reached when the day's low (or high) touched it, even if the close ended back outside. After a split, every level and trailing-stop peak a device sent before it is divided by the split until the app sends adjusted ones, so a split never fires an alert by mistake. Alerts play Owlfolio's own chime (`owlfolio-alert.caf`); an app without it plays the default sound.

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
