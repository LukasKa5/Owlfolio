# Owlfolio — App Store listing (English, U.S.)

Copy each field into App Store Connect → your app → the version page. Every field is within Apple's limits.

## App name (28/30)
Owlfolio: Stock Price Alerts

## Subtitle (30/30)
Buy the Dip, Track Your Stocks

The subtitle counts for search, so it carries the words people type ("buy the dip", "track", "stocks"). "No login · No ads · Any broker" still says it, in the last screenshot and the promotional text.

## Keywords (100/100)
alarm,tracker,portfolio,watchlist,dividend,invest,market,etf,signal,widget,zone,notify,shares,target

Words already in the name and subtitle (stock, price, alerts, buy, dip, track, stocks) are indexed automatically, so they aren't repeated here. "alarm" catches people searching for Stock Alarm, the U.S. leader for alerts; "tracker" isn't matched by "Track" in the subtitle. "xetra", "rsi" and "crash" moved out: few U.S. searches. See "Competitors" in `Marketing/StorePlan.md` for why.

## Promotional text (143/170)
Buy the dip with a plan. Draw your buy zone and Dippy taps you the second a stock gets there. No login, no ads. Widgets, Apple Watch, optimized for iPhone Duo.

## Description
Buy the dip. Calmly. No account, no login: open the app and start.

Owlfolio turns "I'd buy it if it dropped" into a plan that watches itself. Draw the price range where you'd happily buy, and the range where you'd take profit. Dippy, your stock-watching owl, keeps an eye on the market day and night and taps you the moment a stock gets there.

DRAW YOUR ZONES
• Drag two handles on a real chart to set a buy zone or a sell zone
• See where the crowd plans to buy, right on the same chart
• Know your odds: how likely each plan is to trigger in the next 30 or 90 days

NEVER MISS YOUR MOMENT
• An alert the minute a stock enters your zone, pushed from Owlfolio's servers so it never waits for your iPhone to check
• A gentle heads-up when a stock gets close
• Every plan in one place: buy zone, sell zone, and smart alerts set together

28 SMART ALERTS, IN PLAIN ENGLISH
• Sharp drops, new 52-week lows, and big daily moves
• Moving averages, golden crosses, and death crosses
• RSI, MACD, and Bollinger Bands
• Trailing stops, stop losses, profit targets, and back-to-break-even
• Dividend alerts
Every alert comes with a one-line explanation from Dippy, so you always know what it does.

US AND EUROPEAN MARKETS
• US stocks and ETFs, plus the big exchanges in Europe and beyond: Xetra, London, Amsterdam, Paris, Zurich, Milan and more
• Your world ETFs and savings-plan favorites, with zones and alerts like any stock
• Prices refresh every 15 minutes, with a 1D chart for US stocks and ETFs

YOUR PORTFOLIO, IN ONE CALM PLACE
• Import positions from Robinhood, Fidelity, Charles Schwab, Vanguard, E*TRADE, Interactive Brokers, Trading 212, DEGIRO, or any spreadsheet
• Value, today's move, total return, and dividend income in your own currency
• Compare your portfolio with any ETF or stock over any period (Pro)
• Your Profile: your investor DNA scored against the flock, the blind spots brokers watch for, and how often you go against the crowd (Pro)
• Passive income planner: set a monthly income goal and see the year you reach it and what to invest each month (Pro)
• Your Odds: a cone of where the price could go and the chance it reaches your buy or sell zone within 30 and 90 days, with the typical wait and the likely price range a month out (30-day buy odds free, everything else Pro)
• Flock alerts: when a stock enters the crowd's buy zone, the flock starts buying, or a top investor adds it (Pro)
• A watchlist with prices, trends, and how close each plan is

LIVING WIDGETS AND APPLE WATCH
• Six widgets, each with Dippy in the same corner: Portfolio, Your Plans (how far each stock is from your zone), Stock Plan, Flock Buy Zones (where every Owlfolio investor plans to buy), Flock Mood, and Market (open or closed, with a countdown to the bell)
• Optimized for iPhone Duo: stand it on your desk and the outer display becomes a live stock tracker, edge to edge: the big indexes, your portfolio with a chart you can scrub, a heatmap of your stocks, your closest plans, and the flock's fear and greed. Tap any stock to zoom in
• On Apple Watch: your portfolio, closest plans, and charts you scrub with the Digital Crown, plus complications for your portfolio and market hours

