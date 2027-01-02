"""The end of the older man's scarf when he has got up (patch.py).

In the take it hangs down his back as a straight band, with a cut end; at the rest it lies out behind him, wide in the middle and with its tip turned up. No search from pixel to pixel finds
the way from the one to the other, and a picture half the one and half the other shows both. So the outline of the one goes over into the outline of the other, point by point from the
knot to the tip, as cloth settles, and what is painted on both goes with it. Under the band his back was hidden: where the end leaves it, his back is the rest's, set where his own goes on
below.
"""
from __future__ import annotations

from dataclasses import dataclass

import cv2
import numpy as np

import raws

#: Everything here is done so many times as large as the clip's pictures, for the edges.
FINE = 2
#: Points along an edge of the end, and across it.
ALONG, ACROSS = 48, 6
#: Where the corners of the end are in a few pictures of the clip and in the rest (figure units, right and up): the outer and the inner one at the collar, the outer and the inner one
#: at the tip. In between they are found by what lies between; the outline is looked for next to them.
CORNERS = {107: ((-27.5, 1035), (-11, 1014), (-255, 690), (-209, 694)), 110: ((-41, 1059), (-19, 1039), (-236, 696), (-187, 699)), 112: ((-51, 1070), (-27, 1051), (-235, 696), (-170, 699)),
           114: ((-57, 1085), (-30, 1066), (-239, 702), (-152, 706)), 116: ((-67, 1087), (-40, 1078), (-222, 709), (-136, 713)), 118: ((-71, 1100), (-43, 1086), (-206, 706), (-121, 723)),
           119: ((-74, 1102), (-45, 1086), (-204, 706), (-116, 725)), 122: ((-75, 1101), (-43, 1092), (-204, 706), (-116, 725))}
AT_REST = ((-76, 1100), (-43, 1094), (-187, 701), (-133, 725))


@dataclass
class End:
    """The outline of the end: its outer and its inner edge from the collar to the tip (px)."""
    outer: np.ndarray
    inner: np.ndarray

    def about(self, outer: np.ndarray, inner: np.ndarray) -> "End":
        """The same end hanging from two other points."""
        return End(self.outer - self.outer[0] + outer, self.inner - self.inner[0] + inner)

    def towards(self, other: "End", much: float) -> "End":
        return End((1 - much) * self.outer + much * other.outer, (1 - much) * self.inner + much * other.inner)

    def net(self) -> np.ndarray:
        """The places of a net laid on it: [along, across]."""
        t = np.linspace(0, 1, ACROSS + 1)[None, :, None]
        return self.outer[:, None] * (1 - t) + self.inner[:, None] * t


def _scarf(picture: np.ndarray) -> np.ndarray:
    """Where his scarf is, its outline in ink with it."""
    rgb = np.where(picture[..., 3:] > 0.05, picture[..., :3] / np.maximum(picture[..., 3:], 0.05), 0)
    red = ((rgb[..., 0] - 1.9 * np.maximum(rgb[..., 1], rgb[..., 2])) > 0.02) & (picture[..., 3] > 0.5) & (rgb[..., 0] > 0.3)
    n, parts, stats, _ = cv2.connectedComponentsWithStats(red.astype(np.uint8), connectivity=4)
    return (parts == 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))).astype(np.uint8)


def _evenly(line: np.ndarray, soft: float) -> np.ndarray:
    """`ALONG` + 1 points at even steps on a line, its small waves smoothed away; its two ends stay."""
    reach = int(3 * soft)
    bell = np.exp(-(np.arange(-reach, reach + 1) / soft) ** 2 / 2)
    line = np.stack([np.convolve(np.concatenate([2 * c[0] - c[reach:0:-1], c, 2 * c[-1] - c[-2:-reach - 2:-1]]), bell / bell.sum(), "valid") for c in line.T], 1)
    long = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(line, axis=0).T))])
    at = np.linspace(0, long[-1], ALONG + 1)
    return np.stack([np.interp(at, long, line[:, c]) for c in (0, 1)], 1)


