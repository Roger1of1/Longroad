"""What the clips of whole takes share: the raw takes off their blue ground, the widget's own drawings beside them at the same size, and moving a picture by its optical flow.

Every picture here is premultiplied float32 RGBA, 0 to 1, on one canvas for an age: as large as the take (`PX` px a figure unit), his ground point (under the standing
hip) at `ORIGIN`. A take's pixels are never resampled by being laid there; the widget's drawings, half as large again or less, are enlarged once."""
from __future__ import annotations

import json
import os
import subprocess
import sys
from functools import lru_cache
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
BAKE = HERE.parents[1] / "widget-bake"
#: The raw takes (720 x 1280, 24 pictures a second, blue ground), and where the clips and the work on them lie; none of it is in the repository.
RAW = Path(os.environ.get("TAKES_RAW", "/tmp/claude-0/s/738872949850/scratchpad/lanes/lead/motion/raw/living"))
OUT = Path(os.environ.get("TAKES_OUT", "/tmp/claude-0/s/738872949850/scratchpad/lanes/takes30"))
WORK = Path(os.environ.get("TAKES_WORK", "/tmp/claude-0/s/738872949850/scratchpad/lanes/takes-work"))
#: The takes off their blue ground are large and quickly made again: they are kept on the memory disk, where there is one.
MATTES = Path("/dev/shm/takes/mattes") if Path("/dev/shm").is_dir() else WORK / "mattes"
#: Pixels of a take for a figure unit, by age, and of the widget at three pixels a point.
PX = {"child": 0.72, "middle": 0.62, "old": 0.70}
WIDGET = 0.21
#: The raw picture's size, the margin added at each side, the canvas, and his ground point on it.
RAW_W, RAW_H, SIDE = 720, 1280, 60
W, H = RAW_W + 2 * SIDE, RAW_H
ORIGIN = (360.0 + SIDE, 1100.8)
#: How many drawings a round of the walk has, 30 a second.
ROUND = {"child": 30, "middle": 30, "old": 45}
#: The widget's own drawings the clips begin in and end in (folders of tools/widget-bake).
WALK = {"child": "drawn-frames/walk", "middle": "drawn-ages/middle-walk-v4", "old": "drawn-ages/old-walk-v4b"}
STAND = {"child": ("drawn-frames/stand", 0), "middle": ("drawn-ages/rest-middle-stand", "rest"), "old": ("drawn-ages/rest-old-stand", "rest")}
SEAT = {"child": ("drawn-frames/seated", 0), "middle": ("drawn-ages/rest-middle-seat", "rest"), "old": ("drawn-ages/rest-old-seat", "rest")}
#: A pack that is drawn larger than the walk is shown so large, for his head to be as large as there.
LARGE = {"drawn-ages/middle-run-v4": 0.943}
GX, GY = np.meshgrid(np.arange(W, dtype=np.float32), np.arange(H, dtype=np.float32))


# ---- the raw takes

