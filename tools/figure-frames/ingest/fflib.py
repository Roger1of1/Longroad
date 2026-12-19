"""Shared pieces of the figure-frames ingest tools (a module, not a script): image I/O, connected regions, blurs, colour
spaces and the blocking kit's contract.

Pillow and NumPy only; everything is deterministic (no random state without a fixed seed, no timestamps in outputs).
"""
from __future__ import annotations

import hashlib
import json
import math
import subprocess
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
ART = ROOT / "tools" / "watercolor-art"
ORIGINALS = ROOT / "examples" / "character-parts-lab" / "art" / "original"
PARTS_TABLE = ROOT / "examples" / "character-parts-lab" / "art" / "parts.json"

# The Home screen the page shows (points), and the screen's own scene: flat ground, the figure in the middle of its range.
SCREEN = (402, 874)
SCREEN_U = 0.5
SLOPE = "flat"


# -- files ----------------------------------------------------------------------------------------------------------------

def save_png(image: Image.Image, path: Path, level: int = 9) -> None:
    """A PNG with no metadata (the same pixels give the same bytes); `level` 1 for frames that only feed ffmpeg."""
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, format="PNG", optimize=False, compress_level=level)


def write_json(data, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=1, ensure_ascii=False, sort_keys=False) + "\n")


def sha256(path: Path) -> str:
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def rgba_array(image: Image.Image) -> np.ndarray:
    """Float32 H x W x 4 in 0..1, straight alpha."""
    return np.asarray(image.convert("RGBA"), np.float32) / 255.0


def to_image(a: np.ndarray) -> Image.Image:
    """Float 0..1 H x W x 3|4 to an 8-bit image (rounded, clipped)."""
    mode = "RGBA" if a.shape[2] == 4 else "RGB"
    return Image.fromarray(np.clip(np.round(a * 255.0), 0, 255).astype(np.uint8), mode)


# -- video ----------------------------------------------------------------------------------------------------------------

def probe_video(path: Path) -> dict:
    """Width, height, frame rate (as a fraction and a float) and frame count of a video's first stream (ffprobe)."""
    out = subprocess.run(
        ["ffprobe", "-v", "error", "-select_streams", "v:0", "-count_frames", "-show_entries",
         "stream=width,height,r_frame_rate,nb_read_frames", "-of", "json", str(path)],
        check=True, capture_output=True, text=True).stdout
    s = json.loads(out)["streams"][0]
    num, den = (int(v) for v in s["r_frame_rate"].split("/"))
    return dict(width=int(s["width"]), height=int(s["height"]), rate=f"{num}/{den}", fps=num / den,
                frames=int(s.get("nb_read_frames", 0)))


def read_video(path: Path) -> tuple[list[np.ndarray], dict]:
    """Every frame of a video as uint8 H x W x 3 (RGB), decoded by ffmpeg, with the stream's facts."""
    info = probe_video(path)
    w, h = info["width"], info["height"]
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
                         check=True, capture_output=True).stdout
    n = len(raw) // (w * h * 3)
    frames = [np.frombuffer(raw, np.uint8, w * h * 3, i * w * h * 3).reshape(h, w, 3) for i in range(n)]
    info["frames"] = n
    return frames, info


def write_video(frames_dir: Path, pattern: str, fps: float, out: Path, crf: int = 18) -> None:
    """Numbered PNGs to an H.264 mp4 (yuv420p), bit-exact flags so the same frames give the same file."""
    out.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        ["ffmpeg", "-y", "-v", "error", "-framerate", str(fps), "-i", str(frames_dir / pattern), "-c:v", "libx264",
         "-preset", "medium", "-crf", str(crf), "-pix_fmt", "yuv420p", "-threads", "1", "-fflags", "+bitexact",
         "-flags:v", "+bitexact", "-map_metadata", "-1", "-movflags", "+faststart", str(out)],
        check=True)


# -- regions --------------------------------------------------------------------------------------------------------------

def _runs_fill(mask: np.ndarray, reached: np.ndarray) -> np.ndarray:
    """Along each row: every run of `mask` that holds a reached pixel becomes reached."""
    h, w = mask.shape
    breaks = ~mask
    ids = np.cumsum(breaks, axis=1) + (np.arange(h)[:, None] * (w + 1))
    hit = np.zeros(h * (w + 1) + w + 2, bool)
    hit[ids[reached & mask]] = True
    return mask & hit[ids]


def flood(mask: np.ndarray, seeds: np.ndarray) -> np.ndarray:
    """The pixels of `mask` 4-connected to `seeds` (run-based propagation, rows then columns, until nothing changes)."""
    reached = seeds & mask
    while True:
        grown = _runs_fill(mask, reached)
        grown = _runs_fill(mask.T, grown.T).T
        if np.array_equal(grown, reached):
            return reached
        reached = grown


