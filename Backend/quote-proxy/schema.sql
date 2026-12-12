-- Server alerts and the daily request count, in Cloudflare D1. Create and load it once:
--   npx wrangler d1 create owlfolio
--   (paste the database_id into wrangler.toml)
--   npx wrangler d1 execute owlfolio --remote --file=schema.sql

CREATE TABLE IF NOT EXISTS devices (
  token TEXT PRIMARY KEY,
  secret TEXT NOT NULL,
  environment TEXT NOT NULL,
  locale TEXT NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS alerts (
  token TEXT NOT NULL,
  id TEXT NOT NULL,
  symbol TEXT NOT NULL,
  below INTEGER NOT NULL,
  level REAL NOT NULL,
  currency TEXT NOT NULL,
  title TEXT NOT NULL,
  body TEXT NOT NULL,
  -- Smart alerts (RSI, daily move, trailing stop, …) as JSON; NULL for a plain price level.
  rule TEXT,
  -- Whether a smart alert's condition held on the last run, so it fires only when it turns true.
  met INTEGER NOT NULL DEFAULT 0,
  fired_at INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (token, id)
);

-- Each run looks alerts up by symbol and price.
CREATE INDEX IF NOT EXISTS alerts_by_symbol ON alerts (symbol, below, level);

CREATE TABLE IF NOT EXISTS usage (
  day TEXT PRIMARY KEY,
  count INTEGER NOT NULL
);
