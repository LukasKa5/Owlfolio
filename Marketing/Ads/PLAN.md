# Marketing plan

## The numbers behind €10,000 a month

These are planning assumptions, not forecasts. Replace them with real data after the first month.

- Yearly plan €49.99 and monthly €6.99, after Apple's 15% and roughly 20% VAT in Europe: about €2.95 and €4.95 a month.
- With 75% yearly and 25% monthly that averages about €3.45 a month per payer, so €10,000 needs about **2,900 active payers**.
- RevenueCat's reports put freemium download-to-paid at about 2.2% by day 35. At that rate 2,900 payers takes about 130,000 downloads, and more once people cancel. That's about 400 to 500 downloads a day for a year.
- At an assumed $3 per install, one payer costs about $136, against about €41 in their first year. **Buying most of the installs loses money.** So growth has to come mostly from free reach, with paid ads kept to the searches that convert best.
- What moves the result most: the download-to-paid rate. Going from 2.2% to 4% cuts the downloads needed nearly in half.

## Where to spend the effort

1. **TikTok, Reels and Shorts, posted organically (main channel).** Dippy is the asset: a character people follow, not an app ad. Post the same video on all three.
2. **App Store search.** Name, keywords, the search image, and featuring nominations. Free and steady.
3. **Apple Ads.** Only exact searches like "stock alert" and "price alert", plus competitor names where allowed. Start at about €10 to €20 a day, send them to a custom product page about alerts, and stop anything that doesn't bring trials.
4. **Reddit and communities.** One honest launch post where the rules allow it, written as the developer. Answer questions, don't advertise.
5. **Spark Ads / boosted posts.** Only put money behind posts that already did well organically. Check TikTok's and Meta's financial-services ad rules first: they may require verification.

## The meme ads (`Videos/memes/en`, `Videos/memes/de`): post these first

Six 13–15 second ads in the format that wins on TikTok and Reels: big text in the first second, a joke every investor knows, fast cuts, sound effects, music, then the real app. There's no narrator, so the German ones sound as natural as the English ones. Made by `ScreenshotStudio/meme_videos.py`.

| Video | The joke | Why it works |
|---|---|---|
| `bought-the-top` | "POV: you finally buy NVIDIA", then "NVIDIA, five minutes later:" (crash), then Dippy: "Who taught you to buy like that?" | Everyone has bought the top once; the POV format is native to TikTok |
| `47-times` | "Me: I invest long-term." / "Also me, opening my broker today:" (counter to 47×), then Dippy: "It moved 0.2%." | Self-irony about checking the app; very shareable |
| `savings-plan` | "The market drops 3%": split screen, my savings plan sleeping calmly vs me panicking | Made for German ETF savers (Sparplan) |
| `job-interview` | Dippy's job interview: "Why should we hire you?" "I watch your stocks so you don't have to." "Weaknesses?" "I sleep when the market is closed." | A mascot with a personality, the way Duolingo's owl made its name |
| `sold-the-bottom` | "Telling Dippy I sold everything at −20%", then a dramatic zoom on his face | The most shared meme format; the joke needs no words |
| `iphone-duo` | "POV: you got the new iPhone Duo", then stand it up like a tent and it becomes your stock ticker | New-device curiosity: people search for apps that use the Duo |

Every scene that shows Dipwise is real app footage. The broker app being refreshed in `47-times` is clearly someone else's app, never Dipwise. Dippy peeks in from the corner whenever the app is on screen.

**Which to run first:**
- **DACH:** `savings-plan`, `bought-the-top`, `job-interview`.
- **Apple fans and new iPhone Duo owners:** `iphone-duo`.
- **Then:** whichever has the best 3-second hold rate gets five more versions with new first lines.

## Learning videos (`memes/*/rsi-explained`, `memes/*/buy-zone-explained`)

"Dippy explains" is the series that grows a following: short, useful and easy to save. Saves and shares tell TikTok and Instagram a video is worth showing to more people. Make one a week:
- What's a buy zone?
- RSI in 15 seconds.
- Golden cross vs death cross.
- What a stop loss really does.
- Why a savings plan and dip buying go together.
- What "52-week low" means.

## How brands like this get big views without paying

What the accounts that grow organically have in common (Duolingo, Finanzfluss, finance meme pages, faceless explainer channels):

1. **A character people recognize in one second.** Duolingo's owl is the brand. Dippy can be the same, but only if he appears in every post, in the same look, reacting to things investors feel.
2. **Volume and consistency.** 1–3 posts a day for months, not one perfect video. Most posts flop, and the algorithm rewards accounts that keep posting.
3. **Three formats, rotating:**
   - **Memes:** relatable pain, like buying the top or checking 47 times. They bring reach.
   - **Learning:** "Dippy explains". It brings saves and followers.
   - **Real moments:** "Dippy caught this dip today". It brings trust and downloads.
4. **Trends and comments.** Use trending sounds and formats within a day or two. Reply to comments with videos. Duolingo grew by being part of the conversation, not by posting ads.
5. **The first second decides.** Text on screen at frame one, a question or a pain, no logo intro.
6. **No hard selling.** The app appears in the last third, as the natural answer to the joke.

**Can it go viral without a real person?** Yes, faceless meme and explainer accounts do. But a human face or voice usually doubles the reach of finance content, and Duolingo's owl became famous through a person in an owl costume. The cheapest way to add that: a Dippy plush or hand puppet filmed with your iPhone, reacting to real charts, or your own face for 2 seconds in "stitch" and "reply" videos. Use the rendered ads here for paid placements and for the meme feed, and add human videos on top.