def border(shape) -> np.ndarray:
    b = np.zeros(shape, bool)
    b[0, :] = b[-1, :] = b[:, 0] = b[:, -1] = True
    return b


def label(mask: np.ndarray) -> tuple[np.ndarray, int]:
    """8-connected components of `mask`: labels 1..n (0 outside), numbered by their first pixel in raster order.

    Runs of each row are found with NumPy, runs of neighbouring rows that touch (diagonals included) are joined by a
    union-find over runs, and the labels are painted back run by run."""
    h, w = mask.shape
    m = np.zeros((h, w + 2), np.int8)
    m[:, 1:-1] = mask
    d = np.diff(m, axis=1)
    sy, sx = np.nonzero(d == 1)                      # run starts (x of the first pixel)
    _, ex = np.nonzero(d == -1)                      # run ends (x one past the last pixel)
    n = len(sx)
    if n == 0:
        return np.zeros((h, w), np.int32), 0
    parent = list(range(n))
    sxl, exl = sx.tolist(), ex.tolist()

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    row_first = np.searchsorted(sy, np.arange(h + 1)).tolist()
    for y in range(1, h):
        i, a1 = row_first[y - 1], row_first[y]       # runs of the row above
        j, b1 = row_first[y], row_first[y + 1]       # runs of this row
        while i < a1 and j < b1:
            # touching with diagonals: [sx_i, ex_i) and [sx_j, ex_j) overlap once widened by one
            if sxl[i] <= exl[j] and sxl[j] <= exl[i]:
                ri, rj = find(i), find(j)
                if ri < rj:
                    parent[rj] = ri
                elif rj < ri:
                    parent[ri] = rj
            if exl[i] < exl[j]:
                i += 1
            else:
                j += 1
    roots = np.array([find(i) for i in range(n)])
    _, ids = np.unique(roots, return_inverse=True)   # a piece's root is its first run, so raster order holds
    lengths = ex - sx
    rows = np.repeat(sy, lengths)
    starts = np.repeat(sx - np.cumsum(lengths) + lengths, lengths)
    cols = starts + np.arange(int(lengths.sum()))
    out = np.zeros((h, w), np.int32)
    out[rows, cols] = np.repeat(ids + 1, lengths)
    return out, int(ids.max()) + 1


def dilate(mask: np.ndarray, r: int = 1) -> np.ndarray:
    out = mask.copy()
    for _ in range(r):
        p = np.pad(out, 1)
        out = p[1:-1, 1:-1] | p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
    return out


def erode(mask: np.ndarray, r: int = 1) -> np.ndarray:
    return ~dilate(~mask, r)


def gaussian(a: np.ndarray, sigma: float) -> np.ndarray:
    """Separable Gaussian blur of a 2-D array (edges replicated)."""
    if sigma <= 0:
        return a.astype(np.float32)
    r = max(1, int(math.ceil(3 * sigma)))
    x = np.arange(-r, r + 1, dtype=np.float32)
    k = np.exp(-0.5 * (x / sigma) ** 2)
    k /= k.sum()
    out = a.astype(np.float32)
    for axis in (0, 1):
        p = np.pad(out, [(r, r) if i == axis else (0, 0) for i in range(2)], mode="edge")
        acc = np.zeros_like(out)
        for i, kv in enumerate(k):
            sl = [slice(None), slice(None)]
            sl[axis] = slice(i, i + out.shape[axis])
            acc += kv * p[tuple(sl)]
        out = acc
    return out


def box_blur(a: np.ndarray, r: int) -> np.ndarray:
    """Mean over a (2r+1)^2 window (edges replicated), by summed-area table."""
    if r <= 0:
        return a.astype(np.float32)
    p = np.pad(a.astype(np.float64), r + 1, mode="edge")
    s = p.cumsum(0).cumsum(1)
    n = 2 * r + 1
    h, w = a.shape
    out = s[n:n + h, n:n + w] - s[:h, n:n + w] - s[n:n + h, :w] + s[:h, :w]
    return (out / (n * n)).astype(np.float32)


