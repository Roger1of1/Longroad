"""The ground as the fonts hold it (docs/plans/2027-01-01-widget-film.md, 3.4 and 5): an age's strip in one light (strip.py), in every degree of softness it runs in, and
the strip standing still. A module; fonts.py builds the fonts.

A place of the strip is a picture 1,160 px wide that could begin at any of its pixels, several hundred places an age: far too many to keep a picture of each. So the
strip lies in the font once, in a few **pieces**, and a place is a line of them: from the piece that holds its first pixel to the one that holds its last, and then a
**blank** as wide as what is wanting until the line's end, the tile's right edge. So the tile (`wide`) is as much wider than a widget as the widest piece; the widget
cuts every lane at its own edge, on the left as on the right, and nothing lies before the line.

The running strip has two pixels a point, and a unit of the font is a pixel at three a point, so a piece begins at a multiple of three units: there its first pixel
is whole. The grown-up's strip is no such multiple. His last piece is as much shorter, and every picture reaches a pixel into the next one, so no seam shows.
"""
from __future__ import annotations

import sys
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import footing  # noqa: E402
import letters  # noqa: E402
import strip  # noqa: E402
from channels import Lie  # noqa: E402

import ground_bake  # noqa: E402
import numpy as np  # noqa: E402

#: A piece is about so wide (px): six or seven go to a strip, and six to a line.
PIECE = 246
#: The units of a pixel of the running strip: it has two a point, the font three units.
PIXEL = 3 / strip.SOFT_SCALE
#: By so many rows at its upper and its lower edge the still strip under the lanes is lower than it might be: what the widget enlarges goes over into its neighbours by one.
MARGIN = 2


@lru_cache(None)
def cuts(age: str) -> tuple[int, ...]:
    """Where the pieces begin, and where the strip ends (px)."""
    long = footing.read()[age].strip
    count = round(long / PIECE)
    return (*(3 * round(long * n / count / 3) for n in range(count)), long)


def wide(age: str) -> int:
    """The tile's width: the widest widget, and the widest piece."""
    at = cuts(age)
    return strip.SAME + max(b - a for a, b in zip(at, at[1:]))


def line(age: str, place: int) -> tuple[list[int], int]:
    """The strip from `place` on: the numbers of its pieces, and the blank after them."""
    at, long = cuts(age), footing.read()[age].strip
    count = len(at) - 1
    first = max(n for n in range(count) if at[n] <= place)
    pieces, end = [], at[first]
    while end < place + strip.SAME:
        n = (first + len(pieces)) % count
        pieces.append(n)
        end += at[n + 1] - at[n]
    return pieces, place + wide(age) - end


@dataclass(frozen=True)
class Strip:
    """The pictures of a strip in one light: the pieces of each degree of softness, and the two that stand still."""
    pieces: dict[float, list[letters.Picture]]
    cut: letters.Picture
    full: letters.Picture


def pictures(age: str, light: str, degrees: list[float]) -> Strip:
    at, solid, made = cuts(age), 0, {}
    for over in degrees:
        pixels = ground_bake.hard(_running(age, light, over))
        solid = max(solid, solid_from(pixels[..., 3]))
        numbers, palette = ground_bake.in_colours(pixels)
        made[over] = []
        for a, b in zip(at, at[1:]):
            first = round(a / PIXEL)
            part = numbers[:, first:first + int(np.ceil((b - a) / PIXEL)) + 1]
            made[over].append(letters.Picture(ground_bake.numbered(part, palette), 0, 0, part.shape[1] * PIXEL, strip.HEIGHT))
    # (`sharp` keeps what it has made by the very words it was asked with: the same as in `_running`.)
    numbers, palette = ground_bake.in_colours(ground_bake.hard(np.clip(strip.sharp(age, light, 1, False)[:, :strip.SAME], 0, 1)))
    low = numbers.copy()
    low[:int(np.ceil(solid * PIXEL)) + MARGIN] = 0
    low[ground_bake.AWAY[0] - MARGIN:] = 0                                   # below that the strip itself goes over into what stands still under it
    cut, full = (letters.Picture(ground_bake.numbered(one, palette), 0, 0, strip.SAME, strip.HEIGHT) for one in (low, numbers))
    return Strip(made, cut, full)


def _running(age: str, light: str, over: float) -> np.ndarray:
    """The strip blurred over `over` px, two pixels a point, straight colours and alpha from 0 to 1, and after its end so much of its beginning that the last piece
    reaches into the first."""
    sharp = strip.sharp(age, light, 1, light in strip.DASHES and strip.melts(over))
    long = sharp.shape[1]
    # (As many strips one after the other as come to a whole number of its pixels.)
    made = strip.softened(np.concatenate([sharp] * (1 if long % 3 == 0 else 3), axis=1), over)
    return strip.coast.straight(np.clip(made.take(range(int(np.ceil(long / PIXEL)) + 2), axis=1, mode="wrap"), 0, 1))


def solid_from(alpha: np.ndarray) -> int:
    """The row of a running strip from which on it is solid all along, until it goes over into what lies under it."""
    last = round(ground_bake.AWAY[0] / PIXEL)
    return int(np.flatnonzero((alpha[:last] == 0).any(axis=1)).max(initial=-1)) + 1


def lies(channels) -> list[Lie]:
    """Every way the ground lies in the channels in which it moves, in the order in which they show it."""
    return list(dict.fromkeys(one for channel in channels for one in channel.lies))
