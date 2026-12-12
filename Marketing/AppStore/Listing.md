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

## Promotional text (167/170)
Name the price you'd happily buy at. Dippy, your stock-watching owl, watches day and night and tells you the moment a stock gets there. No account, no ads, any broker.

## Description (3517/4000)
Most people miss the dip not because they don't see it coming, but because they aren't looking when it happens. Owlfolio looks for you.

Pick the price range where you'd happily buy a stock, and the range where you'd take profit. Dippy, your stock-watching owl, checks the market every 15 minutes, day and night, and sends you a notification the moment a stock reaches your plan. No charts to stare at, no account to create, no ads.

YOUR PLAN, IN ONE DRAG
• Set a buy zone and a sell zone by dragging two handles on the stock's real chart
• See your odds before you commit: how likely your zone is to be reached within 30 and 90 days, and the typical wait
• Add Dippy's pick, a buy zone plus the smart alerts dip buyers rely on, in one tap

ALERTS THAT EXPLAIN THEMSELVES
• An alert the moment a stock enters your zone, sent from Owlfolio's servers so it arrives even when the app is closed
• A heads-up when a stock gets close, so you have time to decide
• 28 smart alerts in plain words: sharp drops, new 52-week lows, big daily moves, golden and death crosses, RSI, MACD, Bollinger Bands, trailing stops, stop losses, profit targets and dividends
• Every alert comes with a one-line explanation from Dippy

YOUR PORTFOLIO, CALM AND CLEAR
• Your value, today's move, total return and dividend income, in your own currency
• Import positions from any broker with a CSV file, or let an AI assistant make the file with the prompt built into the app
• You vs the market: your portfolio against the S&P 500 or any ETF
• Passive income planner: set a monthly goal and see when you'll reach it
• US stocks and ETFs, plus Xetra, London, Paris, Amsterdam, Zurich, Milan and more

THE FLOCK
• Vote where a stock is heading and see what the crowd thinks
• Where other Owlfolio investors plan to buy, shown on your own chart
• The flock's fear and greed, from anonymous daily check-ins
• Fully anonymous and fully optional: never your name, amounts or contact details

EVERYWHERE YOU ARE
• Six Home Screen and Lock Screen widgets
• Live Activities that follow a stock on your Lock Screen
• Apple Watch app and complications
• A Mac app with a portfolio in your menu bar
• Made for iPhone Duo: stand it up and the outer display becomes a live stock desk
• Your stocks and alerts sync through your own iCloud, with no account

A ONE-MINUTE DAILY HABIT
• A short daily brief: how your stocks moved and your closest plans
• Streaks and achievements that dress Dippy in outfits he wears in the app, on widgets and on your wrist

PRIVATE BY DESIGN
No ads, no trackers, no data sales, and no account needed. Your portfolio stays in your own iCloud.

OWLFOLIO PRO
Free includes 10 price alerts, 4 smart alerts, widgets, Apple Watch and the Mac app. Pro unlocks unlimited alerts, all 28 smart alerts with your own settings, odds for every buy and sell zone, heads-up alerts, You vs the market, the passive income planner, your investor profile, the full crowd report and the dividend calendar. The yearly plan starts with a free week.

Payment is charged to your Apple Account at confirmation of purchase. Subscriptions renew automatically unless canceled at least 24 hours before the end of the current period. Manage or cancel them anytime in your Apple Account settings.

Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/

Owlfolio is not a broker, doesn't execute trades and doesn't give investment advice. Odds, crowd data and signals are information, not recommendations. Market data may be delayed.

## Pricing (Owlfolio Pro)

| Product | ID | Price | Notes |
|---|---|---|---|
| Monthly | dipwise.pro.monthly | €6.99 / $6.99 | |
| Yearly | dipwise.pro.yearly | €49.99 / $49.99 | 7-day free trial; shown first, "save about 40%" |
| Lifetime | dipwise.pro.lifetime | €149.99 / $149.99 | Non-consumable; priced high so it anchors, not replaces, the yearly plan |

