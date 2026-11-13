# Testing Owlfolio before the App Store

Do this in order. Most steps need real devices and a TestFlight build, because the simulator can't test iCloud sync between devices, real push, purchases or iPhone Duo's hinge.

## 0. What you need

| Thing | Why |
|---|---|
| Two Apple devices on **your** Apple Account (iPhone + iPad or Mac) | Sync between devices |
| A **second Apple Account** (a family member's, or a new one) | Checking that nothing leaks between people |
| A **Sandbox Apple Account** (App Store Connect › Users and Access › Sandbox) | Buying Pro without paying |
| An Apple Watch paired with the iPhone | Watch app and complications |
| The quote proxy deployed with your Marketstack key, `MarketData.proxyURL` set | Real, licensed prices (until then, test builds read Yahoo) |
| A TestFlight build (App Store Connect › TestFlight) | The only way to test like a real customer |

**About prices while testing:** until `MarketData.proxyURL` is set, every build except a real App Store copy reads Yahoo, so you can test anywhere. Once the proxy is set, everything goes through Marketstack. An App Store copy without the proxy shows no prices, so set it before submitting.

## 1. First launch (5 minutes, each device)

- [ ] Delete the app, install the TestFlight build, open it.
- [ ] The intro: every step looks the same size; Back, Skip and Continue work; pick stocks; draw a zone; allow notifications.
- [ ] "Continue without account" → the paywall → close it → Home shows your stocks with prices.
- [ ] Turn on airplane mode, open the app: it shows the last prices, no crash. Turn it off: prices return.

## 2. Accounts and sync (the most important part)

Use **Device A** and **Device B** on the same Apple Account, signed in to iCloud.

**Sync needs no Owlfolio account.** Stocks, plans and alerts live in the user's own iCloud automatically, like Notes.

- [ ] Without signing in to Owlfolio: on A, add NVDA with a buy zone. Within about a minute (open the app on B, pull to refresh) it appears on B.
- [ ] On B, add AAPL and delete the NVDA zone. On A, both changes arrive.
- [ ] Change the appearance (dark/light) and alert settings on A. They follow on B.
- [ ] Do the daily brief on A. The streak shows on B.
- [ ] An older install that kept stocks on the device only: after updating, its stocks move into iCloud once, with no duplicates.

**Signing in to Owlfolio** (optional: a name on Home, the Flock, email sign-in on other Apple Accounts):
- [ ] Settings › Your Profile › Sign in with Apple. Stocks stay; Home says "Good evening, *your name*".
- [ ] Sign out: stocks stay and keep syncing through iCloud; Pro stays.

**Uninstall and reinstall:**
- [ ] Delete Owlfolio from A, install it again. The intro starts; within seconds iCloud brings the stocks back and the app goes straight to Home ("welcome back"). Pro is active without tapping anything.
- [ ] Same with iCloud turned off in iOS Settings: stocks are gone (they were on the device only, as Settings › Your Data said); Pro still comes back.

**Another person:**
- [ ] On a device with the **second** Apple Account, sign in with Apple. It must show **none** of your stocks.

**Deleting:**
- [ ] On B: Settings › Your Data › Delete All My Data. An alert asks first. After deleting, B starts at the intro; A loses the synced data too, and the Flock no longer has your shares.

## 2b. Edge cases with the intro, accounts and Pro (what should happen)

| Situation | Expected |
|---|---|
| Finish the intro, close Pro without buying | The sign-in screen appears once, with "Continue Without Account"; either way you land on Home with your stocks |
| Finish the intro and buy Pro | "You're Pro", with sign-in offered once |
| Tap Skip in the intro | Straight to the Pro offer, then the sign-in screen if not bought |
| Buy Pro without signing in | Pro works on every device with that Apple Account; stocks sync through iCloud anyway |
| Buy Pro without signing in, then uninstall | Reinstall: Pro is back at once (StoreKit reads it from the Apple Account), stocks come back from iCloud |
| Buy Pro, iCloud off, then uninstall | Pro comes back; stocks don't (they were on this device only). Settings › Your Data warns about this |
| Subscription renews, expires or is refunded while the app is open | Pro updates as soon as the app comes back to the front |
| Signed in on a second device with the **same** Apple Account | Pro is there without buying again; stocks arrive through iCloud |
| Signed in on a device with a **different** Apple Account | Stocks arrive, but Pro doesn't: Pro follows the Apple Account that bought it. Restore Purchases explains this |
| Sign out | Stocks stay and keep syncing through iCloud; Pro stays |
| Delete the account while subscribed | Everything is deleted; the subscription keeps running until cancelled in Settings › Apple Account |
| Trial cancelled before day 7 | No charge; Pro locks when the trial ends; nothing is deleted |
| Intro offline | Stock picks show "—" for prices, everything else works; prices appear once back online |
| Notifications denied in the intro | The intro continues; Settings shows "Turn On in Settings" |
| Reinstall | iCloud brings the old stocks back during the intro, which then ends and opens Home |
| Paywall can't load prices (offline) | It says so, with Close; nothing is charged |

## 3. Pro and purchases (Sandbox account)

- [ ] Settings › App Store (or the purchase sheet) uses the **Sandbox** account.
- [ ] Buy the **yearly** plan: the 7-day trial starts, "You're Pro" appears, with sign-in offered once.
- [ ] Locked cards unlock: odds, risk, What You Really Own, smart alerts.
- [ ] On device B (same Apple Account), Pro is active **without buying again**. In Settings, Restore Purchases also works.
- [ ] A notification arrives two days before the trial ends (Sandbox time runs faster: a 7-day trial lasts minutes).
- [ ] Cancel the subscription in Settings › Apple Account › Subscriptions. When it ends, Pro locks again, and your data stays.
- [ ] The paywall shows only Yearly and Monthly, with prices and the trial text.

## 4. Alerts and notifications

- [ ] Set a buy zone just above a US stock's price during US market hours (15:30–22:00 in Germany). Within 15 minutes the alert arrives, even with the app closed (needs the proxy with push).
- [ ] Tap the alert: it opens the stock. On Home, "Done" and "Alert Me Again" both work.
- [ ] Set an alert on a European stock (for example SAP.DE): it's checked once a day after the close, and the stock page says "Closing price on Xetra · Alerts checked at the close".
- [ ] Turn notifications off in iOS Settings: the app explains how to turn them back on.

## 5. Every surface

- [ ] **Widgets:** add each widget to the Home Screen; they show your data on the navy background; tapping opens the right screen. Check the Lock Screen widgets too.
- [ ] **Live Activity:** on a stock with a zone, "Follow on Lock Screen". Check it on the Lock Screen and in the Dynamic Island, then stop it.
- [ ] **Apple Watch:** the app shows your portfolio and closest plans; complications work on a watch face.
- [ ] **Mac:** the window, the menu bar panel (Movers, Plans, Dividends), sheets close with X, keyboard shortcuts ⌘N, ⌘R, ⌘1–3.
- [ ] **iPhone Duo** (if you can): closed, opened flat, and standing partly open. Desk Mode appears only when it stands partly open, always in landscape (never upright), and closes when you fold it or turn it upright.
- [ ] **Home › Today's Market:** Winners, Losers and Most Added switch; rows open the stock.
- [ ] **Home › You vs the Market:** two numbers, two lines; tapping opens every period, month by month and risk.
- [ ] **Opening heavy screens** (a stock, Portfolio, Insights): the page's own outline appears at once, then fills in. No stutter while sliding in.
- [ ] **Adding a stock:** after Skip or Save, a short "Added AAPL" appears at the top.
- [ ] **Siri:** "How's my portfolio in Owlfolio?", "Who pays me next in Owlfolio?".
- [ ] **Dippy:** with the market closed, open the app. He stays asleep until you tap him, then opens one eye once and wakes up.

## 6. Accessibility (30 minutes)

- [ ] **VoiceOver** (triple-click the side button if set up): go through Home, a stock, adding a stock and buying Pro. Every button says what it does; the chart reads its value and plays as sound (rotor › Audio Graph).
- [ ] **Largest text** (Settings › Accessibility › Display & Text Size › Larger Text, maximum): nothing is cut off; the intro scrolls instead of shrinking.
- [ ] **Reduce Motion** on: no bouncing or flying, Dippy stays still.
- [ ] **Voice Control:** say "Tap Add Stock", "Tap 1M".
- [ ] **Chart by feel:** scrub a chart. Every point ticks, and the period's high and low tap firmly. With VoiceOver, the Actions rotor offers Jump to High, Jump to Low and Back to Now.
- [ ] **Row actions:** with VoiceOver on an alert, the Actions rotor offers Edit (or Log Decision), Re-arm and Delete; on a watchlist row, Remove from Watchlist.
- [ ] **Dark and light mode** on every screen.

## 7. Languages

- [ ] Switch the iPhone to German (Settings › General › Language & Region): every screen is in German, prices in euros, the European ETFs appear first when picking stocks.
- [ ] Spot-check Spanish, French and Japanese for text that doesn't fit.

## 8. Before you press Submit

- [ ] `MarketData.proxyURL` is set, and the proxy answers `/quote?symbol=AAPL` and `/quote?symbol=SAP.DE`.
- [ ] `/usage` stays well under the daily budget for a few days of TestFlight.
- [ ] Support email and privacy policy URL are real.
- [ ] CloudKit schema deployed to Production (CloudKit Console › Deploy Schema Changes).
- [ ] App Privacy answers in App Store Connect match the privacy policy.
- [ ] The two subscriptions are "Ready to Submit", each with a review screenshot.
- [ ] Ask 10–20 TestFlight testers to use it for a week, and fix everything they report.
