#!/usr/bin/env python3
"""Moves captures taken before the accent changed to today's greens: deep green on light surfaces, mint on navy cards.

The navy cards are found first, as solid regions, so a pill's edge or a chart band can't get the wrong green.
Usage: python3 recolor_green.py <image> ...
"""

import sys

import numpy as np
from PIL import Image, ImageFilter

OLD = np.array([0, 162, 106], dtype=float)
DEEP = np.array([6, 125, 85], dtype=float)
MINT = np.array([47, 230, 160], dtype=float)
WHITE = np.array([255, 255, 255], dtype=float)
NAVY = np.array([12, 36, 56], dtype=float)


def navy_cards(pixels):
    """A mask of the navy cards: navy pixels closed over what's drawn on them, then cut back to the cards' edges."""
    navy = np.abs(pixels - NAVY).max(axis=2) < 34
    small = Image.fromarray((navy * 255).astype("uint8")).resize((pixels.shape[1] // 4, pixels.shape[0] // 4), Image.BOX)
    small = small.point(lambda v: 255 if v > 90 else 0)
    # Remove specks like dark text, then close over the charts and pills inside a card.
    small = small.filter(ImageFilter.MinFilter(5)).filter(ImageFilter.MaxFilter(5))
    for _ in range(4):
        small = small.filter(ImageFilter.MaxFilter(15))
    for _ in range(4):
        small = small.filter(ImageFilter.MinFilter(15))
    return np.asarray(small.resize((pixels.shape[1], pixels.shape[0]), Image.NEAREST)) > 127


for path in sys.argv[1:]:
    image = Image.open(path)
    alpha = image.getchannel("A") if "A" in image.getbands() else None
    pixels = np.asarray(image.convert("RGB"), dtype=float)
    cards = navy_cards(pixels)

    share = np.clip(1 - pixels[..., 0] / 255, 0, 1)[..., None]
    on_light = (np.abs(pixels - (OLD * share + WHITE * (1 - share))).max(axis=2) < 10) & (share[..., 0] > 0.2) & ~cards
    result = np.where(on_light[..., None], DEEP * share + WHITE * (1 - share), pixels)

    amount = np.clip((pixels[..., 1] - NAVY[1]) / (OLD[1] - NAVY[1]), 0, 1)[..., None]
    line = NAVY * (1 - amount) + OLD * amount
    on_navy = (np.abs(pixels - line).max(axis=2) < 14) & (amount[..., 0] > 0.08) & cards
    result = np.where(on_navy[..., None], NAVY * (1 - amount) + MINT * amount, result)

    output = Image.fromarray(result.round().astype("uint8"), "RGB")
    if alpha:
        output.putalpha(alpha)
    output.save(path)
    print(path.rsplit("/", 1)[-1], int(on_light.sum()), int(on_navy.sum()))