def raw(name: str) -> np.ndarray:
    """A take's pictures as they came, uint8."""
    data = subprocess.run(["ffmpeg", "-v", "error", "-i", str(RAW / f"{name}.mp4"), "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], check=True, stdout=subprocess.PIPE).stdout
    return np.frombuffer(data, np.uint8).reshape(-1, RAW_H, RAW_W, 3)


def blurred(p: np.ndarray, sigma: float) -> np.ndarray:
    return cv2.GaussianBlur(p, (0, 0), sigma)


#: Alpha from the blue: below FLOOR it is the ground (a compressed blue is never even), above FULL he is opaque (cool greys: shoes, white hair).
FLOOR, FULL = 0.12, 0.86
#: So many px from his edge inwards a colour may be tinted by the blue (the take's colours are stored at half size): there the hue comes from farther in.
RIM = 5.0


def wide(p: np.ndarray, sigma: float) -> np.ndarray:
    """A wide blur, found at a quarter of the size."""
    h, w = p.shape[:2]
    small = cv2.resize(p, ((w + 3) // 4, (h + 3) // 4), interpolation=cv2.INTER_AREA)
    return cv2.resize(blurred(small, sigma / 4), (w, h), interpolation=cv2.INTER_LINEAR)


def matte(whole: np.ndarray, near: int = 70) -> np.ndarray:
    """One picture off the blue: how much bluer than red and green a pixel is, against the ground round it, says how much of the ground it holds. Its colour is unmixed
    from the ground; at the rim it keeps its own lightness and takes the hue that lies deeper in him."""
    plain = np.median(whole[:60].reshape(-1, 3), 0).astype(np.float32) / 255
    flat = float(plain[2] - max(plain[0], plain[1]))
    blue = whole[..., 2].astype(np.int16) - np.maximum(whole[..., 0], whole[..., 1])
    ys, xs = np.nonzero(cv2.erode((blue < 0.5 * flat * 255).astype(np.uint8), np.ones((3, 3), np.uint8)))
    y0, y1, x0, x1 = max(ys.min() - 24, 0), min(ys.max() + 25, whole.shape[0]), max(xs.min() - 24, 0), min(xs.max() + 25, whole.shape[1])
    f = whole[y0:y1, x0:x1].astype(np.float32) / 255
    over = f[..., 2] - np.maximum(f[..., 0], f[..., 1])
    ground = (over > 0.72 * flat).astype(np.float32)
    mean = wide(np.dstack([f * ground[..., None], ground]), 12)
    here = np.where(mean[..., 3:] > 0.02, mean[..., :3] / np.maximum(mean[..., 3:], 1e-3), plain)
    full = np.maximum(here[..., 2] - np.maximum(here[..., 0], here[..., 1]), 0.6 * flat)
    # (the take's colours come in blocks of two by two: a little blur, or his edge is a staircase)
    a = np.clip((blurred(1 - over / full, 0.8) - FLOOR) / (FULL - FLOOR), 0, 1)
    # only he himself: the largest piece and what is near it (a scarf's tip, a cane)
    solid = (a > 0.35).astype(np.uint8)
    count, lab, stats, _ = cv2.connectedComponentsWithStats(solid, connectivity=8)
    main = 1 + int(np.argmax(stats[1:, 4]))
    if count > 2:
        around = cv2.distanceTransform((lab != main).astype(np.uint8), cv2.DIST_L2, 3)
        keep = np.zeros(count, np.uint8)
        keep[main] = 1
        for j in range(1, count):
            if j != main and stats[j, 4] >= 60:
                x, y, w, h = stats[j, :4]
                part = lab[y:y + h, x:x + w] == j
                keep[j] = around[y:y + h, x:x + w][part].min() <= near
        solid = keep[lab]
    a = a * (cv2.dilate(solid, np.ones((5, 5), np.uint8)) > 0)
    # his colour without the ground in it
    c = np.clip((f - (1 - a[..., None]) * here) / np.maximum(a, 0.08)[..., None], 0, 1)
    c[..., 2] = np.where(a < 1, np.minimum(c[..., 2], np.maximum(c[..., 0], c[..., 1])), c[..., 2])
    # the hue of the rim from farther in: near by where there is something deep near by, else wider
    depth = cv2.distanceTransform((a > 0.97).astype(np.uint8), cv2.DIST_L2, 5)
    deep = (np.clip(depth / RIM, 0, 1) ** 3 + 1e-4 * (depth > 0.5))[..., None]
    wider, close = wide(np.dstack([c * deep, deep]), 9.0), blurred(np.dstack([c * deep, deep]), 3.5)
    sure = np.clip(close[..., 3:] / 0.05, 0, 1)
    inner = wider[..., :3] / np.maximum(wider[..., 3:], 1e-7) * (1 - sure) + close[..., :3] / np.maximum(close[..., 3:], 1e-7) * sure
    light = lambda q: q @ np.array([0.299, 0.587, 0.114], np.float32)
    kept = np.where(depth > 2.5, light(c), blurred(light(c) * a, 0.6) / np.maximum(blurred(a, 0.6), 1e-3))
    toned = inner * (np.minimum(kept, light(inner) * 1.1) / np.maximum(light(inner), 1e-3))[..., None]
    rim = (1 - np.clip((depth - 1) / (RIM - 1), 0, 1)) * (a > 0)
    bluish = np.clip((c[..., 2] - np.maximum(c[..., 0], c[..., 1]) + 0.10) / 0.10, 0, 1)          # an edge with no blue in it keeps its colour
    mix = np.maximum(rim * bluish, (a < 0.97).astype(np.float32))[..., None]
    c = np.clip(c * (1 - mix) + toned * mix, 0, 1)
    edge = np.clip((RIM + 2 - depth) / 2, 0, 1)                                                    # and no violet line along it: no bluer than the hue from farther in
    c[..., 2] += edge * np.minimum(toned[..., 2] * 1.08 + 0.01 - c[..., 2], 0)
    a = np.where(a < 0.02, 0, a)
    made = np.zeros((*whole.shape[:2], 4), np.float32)
    made[y0:y1, x0:x1] = np.dstack([c * a[..., None], a])
    return made


def outside(p: np.ndarray) -> float:
    """How much lighter the outermost pixel of the outline is than the line two pixels farther in."""
    a = p[..., 3]
    depth = cv2.distanceTransform((a > 0.5).astype(np.uint8), cv2.DIST_L2, 5)
    light = p[..., :3] @ np.array([0.3, 0.59, 0.11], np.float32) / np.maximum(a, 1e-3)
    return float(np.median(light[(depth > 0.5) & (depth < 1.5)]) - np.median(light[(depth >= 2.5) & (depth < 3.5)]))


def lined(p: np.ndarray, deep: float = 2.6) -> np.ndarray:
    """In some takes of the older man a light seam, two pixels wide, lies outside the drawn line, as round a cut-out; on the night's ground it glows. It takes the darkness of the line."""
    a = p[..., 3]
    depth = cv2.distanceTransform((a > 0.5).astype(np.uint8), cv2.DIST_L2, 5)
    light = p[..., :3] @ np.array([0.3, 0.59, 0.11], np.float32) / np.maximum(a, 1e-3)
    dark = blurred(cv2.erode(np.where(a > 0.5, light, 1).astype(np.float32), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (7, 7))), 0.8)
    much = np.clip(deep + 0.5 - depth, 0, 1) * (a > 0.02)
    return np.dstack([p[..., :3] * (1 + (np.clip(dark / np.maximum(light, 1e-3), 0.35, 1) - 1) * much)[..., None], a])


@lru_cache(4)
def cut(name: str) -> tuple[np.ndarray, int, int]:
    """A take's pictures off the blue (kept on disk, eight bits a channel), cut to what he needs, and where on the canvas they lie."""
    kept = MATTES / f"{name}.npz"
    if kept.is_file():
        z = np.load(kept)
        return z["p"], int(z["at"][0]) + SIDE, int(z["at"][1])
    from concurrent.futures import ThreadPoolExecutor
    threads = cv2.getNumThreads()
    cv2.setNumThreads(1)
    with ThreadPoolExecutor(2) as pool:
        made = list(pool.map(lambda q: (matte(q) * 255 + 0.5).astype(np.uint8), raw(name)))
        if np.median([outside(q.astype(np.float32) / 255) for q in made[::12]]) > 0.08:
            print(name, "has a light seam outside its line: darkened", flush=True)
            made = list(pool.map(lambda q: (lined(q.astype(np.float32) / 255) * 255 + 0.5).astype(np.uint8), made))
    cv2.setNumThreads(threads)
    inked = np.max([q[..., 3] for q in made], 0) > 0
    ys, xs = np.nonzero(inked)
    x, y, x1, y1 = int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1
    small = np.stack([q[y:y1, x:x1] for q in made])
    kept.parent.mkdir(parents=True, exist_ok=True)
    np.savez_compressed(kept, p=small, at=np.array([x, y]))
    return small, x + SIDE, y


#: What is mended in a take's own pictures before anything is made of them, by take: a function of the picture and its number.
MENDED: dict = {}


def plain(name: str, k: int) -> np.ndarray:
    """A take's picture as it came, off the blue."""
    small, x, y = cut(name)
    full = np.zeros((H, W, 4), np.float32)
    full[y:y + small.shape[1], x:x + small.shape[2]] = small[k].astype(np.float32) / 255
    return full


def picture(name: str, k: int) -> np.ndarray:
    """A take's picture, mended."""
    return MENDED[name](plain(name, k), k) if name in MENDED else plain(name, k)


def count(name: str) -> int:
    return len(cut(name)[0])


# ---- the widget's drawings

def build(folder: str) -> dict:
    return json.loads((BAKE / folder / "build.json").read_text(encoding="utf-8"))


def laid(age: str, f: np.ndarray, info: dict) -> np.ndarray:
    """A drawing of a pack (straight alpha, 0 to 1), as large as the age's takes, on the canvas."""
    f = np.dstack([f[..., :3] * f[..., 3:], f[..., 3]])
    s = PX[age] / info["pxPerUnit"]
    ox, oy = info["originPx"]
    # pixel centres: (x + 0.5) * s
    m = np.float32([[s, 0, ORIGIN[0] - ox * s + 0.5 * s - 0.5], [0, s, ORIGIN[1] - oy * s + 0.5 * s - 0.5]])
    return tidy(cv2.warpAffine(f, m, (W, H), flags=cv2.INTER_CUBIC, borderValue=0))


@lru_cache(160)
def drawing(age: str, folder: str, frame: int | str) -> np.ndarray:
    """A drawing of the widget's (the mended one, where there is one), as large as the age's takes."""
    info = build(folder)
    info = info | {"pxPerUnit": info["pxPerUnit"] / LARGE.get(folder, 1.0)}
    for place in (f"{folder}-mended", folder):
        for form in ([f"{frame}.png"] if isinstance(frame, str) else [f"frame-{frame:02d}.png", f"frame-{frame:03d}.png", f"frame-{frame:02d}.webp", f"frame-{frame:03d}.webp"]):
            path = BAKE / place / form
            if path.is_file():
                return laid(age, np.asarray(Image.open(path).convert("RGBA"), np.float32) / 255, info)
    raise FileNotFoundError(f"{folder} {frame}")


@lru_cache(60)
def round_of_walk(age: str, k: int) -> np.ndarray:
    """A drawing of the walk as the film shows it: without the brown patch (colour.even_walk), where that has been made."""
    path = OUT / f"{age}.walk" / f"frame-{k:02d}.png"
    if not path.is_file():
        return drawing(age, WALK[age], k)
    return laid(age, np.asarray(Image.open(path).convert("RGBA"), np.float32) / 255, build(WALK[age]))


def walk(age: str, n: float) -> np.ndarray:
    """The walk's drawing `n` of its round (30 a second); between two of them, moved by their flow."""
    k, part = int(np.floor(n)), float(n - np.floor(n))
    one = round_of_walk(age, k % ROUND[age])
    if part < 0.02:
        return one
    return between(one, round_of_walk(age, (k + 1) % ROUND[age]), part)


@lru_cache(8)
def rest(age: str, posture: str) -> np.ndarray:
    """A still as the film shows it: in the walk's colours and with the walk's smile (mend.py), where that has been made."""
    folder = OUT / f"{age}.{posture}"
    if not (folder / "000.webp").is_file():
        return drawing(age, *{"stand": STAND, "seat": SEAT}[posture][age])
    return clip(folder.name)[0][0]


def stand(age: str) -> np.ndarray:
    return rest(age, "stand")


def seat(age: str) -> np.ndarray:
    return rest(age, "seat")


def clip(name: str) -> tuple[list[np.ndarray], dict]:
    """The pictures of a finished clip's folder, on the canvas, and what its build.json says."""
    folder = Path(name) if "/" in str(name) else OUT / name
    info = json.loads((folder / "build.json").read_text(encoding="utf-8"))
    return [laid(folder.name.split(".")[0], np.asarray(Image.open(f).convert("RGBA"), np.float32) / 255, info) for f in sorted(folder.glob("[0-9]*.webp"))], info


# ---- pictures

def tidy(p: np.ndarray) -> np.ndarray:
    a = np.clip(p[..., 3:], 0, 1)
    return np.dstack([np.minimum(np.clip(p[..., :3], 0, 1), a), a])


def on(p: np.ndarray, ground=(0.87, 0.83, 0.745)) -> np.ndarray:
    """The picture on a plain ground, as light falls: 0 to 1."""
    return p[..., :3] + np.array(ground, np.float32) * (1 - p[..., 3:])


def shown(p: np.ndarray, ground=(0.87, 0.83, 0.745)) -> np.ndarray:
    return (np.clip(on(p, ground), 0, 1) * 255 + 0.5).astype(np.uint8)


def straight(p: np.ndarray) -> np.ndarray:
    a = np.clip(p[..., 3:], 0, 1)
    rgb = np.where(a > 1e-3, p[..., :3] / np.maximum(a, 1e-3), 0)
    made = (np.clip(np.dstack([rgb, a]), 0, 1) * 255 + 0.5).astype(np.uint8)
    made[made[..., 3] == 0] = 0
    return made


def grey(p: np.ndarray) -> np.ndarray:
    """What the flow looks at: his lightness on white, so that his outline is an edge too."""
    return np.clip((p[..., :3].mean(2) + (1 - p[..., 3])) * 255, 0, 255).astype(np.uint8)


_dis = None


def box(*pictures, margin: int = 32) -> tuple[int, int, int, int]:
    """Where any of the pictures has ink (rows from, to, columns from, to), on whole eights."""
    inked = np.max([p[::4, ::4, 3] for p in pictures], 0) > 0.01
    rows, cols = np.nonzero(inked.any(1))[0], np.nonzero(inked.any(0))[0]
    if len(rows) == 0:
        return 0, H, 0, W
    down, up = lambda v: max(int(v) * 4 - margin, 0) // 8 * 8, lambda v, most: min(-(-(int(v) * 4 + 4 + margin) // 8) * 8, most)
    return down(rows[0]), up(rows[-1], H), down(cols[0]), up(cols[-1], W)


def flow(a: np.ndarray, b: np.ndarray, smooth: float = 1.5) -> np.ndarray:
    """Where each pixel of `a` goes in `b` (px), found at half size."""
    global _dis
    if _dis is None:
        _dis = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
        _dis.setFinestScale(0)
        _dis.setPatchSize(9)
        _dis.setPatchStride(3)
        _dis.setGradientDescentIterations(25)
        _dis.setVariationalRefinementIterations(8)
        _dis.setVariationalRefinementAlpha(28.0)
    y0, y1, x0, x1 = box(a, b)
    half = [cv2.resize(grey(p[y0:y1, x0:x1]), ((x1 - x0) // 2, (y1 - y0) // 2), interpolation=cv2.INTER_AREA) for p in (a, b)]
    v = _dis.calc(half[0], half[1], None)
    if smooth:
        v = blurred(v, smooth / 2)
    made = np.zeros((H, W, 2), np.float32)
    made[y0:y1, x0:x1] = cv2.resize(v, (x1 - x0, y1 - y0), interpolation=cv2.INTER_LINEAR) * 2
    return made


def warp(p: np.ndarray, v: np.ndarray, t: float) -> np.ndarray:
    """`p` moved the share `t` of the way `v` (its own flow)."""
    t = float(t)
    if abs(t) < 1e-4:
        return p
    y0, y1, x0, x1 = box(p, margin=24 + int(min(np.abs(v).max() * abs(t), 200)))
    made = np.zeros_like(p)
    made[y0:y1, x0:x1] = tidy(cv2.remap(p, GX[y0:y1, x0:x1] - t * v[y0:y1, x0:x1, 0], GY[y0:y1, x0:x1] - t * v[y0:y1, x0:x1, 1], cv2.INTER_CUBIC, borderValue=0))
    return made


def shifted(p: np.ndarray, dx: float, dy: float) -> np.ndarray:
    if abs(dx) < 1e-3 and abs(dy) < 1e-3:
        return p
    return tidy(cv2.warpAffine(p, np.float32([[1, 0, dx], [0, 1, dy]]), (W, H), flags=cv2.INTER_CUBIC, borderValue=0))


def between(a: np.ndarray, b: np.ndarray, t: float) -> np.ndarray:
    """A moment between two pictures that follow each other: the nearer one, moved by its own flow. Never two mixed."""
    if t <= 0.02:
        return a
    if t >= 0.98:
        return b
    return warp(a, flow(a, b), t) if t <= 0.5 else warp(b, flow(b, a), 1 - t)


#: Takes that were made on twos (every picture stands for two): the number of a picture in the first pair. Their time counts the pairs.
ON_TWOS = {"old-yawn-1": 1}


def at(name: str, t: float) -> np.ndarray:
    """The take at its picture `t`, which may lie between two."""
    k = int(np.floor(t + 1e-6))
    part = t - k
    if name in ON_TWOS:
        last = (count(name) - 1 - ON_TWOS[name]) // 2
        import swing
        if swing.known(name, k) and 0.02 < part < 0.98:                          # the arm goes too far for a flow
            return swing.between(name, t)
        one, two = (picture(name, ON_TWOS[name] + 2 * min(j, last)) for j in (k, k + 1))
        return one if part < 0.02 else between(one, two, part)
    if part < 0.02 or k + 1 >= count(name):
        return picture(name, min(k, count(name) - 1))
    return between(picture(name, k), picture(name, k + 1), part)
