// Dipwise quote proxy: a Cloudflare Worker between the app and Marketstack (Professional plan, $49.99 a month,
// 100,000 requests a month).
//
// What the plan gives Dipwise, and how this worker uses it:
// - US stocks and ETFs: 5-minute intraday bars (IEX-derived, about real time) for the price, the 1D chart and alerts.
// - Every other exchange (Xetra, London, Amsterdam, Paris, Zurich, Tokyo, …): closing prices, once a day after the
//   close, plus end-of-day history. EU_LIVE = "1" adds the latest traded price from /stockprice, at a cost per stock.
//   There's no intraday chart outside the US, so the app hides 1D there.
// - End-of-day history back to 2000 for 70+ exchanges, split-adjusted here, with dividends taken from the same bars.
// - Ticker search across all exchanges.
// - No earnings, crypto, index levels or logos. Indexes are followed through ETFs that track them (SPY, QQQ, DIA).
// - Exchange rates come from the European Central Bank through Frankfurter, which is free and needs no key.
//
// Why it stays inside 100,000 requests a month:
// - The Marketstack key lives here, never in the app.
// - Every answer is cached once for everyone in KV (global), so 10 or 10,000 people watching NVDA cost the same.
//   Usage grows with the number of distinct stocks people look at, not with people.
// - Prices refresh at most every 15 minutes, history twice a day, search results for a week.
// - A daily budget (DAILY_BUDGET, default 3,000 requests) protects the month: past it, the worker serves the last
//   cached answer, however old, instead of asking Marketstack again.
//
// Endpoints (all GET, JSON, dates in seconds since 1970, matching the app's Quote type):
//   /quote?symbol=NVDA&fiveYears=0
//   /intraday?symbol=NVDA          US stocks and ETFs only
//   /search?q=nvidia
//   /fx?from=EUR&to=USD
//   /etf?symbol=EUNL.DE           what an ETF holds: top companies and countries (European ETFs via their US twin)
//   /usage                         today's Marketstack requests and the budget
//   /profile?symbol=NVDA           sector, industry and country (Marketstack ticker info), cached for a month
// Quotes also carry `upcomingDividends`: declared dividends with ex-date, record date and payment date, from
// Marketstack's dividends endpoint (in the Professional plan's "Splits & Dividends"), cached for a day.
//   POST /devices                  a device's push token and its price-level alerts (with X-Device-Secret), checked by the cron below
//
// Instant alerts: a cron trigger runs every 15 minutes on weekdays. It reads every device's alerts, prices each stock
// once from the same cache, and sends an APNs push the moment a price crosses an alert's level.

const VENDOR = "https://api.marketstack.com/v2";

// How long each kind of answer counts as fresh, in seconds. Older answers are kept for a week as a fallback.
const TTL = {
  price: 15 * 60,          // latest price and today's bars, while the market is open
  closedPrice: 2 * 60 * 60, // the same once the last trade is more than an hour old: nothing new will come
  history: 12 * 60 * 60,   // end-of-day history
  longHistory: 24 * 60 * 60,
  search: 7 * 24 * 60 * 60,
  fx: 6 * 60 * 60,
  dividends: 24 * 60 * 60,
  profile: 30 * 24 * 60 * 60,
};
const KEEP = 7 * 24 * 60 * 60;

// Indexes have no live level on this plan; the ETFs that track them do, and move the same way in percent.
const INDEX_ETFS = { "^GSPC": "SPY", "^IXIC": "QQQ", "^NDX": "QQQ", "^DJI": "DIA", "^RUT": "IWM" };

// Yahoo-style suffixes the app uses → the exchange (MIC) Marketstack prices them on.
const EXCHANGES = {
  DE: "XETR", F: "XFRA", L: "XLON", AS: "XAMS", PA: "XPAR", BR: "XBRU", MI: "XMIL", MC: "XMAD", SW: "XSWX",
  VI: "XWBO", ST: "XSTO", CO: "XCSE", HE: "XHEL", OL: "XOSL", LS: "XLIS", IR: "XDUB", T: "XJPX", HK: "XHKG",
  KS: "XKRX", AX: "XASX", TO: "XTSE", V: "XTSX", SI: "XSES", NS: "XNSE", BO: "XBOM", SA: "BVMF", MX: "XMEX",
};
// The few suffixes Marketstack writes differently from Yahoo.
const MARKETSTACK_SUFFIX = { SW: "Z" };
const US_EXCHANGES = new Set(["XNAS", "XNYS", "ARCX", "BATS", "XASE", "IEXG", "XNMS", "XNGS", "XNCM"]);

import { signUp, logIn, deleteAccount } from "./accounts.js";

export default {
  async scheduled(event, env, ctx) {
    ctx.waitUntil((async () => {
      if (bulk(env)) {
        if (event.cron === EOD_CRON) await refreshClosingPrices(env, ctx);
        else if (usMarketIsOpen(new Date()) || env.ALWAYS_OPEN === "1") await refreshUSPrices(env, ctx);
      }
      // Only while a market people follow is trading, plus the evening run for closing prices: overnight and between
      // sessions every price is unchanged, so checking would only spend reads.
      if (event.cron === EOD_CRON || usMarketIsOpen(new Date()) || (env.EU_LIVE === "1" && europeIsOpen(new Date())) || env.ALWAYS_OPEN === "1") {
        await checkAlerts(env, ctx);
      }
    })());
  },

  async fetch(request, env, ctx) {
    const url = new URL(request.url);
    try {
      if (url.pathname === "/devices" && request.method === "POST") return json(await registerDevice(request, env));
      if (request.method === "POST" && url.pathname === "/accounts/signup") return await signUp(request, env);
      if (request.method === "POST" && url.pathname === "/accounts/login") return await logIn(request, env);
      if (request.method === "DELETE" && url.pathname === "/accounts") return await deleteAccount(request, env);
      switch (url.pathname) {
        case "/quote": return json(await quote(url.searchParams, env, ctx), 60);
        case "/intraday": return json(await intraday(url.searchParams, env, ctx), 60);
        case "/search": return json(await search(url.searchParams, env, ctx), 3600);
        case "/fx": return json(await fx(url.searchParams, env, ctx), 3600);
        case "/etf": return json(await etf(url.searchParams, env, ctx), 3600);
        case "/usage": return json(await usage(env));
        case "/profile": return json(await profile(url.searchParams, env, ctx), 86400);
        default: return new Response("Not found", { status: 404 });
      }
    } catch (error) {
      const status = error.status || 502;
      return new Response(JSON.stringify({ error: String(error.message || error) }), { status, headers: { "content-type": "application/json" } });
    }
  },
};

// MARK: - Endpoints

async function quote(params, env, ctx) {
  const symbol = params.get("symbol");
  if (!symbol) throw failure(400, "symbol required");
  const listing = parse(symbol);
  const fiveYears = params.get("fiveYears") === "1";

  const history = bulk(env) && !fiveYears ? await storedHistory(listing, env, ctx) : await dailyHistory(listing, fiveYears ? 5 : 1, env, ctx);
  if (history.bars.length === 0) throw failure(404, "no data");
  let bars = history.bars;
  if (fiveYears) bars = weekly(bars);

  const closes = bars.map((bar) => bar.close);
  const dates = bars.map((bar) => bar.date);
  const opens = bars.map((bar) => bar.open);
  const volumes = bars.map((bar) => bar.volume);
  let price = closes[closes.length - 1];

  // Today's price, appended as a new session when the last end-of-day bar is from an earlier day.
  let stale = false;
  if (!fiveYears) {
    const latest = await latestPrice(listing, env, ctx).catch(() => null);
    // While a US stock's market is open its price should be under 45 minutes old. Older means Marketstack couldn't be
    // asked (the day's budget is spent or it's down), and the app says so instead of claiming 15-minute updates.
    if (listing.isUS && usMarketIsOpen(new Date())) stale = !latest || Date.now() / 1000 - latest.date > 45 * 60;
    if (latest && latest.price > 0) {
      price = latest.price;
      if (day(latest.date) > day(dates[dates.length - 1])) {
        closes.push(price);
        dates.push(latest.date);
        // No opening price outside the US during the day: 0 tells the app there's no gap to judge yet. Today's
        // volume is only known after the close, so it's 0 until then too.
        opens.push(latest.open || 0);
        volumes.push(0);
      } else {
        // Today's official close is already in the history, and it beats the last snapshot.
        price = closes[closes.length - 1];
      }
    }
  }

  // Declared dividends, with their real dates, so the calendar and the ex-dividend reminders don't have to guess from
  // last year. Missing data never fails the quote.
  const upcomingDividends = fiveYears ? [] : await declaredDividends(listing, env, ctx).catch(() => []);

  return {
    symbol,
    upcomingDividends,
    name: history.name || symbol,
    currency: history.currency,
    exchange: history.exchange,
    assetType: history.assetType,
    price,
    previousClose: closes.length >= 2 ? closes[closes.length - 2] : price,
    closes,
    dates,
    dividends: history.dividends,
    splits: history.splits || [],
    opens,
    volumes,
    updatedAt: Math.floor(Date.now() / 1000),
    delay: null,
    stale,
  };
}

