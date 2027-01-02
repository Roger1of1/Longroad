#!/usr/bin/env python3
"""The child's run in the colours of his walk (1 January 2027; docs/handoffs/living-actions.md, "Small acts made from the drawings").

The drawings of his run (tools/widget-bake/drawn-ages/child-run4-2s) show the same child, but his trousers are nearly black there, his coat has
orange blots and the collar of his scarf is pale. Beside the walk that reads as another drawing. `in_the_walks_colours` gives each of the four
things he wears the walk's colour and half of its own light and shade; his outline, his face, his hands and his hair stay as they are.

What is what is told by the colour and the place: the coat is yellow, the scarf red, the trousers hang together below the coat's hem, the shoes
are beyond the light socks. Where a raised shoe lies over the other leg there is no sock between them: its outline is given (`OVER`).
"""
from __future__ import annotations

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

#: Each thing's colour in the walk (the median over its pictures), how much brighter than in the run it is there, and how much of the run's own
#: light and shade is kept.
COLOURS = {
    "trousers": ((121, 77, 63), (1.40, 1.20, 1.22), 0.45),
    "shoes": ((91, 83, 76), (0.80, 0.81, 0.83), 0.6),
    "coat": ((253, 214, 101), (1.0, 1.035, 1.12), 0.5),
    "scarf": ((187, 62, 62), (1.0, 0.82, 0.90), 0.7),
}
#: The raised shoe where it lies over the other leg, by the picture of child.run: its outline, in px from his ground point.
OVER = {
    4: [(-18, -82), (0, -102), (10, -98), (8, -80), (15, -60), (12, -51), (2, -52), (-12, -68)],
    7: [(-66, -139), (-58, -142), (-38, -141), (-39, -118), (-31, -119), (-34, -108), (-47, -80), (-52, -75), (-58, -74), (-62, -92)],
    11: [(-31, -94), (-18, -102), (-5, -105), (10, -104), (8, -98), (30, -88), (26, -72), (31, -59), (30, -51), (22, -49), (9, -56), (3, -70)],
    14: [(-16, -117), (-8, -118), (-8, -110), (3, -98), (6, -94), (6, -82), (13, -62), (12, -50), (5, -48), (-2, -55), (-8, -65), (-17, -80), (-17, -100)],
}


def soft(mask: np.ndarray, radius: float) -> np.ndarray:
    """The mask as a share 0 ... 1 with a soft edge."""
    return np.asarray(Image.fromarray(mask.astype(np.uint8) * 255).filter(ImageFilter.GaussianBlur(radius)), np.float32) / 255


def pieces(solid: np.ndarray) -> list[np.ndarray]:
    """The connected parts of `solid`, the largest first."""
    parent = [0]

    def root(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    number, before = np.zeros(solid.shape, int), []
    for y in range(solid.shape[0]):
        row, now = np.flatnonzero(np.diff(np.concatenate([[False], solid[y], [False]]).astype(np.int8))), []
        for x0, x1 in zip(row[::2].tolist(), row[1::2].tolist()):
            parent.append(len(parent))
            now.append((len(parent) - 1, x0, x1))
            for other, a0, a1 in before:
                if a0 < x1 and x0 < a1:
                    parent[root(now[-1][0])] = root(other)
            number[y, x0:x1] = now[-1][0]
        before = now
    number = np.array([root(i) for i in range(len(parent))])[number]
    names, sizes = np.unique(number[solid], return_counts=True)
    return [number == names[i] for i in sorted(range(len(names)), key=lambda i: (-sizes[i], i))]


def things(picture: np.ndarray, k: int, ground: tuple[float, float]) -> dict[str, np.ndarray]:
    """Where the coat, the scarf, the trousers and the shoes are in picture k of the run (bytes, his ground point at `ground`)."""
    colour = picture[..., :3].astype(np.float32) / 255
    most, least = colour.max(axis=2), colour.min(axis=2)
    spread = most - least + 1e-6
    r, g, b = (colour[..., i] for i in range(3))
    hue = 60 * np.where(most == r, ((g - b) / spread) % 6, np.where(most == g, (b - r) / spread + 2, (r - g) / spread + 4))
    strong = spread / (most + 1e-6)
    row = np.arange(picture.shape[0])[:, None] - ground[1]
    inked = picture[..., 3] > 60

    yellow = inked & (most > 0.5) & ((hue > 40) & (hue < 60) & (strong > 0.22) | (hue > 28) & (hue <= 40) & (strong > 0.52))
    hem = np.percentile(np.where(pieces(yellow)[0])[0], 99.8) - ground[1]
    sock = np.zeros_like(inked)
    for piece in pieces(soft(inked & (row > hem + 40) & (most > 0.66), 1.5) > 0.3):
        if piece.sum() >= 330:                                         # smaller ones are lights on the trousers
            sock |= piece
    dark = inked & (row > hem - 3) & ~sock & ~(yellow & (row < hem + 12))
    if k in OVER:
        shoe = Image.new("L", picture.shape[1::-1], 0)
        ImageDraw.Draw(shoe).polygon([(x + ground[0], y + ground[1]) for x, y in OVER[k]], fill=1)
        dark &= np.asarray(shoe) == 0
    trousers = pieces(dark)[0]
    # The red that hangs together, its collar's pale lights with it: his cheeks and his hair are other pieces.
    red = inked & (row < -300) & ((hue < 10) | (hue > 335)) & (strong > 0.22) & (most > 0.3)
    scarf = pieces(red & (row > -495))[0]
    return {
        "trousers": trousers,
        "shoes": inked & (row > hem + 60) & ~trousers & (most < 0.8),
        "coat": yellow & (row > -440) & (row < hem + 14),                # his chin is a little yellow too
        "scarf": scarf,
    }


def in_the_walks_colours(picture: np.ndarray, k: int, ground: tuple[float, float]) -> np.ndarray:
    """Picture k of the run (bytes) in the walk's colours."""
    colour = picture[..., :3].astype(np.float32)
    where = things(picture, k, ground)
    for name, (walks, brighter, own) in COLOURS.items():
        share, aim = soft(where[name], 0.8)[..., None], np.array(walks, np.float32)
        colour = colour * (1 - share) + (aim + (colour * np.array(brighter, np.float32) - aim) * own) * share
    return np.concatenate([np.clip(colour + 0.5, 0, 255).astype(np.uint8), picture[..., 3:]], axis=2)