A ONE-MINUTE DAILY HABIT
• A short daily brief: how your stocks moved, your closest plans, and how you feel about the market, answered right back with the whole flock's anonymous fear and greed
• Streaks and achievements that unlock outfits for Dippy, worn everywhere he appears

DIPWISE PRO
Free includes 10 price alerts, 4 smart alerts, early warnings, big portfolio day alerts, widgets, Apple Watch and the Mac app. Pro unlocks unlimited alerts, all 28 smart alerts with your own thresholds, odds for buy and sell zones, Your Profile, the passive income planner, comparisons with any ETF, heads-up alerts before a zone, and the dividend calendar.

Payment is charged to your Apple Account at confirmation of purchase. Subscriptions renew automatically unless canceled at least 24 hours before the end of the current period. Manage or cancel any time in your App Store account settings.

Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: [your hosted copy of PrivacyPolicy.md]

Owlfolio is not a broker, doesn't execute trades, and doesn't give investment advice. Market data may be delayed and is for information only.

## Pricing (Owlfolio Pro)

| Product | ID | Price | Notes |
|---|---|---|---|
| Monthly | dipwise.pro.monthly | €6.99 / $6.99 | |
| Yearly | dipwise.pro.yearly | €49.99 / $49.99 | 7-day free trial; shown first, "save about 40%" |
| Lifetime | dipwise.pro.lifetime | €149.99 / $149.99 | Non-consumable; priced high so it anchors, not replaces, the yearly plan |

Set the base territory to Germany for euro prices (or the U.S. for dollar prices) and let App Store Connect equalize the rest. All three IDs are already wired into the app.

## App Privacy (App Store Connect questionnaire)

- Data used to track you: **None**
- Data linked to you: **None**
- Data not linked to you: **Financial Info → Other Financial Info** (anonymous alert price levels and portfolio percentages, only when the user turns on Flock sharing) and **Identifiers → User ID** (a random, app-generated ID that groups those anonymous records). Purpose for both: App Functionality.
- An account is optional. Sign in with Apple or Google stays on the device. A Owlfolio account stores email, name, and a hashed password on the server, so declare Email Address and Name as linked to the user, for account management.

This matches `App/PrivacyInfo.xcprivacy`.

## Other languages

The app is translated into German, Spanish, French, Italian, Brazilian Portuguese, Japanese, and Korean. Add each as a localization in App Store Connect with these fields (the description can start in English and be translated later; name, subtitle, and keywords matter most for search).

| Language | Name (≤30) | Subtitle (≤30) | Keywords (≤100) |
|---|---|---|---|
| German | Owlfolio: Aktien Kursalarm | Buy the Dip & Depot-Tracker | portfolio,dividende,börse,etf,watchlist,kurs,alarm,signal,kaufzone,widget,xetra,rsi,sparplan,invest |
| Spanish | Owlfolio: Alertas de Bolsa | Zonas de compra y cartera | acciones,bolsa,cartera,dividendos,etf,inversión,precio,alerta,rsi,señal,widget,seguimiento,trading |
| French | Owlfolio : Alertes Bourse | Zones d'achat et portefeuille | actions,bourse,portefeuille,dividende,etf,investir,cours,alerte,rsi,signal,widget,suivi,trading,pea |
| Italian | Owlfolio: Avvisi di Borsa | Zone di acquisto e portafoglio | azioni,borsa,portafoglio,dividendi,etf,investire,prezzo,avviso,rsi,segnale,widget,trading,titoli |
| Portuguese (BR) | Owlfolio: Alertas de Ações | Zonas de compra e carteira | ações,bolsa,carteira,dividendos,etf,investir,preço,alerta,rsi,sinal,widget,b3,trading,fii |
| Japanese | Owlfolio 株価アラートと押し目買い | 買いゾーンとポートフォリオ | 株,株価,ポートフォリオ,配当,ETF,投資,アラート,通知,RSI,米国株,NISA,ウィジェット,資産管理 |
| Korean | Owlfolio 주식 가격 알림 | 매수 구간과 포트폴리오 관리 | 주식,미국주식,포트폴리오,배당,ETF,투자,알림,주가,RSI,시그널,위젯,관심종목,자산관리 |

## Screenshots

