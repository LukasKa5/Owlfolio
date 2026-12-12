"""Images for the Owlfolio website (Website/), made from the same raw screens and Dippy renders as the App Store
images, so the site and the store look like one thing: framed iPhones, the Mac app, Dippy's poses, the icon and the
link preview.

Run:  python3 Marketing/ScreenshotStudio/website_assets.py Marketing/ScreenshotStudio/Raw Website/assets
"""

import sys
from pathlib import Path

from PIL import Image

import compose as C

# Fresh screens of today's app (Raw/web, captured with -demoPortfolio -marketingDate 2026-10-13 -dippyNickname Alex),
# and Dippy and the intro's Apple Watch rendered by the app itself (-marketingScene web-renders).
PHONES = ["home", "plan", "odds", "alerts"]
OWLS = ["sleep"]
# The feature tiles: the same framed iPhone as every other phone on the page, from the App Store set's screens
# (captured without the tab bar), so the whole site shows one iPhone.
FEATURES = {"smart": "new/smart", "market": "web/feat-market", "income": "web/feat-income", "flock": "web/feat-flock",
            "streak": "web/feat-streak", "widgets": "clean/home-widgets", "scanner": "web/feat-scanner",
            "backtest": "web/feat-backtest"}


def ease(t):
    return t * t * (3 - 2 * t)


def owl_frame(raw, wing=0.0, blink=0, tilt=0.0, width=440):
    """One frame of Dippy: the app's own render with the wing at `wing` (0 to 1.1) or the eyes `blink`/4 closed."""
    name = f"blink-{blink}" if blink else f"wave-{min(22, max(0, round(wing / 0.05))):02d}"
    image = Image.open(raw / "web" / f"{name}.png").convert("RGBA")
    # Room on every side, so the raised wing never touches the edge when he leans.
    padded = Image.new("RGBA", (image.width + 160, image.height + 40), (0, 0, 0, 0))
    padded.alpha_composite(image, (80, 40))
    image = padded
    if tilt:
        # Leans into the wave from his feet, as LivelyOwl does.
        image = image.rotate(tilt, resample=Image.BICUBIC, center=(image.width / 2, image.height * 0.95))
    return image.resize((width, round(image.height * width / image.width)), Image.LANCZOS)


def save_animation(frames, path):
    # Trimmed to the space Dippy actually uses across the whole animation, plus a hair of margin.
    boxes = [f.getbbox() for f, _ in frames]
    box = (max(0, min(b[0] for b in boxes) - 4), max(0, min(b[1] for b in boxes) - 4),
           max(b[2] for b in boxes) + 4, max(b[3] for b in boxes) + 4)
    images = [f.crop(box) for f, _ in frames]
    images[0].save(path.with_suffix(".webp"), "WEBP", save_all=True, append_images=images[1:],
                   duration=[d for _, d in frames], loop=0, quality=70, alpha_quality=70, method=6, minimize_size=True)


def blink_frames(raw, width):
    """A quick blink, as the app's owl does: closing and opening in about a fifth of a second."""
    return [(owl_frame(raw, blink=b, width=width), 30) for b in (1, 2, 4, 4, 2, 1)]


def wave_animation(raw):
    """Dippy's wave from the app (LivelyOwl.wave): the wing lifts, waves three times, settles; then a blink."""
    fps = 1000 / 20
    frames = [(owl_frame(raw), 1400)]
    lift = [ease(i / 6) for i in range(1, 7)]
    frames += [(owl_frame(raw, wing=1.05 * t, tilt=-5 * t), fps) for t in lift]
    for _ in range(3):
        frames += [(owl_frame(raw, wing=1.05 - 0.33 * ease(i / 3), tilt=-5), fps) for i in range(1, 4)]
        frames += [(owl_frame(raw, wing=0.72 + 0.38 * ease(i / 3), tilt=-5), fps) for i in range(1, 4)]
    frames += [(owl_frame(raw, wing=1.1 * (1 - ease(i / 8)), tilt=-5 * (1 - ease(i / 8))), fps) for i in range(1, 9)]
    frames += [(owl_frame(raw), 1800)] + blink_frames(raw, 440) + [(owl_frame(raw), 2200)]
    return frames


