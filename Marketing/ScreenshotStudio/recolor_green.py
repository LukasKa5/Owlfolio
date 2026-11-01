#!/usr/bin/env python3
"""Moves app captures taken before the accent darkened to today's green, so every store image shows the app as it is.

Only touches pixels that are the old green mixed with white, so mint on navy and everything else stays exactly as captured.
Usage: python3 recolor_green.py <image> ...
"""

import sys

import numpy as np
from PIL import Image

OLD = np.array([0, 162, 106], dtype=float)
NEW = np.array([6, 125, 85], dtype=float)
WHITE = np.array([255, 255, 255], dtype=float)

for path in sys.argv[1:]:
    image = Image.open(path)
    alpha = image.getchannel("A") if "A" in image.getbands() else None
    pixels = np.asarray(image.convert("RGB"), dtype=float)
    share = np.clip(1 - pixels[..., 0] / 255, 0, 1)[..., None]
    expected = OLD * share + WHITE * (1 - share)
    match = (np.abs(pixels - expected).max(axis=2) < 10) & (share[..., 0] > 0.2)
    result = np.where(match[..., None], NEW * share + WHITE * (1 - share), pixels)
    output = Image.fromarray(result.round().astype("uint8"), "RGB")
    if alpha:
        output.putalpha(alpha)
    output.save(path)
    print(path.rsplit("/", 1)[-1], int(match.sum()))
