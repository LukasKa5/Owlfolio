"""One sky for the header video, every App Store image and the app's intro (IntroBackdrop.swift mirrors this file).

The sky is worked out from the sun alone, so a picture can never show a sunset sky with the sun high, or a high sun
under an orange sky:
  - `altitude` is how high the sun stands over the treeline: 1 at its highest, 0 touching the trees, negative once it
    has gone down (-0.45 and below is full night).
  - The sky's colors blend from day through dusk to night by that altitude alone.
  - The orange of sunrise and sunset is a glow around the place on the treeline where the sun is, strongest as the
    sun touches the trees and lingering on that side for a while after it sets (or before it rises). The far side of
    the sky only turns a soft rose, the way a real evening does.
  - The sun's disc warms from white-gold to deep amber as it gets low.
"""

import math

import numpy as np

DAY = [(0, (18, 78, 112)), (0.45, (32, 114, 144)), (0.78, (70, 168, 168)), (1, (96, 192, 176))]
# Dusk without a horizon-wide orange band: the orange comes from the sun's own glow.
DUSK = [(0, (26, 38, 78)), (0.4, (78, 66, 116)), (0.7, (150, 98, 132)), (1, (186, 122, 134))]
NIGHT = [(0, (10, 26, 44)), (0.45, (20, 58, 82)), (0.72, (30, 80, 104)), (1, (10, 28, 44))]

GLOW_CORE = np.array((255, 150, 72), dtype=np.float32)    # the amber of Dippy's eyes, at the sun
GLOW_EDGE = np.array((238, 118, 112), dtype=np.float32)   # coral further out
FULL_DAY, FULL_NIGHT = 0.6, -0.5


def _smooth(x):
    x = min(1.0, max(0.0, x))
    return x * x * x * (x * (x * 6 - 15) + 10)


def darkness(altitude):
    """0 day, 0.5 the sun on the treeline, 1 night."""
    if altitude >= 0:
        # Golden hour stays a day sky, warmed by the glow; the dusk colors come in as the sun reaches the trees.
        return 0.5 * (1 - min(1.0, altitude / FULL_DAY)) ** 2
    return 0.5 + 0.5 * _smooth(altitude / FULL_NIGHT)


def glow(altitude):
    """How strong the sun's orange is: full as it touches the trees, easing in through golden hour and out through
    dusk, gone at full day and full night. Wide on purpose, so the color never snaps in."""
    return math.exp(-((altitude + 0.04) / 0.28) ** 2)


def warmth(altitude):
    """How amber the sun's disc is: 0 high up, 1 on the treeline."""
    return 1 - _smooth(altitude / FULL_DAY)


def altitude_for(dark, setting=True):
    """The sun's altitude that gives a sky this dark (the inverse of `darkness`), for skies with only the moon in
    them: negative, so the sun is down."""
    lo, hi = FULL_NIGHT * 1.5, 0.0
    for _ in range(40):
        mid = (lo + hi) / 2
        if darkness(mid) > dark:
            lo = mid
        else:
            hi = mid
    return (lo + hi) / 2


def column(height, stops):
    """A gradient's colors down `height` rows, as floats."""
    t = np.linspace(0, 1, height, dtype=np.float32)
    pos = np.array([s[0] for s in stops], dtype=np.float32)
    cols = np.array([s[1] for s in stops], dtype=np.float32)
    return np.stack([np.interp(t, pos, cols[:, k]) for k in range(3)], axis=1)


def base(height, dark):
    day, dusk, night = column(height, DAY), column(height, DUSK), column(height, NIGHT)
    if dark <= 0.5:
        return day * (1 - dark * 2) + dusk * dark * 2
    return dusk * (2 - dark * 2) + night * (dark * 2 - 1)


def paint(width, height, altitude, sun_x, horizon_y, reach=None):
    """The sky, `width` x `height`, as a float RGB array: the colors for this altitude and the sun's glow centered on
    the treeline at `sun_x` (which may lie outside the picture, for a sun just out of view or already set).
    `reach` is how far the glow spreads sideways (defaults to the picture's larger side)."""
    rgb = np.repeat(base(height, darkness(altitude))[:, None, :], width, axis=1)
    g = glow(altitude)
    if g < 0.004:
        return rgb
    reach = reach or max(width, height)
    xs = (np.arange(width, dtype=np.float32) - sun_x) / (reach * 0.62)
    ys = (np.arange(height, dtype=np.float32) - horizon_y) / (horizon_y * 0.78)
    d2 = xs[None, :] ** 2 + ys[:, None] ** 2
    near = np.exp(-d2 * 2.2)
    wide = np.exp(-d2 * 0.55)
    alpha = (0.92 * near + 0.38 * wide) * g
    # Lower is warmer: under the sun it's amber, further out coral.
    mix = np.clip(near, 0, 1)[..., None]
    color = GLOW_EDGE * (1 - mix) + GLOW_CORE * mix
    alpha = np.clip(alpha, 0, 0.95)[..., None]
    return rgb * (1 - alpha) + color * alpha


def sun_colors(altitude):
    """The sun's disc and halo colors (RGBA) for its altitude."""
    w = warmth(altitude)
    # High up: a bright warm white, brighter than the moon's cream, with a sunny corona. Low: deep amber.
    disc = (255, round(253 - 77 * w), round(238 - 154 * w))
    halo = (255, round(240 - 84 * w), round(170 - 104 * w), round(190 + 10 * w))
    return disc, halo


def land_warmth(altitude):
    """How much of the glow catches the treetops."""
    return 0.35 * glow(altitude)


def describe(altitude):
    return f"altitude {altitude:+.2f}: darkness {darkness(altitude):.2f}, glow {glow(altitude):.2f}, warmth {warmth(altitude):.2f}"


if __name__ == "__main__":
    for a in (1, 0.6, 0.45, 0.3, 0.15, 0.05, 0, -0.1, -0.2, -0.3, -0.45, -0.7):
        print(describe(a))