def traced(picture: np.ndarray, corners: tuple, origin: tuple[float, float], px: float) -> End:
    """The end in a picture, its edges on the outer side of the ink."""
    line = max(cv2.findContours(_scarf(picture), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)[0], key=len)[:, 0].astype(float)
    bell = np.exp(-(np.arange(-6, 7) / 2.5) ** 2)
    line = np.stack([np.convolve(np.concatenate([line[-6:, c], line[:, c], line[:6, c]]), bell / bell.sum(), "valid") for c in (0, 1)], 1)
    outward = np.roll(line, -3, 0) - np.roll(line, 3, 0)
    outward = np.stack([outward[:, 1], -outward[:, 0]], 1) / np.maximum(np.hypot(*outward.T), 1e-6)[:, None]
    if cv2.contourArea(np.float32(line)) > cv2.contourArea(np.float32(line + outward)):
        outward = -outward
    line = line + 1.6 * FINE * outward
    at = [int(np.argmin(np.hypot(line[:, 0] - (origin[0] + right * px), line[:, 1] - (origin[1] - up * px)))) for right, up in corners]

    def between(a: int, b: int) -> np.ndarray:
        """The shorter way round from one point of the outline to another."""
        n = len(line)
        on, back = (b - a) % n, (a - b) % n
        return line[[(a + k) % n for k in range(on + 1)]] if on <= back else line[[(a - k) % n for k in range(back + 1)]]

    return End(_evenly(between(at[0], at[2]), 12.0), _evenly(between(at[1], at[3]), 3.0))


def _places(net: np.ndarray, size: tuple[int, int]) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """For each pixel how far along and across a net it lies, and how much of it the net covers."""
    wide = net.copy()                                                       # the net goes on a little beyond its edges, for the pixels they run through
    for edge, next_ in ((0, 1), (-1, -2)):
        side = wide[:, edge] - wide[:, next_]
        wide[:, edge] += side / np.maximum(np.hypot(*side.T), 1e-6)[:, None] * 2
    more = 2 / np.maximum(np.hypot(*(net[:, 0] - net[:, 1]).T), 1e-6)
    across = np.repeat(np.arange(ACROSS + 1, dtype=float)[None], ALONG + 1, 0)
    across[:, 0] -= more
    across[:, -1] += more
    s, t, part = np.zeros(size, np.float32), np.zeros(size, np.float32), np.zeros(size, np.uint8)
    for i in range(ALONG):
        for j in range(ACROSS):
            for three in (((i, j), (i + 1, j), (i, j + 1)), ((i + 1, j + 1), (i + 1, j), (i, j + 1))):
                corners = np.array([wide[c] for c in three])
                own = np.zeros(size, np.uint8)
                x0, y0 = np.floor(corners.min(0) - 1).astype(int).clip(0)
                x1, y1 = np.ceil(corners.max(0) + 2).astype(int)
                small = own[y0:y1, x0:x1]
                cv2.fillConvexPoly(small, np.round((corners - (x0, y0)) * 16).astype(np.int32), 1, shift=4)
                ys, xs = np.nonzero(small)
                solve = np.linalg.pinv(np.column_stack([corners, np.ones(3)]))
                at = np.column_stack([xs + x0, ys + y0, np.ones(len(xs))]) @ solve
                s[ys + y0, xs + x0] = at @ np.array([c[0] for c in three], float)
                t[ys + y0, xs + x0] = at @ np.array([across[c] for c in three])
                part[ys + y0, xs + x0] = 1
    edge = np.concatenate([net[:, 0], net[::-1, -1]])
    large = np.zeros((size[0] * 4, size[1] * 4), np.uint8)
    cv2.fillPoly(large, [np.round(edge * 4 + 1.5).astype(np.int32)], 255)
    return s, t, cv2.resize(large, size[::-1], interpolation=cv2.INTER_AREA).astype(np.float32) / 255 * part


