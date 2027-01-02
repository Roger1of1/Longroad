#!/usr/bin/env python3
"""A clip as the widget shows it: clip.mp4, between two rounds of the walk (or two stills), on the coast, over ground that goes with the planted shoe; three times over.

    $P tools/widget-film/takes/look.py child.waveWalk ...         # out of the folders clips.py made

The ground's pace is the shoes' own, evened over a few pictures, and he himself lies a pixel or two beside his place so that the shoe still stands, as the film does it."""
from __future__ import annotations

import json
import os
import subprocess
import sys
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
#: The checkout whose coast is drawn (a sparse one has none of its pictures).
TREE = Path(os.environ.get("TAKES_TREE", next((str(t) for t in (HERE.parents[2], Path("/home/user/lanes/widget-film-fonts")) if (t / "Widget/Coast/coast-widget.json").is_file()), HERE.parents[2])))
sys.path[:0] = [str(HERE), str(TREE / "tools/widget-film")]
sys.path.append(os.environ.get("TAKES_SITE", "/tmp/longroad-widget-bake-venv/lib/python3.13/site-packages"))      # bake.sh's fontTools, which the film's modules ask for
import feet  # noqa: E402
import join  # noqa: E402
import stage as S  # noqa: E402

POOLS = Path(os.environ.get("TAKES_POOLS", "/tmp/claude-0/s/738872949850/scratchpad/lanes/film/widgets.json"))
FINE = 2


@lru_cache(8)
def widget(age: str, slope: str = "steady", weather: str = "clear", night: bool = False):
    import film
    return film.Stage("systemSmall", slope, weather, night, age, fine=FINE, export=POOLS if POOLS.is_file() else None)


def lay(st, made: Image.Image, age: str, sheet: Image.Image, px: float, origin: tuple[float, float], x: float) -> None:
    """A picture (premultiplied, `px` a figure unit) on the road, `x` widget px beside his place."""
    import render_living_widget as living
    tall, foot = st.bend(age, x)
    back = living.bend(st.fall, tall, foot, st.unit / px, origin)
    made.alpha_composite(sheet.transform(st.size, Image.PERSPECTIVE, back, Image.BICUBIC).convert("RGBA"))


def small(rgba: np.ndarray, origin, px: float, want: float) -> tuple[Image.Image, tuple[float, float], float]:
    """A straight picture made about as large as it is seen, so that nothing glitters."""
    im = Image.fromarray(rgba, "RGBA").convert("RGBa")
    z = min(1.0, want / px)
    size = (max(1, round(im.width * z)), max(1, round(im.height * z)))
    im = im.resize(size, Image.LANCZOS if z < 1 else Image.BICUBIC)
    zx, zy = size[0] / rgba.shape[1], size[1] / rgba.shape[0]
    return im, (origin[0] * zx, origin[1] * zy), px * zx


@lru_cache(None)
def loop_road(age: str) -> tuple[float, ...]:
    n = S.ROUND[age]
    ways, _ = feet.road([S.walk(age, k % n) for k in range(n + 1)], age)
    return tuple(np.diff(join.way(ways)) / S.PX[age])


def own(age: str, folder: str, frame) -> tuple[np.ndarray, tuple, float]:
    """A drawing of the widget's as it lies in its pack; the walk as colour.even_walk has made it, where it has."""
    info = S.build(folder)
    if folder == S.WALK[age] and (S.OUT / f"{age}.walk" / f"frame-{frame:02d}.png").is_file():
        return np.asarray(Image.open(S.OUT / f"{age}.walk" / f"frame-{frame:02d}.png").convert("RGBA")), tuple(info["originPx"]), info["pxPerUnit"]
    for place in (f"{folder}-mended", folder):
        for form in ([f"{frame}.png"] if isinstance(frame, str) else [f"frame-{frame:02d}.png", f"frame-{frame:03d}.png", f"frame-{frame:02d}.webp", f"frame-{frame:03d}.webp"]):
            if (S.BAKE / place / form).is_file():
                return np.asarray(Image.open(S.BAKE / place / form).convert("RGBA")), tuple(info["originPx"]), info["pxPerUnit"]
    raise FileNotFoundError(folder)


def still_of(age: str, posture: str) -> tuple[np.ndarray, tuple, float]:
    """The still beside a clip: mend.py's, where it has been made, else the widget's own."""
    folder = S.OUT / f"{age}.{posture}"
    if (folder / "000.webp").is_file():
        info = json.loads((folder / "build.json").read_text(encoding="utf-8"))
        return np.asarray(Image.open(folder / "000.webp").convert("RGBA")), tuple(info["originPx"]), info["pxPerUnit"]
    return own(age, *{"stand": S.STAND, "seat": S.SEAT}[posture][age])


