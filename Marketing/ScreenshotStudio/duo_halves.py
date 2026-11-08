"""The two halves of iPhone Duo for the Desk Mode guide's 3D animation (App/Assets.xcassets/DuoFront, DuoBack):
the outer display half from Apple's own Duo frame with Dipwise's Desk Mode on it, and the back half's titanium back,
cut to exactly the same outline.

Run from Marketing/ScreenshotStudio: python duo_halves.py ../../App/Assets.xcassets
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

import compose as c

out = Path(sys.argv[1])
raw = c.Raw(Path("Raw"))
front, _ = c.Bezel("iphone-duo-outer-landscape", upside_down=True).device(raw("desk-mode"), 900)

# The back: the same outline, in titanium, lit from above, with a soft rim and the Apple-style camera plateau.
alpha = front.getchannel("A")
w, h = front.size
metal = Image.new("RGBA", (w, h))
for y in range(h):
    t = y / h
    shade = round(212 - 50 * t)
    ImageDraw.Draw(metal).line([(0, y), (w, y)], fill=(shade, shade, min(255, shade + 6), 255))
glass = Image.new("RGBA", (w, h), (0, 0, 0, 0))
inset = round(h * 0.035)
ImageDraw.Draw(glass).rounded_rectangle((inset, inset, w - inset, h - inset), radius=round(h * 0.09), fill=(186, 188, 196, 255))
metal.alpha_composite(glass)
camera = Image.new("RGBA", (w, h), (0, 0, 0, 0))
cd = ImageDraw.Draw(camera)
r = round(h * 0.07)
cx, cy = round(w * 0.1), round(h * 0.2)
cd.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(24, 25, 28, 255), outline=(150, 152, 158, 255), width=4)
cd.ellipse((cx - r * 0.45, cy - r * 0.45, cx + r * 0.45, cy + r * 0.45), fill=(10, 12, 20, 255))
metal.alpha_composite(camera)
metal.putalpha(alpha)

for name, image in (("DuoFront", front), ("DuoBack", metal)):
    folder = out / f"{name}.imageset"
    folder.mkdir(parents=True, exist_ok=True)
    image.save(folder / f"{name.lower()}@3x.png", optimize=True)
    (folder / "Contents.json").write_text("""{
  "images" : [
    { "idiom" : "universal", "scale" : "1x" },
    { "idiom" : "universal", "scale" : "2x" },
    { "filename" : "%s@3x.png", "idiom" : "universal", "scale" : "3x" }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
""" % name.lower())
print(front.size)
