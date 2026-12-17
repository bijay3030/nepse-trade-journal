# NEPSE Trade Journal

A trading journal and analysis workspace for Nepal Stock Exchange (NEPSE) traders.
Plan trades, record executions and results, keep a daily journal, track your
portfolio, and review analytics, market breadth and VCP (volatility contraction
pattern) setups.

- **Backend:** Ruby on Rails 8 (API mode), PostgreSQL, Devise + JWT, ActionCable
- **Frontend:** React 19 + TypeScript + Vite, Tailwind CSS, React Query, Zustand, Recharts (in `frontend/`)

See [PROJECT_DOCUMENTATION.md](./PROJECT_DOCUMENTATION.md) for the full feature list
and [PROGRESS.md](./PROGRESS.md) for the build log.

---

**New here?** [docs/user-guide.md](docs/user-guide.md) explains every feature (why, how, how to use it, how to test it) and how to paper trade with the app; [docs/stock-page-guide.md](docs/stock-page-guide.md) explains the single-stock page from first principles.

## Prerequisites

| Tool       | Version            | Notes                                                       |
| ---------- | ------------------ | ----------------------------------------------------------- |
| Ruby       | 3.4.12             | Pinned in `.ruby-version`. Use rbenv/asdf, **not** macOS system Ruby (2.6). `rbenv install 3.4.12` (update ruby-build first: `brew upgrade ruby-build`). |
| Bundler    | 2.x                | `gem install bundler`                                       |
| PostgreSQL | 14+                | Must be running locally (`pg_isready` should say "accepting connections"). |
| Node.js    | 20+                | With npm.                                                   |

With rbenv, make sure the shims are on your `PATH` so `ruby -v` prints 3.4.12 in the
project folder:

```bash
eval "$(rbenv init -)"
ruby -v   # => ruby 3.4.12
```

## Running locally

You need two terminals: one for the Rails API and one for the React frontend.

### 1. Backend (Rails API on port 3000)

```bash
bundle install
bin/rails db:prepare     # creates the databases, runs migrations and seeds
bin/dev                  # http://localhost:3000
```

`bin/dev` starts the Rails server together with the Solid Queue worker, which runs
background jobs and the scheduled price sync. Plain `bin/rails server` also works,
but jobs will queue up without running. Development uses three local databases:
`nepse_trade_journal_development`, plus `_queue` (jobs) and `_cable` (WebSocket
messages), all created by `db:prepare`.

