"""The cards the final concepts use, each cut exactly at its edges: a rough box is tightened to where the card's own
color starts against the screen's margin, measured along its middle row and column, then given the app's corner."""
from pathlib import Path
from PIL import Image, ImageDraw
import numpy as np

RAW = Path(__file__).resolve().parent / "Raw"
ROUGH = {
    "home-hero": ("iphone-home", (20, 490, 1300, 2340)),
    "plan": ("new/stockplan", (40, 580, 1280, 1915)),
    "zone-preview": ("new/zones", (40, 515, 1280, 1000)),
    "recommended": ("new/zones", (40, 1080, 1280, 1575)),
    "odds": ("new/odds", (20, 345, 1300, 2300)),
    "matchup": ("iphone-matchup", (20, 375, 1300, 2010)),
    "investors": ("iphone-flock", (30, 515, 1290, 1600)),
    "crowd-dips": ("new/crowd", (40, 570, 1280, 1180)),
    "crowd-conviction": ("new/crowd", (40, 1215, 1280, 1995)),
    "crowd-vote": ("new/crowd", (40, 2035, 1280, 2400)),
    "income-hero": ("new/income", (20, 330, 1300, 830)),
    "income-chart": ("new/income", (40, 990, 1280, 1665)),
    "income-tip": ("new/income", (40, 1760, 1280, 2195)),
    "profile-owl": ("new/profile", (20, 340, 1300, 1275)),
    "streak": ("new/progress", (40, 455, 1280, 1075)),
    "smart-dips": ("new/smart", (40, 395, 1280, 965)),
    "smart-trend": ("new/smart", (40, 1185, 1280, 1760)),
    "smart-momentum": ("new/smart", (40, 1980, 1280, 2545)),
    "watch-summary": ("new/watchlist", (40, 680, 1280, 900)),
    "market": ("new/board", (40, 870, 1280, 1860)),
    "live": ("new/live", (90, 585, 1230, 1015)),
    "alert-amzn": ("new/alerts", (40, 700, 1280, 1720)),
}
RADIUS = 66


def capture(name):
    return Image.open(RAW / f"{name}.png").convert("RGB")


def tight(name, box, threshold=30):
    a = np.asarray(capture(name)).astype(int)
    x0, y0, x1, y1 = box
    mid_y, mid_x = (y0 + y1) // 2, (x0 + x1) // 2
    # Dark cards stand far from the light margin; their soft shadow doesn't, so it's left outside the cut.
    if a[mid_y, mid_x].sum() < 300:
        threshold = 260
    bg_row = a[mid_y, 6]
    row = np.abs(a[mid_y, x0:x1] - bg_row).sum(1) > threshold
    cols = np.where(row)[0]
    bg_col = a[y0, 6]
    col = np.abs(a[y0:y1, mid_x] - a[y0:y1, 6]).sum(1) > threshold
    rows = np.where(col)[0]
    return (x0 + int(cols.min()), y0 + int(rows.min()), x0 + int(cols.max()) + 1, y0 + int(rows.max()) + 1)


def corner_radius(name, box):
    """The card's own corner radius: along the diagonal from its top-left corner, how far the margin color reaches
    before the card begins. A circle of radius r leaves r·(1 − 1/√2) of margin on that diagonal."""
    a = np.asarray(capture(name)).astype(int)
    x0, y0, x1, y1 = box
    bg = a[y0 + (y1 - y0) // 2, 6]
    dark = a[y0 + (y1 - y0) // 2, x0 + (x1 - x0) // 2].sum() < 300
    threshold = 260 if dark else 30
    for t in range(0, 120):
        if np.abs(a[y0 + t, x0 + t] - bg).sum() > threshold:
            return max(40, t / (1 - 2 ** -0.5))
    return RADIUS


def card(key, width):
    name, rough = ROUGH[key]
    box = tight(name, rough)
    radius = corner_radius(name, box)
    # In by a few pixels on every side, past the antialiased edge, so no line of the light margin rides along.
    inset = 4
    box = (box[0] + inset, box[1] + inset, box[2] - inset, box[3] - inset)
    radius = max(20, radius - inset)
    crop = capture(name).crop(box)
    k = width / crop.width
    crop = crop.resize((round(width), round(crop.height * k)), Image.LANCZOS).convert("RGBA")
    # A touch more than measured, so no sliver of the margin survives the antialiased edge.
    r = (radius + 4) * k
    mask = Image.new("L", (crop.width * 4, crop.height * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, crop.width * 4 - 1, crop.height * 4 - 1), radius=r * 4, fill=255)
    crop.putalpha(mask.resize(crop.size, Image.LANCZOS))
    return crop


if __name__ == "__main__":
    tiles = []
    for key in ROUGH:
        name, rough = ROUGH[key]
        print(key, tight(name, rough), round(corner_radius(name, tight(name, rough))))
        tiles.append(card(key, 420))
    cols = 6
    rows = (len(tiles) + cols - 1) // cols
    cell_h = max(t.height for t in tiles) + 20
    sheet = Image.new("RGB", (cols * 440, rows * cell_h), (120, 130, 150))
    for n, t in enumerate(tiles):
        sheet.paste(t, ((n % cols) * 440 + 10, (n // cols) * cell_h + 10), t)
    sheet.save("/tmp/cards.png")