/// The latest declared dividends: ex-date (Marketstack's `date`), record and payment dates, amount and how often it
/// pays. Only dividends from the last 45 days onwards, newest first; the app keeps the ones still to come.
async function declaredDividends(listing, env, ctx) {
  const from = new Date(Date.now() - 45 * 86400 * 1000).toISOString().slice(0, 10);
  const body = await vendor("dividends", { symbols: listing.vendor, date_from: from, limit: 12, sort: "DESC" }, TTL.dividends, env, ctx);
  const rows = Array.isArray(body.data) ? body.data : [];
  const seconds = (text) => (text ? Math.floor(Date.parse(String(text).slice(0, 10) + "T12:00:00Z") / 1000) : null);
  return rows
    .map((row) => ({
      exDate: seconds(row.date),
      recordDate: seconds(row.record_date),
      paymentDate: seconds(row.payment_date),
      declaredDate: seconds(row.declaration_date),
      amount: Number(row.dividend || 0),
      frequency: row.distr_freq || null,
    }))
    .filter((row) => row.exDate && row.amount > 0)
    .sort((a, b) => a.exDate - b.exDate);
}

/// Sector, industry and country for one stock, from Marketstack's ticker info. Asked once a month per stock, for
/// everyone, so sector and region breakdowns cover every stock instead of a built-in list.
async function profile(params, env, ctx) {
  const symbol = (params.get("symbol") || "").toUpperCase();
  if (!symbol) throw failure(400, "symbol required");
  const listing = parse(symbol);
  const body = await vendor("tickerinfo", { ticker: listing.vendor }, TTL.profile, env, ctx);
  const info = Array.isArray(body.data) ? body.data[0] || {} : body.data || body;
  const exchange = Array.isArray(info.stock_exchanges) ? info.stock_exchanges[0] || {} : {};
  const address = info.address || {};
  const country = exchange.alpha2_code || exchange.country_code || info.country || address.state_or_country_description || null;
  return {
    symbol,
    name: info.name || null,
    sector: info.sector || null,
    industry: info.industry || null,
    country: listing.isUS && !country ? "US" : country,
  };
}

async function intraday(params, env, ctx) {
  const symbol = params.get("symbol");
  if (!symbol) throw failure(400, "symbol required");
  const listing = parse(symbol);
  if (!listing.isUS) throw failure(404, "intraday is US only");
  if (bulk(env)) {
    const lastDay = await kvJSON(env, "us:lastday");
    const series = lastDay ? await kvJSON(env, `us:day:${lastDay}`) : null;
    const points = (series && series[listing.vendor]) || [];
    if (points.length < 2) throw failure(404, "no data");
    return { values: points.map((point) => point[1]), dates: points.map((point) => point[0]) };
  }
  const bars = await usBars(listing, env, ctx);
  if (bars.length < 2) throw failure(404, "no data");
  return { values: bars.map((bar) => bar.close), dates: bars.map((bar) => bar.date) };
}

async function search(params, env, ctx) {
  const text = (params.get("q") || "").trim();
  if (text.length < 1) return [];
  const result = await vendor("tickerslist", { search: text, limit: 40 }, TTL.search, env, ctx);
  const rank = (mic) => {
    if (US_EXCHANGES.has(mic)) return 0;
    const order = ["XETR", "XLON", "XAMS", "XPAR", "XSWX", "XMIL", "XMAD", "XWBO", "XSTO", "XTSE", "XJPX", "XHKG", "XASX"];
    const index = order.indexOf(mic);
    return index === -1 ? 50 : 1 + index;
  };
  const seen = new Set();
  return (result.data || [])
    .filter((item) => item.has_eod !== false && item.ticker && item.stock_exchange)
    .filter((item) => rank(item.stock_exchange.mic) < 50)
    .sort((a, b) => rank(a.stock_exchange.mic) - rank(b.stock_exchange.mic))
    .map((item) => ({
      symbol: toApp(item.ticker, item.stock_exchange.mic),
      name: item.name || item.ticker,
      exchange: item.stock_exchange.acronym || item.stock_exchange.mic,
      type: "",
    }))
    .filter((match) => {
      // One listing per company and exchange family: Xetra beats Frankfurt, the primary US listing beats the rest.
      const key = `${match.name}|${match.exchange}`;
      if (seen.has(key)) return false;
      seen.add(key);
      return true;
    })
    .slice(0, 12);
}

async function fx(params, env, ctx) {
  const from = (params.get("from") || "").toUpperCase(), to = (params.get("to") || "").toUpperCase();
  if (!from || !to) throw failure(400, "from and to required");
  if (from === to) return { rate: 1 };
  const result = await cached(`fx:${from}:${to}`, TTL.fx, env, ctx, async () => {
    const response = await fetch(`https://api.frankfurter.app/latest?from=${from}&to=${to}`);
    if (!response.ok) throw failure(502, `fx ${response.status}`);
    return response.json();
  });
  const rate = result.rates && result.rates[to];
  if (!rate) throw failure(404, "unsupported currency");
  return { rate: Number(rate) };
}

// MARK: - ETF look-through

// Holdings come from US fund filings (N-PORT), so they exist for US-listed ETFs. A European UCITS ETF is read through
// the US ETF that tracks the same index, and the app says so. Holdings change slowly, so they're kept for 30 days:
// an ETF call counts 20 times against the quota, about 20 requests per ETF a month.
const US_TWINS = {
  "EUNL.DE": "URTH", "IWDA.AS": "URTH", "IWDA.L": "URTH", "SWDA.L": "URTH", "XDWD.DE": "URTH", "SPPW.DE": "URTH",
  "VWCE.DE": "VT", "VWRL.AS": "VT", "VWRL.L": "VT", "VWRA.L": "VT", "VGWL.DE": "VT", "ISAC.L": "ACWI", "IUSQ.DE": "ACWI",
  "SXR8.DE": "IVV", "CSPX.L": "IVV", "CSPX.AS": "IVV", "VUSA.DE": "VOO", "VUSA.L": "VOO", "VUAA.DE": "VOO", "VUAA.L": "VOO",
  "EQQQ.DE": "QQQ", "EQQQ.L": "QQQ", "CNDX.L": "QQQ", "SXRV.DE": "QQQ",
  "EIMI.L": "IEMG", "IS3N.DE": "IEMG", "EUNM.DE": "EEM", "VFEM.DE": "VWO",
  "EXSA.DE": "IEUR", "MEUD.PA": "IEUR", "VEUR.AS": "VGK", "XMEU.DE": "IEUR",
};
const ETF_KEEP = 30 * 86400;