`db:prepare` seeds a starter list of 20 NEPSE stocks (from
`db/seeds/nepse_stocks.json`) and the default trading strategies. Then pull today's
prices for them (see [Getting the latest stock prices](#getting-the-latest-stock-prices)):

```bash
bin/rails nepse:sync_market
```

Then load the reference data: every listed security with its real name, sector and
type, NEPSE and sector index history, dividends and fundamentals (about an hour,
mostly waiting on Merolagani). See [Stock data sources](#stock-data-sources).

```bash
bin/rails nepse:data:all
```

VCP and price-action analysis need months of daily history, which the market sync
does not provide. Load about a year of it once (this takes roughly 30–45 minutes
for all stocks, because the source answers slowly):

```bash
bin/rails "nepse:backfill_history[365]"             # all active stocks
bin/rails "nepse:backfill_history[365,NABIL NICA]"  # or just a few symbols
```

The backfill reads adjusted daily bars from Merolagani's chart endpoint, replaces
stored rows in that range, and recalculates moving averages afterwards.

Health check: `curl http://localhost:3000/up` should return a green page.

### 2. Frontend (Vite on port 5173)

```bash
cd frontend
npm install
npm run dev              # http://localhost:5173
```

Vite proxies `/api` and `/cable` to `http://localhost:3000`, so no extra config is
needed. Open **http://localhost:5173** and you land on `/dashboard`.

### Login in development

The deployed app requires a login. In development the API signs requests without a token
in as the first user (`trader@nepse.com`, created on first request), so you can use the
app straight away. To use the login page locally, e.g. with a separate paper-trading
account:

```bash
bin/rails 'users:create[paper@local.test]'          # asks for a password
VITE_REQUIRE_LOGIN=true npm --prefix frontend run dev
```

### Catching up after the app was off

The scheduled jobs only run while `bin/dev` is running. Missed data fills in by itself:

- **Catch-up** (`CatchUpJob`, `Maintenance::CatchUp`) runs a minute after the server starts
  and at 20 past every hour (UTC). It fills in the last 15 days: index history, prices,
  broker flows and snapshots, then the evening Telegram messages for today. While prices
  or snapshots are still missing (a source was down) it tries again after 10, 20 and 30
  minutes, at most 6 extra runs a day.
- **Missed 4 PM close:** when the server was off at 4 PM, catch-up runs the closing sync
  the same evening (closing prices, then the watchlist, position and paper-trading checks
  on the close). The next day it can't: the sources show a new session.
- **Sources down at 4 PM:** the closing sync retries after 5, 10, 20 and 30 minutes when
  every price source is unreachable (not on holidays), then fails, which Settings shows.

**Settings → System health** (`GET /api/v1/system_health`, `Maintenance::Health`) shows
whether the worker runs, how current prices and the analysis are, the last catch-up, job
failures in the last day, and whether Telegram works: the bot's check every minute
(`TelegramPollJob`) and your last message sent or failed (`users.telegram_last_sent_at`,
`telegram_last_error`). **Run catch-up now** and **Send test message** are there too. When
something is wrong, a banner at the top of every page says what and links there.

After more than 15 days away, fetch what was missed by hand (about 15–30 minutes), then
let `bin/dev` take over again:

```bash
bin/rails "nepse:data:indices[15]"
bin/rails "nepse:backfill_history[12]"     # last 12 days of prices, all stocks
bin/rails "nepse:data:floorsheet[6]"       # broker flows not stored yet
bin/rails nepse:data:dividends
bin/rails nepse:data:setups                # indicators, then today's snapshots
```

### Checking the app

| Page              | URL                    | What to check                                   |
| ----------------- | ---------------------- | ----------------------------------------------- |
| Dashboard         | `/dashboard`           | KPI cards and recent trades                     |
| Market overview   | `/market`              | NEPSE index trend, breadth, heatmap, sectors    |
| Daily digest      | `/digest`              | End-of-day summary; card on the dashboard       |
| Positions         | `/positions`           | Bought stocks vs stop and target, live P&L in R |
| VCP screener      | `/screener`            | Setup scores, breakout watch list               |
| Stock analysis    | `/screener/NABIL`      | Candles, moving averages, levels, VCP breakdown |
| Watchlist         | `/watchlist`           | Tracked setups, entry zones, alerts             |
| Stocks explorer   | `/stocks`              | All stocks with price, change %, fundamentals   |
| New trade         | `/trade/new`           | Plan → Execute → Result wizard                  |
| Trades            | `/trades`              | Filters, trade detail, CSV export               |
| Portfolio         | `/portfolio`           | Holdings, P&L, sector allocation                |
| Analytics         | `/analytics`           | Equity curve, strategy and mistake breakdowns   |
| Journal           | `/journal`             | Daily entries, calendar, weekly review PDF      |
| Settings          | `/settings`            | Preferences, export/import, backups             |

Quick API checks:

```bash
curl http://localhost:3000/api/v1/stocks | head -c 500
curl "http://localhost:3000/api/v1/stocks/current_prices?symbols=NABIL,NICA"
curl http://localhost:3000/api/v1/market/overview | head -c 500
curl http://localhost:3000/api/v1/market/heatmap | head -c 500
```

### Running the tests

```bash
bundle exec rspec          # backend specs
cd frontend && npm test    # frontend (Vitest)
cd frontend && npm run lint
cd frontend && npm run build
```

---

## Getting the latest stock prices

Prices are stored in the database (`stocks` for the latest snapshot,
`stock_daily_prices` for daily history) and the app reads from there.

**While `bin/dev` is running, prices update automatically.** Every 5 minutes during
market hours (Mon–Fri, 11:00–15:15 Nepal time) `SyncMarketPricesJob` takes the freshest
source (`Nepse::LiveFeed`): during the session ShareSansar's **Live Trading** page first
(last traded prices with its own "As of" time), then the daily price table; for the 4:00
PM closing run the price table first (it has the day's turnover and trades). A source is
used only when its prices are for today and, during the session, its "As of" time is
under 15 minutes old and the prices have changed in the last 15 minutes. If no source is
fresh, nothing is stored, the watchlist, position and scanner alerts wait, and the app
header says "Live prices are delayed" with the reason (`GET /api/v1/market/live_status`).
On a weekday holiday nothing is stored at all. If ShareSansar is down at 4:00 PM, the
closing run falls back to the per-symbol price API.

NEPSE's own website API (nepalstock.com) is not used: its access tokens are deliberately
obfuscated to keep automated clients out, so it isn't a source this app works around.
For NEPSE's own data, ask NEPSE for its data API, or use a licensed feed.

You can also sync by hand:

### Option 1: Rake tasks

```bash
# Latest market table for all listed stocks from Sharesansar
# (LTP, open/high/low/close, change %, volume, turnover, 52-week range)
bin/rails nepse:sync_market

# Company fundamentals from Merolagani (EPS, P/E, book value, P/B, market cap).
# Slower: one request per stock.
bin/rails nepse:sync_fundamentals

# Both of the above in one go
bin/rails nepse:sync_stock_basics

# Per-symbol last traded price from the free NEPSE API (LTP only)
bin/rails nepse:fetch_prices
```

### Option 2: API

```bash
# Sync the full market table now and push it to open browsers
curl -X POST http://localhost:3000/api/v1/data_imports/sync_market

# Refresh selected symbols from the live per-symbol API, then return them
curl "http://localhost:3000/api/v1/stocks/current_prices?symbols=NABIL,NICA&refresh=true"

# Run the daily price import for every active stock
curl -X POST http://localhost:3000/api/v1/data_imports/sync_daily_prices
```

### Option 3: In the app

- **`/stocks`** lists every stock with its price, change % and fundamentals, and shows
  when the prices were last updated. It flags them as "May be out of date" if they are
  older than a normal weekend. **Sync Latest Prices** pulls the market table right away.
- The **refresh button in the header** makes the API re-fetch the last traded price
  from the per-symbol API. It fetches the stocks on screen (for example, your portfolio
  holdings), or up to 200 stocks if none are being tracked. Expect it to be slow.
- During market hours (Mon–Fri, 11:00–15:00 Nepal time) the frontend subscribes to
  the `StockPricesChannel` WebSocket and polls `/stocks/current_prices` every 30
  seconds if the socket drops. Outside market hours it stops fetching.

### Importing prices from CSV

```bash
bin/rails "nepse:import_csv[path/to/prices.csv,prices]"
bin/rails "nepse:import_csv[path/to/financials.csv,financials]"
```

### Scheduled sync

The schedule lives in `config/recurring.yml` and runs whenever a Solid Queue worker
is running (`bin/dev`, or `bin/jobs` on its own). Market holidays are not modelled
yet, so on a holiday the job simply re-reads the previous session's prices.

---

## Stock data sources

All sources are free and need no account. For each field the first source that has
a value wins, and the source and time are stored in the record's `field_sources`.

| Data | 1st source | Fallback |
| ---- | ---------- | -------- |
| Listed securities: name, sector, type, listed/delisted | Chukul company list | — |
| Live and daily prices | Sharesansar market table | per-symbol price API |
| Daily price history (1 year) | Merolagani chart data | — |
| NEPSE and 12 sector index history | Chukul | Merolagani |
| EPS, P/E, P/B, book value, net profit, paid-up capital, ROE, ROA, distributable profit per share | Chukul stock details | Merolagani company page |
| Shares outstanding, 52-week range | Merolagani company page | Chukul |
| Cash dividend and bonus history, book-close and AGM dates | Chukul | Merolagani |
| Floorsheet (every trade with buyer and seller broker), broker names | Chukul | — |

Notes:
- `distributable_profit_per_share` is what Chukul labels "DPS". It can be negative
  and is **not** the dividend paid; dividends are in `stock_dividends`.
- Promoter shares and debentures publish no fundamentals and are skipped by the
  fundamentals sync. Mutual funds get shares outstanding only (their pages show NAV).
- NEPSE's official API needs a token and NepseAlpha blocks automated requests, so
  neither is used. Chukul's API is undocumented; requests are rate-limited.

| Command | What it does |
| ------- | ------------ |
| `bin/rails nepse:data:universe` | Add and correct listed securities |
| `bin/rails "nepse:data:indices[365]"` | Index history for the last N days |
| `bin/rails nepse:data:dividends` | Dividend and bonus history |
| `bin/rails "nepse:data:fundamentals[NABIL NICA]"` | Fundamentals (all securities if no symbols; ~5s each) |
| `bin/rails nepse:data:all` | Everything above, then a report |
| `bin/rails "nepse:data:floorsheet[120]"` | Floorsheet for recent sessions not stored yet (~3s each) |
| `bin/rails nepse:data:setups` | Rebuild entry-readiness snapshots (indicators first) |
| `bin/rails nepse:data:report` | How complete the data is, per field |
| `bin/rails nepse:data:archive_history` | 2020+ prices for the scanner's track record (once; ~35 MB) |

Schedule (with `bin/dev`): securities, dividends, index history, broker names and the
day's floorsheet daily at 4:30 PM Nepal time; entry readiness at 4:45 PM; fundamentals
on Saturday morning. The floorsheet is stored as daily totals per stock and broker
(~13k rows a day).

## Entry readiness (every stock)

After each close (4:45 PM Nepal time, or `bin/rails nepse:data:setups`) every equity
with enough history gets a snapshot:

- **Trend template:** seven moving-average and 52-week rules for a stage-2 uptrend
  (price above the 150- and 200-day averages, 150 above 200, 200 rising for a month,
  50 above 150 and 200, price above the 50-day, 30%+ above the 52-week low, within
  25% of the 52-week high) plus relative strength 70+.
- **RS rating (1-99):** weighted 3/6/9/12-month performance ranked against all stocks.
- **Best setup and zone:** four setup types are tried, and the one whose zone the
  price is in (or closest to) is kept, with whether the price is too early, in the
  entry zone, extended or failed:

  | Setup | Zone | Fails |
  | ----- | ---- | ----- |
  | VCP breakout | pivot to +3% | below the last contraction's low |
  | Pullback to support | nearest support to +2% (quality +20 for a bullish candle at support) | 3% below support |
  | Pullback to a rising average | rising 20-day average (or 50-day if price is under the 20-day) to +2%, in an uptrend above a rising 50-day | 4% below the average |
  | Flat-base breakout | base high (15-60 sessions, at most 15% deep, within 5% of the 52-week high) to +3% | base low, at most 8% below the pivot |

  Breakout setups (VCP, flat base) need volume to confirm and alert on a break
  above the pivot; pullback setups are judged by holding their zone.
- **Broker flow:** from the daily NEPSE floorsheet (every trade with its buying and
  selling broker). Over 20 sessions, the net shares bought by the 5 largest net buyers
  and sold by the 5 largest net sellers, as % of volume; the flow score is the
  difference. +10 or more is **accumulation**, -10 or less **distribution**, otherwise
  neutral. Stocks with under NPR 20M turnover in the window stay neutral (thin trading).
- **Entry readiness (0-100):** trend template 30 + setup quality 25 + market regime 15 +
  sector index vs NEPSE 15 + broker flow 15.

Support pullbacks only count as a setup for stocks with an **RS rating of 70 or more**.
In the backtest (Apr–Oct 2026) weaker stocks' pullbacks kept falling: all support
pullbacks in their zone averaged −0.98% over 10 sessions (38% up), those with RS ≥ 70
−0.30% (46% up). This cut the stock-days marked "in zone" from 12,503 to 4,929 without
changing the board. (A reweighted readiness score with an RS component was tried and
dropped: it let more pullbacks onto the board and the simulated trades fell from a 56.5%
to a 50.8% win rate.)

**Entry zone now** takes VCP breakouts, flat-base breakouts and pullbacks to a rising
average; support pullbacks stay in the screener and watchlist but don't qualify. Over
the same backtest that lifted the board's 10-session results from +0.75% (56% up) to
+1.44% (63% up), and the simulated trades from a 56.5% to a 63.6% win rate (profit
factor 1.19 to 1.53).

A stock is listed under **Entry zone now** when the price is inside the zone, at least
5 of 7 trend rules pass and readiness is 60+, **and it passes the tradability guards**
(`Setups::Guards`, measured point in time in the nightly snapshot):

| Guard | Rule | Why |
| ----- | ---- | --- |
| Thin volume | Average daily turnover over the last 20 NEPSE sessions under NPR 2M (`NEPSE_MIN_TURNOVER`); sessions the stock didn't trade count as 0 | A small order moves the price; fills are poor |
| At upper circuit | Closed +14.5% or more (NEPSE's per-stock daily limit is ±15% since 2026-04-20; ±10%, flagged at 9.5%, for earlier sessions) | Few sellers, the next open often gaps; wait for another session |
| At lower circuit | Closed -14.5% or less | Few buyers; stops and exits may not fill |

| Late-stage base | The 3rd or later base since the stock's low (`Setups::BaseCount`) | Each later base did worse: stocks in their zone were −1.6% (base 1), −3.1% (base 2) and −4.2% (base 3+) 20 sessions later |
| Extended | 4+ ADR above the 50-day average (ADR = the stock's average daily high–low range over 20 sessions) | Stretched stocks usually pulled back first: in the backtest, stocks in their zone that far up fell about 4.6% over 10 sessions |

Two more measures are shown but don't hold anything back, because the backtest didn't
support it: **Big move N ADR** (the day already moved more than an average day; worse
for stocks in their zone, but board picks did fine) and **Breakout day N** / **Stale
breakout** from day 5 (fresh breakouts did worst in this falling market, so staleness
isn't penalised). The watchlist checklist has a live "Not stretched" rule for both
extension and today's move.

A stock that fails a guard keeps its readiness and zone, shows a badge in the screener
and on its readiness card, and is listed under **Held back by guards** below the board.
The watchlist entry checklist has matching rules: average turnover (from the nightly
snapshot) and "not at the ±15% daily limit" (from today's live change, so it also warns
during the session). The backtest doesn't trade held-back signals. Where to see it:

- `/screener`, **Entry zone now** tab (default), plus a readiness column on **All setups**
- `/screener/SYMBOL`: a **Broker flow** card (state, flow score, 5- and 20-session
  figures, daily net shares of the top buyers and sellers, top brokers with names and
  average prices), the **Entry readiness** card and a candlestick chart with volume,
  50/200-day averages, the entry-zone band, invalidation / target / pivot lines and
  contraction markers (your watchlist levels when you track the stock)
- **RS line vs NEPSE** (lower pane of that chart): the close divided by the NEPSE
  index, 100 at the first point; rising means the stock is beating the market. Dots
  mark RS new highs (above the prior 252 sessions, or all history when shorter);
  green dots are new RS highs made while price was still below its own high (RS
  leading price). A caption above the chart gives the RS change over 20 and 60
  sessions and the last RS new high.
- **Readiness history**: a 60-session sparkline on the Entry readiness card (dashed
  line at 60, dots on sessions that met the entry-zone criteria) and a small one under
  each gauge on **Entry zone now**, scaled to that stock's range so the trend shows

These are rule checks on stored data, not recommendations; the app never labels
anything buy or sell.

## Indicator Scanner

`/scanner` lists stocks matching every ticked trend signal, on completed sessions
(`Scans::Crossovers`, settings chosen from the 2020–2026 study below): EMA 9 above 21,
EMA 9 > 21 > 50, HMA 55 turned up, close above ALMA 21, Aroon 25 Up above Down, Aroon Up ≥
70. Crosses must have begun within the chosen window (latest / 3 / 5 / 10 sessions); the two
states (the stack, Aroon ≥ 70) match while they hold. Thin stocks are hidden by default, and
so are stocks whose newest ticked signal began on less than 1.5× its 50-session average
volume (**Volume ≥ 1.5× on the signal day**, on by default; in the study it added 3–7
points to every signal's win rate). The EMA 21/50 cross was dropped: it was late and no
better than a random entry. Each row shows
every signal with its age, Aroon values, readiness and whether the stock is on the board;
columns sort by clicking their headers. **Chart** opens a panel with the stock's candles,
indicator lines and Aroon pane, ▲/▼ where each ticked signal began and ended, and what
happened after each (`GET /scans/crossovers/:symbol`).

**Levels:** each row shows **Entry · Stop · Target** and where the price is against them
(in entry zone / wait N% below / extended N% above / below stop; live during the session).
They come from the stock's setup in the nightly snapshot (the board's rules) when it has
one, else from a crossover rule (`Scans::Levels`): entry = signal close to +1 ADR, stop just
under EMA 21 (max 8%), target 2× the risk. The track record trades that rule after every
signal (next open inside the zone, stop / target / 20 sessions, 0.8% costs): from 2020 to
Nov 2026 it lost money after costs for every signal (profit factor 0.68–0.98).

**Telegram:** **Alert me on Telegram** saves the ticked signals and the volume filter as
your filter (`users.scanner_alert_signals`, `users.scanner_alert_volume`, `PUT /scans/alert`). After each close (queued by the nightly
backtest, once the scan is fresh) `Scans::Alerts` sends one message listing the liquid
stocks that **newly** match it: every chosen signal holds and the last of them switched on
that session, so stocks that keep matching aren't repeated. Each line has the price, each
signal's age, readiness and whether the stock is also on Entry zone now; the message ends
with the chosen signals' track record on NEPSE. At most once per stock per session; needs
Telegram linked in Settings.

**Live entry messages:** during market hours, after each price update (about every 5
minutes), `Scans::EntryAlerts` checks the same saved filter against live prices. A stock
gets a 🎯 "Entry-ready on your scanner filter" message when every saved signal holds (crosses
began within the last 10 sessions; with the volume option the newest began on 1.5× volume),
the live price is inside its entry zone (above the stop), readiness is 60 or more, and it has
no thin-volume, circuit or extended warning. The message has the live price, zone, stop,
target, R:R, readiness, the levels' source and each signal's age and volume. At most once per
stock per session; switch it off in Settings → Telegram ("Scanner match at a good entry",
`users.telegram_scanner_entry_alerts`).

**Morning brief:** at 8:00 AM Nepal time on trading days (`TelegramMorningWatchJob`,
`config/recurring.yml`, skipping days `Nepse::MarketHours` says NEPSE doesn't trade),
`Scans::MorningBrief` sends each linked user one ☀️ message from the latest session: the
stocks on **Entry zone now** (new ones first, then by readiness, with zone, stop, target and
R:R), **Needs a human look** (a board, close-to-zone, watchlist or position stock with bad or
mixed news in the last 5 days or a bonus / dividend / rights book close in the next 7 days;
a watchlist stock or position within 2% of its stop; a watchlist stock above its zone),
stocks **close to their zone** (readiness 60+, within 3% below), and the saved scanner
filter's stocks in or near their zone (`Scans::MorningWatch`). Once a day
(`users.telegram_morning_watch_sent_on`); switch: Settings → Telegram → "Morning brief (8 AM)"
(`users.telegram_morning_watch`).

**Market summary:** after the nightly snapshot (about 5 PM on trading days),
`TelegramMarketSummaryJob` sends a 📊 message built by `MarketIndex::DailySummary` from
stored data: NEPSE's close and change, turnover against the previous session, advancers /
decliners, % of stocks above their 50- and 200-day averages, NEPSE's phase, Market
Direction and distribution days, the Entry zone board's size (and how many joined), the
top 5 gainers and losers among liquid stocks, the most traded stocks and every sector's
average move. Only for the current session (a catch-up of an old one sends nothing), once
per session (`users.telegram_market_summary_sent_on`); switch: Settings → Telegram →
"Market summary after the close" (`users.telegram_market_summary`).

The page also shows each signal's track record on NEPSE since 2020
(`Scans::CrossoverBacktest`): the 5/10/20-session return after every time a signal began,
against all stock-days, with the same for signals on 1.5× volume and a by-year table. The
2020–2025 prices live in `stock_price_archives` (`Scans::History`), which only this
backtest reads, so the board, base counts, indicators and market direction still use the
regular price history. Since 2020, HMA 55 on 1.5× volume did best (+4.2% over 20 sessions,
54% went up, against +2.1% and 48% for all stock-days); in 2026 every signal did worse than
the baseline. Fill the archive once (~5 minutes per 100 stocks; it skips days already in
the regular history):

```bash
bin/rails nepse:data:archive_history            # or "nepse:data:archive_history[NABIL NICA]"
```

**Market phase:** a banner at the top says whether NEPSE is in an uptrend, sideways or a
downtrend (`Scans::MarketPhase`: its 20-session average against the 50-session one, 1%
band, the same rule as Market Overview) and for how long, with how the ticked signals did
in that phase since 2020. The backtest tags each signal with the phase on its signal day;
NEPSE's 2020–2025 closes are in `market_index_archives` (filled by the same
`archive_history` task). Since 2020, in uptrends every signal except ALMA did better than
the average stock-day (HMA 55 +7.3% against +2.5%); in downtrends every signal did worse.

The scan and its backtest are cached per session and warmed after the nightly backtest. Indicator explanations:
[docs/indicators-guide.md](docs/indicators-guide.md).

How these indicators did at every 15% trend change from 2020 to 2026 (by year, market
phase and volume): [docs/research/indicator-turning-points-2020-2026.md](docs/research/indicator-turning-points-2020-2026.md).

## Strategy Lab

`/lab` tests two strategies adapted from [opentrader](https://github.com/Open-Trader/opentrader)
(a crypto bot) for NEPSE's daily, buy-only market (`Lab::Strategies`):

- **RSI mean reversion:** above the 200-day average, RSI(14) was under 30 in the last 3
  sessions and turned up on a higher close. Stop under the 5-session low (max 8%), target
  2x the risk, or the close once RSI reaches 65, or 20 sessions.
- **Range (grid) bounce:** the last 60 sessions in an 8–30% range with a flat 50-day
  average; today closes in the bottom 20% of the range, up on the day. Stop 3% under the
  range low (max 8%), target near the top of the range, or 30 sessions.

`Lab::Backtest` runs both on every stock since 2020 (archive plus regular prices; next-open
fills, 0.8% costs, no overlapping trades). A stock is a **candidate** when a strategy
triggers on the latest session and its record on that stock has 10+ trades, a profit
factor above 1.3 and a positive average since 2025 (out of sample); thin stocks are left
out. The page also shows a market-wide leaderboard (by year and NEPSE phase) and the
stocks that qualify but haven't triggered. **Paper trades** (`lab_paper_trades`,
`Lab::PaperTrades`): each candidate is recorded on its signal day and re-simulated nightly
with the same rules (pending → open → closed, or skipped); `LabJob` runs after the nightly
backtest and caches the report (`Lab::Cache`). Nothing is bought or sold.

As of Nov 2026 both strategies **lost money across the market** (profit factor 0.76 and
0.86), doing better only when NEPSE was sideways; 9 stocks qualified for the range bounce
and none for RSI. With ~300 stocks tested, some good per-stock records are luck.

## Paper Trading

`/paper-trading` (sidebar **Paper Trading**) is a fully automated, simulated account
(`PaperTrading::Engine`); no real order is ever placed.

- **Buys, 10 shares, one trade per stock at a time:** when a watchlist stock **enters its
  zone** or **breaks out on volume** (the WatchlistAlert), at the live price at that moment;
  and when a stock is **new on Entry zone now** after the nightly analysis
  (`PaperTradingBoardJob`), at the next session's first live price. 0.5% slippage. Levels are
  the watchlist item's stop and target, or the board setup's.
- **Sells, all 10, once the shares settle (T+2):** at the stop or the target during the
  session (live price less 0.5%), or at the close by `Positions::Monitor`'s close rules (a
  50-day break on volume, a climax run, the time stop). A stop hit before settlement is
  logged as a hold and sold once the shares settle if still under the stop.
- **Costs:** NEPSE commission, SEBON fee and DP charge (`Nepse::Costs`), and capital gains
  tax on a gain (10%, 7.5% after a year).
- **Log:** every signal, buy, skip (already holding), hold and sell with its reason
  (`paper_trade_events`); buys, holds and sells are also sent on Telegram.

Runs on fresh live prices only (`LivePriceSync.publish`), on the closing sync and after the
nightly analysis. On / off on the page (`users.paper_trading`, `PATCH /api/v1/paper_trading`).

## Market Events

`/events` (sidebar **Market Events**) tracks company announcements and corporate actions
(`GET /api/v1/market_events`: filter by announcement dates `from` / `to`, stock `q`, rating,
type and my stocks; 25 a page with `page`).
`MarketEventsJob` runs every hour (`Events::Sync`): ShareSansar's announcement list (newest
pages until nothing is new; the company is matched from the title by
`Events::CompanyMatcher`) and Chukul's bonus / cash dividend and rights lists (with
book-close dates). `Events::Classifier` rates each one for the share price by fixed rules
with a plain reason: bonus or cash dividend proposed = good; net loss or profit down on the
same quarter last year = bad; promoter shares for sale or lock-in ending = bad; a cancelled
promoter sale = good; trading halt or regulatory action = bad; rights issue = mixed;
mergers = mixed; AGMs, issues and other notices = neutral. Quarterly reports are cumulative,
so a result is only compared with the same quarter of an earlier year once one is stored.

`Events::Alerts` (Telegram, switch "Market events" in Settings) sends one message per run:
every new event for the user's stocks (watchlist, open positions, saved scanner filter's
radar, Strategy Lab list), important ones for any company (bonus, rights, halts, mergers,
promoter lock-ins), and a one-time reminder of bonus, cash and rights book closes in the
next 5 days. `market_event_deliveries` keeps each one to once per user.

`Events::BookCloseStudy` measures how prices moved over the 20 sessions before and after
every bonus, cash and rights book close since 2020 (729 cases, bonus-adjusted prices,
against NEPSE). As of Nov 2026: big bonuses (20%+) ran up +7.0% before the book close and
lagged NEPSE by 2.7% after; cash-only dividends lagged NEPSE by 2.9% after; rights issues
rose +6.6% after (+4.9% against NEPSE), which is why rights are rated mixed, not bad.

`CorporateActions::HistoryRefresh` now also re-fetches adjusted prices after a **rights**
book close (it already did for bonuses) and refreshes the 2020–2025 archive, so charts,
indicators and backtests don't see the adjustment as a crash.

## Stock Backtest

`/stock-backtest/:symbol` (sidebar **Stock Backtest**, or **Backtest strategies** on a
stock's page) runs every entry signal in the app on one stock's full history
(`Lab::StockReport`, `GET /api/v1/lab/stocks/:symbol`, cached per symbol until the next
session): the Indicator Scanner's six signals (each also on 1.5x volume), MACD (12, 26, 9),
a lower Bollinger band (20, 2) bounce, a 20-session breakout (also on volume), a golden
cross and the Strategy Lab's two strategies. Each signal buys at the next open (skipped
on a gap of more than 3%), with a stop under the 10-session low (max 8%), a 2x target and
a 20-session limit, 0.8% costs and no overlapping trades. The page ranks the strategies by
profit factor and shows, for the one picked, a **trade log**: the signal session, the buy
(date and price), the sell (date, price and why), how long it was held in sessions and
calendar days, and the result, with ▲ buys and ▼ sells on the price chart. It also lists
the ten best trades, results by year against buy and hold, and the stock's signals and
levels today.

**Crossover trades** (`Lab::StockReport::CROSSOVERS`): EMA 9/21, EMA 21/50, EMA 50/200,
price vs HMA 55, price vs ALMA 21 and ALMA 21 vs HMA 55, each traded the classic way: buy at
the open after the faster line crosses above the slower one, sell at the open after it
closes back below (or at an 8% safety stop), 0.8% costs. Their own ranking and trade log
show every buy and sell with how long it was held; a cross on the latest session shows as
the next buy at the next open.

## Deployment

Free hosting on Render (API and frontend) with the database on Supabase: see
[docs/deploy-render.md](docs/deploy-render.md). In production, a `DATABASE_URL` switches
the app to one database (the job queue shares it; cache and Action Cable stay in memory).

## EPS growth

`Fundamentals::EpsGrowth` gives the year-on-year EPS growth of each stock's latest
quarterly report, shown as **EPS +N% YoY** on the board, the screener and the stock page
(green at 25%+, the CAN SLIM bar; red when falling). Information only.

- When the same quarter of the previous fiscal year is stored, the app compares the two
  EPS figures itself ("reported"). Otherwise it shows Chukul's growth rate (the figure
  behind its PEG ratio).
- The weekly fundamentals sync (Saturday) keeps one row per fiscal year and quarter, so
  history builds up from now on. Past quarters couldn't be backfilled: ShareSansar
  serves only the latest quarter and Merolagani only links to PDF reports.
- It isn't in the backtest: without stored history the figure isn't point in time, and
  using today's growth on past signals would be look-ahead.
- `Nepse::Reference::CoverageReport` reports how many equities have a growth figure and
  how many come from the app's own history.

## Closing and reviewing positions

- **Record a sell** on an open position (price, quantity, date). Partial sells reduce it;
  selling every share closes it and archives its watchlist item. Selling shares that
  haven't settled (T+2) is recorded with a note, since the record mirrors TMS.
- **P&L after tax** (`Positions::Ledger`): sells are matched to buys first-in,
  first-out. Costs include commission, SEBON and the DP charge; capital gains tax is 10%
  on lots held up to 365 days and 7.5% beyond (individuals), on each sell's net gain.
  The open shares' cost basis is their own lots.
- **Closed** tab: net P&L after fees and tax, R on the average sell price, days held,
  MAE/MFE (the worst and best daily low/high while held, in % and R), and a stats strip:
  win rate, net P&L, expectancy per trade, average R, and how often the plan was followed.
- **Review:** "Did you follow the plan?" (yes / partly / no), mistake tags (chased the
  entry, moved the stop down, sold too early, held past the stop, oversized, ignored
  the market) and a lesson. It can be done later.

## Portfolio heat and concentration

The **Positions** page shows, from `Positions::Portfolio` (`GET /positions/portfolio`):

- **Portfolio heat:** what's lost if every stop is hit, after costs, as % of capital,
  against **Max open risk** (Settings, default 6%). Green, amber from 80% of the limit,
  red above it. Each position's share of the heat, and cash vs invested.
- **Sector exposure:** market value per sector as % of capital, flagged over **Max per
  sector** (Settings, default 30%).
- **Position alerts** and each position's latest alert on its card. The menu badge on
  Positions counts unread position alerts; the one on Watchlist counts watchlist alerts.

Warnings, never blocks: when a suggested buy would take heat to 80%+ of the limit, the
watchlist size line and the buy dialog say so ("This buy takes open risk to 7.2% of
capital (limit 6%)") with the largest size that fits and a "Use N" button. The Entry
zone board shows the same note while you're near or over the limit.

## Sell-rule alerts for positions

`Positions::Monitor` checks open positions and records a `PositionAlert` once per rule
and level (a new stop level can alert again). They appear under **Position alerts** on
the Positions page (counted in its menu badge) and on Telegram, for users with watchlist
alerts on. Rule checks, not advice: nothing is sold or changed automatically.

| Alert | When | Checked |
| ----- | ---- | ------- |
| Stop hit | price at or below your stop (with the loss after costs, and the T+2 date if the shares haven't settled) | live |
| Target reached | price at or above your target | live |
| Up 1R | up one R while the stop is below break-even; the panel offers **Move stop to break-even** | live |
| +20% zone | 20%+ above your average price | live |
| 50-day break | closes below the 50-day average, from above it, on above-average volume | close |
| Climax run | a 3+ ADR up day on the heaviest volume in 50 sessions, 25%+ above the 50-day | close |
| Time stop | 15+ sessions held and still under +0.5R | close |

Live rules run after every price sync; close rules after the end-of-day sync.

## Heads-up alerts and secondary setups

Two early alerts for tracked stocks (in-app and Telegram, marked 🟡; they're
deduplicated separately so they never block the zone alert that day):

- **Approaching zone:** the price is within 3% below the pivot or entry zone. It fires
  once per approach and can fire again after the price has been 5% away.
- **Pullback to the 21-day:** the price is within 1.5% of a rising 21-day EMA (of the
  closes before today), after being 3%+ above it in the last 10 sessions, on projected
  volume under the 50-day average. At most once a day per stock.

Two more setup types, detected nightly and offered when adding to the watchlist:

- **3-weeks-tight:** three weekly closes (Sunday–Thursday weeks) within 1.5% of each
  other above a rising 50-day. Zone: the pattern high to 3% above; fails at its low.
- **Undercut and rally:** a dip under the lowest low of the 25 sessions before the last
  5, then a close back above it. Zone: the reclaimed low to 3% above; fails just under
  the dip's low (each capped at 8% below the zone).

They aren't on **Entry zone now** yet. In the Apr–Oct 2026 data undercut-and-rally did
well in its zone (+1.68% over 10 sessions, 64% up, n=770) but only 3 cases also met
the board's trend and readiness rules; 3-weeks-tight appeared once. When several setups
share a zone state, the board's setups win the snapshot, so a newer setup never pushes
a board pick off.

## Base count and volume signatures

`Setups::Signals`, stored on each nightly snapshot and shown as badges:

- **Base N:** bases counted from the stock's lowest close. A base is a fall of 10%+
  from a high lasting 15+ sessions, ended by a close above that high. A base that
  undercuts the previous base's low restarts the count. Price history is about a year,
  so when the low sits at the start of it the badge reads "Base N+". The 3rd base or
  later is a guard (see the table above).
- **Pocket pivot:** an up day on more volume than any down day in the 10 before,
  closing 0–5% above the 10-day average or within 3% of the 50-day.
- **U/D vol:** volume on up days ÷ down days over 50 sessions (shown at 1.2+ or under 0.8).
- **Volume dry-up:** 2+ of the last 10 sessions under half the 50-day average volume.

In the backtest the three volume signatures didn't separate later returns (pocket
pivots were slightly worse), so they're information only.

## Market direction

`Setups::MarketDirection` reads the NEPSE index the way IBD reads US indexes:

- **Distribution day:** the index closes down 0.5%+ on higher turnover than the day
  before. It counts for 25 sessions, or until the index closes 5% above that day.
- **Uptrend → under pressure** at 4 distribution days; **correction** at 6, or after a
  10% fall from the high since the last follow-through.
- **Follow-through day:** in a correction, a rally attempt starts on the first up close
  after the low; from day 4 a 1.5%+ gain on higher turnover ends the correction.
  Closing below the attempt's low restarts it.

The thresholds are scaled to NEPSE (median daily move 0.47%): IBD's 0.2% / 1.2%
labelled the market "under pressure" on 108 of 232 sessions.

It's shown on Market Overview and above the Entry zone board. Outside an uptrend,
position sizes also show a **cautious size** (50% of your usual risk under pressure,
25% in a correction) with a "Use N" button in the buy dialog; nothing is reduced
automatically. In the Apr–Oct 2026 backtest the state didn't predict later returns:
stocks did best during the June correction, which bottomed and rallied. So it doesn't
change readiness or the board, and the backtest page tracks it ("By market direction").

## Intraday volume pace

Breakouts are judged on the day's **projected** volume, not the volume so far: at 11:30
only about a fifth of a day's shares have usually traded, so comparing that with a full
day's average called almost every early breakout "light".

- Every 5-minute price sync records each stock's running volume (`stock_intraday_volumes`,
  kept 45 days).
- `Nepse::VolumeProfile` learns how much of a day's volume has normally traded by each
  15-minute slot (median across stocks over the last 20 sessions, ignoring stale
  volumes). Until 5 sessions are recorded it uses an estimated front-loaded curve.
- Projected volume = volume so far ÷ that share. Breakout alerts use projected ÷ 50-day
  average ≥ 1.5x; in the first 15 minutes they say it's too early to judge. A stock at
  the upper circuit gets a note that volume understates demand.
- The stock page shows "Volume today: … so far · projected … by the close = …× the
  50-day average" during the session.

## Corporate actions (book closes and bonus shares)

A bonus issue lowers the share price mechanically on the book close (a 10% bonus
divides it by 1.10). Without handling it, levels and charts would read that as a
breakdown. Using the stored dividend data (Chukul, with book-close and AGM dates):

- **Upcoming book closes** (next 45 days) show on the stock page's **Corporate
  actions** card with the dividend history, and as a badge on watchlist cards, the
  Entry zone board and the screener (bonus book closes are highlighted).
- **Entry checklist:** "No bonus book close in the next 10 days" fails when one is
  due; cash-only book closes pass with a note.
- **Watchlist:** a "Book close soon" alert 5 days ahead; after a bonus book close the
  item's zone, invalidation, stop, target and pivot are divided by (1 + bonus%) and a
  "Levels adjusted" alert is sent (once per book close; bonuses before the item was
  added are ignored).
- **Price history:** 1-10 days after a bonus book close the stock's bonus-adjusted
  history is re-fetched from Merolagani and its indicators recalculated, so charts,
  moving averages and patterns don't see a fake drop.

These run in the daily 4:30 PM job. Right-share issues aren't covered yet (no free source found).

## Backtest

`/backtest` shows how the app's signals would have played out, using snapshots
rebuilt for past sessions from only the data available on each day (no look-ahead;
an as-of rebuild of the latest session matches the nightly build exactly).

- **Simulated trades** for every "Entry zone now" signal, one open trade per stock:
  enter at the next session's open; exit at the invalidation stop, the target (a gap
  through either exits at that day's open; both on one day counts as the stop), or at
  the close after 20 sessions. Net of 0.8% round-trip costs. Win rate, average
  return, average R, profit factor, holding time and exit reasons.
- **Forward returns** after 5, 10 and 20 sessions, with the excess over NEPSE, by
  readiness band, entry-zone flag, broker flow, zone state and trend-template rules,
  with sample sizes (groups under 30 samples are marked).

```bash
bin/rails "nepse:data:setup_history[120]"   # past snapshots, ~12s a session (once)
bin/rails nepse:data:backtest               # run and save; also runs nightly at 4:45 PM
```

Only NEPSE index sessions count; stray price rows on other dates are ignored. Caveats
(short, mostly weak-market period; overlapping daily samples; today's listings only;
idealised fills) are listed on the page.

## Watchlist and entry zones

Track a stock toward an entry using a VCP or price-action setup.

1. **Add a stock.** On `/screener`, use **Track** on any row, or on a stock's page
   (`/screener/NABIL`) use **Add to watchlist**. Pick a setup:
   - **VCP breakout:** zone from the pivot to 3% above it; the setup fails below the
     low of the last contraction.
   - **Pullback to support:** zone from the nearest support to 2% above it; the setup
     fails 3% below support.

   The target is the nearest resistance at least 1R above the zone, or 2R when there
   is none. Every level can be edited before adding. The dialog warns when the
   pattern does not qualify as a VCP. A qualified VCP has 2-4 contractions, the first
   8-35% deep, each at most 80% as deep as the one before, the last at most 10%, a
   base of at least 15 trading days, lower average daily volume in the last
   contraction than the first, and a score of 60+. Swings are measured with a
   threshold of twice the stock's median daily range (3-8%).
2. **Watch it.** `/watchlist` shows each setup's price against its zone on a price
   ladder, the levels, risk:reward, and a snapshot of the analysis from the day it was
   added. The stock's chart on `/screener/SYMBOL` shows the zone, invalidation and
   target lines.
3. **Get alerts.** After every price sync (every 5 minutes in market hours) each setup
   is checked, and an alert is raised when it moves into a new state:
   - **Breakout confirmed / Breakout, low volume:** a VCP crossed into its zone from
     below, on at least / under 1.5x its 50-day average volume.
   - **Entered zone:** a pullback setup reached its zone.
   - **Extended:** price ran above the zone.
   - **Invalidated:** price hit the invalidation level. The setup stays invalidated
     until you choose **Reset setup**.

   Alerts appear on `/watchlist` and as a count next to **Watchlist** in the sidebar.
4. **Check the entry.** Each card has an **Entry checklist**: qualified VCP (or an
   uptrend for pullbacks), closed above the pivot / inside the zone, volume at least
   1.5x average at the close, market regime not weak, sector index beating NEPSE over
   20 sessions, risk:reward at least 2R, and price not above the zone. Each rule shows
   met, not met, waiting or not applicable. These are rule checks, not advice.
5. **End-of-day verdict.** After the 4 PM close sync each setup is judged on the close
   and full-day volume: **Close confirmed**, **Close, low volume**, **Failed at close**
   (reached the zone but closed below it) or **Held zone at close** (pullbacks).
6. **Plan the trade.** **Create plan** opens `/trade/new?watchlist=ID` with the entry,
   stop, target and a thesis filled in, plus position sizing from your account size
   and risk per trade. Saving creates a trade plan and marks the setup **Planned**.

## Positions

After you buy on TMS, record it in the app so it can track the trade:

- **Watchlist card → Mark as bought:** price (defaults to the latest), quantity and date.
  The stop and target come from the setup; the stop is capped at **8% below your entry**
  when the setup's invalidation is further away. The dialog previews risk per share,
  reward:risk and what the buy loses if the stop is hit. The card then shows
  **Holding**, and entry alerts and end-of-day verdicts stop for it.
- **`/positions`:** each open position with quantity, average price (weighted across
  buys), live P&L in rupees, % and **R** (the move in units of the risk at entry), stop
  and target with the distance to each, risk at the stop, days held and the **T+2
  sellable date**. Edit the stop/target/notes, **Add a buy** (adds to the same
  position), or remove a mistaken fill (removing the last one returns the stock to your
  watchlist).

### Position size and costs

Set **Settings → Capital & Risk** once: trading capital, risk per trade (default 1%) and
max open risk (default 6%). Then:

- each watchlist card shows a **Size** line: the shares to buy (rounded down to 10-share
  lots) so that hitting the stop loses at most capital × risk %, the cost with fees, the
  loss at the stop, break-even and the net result at the target;
- **Mark as bought** suggests that quantity (**Use N**) and shows the fees, total cost,
  break-even and loss at stop for the quantity you type;
- positions show the cost including fees, **Net if sold now** and break-even.

Costs (`Nepse::Costs`): broker commission by SEBON's slabs (0.36% up to Rs 50,000, 0.33%
to 5 lakh, 0.306% to 20 lakh, 0.27% to 1 crore, 0.243% above), SEBON fee 0.015% on buys and
sells, DP charge Rs 25 on sells. Capital gains tax is counted when a position is closed.
Sell-rule alerts (stop, target, time stop and more, also on Telegram) come next. Manual
test steps are in `docs/qa/manual-test-plan.md` sections H13–H14.

## Daily digest

After the nightly snapshots (4:45 PM Nepal time, Mon-Fri), `BuildDailyDigestsJob` builds
one digest per user for that session (`Digests::Builder`), with three sections each user
can switch on or off in **Settings → Daily Digest** (saved to the account):

- **Market summary:** NEPSE close and change, regime, breadth, best and weakest sectors
- **Entry zone changes:** stocks that joined or left **Entry zone now** since the previous
  session, and charts held back by the liquidity/circuit guards
- **Watchlist status:** today's end-of-day verdicts, alerts raised during the session and
  book closes due within 10 days

Read it at `/digest` (pick an earlier session from the dropdown; opening one marks it
read) or in the card at the top of the dashboard. Build it by hand with
`bin/rails nepse:data:digest`. It is in-app only; nothing is emailed.

## Telegram messages

Each user can link their own Telegram chat (**Settings → Telegram**) and get:

- **Watchlist stock enters its zone:** during market hours, within about 5 minutes of a
  tracked stock moving into its entry zone (for breakout setups, breaking out into it),
  with price, zone, stop, target, R:R, setup, readiness, trend rules, RS and warnings
  (thin volume, circuit, bonus book close within 10 days)
- **New on Entry zone now:** after the close, one message listing the stocks that newly
  met every entry-zone rule (top 10 by readiness) with the same levels and context

At most one message per stock per day for each kind. Both can be switched off in Settings.

Setup (once):

1. In Telegram, message **@BotFather**, send `/newbot`, and copy the bot token.
2. Start the Rails server with the token, e.g. add `export TELEGRAM_BOT_TOKEN=...` to your
   shell profile (or `bin/rails credentials:edit` → `telegram: { bot_token: ... }`), then
   restart `bin/dev`. Keep the token secret; don't commit it.
3. In the app: **Settings → Telegram → Connect Telegram**. It shows your bot's @name and
   an 8-character code. In Telegram (phone or computer), open the bot and **send it the
   code as a message**. The page shows "Connected" within a few seconds. **Send test
   message** checks it. (The "open it from here" link can carry the code with Start, but
   Telegram often drops it, e.g. for forwarded links, so sending the code is the reliable way.)

The app reads the bot's messages every minute (no public URL or webhook needed); send
`/stop` to the bot to disconnect. Without a token, Telegram stays off.

## Configuration

All environment variables are optional in development.

| Variable                       | Purpose                                                    |
| ------------------------------ | ---------------------------------------------------------- |
| `JWT_SECRET`                   | Secret for signing API tokens. **Set this in production.** |
| `NEPSE_FREE_API_TEMPLATE`      | Per-symbol price API URL, with `%{symbol}` placeholder.    |
| `NEPSE_FREE_API_KEY`           | API key for that price API, if it needs one.               |
| `NEPSE_FREE_API_KEY_HEADER`    | Header name for the key (default `X-API-Key`).             |
| `YONEPSE_BASE_URL`             | Base URL for the Yonepse market data provider.             |
| `NEPSE_HISTORICAL_BASE_URL`    | Base URL for historical price data.                        |
| `DEFAULT_MARKET_DATA_PROVIDER` | Market data provider for ingestion jobs.                   |
| `VITE_API_BASE_URL`            | Frontend API base URL (default `/api/v1` via Vite proxy).  |
| `VITE_CABLE_URL`               | Frontend WebSocket URL (default derived from the API URL). |
| `NEPSE_TRADING_DAYS`           | Trading weekdays, 0 = Sunday (default `1,2,3,4,5`, Mon–Fri). |
| `VITE_NEPSE_TRADING_DAYS`      | Same setting for the frontend's market-open badge.         |
| `NEPSE_MIN_TURNOVER`           | Liquidity guard: min average daily turnover in NPR (default `2000000`). |
| `TELEGRAM_BOT_TOKEN`           | Telegram bot token from @BotFather; enables Telegram messages. |

## Project layout

```
app/
  controllers/api/v1/   REST API (stocks, trades, journal, analytics, market, screener, data)
  channels/             ActionCable StockPricesChannel
  services/nepse/       Stock list, price and fundamentals sync (Sharesansar, Merolagani, APIs)
  services/indicators/  Moving averages and other indicators
  services/vcp/         VCP detection
  services/scanner/     Screener engine
  services/market_context/  Market regime, sector and liquidity analysis
  jobs/                 Price sync, indicators, analytics, backups
lib/tasks/              nepse:* rake tasks
frontend/src/
  pages/                Route pages
  hooks/useStockPrices.ts   Live price WebSocket + polling
  stores/               Zustand stores
docs/superpowers/       Design specs and implementation plans
```

## Deployment

The app ships with a `Dockerfile` and Kamal config (`config/deploy.yml`). Secrets are
read from `.kamal/secrets`, which is kept out of version control.
