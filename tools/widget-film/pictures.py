"""His pictures as the fonts hold them, and which channels share a font (docs/plans/2027-01-01-widget-film.md, 3.1, 5 and 6). A module; fonts.py builds the fonts.

**Painted** as every drawn clip has been since 26 December 2026 (tools/widget-bake/clip_bake.py): 0.21 px a figure unit, a binary alpha by a blue noise that is laid
out from his ground point, and one palette an age, here of `COLOURS`, chosen from all the pictures of the age. A drawing looks the same wherever it lies, so
each is painted once, by itself, and a font only says where.

**Cut.** A font holds every picture of its channels once, in one tile for all of them. The channels share most pictures (walking, sitting down, getting up), so fewer
fonts weigh less; but a file has to stay under 5 MiB, and a channel whose pictures reach far out must not widen the tile of the others, because sixty texts as
large as the tile are on the screen at once. `cut` tries every way. Who comes, goes and stays behind (`ALONE`) has fonts for that alone: in that one entry two
ages and the most timers are on the screen, so there the fonts and the tiles have to be small.
"""
from __future__ import annotations

import sys
from collections import Counter
from dataclasses import dataclass, replace
from functools import reduce
from operator import or_
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import footing  # noqa: E402
import letters  # noqa: E402
from channels import Channel, Look  # noqa: E402

import clip_bake as cb  # noqa: E402
import life  # noqa: E402
import numpy as np  # noqa: E402

#: The colours of an age: with 127 the fonts are a fifth lighter than with clip_bake's own 255, and the mean error goes from 4 levels of 255 to 4.4.
COLOURS = cb.COLOURS = 127
#: What a file may weigh (the repository check refuses 5 MiB and more), less a little for what `weight` only estimates.
MOST = 5 * 1024 * 1024 - 60_000
#: What his sixty layers may take (bytes, section 6): the medium widget's 35 MB less the ground's 16.8.
LAYERS, TEXTS = 18.2e6, 60
ALONE = ("arrive", "frames")
#: Two cuts weigh about the same when the one is no heavier than this much of the other; then the one with the smaller largest font is better: no phone has shown one over 0.6 MB yet.
ABOUT = 1.05
#: What a picture takes in a font beside its PNG: the words of its document, and its row in the tables.
WORDS = 380


@dataclass(frozen=True)
class Box:
    """Where ink lies round the place he stands at: px to the right and down, the last ones excluded."""
    left: int
    top: int
    right: int
    bottom: int

    def __or__(self, other: Box) -> Box:
        return Box(min(self.left, other.left), min(self.top, other.top), max(self.right, other.right), max(self.bottom, other.bottom))


@dataclass(frozen=True)
class Font:
    """The channels of a font, what it has to show (None, nobody, is no picture), and its tile."""
    channels: tuple[Channel, ...]
    looks: tuple[Look, ...]
    tile: cb.Tile


def paint(drawing: tuple[str, int | str]) -> tuple[np.ndarray, np.ndarray, cb.Tile]:
    """A drawing at the widget's size, by itself: its colours, where there is ink, and its tile."""
    picture, drawings = life.Picture(*drawing), footing.Drawings()       # (Drawings of its own: the one of footing.py keeps every picture open.)
    tile = cb.tile_of(life.Clip("", "rest", "", "", 1, (), (picture,), ""), drawings)
    colour, ink = cb.paint(drawings.frame(picture), drawings.ground(picture), tile)
    return np.rint(colour * 255).astype(np.uint8), ink, tile


def drawn(looks: list[Look]) -> dict[tuple, cb.Drawn]:
    """Every drawing of an age in its palette, by pack and number; where it lies is told from his ground point."""
    painted = {drawing: paint(drawing) for drawing in dict.fromkeys((look.pack, look.frame) for look in looks)}
    palette = cb.palette_of(np.concatenate([colour[ink] for colour, ink, _ in painted.values()]))
    made = {}
    for drawing, (colour, ink, tile) in painted.items():
        one = cb.store(colour / 255, ink, tile, palette)
        made[drawing] = replace(one, x=one.x - tile.x, y=one.y - tile.y)
    return made


