"""The Owlfolio icon: Dippy sitting in the bottom of a dip, the line rising to its live dot, on the header's night navy
with its faint lines. Drawn on a grid so it holds together from the App Store down to Settings:
  - Dippy's body is centered a little left of the middle, balanced by the line rising on the right.
  - The dot stays inside Apple's safe area, well clear of the corner.
  - The dip curves smoothly under his feet; the line keeps one weight, with a soft glow.

Run:  python3 Marketing/ScreenshotStudio/icon_final.py Marketing/ScreenshotStudio/Raw Marketing/Concepts/IconFinal
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw

import compose as C
import icon_concepts as IC

S = 1024
NAVY = [(0, (24, 50, 80)), (0.55, (14, 32, 54)), (1, (8, 18, 34))]


def background():
    image = C.vertical_gradient((S, S), NAVY)
    lines = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(lines)
    for i in range(1, 6):
        y = S * 0.165 * i
        d.line([(0, y), (S, y)], fill=(160, 210, 230, 22), width=3)
    image.alpha_composite(lines)
    return image


def icon(raw, owl_height, owl_x, feet_y, line, width=44):
    """`line` runs from the left edge into the dip and up to the dot; Dippy's feet rest on its floor."""
    image = background()
    IC.chart(image, line, width=width)
    owl = C.owl_image(raw, "idle", owl_height)
    image.alpha_composite(owl, (round(owl_x - owl.width / 2), round(feet_y - owl.height * 0.985)))
    return image.convert("RGB")


VARIANTS = {
    # The original idea, in proportion: whole Dippy, sitting in the dip.
    "A-perched": dict(owl_height=640, owl_x=466, feet_y=800, line=[
        (-40, 390), (90, 510), (200, 680), (300, 782), (400, 810), (530, 810), (640, 770),
        (725, 630), (790, 445), (835, 300), (858, 230)]),
    # Closer: Dippy bigger, eyes and beak first; the dip still visible under his feet, clear of the corners.
    "B-closer": dict(owl_height=760, owl_x=470, feet_y=900, line=[
        (-40, 520), (40, 650), (110, 810), (200, 905), (470, 918), (740, 905), (820, 820),
        (850, 620), (866, 420), (874, 230)]),
    # Closest: his face large, eyes and beak big; the line comes in low on the left, passes behind him and climbs
    # past his shoulder to the dot.
    "C-face": dict(owl_height=980, owl_x=440, feet_y=1180, line=[
        (-40, 760), (120, 905), (440, 960), (780, 900), (860, 700), (885, 470), (895, 230)]),
}


def rounded(image, size):
    image = image.resize((size, size), Image.LANCZOS).convert("RGBA")
    mask = Image.new("L", (size * 4, size * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size * 4, size * 4), radius=size * 4 * 0.2237, fill=255)
    image.putalpha(mask.resize((size, size), Image.LANCZOS))
    return image


def main(raw, out):
    out.mkdir(parents=True, exist_ok=True)
    made = []
    for name, spec in VARIANTS.items():
        image = icon(raw, **spec)
        image.save(out / f"{name}.png")
        made.append((name, image))
    current = Image.open(Path(__file__).resolve().parents[2] / "App/Assets.xcassets/AppIcon.appiconset/Icon.png").convert("RGB")
    items = [("Today", current)] + made
    col = 380
    sheet = Image.new("RGB", (col * len(items), 640), (242, 242, 247))
    dark = Image.new("RGB", (col * len(items), 200), (18, 18, 22))
    sheet.paste(dark, (0, 440))
    d = ImageDraw.Draw(sheet)
    for i, (name, image) in enumerate(items):
        cx = i * col + col // 2
        big = rounded(image, 300)
        sheet.paste(big, (cx - 150, 30), big)
        d.text((cx, 350), name, font=C.font(C.ROUNDED, 32, "Bold"), fill=(0, 0, 0), anchor="ma")
        for sz, dx in [(120, -110), (60, 20), (40, 100)]:
            t = rounded(image, sz)
            sheet.paste(t, (cx + dx - 20, 470 + (120 - sz) // 2), t)
    sheet.save(out / "icons.png")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
