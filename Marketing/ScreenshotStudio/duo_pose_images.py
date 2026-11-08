"""The two iPhone Duo images in the Desk Mode guide (App/Assets.xcassets/DuoClosed, DuoTent), from Apple's own Duo
frames and real Dipwise screens: the phone closed in portrait, and standing as a tent showing Desk Mode.

Run from Marketing/ScreenshotStudio: python duo_pose_images.py /tmp/out
"""
import sys
sys.path.insert(0, '.')
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
import compose as c

out = Path(sys.argv[1])
raw = c.Raw(Path('Raw'))

# 1. Closed, held in portrait: Dipwise's plan on the outer display.
closed, _ = c.Bezel("iphone-duo-outer-portrait").device(raw("duo-outer-lock"), 1500)
pad = 120
canvas = Image.new("RGBA", (closed.width + pad * 2, closed.height + pad * 2), (0, 0, 0, 0))
c.shadowed(canvas, closed, pad, pad - 20, blur=40, offset=30, opacity=120)
canvas.save(out / "duo-closed.png")

# 2. Standing as a tent, seen from a little to the side: the outer display in landscape showing Desk Mode, leaning
#    back, with the other half behind it, the hinge along the top, and its shadow on the desk.
front, _ = c.Bezel("iphone-duo-outer-landscape", upside_down=True).device(raw("desk-mode"), 1100)
w, h = front.size
# Perspective: the far (right) edge a little shorter, the top leaning back.
lean = 0.10
squeeze = 0.06
quad_w, quad_h = w, h
dst = [(0, h * lean * 0.4), (w * (1 - squeeze), h * lean), (w * (1 - squeeze), h * (1 - lean * 0.2)), (0, h)]
coefficients = c.perspective_coefficients([(0, 0), (w, 0), (w, h), (0, h)], dst)
# perspective_coefficients maps output → input points the way PIL wants: (target quad, source rect).
coefficients = c.perspective_coefficients(dst, [(0, 0), (w, 0), (w, h), (0, h)])
tilted = front.transform((w, h), Image.PERSPECTIVE, coefficients, Image.BICUBIC)

margin = 160
depth = round(h * 0.30)
W, H = w + depth + margin * 2, h + margin * 2 + 80
tent = Image.new("RGBA", (W, H), (0, 0, 0, 0))
ox, oy = margin, margin

# The desk shadow under both halves.
shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
ImageDraw.Draw(shadow).ellipse((ox - 40, oy + h - 40, ox + w + depth + 20, oy + h + 70), fill=(0, 0, 0, 150))
tent.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(40)))

# The tent is hollow: from this side only the back half's edge shows, a titanium slab as thick as the phone,
# running from the hinge at the top corner down to the desk.
top_corner = (ox + w * (1 - squeeze) - 28, oy + h * lean + 18)
back_foot = (ox + w * (1 - squeeze) + depth, oy + h * (1 - lean * 0.2) - 10)
thickness = h * 0.055
side = Image.new("RGBA", (W, H), (0, 0, 0, 0))
sd = ImageDraw.Draw(side)
# The slab: its outer face (lit) and its inner face (in shadow), meeting along the slanted edge.
outer = [top_corner, (top_corner[0] + thickness * 0.9, top_corner[1] - thickness * 0.35), (back_foot[0] + thickness * 0.9, back_foot[1] - thickness * 0.2), back_foot]
sd.polygon(outer, fill=(178, 181, 188, 255))
inner = [top_corner, back_foot, (back_foot[0] - thickness * 0.5, back_foot[1] + 4), (top_corner[0] - 4, top_corner[1] + thickness * 0.4)]
sd.polygon(inner, fill=(92, 95, 102, 255))
sd.line([top_corner, back_foot], fill=(232, 234, 238, 255), width=4)
side = side.filter(ImageFilter.GaussianBlur(0.8))
tent.alpha_composite(side)
tent.alpha_composite(tilted, (ox, oy))
tent.save(out / "duo-tent.png")
print(closed.size, tent.size)
