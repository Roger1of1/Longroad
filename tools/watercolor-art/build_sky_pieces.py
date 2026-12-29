#!/usr/bin/env python3
"""Paints the sky's pieces (D-UI-32, 26 December 2026): the sun, the moon, the fair cloud, the rain's cloud and its veil, as wet
paint on the paper the coast is painted on.

Usage (a Python with numpy and Pillow; run with -I):
    python3 -I tools/watercolor-art/build_sky_pieces.py --out Sources/SceneRendering/Resources
    python3 -I tools/watercolor-art/build_sky_pieces.py --check             # the package's resources are what this script paints
    python3 -I tools/watercolor-art/build_sky_pieces.py --sheet sheet.png   # the pieces large, on the skies they stand in

What it writes: `watercolor-sun`, `-moon`, `-cloud`, `-raincloud`, `-rain` (PNG, straight alpha), and `-dark` files of all but the sun
for the night's sky and a dark card. The plain moon is for a light card only: no day's sky has one.

How they are painted, and why:
- **No line, no ray, no even fill.** The bay behind them is soft washes on rough paper. Its only lines are where a wash dried:
  a thin rim of the wash's own pigment, found along one stretch and lost along the next. The pieces are made of the same three
  things: a wash whose edge is hard where it is found and soft where it is lost, the rim, and colour dropped into wet paint.
- **The sun** is the paper left nearly bare, warm pigment gathered at its wet edge, and the light dropped round it and run out.
- **The fair cloud** has round heads of different heights on a flat foot: white above, grey-blue below, the crown's edge found on
  the side away from the sun. It stands before the sun's lower third, the tall head beside the sun, toward the picture's edge.
- **The rain's cloud** stands on its sky by its depth alone: a step darker than the sky at the crown, two at the foot.
- **The rain** is a soft slanting veil with a few fine threads.
- **The moon** is a crescent with the same light round it, much fainter, and three small stars.
- **The grain** is the bay's own (`tooth`): its fibres lie across, and one pixel of the bay's plate is 3 pixels here.

Measures are in **weather sizes** (`PlaceholderLayout.weatherSize`, 48 pt on Home and 23 pt in the small widget), `PX` pixels to
one, about the place the piece is drawn at. The sheets' sizes and their paint are copied by `WatercolorSky.swift` and
`scene_picture.py`; `check_scene_picture.py` holds all three together.

Everything is deterministic (fixed seeds). Another build of Pillow may pack the same pixels into other bytes, so `--check` reads
the pixels where the bytes differ.
"""
from __future__ import annotations

import argparse
import io
from pathlib import Path

import numpy as np
from PIL import Image

RESOURCES = Path(__file__).resolve().parents[2] / "Sources" / "SceneRendering" / "Resources"

PX = 144                                                # sheet pixels to one weather size: Home's own at 3x
PLATE = 3.0                                             # sheet pixels to one pixel of the bay's plate, as Home shows both
GRAIN = 0.0075                                          # how much the paper's tooth lightens and darkens the paint, as on the plate


# --- the paper and the water (numpy only) ----------------------------------------------------------------------------------