def blink_animation(raw):
    """Dippy at rest, blinking every few seconds, sometimes twice."""
    rest = lambda ms: (owl_frame(raw, width=900), ms)
    return [rest(3200)] + blink_frames(raw, 900) + [rest(2600)] + blink_frames(raw, 900) + [rest(140)] + blink_frames(raw, 900)


def clean(image):
    """Clears the nearly invisible haze some renders leave around a device (alpha of 1 or 2 out of 255). On the web a
    drop shadow traces it, and it shows up as a faint square behind the device."""
    if image.mode != "RGBA":
        return image
    alpha = image.getchannel("A").point(lambda a: 0 if a < 10 else a)
    image = image.copy()
    image.putalpha(alpha)
    return image


def save(image, path, quality=86):
    image = clean(image)
    image.save(path.with_suffix(".webp"), "WEBP", quality=quality, method=6)


def main(raw, out):
    out.mkdir(parents=True, exist_ok=True)
    for name in PHONES:
        screen = Image.open(raw / "web" / f"iphone-{name}.png")
        phone, _ = C.iphone(C.fix_iphone_clock(screen), 560)
        save(phone, out / f"phone-{name}")
    from store_hero import drop_leading_zero
    for name, screen in FEATURES.items():
        phone, _ = C.iphone(drop_leading_zero(Image.open(raw / f"{screen}.png")), 560)
        save(phone, out / f"feat-{name}")
    # The alert itself, arriving on an iPhone's Lock Screen.
    lock, _ = C.iphone(Image.open(raw / "web" / "iphone-lock.png"), 560)
    save(lock, out / "phone-lock")
    # The intro's Apple Watch, rendered by the app.
    watch = Image.open(raw / "web" / "watch.png").convert("RGBA")
    # The render has its own soft shadow around the watch; the page casts its own, so only the watch itself is kept,
    # edges still smooth.
    watch.putalpha(watch.getchannel("A").point(lambda a: 0 if a < 150 else min(255, round((a - 150) * 255 / 90))))
    watch = watch.crop(watch.getbbox())
    save(watch.resize((560, round(watch.height * 560 / watch.width)), Image.LANCZOS), out / "watch")
    for pose in OWLS:
        save(C.owl_image(raw, pose, 720), out / f"owl-{pose}", quality=90)
    save_animation(wave_animation(raw), out / "owl-wave")
    save_animation(blink_animation(raw), out / "owl-blink")
    # The Mac app, as a window with the Mac's rounded corners.
    mac = Image.open(raw / "web" / "mac-home.png").convert("RGB")
    mac = mac.resize((1600, round(mac.height * 1600 / mac.width)), Image.LANCZOS)
    window = Image.new("RGBA", mac.size, (0, 0, 0, 0))
    window.paste(mac, (0, 0), C.rounded_mask(mac.size, 26))
    save(window, out / "mac-home")
    icon = Image.open(raw / "app-icon.png").convert("RGBA")
    for size, name in [(512, "icon-512.png"), (180, "apple-touch-icon.png"), (64, "favicon-64.png")]:
        tile = icon.resize((size, size), Image.LANCZOS)
        if name != "apple-touch-icon.png":
            rounded = Image.new("RGBA", tile.size, (0, 0, 0, 0))
            rounded.paste(tile, (0, 0), C.rounded_mask(tile.size, round(size * 0.2237)))
            tile = rounded
        tile.save(out / name)
    # Link previews (Messages, X, Slack): the search image's layout at 1200 x 630.
    wide = Image.open(Path(__file__).resolve().parents[1] / "AppStore/Search/meet-dippy-3840x1646.png").convert("RGB")
    k = 630 / wide.height
    wide = wide.resize((round(wide.width * k), 630), Image.LANCZOS)
    left = (wide.width - 1200) // 2
    wide.crop((left, 0, left + 1200, 630)).save(out / "og-image.jpg", quality=88)


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
