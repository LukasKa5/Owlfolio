# Dipwise

Stock alerts for people who buy dips with a plan. You mark the price range where you'd buy and where you'd sell, and an owl called Dippy tells you when a stock gets there. No account needed, no ads, and it never connects to your broker.

iPhone, iPad, Mac, Apple Watch and widgets. English, German, Spanish, French, Italian, Brazilian Portuguese, Japanese and Korean.

Not on the App Store yet.

## What works

**Plans and alerts**
- Drag buy and sell zones on a chart
- 28 smart alert types (RSI, moving averages, trailing stop and so on), with adjustable thresholds
- "Dippy's recommended set" adds a sensible group of alerts in one tap
- Odds card: how likely a stock is to reach your zone within 30 and 90 days, worked out from its past year of daily moves

**Portfolio**
- CSV import from a broker, or manual entry
- Performance chart, comparison with any ETF or index, allocation, dividend calendar
- Income goal planner
- Risk section: volatility, biggest fall, worst day, beta, a 20% crash estimate, largest position
- Your Profile: investor DNA and blind spots

**Flock (the anonymous community)**
- Crowd buy and sell zones per stock, top investors, following
- Fear & Greed index built from the daily check-in
- Runs on sample data for now, see below

**Daily habit**
- Morning brief at 8:00 by default, recapping the last session
- Streaks, levels, Dip Journal
- 13 achievements, each with an outfit for Dippy. Pro members also get a flag for one of 15 countries

**Everything else**
- Three widgets (Portfolio, Your Plans, Stock Plan), a Control Center button, Apple Watch app
- Desk Mode for iPhone Duo, using the outer display while the phone stands on a desk
- Paywall with yearly, monthly and lifetime plans, and an interactive demo behind every locked feature
- Company logos on stock tiles
- Earnings: dates, expected and actual per share, beat rate, typical price reaction, and what it means for your own zones and position
- Live Activity following a stock to its zone, or the whole portfolio (Pro), and Siri shortcuts (closest plan, next earnings; English phrases only). The Live Activities update when the app refreshes; updates with the app closed need a server push that isn't built yet

**Mac**
- Sidebar, two-column Home, stock and Alerts screens, grouped Settings
- Portfolio in the menu bar, refreshing every 5 minutes and checking alerts while the app runs, with the window closed too
- Shortcuts: Cmd-N add stock, Cmd-R refresh, Cmd-1 to Cmd-4 for the sections, Cmd-comma for Settings
- No Mac widgets yet, no background checks when the app is quit, no Mac App Store screenshots yet

**App Store material** (in `Marketing/AppStore/`)
- Screenshots for iPhone 6.9", 6.5", 6.3", iPhone Duo, iPad 13" and Apple Watch
- App preview video in English
- Headers, header videos and search images in all 8 languages
- Listing text in `Listing.md`, including names and keywords per language
- `Marketing/ScreenshotStudio/validate_assets.swift` checks all of it against Apple's sizes

## What's left before launch

The ordered checklist is in `PUBLISHING.md`.

Must do:

