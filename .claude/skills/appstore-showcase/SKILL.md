---
name: appstore-showcase
description: Make or update Owlfolio's App Store images and concepts (iPhone, iPad, Mac, iPhone Duo) from the app's own UI. Use when asked for App Store screenshots, store concepts, marketing images or a new store design.
---

# Owlfolio App Store showcase

Store images are built from the app's **real components**, never from mock drawings, so they always match the app.
Each image has one star (a whole app function) and one accent, on the app's own light background, with Dippy
in a different pose.

## What to show (chosen for paying users)
Order matters: the first three iPhone images decide most downloads.
1. **Buy zone + its alert** (`card-stock` + `note-buy`): the core promise, "Never miss the dip."
2. **Odds** (`card-odds` + `widget-nvda`): Pro's strongest reason to pay; nobody else shows it.
3. **Portfolio** (`card-portfolio` + `widget-portfolio`): what people check every day.
4. iPad: **widgets** (`widget-plans`). Mac: **the Mac window** + alert. Duo: **stand mode** + Fear & Greed.
Never show: onboarding, empty states, paywall, settings, "no login" claims.

## Pipeline
1. Capture raw screens on simulator `DE9FAB64-7BEB-4A13-9507-6D7B803A4F26` with
   `xcrun simctl launch <sim> <bundle> -demoPortfolio -previewPro YES -hasCompletedOnboarding YES -quietOwl -marketingDate 2026-10-13`
   plus a route (`-show dip-scanner|etf-overlap|brief|matchup`, `-openStock NVDA -scrollToOdds`, …) into
   `Marketing/ScreenshotStudio/Raw/store-en` (and `store-de`).
2. Widgets render alone (no Home Screen) through the DEBUG scene
   `-marketingScene widget-solo-<portfolio|nvda|plans|portfolio-large>` (`MarketingHomeScreen.solo`).
   To add a new standalone piece, add a `widget-solo-*` style case there instead of cropping a screenshot.
3. `store_floating.py` is the library: `Pieces.get(key)` cuts cards at their real edges (`card_bounds`, detects the
   card against the screen background), plus `PLATFORMS`, `background`, `headline`, `fit`, `tilt`, `put`, `overview`.
4. `store_showcase.py` holds the 10 layouts and `STORIES` (headline, star, accent per platform). Run from
   `Marketing/ScreenshotStudio`: `python3 store_showcase.py Raw ..` → `Marketing/Concepts/Showcase/<nn-key>/` + `overview.png`.

## Rules (the user's)
- Elements big and whole; the star fills most of the canvas. On Mac (2880×1800) the window is the hero (`MAC_AREA`),
  never a thumbnail; accents are drawn on top so nothing is hidden.
- Importance sets size: the Mac window big, the alert smaller. Alerts are never just stacked.
- Dippy in a different pose per concept (`p.owl(pose, height)`).
- Nothing may overlap the headline. Check the Mac row of the overview every time.
- Sizes: iPhone 1320×2868, iPad 2064×2752, Mac 2880×1800, Duo 2007×2853. Don't resize finished images to fit a group.
- Always view `overview.png` (split into halves) before reporting.

## Sticker sets (the style the user prefers)
`store_stickers.py` draws each set of five iPhone images as ONE wide canvas (`Strip`), then cuts it, so Dippy, lines,
ribbons and shapes cross from one image into the next. Run: `python3 store_stickers.py Raw .. [01-sticker-bomb …]`
→ `Marketing/Concepts/Stickers/<set>/01..05.png`, `strip.png`, `overview.png`.
- Every image in a set gets its own layout; never repeat one composition five times.
- Only Dippy, lines, ribbons, shapes and number stickers may cross a cut. Cards and text never do.
- Nothing runs past the left edge of image 1 or the right edge of image 5.
- Pieces are stickers (white die-cut edge, `sticker()`), tilted a few degrees, never covering a card's key number.

## Scrapbook sets (the user's chosen style, Dec 2026)
1. Capture today's screens: `Raw/v3/*.png` (iPhone, `-dippyNickname Alex -hideTabBar`, never the user's real name),
   Watch on Apple Watch Ultra sim with `-demoData -watchPage N` / `-watchStock NVDA` → `Raw/watch/`.
2. `python3 Marketing/ScreenshotStudio/pieces_v3.py` cuts every card at its real edges (colour runs + measured corner
   radius) into `Raw/v3/pieces/`. Check `/tmp/pieces.png`; a card must never be cut mid-content (the old Flock crop was).
3. `python3 store_scrapbook.py Raw ../AppStore/Scrapbook [a b c]` → per set: `iphone-6.9` (1320×2868),
   `iphone-6.3` (1206×2622), `mac` (2880×1800), `duo` (2007×2853, Duo-only stories: unfold, desk mode, outer screen),
   `watch` (422×514, clock 10:09). Track your portfolio is always image 1. Dippy is the tour guide on a path along
   the bottom that runs through all ten images (a: footprints, b: numbered stops, c: board-game tiles).
4. Website (`Website/`) shares the look: taped iPhones, Dippy's sticky notes, taped cards; images from `Raw/web`.

## Set A round 2 (the chosen direction) — `store_scrapbook_a2.py`
User feedback that is now law: Dippy never talks (no bubbles, no sticky notes). Tape is solid headline green
(#067D55), 1–2 strips on random corners. Notifications and the 3D Duo get no white sticker edge. No path along the
bottom; instead each cut gets a different link (footprints, price line, paper plane, sparkles, Dippy flying, loop
arrow, feather, hand arrow, tape) placed where neither neighbour's content or Dippy is. Headlines say exactly what
the image shows ("Find the biggest dips", not "today's"). Show what people want from a Parqet-beating tracker and
stock alarm: portfolio, dip alert, buy & sell zones, odds, ETF contents/overlap, vs market, dividends, dips, crowd,
widgets. The Duo tent render is reshaded by `store_scrapbook.tent()`.