def ndtri(p: np.ndarray) -> np.ndarray:
    """The inverse of the standard normal CDF (Acklam's rational approximation, |error| < 1.2e-9)."""
    a = [-3.969683028665376e+01, 2.209460984245205e+02, -2.759285104469687e+02, 1.383577518672690e+02,
         -3.066479806614716e+01, 2.506628277459239e+00]
    b = [-5.447609879822406e+01, 1.615858368580409e+02, -1.556989798598866e+02, 6.680131188771972e+01,
         -1.328068155288572e+01]
    c = [-7.784894002430293e-03, -3.223964580411365e-01, -2.400758277161838e+00, -2.549732539343734e+00,
         4.374664141464968e+00, 2.938163982698783e+00]
    d = [7.784695709041462e-03, 3.224671290700398e-01, 2.445134137142996e+00, 3.754408661907416e+00]
    p = np.clip(np.asarray(p, np.float64), 1e-9, 1 - 1e-9)
    out = np.empty_like(p)
    lo, hi = p < 0.02425, p > 1 - 0.02425
    mid = ~(lo | hi)
    q = np.sqrt(-2 * np.log(p[lo]))
    out[lo] = (((((c[0] * q + c[1]) * q + c[2]) * q + c[3]) * q + c[4]) * q + c[5]) / \
        ((((d[0] * q + d[1]) * q + d[2]) * q + d[3]) * q + 1)
    q = np.sqrt(-2 * np.log(1 - p[hi]))
    out[hi] = -(((((c[0] * q + c[1]) * q + c[2]) * q + c[3]) * q + c[4]) * q + c[5]) / \
        ((((d[0] * q + d[1]) * q + d[2]) * q + d[3]) * q + 1)
    q = p[mid] - 0.5
    r = q * q
    out[mid] = (((((a[0] * r + a[1]) * r + a[2]) * r + a[3]) * r + a[4]) * r + a[5]) * q / \
        (((((b[0] * r + b[1]) * r + b[2]) * r + b[3]) * r + b[4]) * r + 1)
    return out


def ndtr(x: np.ndarray) -> np.ndarray:
    """The standard normal CDF (via erf's Abramowitz-Stegun 7.1.26, |error| < 1.5e-7)."""
    z = np.asarray(x, np.float64) / math.sqrt(2)
    s = np.sign(z)
    z = np.abs(z)
    t = 1 / (1 + 0.3275911 * z)
    y = 1 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * np.exp(-z * z)
    return 0.5 * (1 + s * y)


# -- colour ---------------------------------------------------------------------------------------------------------------

def srgb_to_lab(rgb: np.ndarray) -> np.ndarray:
    """sRGB 0..1 (... x 3) to CIE L*a*b* (D65)."""
    c = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    m = np.array([[0.4124564, 0.3575761, 0.1804375], [0.2126729, 0.7151522, 0.0721750], [0.0193339, 0.1191920, 0.9503041]])
    xyz = c @ m.T / np.array([0.95047, 1.0, 1.08883])
    f = np.where(xyz > (6 / 29) ** 3, np.cbrt(xyz), xyz / (3 * (6 / 29) ** 2) + 4 / 29)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def delta_e2000(lab1: np.ndarray, lab2: np.ndarray) -> np.ndarray:
    """CIEDE2000 colour difference (broadcasting over the last axis of 3)."""
    L1, a1, b1 = lab1[..., 0], lab1[..., 1], lab1[..., 2]
    L2, a2, b2 = lab2[..., 0], lab2[..., 1], lab2[..., 2]
    C1, C2 = np.hypot(a1, b1), np.hypot(a2, b2)
    Cm = (C1 + C2) / 2
    G = 0.5 * (1 - np.sqrt(Cm ** 7 / (Cm ** 7 + 25.0 ** 7)))
    a1p, a2p = (1 + G) * a1, (1 + G) * a2
    C1p, C2p = np.hypot(a1p, b1), np.hypot(a2p, b2)
    h1p = np.degrees(np.arctan2(b1, a1p)) % 360
    h2p = np.degrees(np.arctan2(b2, a2p)) % 360
    dLp = L2 - L1
    dCp = C2p - C1p
    dh = h2p - h1p
    dh = np.where(dh > 180, dh - 360, np.where(dh < -180, dh + 360, dh))
    dh = np.where(C1p * C2p == 0, 0, dh)
    dHp = 2 * np.sqrt(C1p * C2p) * np.sin(np.radians(dh / 2))
    Lpm = (L1 + L2) / 2
    Cpm = (C1p + C2p) / 2
    hs = h1p + h2p
    hpm = np.where(C1p * C2p == 0, hs, np.where(np.abs(h1p - h2p) <= 180, hs / 2, np.where(hs < 360, (hs + 360) / 2, (hs - 360) / 2)))
    T = (1 - 0.17 * np.cos(np.radians(hpm - 30)) + 0.24 * np.cos(np.radians(2 * hpm)) + 0.32 * np.cos(np.radians(3 * hpm + 6))
         - 0.20 * np.cos(np.radians(4 * hpm - 63)))
    dtheta = 30 * np.exp(-(((hpm - 275) / 25) ** 2))
    Rc = 2 * np.sqrt(Cpm ** 7 / (Cpm ** 7 + 25.0 ** 7))
    Sl = 1 + 0.015 * (Lpm - 50) ** 2 / np.sqrt(20 + (Lpm - 50) ** 2)
    Sc = 1 + 0.045 * Cpm
    Sh = 1 + 0.015 * Cpm * T
    Rt = -np.sin(np.radians(2 * dtheta)) * Rc
    return np.sqrt((dLp / Sl) ** 2 + (dCp / Sc) ** 2 + (dHp / Sh) ** 2 + Rt * (dCp / Sc) * (dHp / Sh))


