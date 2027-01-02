"""The raw takes of the person, off their blue ground, and what the cutting does to them (cut.py). One take is a clip of 24 pictures a second in which the whole
body moves; played at thirty a second (a quarter faster, the tempo Roger was shown on 2 January 2027) each of its pictures is one of the film's, and
nothing has to be made up between them.

- `Take.at(t)`: the picture at the moment `t`, counted in the take's pictures. Where `t` falls between two, the nearer one is moved by its own flow,
  by half a picture at the most. Two are never laid over each other: a leg would be there twice.
- `towards(picture, other, much)`: a picture whose shapes go `much` of the way to those of another one. So a take is joined to its neighbour: the small way from
  one drawing to the other is given to some pictures, less and less, and the eye sees one movement.
- `tint(picture, other, much)`: the same for the colours, washes only, no lines.

All pictures here are premultiplied float RGBA, 0 to 1, in the take's own pixels (0.72, 0.62 and 0.70 to a figure unit), the ground point wherever `origin` says.
Needs OpenCV besides numpy and Pillow; the film itself (stage30.py) needs only the latter two.
"""
from __future__ import annotations

import subprocess
import sys
import tempfile
from functools import lru_cache
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
#: Where the mattes lie while the work goes on. A take is matted once; the folder can be thrown away at any time.
MATTES = Path("/dev/shm/film30")
LIVING = "origin/claude/living-actions:docs/specs/ui-mocks/living-actions-2026-12-26/clips"
TRANSFER = "origin/claude/source-clips-transfer"
#: The takes of the two grown figures (the branch claude/v4-motion, 16 December 2026).
GROWN = "085b8c5f:docs/specs/ui-mocks/v4-motion-2026-12-15/round2/clips"
PX = {"child": 0.72, "middle": 0.62, "old": 0.70}
SIZE = (720, 1280)
#: Each take: whose, where its clip is (a file of the repository, or one of another branch), and his ground point in it, or how it goes from the first picture to another.
TAKES = {
    "child.stop": ("child", f"{TRANSFER}:seq/clips/stop-v2.mp4", (319.65, 1125.47)),
    "child.start": ("child", f"{TRANSFER}:seq/clips/start-v1.mp4", (318.51, 1125.45)),
    "child.walk": ("child", f"{TRANSFER}:loops/clips/walk-v2.mp4", (318.09, 1125.5)),
    "child.sit": ("child", f"{LIVING}/child-sit-1.mp4", (360.0, 1100.8)),
    "child.rise": ("child", f"{LIVING}/child-rise-1.mp4", (360.0, 1100.8)),
    "middle.stop": ("middle", f"{GROWN}/mstop-c1.mp4", (361.65, 1100.7)),
    "middle.start": ("middle", f"{GROWN}/mstart-c1.mp4", (361.65, 1100.8)),
    "old.stop": ("old", f"{GROWN}/ostop-c1.mp4", (360.0, 1100.8)),
    "old.start": ("old", f"{GROWN}/ostart-c1.mp4", (360.0, 1100.8)),
}


def clip_of(name: str) -> bytes:
    """The bytes of a take's clip."""
    where = TAKES[name][1]
    if ":" in where:
        return subprocess.run(["git", "-C", str(REPO), "show", where], check=True, stdout=subprocess.PIPE).stdout
    return (REPO / where).read_bytes()


