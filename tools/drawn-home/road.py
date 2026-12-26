"""How far the ground passes under the drawn figure, drawing by drawing (25 December 2026; docs/plans/2026-12-25-coast-and-pages.md,
section 3.2): the road of the scene Home moves back by exactly this, so his planted shoe and the road never part.

A shoe that stands on the ground moves back through the frame as the ground does. So each shoe within `near` pixels of the ground
line is followed from a drawing to the ones after it (`matches`): its strip on the ground is found again a few drawings later, by
the least difference of the pixels, to a part of a pixel. A shoe that lands is followed by its heel and one that leaves by its ball,
as the foot rolls over them. The road (`fit`) is then the speed at every drawing that explains all those moves best, with a little
stiffness so that it carries over the drawings where no shoe stands (a run's flight, a match that failed), and with less and less
weight for a match the others contradict. A loop's road runs round its seam.

`stances` says how well it did: each shoe's place on the road, drawing by drawing, from the same matches. `footprints` draws it
for the eye: time downward, place on the road across, the darkest ink near the ground. A shoe that keeps its place on the road is
an upright band; one that slides leans.

Used by pack.py (`pack.py road` measures and prints, `--footprints FOLDER` draws), which writes each clip's `road` into
App/DrawnHome/drawn-home.json and checks it there against the drawings.
"""
from __future__ import annotations

from dataclasses import dataclass

import numpy as np
from PIL import Image

# Points to a pixel of the drawings on a 402 x 874 point Home, where the child stands 196 points tall.
POINTS = 0.3486
# A strip of a shoe this many pixels wide is followed, this far up from the ground line's `near`.
STRIP = 60
RISE = 16
# The narrowest ink on the ground that counts as a shoe (pixels).
LEAST = 8
# How stiff the road is against the shoes' moves: enough to carry over a drawing or two without a match, not to smooth away what
# the shoe does (the older man's drawings hold for one at their loop's seam, and the road holds with them).
STIFFNESS = 0.03
# Under this many pixels a drawing he stands.
STANDS = 0.6
# A shoe's ink on the ground is at least this wide once it stands flat; the cane's tip is about 15 pixels.
SHOE = 40
# It stands flat where its ink on the ground is at least this share of its widest.
FLAT = 0.75


@dataclass(frozen=True)
class Gait:
    """How one clip is measured. `near`: how far over the ground line a planted shoe may stand (the far foot is drawn higher, for
    depth). `pace`: about how far the ground passes from one drawing to the next (pixels), which bounds the search. `spans`: how
    many drawings later a shoe is looked for. `worst`: the largest mean difference (0-255) that still counts as the same shoe:
    a shoe seen again a fifteenth of a second later has rolled further than after a thirtieth. `loops`: its last drawing leads to
    its first. `flies`: a run, off the ground between its steps."""

    near: int
    pace: float
    spans: tuple[int, ...] = (1, 2, 3, 4, 6)
    worst: float = 14
    loops: bool = True
    flies: bool = False


@dataclass(frozen=True)
class Match:
    """A shoe's strip of drawing `first` found again `span` drawings later, `moved` pixels further back; `error` the mean
    difference there, `left` and `width` the strip."""

    first: int
    span: int
    moved: float
    error: float
    left: int
    width: int


