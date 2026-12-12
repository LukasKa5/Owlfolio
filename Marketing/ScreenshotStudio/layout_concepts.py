"""Ten layouts for the App Store images, all on Dippy's Chest: bigger devices, one idea per image, nothing extra.
The same six stories (portfolio, plan, alert, odds, market, crowd) are told ten different ways, from Apple's own
product-page scale to a magnifier shaped like Dippy's eye.

Run:  python3 Marketing/ScreenshotStudio/layout_concepts.py Marketing/ScreenshotStudio/Raw Marketing [keys...]
Writes Marketing/Concepts/Layouts/<key>/01-06.png, <key>.png (a strip) and overview.png.
"""

import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

import compose as C
import concepts as K
import final_cards as FC
import store_final as F
import world_concepts as WC

W, H = F.W, F.H
NAVY, GREEN, MINT, AMBER = WC.NAVY, WC.GREEN, WC.MINT, WC.AMBER
GREY = (98, 112, 130)
BEZEL = C.Bezel("iphone-18-pro-max")


class Story:
    def __init__(self, head, screen, wide, moment, number, label, say, back, pose, focus):
        self.head, self.screen, self.wide, self.focus, self.moment = head, screen, wide, focus, moment
        self.number, self.label, self.say, self.back, self.pose = number, label, say, back, pose


STORIES = [
    Story("Track your\n*portfolio.*", "iphone-home", (40, 560, 1280, 1500), "home-hero", "+17.7%", "this year",
          "You're up 17.7%!", "new/portfolio", "look-down-left", (50, 600, 900, 900)),
    Story("Tell me where\nyou'd *buy.*", "new/stockplan", (44, 600, 1276, 1000), "plan", "$206", "your buy price",
          "I'll watch $206.", "new/zones", "look-down", (360, 640, 920, 880)),
    Story("I'll *alert* you.", "scene-lock", (42, 701, 1278, 938), "alert", "28", "kinds of alerts",
          "NVDA is in your zone!", "new/alerts", "look-down-left", (50, 705, 820, 935)),
    Story("See the odds\n*before you buy.*", "new/odds", (30, 1575, 1290, 1860), "odds-chart", "65%", "chance in 30 days",
          "65% chance!", "new/stock", "look-down", (60, 1580, 660, 1900)),
    Story("Are you beating\nthe *market?*", "iphone-matchup", (20, 375, 1300, 1080), "matchup", "+41.4", "points ahead",
          "You're ahead!", "new/income", "look-down-left", (100, 540, 900, 760)),
    Story("Is the crowd\n*scared or greedy?*", "iphone-flock", (30, 1660, 1300, 2300), "fear", "53", "neutral today",
          "The flock is calm.", "new/crowd", "look-down", (90, 1960, 760, 2220)),
]

MOMENTS = {"odds-chart": ("new/odds", (36, 362, 1284, 1250)), "fear": ("iphone-flock", (30, 1660, 1300, 2300))}


class Kit:
    def __init__(self, raw):
        self.raw = Path(raw)
        self.k = F.Kit(raw)
        self.bg = WC.chest(W, H, 1.0, W)

    def screen(self, name):
        return self.k.screen(name)

    def phone(self, name, height):
        """The phone and a function mapping a point on the 1320-wide screen to a point on the phone."""
        device, k = BEZEL.device(self.screen(name), height)
        left, top, right, bottom = BEZEL.box
        s = (right - left) * k / 1320
        return device, (lambda x, y: (left * k + x * s, top * k + y * s)), s

    def moment(self, story, width):
        if story.moment == "alert":
            # The lock screen's three notifications together, wallpaper and all.
            return K.piece(self.screen("scene-lock"), (30, 690, 1290, 1300), width, radius=round(64 * width / 1260))
        if story.moment in MOMENTS:
            name, box = MOMENTS[story.moment]
            return K.piece(self.screen(name), box, width, radius=round(58 * width / 1280))
        return FC.card(story.moment, width)

    def piece(self, story, width):
        return K.piece(self.screen(story.screen), story.wide, width, radius=round(58 * width / 1236))

    def owl(self, pose, height):
        return C.owl_image(self.raw, pose, height)


