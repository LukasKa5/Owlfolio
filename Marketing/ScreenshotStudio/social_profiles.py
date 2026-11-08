"""Profile pictures and banners for every social network, in Dipwise's night sky with Dippy, at each network's size.

Run from Marketing/ScreenshotStudio: python social_profiles.py Raw ../Social
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw

import compose as c


def sky(size):
    return c.ForestStory(size, 1, round(size[1] * 0.28)).canvas.convert("RGBA")


def avatar(raw_dir, size=1080):
    """Dippy on the icon's navy, centered so circular crops (Instagram, TikTok, X) keep all of him."""
    image = Image.new("RGBA", (size, size), c.NIGHT_MIDDLE + (255,))
    glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((size * 0.12, size * 0.12, size * 0.88, size * 0.88), fill=c.NIGHT_TOP + (255,))
    image.alpha_composite(glow)
    owl = c.owl_image(raw_dir, "idle", round(size * 0.62))
    image.alpha_composite(owl, ((size - owl.width) // 2, round(size * 0.2)))
    return image


def banner(raw_dir, size, title, sub, safe):
    """A wide header: the headline on the left within the network's safe area, Dippy waving on the right."""
    w, h = size
    image = sky(size)
    d = ImageDraw.Draw(image)
    left, top, right, bottom = safe
    owl_height = round((bottom - top) * 0.72)
    owl = c.owl_image(raw_dir, "wave", owl_height)
    text_right = right - owl.width - (right - left) * 0.04
    x = left + (right - left) * 0.04
    # The largest headline that fits beside Dippy.
    size = round(h * 0.16)
    while size > 12:
        head = c.font(c.ROUNDED, size, "Bold")
        small = c.font(c.ROUNDED, round(size * 0.46), "Semibold")
        if max(d.textlength(title.replace("*", ""), font=head), d.textlength(sub, font=small)) <= text_right - x:
            break
        size -= 2
    y = top + (bottom - top) / 2 - size * 0.95
    cx = x
    for i, part in enumerate(title.split("*")):
        d.text((cx, y), part, font=head, fill=c.MINT if i % 2 else c.WHITE)
        cx += d.textlength(part, font=head)
    d.text((x, y + size * 1.3), sub, font=small, fill=(200, 216, 228))
    image.alpha_composite(owl, (round(right - owl.width), round(bottom - owl.height)))
    return image.convert("RGB")


def main(raw_dir, out):
    out.mkdir(parents=True, exist_ok=True)
    avatar(raw_dir).convert("RGB").save(out / "profile-picture-1080.png")
    texts = {
        "en": ("Buy the dip. *With a plan.*", "Your stock-watching owl. No login, no ads, any broker."),
        "de": ("Kauf den Dip. *Mit Plan.*", "Deine Börsen-Eule. Ohne Konto, ohne Werbung, mit jedem Broker."),
    }
    # (name, size, safe area where nothing is covered by the profile picture or cropped on phones)
    networks = [
        ("x-header", (1500, 500), (300, 60, 1440, 440)),
        ("facebook-cover", (1640, 624), (300, 120, 1340, 504)),
        ("linkedin-banner", (1584, 396), (420, 40, 1540, 356)),
        ("youtube-banner", (2560, 1440), (507, 509, 2053, 931)),
    ]
    for language, (title, sub) in texts.items():
        for name, size, safe in networks:
            banner(raw_dir, size, title, sub, safe).save(out / f"{name}-{language}.png")
    # Story highlight covers for Instagram: Dippy's poses on navy, one per topic.
    for pose, name in [("idle", "start"), ("look-down", "alerts"), ("wink", "tips"), ("wave", "flock"), ("surprise", "memes")]:
        cover = Image.new("RGBA", (1080, 1920), c.NIGHT_MIDDLE + (255,))
        owl = c.owl_image(raw_dir, pose, 620)
        cover.alpha_composite(owl, ((1080 - owl.width) // 2, (1920 - owl.height) // 2))
        cover.convert("RGB").save(out / f"highlight-{name}.png")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