async function etf(params, env, ctx) {
  const symbol = (params.get("symbol") || "").toUpperCase();
  if (!symbol) throw failure(400, "symbol required");
  const listing = parse(symbol);
  const twin = US_TWINS[symbol] || (listing.isUS ? listing.vendor : null);
  if (!twin) throw failure(404, "no holdings for this ETF");
  const body = await cached(`etf-all:${twin}`, ETF_KEEP, env, ctx, async () => {
    // Every holding, page by page (a world fund has thousands), so an overlap compares whole funds, not their tops.
    // Cached for everyone afterwards, so the pages are paid for once.
    let rows = [];
    let first = null;
    for (let offset = 0; offset < 12000; offset += 1000) {
      const url = new URL(`${VENDOR}/etfholdings`);
      url.searchParams.set("ticker", twin);
      url.searchParams.set("limit", "1000");
      url.searchParams.set("offset", String(offset));
      url.searchParams.set("access_key", env.MARKETSTACK_KEY);
      const response = await fetch(url);
      const result = await response.json().catch(() => ({}));
      await countRequests(env, 20);
      if (!response.ok || result.error) {
        if (offset === 0) throw failure(response.status === 404 ? 404 : 502, "etf holdings unavailable");
        break;
      }
      first = first || result;
      const page = holdingRows(result);
      rows = rows.concat(page);
      if (page.length < 1000) break;
    }
    return summarizeHoldings(first, rows);
  });
  if (!body || !body.holdings || body.holdings.length === 0) throw failure(404, "no holdings for this ETF");
  return { symbol, basedOn: twin === listing.vendor ? null : twin, ...body };
}

function filingOutput(result) {
  const root = result.data || result;
  return (Array.isArray(root) ? root[0] : root)?.output || root.output || {};
}

/// One page of a filing's holdings.
function holdingRows(result) {
  return (filingOutput(result).holdings || []).map((row) => row.investment_security || row).filter(Boolean);
}

/// The fund filing → every company and the countries, in percent of the fund.
function summarizeHoldings(result, rows = holdingRows(result)) {
  const output = filingOutput(result);
  const positions = rows
    .map((row) => ({ name: row.name || row.title || "", isin: row.isin || null, weight: Number(row.percent_value || 0) / 100,
                     country: row.invested_country || null, category: row.asset_category || "" }))
    .filter((row) => row.weight > 0 && row.name);
  const countries = {};
  for (const row of positions) if (row.country) countries[row.country] = (countries[row.country] || 0) + row.weight;
  return {
    asOf: output.attributes?.end_report_period || null,
    holdings: positions.sort((a, b) => b.weight - a.weight).map(({ name, isin, weight }) => ({ name, isin, weight })),
    countries: Object.entries(countries).map(([code, weight]) => ({ code, weight })).sort((a, b) => b.weight - a.weight).slice(0, 12),
  };
}

async function usage(env) {
  return { today: await usedToday(env), budget: budget(env) };
}

// MARK: - Prices

/// The latest price. US listings: from the whole-market snapshot in bulk mode, otherwise their own 5-minute bars.
/// Everywhere else: the last close, which is already in the history, unless EU_LIVE turns on /stockprice.
async function latestPrice(listing, env, ctx) {
  if (listing.isUS && bulk(env)) {
    const snapshot = await kvJSON(env, "us:latest");
    const entry = snapshot && snapshot.prices[listing.vendor];
    if (!entry) return null;
    const opens = await kvJSON(env, `us:open:${day(entry[1])}`);
    return { price: entry[0], date: entry[1], open: (opens && opens[listing.vendor]) || null };
  }
  if (!listing.isUS && env.EU_LIVE !== "1") return null;
  if (listing.isUS) {
    const bars = await usBars(listing, env, ctx);
    const last = bars[bars.length - 1];
    if (!last) return null;
    const sessionStart = bars.find((bar) => day(bar.date) === day(last.date));
    return { price: last.close, date: last.date, open: sessionStart ? sessionStart.open : last.close };
  }
  const result = await vendor("stockprice", { ticker: listing.base, exchange: listing.mic }, priceTTL, env, ctx);
  const items = result.data || [];
  const item = items.find((entry) => entry.exchange_code === listing.mic) || items[0];
  if (!item || !item.price) return null;
  const scale = isPence(item.currency) ? 0.01 : 1;
  const date = item.trade_last ? Math.floor(Date.parse(item.trade_last) / 1000) : Math.floor(Date.now() / 1000);
  return { price: Number(item.price) * scale, date, open: null };
}

/// The latest session's 5-minute bars for a US listing (the previous session's before today's open).
async function usBars(listing, env, ctx) {
  const result = await vendor("intraday", { symbols: listing.vendor.replace(".", "-"), interval: "5min", limit: 200, sort: "DESC" },
                              priceTTL, env, ctx);
  const bars = (result.data || [])
    .map((bar) => ({ date: seconds(bar.date), open: Number(bar.open ?? bar.close), close: Number(bar.close ?? bar.marketstack_last ?? bar.last) }))
    .filter((bar) => bar.close > 0)
    .sort((a, b) => a.date - b.date);
  if (bars.length === 0) return [];
  const session = day(bars[bars.length - 1].date);
  return bars.filter((bar) => day(bar.date) === session);
}

/// Prices change while the market trades; once the last trade is over an hour old, checking every 15 minutes is waste.
function priceTTL(body) {
  const items = body && body.data;
  if (!Array.isArray(items) || items.length === 0) return TTL.price;
  const newest = Math.max(...items.map((item) => Date.parse(item.trade_last || item.date) || 0));
  return Date.now() - newest > 60 * 60 * 1000 ? TTL.closedPrice : TTL.price;
}

/// Daily bars for one or five years: split-adjusted, with dividends from the same bars.
async function dailyHistory(listing, years, env, ctx) {
  const from = new Date(Date.now() - (years * 366 + 7) * 86400 * 1000).toISOString().slice(0, 10);
  const pages = years > 1 ? [0, 1000] : [0];
  const rows = [];
  for (const offset of pages) {
    const result = await vendor("eod", { symbols: listing.vendor, date_from: from, limit: 1000, offset, sort: "DESC" },
                                years > 1 ? TTL.longHistory : TTL.history, env, ctx);
    rows.push(...(result.data || []));
    if ((result.data || []).length < 1000) break;
  }
  rows.sort((a, b) => Date.parse(a.date) - Date.parse(b.date));
  const first = rows[rows.length - 1] || {};
  const pence = isPence(first.price_currency);
  const scale = pence ? 0.01 : 1;

  // Split adjustment: every price before a split is divided by the splits that came after it.
  let factor = 1;
  const adjusted = [];
  const splits = [];
  for (let index = rows.length - 1; index >= 0; index--) {
    const row = rows[index];
    const bar = {
      date: sessionSeconds(row.date),
      open: Number(row.open ?? row.close) * scale / factor,
      close: Number(row.close) * scale / factor,
      // The day's range, so a zone the price touched during the day counts even if it closed outside it.
      high: Number(row.high ?? row.close) * scale / factor,
      low: Number(row.low ?? row.close) * scale / factor,
      volume: Number(row.volume || 0) * factor,
      dividend: Number(row.dividend || 0) * scale / factor,
    };
    adjusted.push(bar);
    const split = Number(row.split_factor || 1);
    if (split > 0 && split !== 1) {
      factor *= split;
      splits.push({ date: sessionSeconds(row.date), ratio: split });
    }
  }
  adjusted.reverse();
  splits.reverse();
  const bars = adjusted.filter((bar) => bar.close > 0);
  return {
    bars,
    name: first.name,
    currency: pence ? "GBP" : (first.price_currency || "USD").toUpperCase(),
    exchange: exchangeName(first.exchange_code || listing.mic || first.exchange),
    assetType: assetType(first.asset_type),
    dividends: bars.filter((bar) => bar.dividend > 0).map((bar) => ({ date: bar.date, amount: bar.dividend })),
    splits,
  };
}

/// The last close of every week, for five-year charts.
function weekly(bars) {
  const weeks = new Map();
  for (const bar of bars) {
    const date = new Date(bar.date * 1000);
    const monday = new Date(Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), date.getUTCDate() - ((date.getUTCDay() + 6) % 7)));
    const key = monday.toISOString().slice(0, 10);
    const existing = weeks.get(key);
    weeks.set(key, existing ? { ...bar, open: existing.open, volume: existing.volume + bar.volume } : bar);
  }
  return [...weeks.values()];
}