## Apple Ads for a low cost per tap

Apple Ads charges per tap, and taps are cheapest where few apps bid and the search matches exactly what the app does. What tends to work for small finance apps:

1. **Germany, Austria and Switzerland first.** Far fewer finance apps bid there than in the US, so taps cost less. Start at €5–10 a day.
2. **Exact match only.** Turn off Search Match, so Apple doesn't spend on loosely related searches.
3. **Long, specific German searches:** "kursalarm", "aktien alarm", "kurs alarm app", "aktien benachrichtigung", "dip kaufen", "sparplan nachkaufen", "etf alarm", "dividenden kalender".
4. **Brand protection:** bid on "dipwise". It's cheap and stops competitors taking your name.
5. **Competitor names** (Stock Events, getquin, Parqet, Finanzfluss Copilot) only in a separate campaign, with a capped bid. They're usually expensive.
6. **One custom product page per idea:** "Kursalarm" (first image: the alert), "ETF" (What You Really Own), "iPhone Duo" (Desk Mode). Send each keyword group to its own page; relevance lowers cost and raises conversion.
7. **Judge by cost per trial, not per tap.** Keep anything under about €15 per started trial. Pause the rest after two weeks.
8. **Ratings matter most.** Apple favors apps people tap and download, so ask for a rating after an alert worked (already built in) before scaling the budget.


**How to post them**
- Post natively on TikTok, Reels and Shorts.
- Write the caption as a question, so people comment: "Wer hat auch schon mal das Top gekauft? 🙋".
- If you swap in a trending sound, keep the sound effects quiet in the app's editor; the joke works on the text alone.
- Post one meme ad a day for the first two weeks, then double down on the winner.

## The videos (`Videos/en`, `Videos/de`)

Four ads, each in English and German: 1080 x 1920, 30 fps: 15–22 seconds in English, 21–29 in German. They show real app footage in Apple's iPhone frame, captions that pop word by word with the voice, music that drops under the voice, and an end card. Made by `ScreenshotStudio/ad_videos.py` from the scripts in `ad_scripts.py`. The old cartoon videos with the robot voice are gone.

| Video | Hook | Best for |
|---|---|---|
| `too-late` | "You wanted Nvidia at $110." The stock runs away to $130, then the fix | Ads, Reels, first post |
| `3am` | "It's 3 AM. You're refreshing a stock chart." | TikTok, Reels |
| `savings-plan` | "Your monthly investing runs on autopilot. But what if the market drops 15%?" | DACH first (Sparplan) |
| `everywhere` | "Your stocks, right where you already look": widgets, Lock Screen, Watch, Mac, iPhone Duo | Apple fans, iPhone Duo owners |

**Voices:**
- **English:** Kokoro-82M (Apache 2.0).
- **German:** Chatterbox Multilingual (MIT). Its native accent comes from three sentences by Thorsten Müller (Thorsten-Voice dataset, CC BY 4.0), in `ScreenshotStudio/Voices`.
- **Credit line, if a platform asks:** "German voice based on Thorsten-Voice by Thorsten Müller, CC BY 4.0."
- **Checking:** Whisper listened to every line. Any line it misheard was reworded or recorded again.
- **Name:** German lines spell Dippy "Dippie" for the voice only, so it's pronounced right. The captions still say Dippy.
- **Watermark:** Chatterbox adds an inaudible watermark that marks the audio as AI-made.

**Music:** from Mixkit, under its Stock Music Free License, which allows commercial use without attribution. Read the full license text at mixkit.co/license in a browser before running paid ads.

| Video | Track |
|---|---|
| `too-late` | "Hip Hop 02", Lily J |
| `3am` | "Sweet September", Arulo |
| `savings-plan` | "Coffee or Tea", Michael Ramir C. |
| `everywhere` | "Digital Clouds", Alejandro Magaña |

**Label them as AI voice.** TikTok and Meta ask creators to label realistic AI-generated audio. Turn on "AI-generated content" when posting.

**Your own voice still wins.** For the founder videos in `ContentKit.md`, record yourself. A real person from Munich beats any synthetic voice.

**To change a line:**
1. Edit `ad_scripts.py`.
2. Run `ad_voices.py` again for that ad.
3. Run `ad_videos.py` again.

App footage comes from `Scripts/record_preview.sh <simulator> [de]`.

## Posting

Post daily for the first 30 days, then 3 to 5 a week. Judge each post after 48 hours:

- People who watch past 3 seconds: under about 40% means the hook is wrong, so change the first line and repost.
- Completion, saves and shares tell you which idea to make more of.
- Make ten versions of the winner before trying something new.

Series to make next, each a new "Day" video:

- "Day 413. NVDA moved 0.2%. You checked 12 times."
- "Things I've seen at 3 AM."
- "Rate my buy zone": Dippy reacts to followers' plans, without giving advice.
- "Dippy's outfit for a red day."
- Real alert moments, once there are real users who agree to share them.

## Rules for every post

- Never promise returns, never say a stock will rise, never name a stock as a pick. Show plans and alerts, not tips.
- Keep "Not investment advice." on the end card.
- No "best" or "#1" claims you can't prove.
- Use real app footage. The numbers on screen are demo data, so say so if anyone asks.
- Finance promotion rules differ by country, and some apply to anyone paid to promote. Get advice before paying influencers.

## Measure

- App Store Connect: impressions, product page views, downloads per source and custom product page.
- Subscriptions: trial starts and trial-to-paid.
- One number per week: new paying users.