1. **App Store Connect record.** The connected record uses the bundle ID `app.bitrig.new.b4536f9a-42fb-4a06-a480-36c5362c8e18`, the app builds as `app.bitrig.lukaskaniansky.dipwise`. They have to match. There may also be a duplicate Dipwise record to clean up, which could be why the plain name "Dipwise" was refused in German.
2. **Flock.** Connected to the iCloud container `iCloud.app.bitrig.lukaskaniansky.dipwise` and the schema is in Development. Still needed: deploy the schema to Production in the CloudKit Console, or App Store and TestFlight builds can't use it. Crowd views need enough real members before they show anything, so launch needs a plan for the first weeks. Sharing is one switch, asked for in the intro. `-sampleFlock` or `-demoPortfolio` show made-up members in debug builds.
3. **Market data.** `MarketData.proxyURL` is nil, so the app reads Yahoo's unofficial API directly. That isn't licensed for a commercial app. Deploy `Backend/quote-proxy` with a paid data key (15-minute delayed data is enough).
4. **Earnings data.** `/earnings` in the worker needs the data plan to include Twelve Data's earnings endpoint, and it hasn't been run live. Without the server, release builds show no earnings; debug builds show examples.
4. **Push alerts.** Same worker. Create the KV namespace (the id in `wrangler.toml` is a placeholder) and add the APNs secrets. Until then alerts rely on background refresh and won't be instant.
5. **Pro products.** Create `dipwise.pro.monthly`, `dipwise.pro.yearly` and `dipwise.pro.lifetime` in App Store Connect. Prices: €6.99, €49.99 with a 7-day trial, €149.99.
6. **Accounts.** Optional sign-in with Apple, Google, or a Dipwise email account (`Backend/quote-proxy/accounts.js`). An account doesn't unlock anything yet. Still needed: deploying the worker, password reset (needs an email service), a Google client ID in `GoogleAuth.clientID`, and revoking Apple sign-in on deletion. Keep "No login" in the marketing only while sign-in stays optional.
7. **Legal bits.** Host `PrivacyPolicy.md` somewhere public, and replace `support@example.com` in `AppLinks.swift` and the privacy policy.
8. **Logos.** They come from Parqet's public logo service, with financialmodelingprep.com as backup. Check the terms of both or move to a licensed source.

Should do:

- Real device testing, especially notifications, widgets, Apple Watch and iPhone Duo. Most testing so far has been in the simulator.
- Go through every screen in every language. Recent strings were translated without a native speaker reading them.
- Screen-by-screen check of Dippy with outfits on, the latest layout fix hasn't been looked at everywhere.
- In the App Store images only the header, videos and search images are localized. Screenshots are English, with English app screens.
- iPad and iPhone Duo screenshots use older captures than the iPhone set.
- The odds and Fear & Greed screenshots are drawn by hand from demo numbers. Keep them in line with the real screens if those change.

## Ideas for after launch

- Earnings and dividend date alerts (needs an earnings feed)
- "Why it moved" inside an alert (needs a news feed)
- Per-stock Flock positioning: share of the flock holding it and their average entry
- Weekly portfolio report as a card people can share
- A/B test the Pro preview and the search image

## Project layout

```
App/                    iPhone, iPad and Mac app
Shared/                 Code shared with widgets and watch
Widget Extension/       iPhone widgets
Watch/                  Apple Watch app
Watch Widget Extension/ Watch complications
Backend/quote-proxy/    Cloudflare Worker: quotes and push alerts
Marketing/AppStore/     Finished store assets and listing text
Marketing/ScreenshotStudio/  Scripts that generate those assets
```

The project is built with Bitrig and defined by `Project.json`.

```
bitrig build -destination "generic/platform=iOS Simulator"
bitrig build -destination "generic/platform=macOS"
bitrig preview -platform iOS
```

Regenerate store images:

```
python3 Marketing/ScreenshotStudio/compose.py Marketing/ScreenshotStudio/Raw Marketing/AppStore
swift Marketing/ScreenshotStudio/validate_assets.swift Marketing/AppStore
```

## Tests

37 tests: alert logic, CSV import, risk numbers, Flock sentiment, market hours, outfits, purchases on StoreKit's local engine, and three UI flows. Bitrig can't run tests for a `Project.json` project, so there's a script that makes a normal Xcode project from it (needs `brew install xcodegen`):

```
Scripts/xcode.sh        # opens it in Xcode, then Cmd-U runs the tests
Scripts/xcode.sh test   # runs them in the terminal
```

Run the script again after `Project.json` changes. The generated project is git-ignored. Local purchases use `StoreKit/Dipwise.storekit`.

Mac debug builds offer test purchases in the paywall when the store can't load, without charging; Settings > Developer turns Pro off again.

Debug builds accept launch arguments for screenshots, such as `-demoPortfolio`, `-previewPro YES`, `-startTab flock`, `-openStock NVDA` and `-marketingScene lock`. There's a full list in `Marketing/AppStore/Listing.md`.

The API key and the APNs key belong in Cloudflare secrets only, never in the app.
