"""The ground that goes back under him (docs/plans/2027-01-01-widget-film.md, section 3.4): one strip for each age and light, the widget's own path
with its grass, which joins itself. A module; film.py draws with it and the fonts will be made of it.

- **One ground for all ages.** From place 0 on, the strips of the three ages show the same `SAME` pixels, and these are the still
  coast's own (tools/coast/bake.py). What an age's strip has beyond them goes back to its beginning: there the coast's path and its grass end as
  they end in the source, where each joins its own beginning, and they go over from one into the other along the line on which the two are
  most alike (`seam`, the same line in every light).
- **Sharp at a rest, soft while it runs.** A tenth of a second takes it back by up to 8 points, and a sharp stone flickers then. `soft` blurs it along
  the road by half a step and keeps two pixels a point. `reach()` says how far for each speed: a ground that hardly moves any more and still looks
  as in full walk would snap into focus at the stand, so a stop goes through a second, weaker one.
- **The still one under it** is the same strip cut off above `cut()`, the row from which the soft one is solid everywhere, so that no grass of it
  stands still beside the moving one.
- **A road not known** (the pale lights) has its dashes in the strip, along the line he walks on. While he runs they melt into one faint line (`melts`).

Rows are ground_bake.py's: the line he walks on is `LINE` rows down, the strip `HEIGHT` rows high; under it the road's own colours run on.
"""
from __future__ import annotations

import sys
from functools import lru_cache
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "widget-bake")]
import footing  # noqa: E402
import ground_bake  # noqa: E402

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

coast = ground_bake.coast
LINE, HEIGHT = ground_bake.LINE, ground_bake.HEIGHT
#: The widest widget, in px: what every age's strip shows alike.
SAME = 1160
LIGHTS = ("clear", "cloudy", "rain", "night", "pale", "pale-night")
#: How wide the going over from one picture into the other is, in px, and the strip's pixels a point on the phone, at a rest too.
FEATHER, SOFT_SCALE = 5, 2
#: Up to this speed (px a tenth) the running strip is sharp, and up to this share of the walk's pace it is blurred by half of what it is then.
SLOW = (3, 0.45)
#: From so many times the walk's pace on it is a run, and the run's own pace, half of which the strip is blurred by then.
FAST, RUN = 1.3, {"child": 45, "middle": 45, "old": 0}
#: The dashes of a road not known (px): so long, every so far, so thick, with round ends that reach beyond; their ink by light and how strong it is
#: (SceneCoastLight). Twice as long as the widget draws them today (SceneTheme.dashedGroundPattern): the ground goes 24 px a tenth, and over dashes
#: 30 px apart the eye saw them creep forward with him. The same on every strip up to `SAME_DASHES`, then spread evenly to its end.
DASH, EVERY, THICK, SAME_DASHES = 36, 60, 4.5, 1200
DASHES, STRENGTH = {"pale": (0x2B, 0x26, 0x20), "pale-night": (0xF2, 0xEA, 0xD8)}, 0.6


@lru_cache(None)
def natural(layer: str, light: str, fine: int = 1) -> np.ndarray:
    """A layer of the still coast in its own length, premultiplied, `fine` times the widget's pixels."""
    long = round(coast.LAYERS[layer]["length"] * coast.WIDGET_PIXELS)
    made, _ = coast.widget_strip(layer, coast.lights_of(layer)[light], pixels=coast.WIDGET_PIXELS * fine, width=long * fine)
    return coast.premultiplied(made)


@lru_cache(None)
def seam(layer: str, length: int) -> np.ndarray:
    """For each row the column (px from `SAME`) at which a strip `length` long goes over from the coast as it runs on to the coast as it ends:
    the path from the top row to the lowest on which the two differ least, a pixel sideways at the most from row to row. Found in the
    clear light, and the same in all."""
    art = natural(layer, "clear")
    long, room = art.shape[1], length - SAME
    on = art[:, np.arange(SAME, length) % long]
    ends = art[:, (np.arange(SAME, length) - length) % long]
    apart = np.abs(on - ends).sum(axis=-1)
    apart = np.stack([np.convolve(row, np.ones(5) / 5, "same") for row in apart])
    apart[:, :FEATHER + 1] = apart[:, room - FEATHER - 1:] = 1e3
    spent = apart.copy()
    for row in range(1, len(spent)):
        before = np.pad(spent[row - 1], 1, constant_values=1e6)
        spent[row] += np.minimum(np.minimum(before[:-2], before[1:-1] - 1e-6), before[2:])
    at = [int(spent[-1].argmin())]
    for row in range(len(spent) - 2, -1, -1):
        near = range(max(at[-1] - 1, 0), min(at[-1] + 2, room))
        at.append(min(near, key=lambda x: (spent[row, x], abs(x - at[-1]))))
    return np.array(at[::-1])