Set the base territory to Germany for euro prices (or the U.S. for dollar prices) and let App Store Connect equalize the rest. All three IDs are already wired into the app.

## App Privacy (App Store Connect questionnaire)

Answer it to match `PrivacyPolicy.md` exactly:

- **Data used to track you:** None.
- **Data linked to you:** Contact Info → **Email Address** and **Name**, only for people who create an Owlfolio email account. Purpose: App Functionality (account management). Sign in with Apple and Google keep these on the device.
- **Data not linked to you:**
  - Financial Info → **Other Financial Info**: alert price levels sent to the server for push alerts, and, only with Flock sharing on, alert levels, votes and portfolio percentages. Purpose: App Functionality.
  - Identifiers → **User ID**: the random, app-generated ID that groups anonymous Flock records. Purpose: App Functionality.
- **Not collected:** location, contacts, browsing, health, usage analytics, diagnostics, advertising data.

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
- [ ] Market data: App Store builds read prices only from your own quote proxy (`Backend/quote-proxy`, Marketstack behind it); Yahoo Finance's unofficial API is used only in debug, TestFlight and sandbox builds (`MarketData.allowsDevelopmentSource`). Before launch, get Marketstack's written confirmation that showing their delayed prices in a paid app is allowed. If they say no, switch the proxy to a commercial delayed feed (Twelve Data, EODHD, MarketData.app; about $300–500 a month) — the app doesn't change, only the proxy.
- [ ] The Flock: App Store builds hide it until CloudKit is connected. Set `FlockConfiguration.containerID`, add the iCloud entitlement, and deploy `CloudKitSchema.ckdb` to production. Crowd views stay hidden until enough members share (20 for ownership and buying/selling, 50 for Top Investors), so it's safe to launch early.

## Creative assets: product page header and search results (`Header/`, `Search/`)

**Header: Dippy's forest.** A flat illustration in the icon's own style: the icon's navy sky with its faint lines, and firs scattered at different depths, kept low. Dippy rises large from the bottom edge, so his face and big eyes are the first thing anyone sees. Above him is one line, "Your stock-watching owl.", whose "o" is the full moon. Every language uses the moon as a letter: the "o" of the word for owl, the ö of Börse with its dots kept, or the full stop in Japanese and Korean. The top stays quiet sky, where iPhone puts the Dynamic Island and the back and share buttons.
- **Safe area:** iPhone shows only the middle 3:2 of the 16:9 header, with the Dynamic Island and the back and share buttons along the top. Dippy and the moon sit inside that area, below the top band.
- **Search results:** built for its real size, a small card in a list. It has three things: the header's line with the moon as a letter ("Get alerted when st●cks dip."), Dippy's big face from the header, and a real iOS alert large enough to read at thumbnail size. No phone. In all 8 languages. Test it against the previous phone version with Product Page Optimization when that's possible.
- No pricing, URLs, ©, awards, or other platforms. No transparency, and the exact sizes App Store Connect accepts.

**Header video (`HeaderVideo/header-day-night-3840x1646.mov`):** one day and night in Dippy's forest, 28 seconds (App Store Connect takes 5–30; 3840 × 1646, 30 fps, H.264), no words, so the same video serves every language. The sun crosses by day; the full moon rises at dusk, crosses the sky at an even pace and sets before dawn. Dippy follows them with his eyes and winks.

Regenerate with `python3 Marketing/ScreenshotStudio/header_daynight.py Marketing/ScreenshotStudio/Raw Marketing/AppStore/HeaderVideo`.

**Header and search image (`Search/meet-dippy-5244x2950.png`, `Search/meet-dippy-3840x1646.png`):** Meet Dippy at the asset library's two sizes, laid out like Apple's featured art: one idea in two halves. "Never miss the dip." huge on the left and nothing under it (sub-captions go unread in search results; the room goes to bigger type), Dippy big and waving on the right against the sunset, and the one alert that is the whole app across him, every word readable in a search result a few centimetres wide. Regenerate with `python3 Marketing/ScreenshotStudio/meet_dippy.py Marketing/ScreenshotStudio/Raw Marketing/AppStore/Search`.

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