# -- the blocking kit -----------------------------------------------------------------------------------------------------

CLIPS = ("down", "rest", "up")
FIGURE_UNITS = float(json.loads((ART / "figure-parts.json").read_text())["figureHeight"])


def load_kit(kit_dir: Path) -> dict:
    """The blocking kit (tools/figure-frames/kit writes it; rig.py's `kit` command writes a stand-in of the same shape):
    `kit.json` with the framing (the canvas, the ground line's y, the scale, the hips' x) and the 12 fps frames' timing.

    Returned with the keys the ingest tools use, whatever spelling the kit chose: canvas (w, h), ground_y, hip_x,
    px_per_psd (pixels per PSD pixel of the figure), body_px (the figure's height unit in kit pixels), fps, and
    clips {name: {start, end (the export's seconds), frames}}."""
    kit_dir = Path(kit_dir)
    raw = json.loads((kit_dir / "kit.json").read_text())
    timing = json.loads((kit_dir / "timing.json").read_text()) if (kit_dir / "timing.json").exists() else {}

    def pick(d, *names, default=None):
        for n in names:
            cur = d
            ok = True
            for part in n.split("."):
                if isinstance(cur, dict) and part in cur:
                    cur = cur[part]
                else:
                    ok = False
                    break
            if ok:
                return cur
        return default

    framing = raw.get("framing", raw)                    # the kit lane's kit.json nests the framing; the stand-in's does not
    canvas = pick(framing, "canvas", "canvasSize", default=[1536, 1536])
    if isinstance(canvas, dict):
        canvas = [canvas.get("width", 1536), canvas.get("height", 1536)]
    kit = dict(dir=str(kit_dir), raw=raw, canvas=tuple(int(v) for v in canvas[:2]), standIn=bool(raw.get("standIn")))
    kit["ground_y"] = float(pick(framing, "groundY", "ground_y", "groundLineY", "ground.y"))
    kit["hip_x"] = float(pick(framing, "hipsX", "hipX", "hip_x", "hips.x", "originX"))
    kit["px_per_psd"] = float(pick(framing, "scalePxPerFigureUnit", "pxPerPsd", "scale", "unit", "pixelsPerUnit"))
    # the figure's height in the app's own unit (FigurePartArt.figureHeight, PSD px): the height Home draws as 196 pt
    kit["body_px"] = FIGURE_UNITS * kit["px_per_psd"]
    kit["fps"] = float(pick(raw, "sequences12.fps", "fps", "frameRate", default=12))
    # each clip's span in the export's seconds: the kit lane's `videos` (the 12 fps frames cover the same spans), else
    # timing.json's `clips` (the stand-in's)
    timing_path = kit_dir / "frames-12" / "timing.json"
    if not timing_path.exists():
        timing_path = kit_dir / "timing.json"
    timing = json.loads(timing_path.read_text()) if timing_path.exists() else {}
    kit["clips"] = {}
    for name in CLIPS:
        folder = kit_dir / "frames-12" / name
        n = len(sorted(folder.glob("*.png"))) if folder.exists() else 0
        seq = (timing.get("sequences") or {}).get(name)
        if seq:
            start = float(seq[0].get("tExport", seq[0].get("t", 0.0)))
            end = float(seq[-1].get("tExport", seq[-1].get("t", start))) + 1 / kit["fps"]
        else:
            c = (timing.get("clips") or {}).get(name) or (raw.get("videos") or {}).get(name)
            if c is None:
                continue
            start = float(pick(c, "start", "from", default=0.0))
            end = float(pick(c, "end", "to", default=start))
        kit["clips"][name] = dict(start=round(start, 4), end=round(end, 4), frames=n)
    return kit


def kit_frames(kit: dict, clip: str) -> list[Path]:
    return sorted((Path(kit["dir"]) / "frames-12" / clip).glob("*.png"))