# --- Drawing helpers ------------------------------------------------------------------------------------------

def headline(c, text, top=200, size=170):
    white, mint = C.WHITE, C.MINT
    C.WHITE, C.MINT = NAVY, GREEN
    try:
        return C.title(c, 0, W, text, top, size)
    finally:
        C.WHITE, C.MINT = white, mint


def left_headline(c, text, x, top, size):
    d = ImageDraw.Draw(c)
    f = C.font(C.ROUNDED, size, "Bold")
    y = top
    for line in text.split("\n"):
        parts = line.split("*")
        px = x
        for n, part in enumerate(parts):
            d.text((px, y), part, font=f, fill=GREEN if n % 2 else NAVY)
            px += d.textlength(part, font=f)
        y += round(size * 1.06)
    return y


def put(c, layer, x, y, blur=60, offset=36, opacity=95):
    C.shadowed(c, layer, round(x), round(y), blur=blur, offset=offset, opacity=opacity)


def perch(c, kit, pose, x_center, edge_y, height=300):
    """Dippy standing on an edge: his feet a little into it."""
    owl = kit.owl(pose, height)
    c.alpha_composite(owl, (round(x_center - owl.width / 2), round(edge_y - owl.height * 0.96)))


def text_center(c, text, y, size, color, weight="Heavy"):
    d = ImageDraw.Draw(c)
    f = C.font(C.ROUNDED, size, weight)
    while d.textlength(text, font=f) > W - 120:
        size -= 6
        f = C.font(C.ROUNDED, size, weight)
    d.text((W / 2, y), text, font=f, fill=color, anchor="mt")
    return y + size


def rounded_shadow_piece(c, piece, x, y, lift=1.0):
    put(c, piece, x, y, blur=round(50 * lift), offset=round(40 * lift), opacity=round(90 + 30 * lift))


# --- 1 · Hero Scale -------------------------------------------------------------------------------------------

def hero_scale(c, kit, s, i):
    """Apple's own product pages: a short headline and the phone as big as the image allows, straight on, nothing
    else. No pills, no tilt; Dippy stands on top of the phone."""
    end = headline(c, s.head)
    top = end + 330
    phone, _, _ = kit.phone(s.screen, H - top - 60)
    x = (W - phone.width) / 2
    put(c, phone, x, top)
    perch(c, kit, s.pose, x + phone.width * (0.74 if i % 2 == 0 else 0.26), top + 22)


# --- 2 · Rising -----------------------------------------------------------------------------------------------

def rising(c, kit, s, i):
    """The phone is bigger than the image: it rises from the bottom edge, nearly full width, so the screen's top
    half (where the point of each screen is) is life-size. Calm, confident, like an iPhone launch film."""
    end = headline(c, s.head)
    phone, _, _ = kit.phone(s.screen, 2650)
    top = end + 120
    x = (W - phone.width) / 2
    put(c, phone, x, top)


# --- 3 · Dippy's Eye ------------------------------------------------------------------------------------------

