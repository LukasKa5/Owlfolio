"""The App Store set in the Hero Scale layout, on Dippy's Chest: nine images, every phone exactly the same size,
straight on, captured without the tab bar (the app's `-hideTabBar`) so each screen's content runs to the bottom,
two-line headlines, and Dippy standing on every phone looking down into it.

The order: the portfolio everyone looks for first, then the promise nobody else makes (the dip, the alert, the
odds), then what Pro unlocks.

Run:  python3 Marketing/ScreenshotStudio/store_hero.py Marketing/ScreenshotStudio/Raw Marketing [en|de]
Reads the screens captured from today's app (Raw/store-en or Raw/store-de, `-quietOwl` so Dippy says nothing) and
writes Marketing/AppStore/HeroScale/<lang>/01-09.png and overview.png.
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

import layout_concepts as L

W, H = L.W, L.H
TOP = 200           # Every headline starts here and has two lines.
SIZE = 156
PHONE_TOP = 900     # So every phone starts at the same height,
PHONE_H = H - PHONE_TOP - 64  # and is the same size.

# headline, screen, which top corner Dippy stands on (0 left .. 1 right; he always looks down into the screen), and
# whether the screen shows Owlfolio Pro. App Review Guideline 2.3.2: screenshots must make clear which featured items
# need a purchase, so those carry the app's own amber PRO pill above the headline. The rest are all free.
SET = [
    ("Track your\n*portfolio.*", "home", 0.74, False),
    ("Never miss\n*the dip.*", "stock", 0.26, False),
    ("I will\n*alert* you.", "lock", 0.74, False),
    ("See the odds\n*before you buy.*", "odds", 0.26, True),      # 90-day odds, wait and range are Pro.
    ("28 smart alerts\n*watch for you.*", "smart", 0.74, True),     # Free has 4 of the 28.
    ("Are you beating\nthe *market?*", "matchup", 0.26, True),
    ("Fear or greed?\n*Ask the crowd.*", "flock", 0.74, False),   # The crowd count, mood and gauge are free.
    ("Plan your\n*passive income.*", "income", 0.26, True),
    ("Right on your\n*Home Screen.*", "home-widgets", 0.74, False),
]
# The same story in German, written for German readers rather than word for word.
HEADLINES_DE = [
    "Dein Depot\n*im Blick.*",
    "Verpasse nie\n*den Dip.*",
    "Ich sage dir\n*Bescheid.*",
    "Erst prüfen,\n*dann kaufen.*",
    "28 Alarme\n*passen auf.*",
    "Schlägst du\nden *Markt?*",
    "Wie tickt\n*der Schwarm?*",
    "Dein passives\n*Einkommen.*",
    "Direkt auf dem\n*Homescreen.*",
]
AMBER = (224, 138, 0)  # BadgeAmber, as on the app's own PRO pills.


def drop_leading_zero(screen):
    """09:41 to 9:41 without painting a patch: the first digit is wiped with each row's own background (taken just
    left of the clock) and the rest of the time slides left by half a digit, so it stays centered."""
    a = np.asarray(screen.convert("RGB"), np.int16).copy()
    x0, x1, y0, y1 = 150, 420, 50, 140
    region = a[y0:y1, x0:x1]
    bg = a[y0:y1, x0 - 30:x0 - 10].mean(1, keepdims=True)
    ink = (np.abs(region - bg).sum(2) > 60).any(0)
    cols = np.flatnonzero(ink)
    if len(cols) == 0:
        return screen
    start = cols[0]
    end = start
    while end + 1 < len(ink) and ink[end + 1]:
        end += 1
    gap = end + 1
    while gap < len(ink) and not ink[gap]:
        gap += 1
    shift = (gap - start) // 2
    plain = np.repeat(bg, x1 - x0, axis=1)
    out = plain.copy()
    rest = region[:, gap:cols[-1] + 1]
    out[:, start + shift:start + shift + rest.shape[1]] = rest
    a[y0:y1, x0:x1] = out
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB")


class Kit(L.Kit):
    """Screens captured with `-hideTabBar`, so every screen runs on to its own bottom with its real content."""

    lang = "en"

    def screen(self, name):
        if name.startswith("clean/") or name.startswith("new/"):
            return drop_leading_zero(Image.open(self.raw / f"{name}.png").convert("RGB"))
        path = self.raw / f"store-{self.lang}" / f"{name}.png"
        if path.exists():
            image = Image.open(path).convert("RGB")
            # A US iPhone shows 9:41; a German one shows 09:41, as captured.
            return drop_leading_zero(image) if self.lang == "en" else image
        return super().screen(name)


def perch_looking_in(c, kit, x_center, edge_y, along, height=300):
    """Dippy on the phone's top corner, eyes down into the screen: looking down-left from the right corner, and the
    same pose mirrored from the left corner."""
    owl = kit.owl("look-down-left", height)
    if along < 0.5:
        owl = owl.transpose(Image.FLIP_LEFT_RIGHT)
    c.alpha_composite(owl, (round(x_center - owl.width / 2), round(edge_y - owl.height * 0.96)))


def pro_pill(c, center_x, y, height=74):
    """The app's PRO badge: heavy rounded capitals on its amber capsule, centered above the headline."""
    d = ImageDraw.Draw(c)
    f = L.C.font(L.C.ROUNDED, round(height * 0.6), "Heavy")
    label, tracking = "PRO", height * 0.06
    widths = [d.textlength(ch, font=f) for ch in label]
    text_w = sum(widths) + tracking * (len(label) - 1)
    w = text_w + height * 1.1
    x0 = center_x - w / 2
    d.rounded_rectangle((x0, y, x0 + w, y + height), radius=height / 2, fill=AMBER)
    x = center_x - text_w / 2
    for ch, cw in zip(label, widths):
        d.text((x, y + height / 2), ch, font=f, fill=L.NAVY, anchor="lm")
        x += cw + tracking


def image(kit, n):
    text, screen, along, pro = SET[n]
    if kit.lang == "de":
        text = HEADLINES_DE[n]
    c = kit.bg.copy()
    if pro:
        pro_pill(c, W / 2, TOP - 112)
    L.headline(c, text, TOP, SIZE)
    phone, _, _ = kit.phone(screen, PHONE_H)
    x = (W - phone.width) / 2
    L.put(c, phone, x, PHONE_TOP)
    perch_looking_in(c, kit, x + phone.width * along, PHONE_TOP + 22, along)
    return c.convert("RGB")


def render(raw, marketing, lang="en"):
    out = marketing / "AppStore" / "HeroScale" / lang
    out.mkdir(parents=True, exist_ok=True)
    kit = Kit(raw)
    kit.lang = lang
    shots = []
    for n in range(len(SET)):
        shot = image(kit, n)
        shot.save(out / f"{n + 1:02d}.png")
        shots.append(shot)
        print("rendered", n + 1, flush=True)
    sheet_h, gap = 900, 24
    w = round(W * sheet_h / H)
    sheet = Image.new("RGB", (len(shots) * (w + gap) + gap, sheet_h + 2 * gap), (242, 242, 247))
    for n, shot in enumerate(shots):
        tile, mask = L.WC.rounded(shot, w, sheet_h, 28)
        sheet.paste(tile, (gap + n * (w + gap), gap), mask)
    sheet.save(out / "overview.png")


if __name__ == "__main__":
    render(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3] if len(sys.argv) > 3 else "en")