def closed(layer: str, light: str, length: int, fine: int = 1) -> np.ndarray:
    """A layer as long as the strip, so that it joins itself: premultiplied."""
    art = natural(layer, light, fine)
    long, same, whole = art.shape[1], SAME * fine, length * fine
    made = np.zeros((art.shape[0], whole, 4))
    made[:, :same] = art[:, :same]
    across = np.arange(same, whole)
    on, ends = art[:, across % long], art[:, (across - whole) % long]
    line = np.repeat(seam(layer, length), fine)[:art.shape[0]] * fine
    line = np.pad(line, (0, art.shape[0] - len(line)), mode="edge")
    share = np.clip((across - same + 0.5 - line[:, None]) / (FEATHER * fine) + 0.5, 0, 1)[..., None]
    made[:, same:] = on * (1 - share) + ends * share
    return made


@lru_cache(None)
def below(light: str) -> tuple[tuple[int, int, int], ...]:
    """The still ground under the strip: the coast's own colours, a stop every `ground_bake.STOP` rows from `ground_bake.AWAY` on. Taken from what
    all ages share, so that it is the same for all."""
    art = coast.straight(_together(light, SAME, 1))
    means = coast.smooth_rows(art[ground_bake.AWAY[0]:, :, :3].mean(axis=1), ground_bake.STOP // 2)
    return tuple(tuple(int(round(value * 255)) for value in means[min(row, len(means) - 1)])
                 for row in range(0, len(means) + ground_bake.STOP, ground_bake.STOP))


@lru_cache(None)
def dashes(length: int, fine: int = 1, melted: bool = False) -> np.ndarray:
    """How much of each pixel of the strip's uppermost rows a dash covers, 0 to 1. `melted`: all of them drawn out into one line, as faint as their gaps make it."""
    begin = [EVERY * k for k in range(SAME_DASHES // EVERY)]
    more = round((length - SAME_DASHES) / EVERY)
    period = (length - SAME_DASHES) / more
    spans = [(x, x + DASH) for x in begin] + [(SAME_DASHES + period * k, SAME_DASHES + period * k + DASH * period / EVERY) for k in range(more)]
    x = (np.arange(length * fine) + 0.5) / fine
    beside = np.min([np.abs((x - (a + b) / 2 + length / 2) % length - length / 2) - (b - a) / 2 for a, b in spans], axis=0).clip(0)
    off = (np.arange(round((LINE + 2 * THICK) * fine)) + 0.5) / fine - LINE
    cover = np.clip((THICK / 2 - np.hypot(off[:, None], beside[None])) * fine + 0.5, 0, 1)
    return np.repeat(cover.mean(axis=1, keepdims=True), cover.shape[1], axis=1) if melted else cover


def melts(over: float) -> bool:
    """Whether the dashes are one line in the strip blurred over `over` px, which is half of what the ground goes in a tenth. Where that is more than half the
    way from one dash to the next (the child's dash, the runs), the eye, which takes the nearest dash for the same one, would see them go the wrong way."""
    return 2 * over > EVERY / 2


def _together(light: str, length: int, fine: int, melted: bool = False) -> np.ndarray:
    """The path, the dashes of one that is not known, and the grass over it, premultiplied."""
    path, grass = (natural(name, light, fine)[:, :SAME * fine] if length == SAME else closed(name, light, length, fine) for name in ("path", "bank"))
    if light in DASHES and length != SAME:
        cover = dashes(length, fine, melted)[..., None] * STRENGTH
        path = np.copy(path)
        path[:len(cover)] = path[:len(cover)] * (1 - cover) + np.array([*(c / 255 for c in DASHES[light]), 1]) * cover * path[:len(cover), :, 3:]
    down = round((LINE + ground_bake.GRASS) * fine)
    art = np.zeros((down + len(grass), length * fine, 4))
    art[:len(path)] = path
    art[down:] = grass + art[down:] * (1 - grass[..., 3:])
    return art


@lru_cache(8)
def sharp(age: str, light: str, fine: int = 1, melted: bool = False) -> np.ndarray:
    """The strip as it stands: straight colours and alpha, 0 to 1. As ground_bake.painted_strip: low down it goes over into the colours that
    stand still under it, so that nothing there stands out against them; its edge against the sky is firm. `melted`: with the dashes drawn out."""
    art = coast.straight(_together(light, footing.read()[age].strip, fine, melted))[:HEIGHT * fine]
    rows = (np.arange(len(art)) + 0.5) / fine

    def eased(first: float, last: float) -> np.ndarray:
        share = np.clip((rows - first) / (last - first), 0, 1)
        return (share * share * (3 - 2 * share))[:, None, None]

    low = eased(*ground_bake.FOOT)
    still = np.stack([np.interp(rows, [ground_bake.AWAY[0] + ground_bake.STOP * k for k in range(len(below(light)))],
                                [stop[c] / 255 for stop in below(light)]) for c in range(3)], axis=-1)[:, None]
    art[..., :3] = art[..., :3] * (1 - low) + still * low
    top, (weak, firm) = ground_bake.EDGE * fine, ground_bake.FIRM
    art[:top, :, 3] = np.clip((art[:top, :, 3] - weak) / (firm - weak), 0, 1)
    art[..., 3:] *= 1 - eased(*ground_bake.AWAY)
    return art


def reach(age: str, speed: int) -> float:
    """Over how many px of the road the strip is blurred while it goes back `speed` px in a tenth."""
    pace = footing.read()[age].pace
    if speed > FAST * pace:
        return RUN[age] / 2
    return 0 if speed <= SLOW[0] else pace / 4 if speed <= SLOW[1] * pace else pace / 2


@lru_cache(12)
def soft(age: str, light: str, over: float | None = None, fine: int = 1) -> np.ndarray:
    """The strip while it runs, `SOFT_SCALE` pixels a point (times `fine`), premultiplied: blurred along the road over `over` px (None: half a step
    of the walk)."""
    over = footing.read()[age].pace / 2 if over is None else over
    return softened(sharp(age, light, fine, light in DASHES and melts(over)), over * fine)


def softened(art: np.ndarray, reach: float) -> np.ndarray:
    """A strip blurred along the road over `reach` of its pixels, and with `SOFT_SCALE` pixels for each three of them; premultiplied."""
    art = coast.premultiplied(art)
    if reach > 1:
        sides = int(np.ceil(reach / 2)) + 1
        across = np.arange(-sides, sides + 1)
        weights = np.clip(reach / 2 + 0.5 - np.abs(across), 0, 1)
        weights = np.convolve(weights, [0.25, 0.5, 0.25], "same")       # no hard ends: a box rings on a sharp stone
        weights /= weights.sum()
        art = sum(weight * np.roll(art, x, axis=1) for x, weight in zip(across, weights) if weight > 0)
    high, long = round(art.shape[0] * SOFT_SCALE / 3), round(art.shape[1] * SOFT_SCALE / 3)
    beside = np.concatenate([art] * 3, axis=1)
    planes = [Image.fromarray(beside[..., c].astype(np.float32), "F").resize((long, high), Image.BOX, (art.shape[1], 0, 2 * art.shape[1], art.shape[0]))
              for c in range(4)]
    return np.stack([np.asarray(plane, float) for plane in planes], axis=-1)


@lru_cache(None)
def cut(age: str) -> int:
    """The row (at three pixels a point) from which the moving strip is solid all along: the still one under it begins there."""
    alpha = soft(age, "clear")[..., 3].min(axis=1)
    rows = np.flatnonzero(alpha < 0.995)
    rows = rows[rows < ground_bake.AWAY[0] * SOFT_SCALE / 3]
    return int(np.ceil((rows.max() + 1) * 3 / SOFT_SCALE)) if len(rows) else 0
