# Owlfolio website

A static site: `index.html` (the landing page), `privacy.html`, `support.html`, `styles.css`, `sky.js` (the living sky) and `assets/`. No build
step, no frameworks, no trackers. It works from any static host.

## Try it on your Mac

Double-click `index.html` (or run `open Website/index.html` from the project folder). It opens in your browser just as
it will online.

## Publish on Cloudflare, free, no domain needed

Cloudflare gives every site a free address like `https://owlfolio.pages.dev`.

**In the browser (easiest):**

1. Go to https://dash.cloudflare.com and sign in.
2. In the sidebar choose **Compute (Workers) → Workers & Pages**, then **Create application**.
3. Choose the **Pages** tab, then **Upload your static files** (it may say **Use direct upload**).
4. Name the project `owlfolio` and click **Create project**.
5. Drag the whole `Website` folder from Finder onto the upload area, then click **Deploy site**.
6. Your site is live at the address shown, like `https://owlfolio.pages.dev`. (If `owlfolio` is taken, Cloudflare
   adds a few letters to the name.)

To update it later: open the project in Workers & Pages → **Create deployment** → drag the folder again.

**From Terminal (same result):**

    cd <project folder>
    npx wrangler login
    npx wrangler pages deploy Website --project-name owlfolio

**Then, in App Store Connect** (App Information and the version page):

- Marketing URL: `https://owlfolio.pages.dev/`
- Support URL: `https://owlfolio.pages.dev/support.html`
- Privacy Policy URL: `https://owlfolio.pages.dev/privacy.html`

A domain of your own can be added any time later under the project's **Custom domains** tab.

## Update the images

The iPhone screens are fresh captures of the current app (`Marketing/ScreenshotStudio/Raw/web/iphone-*.png`, taken in
the simulator with `-demoPortfolio -previewPro YES -hasCompletedOnboarding YES -marketingDate 2026-10-13
-dippyNickname Alex`). Dippy's wave and blink and the Apple Watch are rendered by the app itself: run it with
`-marketingScene web-renders` and copy `Documents/web` into `Raw/web`.

The phones, Mac window, Dippy and link preview come from the same raw screens as the App Store images:

    python3 Marketing/ScreenshotStudio/website_assets.py Marketing/ScreenshotStudio/Raw Website/assets

`privacy.html` is made from `Marketing/AppStore/PrivacyPolicy.md`; update both together.

The link preview image in `index.html` (`og:image`, `og:url`) points at `https://owlfolio.pages.dev`; if your
address ends up different, change those two lines to match.