def smooth(lo, hi, x):
    """0 at `lo` and before, 1 at `hi` and past it, eased (`lo` may be the larger)."""
    t = np.clip((x - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    """Colour `a` turning into `b` by the picture `t`."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    return a + (b - a) * t[..., None]


def gauss(a, down, across):
    """A Gaussian blur, `down` and `across` pixels wide, its weights renormalised at the edges."""
    def kernel(n, sigma):
        i = np.arange(n)
        k = np.exp(-0.5 * ((i[:, None] - i[None, :]) / sigma) ** 2)
        return k / k.sum(1, keepdims=True)
    return kernel(a.shape[0], down) @ a @ kernel(a.shape[1], across).T


def relief(rng, h, w, down, across):
    """Smooth random hills `down` by `across` pixels apart (a cubic spline through random heights), about 0, deviation about 1."""
    def spread(n, cell):
        at = np.arange(n) / cell + rng.random()
        i = np.floor(at).astype(int)
        f = at - i
        weights = np.stack([(1 - f) ** 3, 3 * f ** 3 - 6 * f ** 2 + 4, -3 * f ** 3 + 3 * f ** 2 + 3 * f + 1, f ** 3], 1) / 6
        out = np.zeros((n, int(i.max()) + 4))
        for k in range(4):
            out[np.arange(n), i + k] = weights[:, k]
        return out
    rows, columns = spread(h, down), spread(w, across)
    return rows @ rng.standard_normal((rows.shape[1], columns.shape[1])) @ columns.T / 0.47


def mottle(rng, h, w, cell, flat=1.6):
    """The unevenness of a wash: hills of four sizes together, wider than high."""
    total, power = np.zeros((h, w)), 0.0
    for k in range(4):
        size = cell / 2 ** k
        total += 0.55 ** k * relief(rng, h, w, size, size * flat)
        power += 0.55 ** (2 * k)
    return total / np.sqrt(power)


def tooth(rng, h, w):
    """The paper's tooth as the bay's plate shows it: soft fibres lying across, deviation 1."""
    fibres = gauss(rng.standard_normal((h, w)), 0.55 * PLATE, 3.2 * PLATE)
    grain = gauss(rng.standard_normal((h, w)), 0.5 * PLATE, 0.7 * PLATE)
    a = 0.75 * fibres / fibres.std() + 0.66 * grain / grain.std()
    return a / a.std()


def torn(rng, h, w):
    """How far a wash's edge wanders on rough paper (weather sizes)."""
    return relief(rng, h, w, 0.14 * PX, 0.18 * PX) * 0.010 + relief(rng, h, w, 0.056 * PX, 0.072 * PX) * 0.0055 + relief(rng, h, w, 0.028 * PX, 0.036 * PX) * 0.0022


class Paper:
    """A transparent sheet of `size` weather sizes the washes are laid on one after the other, with its own paper: `x` and `y` run from
    `middle` (weather sizes)."""

    def __init__(self, seed, width, height, middle=0.5):
        self.rng = np.random.default_rng(seed)
        self.h, self.w = round(height * PX), round(width * PX)
        rows, columns = np.mgrid[0:self.h, 0:self.w].astype(float)
        self.x = (columns + 0.5) / PX - width / 2
        self.y = (rows + 0.5) / PX - height * middle
        self.colour = np.zeros((self.h, self.w, 3))
        self.cover = np.zeros((self.h, self.w))
        self.tooth = tooth(self.rng, self.h, self.w)

    def relief(self, down, across):
        """`relief` with its hills in weather sizes."""
        return relief(self.rng, self.h, self.w, down * PX, across * PX)

    def mottle(self, cell, flat=1.6):
        """`mottle` with its widest hills in weather sizes."""
        return mottle(self.rng, self.h, self.w, cell * PX, flat)

    def torn(self):
        return torn(self.rng, self.h, self.w)

    def lay(self, colour, amount):
        """A wash of `colour` (0 to 255, one or a picture of them), `amount` of it taking, over what is there."""
        amount = np.clip(amount, 0, 1)
        colour = np.asarray(colour, float)
        if colour.ndim == 1:
            colour = colour[None, None, :]
        self.colour = colour * amount[..., None] + self.colour * (1 - amount[..., None])
        self.cover = amount + self.cover * (1 - amount)

    def image(self):
        """The sheet in straight alpha. A colour is kept under every pixel, the thinnest ones' from their neighbours, so no picture scaled
        from it gets a dark fringe. The depths go in steps finer than the eye sees, which halves the file, and the paper's tooth breaks
        their borders, so the light runs out without a ring."""
        down, across = np.arange(self.h), np.arange(self.w)
        margin = np.minimum.outer(np.minimum(down, down[::-1]), np.minimum(across, across[::-1]))
        cover = np.clip(self.cover, 0, 1) * smooth(0, 0.08 * PX, margin)
        alpha = np.round((cover * 255 + np.clip(self.tooth, -1.5, 1.5) * np.minimum(cover * 255, 1)) / 2) * 2
        seen = alpha > 0
        colour = np.where(self.cover[..., None] > 2e-3, self.colour / np.maximum(self.cover, 2e-3)[..., None], 0)
        # Past the paint's last pixel: the mean colour of the thin paint, so the sheet's empty part costs nothing.
        thin = colour[seen & (cover < 0.10)].mean(0)
        blend = smooth(0.0, 0.05, cover)[..., None]
        colour = np.where(seen[..., None], colour * blend + thin * (1 - blend), thin)
        colour = colour * (1 + GRAIN * np.where(cover > 0.12, self.tooth, 0))[..., None]
        colour = np.round(np.clip(colour, 0, 255) / 2) * 2
        assert (alpha * (margin < 1)).max() == 0 and (alpha * (margin < 0.08 * PX)).max() <= 26, "the paint is cut by its sheet's edge"
        return Image.fromarray(np.dstack([np.minimum(colour, 255), np.minimum(alpha, 255)]).astype(np.uint8), "RGBA")


def wander(rng, angle, terms, first=1):
    """A slow unevenness round a disc: a few waves of random size and place, about 0 and mostly within 1."""
    total = np.zeros_like(angle)
    for k in range(first, first + terms):
        total += rng.normal() / k ** 0.6 * np.cos(k * angle + rng.uniform(0, 2 * np.pi))
    return total / 1.6


# --- the light: the sun and the moon ---------------------------------------------------------------------------------------

LIGHT_PAPER = 2.9                                       # the paper the light is painted on, weather sizes both ways,
LIGHT_SHEET = 2.8                                       # and the sheet cut from it, where the light has ended
DISC = 0.37                                             # the sun's radius
LIGHT_ENDS = 1.40                                       # nothing at all past this far from the middle

SUN_PAPER = (255, 247, 217)
SUN_WET = (251, 211, 134)
SUN_RIM = (243, 178, 98)
SUN_NEAR = (249, 194, 108)
SUN_FAR = (254, 220, 156)


def cut(image):
    """The light's sheet, cut from the middle of its paper."""
    side = round((image.width - LIGHT_SHEET * PX) / 2)
    return image.crop((side, side, image.width - side, image.height - side))


def sun():
    """The paper left bare in a warm wash: pale in the middle, its paint a little denser at the wet edge, the light round it run out."""
    p = Paper(11, LIGHT_PAPER, LIGHT_PAPER)
    out = np.hypot(p.x, p.y)
    angle = np.arctan2(p.y, p.x)
    d = out - DISC * (1 + 0.007 * wander(p.rng, angle, 5)) + p.relief(0.07, 0.09) * 0.004       # past the disc's edge
    far = np.clip(d, 0, None)
    uneven = p.mottle(0.52)
    thick = wander(p.rng, angle, 3)
    light = 0.50 * np.exp(-far / 0.15) + 0.27 * np.exp(-(far / 0.46) ** 1.6)
    light *= 1 + 0.14 * uneven + 0.10 * thick * np.exp(-far / 0.3) + 0.03 * p.tooth
    p.lay(mix(SUN_NEAR, SUN_FAR, smooth(0.0, 0.45, far)), light * (1 - smooth(0.75, LIGHT_ENDS, out)))
    # Its warm edge first and the bare paper inside it, so no pale ring stands round it.
    p.lay(SUN_WET, smooth(0.011, -0.011, d) * 0.95)
    p.lay(SUN_RIM, smooth(0.011, -0.011, d) * np.clip(0.34 + 0.22 * thick, 0, 0.7))
    bare = smooth(-0.004, -0.060, d)
    p.lay(SUN_PAPER, bare * np.clip(0.93 - 0.06 * uneven - 0.02 * p.tooth, 0, 1))
    return cut(p.image())


MOON_PAPER = (250, 241, 216)
MOON_SHADE = (238, 226, 197)
MOON_RIM = (219, 198, 158)
MOON_LIGHT = (188, 197, 220)
CRESCENT = 0.355                                        # the moon's radius
# What leaves the crescent: its middle and its radius. It hardly leans and is not thin, so the cloud of a cloudy night hides between a quarter
# and a half of it on either side of the sky, wherever it sways.
BITE = (-0.212, -0.015, 0.292)
# The stars: place, radius, strength; above that cloud wherever it stands. `SkyLife.stars` copies the places.
STARS = ((-0.72, -0.36, 0.036, 0.95), (-0.30, -0.68, 0.029, 0.82), (0.66, -0.42, 0.024, 0.74))
NIGHT_WASH = (104, 118, 152)
NIGHT_WASH_DEEP = (82, 95, 130)


def moon(on_page):
    """The crescent: pale paint in a little light on the night's sky; on a light page (`on_page`) the paper left bare in a dab of the
    night's blue, or it would not be seen there."""
    p = Paper(12, LIGHT_PAPER, LIGHT_PAPER)
    angle = np.arctan2(p.y, p.x)
    ragged = p.relief(0.07, 0.09) * 0.0030
    d = np.hypot(p.x, p.y) - CRESCENT * (1 + 0.005 * wander(p.rng, angle, 5)) + ragged
    bite = np.hypot(p.x - BITE[0], p.y - BITE[1]) - BITE[2] + ragged
    inner = np.minimum(-d, bite)                        # how far inside the crescent
    crescent = smooth(-0.009, 0.011, inner)
    uneven = p.mottle(0.52)
    stars = np.zeros_like(p.x)
    for x, y, radius, strength in STARS:
        q = np.hypot(p.x - x, p.y - y) / radius
        stars = np.maximum(stars, strength * np.exp(-q ** 2.6) + 0.14 * strength * np.exp(-(q / 1.9) ** 2))
    if on_page:
        out = np.hypot(p.x + 0.02, (p.y + 0.08) * 1.12) + 0.050 * uneven + p.torn()
        dab = smooth(1.02, 0.34, out)
        p.lay(NIGHT_WASH, dab * (0.50 + 0.05 * uneven + 0.03 * p.tooth) * (1 - crescent) * (1 - np.clip(stars, 0, 1)))
        p.lay(NIGHT_WASH_DEEP, smooth(0.72, 0.10, out) * 0.30 * (1 - crescent) * (1 - np.clip(stars, 0, 1)))
        p.lay(MOON_PAPER, crescent * 0.90)
        p.lay(MOON_RIM, crescent * np.exp(-((inner - 0.011) / 0.019) ** 2) * 0.40)
        return cut(p.image())
    out = np.hypot(p.x - 0.10, p.y - 0.06)
    light = 0.25 * np.exp(-(out / 0.42) ** 1.7) + 0.12 * np.exp(-(out / 0.80) ** 2.0)
    p.lay(MOON_LIGHT, light * (1 + 0.20 * uneven + 0.04 * p.tooth) * (1 - smooth(0.80, LIGHT_ENDS - 0.12, out)))
    p.lay((160, 170, 198), smooth(0.012, -0.012, d) * 0.07)                                       # the dark side, just seen
    p.lay(mix(MOON_PAPER, MOON_SHADE, smooth(-1.1, 1.1, uneven)), crescent * (0.94 + 0.02 * p.tooth))
    p.lay(MOON_RIM, crescent * np.exp(-((inner - 0.011) / 0.019) ** 2) * 0.34)
    p.lay((247, 241, 224), stars)
    return cut(p.image())


# --- the clouds ------------------------------------------------------------------------------------------------------------

def heads(x, y, domes, crease=0.019):
    """How far inside a bank of round heads (x, y, half width, half height) a point is, their creases rounded by `crease`; and how far down
    its head it lies (-1 at the top, 1 at the foot)."""
    total, depth = np.zeros_like(x), np.zeros_like(x)
    for cx, cy, rx, ry in domes:
        inside = (1 - np.hypot((x - cx) / rx, (y - cy) / ry)) * np.sqrt(rx * ry)
        near = np.exp(np.clip(inside / crease, -60, 60))
        total += near
        depth += near * (y - cy) / ry
    total = np.maximum(total, 1e-26)
    return crease * np.log(total), depth / total


def between(x, a, b, ease=0.14):
    """1 from `a` to `b`, eased at both ends."""
    return smooth(a - ease, a + ease, x) * (1 - smooth(b - ease, b + ease, x))


def cloud(seed, sheet, middle, domes, found, lost, shades, foot, gone, white, blue, deep, rim, white_takes, body, blue_takes, deep_takes, rim_takes,
          warm=None):
    """One cloud. `found`: the stretch (weather sizes across) where its crown's edge dried hard; everywhere else it is `lost`, that wide. `shades`:
    colour dropped in while it was wet (x, y, half width, half height, how much). `foot`: the grey-blue laid along it, the same way.
    `gone`: from where to where, going down, the paint runs out. `body`: how much deeper the whole cloud gets towards its foot. `warm`: the
    sun's light on the crown (colour, x, y, reach, how much).

    It is painted with its tall head at the left and turned over: the file is the cloud of the right half of the sky, where the tall head
    stands toward the picture's edge and the low one before the sun. In the left half the picture turns it back."""
    p = Paper(seed, *sheet, middle)
    uneven = p.mottle(0.44, 1.8)
    drift = p.relief(0.29, 0.44)
    inside, down = heads(p.x + p.torn(), p.y + p.torn(), domes)
    hard = between(p.x + 0.05 * drift, *found) * (1 - smooth(0.05, 0.7, down))
    wash = smooth(0, 1, inside / (0.0125 * hard + lost * (1 - hard)))
    wash *= 1 - smooth(gone[0] - 0.12, gone[1] - 0.16, p.y + 0.035 * uneven)
    p.lay(white, wash * (white_takes + 0.05 * uneven + 0.02 * p.tooth))
    if warm is not None:
        colour, cx, cy, reach, takes = warm
        p.lay(colour, wash * takes * np.exp(-(np.hypot(p.x - cx, p.y - cy) / reach) ** 2))
    if body:
        p.lay(blue, wash * body * smooth(-0.50, 0.20, p.y + 0.06 * uneven) * (1 + 0.16 * uneven + 0.05 * p.tooth))
    for cx, cy, rx, ry, takes in shades:
        q = np.hypot((p.x - cx + 0.04 * uneven) / rx, (p.y - cy + 0.035 * drift) / ry)
        p.lay(blue, np.exp(-q ** 2) * smooth(0.0, 0.16, inside) * takes * np.clip(1 + 0.18 * uneven + 0.05 * p.tooth, 0.3, 1.6))
    p.lay(rim, np.exp(-((inside - 0.009) / 0.017) ** 2) * hard * rim_takes * np.clip(0.8 + 0.4 * drift, 0.2, 1.25))
    dry = np.ones_like(p.x)
    for cx, cy, rx, ry, takes in foot:
        q = np.hypot((p.x - cx + 0.06 * uneven) / rx, (p.y - cy + 0.016 * drift + 0.022 * uneven) / ry)
        dry *= 1 - np.clip(takes * np.exp(-q ** 2.4), 0, 1)
    along = 1 - dry
    p.lay(blue, along * blue_takes * (1 + 0.16 * uneven + 0.05 * p.tooth))
    p.lay(deep, along ** 2 * deep_takes * (1 + 0.22 * drift))
    return p.image().transpose(Image.Transpose.FLIP_LEFT_RIGHT)


# A tall head and a lower one, the sun over the lower and the saddle between them, and a low one at either end; all on a flat foot.
FAIR = dict(
    sheet=(2.66, 1.26), middle=0.56,
    domes=[(-0.82, 0.05, 0.25, 0.19), (-0.43, -0.16, 0.35, 0.33), (0.44, -0.02, 0.36, 0.25), (0.86, 0.10, 0.23, 0.14),
           (0.00, 0.07, 0.25, 0.18), (-0.02, 0.15, 0.94, 0.15)],
    found=(-1.04, -0.12), lost=0.060,
    shades=[(-0.34, 0.04, 0.29, 0.14, 0.44), (-0.78, 0.13, 0.21, 0.09, 0.38), (0.53, 0.10, 0.30, 0.11, 0.46), (0.05, 0.15, 0.22, 0.08, 0.36)],
    foot=[(-0.62, 0.24, 0.36, 0.105, 0.80), (0.04, 0.26, 0.50, 0.115, 0.95), (0.64, 0.24, 0.35, 0.090, 0.75), (0.0, 0.33, 0.64, 0.085, 0.45)],
    gone=(0.16, 0.56),
)
FAIR_DAY = dict(white=(249, 249, 246), blue=(146, 162, 188), deep=(112, 128, 158), rim=(120, 134, 160), white_takes=0.94, body=0.10, blue_takes=0.56,
                deep_takes=0.36, rim_takes=0.40, warm=((255, 240, 208), 0.20, -0.20, 0.42, 0.55))
FAIR_NIGHT = dict(white=(120, 128, 150), blue=(76, 86, 110), deep=(52, 60, 84), rim=(168, 176, 194), white_takes=0.96, body=0.16, blue_takes=0.56,
                  deep_takes=0.36, rim_takes=0.28)
# Heavier, its heads closer together: nothing looks out from behind it.
RAINY = dict(
    sheet=(2.76, 1.36), middle=0.58,
    domes=[(-0.68, -0.01, 0.32, 0.26), (-0.20, -0.25, 0.39, 0.38), (0.39, -0.14, 0.35, 0.33), (0.83, 0.05, 0.25, 0.18),
           (0.0, 0.06, 0.70, 0.24), (0.03, 0.12, 0.97, 0.18)],
    found=(-1.10, 0.62), lost=0.10,
    shades=[(-0.02, -0.02, 0.31, 0.17, 0.40), (-0.64, 0.09, 0.24, 0.11, 0.36), (0.53, 0.00, 0.24, 0.14, 0.40)],
    foot=[(-0.62, 0.21, 0.36, 0.135, 0.85), (0.04, 0.23, 0.52, 0.150, 1.0), (0.65, 0.21, 0.35, 0.125, 0.85), (0.0, 0.31, 0.66, 0.095, 0.6)],
    gone=(0.14, 0.56),
)
RAINY_DAY = dict(white=(156, 169, 192), blue=(112, 128, 158), deep=(76, 90, 121), rim=(122, 137, 165), white_takes=0.90, body=0.34, blue_takes=0.66,
                 deep_takes=0.56, rim_takes=0.0)
RAINY_NIGHT = dict(white=(94, 104, 130), blue=(50, 60, 86), deep=(32, 40, 64), rim=(132, 142, 166), white_takes=0.88, body=0.34, blue_takes=0.70,
                   deep_takes=0.56, rim_takes=0.10)


# --- the rain --------------------------------------------------------------------------------------------------------------

RAIN_SHEET = (2.1, 1.02)
RAIN_LEANS = 0.30                                       # how far the veil slants to the left on its way down, for each weather size


def rain(veil, thread, veil_takes, thread_takes):
    """A soft slanting veil, fuller where more falls, and a few fine threads in it."""
    p = Paper(33, *RAIN_SHEET, middle=0.0)
    height = RAIN_SHEET[1]
    across = p.x + RAIN_LEANS * (p.y - height / 2)
    line = np.arange(-2, 2, 1 / PX)
    broad = gauss(p.rng.standard_normal((1, line.size)), 1, 0.053 * PX)[0]
    fine = gauss(p.rng.standard_normal((1, line.size)), 1, 0.017 * PX)[0]
    broad, fine = np.interp(across, line, broad / broad.std()), np.interp(across, line, fine / fine.std())
    sides = 1 - smooth(0.48, 0.82, np.abs(across) + 0.05 * broad)
    falls = smooth(0.05, 0.21, p.y) * (1 - smooth(0.34 * height, 0.94 * height, p.y + 0.10 * broad))
    p.lay(veil, sides * falls * veil_takes * np.clip(1 + 0.34 * broad + 0.10 * fine + 0.03 * p.tooth, 0, 2))
    threads = np.zeros_like(p.x)
    count = 9
    for i in range(count):
        at = -0.70 + 1.40 * (i + 0.5 + 0.34 * p.rng.uniform(-1, 1)) / count
        t = (p.y - p.rng.uniform(0.08, 0.42) * height) / (p.rng.uniform(0.24, 0.44) * height)
        width = p.rng.uniform(1.0, 1.7) / 132
        drawn = np.exp(-((across - at) / width) ** 2) * smooth(0, 0.25, t) * (1 - smooth(0.6, 1.0, t))
        threads = np.maximum(threads, drawn * p.rng.uniform(0.6, 1.0))
    p.lay(thread, threads * thread_takes)
    return p.image()


# --- the files -------------------------------------------------------------------------------------------------------------

PIECES = ("sun", "moon", "cloud", "raincloud", "rain")


def paint():
    """Every piece by its file's name."""
    return {
        "watercolor-sun.png": sun(),
        "watercolor-moon.png": moon(on_page=True),
        "watercolor-moon-dark.png": moon(on_page=False),
        "watercolor-cloud.png": cloud(21, **FAIR, **FAIR_DAY),
        "watercolor-cloud-dark.png": cloud(21, **FAIR, **FAIR_NIGHT),
        "watercolor-raincloud.png": cloud(15, **RAINY, **RAINY_DAY),
        "watercolor-raincloud-dark.png": cloud(15, **RAINY, **RAINY_NIGHT),
        "watercolor-rain.png": rain((122, 140, 170), (84, 102, 134), 0.46, 0.42),
        "watercolor-rain-dark.png": rain((136, 150, 180), (176, 188, 210), 0.40, 0.40),
    }


def packed(image):
    stream = io.BytesIO()
    image.save(stream, "PNG", optimize=True)
    return stream.getvalue()


def repainted(there, now):
    """Whether two pictures are different paintings. Another machine's math library may round the last bit of an `exp` the other way, and
    a value on the border of two steps then falls on the other side: about 700 of the night moon's 652,864 values, one step each (the
    Mac, 28 December 2026). A piece painted otherwise is further off, or in more places."""
    there, now = np.asarray(there).astype(int), np.asarray(now).astype(int)
    if there.shape != now.shape:
        return True
    off = np.abs(there - now)
    return bool(off.max() > 2 or (off > 0).mean() > 0.004)


def problems(painted):
    """What differs between the resources and `painted` (file name to picture): a piece changed, one missing, one nobody paints any more."""
    found = []
    for name, image in painted.items():
        path = RESOURCES / name
        if not path.exists():
            found.append(f"{name} is not in the resources")
        elif path.read_bytes() != packed(image) and repainted(Image.open(path).convert("RGBA"), image):
            found.append(f"{name} differs")
    for piece in PIECES:
        for name in (f"watercolor-{piece}.png", f"watercolor-{piece}-dark.png"):
            if name not in painted and (RESOURCES / name).exists():
                found.append(f"{name} is painted no more")
    return found


def check():
    painted = paint()
    found = problems(painted)
    for line in found:
        print(f"build_sky_pieces --check: {line}")
    if found:
        print(f"build_sky_pieces --check: run with --out {RESOURCES}")
        return 1
    print(f"build_sky_pieces --check: {len(painted)} files ({sum((RESOURCES / name).stat().st_size for name in painted):,} bytes) match")
    return 0


def sheet(out):
    """The pieces large, each on the skies it stands in and on a card, by day and by night."""
    clear, cloudy, rainy, card = (253, 229, 196), (221, 219, 218), (188, 197, 209), (252, 249, 241)
    night, cloudy_night, rainy_night, dark_card = (52, 52, 61), (56, 58, 66), (64, 72, 95), (58, 51, 42)
    rows = [[("sun", clear), ("sun", cloudy), ("sun", card), ("sun", dark_card), ("moon", card), ("moon-dark", night), ("moon-dark", dark_card)],
            [("cloud", cloudy), ("cloud", card), ("cloud-dark", cloudy_night), ("cloud-dark", dark_card)],
            [("raincloud", rainy), ("raincloud", card), ("raincloud-dark", rainy_night), ("raincloud-dark", dark_card)],
            [("rain", rainy), ("rain", card), ("rain-dark", rainy_night), ("rain-dark", dark_card)]]
    art = paint()
    gap, drawn = 12, []
    for row in rows:
        shown = []
        for name, sky in row:
            piece = art[f"watercolor-{name}.png"]
            page = Image.new("RGBA", piece.size, sky + (255,))
            page.alpha_composite(piece)
            shown.append(page.convert("RGB"))
        drawn.append(shown)
    width = max(sum(i.width + gap for i in row) for row in drawn) + gap
    height = sum(max(i.height for i in row) + gap for row in drawn) + gap
    page, y = Image.new("RGB", (width, height), (217, 225, 232)), gap
    for row in drawn:
        x = gap
        for image in row:
            page.paste(image, (x, y))
            x += image.width + gap
        y += max(i.height for i in row) + gap
    page.save(out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", help="the folder to write the pieces into (Sources/SceneRendering/Resources)")
    ap.add_argument("--check", action="store_true", help="compare the package's resources with what this script paints")
    ap.add_argument("--sheet", help="write the pieces large on their skies into this picture")
    args = ap.parse_args()
    if args.check:
        raise SystemExit(check())
    if args.sheet:
        sheet(args.sheet)
    if args.out:
        for name, image in paint().items():
            (Path(args.out) / name).write_bytes(packed(image))
    if not args.sheet and not args.out:
        ap.error("--out, --check or --sheet")


if __name__ == "__main__":
    main()