One set per device, all in the same world: Dippy's forest under the icon's navy night, centered white headlines with mint words, real screens kept whole, and Dippy as a friend on the devices' edges. Every device is Apple's own product bezel from `ScreenshotStudio/Bezels/`. U.S. English, dollars, New York time, and prices frozen on one day so every screen agrees. `preview-iphone.png`, `preview-ipad.png`, `preview-mac.png`, `preview-duo.png` and `preview-watch.png` show each set.

### iPhone (`iPhone-6.9/` 1320 × 2868, `iPhone-6.5/` 1284 × 2778, `iPhone-6.3/` 1206 × 2622)

| # | Headline | Shows |
|---|---|---|
| 1 | Hi, I'm Dippy. Your stock-watching owl. | Home, a magnifier on the Dippy sitting on the chart, waving |
| 2 | Tell me where you'd buy. | The buy zone lifted out of the phone; Dippy leans in from the right, both eyes on it, his body carrying on into image 3 |
| 3 | It dipped! I'll alert you. 28 kinds of alerts | The lock screen, its alert lifted out toward you, Dippy sitting on it |
| 4 | See the odds before you buy. | The odds card lifted out; "66% chance? I like it!" |
| 5 | Are you beating the market? | The 5-year comparison lifted out; Dippy peeks from behind: "We are! +41.6 points." |
| 6 | Is the crowd scared or greedy? | The Flock's investors card lifted out; owl eyes in the trees |
| 7 | Always on your Home Screen. | A real-looking Home Screen with widgets and apps; Dippy on the phone's corner, looking on |
| 8 | One owl, every device. | Mac, iPad, iPhone and Apple Watch; Dippy winking on the MacBook |
| 9 | Sleep well. I'm on watch. | No login · No ads · Any broker; Dippy asleep under the moon |

Images 2 and 3 share Dippy across their seam, so keep them in this order. The App Store shows a gap between screenshots, so nothing else crosses an edge.

### iPad 13-inch (`iPad-13/`, 2064 × 2752)

Hi, I'm Dippy · Tell me where you'd buy · It dipped! I'll alert you · See the odds before you buy · One owl, every device · Sleep well.

### Mac (`Mac-2880x1800/`)

Hi, I'm Dippy, always on your Mac's screen (the menu bar panel open) · Tell me where you'd buy · See the odds before you buy · Is the crowd scared or greedy? · Are you beating the market? · One owl, every device · Sleep well. Every window is a real capture of the Mac app (`Raw/macreal-*.png`, taken with `screencapture -l` from the debug build launched with `-demoPortfolio -previewPro YES -marketingDate 2026-10-13 -appearanceMode light`), and the card that matters on each is lifted out of its own place, larger.

### iPhone Duo (`iPhone-Duo-2007x2853/`, `iPhone-Duo-1398x2034/`)

Hi, I'm Dippy, made for iPhone Duo (inner display) · Stand it up. Desk Mode. (the real Duo in 3D as a tent, Dippy sitting on the hinge) · It dipped! (outer display) · See the odds · Is the crowd scared or greedy? · One owl, every device · Sleep well. The wording says "made for it" rather than "best", because Apple asks not to make claims that can't be verified.

### Apple Watch Series 11 (`AppleWatch-Series-11/`, 416 × 496)

01-today, 02-plans, 03-stock, 04-watchlist, rendered from the watch app's own components.

### Regenerating

1. Capture screens on the iPhone 6.9-inch and iPad Pro 13-inch simulators with `-AppleLanguages "(en)" -AppleLocale en_US -demoPortfolio -previewPro YES`, using the `-marketingScene`, `-openStock`, `-homePeriod` and `-matchupPeriod` debug arguments, and save them into `ScreenshotStudio/Raw/` with the same names.
2. iPhone: `python3 Marketing/ScreenshotStudio/playful.py Marketing/ScreenshotStudio/Raw Marketing/AppStore`
3. iPad, Mac and iPhone Duo: `python3 Marketing/ScreenshotStudio/playful_devices.py Marketing/ScreenshotStudio/Raw Marketing/AppStore`
4. Headers and Apple Watch: `python3 Marketing/ScreenshotStudio/compose.py Marketing/ScreenshotStudio/Raw Marketing/AppStore`

## Before you submit