@dataclass(frozen=True)
class Stance:
    """One foot (or a cane's tip) on the ground: its first drawing, and for each of its drawings how wide its ink is there and how
    far it lies from its own mean place on the road (pixels, forward positive)."""

    first: int
    widths: list[int]
    slips: list[float]

    @property
    def shoe(self) -> bool:
        """A shoe, not a cane's tip."""
        return max(self.widths) >= SHOE

    def slip(self) -> float:
        """The farthest it lies from its place while it stands flat (pixels). As the heel lands and as the toe leaves, another part
        of the shoe touches the ground from drawing to drawing, and its place says nothing of the road."""
        flat = sorted(slip for slip, width in zip(self.slips, self.widths) if width >= FLAT * max(self.widths))
        return max(flat[-1] - flat[len(flat) // 2], flat[len(flat) // 2] - flat[0])


def grey(frame: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """A drawing's lightness over white, and its cover (0...1)."""
    cover = frame[..., 3] / 255
    return (frame[..., :3] @ np.array([0.3, 0.59, 0.11], dtype=np.float32)) * cover + 255 * (1 - cover), cover


def shoes(cover: np.ndarray, ground: int, near: int) -> list[tuple[int, int]]:
    """The runs of columns with ink within `near` pixels over the ground line (or just under it)."""
    band = (cover[ground - near:ground + 4] > 0.5).any(axis=0).astype(int)
    edges = np.flatnonzero(np.diff(np.concatenate([[0], band, [0]])))
    return [(int(a), int(b)) for a, b in zip(edges[::2], edges[1::2]) if b - a >= LEAST]


def find(strip_of: np.ndarray, within: np.ndarray, left: int, right: int, top: int, low: int, least: int, most: int):
    """How far back (to a part of a pixel) the patch of `strip_of` lies in `within`, and how well it fits; None where it is not there."""
    patch = strip_of[top:low, left:right]
    found: dict[tuple[int, int], float] = {}
    for moved in range(least, most + 1):
        a, b = left - moved, right - moved
        if a < 0 or b > within.shape[1]:
            continue
        for down in (-1, 0, 1):
            found[moved, down] = float(np.abs(patch - within[top + down:low + down, a:b]).mean())
    if not found:
        return None
    (moved, down), error = min(found.items(), key=lambda item: item[1])
    before, after = found.get((moved - 1, down)), found.get((moved + 1, down))
    if before is None or after is None:
        return None  # the best at the edge of the search is no best
    bend = before + after - 2 * error
    return moved + (0.5 * (before - after) / bend if bend > 1e-6 else 0.0), error


def matches(frames: list[np.ndarray], ground: float, gait: Gait) -> list[Match]:
    """Every shoe strip found again in the drawings after it."""
    pictures = [grey(f) for f in frames]
    line, count, out = int(round(ground)), len(frames), []
    for first, (here, cover) in enumerate(pictures):
        for start, end in shoes(cover, line, gait.near):
            for a, b in sorted({(start, min(end, start + STRIP)), (max(start, end - STRIP), end)}):
                for span in gait.spans:
                    if not gait.loops and first + span >= count:
                        continue
                    there = pictures[(first + span) % count][0]
                    reach = gait.pace * span
                    least = int(0.4 * reach) - 3 if gait.loops and span > 1 else -3
                    most = int((1.6 if gait.loops else 2.0) * reach) + 3
                    got = find(here, there, max(a - 3, 0), min(b + 3, here.shape[1]), line - gait.near - RISE, line + 3, least, most)
                    if got and got[1] < gait.worst:
                        out.append(Match(first, span, got[0], got[1], a, b - a))
    return out


def fit(found: list[Match], count: int, gait: Gait) -> np.ndarray:
    """The road's speed at every drawing (pixels to the next one): the least squares of the shoes' moves, with a little stiffness
    and less and less weight for a move the others contradict."""
    rows = np.zeros((len(found), count))
    moved = np.array([m.moved for m in found])
    weight = np.array([m.width / (m.error + 4) ** 2 / m.span for m in found])
    spread = np.sqrt([m.span for m in found])
    for index, match in enumerate(found):
        for step in range(match.span):
            rows[index, (match.first + step) % count] += 1
    bends = np.zeros((count if gait.loops else count - 2, count))
    for index in range(len(bends)):
        for step, share in enumerate((1, -2, 1)):
            bends[index, (index + step) % count] += share
    trust = np.ones(len(found))
    road = np.zeros(count)
    # Forgiving at first (8 pixels), then stricter and stricter: a drawing that holds, and the road with it, is not taken for a
    # mistake before the road has followed it.
    for least in np.geomspace(8, 0.5, 14):
        now = weight * trust
        left = rows.T @ (rows * now[:, None]) + STIFFNESS * now.sum() / count * (bends.T @ bends) + 1e-9 * np.eye(count)
        road = np.linalg.solve(left, rows.T @ (now * moved))
        off = np.abs(moved - rows @ road) / spread
        usual = max(float(np.median(off[trust > 0.5])) * 1.5 if (trust > 0.5).any() else 0, least)
        trust = 1 / (1 + (off / (2 * usual)) ** 2) ** 2
    return road


def agrees(match: Match, road: np.ndarray) -> bool:
    """Whether a match goes the road's way, to a quarter of it."""
    way = sum(road[(match.first + step) % len(road)] for step in range(match.span))
    return abs(match.moved - way) <= max(0.25 * way, 3)


def evenly(road: np.ndarray, found: list[Match]) -> np.ndarray:
    """A run's road: where no shoe is on the ground from a drawing to the next, evenly from the last step's speed to the next's."""
    count = len(road)
    stood = sorted({m.first for m in found if m.span == 1 and agrees(m, road)})
    at = np.array([k + turn * count for turn in (-1, 0, 1) for k in stood], dtype=float)
    return np.interp(np.arange(count), at, np.array([road[int(k) % count] for k in at]))


def stances(
    found: list[Match], frames: list[np.ndarray], ground: float, gait: Gait, road: np.ndarray
) -> list[Stance]:
    """Each foot's stance, its places from the matches that agree with the road to a quarter of their way."""
    count, line = len(frames), int(round(ground))
    runs = [shoes(grey(f)[1], line, gait.near) for f in frames]
    def run_at(index: int, left: float, right: float) -> int | None:
        best = [(min(right, b) - max(left, a), n) for n, (a, b) in enumerate(runs[index % count])]
        best = [pair for pair in best if pair[0] > 0]
        return max(best)[1] if best else None
    links: dict[tuple[int, int], list[tuple[tuple[int, int], float, float]]] = {}
    for m in found:
        if not agrees(m, road):
            continue
        way = sum(road[(m.first + s) % count] for s in range(m.span))
        a = run_at(m.first, m.left, m.left + m.width)
        b = run_at(m.first + m.span, m.left - m.moved, m.left + m.width - m.moved)
        if a is None or b is None:
            continue
        one, two = (m.first, a), ((m.first + m.span) % count, b)
        weight = m.width / (m.error + 4) ** 2 / m.span
        links.setdefault(one, []).append((two, way - m.moved, weight))
        links.setdefault(two, []).append((one, m.moved - way, weight))
    seen: set[tuple[int, int]] = set()
    out = []
    for begin in sorted(links):
        if begin in seen:
            continue
        group, wait = [], [begin]
        seen.add(begin)
        while wait:
            node = wait.pop()
            group.append(node)
            for other, _, _ in links[node]:
                if other not in seen:
                    seen.add(other)
                    wait.append(other)
        if len(group) < 4:
            continue
        place = {node: n for n, node in enumerate(group)}
        left, right = 1e-6 * np.eye(len(group)), np.zeros(len(group))
        for node in group:
            for other, off, weight in links[node]:
                i, j = place[node], place[other]
                left[i, i] += weight
                left[j, j] += weight
                left[i, j] -= weight
                left[j, i] -= weight
                right[j] += weight * off
                right[i] -= weight * off
        at = np.linalg.solve(left, right)
        # Round a loop's seam a stance goes on from its last drawing to its first: start after the widest gap.
        drawn = sorted({node[0] for node in group})
        gaps = [(drawn[(n + 1) % len(drawn)] - d) % count for n, d in enumerate(drawn)]
        first = drawn[(int(np.argmax(gaps)) + 1) % len(drawn)] if gait.loops else drawn[0]
        order = sorted(group, key=lambda node: (node[0] - first) % count)
        widths = [runs[k][n][1] - runs[k][n][0] for k, n in order]
        out.append(Stance(first, widths, [float(at[place[node]] - at.mean()) for node in order]))
    return out


def measure(
    frames: list[np.ndarray], ground: float, gait: Gait, before: list[np.ndarray] | None = None, after: list[np.ndarray] | None = None
) -> tuple[list[float], list[Stance]]:
    """A clip's road and its shoes' stances against it. `before` and `after`: the drawings of the walk it joins (on the same canvas),
    which lead the road over the join."""
    ahead = before or []
    whole = ahead + frames + (after or [])
    found = matches(whole, ground, gait)
    road = fit(found, len(whole), gait)
    if gait.flies:
        road = evenly(road, found)
    if not gait.loops:  # he stands at the end that joins no walk
        moving = np.flatnonzero(road >= STANDS)
        road[np.arange(len(road)) < moving[0]] = 0
        road[np.arange(len(road)) > moving[-1]] = 0
    road = np.maximum(road, 0)
    stood = [Stance(s.first - len(ahead), s.widths, s.slips) for s in stances(found, whole, ground, gait, road)]
    return [round(float(v), 2) for v in road[len(ahead):len(ahead) + len(frames)]], stood


def footprints(frames: list[np.ndarray], ground: float, near: int, road: list[float], rounds: int = 1, tall: int = 6) -> Image.Image:
    """Time downward, `tall` rows a drawing; place on the road across."""
    line, wide = int(round(ground)), frames[0].shape[1]
    way = float(sum(road)) * rounds
    sheet, at = [], way
    for _ in range(rounds):
        for frame, step in zip(frames, road):
            band = frame[line - near:line + 2]
            cover = band[..., 3:] / 255
            row = np.full((int(wide + way) + 80, 3), 255.0)
            left = max(int(round(way - at)), 0)
            row[left:left + wide] = (band[..., :3] * cover + 255 * (1 - cover)).min(axis=0)
            sheet.append(np.repeat(row[None], tall, axis=0))
            at -= step
    return Image.fromarray(np.concatenate(sheet).astype(np.uint8))
