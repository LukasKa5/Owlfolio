# Owlfolio social kit

One look everywhere: the app icon as the hero, the App Store screenshots' forest with the whole day in every image (the sun over a teal day on the left, dusk glowing over the trees in the middle, the moon and stars on the right), and the app's mint price line running through it. The line people remember is **Your stock-watching owl.** Someone who sees a post, then the App Store page, then the Home Screen icon recognises the same app each time.

Regenerate everything with:

```
python3 Marketing/ScreenshotStudio/social_kit.py Marketing/ScreenshotStudio/Raw Marketing/Social/Owlfolio
```

## What's here

| Folder | File | Size | Use |
|---|---|---|---|
| `carousel/` | `01`–`07` | 1080 × 1350 | Instagram and LinkedIn carousel. Drawn as one panorama: one day runs across the swipe (sun on the cover, sunset in the middle, moon on the last slide), and the forest and the price line run on across every seam; dip into the buy zone on slide 3 where the alert fires, and climb to the App Store button on slide 7. Post all seven, in order. |
| `stories/` | `launch` | 1080 × 1920 | Launch story. Put the link sticker under the white button. |
| | `how-it-works` | 1080 × 1920 | Three steps and the alert you get. |
| | `reel-cover` | 1080 × 1920 | Cover for Reels, TikTok and Shorts. Reads in the grid's 3:4 crop. |
| `posts/` | `launch-square` | 1080 × 1080 | Launch post for Instagram, Facebook and Threads. |
| | `launch-landscape` | 1600 × 900 | Launch post for X, LinkedIn and Threads. |
| | `pinterest-pin` | 1000 × 1500 | Pinterest pin |
| | `youtube-thumbnail` | 1280 × 720 | YouTube video thumbnail |
| | `link-preview` | 1200 × 630 | The image shown when your website or App Store link is shared (Open Graph, iMessage, Slack, Facebook, LinkedIn) |
| `profile/` | `profile-picture` | 1080 × 1080 | The app icon itself. Use it on every network; Dippy's eyes and beak stay whole in circle crops. |
| | `x-header-en/de` | 1500 × 500 | X header |
| | `linkedin-banner-en/de` | 1584 × 396 | LinkedIn banner |
| | `facebook-cover-en/de` | 1640 × 624 | Facebook cover |
| | `youtube-banner-en/de` | 2560 × 1440 | YouTube banner (everything important inside the area every device shows) |
| `highlights/` | `owlfolio`, `alerts`, `flock`, `tips`, `new` | 1080 × 1920 | Instagram story highlight covers |

All text sits inside each network's safe area: clear of the profile picture on banners, of the top bar and reply field on stories, and of the grid crop on covers.

## Handle and bios

Use one handle everywhere: **@owlfolio**, or **@owlfolio.app** where it's taken. Bios are written without emoji, in the app's voice.

- **Instagram / Threads** (150): `Dippy watches your stocks so you don't have to. Set a buy zone, get a tap when it dips. iPhone, iPad, Watch and Mac. Not financial advice.`
- **TikTok** (80): `Your stock-watching owl. Set a buy zone, get a tap when it dips. Not financial advice.`
- **X** (160): `The stock-watching owl for iPhone, iPad, Apple Watch and Mac. Set your buy zone and Dippy taps you when it dips. Made in Munich. Not financial advice.`
- **German** (Instagram): `Dippy passt auf deine Aktien auf. Kaufzone festlegen, Bescheid bekommen, wenn's so weit ist. iPhone, iPad, Watch und Mac. Keine Anlageberatung.`

Link in bio: the App Store link with a campaign token per network (App Store Connect › Analytics › Campaigns), so you see which network brings downloads.

## Captions

**Carousel**
> Meet Owlfolio. Tell it where you'd buy, and Dippy keeps watch, day and night. When the price dips into your zone, you get the tap. No charts to stare at, no login, works with any broker.
> Free on the App Store, link in bio. Not financial advice.

**Launch post**
> Owlfolio is here. A calm stock tracker with an owl who watches your buy zones, so you can stop refreshing. iPhone, iPad, Apple Watch and Mac.

**German carousel**
> Das ist Owlfolio. Sag, wo du kaufen würdest, und Dippy passt auf, Tag und Nacht. Fällt der Kurs in deine Zone, bekommst du Bescheid. Kostenlos im App Store, Link in der Bio. Keine Anlageberatung.

## Rules that keep it looking designed

- The icon is always shown in its rounded square, never cropped, recoloured or stretched.
- Mint marks only the one idea that matters in a line of text, as in the app.
- One headline per image, the app's rounded font, no emoji, no stock photos.
- Numbers come from the app's real screens, the same ones the App Store screenshots use.
- Every post ends at the App Store, with "Not financial advice" in the caption.