def box(look: Look, pictures: dict[tuple, cb.Drawn]) -> Box:
    one = pictures[look.pack, look.frame]
    return Box(one.x + look.x, one.y, one.x + look.x + one.width, one.y + one.height)


def tile_of(ink: Box) -> cb.Tile:
    """The tile for ink in that box: with a clear pixel round it, and never wider than high, because the shutter over it is a square as high as the tile; what is
    wanting is clear room above him."""
    left, right, bottom = ink.left - 1, ink.right + 1, ink.bottom + 1
    top = min(ink.top - 1, bottom - (right - left))
    return cb.Tile(right - left, bottom - top, -left, -top)


def layers(tile: cb.Tile) -> int:
    return TEXTS * tile.width * tile.height * 4


def rules_weight(channel: Channel) -> int:
    """What the rules of a channel take in a font, by themselves."""
    reader = letters.Reader()
    for lane in channel.lanes():
        reader.add(channel.hours_of(lane), channel.read(channel.shows, lane))
    return sum(sum(letters.weight(step).values()) for step in reader.steps)


def cut(channels: list[Channel], pictures: dict[tuple, cb.Drawn]) -> list[Font]:
    """The channels of an age in fonts: of all ways in which every font is light enough and no tile too large, the lightest; and of those that are about as light the one whose
    largest font is the smallest."""
    looks = [tuple(dict.fromkeys(look for look in channel.shows if look)) for channel in channels]
    boxes = [reduce(or_, (box(look, pictures) for look in row)) for row in looks]
    whose: Counter = Counter()
    holders: dict[Look, int] = {}
    for n, row in enumerate(looks):
        for look in row:
            holders[look] = holders.get(look, 0) | 1 << n
    for look, held in holders.items():
        whose[held] += WORDS + 4 * len(pictures[look.pack, look.frame].png) // 3
    rules = [rules_weight(channel) for channel in channels]
    every = (1 << len(channels)) - 1

    def members(some: int) -> list[int]:
        return [n for n in range(len(channels)) if some >> n & 1]

    def tile(some: int) -> cb.Tile:
        return tile_of(reduce(or_, (boxes[n] for n in members(some))))

    weights = {}
    for some in range(1, every + 1):
        together = [channels[n].name for n in members(some)]
        if len(together) == 1 or not {*ALONE} & {*together} and layers(tile(some)) <= LAYERS:
            weight = sum(size for held, size in whose.items() if held & some) + sum(rules[n] for n in members(some))
            if weight <= MOST:
                weights[some] = weight

    def lightest(most: int) -> tuple[int, list[int]] | None:
        """The lightest way with no font over `most` bytes."""
        best: dict[int, tuple[int, list[int]]] = {0: (0, [])}
        for left in range(1, every + 1):
            first, rest = left & -left, left & ~(left & -left)
            part, ways = rest, []
            while True:                                                     # every part of `left` that holds its first channel
                one = part | first
                if weights.get(one, most + 1) <= most and left & ~one in best:
                    weight, fonts = best[left & ~one]
                    ways.append((weight + weights[one], [one, *fonts]))
                if not part:
                    break
                part = (part - 1) & rest
            if ways:
                best[left] = min(ways, key=lambda way: way[0])
        return best.get(every)

    found = lightest(MOST)
    if found is None:
        raise ValueError("a channel by itself is more than a file may weigh")
    limit = found[0] * ABOUT
    while (better := lightest(max(weights[one] for one in found[1]) - 1)) and better[0] <= limit:
        found = better
    fonts = []
    for some in sorted(found[1], key=lambda one: members(one)[0]):
        mine = [channels[n] for n in members(some)]
        fonts.append(Font(tuple(mine), tuple(dict.fromkeys(look for n in members(some) for look in looks[n])), tile(some)))
    return fonts