// MARK: - Bulk mode: whole markets at once

// Bulk mode asks Marketstack for whole exchanges, 1,000 stocks per page, instead of one stock at a time, so the cost
// no longer depends on how many people use Dipwise or how many different stocks they follow:
// - US prices: every 15 minutes while the market is open, about 10 pages a time (XNAS, XNYS, ARCX).
// - Closing prices for every exchange Dipwise users follow: once a day after the US close.
// - A stock's own history is fetched once, the first time anyone opens it, then extended every day from the closes.
// Turn it on with BULK = "1" only after checking that Marketstack counts one exchange page as one request (see
// README). If it counted every stock on the page, one refresh would use 10,000 requests.

const EOD_CRON = "15 22 * * 1-5";
const US_MICS = ["XNAS", "XNYS", "ARCX"];

function bulk(env) {
  return env.BULK === "1";
}

async function kvJSON(env, key) {
  return (env.CACHE || env.DEVICES).get(key, "json");
}

async function kvPut(env, key, value, ttl) {
  return (env.CACHE || env.DEVICES).put(key, JSON.stringify(value), ttl ? { expirationTtl: ttl } : undefined);
}

/// Every page of a whole-exchange endpoint. Each page counts as one request against the budget.
async function exchangePages(env, path) {
  const rows = [];
  for (let offset = 0; offset < 50000; offset += 1000) {
    if ((await usedToday(env)) >= budget(env)) break;
    const url = new URL(`${VENDOR}/${path}`);
    url.searchParams.set("limit", "1000");
    url.searchParams.set("offset", String(offset));
    if (path.includes("intraday")) url.searchParams.set("interval", "15min");
    url.searchParams.set("access_key", env.MARKETSTACK_KEY);
    const response = await fetch(url);
    const body = await response.json().catch(() => ({}));
    await countRequests(env, 1);
    if (!response.ok || body.error) break;
    const data = body.data || [];
    rows.push(...data);
    if (data.length < 1000) break;
  }
  return rows;
}

/// The stocks people have opened, so closing prices and the 1D chart are kept for them.
async function tracked(env) {
  return (await kvJSON(env, "tracked")) || [];
}

async function track(env, vendorSymbol) {
  const list = await tracked(env);
  if (list.includes(vendorSymbol)) return;
  list.push(vendorSymbol);
  await kvPut(env, "tracked", list);
}

/// Every 15 minutes during US hours: the latest price of every US stock and ETF, in about ten requests.
async function refreshUSPrices(env, ctx) {
  const rows = (await Promise.all(US_MICS.map((mic) => exchangePages(env, `exchanges/${mic}/intraday/latest`)))).flat();
  if (rows.length === 0) return;
  const prices = {};
  for (const row of rows) {
    const price = Number(row.close ?? row.last ?? row.marketstack_last);
    if (row.symbol && price > 0) prices[row.symbol] = [price, seconds(row.date)];
  }
  const today = day(Date.now() / 1000);
  await kvPut(env, "us:latest", { at: Math.floor(Date.now() / 1000), prices });
  // The first price of the day stands in for the open, for the opening-gap alert.
  const opens = (await kvJSON(env, `us:open:${today}`)) || {};
  let changed = false;
  for (const [symbol, entry] of Object.entries(prices)) if (!(symbol in opens)) { opens[symbol] = entry[0]; changed = true; }
  if (changed) await kvPut(env, `us:open:${today}`, opens, 3 * 86400);
  // Today's line for the 1D chart, only for stocks someone follows.
  const series = (await kvJSON(env, `us:day:${today}`)) || {};
  const now = Math.floor(Date.now() / 1000);
  for (const symbol of await tracked(env)) {
    if (!prices[symbol]) continue;
    (series[symbol] = series[symbol] || []).push([now, prices[symbol][0]]);
  }
  await kvPut(env, `us:day:${today}`, series, 5 * 86400);
  await kvPut(env, "us:lastday", today);
}

/// Once a day after the US close: closing prices for every exchange Dipwise users follow, added to each stock's history.
async function refreshClosingPrices(env, ctx) {
  const symbols = await tracked(env);
  const mics = new Set();
  for (const symbol of symbols) {
    const listing = parse(symbol);
    if (listing.isUS) US_MICS.forEach((mic) => mics.add(mic));
    else mics.add(listing.mic);
  }
  const closes = {};
  for (const mic of mics) {
    for (const row of await exchangePages(env, `exchanges/${mic}/eod/latest`)) if (row.symbol) closes[row.symbol] = row;
  }
  for (const symbol of symbols) {
    const row = closes[symbol];
    const history = await kvJSON(env, `hist:${symbol}`);
    if (!row || !history) continue;
    const scale = isPence(row.price_currency) ? 0.01 : 1;
    const bar = { date: sessionSeconds(row.date), open: Number(row.open ?? row.close) * scale, close: Number(row.close) * scale,
                  high: Number(row.high ?? row.close) * scale, low: Number(row.low ?? row.close) * scale,
                  volume: Number(row.volume || 0), dividend: Number(row.dividend || 0) * scale };
    const split = Number(row.split_factor || 1);
    // A split today divides every earlier price, so the history stays continuous.
    if (split > 0 && split !== 1) {
      history.bars = history.bars.map((old) => ({ ...old, open: old.open / split, close: old.close / split, high: (old.high ?? old.close) / split, low: (old.low ?? old.close) / split, dividend: old.dividend / split, volume: old.volume * split }));
      // The app moves people's shares, costs and alert prices by the same ratio.
      history.splits = [...(history.splits || []), { date: bar.date, ratio: split }].slice(-20);
    }
    const last = history.bars[history.bars.length - 1];
    if (last && day(last.date) === day(bar.date)) history.bars[history.bars.length - 1] = bar;
    else history.bars.push(bar);
    // About fifteen months, enough for every indicator and the 1Y chart.
    history.bars = history.bars.slice(-320);
    history.dividends = history.bars.filter((b) => b.dividend > 0).map((b) => ({ date: b.date, amount: b.dividend }));
    await kvPut(env, `hist:${symbol}`, history);
  }
}

/// A stock's history from storage. The first time anyone opens a stock it's fetched once from Marketstack; after that
/// the daily closing run keeps it current, so opening it again costs nothing.
async function storedHistory(listing, env, ctx) {
  const stored = await kvJSON(env, `hist:${listing.vendor}`);
  // Writes only when the stock is missing, so a lost update from two first opens at once heals on the next open.
  ctx.waitUntil(track(env, listing.vendor));
  if (stored && stored.bars && stored.bars.length) return stored;
  const fresh = await dailyHistory(listing, 1, env, ctx);
  if (fresh.bars.length) ctx.waitUntil(kvPut(env, `hist:${listing.vendor}`, fresh));
  return fresh;
}

/// Regular European hours (Xetra, London, Paris, …) in Central European time, with room for the closing auctions.
function europeIsOpen(date) {
  const parts = Object.fromEntries(new Intl.DateTimeFormat("en-US", {
    timeZone: "Europe/Berlin", weekday: "short", hour: "numeric", minute: "numeric", hour12: false,
  }).formatToParts(date).map((part) => [part.type, part.value]));
  if (parts.weekday === "Sat" || parts.weekday === "Sun") return false;
  const minutes = Number(parts.hour) * 60 + Number(parts.minute);
  return minutes >= 8 * 60 && minutes <= 17 * 60 + 45;
}

/// Regular US hours in New York time, with a little room for the last bar.
function usMarketIsOpen(date) {
  const parts = Object.fromEntries(new Intl.DateTimeFormat("en-US", {
    timeZone: "America/New_York", weekday: "short", hour: "numeric", minute: "numeric", hour12: false,
  }).formatToParts(date).map((part) => [part.type, part.value]));
  if (parts.weekday === "Sat" || parts.weekday === "Sun") return false;
  const minutes = Number(parts.hour) * 60 + Number(parts.minute);
  return minutes >= 9 * 60 + 30 && minutes <= 16 * 60 + 15;
}

