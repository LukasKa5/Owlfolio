# App Store screenshot concepts

The current set (`preview-Current-Night-Story.png`) stays as it is. These are four alternative directions. Each has five images at 1320 × 2868, made from the same real app screens, so they compare fairly.

Render them again with `python3 ScreenshotStudio/concepts.py ScreenshotStudio/Raw AppStore/Concepts`.

| | Concept | Learned from | Best at | Risk |
|---|---|---|---|---|
| **A** | **Color Pop**: one bold color per image, a tilted phone, the key card lifted straight out of its own place on the screen, Dippy sitting on it | Apple's own iPhone pages, Structured, Things | Standing out in search results: nothing else in Finance looks like this | Loud; it needs the app's calm to come through in the screens |
| **B** | **Big Numbers**: warm paper white, one giant number per image (24/7, $206, 66%, 9:41, +41.6), the phone rising underneath | Flighty (Apple Design Award), Apple Newsroom | Trust and clarity, the "premium tool" feel finance buyers pay for | Less character; Dippy plays a small part |
| **C** | **Dippy's Day**: one day from sunrise to midnight across the set, no phones, Dippy holding the app's real cards | Duolingo, Gentler Streak (Apple Design Award) | Personality, shareability, remembering the brand; the strongest fit for Delight and Fun | Shows less of the full app; best paired with an App Preview video |
| **D** | **Carousel**: one ribbon of screens gliding through the set, the next screen already sliding in across each edge | Halide, Craft, Apple's own feature carousels | Connection: swiping feels like scrolling the app | The closest to the current set; the least surprising |

## Full sets (10 images each)

- **A2 · Color Pop** (`A2-Color-Pop-10`, `preview-A2-Color-Pop-10.png`): the app's own colors (mint, the header's teal, amber, red) at the top of each image, settling into the same navy night and Dippy's forest along the bottom, unbroken across all ten. It covers iPhone, a floating Flock card, iPad, iPhone Duo in Desk Mode and Apple Watch, and ends in the night with the promises and Dippy asleep.
- **C2 · Dippy's Day** (`C2-Dippys-Day-10`, `preview-C2-Dippys-Day-10.png`): the header video's day and night as a set. It uses the video's teal day, long dusk and navy night skies and the same forest recolored the same way, with the sun rising, at noon and setting, the stars coming out, and the full moon. It runs from 7:30 coffee to 23:00 bedtime: buy zone, odds, the flock, the alert, the market, widgets, Desk Mode, the watch and sleep.

- **A3 · Night Pop** (`A3-Night-Pop-10`, `preview-A3-Night-Pop-10.png`): Color Pop on the icon's own navy night and forest, with no colored backgrounds. Every lifted card is cut exactly at its own rounded edge, so nothing around it comes along. Half the images show features without a phone: the odds in the sky, the alert ringing with the watch, the flock's gauge, and floating Home Screen widgets. It opens with "Hi, I'm Dippy." and Dippy sits on the iPad's edge. There's no iPhone Duo.

Render: `python3 ScreenshotStudio/story_sets.py ScreenshotStudio/Raw AppStore/Concepts` (add `--night` for A3 only)

- **E · Editorial** (`E-Editorial-10`, `preview-E-Editorial-10.png`): a clean break from the original layout. The icon's navy with a drifting mint glow instead of the forest; big left-aligned headlines with a small mint label; real devices huge and turned, running off the edges, fanned in a pair or seen in perspective; Dippy enormous at the start and the end. No lenses, no lifted cards, no line. Render: `python3 ScreenshotStudio/editorial.py ScreenshotStudio/Raw AppStore/Concepts`

- **E2 · Editorial Forest** (`E2-Editorial-Forest-10`, `preview-E2-Editorial-Forest-10.png`): the Editorial direction finished: Dippy's forest and the icon's night unbroken across all ten, headlines alone (no labels), one device per image turned gently and never cut, Dippy only on device edges where he covers nothing, the promises once. Render: `python3 ScreenshotStudio/editorial.py ScreenshotStudio/Raw AppStore/Concepts`

- **F · Playful** (`F-Playful-10`, `preview-F-Playful-10.png`): Dippy as a friend, using the seams between images. He peeks over his phone to say hi; a giant Dippy rises from the trees across images 2 and 3, eyes on your buy zone; the real notification is his speech bubble; he gets excited about the odds; he peeks out from behind the phone ("We are! +41.6 points."); a whole flock of owls looks up at the crowd's mood; he flies across the seam from the Home Screen to the iPad; he stands on your watch; he sleeps under the moon. Every screen stays whole. Render: `python3 ScreenshotStudio/playful.py ScreenshotStudio/Raw AppStore/Concepts`

## Recommendation

- **First three images:** use **C · Dippy's Day** for the first image, then **B · Big Numbers** for the next two (66% odds and +41.6 vs the S&P 500). Most people only see the first three in search: Dippy makes them stop, and the numbers make them believe.
- **Test it:** set up a Product Page Optimization test in App Store Connect › Product Page Optimization. Run Current vs A vs C for 2–4 weeks and keep whichever converts more page views into installs. Apple's own tests usually move conversion by 10–30%, which matters more than any single feature on the way to 5,000 paying users.
- **For the Apple Design Award and featuring:** editors look at the app itself, and the screenshots are its first impression. C shows the character; B shows the craft.

Tell me which direction to pick (or a mix) and I'll build it out across iPhone, iPad, iPhone Duo and Mac, in every language.