- [ ] Host `PrivacyPolicy.md` at a public URL (GitHub Pages, Notion, or your site) and paste it into App Store Connect.
- [ ] Replace `support@example.com` in `App/Services/AppLinks.swift` and the contact line in `PrivacyPolicy.md` with a real support address.
- [ ] Create the three Pro products above in App Store Connect, with a review screenshot of the paywall.
- [ ] Market data: Owlfolio reads Yahoo Finance's unofficial chart API. It works, but it isn't licensed for commercial apps and can change without notice. Before scaling, move `Shared/QuoteService.swift` to a licensed provider (Financial Modeling Prep, EODHD, Twelve Data, or Polygon, about $20–80 a month at launch volume).
- [ ] The Flock: App Store builds hide it until CloudKit is connected. Set `FlockConfiguration.containerID`, add the iCloud entitlement, and deploy `CloudKitSchema.ckdb` to production. Crowd views stay hidden until enough members share (20 for ownership and buying/selling, 50 for Top Investors), so it's safe to launch early.

## Creative assets: product page header and search results (`Header/`, `Search/`)

**Header: Dippy's forest.** A flat illustration in the icon's own style: the icon's navy sky with its faint lines, and firs scattered at different depths, kept low. Dippy rises large from the bottom edge, so his face and big eyes are the first thing anyone sees. Above him is one line, "Your stock-watching owl.", whose "o" is the full moon. Every language uses the moon as a letter: the "o" of the word for owl, the ö of Börse with its dots kept, or the full stop in Japanese and Korean. The top stays quiet sky, where iPhone puts the Dynamic Island and the back and share buttons.
- **Safe area:** iPhone shows only the middle 3:2 of the 16:9 header, with the Dynamic Island and the back and share buttons along the top. Dippy and the moon sit inside that area, below the top band.
- **Search results:** built for its real size, a small card in a list. It has three things: the header's line with the moon as a letter ("Get alerted when st●cks dip."), Dippy's big face from the header, and a real iOS alert large enough to read at thumbnail size. No phone. In all 8 languages. Test it against the previous phone version with Product Page Optimization when that's possible.
- No pricing, URLs, ©, awards, or other platforms. No transparency, and the exact sizes App Store Connect accepts.

**Header video (`HeaderVideo/<lang>/header-day-night-3840x1646.mov`):** one day and night in Dippy's forest, 20 seconds, no words, so the same video serves every language. The sun crosses by day; the full moon rises at dusk, crosses the sky at an even pace and sets before dawn. Dippy follows them with his eyes and winks.

Regenerate with `python3 Marketing/ScreenshotStudio/header_daynight.py Marketing/ScreenshotStudio/Raw Marketing/AppStore/HeaderVideo`.

**How the App Store crops the 21:9 header (and its videos), measured from previews:**
- **iPhone** shows only the middle, about 1.5 times as wide as it is tall. The back and share buttons sit at the top corners, below the Dynamic Island.
- **iPad** shows the full width but only the middle ~70% of the height. Its tab bar sits at the top center, with back and share in the corners.

The line therefore sits in the iPhone's middle, below its buttons and below iPad's tab bar. Dippy sits high enough that iPad still shows his eyes and beak. The 16:9 still keeps its iPhone-tuned layout.

**Before uploading,** run `swift Marketing/ScreenshotStudio/validate_assets.swift Marketing/AppStore`. It checks every header and search image and every header video against App Store Connect's specifications (sizes, formats, alpha, frame rate, length, codec, tracks). Header videos go only in the **21:9 product page header** slot. The 16:9 slot takes only 5244 x 2950 images, and the search results slot takes 3:2 or 16:9 images, or 3:2 video.

| File | Where it goes |
|---|---|
| Header/<lang>/header-5244x2950.png | Product page header, 16:9 universal (also usable in search results) |
| Header/<lang>/header-3840x1646.png | Product page header, 21:9 |
| Header/header-social-1500x500.png | X / LinkedIn header |
| Search/<lang>/search-3840x2560.png | Search results, 3:2 |
| Search/<lang>/search-5244x2950.png | Search results, 16:9 |

Regenerate with the same command as the screenshots; `compose.py` writes `Header/` alongside them.

## App preview video (`AppPreview/en/dipwise-preview-886x1920.mov`)

28.6 seconds of the real app filmed on the simulator, opening with "Meet Dippy." and placed first on the product page. 886 x 1920, 30 fps, H.264, silent stereo AAC. It fits the iPhone 6.9", 6.5", and 6.3" slots. The poster frame is `poster-886x1920.png`. Film with `Scripts/record_preview.sh <simulator id>`, then cut with `Marketing/ScreenshotStudio/app_preview.py`. English footage only for now.

