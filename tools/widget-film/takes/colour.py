"""The colours of his things, and bringing those of a take to those of the widget's own drawings: one slow gain a channel for each thing, never a flicker."""
from __future__ import annotations

import colorsys
from functools import lru_cache

import cv2
import numpy as np

import stage as S

#: His things by age: hue from, to (degrees), saturation from, to, value from, to, and between which shares of his height (0 the top of his hair, 1 the ground) they are looked for.
THINGS = {
    "child": {"coat": ((36, 56), (0.35, 1.0), (0.62, 1.0), (0.18, 0.75)), "scarf": ((345, 372), (0.55, 1.0), (0.45, 0.95), (0.1, 0.6)),
              "hair": ((6, 24), (0.42, 0.9), (0.25, 0.75), (0.0, 0.3)), "skin": ((18, 46), (0.05, 0.36), (0.86, 1.0), (0.0, 0.85)),
              "trousers": ((4, 30), (0.3, 0.75), (0.2, 0.62), (0.45, 0.96)), "shoes": ((0, 360), (0.0, 0.45), (0.1, 0.52), (0.88, 1.05))},
}


def hsv(p: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Hue, saturation and value of the picture's own colours, and where he is opaque."""
    a = p[..., 3]
    c = np.where(a[..., None] > 0.05, p[..., :3] / np.maximum(a[..., None], 0.05), 0)
    return cv2.cvtColor(np.clip(c, 0, 1).astype(np.float32), cv2.COLOR_RGB2HSV), c


def extent(p: np.ndarray) -> tuple[int, int]:
    rows = np.nonzero((p[..., 3] > 0.5).any(1))[0]
    return int(rows[0]), int(rows[-1])


def masks(p: np.ndarray, age: str, top: float | None = None) -> dict[str, np.ndarray]:
    """Where each of his things is, hard; `top`: the row of the top of his hair."""
    q, _ = hsv(p)
    h, s, v = q[..., 0], q[..., 1], q[..., 2]
    top = extent(p)[0] if top is None else top
    share = (S.GY - top) / (S.ORIGIN[1] - top)
    made = {}
    for name, (hue, sat, val, place) in THINGS[age].items():
        near = ((h >= hue[0]) & (h <= hue[1])) | ((h + 360 >= hue[0]) & (h + 360 <= hue[1])) if hue[1] > 360 else (h >= hue[0]) & (h <= hue[1])
        made[name] = near & (s >= sat[0]) & (s <= sat[1]) & (v >= val[0]) & (v <= val[1]) & (share >= place[0]) & (share <= place[1]) & (p[..., 3] > 0.98)
    return made


def means(p: np.ndarray, age: str) -> dict[str, np.ndarray]:
    """The middle colour of each thing (0 to 255), and how many pixels it has."""
    _, c = hsv(p)
    made = {}
    for name, m in masks(p, age).items():
        m = cv2.erode(m.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
        made[name] = np.append(np.median(c[m], 0) * 255, m.sum()) if m.sum() > 60 else np.array([np.nan] * 3 + [0])
    return made


@lru_cache(None)
def own(age: str) -> dict[str, np.ndarray]:
    """The colours of his things in the walk, over its round."""
    rows = [means(S.walk(age, k), age) for k in range(0, S.ROUND[age], 3)]
    return {name: np.nanmedian([r[name][:3] for r in rows], 0) for name in THINGS[age]}


# ---- a brown patch on the coat

#: By age: the coat's hue (degrees), and how much browner than its middle colour a place may be (levels of 255: the red it lacks, less a quarter of the blue it lacks: a wash
#: that is only more yellow is the painter's) before it is brought back: from, and from where on wholly (`BACK` of the way).
COAT = {"child": ((30, 62), 4.5, 11.0), "middle": ((28, 60), 30.0, 44.0), "old": ((28, 60), 26.0, 40.0)}
BACK = 0.88


def brown(p: np.ndarray, age: str, middle: np.ndarray | None = None, within: np.ndarray | None = None) -> tuple[np.ndarray, np.ndarray]:
    """What the coat's brown patches lack against its middle colour (three channels, to be added), at half size, and that middle colour. The ink is left out of the measure."""
    (low, high), begin, whole = COAT[age]
    h, w = S.H // 2, S.W // 2
    half = cv2.resize(p, (w, h), interpolation=cv2.INTER_AREA)
    a = half[..., 3:]
    c = np.where(a > 0.05, half[..., :3] / np.maximum(a, 0.05), 0).astype(np.float32)
    q = cv2.cvtColor(np.clip(c, 0, 1), cv2.COLOR_RGB2HSV)
    light = c @ np.array([0.299, 0.587, 0.114], np.float32)
    line = cv2.morphologyEx(light, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8)) - light > 0.05
    cloth = (q[..., 0] > low) & (q[..., 0] < high) & (q[..., 1] > 0.3) & (q[..., 2] > 0.5) & (a[..., 0] > 0.98) & ~line
    if within is not None:
        cloth &= within
    cloth = cv2.erode(cloth.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(np.float32)
    if cloth.sum() < 400:
        return np.zeros((h, w, 3), np.float32), np.array([np.nan] * 3, np.float32)
    if middle is None:
        middle = np.median(c[cloth > 0], 0)
    weight = blur_half(cloth, 1.6)
    base = np.stack([blur_half(c[..., k] * cloth, 1.6) for k in range(3)], -1) / np.maximum(weight, 1e-3)[..., None]
    lacks = (middle - base) * 255
    much = lacks[..., 0] - 0.25 * np.maximum(lacks[..., 2], 0)
    share = BACK * np.clip((much - begin) / (whole - begin), 0, 1)
    share = BACK * (share / BACK) ** 2 * (3 - 2 * share / BACK) * np.clip(weight / 0.25, 0, 1)
    there = np.clip(weight / 0.25, 0, 1)[..., None]
    return blur_half((middle - base) * share[..., None] * there, 1.0), middle


def blur_half(p: np.ndarray, sigma: float) -> np.ndarray:
    return cv2.GaussianBlur(p, (0, 0), sigma)


def even_coat(pictures: list, age: str, within: list | None = None, reach: int = 3) -> list:
    """The pictures without brown patches on the coat. What is added is smoothed over `reach` pictures on either side, each carried along with his movement, so that it
    never flickers; the ink keeps its darkness, and a wash as soft as the walk's own stays."""
    small = lambda p: cv2.resize(S.grey(p), (S.W // 4, S.H // 4), interpolation=cv2.INTER_AREA)
    first = [brown(p, age, None, None if within is None else within[i])[1] for i, p in enumerate(pictures)]
    first = np.array(first)
    for c in range(3):
        ok = ~np.isnan(first[:, c])
        first[:, c] = np.interp(np.arange(len(first)), np.nonzero(ok)[0], first[ok, c])
    k = np.exp(-0.5 * (np.arange(-20, 21) / 8.0) ** 2)
    pad = np.pad(first, ((20, 20), (0, 0)), mode="edge")
    middles = np.stack([np.convolve(pad[:, c], k / k.sum(), "valid") for c in range(3)], -1).astype(np.float32)
    lacks = [cv2.resize(brown(p, age, middles[i], None if within is None else within[i])[0], (S.W // 4, S.H // 4), interpolation=cv2.INTER_AREA) for i, p in enumerate(pictures)]
    greys = [small(p) for p in pictures]
    gx, gy = np.meshgrid(np.arange(S.W // 4, dtype=np.float32), np.arange(S.H // 4, dtype=np.float32))
    dis = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_FAST)
    dis.setFinestScale(0)
    steps = [(dis.calc(greys[i + 1], greys[i], None), dis.calc(greys[i], greys[i + 1], None)) for i in range(len(pictures) - 1)]
    made = []
    for i, p in enumerate(pictures):
        total, weight = lacks[i].copy(), 1.0
        for way in (-1, 1):
            gone = np.zeros((S.H // 4, S.W // 4, 2), np.float32)
            for j in range(1, reach + 1):
                k0 = i + way * j
                if not 0 <= k0 < len(pictures):
                    break
                v = steps[k0][0] if way < 0 else steps[k0 - 1][1]            # from the picture nearer to i to the one farther away
                gone = gone + cv2.remap(v, gx + gone[..., 0], gy + gone[..., 1], cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
                w = float(np.exp(-0.5 * (j / (reach / 1.6)) ** 2))
                total += w * cv2.remap(lacks[k0], gx + gone[..., 0], gy + gone[..., 1], cv2.INTER_LINEAR, borderValue=0)
                weight += w
        add = cv2.resize(total / weight, (S.W, S.H), interpolation=cv2.INTER_LINEAR)
        if np.abs(add).max() < 0.004:
            made.append(p)
            continue
        q, c = hsv(p)
        light = c @ np.array([0.299, 0.587, 0.114], np.float32)
        ink = cv2.morphologyEx(light, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8)) - light
        keep = np.clip(1 - (ink - 0.04) / 0.10, 0, 1) * ((q[..., 0] > COAT[age][0][0] - 6) & (q[..., 0] < COAT[age][0][1] + 6))      # ink stays ink, a hand before the coat a hand
        if within is not None:
            keep = keep * cv2.resize(within[i].astype(np.float32), (S.W, S.H), interpolation=cv2.INTER_LINEAR)
        made.append(S.tidy(np.dstack([p[..., :3] + add * (keep * p[..., 3])[..., None], p[..., 3]])))
    return made


# ---- the legs of the child's takes

def legs(p: np.ndarray) -> np.ndarray:
    """The child's takes give the far leg a rusty shin and a black-brown shoe; the walk's own drawings have one plum brown and grey shoes. Each pixel of the trousers keeps its
    lightness and gets at least the walk's share of green and blue at that lightness; a shoe darker than the walk's is lightened as a whole, its drawing kept."""
    y0 = int(S.ORIGIN[1] - 480 * S.PX["child"])
    part = p[y0:]
    a = part[..., 3]
    c = np.where(a[..., None] > 0.05, part[..., :3] / np.maximum(a[..., None], 0.05), 0).astype(np.float32)
    q = cv2.cvtColor(np.clip(c, 0, 1), cv2.COLOR_RGB2HSV)
    light = c @ LUMA
    red = np.maximum(c[..., 0], 1e-3)
    green_share, blue_share = c[..., 1] / red, c[..., 2] / red
    up = (S.ORIGIN[1] - S.GY[y0:]) / S.PX["child"]
    # trousers: reddish brown, neither coat, nor skin, nor shoe
    soft = lambda x, lo, hi: np.clip((x - lo) / (hi - lo), 0, 1)
    brownish = (1 - soft(green_share, 0.66, 0.74)) * (1 - soft(c[..., 0], 0.62, 0.72)) * soft(q[..., 1], 0.30, 0.38) * (a > 0.3)
    most = np.interp(light, [0.15, 0.23, 0.30, 0.37], [0.39, 0.445, 0.49, 0.512]).astype(np.float32)
    green = np.interp(light, [0.15, 0.23, 0.30, 0.37], [0.54, 0.57, 0.612, 0.625]).astype(np.float32)
    want_b = blue_share + 0.85 * np.maximum(most - blue_share, 0)
    want_g = green_share + 0.85 * np.maximum(green - green_share, 0)
    r = light / (LUMA[0] + LUMA[1] * want_g + LUMA[2] * want_b)
    made = c * (1 - brownish[..., None]) + np.dstack([r, r * want_g, r * want_b]) * brownish[..., None]
    # shoes: dark and grey or brown-black, below the sock
    dark = ((c.max(2) < 0.52) & (q[..., 1] < 0.42) & (a > 0.5) & (up < 300)).astype(np.uint8)
    dark = cv2.morphologyEx(dark, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    count, lab, stats, _ = cv2.connectedComponentsWithStats(dark, connectivity=8)
    shoe = np.isin(lab, [j for j in range(1, count) if stats[j, 4] > 500 and stats[j, 2] > 16]).astype(np.float32)
    if shoe.any():
        shoe = cv2.morphologyEx(shoe, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (19, 19))) * (c.max(2) < 0.5)
        weight = S.blurred(shoe, 8)
        mean = np.stack([S.blurred(made[..., k] * shoe, 8) for k in range(3)], -1) / np.maximum(weight, 1e-3)[..., None]
        level = mean @ LUMA
        far = (1 - soft(level, 0.255, 0.315))[..., None]
        gain = np.clip(SHOE / np.maximum(mean, 0.05), 0.8, 1.9)
        cover = S.blurred(shoe, 0.8)[..., None] * (shoe > 0)[..., None]
        made = made * (1 + (gain - 1) * far * 0.85 * cover)
    out = p.copy()
    out[y0:] = S.tidy(np.dstack([np.clip(made, 0, 1) * a[..., None], a]))
    return out


LUMA = np.array([0.299, 0.587, 0.114], np.float32)
#: The far shoe of the walk, as light as it is there on the whole.
SHOE = np.array([0.325, 0.303, 0.285], np.float32)


# ---- the walk's own drawings

def front(age: str = "child") -> list[np.ndarray]:
    """In each drawing of the child's walk the front of his coat, between the near sleeve and the far one (half size): there the walk itself has the brown patch (14 to 29)."""
    n = S.ROUND[age]
    found, last = [], None
    for k in range(n):
        p = S.walk(age, k)
        q, c = hsv(p)
        light = c @ LUMA
        ink = cv2.morphologyEx(light, cv2.MORPH_CLOSE, np.ones((11, 11), np.uint8)) - light
        cloth = (q[..., 0] > 28) & (q[..., 0] < 66) & (q[..., 1] > 0.3) & (q[..., 2] > 0.45) & (p[..., 3] > 0.9)
        m = (cloth & ~cv2.dilate((ink > 0.055).astype(np.uint8), np.ones((3, 3), np.uint8)).astype(bool)).astype(np.uint8)
        count, lab, stats, mid = cv2.connectedComponentsWithStats(m, connectivity=4)
        here = np.zeros(m.shape, np.uint8)
        for j in range(1, count):
            x, y = mid[j]
            if (440 < x < 492 and 605 < y < 668 and stats[j, 4] > 15500) or (483 < x < 514 and 530 < y < 622 and stats[j, 4] > 2500):
                here |= (lab == j).astype(np.uint8)
        here = cv2.morphologyEx(here, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
        if last is not None and last.any() and here.any():                      # where the far sleeve's line is open the piece runs on into it: no farther than it went before
            gone = S.warp(np.dstack([last.astype(np.float32)] * 4), S.flow(S.walk(age, k - 1), p), 1.0)[..., 3]
            if here.sum() > 1.15 * last.sum():
                here &= cv2.dilate((gone > 0.5).astype(np.uint8), np.ones((9, 9), np.uint8)) if k > 27 else 1
        last = here
        found.append(cv2.resize(here, (S.W // 2, S.H // 2), interpolation=cv2.INTER_AREA) > 0)
    return found


def even_walk(age: str = "child"):
    """The child's walk without the brown patch, in its pack's own size and names: $TAKES_OUT/child.walk. Only the patch's pixels are others than the pack's."""
    from PIL import Image
    n, info = S.ROUND[age], S.build(S.WALK[age])
    within = front(age)
    ring = [k % n for k in range(-4, n + 4)]
    row = [S.walk(age, k) for k in ring]
    evened = even_coat(row, age, [within[k] for k in ring])[4:-4]
    folder = S.OUT / f"{age}.walk"
    folder.mkdir(parents=True, exist_ok=True)
    s, (ox, oy) = S.PX[age] / info["pxPerUnit"], info["originPx"]
    for k in range(n):
        path = next(S.BAKE / place / f"frame-{k:02d}{form}" for place in (f"{S.WALK[age]}-mended", S.WALK[age]) for form in (".png", ".webp") if (S.BAKE / place / f"frame-{k:02d}{form}").is_file())
        f = np.asarray(Image.open(path).convert("RGBA"))
        more = S.blurred(evened[k][..., :3] - row[k + 4][..., :3], 0.4 * s)
        m = np.float32([[s, 0, S.ORIGIN[0] - ox * s + 0.5 * s - 0.5], [0, s, S.ORIGIN[1] - oy * s + 0.5 * s - 0.5]])
        small = cv2.warpAffine(more, m, (f.shape[1], f.shape[0]), flags=cv2.INTER_LINEAR | cv2.WARP_INVERSE_MAP, borderValue=0)
        rgb = f[..., :3].astype(np.float32) + small * 255 * (f[..., 3:] == 255)
        made = np.dstack([np.clip(np.where(np.abs(small).max(2, keepdims=True) > 0.002, rgb, f[..., :3]) + 0.5, 0, 255).astype(np.uint8), f[..., 3]])
        Image.fromarray(made, "RGBA").save(folder / f"frame-{k:02d}.png", optimize=True)
    print(f"{age}.walk", n, "drawings, changed pixels", [int((np.abs(evened[k] - row[k + 4]).max(2) > 0.01).sum()) for k in range(n)], flush=True)
    return [r for r in row[4:-4]], evened


# ---- his things in the walk's colours

def soft(x, lo: float, hi: float):
    return np.clip((x - lo) / (hi - lo), 0, 1)


#: For `like_walk`, by age: each thing's hue from, to (degrees; above 360 over the red), its least and most saturation and value, with the width of the soft edge, and the
#: part of his height it is looked for in (0 the top of his hair, 1 the ground).
TONES = {
    "child": {"coat": ((38, 64, 3), (0.27, 1.01, 0.06), (0.42, 1.01, 0.08), (0.12, 0.98)), "scarf": ((338, 368, 4), (0.42, 1.01, 0.08), (0.28, 1.01, 0.08), (0.05, 0.75)),
              "hair": ((2, 30, 3), (0.34, 1.01, 0.06), (0.12, 0.80, 0.06), (0.0, 0.33)), "trousers": ((0, 34, 4), (0.24, 0.85, 0.06), (0.10, 0.60, 0.05), (0.42, 0.97))},
    "middle": {"coat": ((30, 58, 3), (0.34, 1.01, 0.06), (0.45, 1.01, 0.08), (0.12, 0.94)), "scarf": ((338, 372, 4), (0.42, 1.01, 0.08), (0.28, 1.01, 0.08), (0.05, 0.60)),
               "hair": ((2, 30, 3), (0.34, 1.01, 0.06), (0.12, 0.80, 0.06), (0.0, 0.22)), "trousers": ((0, 40, 4), (0.20, 0.85, 0.06), (0.10, 0.60, 0.05), (0.60, 0.97))},
    "old": {"coat": ((28, 52, 3), (0.50, 1.01, 0.06), (0.45, 1.01, 0.08), (0.12, 0.75)), "scarf": ((338, 370, 4), (0.42, 1.01, 0.08), (0.28, 1.01, 0.08), (0.05, 0.70)),
            "trousers": ((0, 34, 4), (0.20, 0.85, 0.06), (0.10, 0.60, 0.05), (0.42, 0.97))},
}


def belongs(q: np.ndarray, a: np.ndarray, share: np.ndarray, what: tuple) -> np.ndarray:
    """How much each pixel is of a thing (0 to 1)."""
    (h0, h1, he), (s0, s1, se), (v0, v1, ve), (r0, r1) = what
    h = np.where(q[..., 0] + 360 <= h1 + he, q[..., 0] + 360, q[..., 0]) if h1 > 360 else q[..., 0]
    inside = lambda x, lo, hi, e: np.minimum(soft(x, lo - e, lo), 1 - soft(x, hi, hi + e))
    return inside(h, h0, h1, he) * inside(q[..., 1], s0, s1, se) * inside(q[..., 2], v0, v1, ve) * ((share >= r0) & (share <= r1)) * soft(a, 0.15, 0.5)


def height_share(p: np.ndarray) -> np.ndarray:
    top, low = extent(p)
    return (S.GY - top) / max(low - top, 1)


def middles(p: np.ndarray, age: str) -> dict[str, np.ndarray]:
    """The middle hue, saturation and value of each of his things (nan where hardly any of it is seen)."""
    small = cv2.resize(p, (S.W // 2, S.H // 2), interpolation=cv2.INTER_AREA)
    q, _ = hsv(small)
    share = cv2.resize(height_share(p).astype(np.float32), (S.W // 2, S.H // 2), interpolation=cv2.INTER_AREA)
    made = {}
    for name, what in TONES[age].items():
        m = belongs(q, small[..., 3], share, what) > 0.9
        made[name] = np.array([*(float(np.median(v)) for v in (((q[..., 0][m] + 180) % 360) - 180, q[..., 1][m], q[..., 2][m]))]) if m.sum() > 220 else np.full(3, np.nan)
    return made


@lru_cache(None)
def walks(age: str) -> dict[str, np.ndarray]:
    rows = [middles(S.walk(age, k), age) for k in range(0, S.ROUND[age], 3)]
    return {name: np.nanmedian([r[name] for r in rows], 0) for name in TONES[age]}


def factors(pictures: list, age: str, sigma: float = 5.0, goal: dict | None = None) -> dict[str, np.ndarray]:
    """For each thing and picture by how much its hue is to be shifted and its saturation and value multiplied to have the walk's middle, smoothed over time."""
    from join import gauss
    goal = walks(age) if goal is None else goal
    rows = [middles(p, age) for p in pictures]
    made = {}
    for name, want in goal.items():
        r = np.array([m[name] for m in rows])
        f = np.stack([want[0] - r[:, 0], want[1] / r[:, 1], want[2] / r[:, 2]], -1)
        ok = ~np.isnan(f[:, 0])
        if not ok.any():
            continue
        f = np.stack([np.interp(np.arange(len(f)), np.nonzero(ok)[0], f[ok, c]) for c in range(3)], -1)
        made[name] = gauss(np.clip(f, [-9, 0.6, 0.7], [9, 1.7, 1.5]), sigma)
    return made


def toned(p: np.ndarray, age: str, by: dict[str, np.ndarray]) -> np.ndarray:
    """One picture with its things' hue shifted and saturation and value multiplied (`factors`, one row a thing); the washes and the ink keep their relief."""
    q, c = hsv(p)
    share = height_share(p)
    a = p[..., 3]
    dh, fs, fv = np.zeros_like(a), np.ones_like(a), np.ones_like(a)
    for name, (h, s, v) in by.items():
        m = belongs(q, a, share, TONES[age][name]).astype(np.float32)
        m = np.minimum(cv2.GaussianBlur(cv2.dilate(m, np.ones((3, 3), np.uint8)), (0, 0), 0.8), 1)
        dh += m * h
        fs *= 1 + m * (s - 1)
        fv *= 1 + m * (v - 1)
    # a value cannot rise over the paper's: what is light already rises less
    v1 = q[..., 2] * fv
    v1 = np.where(fv > 1, np.minimum(v1, 1 - (1 - q[..., 2]) / fv), v1)
    made = cv2.cvtColor(np.dstack([(q[..., 0] + dh) % 360, np.clip(q[..., 1] * fs, 0, 1), np.clip(v1, 0, 1)]).astype(np.float32), cv2.COLOR_HSV2RGB)
    touched = (np.abs(dh) > 0.05) | (np.abs(fs - 1) > 0.002) | (np.abs(fv - 1) > 0.002)
    return S.tidy(np.dstack([np.where(touched[..., None], made, c) * a[..., None], a]))


def like_walk(pictures: list, age: str, sigma: float = 5.0) -> list:
    """Each of his things in the walk's own middle colour all along."""
    by = factors(pictures, age, sigma)
    return [toned(p, age, {name: f[i] for name, f in by.items()}) for i, p in enumerate(pictures)]


if __name__ == "__main__":
    even_walk()