def row(name: str, rounds: int = 2, still: int = 24):
    """The pictures of one go: (straight picture, origin, px a unit), the road into each, and where the clip lies in it."""
    folder = S.OUT / name
    info = json.loads((folder / "build.json").read_text(encoding="utf-8"))
    age = name.split(".")[0]
    clip = [(np.asarray(Image.open(f).convert("RGBA")), tuple(info["originPx"]), info["pxPerUnit"]) for f in sorted(folder.glob("[0-9]*.webp"))]
    n, road = S.ROUND[age], loop_road(age)
    before, after, lead, tail = [], [], [], []
    if "run" in (info["from"], info["to"]):                                                      # a round of the run before it or after it
        run = json.loads((S.OUT / f"{age}.run" / "build.json").read_text(encoding="utf-8"))
        ran = [(np.asarray(Image.open(S.OUT / f"{age}.run" / f"frame-{k:02d}.png").convert("RGBA")), tuple(run["originPx"]), run["pxPerUnit"]) for k in range(run["frames"])]
        size = len(ran)
    if info["from"] == "run":
        ks = [(info["first"] - size + j) % size for j in range(size)]
        before, lead = [ran[k] for k in ks], [run["road"][k] for k in ks]
    elif info["from"] == "walk":
        ks = [(info["first"] - rounds * n + j) % n for j in range(rounds * n)]
        before, lead = [own(age, S.WALK[age], k) for k in ks], [road[(k - 1) % n] for k in ks]
    else:
        before, lead = [still_of(age, info["from"])] * still, [0] * still
    if info["to"] == "run":
        ks = [(info["then"] + j) % size for j in range(size)]
        after, tail = [ran[k] for k in ks], [info["roadAfter"], *[run["road"][k] for k in ks[1:]]]
    elif info["to"] == "walk":
        ks = [(info["then"] + j) % n for j in range(rounds * n)]
        after, tail = [own(age, S.WALK[age], k) for k in ks], [info["roadAfter"], *[road[(k - 1) % n] for k in ks[1:]]]
    else:
        after, tail = [still_of(age, info["to"])] * still, [info["roadAfter"], *[0] * (still - 1)]
    return age, [*before, *clip, *after], np.array([*lead, *info["roadInto"], *tail]), (len(before), len(before) + len(clip))


def evened(ways: np.ndarray, sigma: float = 4.0) -> np.ndarray:
    k = np.exp(-0.5 * (np.arange(-16, 17) / sigma) ** 2)
    return np.convolve(np.pad(ways, 16, mode="edge"), k / k.sum(), "valid")


def film_of(name: str, out: Path | None = None, times: int = 3, slope: str = "steady", night: bool = False) -> Path:
    age, pictures, ways, span = row(name)
    st = widget(age, slope, night=night)
    shoe, ground = np.cumsum(ways) * S.WIDGET, np.cumsum(evened(ways)) * S.WIDGET
    beside = shoe - ground
    beside -= beside.mean()
    path = out or S.OUT / name / "clip.mp4"
    want = st.unit * 1.15
    frames = []
    for i, (rgba, origin, px) in enumerate(pictures):
        made = st.still.copy()
        st.lay_ground(made, age, float(ground[i]), 8 if ways[max(i - 1, 0):i + 2].max() > 3 else 0)
        st.lay_pool(made, age, float(beside[i]))
        sheet, at, scale = small(rgba, origin, px, want)
        lay(st, made, age, sheet, scale, at, float(beside[i]))
        frames.append(made.convert("RGB").tobytes())
    w = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{st.size[0]}x{st.size[1]}", "-r", "30", "-i", "-", "-c:v", "libx264", "-pix_fmt", "yuv420p",
                          "-crf", "16", "-preset", "medium", "-threads", "2", "-movflags", "+faststart", str(path)], stdin=subprocess.PIPE)
    for _ in range(times):
        for f in frames:
            w.stdin.write(f)
    w.stdin.close()
    w.wait()
    print(name, len(pictures), "pictures a go, the clip at", span, "; he lies", round(float(beside.min()), 1), "to", round(float(beside.max()), 1), "px beside his place; ground px a picture",
          np.round(np.diff(ground)[::6], 1).tolist(), flush=True)
    return path


if __name__ == "__main__":
    for name in sys.argv[1:]:
        film_of(name)
