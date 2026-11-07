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
//   POST /devices                  a device's push token and its price-level alerts, checked by the cron below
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
      await checkAlerts(env, ctx);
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
  if (!fiveYears) {
    const latest = await latestPrice(listing, env, ctx).catch(() => null);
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

  return {
    symbol,
    name: history.name || symbol,
    currency: history.currency,
    exchange: history.exchange,
    assetType: history.assetType,
    price,
    previousClose: closes.length >= 2 ? closes[closes.length - 2] : price,
    closes,
    dates,
    dividends: history.dividends,
    opens,
    volumes,
    updatedAt: Math.floor(Date.now() / 1000),
    delay: null,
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
  const body = await cached(`etf:${twin}`, ETF_KEEP, env, ctx, async () => {
    const url = new URL(`${VENDOR}/etfholdings`);
    url.searchParams.set("ticker", twin);
    url.searchParams.set("limit", "1000");
    url.searchParams.set("access_key", env.MARKETSTACK_KEY);
    const response = await fetch(url);
    const result = await response.json().catch(() => ({}));
    await countRequests(env, 20);
    if (!response.ok || result.error) throw failure(response.status === 404 ? 404 : 502, "etf holdings unavailable");
    return summarizeHoldings(result);
  });
  if (!body || !body.holdings || body.holdings.length === 0) throw failure(404, "no holdings for this ETF");
  return { symbol, basedOn: twin === listing.vendor ? null : twin, ...body };
}

/// The fund filing → the top companies and the countries, in percent of the fund.
function summarizeHoldings(result) {
  const root = result.data || result;
  const output = (Array.isArray(root) ? root[0] : root)?.output || root.output || {};
  const rows = (output.holdings || []).map((row) => row.investment_security || row).filter(Boolean);
  const positions = rows
    .map((row) => ({ name: row.name || row.title || "", isin: row.isin || null, weight: Number(row.percent_value || 0) / 100,
                     country: row.invested_country || null, category: row.asset_category || "" }))
    .filter((row) => row.weight > 0 && row.name);
  const countries = {};
  for (const row of positions) if (row.country) countries[row.country] = (countries[row.country] || 0) + row.weight;
  return {
    asOf: output.attributes?.end_report_period || null,
    holdings: positions.sort((a, b) => b.weight - a.weight).slice(0, 40).map(({ name, isin, weight }) => ({ name, isin, weight })),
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
  for (let index = rows.length - 1; index >= 0; index--) {
    const row = rows[index];
    const bar = {
      date: sessionSeconds(row.date),
      open: Number(row.open ?? row.close) * scale / factor,
      close: Number(row.close) * scale / factor,
      volume: Number(row.volume || 0) * factor,
      dividend: Number(row.dividend || 0) * scale / factor,
    };
    adjusted.push(bar);
    const split = Number(row.split_factor || 1);
    if (split > 0 && split !== 1) factor *= split;
  }
  adjusted.reverse();
  const bars = adjusted.filter((bar) => bar.close > 0);
  return {
    bars,
    name: first.name,
    currency: pence ? "GBP" : (first.price_currency || "USD").toUpperCase(),
    exchange: exchangeName(first.exchange_code || listing.mic || first.exchange),
    assetType: assetType(first.asset_type),
    dividends: bars.filter((bar) => bar.dividend > 0).map((bar) => ({ date: bar.date, amount: bar.dividend })),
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
                  volume: Number(row.volume || 0), dividend: Number(row.dividend || 0) * scale };
    const split = Number(row.split_factor || 1);
    // A split today divides every earlier price, so the history stays continuous.
    if (split > 0 && split !== 1) {
      history.bars = history.bars.map((old) => ({ ...old, open: old.open / split, close: old.close / split, dividend: old.dividend / split, volume: old.volume * split }));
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

/// Regular US hours in New York time, with a little room for the last bar.
function usMarketIsOpen(date) {
  const parts = Object.fromEntries(new Intl.DateTimeFormat("en-US", {
    timeZone: "America/New_York", weekday: "short", hour: "numeric", minute: "numeric", hour12: false,
  }).formatToParts(date).map((part) => [part.type, part.value]));
  if (parts.weekday === "Sat" || parts.weekday === "Sun") return false;
  const minutes = Number(parts.hour) * 60 + Number(parts.minute);
  return minutes >= 9 * 60 + 30 && minutes <= 16 * 60 + 15;
}

// MARK: - Instant alerts

/// Stores a device's alerts, keeping when each one last fired so a re-sync doesn't fire it again.
async function registerDevice(request, env) {
  const body = await request.json();
  if (!body.token || !Array.isArray(body.alerts)) throw failure(400, "token and alerts required");
  const key = `device:${body.token}`;
  const previous = JSON.parse((await env.DEVICES.get(key)) || "{}");
  const fired = previous.fired || {};
  const ids = new Set(body.alerts.map((alert) => alert.id));
  for (const id of Object.keys(fired)) if (!ids.has(id)) delete fired[id];
  if (body.alerts.length === 0) {
    await env.DEVICES.delete(key);
    return { ok: true, alerts: 0 };
  }
  await env.DEVICES.put(key, JSON.stringify({
    token: body.token,
    environment: body.environment === "production" ? "production" : "sandbox",
    locale: body.locale || "en-US",
    alerts: body.alerts.slice(0, 200),
    fired,
  }));
  return { ok: true, alerts: body.alerts.length };
}

/// Every 15 minutes on weekdays: price each alerted stock once, push every crossed alert.
async function checkAlerts(env, ctx) {
  const devices = [];
  let cursor;
  do {
    const page = await env.DEVICES.list({ prefix: "device:", cursor });
    for (const entry of page.keys) {
      const device = JSON.parse((await env.DEVICES.get(entry.name)) || "null");
      if (device) devices.push(device);
    }
    cursor = page.list_complete ? undefined : page.cursor;
  } while (cursor);

  const symbols = [...new Set(devices.flatMap((device) => device.alerts.map((alert) => alert.symbol)))];
  const prices = {};
  for (const symbol of symbols) {
    let listing;
    try { listing = parse(symbol); } catch { continue; }
    const latest = await latestPrice(listing, env, ctx).catch(() => null);
    // Only prices from the last hour: a stale price must never fire an alert.
    if (latest && Date.now() / 1000 - latest.date < 60 * 60) {
      prices[symbol] = latest.price;
    } else if (!listing.isUS && env.EU_LIVE !== "1") {
      // Markets followed by their close: the latest close, once it's from the last day and a half.
      const history = bulk(env) ? await kvJSON(env, `hist:${listing.vendor}`) : await dailyHistory(listing, 1, env, ctx).catch(() => null);
      const last = history && history.bars && history.bars[history.bars.length - 1];
      if (last && Date.now() / 1000 - last.date < 36 * 60 * 60) prices[symbol] = last.close;
    }
  }

  const rest = 20 * 60 * 60 * 1000;
  for (const device of devices) {
    let changed = false;
    for (const alert of device.alerts) {
      const price = prices[alert.symbol];
      if (price === undefined) continue;
      const crossed = alert.below ? price <= alert.level : price >= alert.level;
      const last = device.fired[alert.id] || 0;
      if (!crossed || Date.now() - last < rest) continue;
      const formatted = new Intl.NumberFormat(device.locale.replace("_", "-"), { style: "currency", currency: alert.currency || "USD" }).format(price);
      const status = await sendPush(env, device, {
        aps: { alert: { title: alert.title, body: alert.body.replace("{price}", formatted) }, sound: "default", "thread-id": alert.symbol },
        symbol: alert.symbol,
        alertID: alert.id,
      });
      if (status === 410) {
        await env.DEVICES.delete(`device:${device.token}`);
        changed = false;
        break;
      }
      if (status === 200) {
        device.fired[alert.id] = Date.now();
        changed = true;
      }
    }
    if (changed) await env.DEVICES.put(`device:${device.token}`, JSON.stringify(device));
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
  const store = env.CACHE || env.DEVICES;
  return Number((await store.get(`usage:${new Date().toISOString().slice(0, 10)}`)) || 0);
}

/// Marketstack counts every symbol in a request. KV isn't a perfect counter, which is fine for a safety margin.
async function countRequests(env, count) {
  const store = env.CACHE || env.DEVICES;
  const key = `usage:${new Date().toISOString().slice(0, 10)}`;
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