def read_clip(name: str) -> np.ndarray:
    """The clip's pictures, as they are (bytes)."""
    with tempfile.NamedTemporaryFile(suffix=".mp4") as file:                # a clip has its table at its end and cannot be read from a pipe
        file.write(clip_of(name))
        file.flush()
        raw = subprocess.run(["ffmpeg", "-v", "error", "-i", file.name, "-fps_mode", "passthrough", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
                             check=True, stdout=subprocess.PIPE).stdout
    return np.frombuffer(raw, np.uint8).reshape(-1, SIZE[1], SIZE[0], 3)


def _matte(job: tuple[np.ndarray, Path]) -> None:
    sys.path.insert(0, str(REPO / "tools/figure-frames/ingest"))
    import matte
    made, _ = matte.matte(job[0], background="blue")
    Image.fromarray(np.clip(np.rint(made * 255), 0, 255).astype(np.uint8), "RGBA").save(job[1], lossless=True, quality=40, method=2)


def mattes(name: str, pictures: range | None = None, hands: int = 2) -> Path:
    """Takes the pictures of a take off the blue, those that are not done yet, with the matte all drawings have (tools/figure-frames/ingest)."""
    to = MATTES / name
    to.mkdir(parents=True, exist_ok=True)
    frames = read_clip(name)
    wanted = [(frames[k], to / f"{k:04d}.webp") for k in (pictures or range(len(frames))) if not (to / f"{k:04d}.webp").exists()]
    if wanted:
        from multiprocessing import Pool
        with Pool(hands) as pool:
            pool.map(_matte, wanted, chunksize=2)
    return to


def premultiplied(picture: np.ndarray) -> np.ndarray:
    made = picture.astype(np.float32) / 255
    made[..., :3] *= made[..., 3:]
    return made


def straight(picture: np.ndarray) -> np.ndarray:
    """Bytes again, nothing under what is clear."""
    alpha = np.clip(picture[..., 3:], 0, 1)
    colour = np.where(alpha > 1e-4, picture[..., :3] / np.maximum(alpha, 1e-4), 0)
    made = np.clip(np.dstack([colour, alpha]) * 255 + 0.5, 0, 255).astype(np.uint8)
    made[made[..., 3] == 0] = 0
    return made


# ---------------------------------------------------------------------------------------------------------------------------
# Moving pictures

def grey(picture: np.ndarray) -> np.ndarray:
    """What the flow looks at: the picture over white."""
    return np.clip((picture[..., :3].mean(2) + 1 - picture[..., 3]) * 255, 0, 255).astype(np.uint8)


@lru_cache(4)
def grid(high: int, wide: int) -> tuple[np.ndarray, np.ndarray]:
    return tuple(np.meshgrid(np.arange(wide, dtype=np.float32), np.arange(high, dtype=np.float32)))


def flow(one: np.ndarray, other: np.ndarray, soft: float = 3.0, wide: int = 27, half: bool = True) -> np.ndarray:
    """How far each pixel of `one` has to go to lie where it lies in `other` (px). Found at half the size, smoothed inside the figure only, so that the air
    beside a leg does not hold it back."""
    a, b = grey(one), grey(other)
    if half:
        a, b = (cv2.resize(p, None, fx=0.5, fy=0.5, interpolation=cv2.INTER_AREA) for p in (a, b))
    found = cv2.calcOpticalFlowFarneback(a, b, None, 0.5, 5, wide, 4, 7, 1.5, 0)
    if half:
        found = cv2.resize(found, (one.shape[1], one.shape[0]), interpolation=cv2.INTER_LINEAR) * 2
    if soft:
        cover = np.maximum(one[..., 3], 1e-3)
        under = cv2.GaussianBlur(cover, (0, 0), soft)
        found = np.dstack([cv2.GaussianBlur(found[..., c] * cover, (0, 0), soft) / under for c in (0, 1)])
    return found


def moved(picture: np.ndarray, way: np.ndarray, much: float = 1.0) -> np.ndarray:
    """The picture with each pixel `much` of its way along."""
    x, y = grid(*picture.shape[:2])
    made = cv2.remap(picture, x - much * way[..., 0], y - much * way[..., 1], cv2.INTER_CUBIC, borderValue=0)
    made = np.clip(made, 0, 1)
    made[..., :3] = np.minimum(made[..., :3], made[..., 3:])
    return made


def shifted(picture: np.ndarray, right: float, down: float) -> np.ndarray:
    if right == down == 0:
        return picture
    made = np.clip(cv2.warpAffine(picture, np.float32([[1, 0, right], [0, 1, down]]), (picture.shape[1], picture.shape[0]), flags=cv2.INTER_CUBIC, borderValue=0), 0, 1)
    made[..., :3] = np.minimum(made[..., :3], made[..., 3:])
    return made


def towards(picture: np.ndarray, other: np.ndarray, much: float, soft: float = 4.0, wide: int = 31) -> np.ndarray:
    """The picture, its shapes `much` of the way to those of the other one."""
    return picture if much <= 0 else moved(picture, flow(picture, other, soft, wide), much)


def tint(picture: np.ndarray, other: np.ndarray, much: float, soft: float = 7.0, most: float = 0.1) -> np.ndarray:
    """The picture with its washes `much` of the way to those of the other one, which lies on it already: what differs, smoothed, no lines. What differs by more than
    `most` is no wash but another thing (a hand over a trouser leg), and stays as it is."""
    if much <= 0:
        return picture
    off = other[..., :3] - picture[..., :3]
    both = np.minimum(picture[..., 3], other[..., 3])
    both = np.where(both > 0.95, np.exp(-(np.abs(off).max(axis=2) / most) ** 2), 0).astype(np.float32)
    under = cv2.GaussianBlur(both, (0, 0), soft) + 0.02
    washes = np.dstack([cv2.GaussianBlur(off[..., c] * both, (0, 0), soft) / under for c in range(3)])
    made = picture.copy()
    made[..., :3] = np.clip(made[..., :3] + much * washes * made[..., 3:], 0, made[..., 3:])
    return made


def apart(one: np.ndarray, other: np.ndarray) -> float:
    """How much two pictures differ, in levels of 255 over what either covers."""
    cover = (one[..., 3] > 0.05) | (other[..., 3] > 0.05)
    return float(np.abs(one - other)[cover].mean() * 255)


# ---------------------------------------------------------------------------------------------------------------------------
# The takes

class Take:
    """One raw take."""

    def __init__(self, name: str):
        self.name = name
        self.age, _, self.origin = TAKES[name]
        self.px = PX[self.age]
        self.folder = MATTES / name

    @lru_cache(40)
    def frame(self, k: int) -> np.ndarray:
        return premultiplied(np.asarray(Image.open(self.folder / f"{k:04d}.webp").convert("RGBA")))

    @lru_cache(64)
    def _way(self, k: int, other: int) -> np.ndarray:
        return flow(self.frame(k), self.frame(other), 2.5, 21)

    def at(self, t: float) -> np.ndarray:
        """The picture at the moment `t`."""
        k = int(np.floor(t + 0.5))
        off = t - k
        if abs(off) < 0.03:
            return self.frame(k)
        return moved(self.frame(k), self._way(k, k + (1 if off > 0 else -1)), abs(off))

    def laid(self, drawing: Image.Image, ground: tuple[float, float], scale: float) -> np.ndarray:
        """Another drawing (its ground point, `scale` px to a figure unit) laid on this take's own pixels, ground point on ground point."""
        z = self.px / scale
        m = np.float32([[z, 0, self.origin[0] - z * ground[0]], [0, z, self.origin[1] - z * ground[1]]])
        made = cv2.warpAffine(premultiplied(np.asarray(drawing.convert("RGBA"))), m, SIZE, flags=cv2.INTER_CUBIC if z >= 1 else cv2.INTER_AREA, borderValue=0)
        made = np.clip(made, 0, 1)
        made[..., :3] = np.minimum(made[..., :3], made[..., 3:])
        return made


@lru_cache(None)
def take(name: str) -> Take:
    return Take(name)


if __name__ == "__main__":                                                 # raws.py NAME[:first-last] ...: matte these takes, or these of their pictures
    for one in sys.argv[1:]:
        which, _, span = one.partition(":")
        first, _, last = span.partition("-")
        print(mattes(which, range(int(first), int(last) + 1) if span else None), len(list((MATTES / which).iterdir())), flush=True)
