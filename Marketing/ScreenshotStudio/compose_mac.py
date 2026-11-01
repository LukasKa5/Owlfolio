#!/usr/bin/env python3
"""Composes the Dipwise Mac App Store screenshots (2880 x 1800) in the same forest at night as the other sets.

The content of every window is a real capture of the Mac app. A window snapshot can't record macOS's glass, so the
sidebar, window frame and menu bar are redrawn here to match. Keep them in line with the app if its sections change.

Captures use the demo portfolio and the sample Flock, like the iPhone set.

Usage: python3 compose_mac.py Marketing/ScreenshotStudio/Raw Marketing/AppStore
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw

import compose as c

W, H = 2880, 1800
SIDEBAR = 289  # pixels wide in the 2360 x 1600 captures
SECTIONS = [("Home", "house"), ("Watchlist", "list-bullet"), ("Alerts", "bell"), ("Flock", "person-3"), ("Settings", "gearshape")]
INK = (28, 34, 44)


def symbol(raw, name, size, color):
    """An SF Symbol rendered by mac_symbols.swift, in one color."""
    image = Image.open(raw / f"symbol-{name}.png").convert("RGBA")
    image = image.crop(image.getbbox())
    scale = size / max(image.size)
    image = image.resize((round(image.width * scale), round(image.height * scale)), Image.LANCZOS)
    tinted = Image.new("RGBA", image.size, color + (255,))
    tinted.putalpha(image.split()[3])
    return tinted


def window(raw, capture, selected, title, width):
    """A real capture inside a drawn Mac window: traffic lights, sidebar, title."""
    screen = Image.open(raw / f"mac-{capture}.png").convert("RGBA")
    draw = ImageDraw.Draw(screen)
    draw.rectangle((0, 0, SIDEBAR, screen.height), fill=(232, 236, 241, 255))
    draw.line((SIDEBAR, 0, SIDEBAR, screen.height), fill=(208, 213, 220, 255), width=2)
    for i, color in enumerate([(255, 95, 87), (254, 188, 46), (40, 200, 64)]):
        x = 40 + i * 40
        draw.ellipse((x - 12, 44 - 12, x + 12, 44 + 12), fill=color)
    label = c.font(c.TEXT, 28, "Medium")
    for i, (name, icon) in enumerate(SECTIONS):
        y = 110 + i * 68
        if name == selected:
            draw.rounded_rectangle((16, y, SIDEBAR - 16, y + 60), 18, fill=(206, 222, 216, 255))
        tint = (6, 125, 85) if name == selected else (70, 78, 90)
        glyph = symbol(raw, icon, 32, tint)
        screen.alpha_composite(glyph, (52 - glyph.width // 2, y + 30 - glyph.height // 2))
        draw.text((84, y + 30), name, font=label, fill=tint if name == selected else INK, anchor="lm")
    draw.text((SIDEBAR + 36, 44), title, font=c.font(c.TEXT, 34, "Bold"), fill=INK, anchor="lm")
    if capture == "home":  # the real toolbar's Add Stock
        plus = symbol(raw, "plus", 30, (70, 78, 90))
        screen.alpha_composite(plus, (screen.width - 66, 44 - plus.height // 2))
    scale = width / screen.width
    screen = screen.resize((width, round(screen.height * scale)), Image.LANCZOS)
    mask = c.rounded_mask(screen.size, round(26 * scale * 1.4))
    screen.putalpha(mask)
    return screen


def write_title(canvas, ox, text, sub, top=110, size=116):
    """White with *highlighted* words in mint, exactly like the iPhone set."""
    draw = ImageDraw.Draw(canvas)
    c.title(canvas, ox, W, text, top, size)
    if sub:
        draw.text((ox + W / 2, top + size + 26), sub, font=c.font(c.TEXT, 58, "Medium"), fill=c.SOFT, anchor="mt")


def owl(story, raw, index, pose, x, feet_y, height):
    bird = c.owl_image(raw, pose, height)
    story.canvas.alpha_composite(bird, (story.x(index, x) - bird.width // 2, feet_y - bird.height))


def standard(story, raw, index, capture, selected, name, text, sub, pose="idle"):
    win = window(raw, capture, selected, name, 2300)
    top = 430
    story.place(index, win, W / 2, top)
    owl(story, raw, index, pose, 2490, top + 12, 170)
    write_title(story.canvas, story.x(index, 0), text, sub)


def menu_bar(canvas, ox, raw):
    """The Mac's menu bar with Dipwise's item open, across the top of the image."""
    bar = Image.new("RGBA", (W, 62), (236, 240, 245, 235))
    draw = ImageDraw.Draw(bar)
    x = 44
    for i, item in enumerate(["Dipwise", "File", "Edit", "View", "Window", "Help"]):
        f = c.font(c.TEXT, 30, "Bold" if i == 0 else "Medium")
        draw.text((x, 31), item, font=f, fill=INK, anchor="lm")
        x += round(draw.textlength(item, font=f)) + 46
    f = c.font(c.TEXT, 30, "Medium")
    draw.rounded_rectangle((1950, 7, 2172, 55), 12, fill=(200, 208, 216, 255))
    arrow = symbol(raw, "arrow-up-right", 24, (6, 125, 85))
    bar.alpha_composite(arrow, (1972, 31 - arrow.height // 2))
    draw.text((2008, 31), "+0.5%", font=c.font(c.TEXT, 32, "Bold"), fill=(6, 125, 85), anchor="lm")
    for name, px in (("wifi", 2240), ("battery-100", 2320)):
        glyph = symbol(raw, name, 40, INK)
        bar.alpha_composite(glyph, (px, 31 - glyph.height // 2))
    draw.text((W - 44, 31), "Tue Oct 13  9:41 AM", font=f, fill=INK, anchor="rm")
    canvas.alpha_composite(bar, (ox, 0))


def panel(raw, width):
    """The menu bar's real panel, on a popover."""
    capture = Image.open(raw / "mac-menu.png").convert("RGBA")
    image = capture.crop(capture.getchannel("A").getbbox())
    # The capture's own clock, set to the time on this image's menu bar.
    draw = ImageDraw.Draw(image)
    line = image.height - 153
    draw.rectangle((24, line - 22, image.width - 24, line + 22), fill=image.getpixel((12, line)))
    draw.text((32, line), "Updated 9:41 AM · Prices are 15 minutes delayed.", font=c.font(c.TEXT, 22, "Medium"), fill=(150, 160, 172), anchor="lm")
    image = image.resize((width, round(image.height * width / image.width)), Image.LANCZOS)
    image.putalpha(c.rounded_mask(image.size, 40))
    return image


