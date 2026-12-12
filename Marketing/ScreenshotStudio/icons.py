"""Owlfolio's doodle icons, one set for everything: the website shows these SVGs inline and the App Store images
render the very same files, so both always match 1:1.

Run:  python3 Marketing/ScreenshotStudio/icons.py   → Marketing/ScreenshotStudio/icons/<name>.svg
"""

import subprocess
import tempfile
from pathlib import Path

from PIL import Image

N = "#0a1b2e"
AMBER, MINT, GREEN, RED, SHINE = "#ffb020", "#2fe6a0", "#067d55", "#e64650", "#fff3c8"

ICONS = {
    "star": f'<path d="M50 10 L58 42 L90 50 L58 58 L50 90 L42 58 L10 50 L42 42 Z" fill="{AMBER}" stroke="{N}" stroke-width="5" stroke-linejoin="round"/>'
            f'<path d="M94 74 L97 87 L110 90 L97 93 L94 106 L91 93 L78 90 L91 87 Z" fill="{MINT}" stroke="{N}" stroke-width="4" stroke-linejoin="round"/>',
    "bell": f'<g fill="none" stroke-linecap="round"><path d="M16 40 Q10 56 16 72" stroke="{N}" stroke-width="10"/><path d="M104 40 Q110 56 104 72" stroke="{N}" stroke-width="10"/>'
            f'<path d="M16 40 Q10 56 16 72" stroke="{AMBER}" stroke-width="5"/><path d="M104 40 Q110 56 104 72" stroke="{AMBER}" stroke-width="5"/></g>'
            f'<path d="M60 16 a20 20 0 0 1 20 20 v14 l14 26 H26 l14 -26 v-14 a20 20 0 0 1 20 -20 Z M52 84 a8 8 0 0 0 16 0 Z" fill="{AMBER}" stroke="{N}" stroke-width="3.5" stroke-linejoin="round"/>'
            f'<path d="M48 30 Q46 40 47 50" fill="none" stroke="{SHINE}" stroke-width="5" stroke-linecap="round"/>',
    "coin": f'<circle cx="60" cy="63" r="44" fill="#d68c14"/><circle cx="60" cy="58" r="44" fill="{AMBER}" stroke="{N}" stroke-width="5"/>'
            f'<circle cx="60" cy="58" r="31" fill="none" stroke="#d68c14" stroke-width="4"/>'
            f'<path d="M71 44 Q66 38 58 38 Q47 38 47 47 Q47 55 60 58 Q73 61 73 69 Q73 78 61 78 Q51 78 46 71 M60 30 V86" fill="none" stroke="{N}" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/>'
            f'<path d="M30 46 A33 33 0 0 1 44 28" fill="none" stroke="{SHINE}" stroke-width="5" stroke-linecap="round"/>',
    "trophy": f'<path d="M32 26 H88 V34 H100 Q104 34 102 48 Q99 62 84 64 Q78 74 66 77 V90 H80 Q84 90 84 96 V102 H36 V96 Q36 90 40 90 H54 V77 Q42 74 36 64 Q21 62 18 48 Q16 34 20 34 H32 Z M32 42 H26 Q28 54 34 56 Z M88 42 H94 Q92 54 86 56 Z" fill="{AMBER}" fill-rule="evenodd" stroke="{N}" stroke-width="3.5" stroke-linejoin="round"/>'
              f'<path d="M44 36 Q42 54 52 64" fill="none" stroke="{SHINE}" stroke-width="5" stroke-linecap="round"/>',
    "pie": f'<circle cx="60" cy="60" r="44" fill="{MINT}" stroke="{N}" stroke-width="6"/>'
           f'<path d="M60 60 L60 16 A44 44 0 0 1 102.5 71.4 Z" fill="{GREEN}" stroke="{N}" stroke-width="6" stroke-linejoin="round"/>'
           f'<path d="M60 60 L102.5 71.4 A44 44 0 0 1 56 103.8 Z" fill="{AMBER}" stroke="{N}" stroke-width="6" stroke-linejoin="round"/>',
    "magnifier": f'<line x1="74" y1="74" x2="104" y2="104" stroke="{N}" stroke-width="14" stroke-linecap="round"/>'
                 f'<circle cx="50" cy="50" r="34" fill="#fff" stroke="{N}" stroke-width="6"/>'
                 f'<path d="M30 42 A22 22 0 0 1 42 30" fill="none" stroke="{MINT}" stroke-width="6" stroke-linecap="round"/>',
    "zone": f'<rect x="12" y="24" width="96" height="72" rx="16" fill="#fff" stroke="{N}" stroke-width="5"/><rect x="20" y="62" width="80" height="16" fill="{MINT}"/>'
            f'<polyline points="24,42 40,54 52,44 68,72 82,56 96,40" fill="none" stroke="{N}" stroke-width="5" stroke-linejoin="round" stroke-linecap="round"/>'
            f'<circle cx="68" cy="72" r="6" fill="{GREEN}" stroke="{N}" stroke-width="3"/>',
    # An uptrend with a short pullback: green, a small red candle that stays inside the move, then a taller green.
    "candles": f'<g stroke="{N}" stroke-width="5"><line x1="30" y1="50" x2="30" y2="104"/><rect x="18" y="58" width="24" height="36" rx="5" fill="{MINT}"/>'
               f'<line x1="60" y1="40" x2="60" y2="80"/><rect x="48" y="48" width="24" height="22" rx="5" fill="#ff6b6b"/>'
               f'<line x1="90" y1="8" x2="90" y2="72"/><rect x="78" y="16" width="24" height="48" rx="5" fill="{MINT}"/></g>',
}

FOLDER = Path(__file__).resolve().parent / "icons"


def svg(name, css_class=None):
    attrs = f' class="{css_class}"' if css_class else ""
    return f'<svg{attrs} viewBox="0 0 120 120" aria-hidden="true">{ICONS[name]}</svg>'


def write():
    FOLDER.mkdir(exist_ok=True)
    for name in ICONS:
        (FOLDER / f"{name}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="120" height="120" viewBox="0 0 120 120">{ICONS[name]}</svg>')


_cache = {}


def render(name, size):
    """The icon as an image, `size` pixels square, from the same SVG the website shows."""
    key = (name, size)
    if key not in _cache:
        write()
        with tempfile.NamedTemporaryFile(suffix=".png") as out:
            subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size), "-o", out.name, str(FOLDER / f"{name}.svg")], check=True)
            _cache[key] = Image.open(out.name).convert("RGBA").copy()
    return _cache[key]


if __name__ == "__main__":
    write()
    print("\n".join(sorted(p.name for p in FOLDER.glob("*.svg"))))
