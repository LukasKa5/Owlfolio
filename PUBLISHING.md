# Publishing Dipwise

Everything here needs your accounts, your money or your decision. In this order.

## 1. App Store record (done)

This project is connected to the App Store Connect record "Owlfolio: Portfolio Tracker" (`app.kaniansky.owlfolio`, Apple ID 6835488664). The app, its extensions, the App Group (`group.app.kaniansky.owlfolio`) and the iCloud container (`iCloud.app.kaniansky.owlfolio`) all use that bundle ID. The older `app.dipwise` record belongs to another Bitrig project and isn't used here.

The new iCloud container still needs the Flock's schema: run a debug build on a device signed in to iCloud once (or import `CloudKitSchema.ckdb` in the CloudKit Console), then deploy it to Production.

## 2. Things that must exist before review

| What | Where | Why it blocks |
|---|---|---|
| Support email | `App/Services/AppLinks.swift`, `Marketing/AppStore/PrivacyPolicy.md` (now `support@example.com`) | Apple requires working support contact |
| Public privacy policy page | Any website, using `Marketing/AppStore/PrivacyPolicy.md` (add the support email) | Required URL in App Store Connect |
| App Privacy answers | App Store Connect > App Privacy | Required; cover the Flock's anonymous data and accounts |
| Paid Apple Developer Program, paid apps agreement, tax and bank | App Store Connect > Business | Needed to sell Pro |
| Pro products: `dipwise.pro.monthly` €6.99, `dipwise.pro.yearly` €49.99 with 7-day trial | App Store Connect | Submit with the first build, each with a paywall review screenshot. Lifetime (`dipwise.pro.lifetime`) isn't sold at launch; create it only for a later, limited founder offer |
| Licensed market data | Subscribe to Marketstack Professional, deploy `Backend/quote-proxy` (steps in its README), then set `MarketData.proxyURL` | Release builds have no prices without it; Yahoo is only used in development builds |
| Flock and iCloud sync in Production | CloudKit Console > Deploy Schema Changes, after running a debug build once signed in to iCloud so the private Holding and PriceAlert records exist | TestFlight and App Store builds can't use the Flock or sync without it |

## 3. Needed for what the screenshots and listing promise

- **Instant alerts:** in the same worker, create the KV namespace (the id in `wrangler.toml` is a placeholder) and add the APNs secrets. Until then alerts depend on background refresh, so check the "the moment it dips" wording against how it really behaves.
- **Accounts:** deploy the worker, add password reset (needs an email service), set `GoogleAuth.clientID`, and revoke Apple sign-in on deletion. If any of this slips, hide email and Google sign-in for launch.
- **Logos:** register for a free Brandfetch client ID (developers.brandfetch.com) and set `StockLogoStore.brandfetchClientID`. Without it, release builds show monograms; development builds still use the unlicensed sources for screenshots.
- **Flock's first weeks:** the Flock screenshots use sample members and the real Flock starts empty. Decide how you'll seed it, or lead with other features until it has members.

## 4. Test on real devices

- iPhone: notifications, Live Activity on the Lock Screen and Dynamic Island, widgets on the Home Screen, Control Center button.
- Apple Watch: app and complications.
- iPhone Duo, if you can get one: closed, open and Desk Mode.
- Mac: sidebar, menu bar panel, sheets, sign-in, in both light and dark.
- Real purchases: a TestFlight build with a Sandbox account, including restore, on iPhone and Mac.

## 5. Upload

1. Archive and upload the build, then fill in the listing from `Marketing/AppStore/Listing.md`.
2. Upload screenshots from `Marketing/AppStore/`: iPhone, iPhone Duo, iPad, Watch and `Mac-2880x1800/`. Run `swift Marketing/ScreenshotStudio/validate_assets.swift Marketing/AppStore` first.
3. Add a demo note for App Review: the app works with no account.
4. Submit with the two Pro subscriptions attached.
5. Write to Apple's featuring team through App Store Connect, at least 2 weeks before launch: Mac menu bar, iPhone Duo Desk Mode, Live Activities, Watch, accessibility.

Apple's device frames in the store images are used under the Apple Design Resources license. Follow Apple's marketing guidelines: https://developer.apple.com/app-store/marketing/guidelines/