def _painted(picture: np.ndarray, end: End, s: np.ndarray, t: np.ndarray) -> np.ndarray:
    """What is painted on an end, seen on the net whose places are s and t. No alpha: what shows through it at its rim is its own ink."""
    net = np.float32(end.net())
    x = cv2.remap(net[..., 0], t, s, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
    y = cv2.remap(net[..., 1], t, s, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
    seen = cv2.remap(picture, x, y, cv2.INTER_LINEAR, borderValue=0)
    return seen[..., :3] / np.maximum(seen[..., 3:], 0.25)


def settled(pictures: dict[int, np.ndarray], rest: np.ndarray, origin: tuple[float, float], px: float) -> dict[int, np.ndarray]:
    """The pictures with the end of his scarf led to where the rest has it. All of them, and the rest, are laid alike: his ground point (px) and the scale are given."""
    size = rest.shape[:2]
    large = lambda p: np.clip(cv2.resize(p, None, fx=FINE, fy=FINE, interpolation=cv2.INTER_CUBIC), 0, 1)
    at, scale = ((origin[0] + 0.5) * FINE - 0.5, (origin[1] + 0.5) * FINE - 0.5), px * FINE
    there = large(rest)
    theirs = traced(there, AT_REST, at, scale)
    back = Back.of(there, theirs)
    first, last = min(pictures), max(pictures)
    clean = max(k for k in pictures if k <= 119)                            # after it the two ends were mixed when the clip was cut
    found, known = {}, sorted(CORNERS)
    for k in pictures:
        corners = [tuple(np.interp(k, known, [CORNERS[n][c][a] for n in known]) for a in (0, 1)) for c in range(4)]
        found[k] = traced(large(pictures[k]), corners, at, scale)
    made = {}
    for k, picture in pictures.items():
        much = raws_eased((k - first + 1) / (last - first + 2))
        here = large(picture)
        own = found[k] if k <= clean else found[clean].about(found[k].outer[0], found[k].inner[0])
        goal = own.towards(theirs.about(own.outer[0], own.inner[0]), much)
        s, t, covers = _places(goal.net(), here.shape[:2])
        source = (here, own) if k <= clean else (large(pictures[clean]), found[clean])
        paint = (1 - much) * _painted(*source, s, t) + much * _painted(there, theirs, s, t)
        bare = _without(here, found[k], goal, back, theirs, much, k <= clean)
        covers = covers * _under(covers.shape, own)
        new = covers[..., None] * np.dstack([np.clip(paint, 0, 1), np.ones(covers.shape, np.float32)]) + (1 - covers[..., None]) * bare
        small = np.clip(cv2.resize(new, size[::-1], interpolation=cv2.INTER_AREA), 0, 1)
        touched = cv2.resize((np.abs(new - here).max(2) > 0.02).astype(np.uint8), size[::-1], interpolation=cv2.INTER_NEAREST)
        touched = cv2.GaussianBlur(cv2.dilate(touched, np.ones((5, 5), np.uint8)).astype(np.float32), (0, 0), 1)[..., None]
        made[k] = picture * (1 - touched) + small * touched
    return made


def raws_eased(x: float) -> float:
    x = min(max(x, 0.0), 1.0)
    return x * x * (3 - 2 * x)


def _corner(picture: np.ndarray, first: int) -> int:
    """The row in which his vest ends at his back: the trousers, which are darker, begin there."""
    for y in range(first, picture.shape[0]):
        x = int(_left(picture, y)) + 5 * FINE
        if picture[y, x, 0] < 0.6 and picture[y + 4, x, 0] < 0.6:
            return y
    raise ValueError("no end of his vest")


def _left(picture: np.ndarray, y: int) -> float:
    """Where he begins in a row."""
    row = picture[y, :, 3]
    x = int(np.argmax(row > 0.5))
    return x - 1 + (0.5 - row[x - 1]) / max(row[x] - row[x - 1], 1e-3) if x else 0.0


def _yellow(picture: np.ndarray) -> np.ndarray:
    return (picture[..., 0] > 0.75) & (picture[..., 1] > 0.5) & (picture[..., 2] < 0.45) & (picture[..., 3] > 0.9)


@dataclass
class Back:
    """The line of his back at the rest from his collar to the corner of his vest: where it is in each row, and from which row on the end of the scarf hangs free of it."""
    rows: np.ndarray
    line: np.ndarray
    free: int

    @classmethod
    def of(cls, there: np.ndarray, theirs: End) -> "Back":
        first = int(theirs.inner[0][1]) + 6 * FINE
        corner = _corner(there, int(theirs.outer[-1][1]) + 20 * FINE)
        rows, yellow = np.arange(first, corner - 4 * FINE), _yellow(there)
        begins = []
        for y in rows:                                                      # the vest's first yellow beside the ink, sought from within, beginning beside that of the row before
            at = int(begins[-1] if begins else theirs.inner[:, 0].max()) + 5 * FINE
            while yellow[y, at] and at > 0:
                at -= 1
            begins.append(at + 1)
        begins = np.array(begins, float)
        clear = np.array([_left(there, y) for y in rows[-30 * FINE:]])
        ink = float(np.median(begins[-30 * FINE:] - clear))
        line = begins - ink
        line = np.convolve(np.pad(line, 12, "edge"), np.ones(25) / 25, "valid")
        inner = np.interp(rows, theirs.inner[:, 1], theirs.inner[:, 0])
        apart = np.nonzero((line - inner > 1.5 * FINE) & (rows < theirs.inner[:, 1].max()))[0]
        return cls(rows, line, int(rows[apart[0]]))


def _without(here: np.ndarray, end: End, goal: End, back: Back, theirs: End, much: float, clean: bool) -> np.ndarray:
    """Him without the end. What it hid of his back is drawn: the line is the rest's, set between his own collar and the corner of his vest, and goes over into his own line, which is to
    be seen below the end; its ink and the yellow beside it are his own. By and by all of the line is the rest's. Above, where the end lies on his back, the line follows its edge."""
    made = here.copy()
    net = end.net()
    beyond = net[-1] + 5 * FINE * _along(net[-1] - net[-4])                 # its cut end is a little round
    gone = np.zeros(here.shape[:2], np.uint8)
    cv2.fillPoly(gone, [np.round(np.concatenate([net[:, 0], beyond, net[::-1, -1]])).astype(np.int32)], 1)
    gone = cv2.dilate(gone, np.ones((4 * FINE + 1, 4 * FINE + 1), np.uint8))
    tip = int(max(end.outer[-1][1], end.inner[-1][1]))
    seen = tip + (9 if clean else 30) * FINE                                # the first row in which his own back is to be seen whole
    corner = _corner(here, tip + 20 * FINE)
    a, b = complex(*theirs.inner[0]), complex(back.line[-1], back.rows[-1])
    c, d = complex(*end.inner[0]), complex(_left(here, corner - 4 * FINE), corner - 4 * FINE)
    turned = c + (d - c) / (b - a) * (back.line + 1j * back.rows - a)
    rows = np.arange(int(end.inner[0][1]) + 2 * FINE, corner - 4 * FINE)
    line = np.interp(rows, turned.imag, turned.real)
    free = c.imag + (back.free - a.imag) * (d.imag - c.imag) / (b.imag - a.imag)
    own = np.array([_left(here, y) for y in rows])
    begun = int(np.searchsorted(rows, seen))
    off = own - line
    off[:begun] = off[begun:begun + 3 * FINE].mean() * np.array([raws_eased(i / max(begun, 1)) for i in range(begun)])
    want = line + (1 - much) * off
    near = np.interp(rows, goal.inner[:, 1], goal.inner[:, 0]) - 6 * FINE   # under the end there is no line to be seen; where it hangs free the line comes out from under it
    out = free - 12 * FINE
    near = np.where(rows < out, near, np.interp(out, rows, near) + 0.6 * (rows - out))
    want = np.minimum(want, near)
    # his own ink, and the yellow beside what is gone
    x = np.arange(here.shape[1], dtype=np.float32)
    reach = np.arange(-4 * FINE, 7 * FINE + 1)
    below = np.arange(begun + 2 * FINE, len(rows) - 6 * FINE)
    ink = np.mean([cv2.remap(here[rows[i]][None], np.float32(own[i] + reach)[None], np.zeros((1, len(reach)), np.float32), cv2.INTER_LINEAR)[0] for i in below], axis=0)
    ink = ink / np.maximum(ink[-1], 1e-3)
    ends = np.array([int(np.nonzero(gone[y])[0].max(initial=0)) for y in rows])
    mixed = (rows > tip - 90 * FINE) & (not clean)                          # there the other end shines through on his vest, a little way in
    ends = np.maximum(ends, (np.maximum(own, want) + np.where(mixed, 14, 2) * FINE).astype(int))
    beside = np.array([np.median(here[y, at + 2:at + 2 + 4 * FINE], axis=0) for y, at in zip(rows, ends)])
    good = (beside[:, 0] > 0.75) & (beside[:, 1] > 0.5) & (beside[:, 2] < 0.45)
    beside = np.stack([np.interp(rows, rows[good], beside[good, c]) for c in range(4)], 1)
    beside = np.stack([np.convolve(np.pad(c, 20, "edge"), np.ones(41) / 41, "valid") for c in beside.T], 1)
    for i, y in enumerate(rows):
        if i < begun:
            profile = np.stack([np.interp(x - want[i], reach, ink[:, c]) for c in range(4)], 1)
            drawn = profile * beside[i] * (x > want[i] - 4 * FINE)[:, None]
            inside = (x < ends[i] + 1)[:, None]
            row = np.where(inside, drawn, here[y])
            row = np.where(x[:, None] < want[i] - 4 * FINE, 0, row)
        else:
            row = _slid(here[y], x, own[i], want[i])
        made[y] = row
    above = np.arange(here.shape[0]) < rows[0]
    left = (x < end.inner[0][0])[None, :]
    under = _under(here.shape[:2], end)
    made[above] = np.where(((gone > 0) & left & (under >= 1))[above][..., None], 0, here[above])
    return made


def _under(size: tuple[int, int], end: End) -> np.ndarray:
    """How far each pixel lies below the line in which the end comes out from under his collar, from 0 to 1 over a few pixels: above it everything stays as it is."""
    (x0, y0), (x1, y1) = end.outer[0], end.inner[0]
    along = np.array([x1 - x0, y1 - y0]) / np.hypot(x1 - x0, y1 - y0)
    x, y = raws.grid(*size)
    deep = -(x - x0) * along[1] + (y - y0) * along[0]
    return np.clip((deep - 1.5 * FINE) / (2 * FINE), 0, 1)


def _along(way: np.ndarray) -> np.ndarray:
    return way / np.maximum(np.hypot(*way.T), 1e-6)[:, None]


def _slid(row: np.ndarray, x: np.ndarray, line: float, want: float) -> np.ndarray:
    """A row with his back's line brought from one place to another; what lies further in, where his sleeve begins, stays."""
    far = 30 * FINE
    at = np.interp(x, [want - 50, want, max(want, line) + far, x[-1] + 1], [line - 50, line, max(want, line) + far, x[-1] + 1])
    return cv2.remap(row[None], np.float32(at)[None], np.zeros((1, len(x)), np.float32), cv2.INTER_LINEAR, borderValue=0)[0]