// MARK: - Server alerts
//
// Each device's price-level alerts, checked every 15 minutes. With the D1 database bound as `DB` (schema.sql), alerts
// are stored one row each and indexed by symbol, so a run prices every symbol once, finds only the alerts that crossed
// with one query per symbol, and sends pushes in parallel batches; that keeps working with tens of thousands of
// devices. Without `DB`, the original KV layout is used, which is fine for a beta of a few hundred devices.
//
// Every registration carries the device's own random secret (X-Device-Secret). The first registration stores its
// SHA-256; later ones must match, so knowing a push token isn't enough to replace or clear someone's alerts.

const PUSH_BATCH = 25;
const REST_MS = 20 * 60 * 60 * 1000;
const MAX_ALERTS = 200;

async function sha256Hex(text) {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

/// Only what an alert needs, with every field checked, so nothing odd is ever stored or pushed.
function cleanAlerts(list) {
  return list.slice(0, MAX_ALERTS).flatMap((alert) => {
    const rule = cleanRule(alert.rule);
    const level = rule ? 0 : Number(alert.level);
    if (typeof alert.id !== "string" || typeof alert.symbol !== "string" || !Number.isFinite(level) || (!rule && level <= 0)) return [];
    return [{
      rule,
      id: alert.id.slice(0, 64),
      symbol: alert.symbol.toUpperCase().slice(0, 24),
      below: Boolean(alert.below),
      level,
      currency: /^[A-Z]{3}$/.test(alert.currency || "") ? alert.currency : "USD",
      title: String(alert.title || "").slice(0, 120),
      body: String(alert.body || "").slice(0, 240),
    }];
  });
}

// MARK: - Smart alerts
//
// Alerts that aren't a single price level (RSI, a big daily move or gap, a weekly drop, a losing streak, a golden or
// death cross, a trailing stop that follows new highs) are checked here too, from the same cached daily history the
// app's charts use, so they cost no extra Marketstack requests. Like on the device, each fires when its condition
// becomes true, not again while it stays true.

const RULE_KINDS = new Set(["dailyMove", "gapMove", "weeklyDrop", "losingStreak", "rsiBelow", "rsiAbove", "goldenCross", "deathCross", "trailingStop",
  "belowAverage", "aboveAverage", "newLow", "newHigh", "bollingerLow", "bollingerHigh", "macdBullish", "macdBearish"]);

function cleanRule(rule) {
  if (!rule || typeof rule !== "object" || !RULE_KINDS.has(rule.kind)) return null;
  const value = Number(rule.value) || 0;
  const days = Math.max(1, Math.min(250, Math.round(Number(rule.days) || 1)));
  const peak = Math.max(0, Number(rule.peak) || 0);
  const since = Math.max(0, Math.round(Number(rule.since) || 0));
  if (!Number.isFinite(value) || value < 0 || value > 100) return null;
  return { kind: rule.kind, value, days, peak, since };
}

/// Exponential moving average, the same as Quote.ema in the app: seeded with the first value.
function ema(values, period) {
  const k = 2 / (period + 1);
  const result = [];
  for (const value of values) result.push(result.length ? value * k + result[result.length - 1] * (1 - k) : value);
  return result;
}

function average(values) {
  return values.reduce((sum, value) => sum + value, 0) / values.length;
}

/// Wilder's RSI, the same as Quote.rsi() in the app.
function rsi(closes, period = 14) {
  if (closes.length <= period + 1) return null;
  const changes = closes.slice(1).map((close, index) => close - closes[index]);
  let gain = average(changes.slice(0, period).map((c) => Math.max(c, 0)));
  let loss = average(changes.slice(0, period).map((c) => Math.max(-c, 0)));
  for (const change of changes.slice(period)) {
    gain = (gain * (period - 1) + Math.max(change, 0)) / period;
    loss = (loss * (period - 1) + Math.max(-change, 0)) / period;
  }
  return loss > 0 ? 100 - 100 / (1 + gain / loss) : 100;
}

/// Whether a smart alert's condition holds, from the stock's daily closes with today's fresh price last.
function ruleMet(rule, data, price) {
  const closes = data.closes.slice();
  closes[closes.length - 1] = price;
  const count = closes.length;
  const previous = count >= 2 ? closes[count - 2] : price;
  switch (rule.kind) {
    case "dailyMove": return previous > 0 && Math.abs(price / previous - 1) >= rule.value;
    case "gapMove": {
      const open = data.opens[data.opens.length - 1];
      return open > 0 && previous > 0 && Math.abs(open / previous - 1) >= rule.value;
    }
    case "weeklyDrop": {
      const then = closes[count - 1 - rule.days];
      return then > 0 && price / then - 1 <= -rule.value;
    }
    case "losingStreak": {
      let streak = 0;
      for (let index = count - 1; index > 0 && closes[index] < closes[index - 1]; index--) streak++;
      return streak >= rule.days;
    }
    case "rsiBelow": { const value = rsi(closes); return value !== null && value <= rule.value; }
    case "rsiAbove": { const value = rsi(closes); return value !== null && value >= rule.value; }
    case "goldenCross":
    case "deathCross": {
      if (count < 200) return false;
      const fast = average(closes.slice(-50));
      const slow = average(closes.slice(-200));
      return rule.kind === "goldenCross" ? fast > slow : fast < slow;
    }
    // Levels that move every day: worked out from today's history, not frozen at the price they had when set.
    case "belowAverage":
    case "aboveAverage": {
      if (count < rule.days) return false;
      const level = average(closes.slice(-rule.days));
      return rule.kind === "belowAverage" ? price <= level : price >= level;
    }
    case "newLow":
    case "newHigh": {
      if (count < 2) return false;
      const before = closes.slice(0, -1);
      return rule.kind === "newLow" ? price <= Math.min(...before) : price >= Math.max(...before);
    }
    case "bollingerLow":
    case "bollingerHigh": {
      if (count < 20) return false;
      const window = closes.slice(-20);
      const mean = average(window);
      const deviation = Math.sqrt(average(window.map((value) => (value - mean) ** 2)));
      return rule.kind === "bollingerLow" ? price <= mean - 2 * deviation : price >= mean + 2 * deviation;
    }
    case "macdBullish":
    case "macdBearish": {
      if (count <= 35) return false;
      const fast = ema(closes, 12);
      const slow = ema(closes, 26);
      const line = fast.map((value, index) => value - slow[index]);
      const signal = ema(line, 9);
      const last = line[line.length - 1];
      const lastSignal = signal[signal.length - 1];
      return rule.kind === "macdBullish" ? last > lastSignal : last < lastSignal;
    }
    case "trailingStop": {
      // The highest close since the alert was set, so the stop climbs with the stock even while the app is closed.
      let peak = Math.max(rule.peak, price);
      data.dates.forEach((date, index) => { if (date >= rule.since) peak = Math.max(peak, closes[index]); });
      return price <= peak * (1 - rule.value);
    }
    default: return false;
  }
}

/// Each symbol's daily data for smart alerts, from the cached quote, priced at the fresh price just checked.
async function ruleData(symbols, env, ctx) {
  const data = {};
  const one = async (symbol) => {
    const result = await quote(new URLSearchParams({ symbol }), env, ctx).catch(() => null);
    if (result && result.closes.length) data[symbol] = result;
  };
  for (let index = 0; index < symbols.length; index += 6) await Promise.all(symbols.slice(index, index + 6).map(one));
  return data;
}

/// Stores a device's alerts, keeping when each one last fired so a re-sync doesn't fire it again.
async function registerDevice(request, env) {
  const body = await request.json();
  if (typeof body.token !== "string" || !/^[0-9a-f]{64,200}$/i.test(body.token) || !Array.isArray(body.alerts)) {
    throw failure(400, "token and alerts required");
  }
  const secret = request.headers.get("x-device-secret") || "";
  if (secret.length < 32) throw failure(401, "device secret required");
  const secretHash = await sha256Hex(secret);
  const alerts = cleanAlerts(body.alerts);
  const device = {
    token: body.token,
    environment: body.environment === "production" ? "production" : "sandbox",
    locale: /^[A-Za-z_-]{2,16}$/.test(body.locale || "") ? body.locale : "en-US",
  };
  return env.DB ? registerD1(env, device, secretHash, alerts) : registerKV(env, device, secretHash, alerts);
}

async function registerD1(env, device, secretHash, alerts) {
  const existing = await env.DB.prepare("SELECT secret FROM devices WHERE token = ?").bind(device.token).first();
  if (existing && existing.secret && existing.secret !== secretHash) throw failure(403, "wrong device secret");
  const statements = [];
  if (alerts.length === 0) {
    statements.push(env.DB.prepare("DELETE FROM alerts WHERE token = ?").bind(device.token));
    statements.push(env.DB.prepare("DELETE FROM devices WHERE token = ?").bind(device.token));
    await env.DB.batch(statements);
    return { ok: true, alerts: 0 };
  }
  statements.push(env.DB.prepare(
    "INSERT INTO devices (token, secret, environment, locale, updated_at) VALUES (?, ?, ?, ?, ?) " +
    "ON CONFLICT(token) DO UPDATE SET environment = excluded.environment, locale = excluded.locale, updated_at = excluded.updated_at"
  ).bind(device.token, secretHash, device.environment, device.locale, Date.now()));
  // Alerts that are gone are removed; the rest keep when they last fired.
  const ids = alerts.map((alert) => alert.id);
  statements.push(env.DB.prepare(
    `DELETE FROM alerts WHERE token = ? AND id NOT IN (${ids.map(() => "?").join(",")})`
  ).bind(device.token, ...ids));
  for (const alert of alerts) {
    statements.push(env.DB.prepare(
      "INSERT INTO alerts (token, id, symbol, below, level, currency, title, body, rule, fired_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 0) " +
      "ON CONFLICT(token, id) DO UPDATE SET symbol = excluded.symbol, below = excluded.below, level = excluded.level, " +
      "currency = excluded.currency, title = excluded.title, body = excluded.body, rule = excluded.rule"
    ).bind(device.token, alert.id, alert.symbol, alert.below ? 1 : 0, alert.level, alert.currency, alert.title, alert.body,
           alert.rule ? JSON.stringify(alert.rule) : null));
  }
  await env.DB.batch(statements);
  return { ok: true, alerts: alerts.length };
}

async function registerKV(env, device, secretHash, alerts) {
  const key = `device:${device.token}`;
  const previous = JSON.parse((await env.DEVICES.get(key)) || "{}");
  if (previous.secret && previous.secret !== secretHash) throw failure(403, "wrong device secret");
  const fired = previous.fired || {};
  const ids = new Set(alerts.map((alert) => alert.id));
  for (const id of Object.keys(fired)) if (!ids.has(id)) delete fired[id];
  if (alerts.length === 0) {
    await env.DEVICES.delete(key);
    return { ok: true, alerts: 0 };
  }
  const met = previous.met || {};
  for (const id of Object.keys(met)) if (!ids.has(id)) delete met[id];
  await env.DEVICES.put(key, JSON.stringify({ ...device, secret: secretHash, alerts, fired, met, updated: Date.now() }));
  return { ok: true, alerts: alerts.length };
}

/// The price each symbol is checked against, fetched a few at a time. Only fresh prices: a stale one never fires.
/// The price each alerted stock is checked at, and for markets followed by their close, that day's low and high in
/// `ranges`, so a buy zone the price dipped into during the session fires even when it closed back above it.
async function alertPrices(symbols, env, ctx, ranges = {}) {
  const prices = {};
  const one = async (symbol) => {
    let listing;
    try { listing = parse(symbol); } catch { return; }
    const latest = await latestPrice(listing, env, ctx).catch(() => null);
    if (latest && Date.now() / 1000 - latest.date < 60 * 60) {
      prices[symbol] = latest.price;
    } else if (!listing.isUS && env.EU_LIVE !== "1") {
      // Markets followed by their close: the latest close, once it's from the last day and a half.
      const history = bulk(env) ? await kvJSON(env, `hist:${listing.vendor}`) : await dailyHistory(listing, 1, env, ctx).catch(() => null);
      const last = history && history.bars && history.bars[history.bars.length - 1];
      if (last && Date.now() / 1000 - last.date < 36 * 60 * 60) {
        prices[symbol] = last.close;
        if (last.low > 0 && last.high > 0) ranges[symbol] = { low: Math.min(last.low, last.close), high: Math.max(last.high, last.close) };
      }
    }
  };
  for (let index = 0; index < symbols.length; index += 6) await Promise.all(symbols.slice(index, index + 6).map(one));
  return prices;
}

/// The price a level alert is judged at: the day's low for an alert below (it was touched if the low reached it),
/// the day's high for one above, otherwise the price itself.
function touchPrice(alert, symbol, prices, ranges) {
  const range = ranges[symbol];
  if (!range) return prices[symbol];
  return alert.below ? range.low : range.high;
}

// MARK: - Splits
//
// After a split, prices change overnight (a 10-for-1 split takes $1,200 to $120) but an alert's level is the price the
// app sent before it. Until the app opens and sends adjusted levels, the server divides each level, and a trailing
// stop's peak, by the splits since that device last sent its alerts, so a split never fires a buy zone by mistake.

/// Splits in the last 45 days for each symbol, from the cached history the charts already use.
async function recentSplits(symbols, env, ctx) {
  const since = Date.now() / 1000 - 45 * 86400;
  const found = {};
  const one = async (symbol) => {
    const result = await quote(new URLSearchParams({ symbol }), env, ctx).catch(() => null);
    const splits = ((result && result.splits) || []).filter((split) => split.date >= since && split.ratio > 0 && split.ratio !== 1);
    if (splits.length) found[symbol] = splits;
  };
  for (let index = 0; index < symbols.length; index += 6) await Promise.all(symbols.slice(index, index + 6).map(one));
  return found;
}

/// How much prices have been divided by since `sentAt` (milliseconds): 1 when there was no split since.
function splitFactor(splits, sentAt) {
  return (splits || []).reduce((factor, split) => split.date * 1000 > sentAt ? factor * split.ratio : factor, 1);
}

/// An alert's level and rule as they are after the splits since it was sent.
function adjusted(alert, factor) {
  if (factor === 1) return alert;
  const rule = alert.rule && typeof alert.rule === "object" ? { ...alert.rule, peak: alert.rule.peak / factor } : alert.rule;
  return { ...alert, level: alert.level / factor, rule };
}

function pushPayload(alert, locale, price) {
  const formatted = new Intl.NumberFormat(String(locale).replace("_", "-"), { style: "currency", currency: alert.currency || "USD" }).format(price);
  return {
    aps: { alert: { title: alert.title, body: alert.body.replace("{price}", formatted) }, sound: "owlfolio-alert.caf", "thread-id": alert.symbol },
    symbol: alert.symbol,
    alertID: alert.id,
  };
}

/// Every 15 minutes on weekdays: price each alerted stock once, push every crossed alert.
async function checkAlerts(env, ctx) {
  return env.DB ? checkAlertsD1(env, ctx) : checkAlertsKV(env, ctx);
}

async function checkAlertsD1(env, ctx) {
  const { results: rows } = await env.DB.prepare("SELECT DISTINCT symbol FROM alerts").all();
  const ranges = {};
  const prices = await alertPrices(rows.map((row) => row.symbol), env, ctx, ranges);
  const restBefore = Date.now() - REST_MS;
  const splits = await recentSplits(Object.keys(prices), env, ctx);
  await checkRulesD1(env, ctx, prices, splits);
  for (const [symbol, price] of Object.entries(prices)) {
    if (splits[symbol]) {
      await checkSplitLevelsD1(env, symbol, prices, ranges, splits[symbol], restBefore);
      continue;
    }
    // Only the price-level alerts on this stock that are crossed now and haven't fired in the last 20 hours.
    const { results: due } = await env.DB.prepare(
      "SELECT a.token, a.id, a.symbol, a.below, a.level, a.currency, a.title, a.body, d.environment, d.locale " +
      "FROM alerts a JOIN devices d ON d.token = a.token " +
      "WHERE a.symbol = ? AND a.rule IS NULL AND a.fired_at < ? AND ((a.below = 1 AND a.level >= ?) OR (a.below = 0 AND a.level <= ?))"
    ).bind(symbol, restBefore, ranges[symbol] ? ranges[symbol].low : price, ranges[symbol] ? ranges[symbol].high : price).all();
    for (let index = 0; index < due.length; index += PUSH_BATCH) {
      const batch = due.slice(index, index + PUSH_BATCH);
      // A zone touched during the day is reported at the price it reached there.
      const statuses = await Promise.all(batch.map((row) =>
        sendPush(env, row, pushPayload(row, row.locale, touchPrice({ below: row.below === 1 }, symbol, prices, ranges))).catch(() => 0)));
      const updates = [];
      batch.forEach((row, i) => {
        if (statuses[i] === 200) updates.push(env.DB.prepare("UPDATE alerts SET fired_at = ? WHERE token = ? AND id = ?").bind(Date.now(), row.token, row.id));
        if (statuses[i] === 410) {
          updates.push(env.DB.prepare("DELETE FROM alerts WHERE token = ?").bind(row.token));
          updates.push(env.DB.prepare("DELETE FROM devices WHERE token = ?").bind(row.token));
        }
      });
      if (updates.length) await env.DB.batch(updates);
    }
  }
}

/// Price levels on a stock that split recently: each level divided by the splits since its device last sent it.
async function checkSplitLevelsD1(env, symbol, prices, ranges, splits, restBefore) {
  const { results: alerts } = await env.DB.prepare(
    "SELECT a.token, a.id, a.symbol, a.below, a.level, a.currency, a.title, a.body, d.environment, d.locale, d.updated_at " +
    "FROM alerts a JOIN devices d ON d.token = a.token WHERE a.symbol = ? AND a.rule IS NULL AND a.fired_at < ?"
  ).bind(symbol, restBefore).all();
  const due = alerts.filter((row) => {
    const level = row.level / splitFactor(splits, row.updated_at);
    const touched = touchPrice({ below: row.below === 1 }, symbol, prices, ranges);
    return row.below === 1 ? touched <= level : touched >= level;
  });
  const updates = [];
  for (let index = 0; index < due.length; index += PUSH_BATCH) {
    const batch = due.slice(index, index + PUSH_BATCH);
    const statuses = await Promise.all(batch.map((row) =>
      sendPush(env, row, pushPayload(row, row.locale, touchPrice({ below: row.below === 1 }, symbol, prices, ranges))).catch(() => 0)));
    batch.forEach((row, i) => {
      if (statuses[i] === 200) updates.push(env.DB.prepare("UPDATE alerts SET fired_at = ? WHERE token = ? AND id = ?").bind(Date.now(), row.token, row.id));
    });
  }
  for (let index = 0; index < updates.length; index += 50) await env.DB.batch(updates.slice(index, index + 50));
}

/// Smart alerts in D1: each one's condition is worked out, and it fires the run it turns true.
async function checkRulesD1(env, ctx, prices, splits = {}) {
  const { results: rows } = await env.DB.prepare("SELECT DISTINCT symbol FROM alerts WHERE rule IS NOT NULL").all();
  const symbols = rows.map((row) => row.symbol).filter((symbol) => prices[symbol] !== undefined);
  const data = await ruleData(symbols, env, ctx);
  for (const symbol of Object.keys(data)) {
    const { results: alerts } = await env.DB.prepare(
      "SELECT a.token, a.id, a.symbol, a.currency, a.title, a.body, a.rule, a.met, d.environment, d.locale, d.updated_at " +
      "FROM alerts a JOIN devices d ON d.token = a.token WHERE a.symbol = ? AND a.rule IS NOT NULL"
    ).bind(symbol).all();
    const updates = [];
    const due = [];
    for (const alert of alerts) {
      const rule = adjusted({ level: 0, rule: JSON.parse(alert.rule) }, splitFactor(splits[symbol], alert.updated_at)).rule;
      const met = ruleMet(rule, data[symbol], prices[symbol]);
      if (met !== Boolean(alert.met)) updates.push(env.DB.prepare("UPDATE alerts SET met = ? WHERE token = ? AND id = ?").bind(met ? 1 : 0, alert.token, alert.id));
      if (met && !alert.met) due.push(alert);
    }
    for (let index = 0; index < due.length; index += PUSH_BATCH) {
      const batch = due.slice(index, index + PUSH_BATCH);
      const statuses = await Promise.all(batch.map((row) => sendPush(env, row, pushPayload(row, row.locale, prices[symbol])).catch(() => 0)));
      batch.forEach((row, i) => {
        if (statuses[i] === 200) updates.push(env.DB.prepare("UPDATE alerts SET fired_at = ? WHERE token = ? AND id = ?").bind(Date.now(), row.token, row.id));
        if (statuses[i] === 410) {
          updates.push(env.DB.prepare("DELETE FROM alerts WHERE token = ?").bind(row.token));
          updates.push(env.DB.prepare("DELETE FROM devices WHERE token = ?").bind(row.token));
        }
      });
    }
    for (let index = 0; index < updates.length; index += 50) await env.DB.batch(updates.slice(index, index + 50));
  }
}

async function checkAlertsKV(env, ctx) {
  const devices = [];
  let cursor;
  do {
    const page = await env.DEVICES.list({ prefix: "device:", cursor });
    const loaded = await Promise.all(page.keys.map((entry) => env.DEVICES.get(entry.name)));
    for (const text of loaded) {
      const device = JSON.parse(text || "null");
      if (device) devices.push(device);
    }
    cursor = page.list_complete ? undefined : page.cursor;
  } while (cursor);

  const ranges = {};
  const prices = await alertPrices([...new Set(devices.flatMap((device) => device.alerts.map((alert) => alert.symbol)))], env, ctx, ranges);
  const ruled = [...new Set(devices.flatMap((device) => device.alerts.filter((alert) => alert.rule).map((alert) => alert.symbol)))];
  const data = await ruleData(ruled.filter((symbol) => prices[symbol] !== undefined), env, ctx);
  const splits = await recentSplits(Object.keys(prices), env, ctx);
  for (const device of devices) {
    let changed = false;
    let gone = false;
    device.met = device.met || {};
    const due = device.alerts.filter((sent) => {
      const alert = adjusted(sent, splitFactor(splits[sent.symbol], device.updated ?? Number.MAX_SAFE_INTEGER));
      const price = prices[alert.symbol];
      if (price === undefined) return false;
      if (alert.rule) {
        if (!data[alert.symbol]) return false;
        const met = ruleMet(alert.rule, data[alert.symbol], price);
        const turned = met && !device.met[alert.id];
        if (met !== Boolean(device.met[alert.id])) { device.met[alert.id] = met; changed = true; }
        return turned;
      }
      const touched = touchPrice(alert, alert.symbol, prices, ranges);
      const crossed = alert.below ? touched <= alert.level : touched >= alert.level;
      return crossed && Date.now() - (device.fired[alert.id] || 0) >= REST_MS;
    });
    const statuses = await Promise.all(due.map((alert) => sendPush(env, device, pushPayload(alert, device.locale,
      alert.rule ? prices[alert.symbol] : touchPrice(alert, alert.symbol, prices, ranges))).catch(() => 0)));
    due.forEach((alert, i) => {
      if (statuses[i] === 410) gone = true;
      if (statuses[i] === 200) { device.fired[alert.id] = Date.now(); changed = true; }
    });
    if (gone) await env.DEVICES.delete(`device:${device.token}`);
    else if (changed) await env.DEVICES.put(`device:${device.token}`, JSON.stringify(device));
  }
}

// MARK: - APNs

let cachedToken = null;

/// An ES256 provider token, reused for 50 minutes as Apple asks.
async function providerToken(env) {
  if (cachedToken && Date.now() - cachedToken.issued < 50 * 60 * 1000) return cachedToken.value;
  const pem = env.APNS_KEY.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey("pkcs8", der, { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const issued = Math.floor(Date.now() / 1000);
  const encode = (object) => base64url(new TextEncoder().encode(JSON.stringify(object)));
  const unsigned = `${encode({ alg: "ES256", kid: env.APNS_KEY_ID })}.${encode({ iss: env.APNS_TEAM_ID, iat: issued })}`;
  const signature = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, new TextEncoder().encode(unsigned));
  cachedToken = { value: `${unsigned}.${base64url(new Uint8Array(signature))}`, issued: Date.now() };
  return cachedToken.value;
}

async function sendPush(env, device, payload) {
  const host = device.environment === "production" ? "https://api.push.apple.com" : "https://api.sandbox.push.apple.com";
  const response = await fetch(`${host}/3/device/${device.token}`, {
    method: "POST",
    headers: {
      authorization: `bearer ${await providerToken(env)}`,
      "apns-topic": env.BUNDLE_ID,
      "apns-push-type": "alert",
      "apns-priority": "10",
      "content-type": "application/json",
    },
    body: JSON.stringify(payload),
  });
  return response.status;
}

function base64url(bytes) {
  let text = "";
  for (const byte of bytes) text += String.fromCharCode(byte);
  return btoa(text).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

// MARK: - Marketstack access, cached once for everyone

/// One Marketstack call, cached in KV. `ttl` is seconds, or a function of the answer that returns seconds.
async function vendor(path, query, ttl, env, ctx) {
  const key = `ms:${path}:${Object.entries(query).map(([k, v]) => `${k}=${v}`).join("&")}`;
  return cached(key, ttl, env, ctx, async () => {
    const url = new URL(`${VENDOR}/${path}`);
    for (const [name, value] of Object.entries(query)) if (value !== null && value !== undefined) url.searchParams.set(name, value);
    url.searchParams.set("access_key", env.MARKETSTACK_KEY);
    const response = await fetch(url);
    const body = await response.json().catch(() => ({}));
    if (!response.ok || body.error) {
      const info = body.error ? `${body.error.code || ""} ${body.error.message || body.error.info || body.error.type || ""}` : `marketstack ${response.status}`;
      throw failure(response.status === 404 ? 404 : 502, info.trim());
    }
    const symbols = query.symbols ? String(query.symbols).split(",").length : 1;
    ctx.waitUntil(countRequests(env, symbols));
    return body;
  });
}

/// A value from KV while it's fresh, or freshly made. Past the daily budget, or if making it fails, the last stored
/// value is used however old, so the app keeps working and the month's quota is never blown.
async function cached(key, ttl, env, ctx, make) {
  const store = env.CACHE || env.DEVICES;
  const stored = await store.get(key, "json");
  const now = Date.now() / 1000;
  if (stored && now - stored.at < stored.ttl) return stored.body;
  if (stored && key.startsWith("ms:") && (await usedToday(env)) >= budget(env)) return stored.body;
  try {
    const body = await make();
    const seconds = typeof ttl === "function" ? ttl(body) : ttl;
    ctx.waitUntil(store.put(key, JSON.stringify({ at: now, ttl: seconds, body }), { expirationTtl: KEEP }));
    return body;
  } catch (error) {
    if (stored) return stored.body;
    throw error;
  }
}

function budget(env) {
  return Number(env.DAILY_BUDGET || 3000);
}

async function usedToday(env) {
  if (env.DB) {
    const row = await env.DB.prepare("SELECT count FROM usage WHERE day = ?").bind(new Date().toISOString().slice(0, 10)).first();
    return Number(row ? row.count : 0);
  }
  const store = env.CACHE || env.DEVICES;
  return Number((await store.get(`usage:${new Date().toISOString().slice(0, 10)}`)) || 0);
}

/// Marketstack counts every symbol in a request. With D1 the count is one atomic upsert, so concurrent requests are
/// never lost; without it, KV's read-then-write can undercount a little, which is fine for a safety margin.
async function countRequests(env, count) {
  const day = new Date().toISOString().slice(0, 10);
  if (env.DB) {
    await env.DB.prepare("INSERT INTO usage (day, count) VALUES (?, ?) ON CONFLICT(day) DO UPDATE SET count = count + excluded.count")
      .bind(day, count).run();
    return;
  }
  const store = env.CACHE || env.DEVICES;
  const key = `usage:${day}`;
  const used = Number((await store.get(key)) || 0);
  await store.put(key, String(used + count), { expirationTtl: 40 * 86400 });
}

// MARK: - Symbols

/// The app's Yahoo-style symbol → what Marketstack calls it, and where it trades.
function parse(symbol) {
  const upper = INDEX_ETFS[symbol] || symbol.toUpperCase();
  if (upper.startsWith("^") || /-USD$/.test(upper)) throw failure(404, "not available");
  const dot = upper.lastIndexOf(".");
  const suffix = dot > 0 ? upper.slice(dot + 1) : "";
  const mic = EXCHANGES[suffix];
  if (!mic) return { isUS: true, base: upper, vendor: upper, mic: null };
  const base = upper.slice(0, dot);
  return { isUS: false, base, vendor: `${base}.${MARKETSTACK_SUFFIX[suffix] || suffix}`, mic };
}

/// A Marketstack ticker and its exchange → the app's Yahoo-style symbol.
function toApp(ticker, mic) {
  if (US_EXCHANGES.has(mic)) return ticker.replace(/\.(?=[A-Z]$)/, "-");
  const dot = ticker.lastIndexOf(".");
  const base = dot > 0 ? ticker.slice(0, dot) : ticker;
  const suffix = Object.keys(EXCHANGES).find((key) => EXCHANGES[key] === mic);
  return suffix ? `${base}.${suffix}` : ticker;
}

function exchangeName(code) {
  const names = { XNAS: "NASDAQ", XNYS: "NYSE", ARCX: "NYSE Arca", BATS: "Cboe", XETR: "Xetra", XFRA: "Frankfurt", XLON: "London",
                  XAMS: "Amsterdam", XPAR: "Paris", XSWX: "SIX Swiss", XMIL: "Milan", XMAD: "Madrid", XWBO: "Vienna", XSTO: "Stockholm",
                  XTSE: "Toronto", XJPX: "Tokyo", XHKG: "Hong Kong", XASX: "ASX" };
  return names[code] || code || "";
}

function assetType(type) {
  if (/ETF/i.test(type || "")) return "ETF";
  if (/Index/i.test(type || "")) return "INDEX";
  if (/Fund/i.test(type || "")) return "MUTUALFUND";
  return "EQUITY";
}

function isPence(currency) {
  return currency === "GBX" || currency === "GBp";
}

// MARK: - Helpers

/// An ISO 8601 date from Marketstack → seconds since 1970. Day-only dates are treated as that day's close.
function seconds(text) {
  if (!text) return Math.floor(Date.now() / 1000);
  const iso = text.length <= 10 ? `${text}T20:00:00Z` : text.replace(/\+0000$/, "Z");
  return Math.floor(Date.parse(iso) / 1000);
}

/// An end-of-day bar's date → that session's US close, the way the app dates every daily bar.
function sessionSeconds(text) {
  return Math.floor(Date.parse(`${String(text).slice(0, 10)}T20:00:00Z`) / 1000);
}

/// The calendar day of a timestamp, in UTC, for telling sessions apart.
function day(time) {
  return new Date(time * 1000).toISOString().slice(0, 10);
}

function failure(status, message) {
  const error = new Error(message);
  error.status = status;
  return error;
}

function json(body, maxAge = 0) {
  return new Response(JSON.stringify(body), {
    headers: { "content-type": "application/json", "cache-control": maxAge ? `public, max-age=${maxAge}` : "no-store" },
  });
}