def loupe(c, kit, s, i):
    """A magnifier shaped like Dippy's eye (navy rim, amber iris ring) lifts the one thing that matters off the
    screen and shows it twice as big. Everything else on the phone can stay small."""
    end = headline(c, s.head)
    top = end + 120
    phone, at, scale = kit.phone(s.screen, H - top - 90)
    x = (W - phone.width) / 2 - 60
    put(c, phone, x, top)
    fx0, fy0, fx1, fy1 = s.focus
    cx, cy = at((fx0 + fx1) / 2, (fy0 + fy1) / 2)
    cx, cy = x + cx, top + cy
    r = 330
    # Right over the spot it enlarges, like a real magnifier, kept inside the image.
    lx, ly = min(max(cx, r + 70), W - r - 70), min(cy, H - r - 120)
    # The lens shows just the focus area, filling it: well over twice its size on the phone.
    span = max(fx1 - fx0, fy1 - fy0) * 1.08
    sx, sy = (fx0 + fx1) / 2, (fy0 + fy1) / 2
    content = kit.screen(s.screen).crop((round(sx - span / 2), round(sy - span / 2), round(sx + span / 2), round(sy + span / 2)))
    content = content.resize((2 * r, 2 * r), Image.LANCZOS).convert("RGBA")
    mask = Image.new("L", (8 * r, 8 * r), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, 8 * r - 1, 8 * r - 1), fill=255)
    content.putalpha(mask.resize((2 * r, 2 * r), Image.LANCZOS))
    rim = 34
    lens = Image.new("RGBA", (2 * r + 2 * rim, 2 * r + 2 * rim), (0, 0, 0, 0))
    big = Image.new("RGBA", (lens.width * 4, lens.height * 4), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    d.ellipse((0, 0, big.width - 1, big.height - 1), fill=(18, 30, 48, 255))
    d.ellipse((rim * 4 - 40, rim * 4 - 40, big.width - rim * 4 + 40, big.height - rim * 4 + 40), fill=AMBER + (255,))
    lens.alpha_composite(big.resize(lens.size, Image.LANCZOS))
    lens.alpha_composite(content, (rim, rim))
    glint = Image.new("RGBA", lens.size, (0, 0, 0, 0))
    ImageDraw.Draw(glint).ellipse((rim + r * 0.32, rim + r * 0.22, rim + r * 0.32 + 70, rim + r * 0.22 + 70), fill=(255, 255, 255, 220))
    lens.alpha_composite(glint)
    put(c, lens, lx - lens.width / 2, ly - lens.height / 2, blur=50, offset=34, opacity=130)


# --- 4 · Just the Moment --------------------------------------------------------------------------------------

def just_the_moment(c, kit, s, i):
    """No phone at all: only the one card that tells the story, cut from the real app and shown huge, nearly
    full width, with Dippy sitting on it. The odds show only the chart; the crowd only its mood."""
    end = headline(c, s.head)
    card = kit.moment(s, W - 120)
    room_top, room_bottom = end + 360, H - 140
    if card.height > room_bottom - room_top:
        k = (room_bottom - room_top) / card.height
        card = card.resize((round(card.width * k), round(card.height * k)), Image.LANCZOS)
    x = (W - card.width) / 2
    y = room_top + (room_bottom - room_top - card.height) * 0.4
    turned = K.rotated(card, -2 if i % 2 else 2)
    put(c, turned, x - (turned.width - card.width) / 2, y - (turned.height - card.height) / 2, blur=70, offset=50, opacity=110)
    perch(c, kit, s.pose, x + card.width * (0.78 if i % 2 == 0 else 0.22), y + 26, 380)


# --- 5 · Big Number -------------------------------------------------------------------------------------------

def big_number(c, kit, s, i):
    """The number is the headline: one huge figure in green with a small line under it, and the phone rising
    from the bottom to prove it. Readable from across the room, and in the search results."""
    y = text_center(c, s.number, 230, 470, GREEN)
    y = text_center(c, s.label, y + 40, 96, NAVY, "Bold")
    phone, _, _ = kit.phone(s.screen, 2300)
    top = y + 300
    put(c, phone, (W - phone.width) / 2, top)
    perch(c, kit, s.pose, (W - phone.width) / 2 + phone.width * 0.74, top + 22)


# --- 6 · Editorial --------------------------------------------------------------------------------------------

def editorial(c, kit, s, i):
    """Like a story in the App Store's Today tab: the headline set left, big, with a quiet line under it; the
    phone huge and cut by the right edge; Dippy standing in the corner, looking up at it."""
    end = left_headline(c, s.head.replace("\n", " \n") if "\n" in s.head else s.head, 110, 230, 150)
    d = ImageDraw.Draw(c)
    d.text((114, end + 24), s.say.replace("!", ".") if i != 2 else "The moment it happens.", font=C.font(C.ROUNDED, 76, "Semibold"), fill=GREY)
    phone, _, _ = kit.phone(s.screen, 2350)
    top = end + 200
    x = W - phone.width * 0.78
    put(c, phone, x, top)
    owl = kit.owl("look-right" if s.pose != "look-down" else "look-up", 520)
    c.alpha_composite(owl, (40, H - owl.height - 40))


# --- 7 · Depth Pair -------------------------------------------------------------------------------------------

def depth_pair(c, kit, s, i):
    """Two phones, one behind the other, Apple's classic: the story's screen big in front, a related screen
    turned behind it for depth. Bigger than one tilted phone, and it shows there's more inside."""
    end = headline(c, s.head)
    top = end + 330
    back, _, _ = kit.phone(s.back, 1900)
    back = K.rotated(back, 7 if i % 2 == 0 else -7)
    bx = 30 if i % 2 == 0 else W - back.width - 30
    put(c, back, bx, top + 60, opacity=70)
    front, _, _ = kit.phone(s.screen, H - top - 70)
    front = K.rotated(front, -3 if i % 2 == 0 else 3)
    fx = W - front.width - 10 if i % 2 == 0 else 10
    put(c, front, fx, top - 20, blur=70, offset=44, opacity=120)
    perch(c, kit, s.pose, fx + front.width * 0.5, top + 30)


# --- 8 · Dippy Says -------------------------------------------------------------------------------------------

def dippy_says(c, kit, s, i):
    """Dippy is the guide: big at the bottom corner, telling you the point in a speech bubble, the phone large
    beside him. The character is the brand; this makes every image feel like him talking to you."""
    end = headline(c, s.head)
    top = end + 150
    phone, _, _ = kit.phone(s.screen, H - top - 70)
    phone = K.rotated(phone, 3 if i % 2 == 0 else -3)
    px = W - phone.width + 40 if i % 2 == 0 else -40
    put(c, phone, px, top)
    owl = kit.owl("wave" if i == 0 else ("surprise" if i == 2 else "idle"), 760)
    ox = -60 if i % 2 == 0 else W - owl.width + 60
    c.alpha_composite(owl, (ox, H - owl.height + 40))
    f = C.font(C.ROUNDED, 88, "Heavy")
    d = ImageDraw.Draw(c)
    tw = d.textlength(s.say, font=f)
    bw, bh = min(W - 120, tw + 130), 180
    bx = 60 if i % 2 == 0 else W - bw - 60
    by = H - owl.height - bh - 10
    bubble = Image.new("RGBA", (round(bw) + 4, bh + 60), (0, 0, 0, 0))
    bd = ImageDraw.Draw(bubble)
    bd.rounded_rectangle((0, 0, bw, bh), radius=75, fill=(255, 255, 255, 255))
    tail_x = 150 if i % 2 == 0 else bw - 150
    bd.polygon([(tail_x - 40, bh - 4), (tail_x + 40, bh - 4), (tail_x + (-30 if i % 2 else 30), bh + 56)], fill=(255, 255, 255, 255))
    bd.text((65, bh / 2), s.say, font=f, fill=NAVY, anchor="lm")
    put(c, bubble, bx, by, blur=30, offset=16, opacity=70)


# --- 9 · Macro ------------------------------------------------------------------------------------------------

def macro(c, kit, s, i):
    """A close-up, like Apple's macro product shots: the camera moves right into the screen until the one thing
    that matters fills the image, with the phone's edge and corner still in view so you know what you're seeing."""
    end = headline(c, s.head)
    fx0, fy0, fx1, fy1 = s.focus
    # Scale so the focus fills most of the image's width.
    _, _, scale1 = kit.phone(s.screen, 1000)
    k = W * 0.84 / ((fx1 - fx0) * scale1)
    phone, at, scale = kit.phone(s.screen, round(1000 * k))
    fx, fy = at((fx0 + fx1) / 2, (fy0 + fy1) / 2)
    ox = W / 2 - fx
    oy = (end + 150 + H) / 2 - fy
    layer = Image.new("RGBA", c.size, (0, 0, 0, 0))
    C.shadowed(layer, phone, round(ox), round(oy), blur=80, offset=50, opacity=110)
    # The close-up starts under the headline, with a soft edge, as if the page were a window onto the phone.
    clip = end + 110
    a = layer.getchannel("A")
    fade = Image.linear_gradient("L").resize((W, 120))
    mask = Image.new("L", c.size, 0)
    mask.paste(255, (0, clip + 120, W, H))
    mask.paste(fade, (0, clip))
    from PIL import ImageChops
    layer.putalpha(ImageChops.multiply(a, mask))
    c.alpha_composite(layer)


# --- 10 · Lift ------------------------------------------------------------------------------------------------

def lift(c, kit, s, i):
    """The phone, big and a little turned, and the one part that matters lifted out of it toward you, bigger,
    floating on its own shadow. You see the whole app and its point at once."""
    end = headline(c, s.head)
    top = end + 200
    phone, at, scale = kit.phone(s.screen, H - top - 80)
    angle = -4 if i % 2 == 0 else 4
    x = (W - phone.width) / 2
    put(c, K.rotated(phone, angle), x - 60, top)
    fx0, fy0, fx1, fy1 = s.focus
    px, py = at(fx0, fy0)
    piece = kit.piece(s, W - 100)
    piece = K.rotated(piece, angle * 0.5)
    y = top + py - 60
    y = min(y, H - piece.height - 120)
    rounded_shadow_piece(c, piece, (W - piece.width) / 2, y, lift=1.6)


LAYOUTS = [
    ("01-hero-scale", "Hero Scale", hero_scale),
    ("02-rising", "Rising", rising),
    ("03-dippys-eye", "Dippy's Eye", loupe),
    ("04-just-the-moment", "Just the Moment", just_the_moment),
    ("05-big-number", "Big Number", big_number),
    ("06-editorial", "Editorial", editorial),
    ("07-depth-pair", "Depth Pair", depth_pair),
    ("08-dippy-says", "Dippy Says", dippy_says),
    ("09-macro", "Macro", macro),
    ("10-lift", "Lift", lift),
]


def render(raw, marketing, keys=None):
    out = marketing / "Concepts" / "Layouts"
    out.mkdir(parents=True, exist_ok=True)
    kit = Kit(raw)
    for key, title, make in LAYOUTS:
        if keys and key not in keys:
            continue
        shots = []
        for i, s in enumerate(STORIES):
            c = kit.bg.copy()
            make(c, kit, s, i)
            shots.append(c.convert("RGB"))
        folder = out / key
        folder.mkdir(exist_ok=True)
        for n, shot in enumerate(shots, 1):
            shot.save(folder / f"{n:02d}.png")
        strip(shots, title, " ".join(make.__doc__.split())).save(out / f"{key}.png")
        print("rendered", key, flush=True)
    overview(out)


def strip(shots, title, blurb, h=900, gap=24):
    w = round(W * h / H)
    sheet = Image.new("RGB", (len(shots) * (w + gap) + gap, h + 160), (242, 242, 247))
    d = ImageDraw.Draw(sheet)
    d.text((gap, 24), title, font=C.font(C.ROUNDED, 60, "Heavy"), fill=(0, 0, 0))
    if len(blurb) > 200:
        blurb = blurb[:blurb.rfind(" ", 0, 196)] + "…"
    d.text((gap, 98), blurb, font=C.font(C.ROUNDED, 26, "Medium"), fill=(90, 90, 100))
    for n, shot in enumerate(shots):
        tile, mask = WC.rounded(shot, w, h, 28)
        sheet.paste(tile, (gap + n * (w + gap), 140), mask)
    return sheet


def overview(out, h=560, gap=14):
    rows = [(n, t, k) for n, (k, t, _) in enumerate(LAYOUTS, 1) if (out / k / "01.png").exists()]
    w = round(W * h / H)
    cell = 6 * (w + gap) + 40
    sheet = Image.new("RGB", (2 * cell + 40, math.ceil(len(rows) / 2) * (h + 80) + 20), (242, 242, 247))
    d = ImageDraw.Draw(sheet)
    for r, (number, title, key) in enumerate(rows):
        ox, oy = 30 + (r % 2) * cell, 20 + (r // 2) * (h + 80)
        d.text((ox, oy), f"{number} · {title}", font=C.font(C.ROUNDED, 36, "Heavy"), fill=(0, 0, 0))
        for n in range(6):
            tile, mask = WC.rounded(Image.open(out / key / f"0{n + 1}.png"), w, h, 18)
            sheet.paste(tile, (ox + n * (w + gap), oy + 52), mask)
    sheet.save(out / "overview.png")


if __name__ == "__main__":
    render(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3:] or None)