def keycap(canvas, x, y, text, label):
    cap = Image.new("RGBA", (232, 132), (0, 0, 0, 0))
    draw = ImageDraw.Draw(cap)
    draw.rounded_rectangle((0, 6, 231, 131), 26, fill=(10, 24, 38, 255))
    draw.rounded_rectangle((0, 0, 231, 120), 26, fill=(250, 251, 252, 255))
    draw.text((116, 60), text, font=c.font(c.TEXT, 66, "Semibold"), fill=INK, anchor="mm")
    c.shadowed(canvas, cap, x, y, blur=24, offset=14, opacity=120)
    ImageDraw.Draw(canvas).text((x + 116, y + 150), label, font=c.font(c.TEXT, 42, "Semibold"), fill=c.WHITE, anchor="mt")


def build(raw, out):
    names = ["1-menu-bar", "2-dashboard", "3-plans", "4-earnings", "5-flock", "6-portfolio", "7-keyboard", "8-promise"]
    story = c.ForestStory((W, H), len(names), 760)

    # 1. What no phone app can do: it's on screen all day.
    win = window(raw, "home", "Home", "Dipwise", 1760)
    story.place(0, win, 1000, 520)
    ox = story.x(0, 0)
    d = ImageDraw.Draw(story.canvas)
    head = c.font(c.ROUNDED, 138, "Bold")
    d.text((ox + 130, 130), "Your portfolio.", font=head, fill=c.WHITE)
    d.text((ox + 130, 290), "Always on screen.", font=head, fill=c.MINT)
    pop = panel(raw, 840)
    story.place(0, pop, 2190, 74)
    menu_bar(story.canvas, ox, raw)

    # 2-5. The window, full size.
    standard(story, raw, 1, "home", "Home", "Dipwise", "Your money and your plans, *side by side.*", None, "look-right")
    standard(story, raw, 2, "alerts", "Alerts", "Alerts", "Set your price. *Close the window.*", "Dippy keeps watching from the menu bar and tells you when it's time.", "look-down")
    standard(story, raw, 3, "stock", "Home", "NVDA", "See *earnings* coming.", "Expected, actual, and what a typical reaction means for your position.", "surprise")
    standard(story, raw, 4, "flock", "Flock", "Flock", "Is the crowd *scared or greedy?*", "Anonymous investors, their zones, and the market's mood.")
    standard(story, raw, 5, "portfolio", "Home", "Portfolio", "See what you *really made.*", "Your return, your risk, and how you compare with the market.", "wink")

    # 6. Keyboard.
    win = window(raw, "watchlist", "Watchlist", "Watchlist", 2300)
    story.place(6, win, W / 2, 660)
    write_title(story.canvas, story.x(6, 0), "Made for your *keyboard.*", None)
    ox = story.x(6, 0)
    keys = [("⌘N", "Add a stock"), ("⌘R", "Refresh"), ("⌘1", "Home"), ("⌘2", "Watchlist"), ("⌘3", "Alerts")]
    for i, (key, label) in enumerate(keys):
        keycap(story.canvas, ox + 300 + i * 480, 330, key, label)

    # 8. The promise, with Dippy rising from the forest.
    ox = story.x(7, 0)
    d = ImageDraw.Draw(story.canvas)
    c.title(story.canvas, ox, W, "Your stock-watching *owl.*", 170, 170)
    y = 430
    for line in ["No broker login.", "No ads.", "No account needed."]:
        d.text((ox + W / 2, y), line, font=c.font(c.TEXT, 76, "Semibold"), fill=c.SOFT, anchor="mt")
        y += 110
    bird = c.owl_image(raw, "wave", 1060)
    story.canvas.alpha_composite(bird, (ox + W // 2 - bird.width // 2, H - 800))

    folder = out / "Mac-2880x1800"
    folder.mkdir(parents=True, exist_ok=True)
    for name, frame in story.frames(names):
        frame.convert("RGB").save(folder / f"{name}.png")
    strip = story.canvas.convert("RGB")
    strip.resize((strip.width // 5, strip.height // 5), Image.LANCZOS).save(out / "preview-mac.png")


if __name__ == "__main__":
    build(Path(sys.argv[1]), Path(sys.argv[2]))
