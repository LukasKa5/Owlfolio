"""Cuts the app's cards out of today's captures (Raw/v3) exactly at their own edges, rounded corners included, so a
piece never shows a sliver of the screen behind it or loses its top or bottom.

Each card is found by colour along two columns just inside the card's sides (x 72 and 1248 at 1320 wide), then
grown up and down to its true edge, and given the card's own corner radius, measured from the capture.

Run:  python3 Marketing/ScreenshotStudio/pieces_v3.py   →  Raw/v3/pieces/<name>.png and /tmp/pieces.png
"""

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

RAW = Path(__file__).resolve().parent / "Raw" / "v3"
OUT = RAW / "pieces"


def is_navy(p):
    return p.sum(-1) < 260


def is_white(p):
    return p.min(-1) > 249


def runs(a, test, min_len=80):
    m = test(a[:, 72]) & test(a[:, 1248])
    out, s = [], None
    for y, v in enumerate(list(m) + [False]):
        if v and s is None:
            s = y
        if not v and s is not None:
            if y - s > min_len:
                out.append((s, y))
            s = None
    return out


def grow(a, test, y0, y1):
    """From the run at the card's sides, out to its real top and bottom edges (the corners start lower)."""
    top, bottom = y0, y1
    for x in (200, 660, 1100):
        t = y0
        while t > 0 and test(a[t - 1, x]):
            t -= 1
        b = y1
        while b < len(a) and test(a[b, x]):
            b += 1
        top, bottom = min(top, t), max(bottom, b)
    return top, bottom


def sides(a, test, y):
    xs = np.where(test(a[y]))[0]
    return int(xs.min()), int(xs.max()) + 1


def radius(top, y0):
    """The corner radius that puts the side column (12 px in from the edge) where the capture shows it starts."""
    drop = y0 - top
    best, err = 40, 1e9
    for r in range(16, 120):
        # How far below the top the arc reaches 12 px in from the side.
        d = r - (r * r - (r - 12) ** 2) ** 0.5 if r > 12 else 0
        if abs(d - drop) < err:
            best, err = r, abs(d - drop)
    return best


def cut(name, source, test, index=0, bottom=None, top=None, pad=0, r=None, box=None, drop=None):
    image = Image.open(RAW / f"{source}.png").convert("RGB")
    a = np.asarray(image).astype(int)
    if box:
        left, t, right, b = box
        r = r or 78
    else:
        y0, y1 = runs(a, test)[index]
        t, b = grow(a, test, y0, y1)
        r = r or radius(t, y0)
        left, right = sides(a, test, (y0 + y1) // 2)
    if top is not None:
        t = top
    if bottom is not None:
        b = bottom
    piece = image.crop((left, t, right, b)).convert("RGBA")
    if drop:
        # Rows cut out of the card, top to bottom within the piece, such as a chart that only distracts in a store image.
        y0, y1 = drop
        joined = Image.new("RGBA", (piece.width, piece.height - (y1 - y0)))
        joined.paste(piece.crop((0, 0, piece.width, y0)), (0, 0))
        joined.paste(piece.crop((0, y1, piece.width, piece.height)), (0, y0))
        piece = joined
    mask = Image.new("L", piece.size, 0)
    # Drawn 4× and scaled down, for smooth corners.
    big = Image.new("L", (piece.width * 4, piece.height * 4), 0)
    ImageDraw.Draw(big).rounded_rectangle((0, 0, big.width - 1, big.height - 1), radius=r * 4, fill=255)
    mask = big.resize(piece.size, Image.LANCZOS)
    piece.putalpha(mask)
    OUT.mkdir(parents=True, exist_ok=True)
    piece.save(OUT / f"{name}.png")
    return name, piece.size, r


def main():
    results = [
        cut("portfolio", "home", is_navy),
        cut("stock", "stock", is_navy),
        cut("odds", "odds", is_navy),
        # The dip card, white like the sections around it on the stock's page.
        cut("backtest", "backtest", is_white, box=(63, 580, 1257, 2120)),
        cut("crowd", "flock", is_navy, 0),
        # The whole Fear & Greed card, the second navy card on the Flock tab, with its month of mood bars.
        cut("fear", "fear", is_navy, 1),
        cut("matchup", "matchup", is_navy),
        cut("income", "income", is_navy),
        cut("overlap", "overlap", is_navy),
        cut("plan", "plan", is_white, box=(63, 639, 1257, 1536)),
        cut("scanner", "scanner", is_white, 0, bottom=1840),
        cut("alert-card", "alerts", is_white, 0, bottom=1843, r=78),
        cut("streak", "progress", is_white, 0),
        cut("positions", "portfolio", is_white, box=(63, 1761, 1257, 2555)),
        cut("etf-inside", "etf", is_white, box=(63, 543, 1257, 2564)),
        # How zones are set: the buy zone card with its chart and the two price handles.
        cut("zone-editor", "zonesetup", is_white, box=(63, 832, 1257, 2070)),
    ]
    for r in results:
        print(*r)
    pieces = [Image.open(OUT / f"{n}.png") for n, *_ in results]
    h = 700
    sheet = Image.new("RGB", (sum(round(p.width * h / p.height) + 20 for p in pieces), h), (200, 205, 215))
    x = 0
    for p in pieces:
        q = p.resize((round(p.width * h / p.height), h))
        sheet.paste(q, (x, 0), q)
        x += q.width + 20
    sheet.save("/tmp/pieces.png")


if __name__ == "__main__":
    main()
