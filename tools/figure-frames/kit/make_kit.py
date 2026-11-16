#!/usr/bin/env python3
"""The generation kit for the figure's drawn frames (D-UI-21): everything an image and video model is given to repaint the
child sitting down on the ground, resting and rising, built from the illustrator's originals and Release's own poses.

Usage (a Python with Pillow and NumPy, ffmpeg on the PATH; run with -I):
    python3 -I tools/figure-frames/kit/make_kit.py [--out KIT_DIR] [--export EXPORT.json] [--jobs N]
    python3 -I tools/figure-frames/kit/make_kit.py --check [--out KIT_DIR]

Without `--export` the tool runs `tools/figure-rig/app-probe/run.sh export-home` itself (SCRIPT below, flat slope, 30 fps,
the child) into the kit (the probe's build lives in FIGURE_PROBE_DIR, default `<out>/../probe`). `--check` rebuilds the whole
kit, the export included, into a temporary directory and compares every file's SHA-256 with the last build's `kit.json`:
the kit is deterministic or the check fails. The kit itself is not committed; tools/figure-frames/README.md says what is in it.

What it writes (KIT_DIR: --out, else $FRAMES_KIT_DIR, else $TMPDIR/longroad-frames-kit/kit-child-sit):
- character-sheet.png, character-sheet-info.json: the child exactly as the illustrator painted it (her original parts at
  their painted positions, in her layer order), on white, 2048 x 2048, the figure about 1400 px tall.
- colour/key-NN-NAME.png, mannequin/key-NN-NAME.png, keys.json: the action's key poses, found in the export by rules.
- videos/blocking-{down,up,rest}-{colour,mannequin}.mp4 (24 fps), videos/blocking-all.mp4 (both variants side by side, for
  people), frames-12/{down,up,rest}[-mannequin]/NNNN.png with timing.json.
- run-sheet.md, run-sheet.zh.md: the generations of the lead's plan as steps; contact.jpg: one sheet to look at.
- kit.json: the framing, the export's script, the git commit, every file's hash.
- source/export-home.json: the export the kit was built from.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
import shutil
import subprocess
import sys
import tempfile
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / "tools" / "watercolor-art"))
import figure_parts  # noqa: E402

KIT_VERSION = "1.0.0"
LAB_ART = ROOT / "examples" / "character-parts-lab" / "art"
PROBE = ROOT / "tools" / "figure-rig" / "app-probe" / "run.sh"
DEFAULT_OUT = Path(os.environ.get("FRAMES_KIT_DIR") or Path(tempfile.gettempdir()) / "longroad-frames-kit" / "kit-child-sit")
FONT = Path("/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc")

# -- the export ---------------------------------------------------------------------------------------------------------
SCRIPT = "walking:3,resting:12,walking:8"
SLOPE = "flat"
EXPORT_FPS = 30

# -- the framing: one for every key and every video frame ------------------------------------------------------------------
CANVAS = 1536            # px, square, pure white
SCALE = 0.72             # px per figure unit (figure units are the PSD's pixels): the standing child about 900 px tall
HIPS_X = 784             # px: figure space's origin (the ground point under the standing hip) in x, the same in every frame
GROUND_Y = 1210          # px: the ground line (figure space's y = 0)
GROUND_LINE = dict(colour=(150, 150, 150), width=3)
REACH = 1.5              # px: the strips' seam reach, as Home draws it (FigureDrawing.seamOverlap, 0.5 pt at @3x)
VIDEO_FPS = 24
SEQUENCE_FPS = 12

# -- the character sheet ---------------------------------------------------------------------------------------------------
SHEET_CANVAS = 2048
SHEET_ZOOM = 1.2         # her PSD pixels to sheet pixels: her figure is 1168 px tall in the PSD, about 1400 here

# -- the mannequin: flat shapes from the parts' alpha ---------------------------------------------------------------------
FAR = ("hand_far", "farm_far", "uarm_far", "shin_far", "thigh_far", "shoe_far")
NEAR = ("hand_near", "farm_near", "uarm_near", "shin_near", "thigh_near", "shoe_near")
SCARF = ("scarf_tail", "scarf_collar")
TONES = dict(body=(150, 150, 150), far=(88, 88, 88), near=(205, 205, 205), scarf=(176, 140, 140), eye=(20, 20, 20))
EYE_PSD = (1000.0, 441.0)  # the eye's middle on her canvas (the eye highlight's box), carried by the face part
EYE_RADIUS = 13.0          # figure units
ALPHA_GAIN = 2.0           # her parts' soft watercolour alpha made solid for the flat shapes (inside 1, the rim still soft)

# -- the key poses ---------------------------------------------------------------------------------------------------------
KEYS = [
    ("stand", "Standing still on both feet after the stride has stopped, arms hanging, looking ahead."),
    ("look-down", "Looks down at the spot on the ground and takes a breath; the near foot has shuffled forward, the body still upright."),
    ("hips-back", "The hips start back and down, the knees bend, the torso tips forward over the feet and the arms come forward for balance."),
    ("crouch", "Deepest crouch just above the ground: knees fully bent, the hips low behind the heels, the near hand reaching back for the ground."),
    ("land", "The hips touch down on the ground behind the heels, the near hand on the ground beside the hip, the knees up in front."),
    ("seat", "Settled seat on the ground: knees drawn up, both hands resting on the knees, back rounded softly."),
    ("press", "Ready to rise: the feet drawn in close to the hips, the near hand pressing on the ground beside the hip, the body leaning forward."),
    ("hips-up", "The hips lift off the ground, the weight comes forward over the feet, the near hand leaving the ground."),
    ("nearly-up", "Nearly standing: the knees straightening, the torso coming upright over the feet, the near arm swinging forward."),
    ("standing", "Standing balanced again, upright and still, about to step off."),
]
EYE_SWAPS = ("eye_hi", "features")  # parts whose attachments are the blink: a key is never taken mid-blink


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def save_png(image: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, format="PNG", compress_level=6)


def font(size: int):
    return ImageFont.truetype(str(FONT), size) if FONT.exists() else ImageFont.load_default()


# == the character sheet ==================================================================================================

def character_sheet(out: Path) -> dict:
    """Her 20 original parts, untouched, each at its painted box on her canvas, in her layer order (the PSD's, bottom to top),
    over white; the figure's box scaled by SHEET_ZOOM and centred on the sheet."""
    table = json.loads((LAB_ART / "parts.json").read_text())
    names = sorted(table["parts"], key=lambda n: table["parts"][n]["layerIndex"])
    width, height = table["canvas"]
    layer = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    for name in names:
        box = table["parts"][name]["bbox"]
        part = Image.open(LAB_ART / "original" / f"{name}.png").convert("RGBA")
        if part.size != (box[2] - box[0], box[3] - box[1]):
            raise SystemExit(f"original/{name}.png: {part.size} does not match its box {box}")
        layer.alpha_composite(part, (box[0], box[1]))
    x0, y0, x1, y1 = layer.getbbox()
    white = Image.new("RGBA", layer.size, (255, 255, 255, 255))
    white.alpha_composite(layer)
    crop = white.convert("RGB").crop((x0, y0, x1, y1))
    size = (round((x1 - x0) * SHEET_ZOOM), round((y1 - y0) * SHEET_ZOOM))
    figure = crop.resize(size, Image.LANCZOS)
    sheet = Image.new("RGB", (SHEET_CANVAS, SHEET_CANVAS), (255, 255, 255))
    left, top = (SHEET_CANVAS - size[0]) // 2, (SHEET_CANVAS - size[1]) // 2
    sheet.paste(figure, (left, top))
    save_png(sheet, out / "character-sheet.png")
    feet = {side: table["parts"][f"shoe_{side}"]["bbox"][3] for side in ("near", "far")}
    info = {
        "file": "character-sheet.png",
        "canvas": [SHEET_CANVAS, SHEET_CANVAS],
        "background": "#FFFFFF",
        "source": "examples/character-parts-lab/art/original/*.png at art/parts.json's boxes, in layerIndex order (her PSD's)",
        "parts": names,
        "psdBox": [x0, y0, x1, y1],
        "zoom": SHEET_ZOOM,
        "figureBox": [left, top, left + size[0], top + size[1]],
        "figureHeightPx": size[1],
        "groundY": round(top + (y1 - y0) * SHEET_ZOOM, 1),
        "groundNote": "the lowest ink of her figure (the near shoe's sole, the foot she stands on); the far shoe is lifted "
                      f"{round((feet['near'] - feet['far']) * SHEET_ZOOM, 1)} px (she drew it toe-down behind)",
        "pose": "her drawn pose: side view facing right, mid-stride (the near leg forward, the far foot behind on its toe, "
                "the arms swinging)",
    }
    (out / "character-sheet-info.json").write_text(json.dumps(info, indent=1) + "\n")
    return info


# == the export and its moments ===========================================================================================

def run_export(path: Path, probe_dir: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, FIGURE_PROBE_DIR=str(probe_dir))
    env["PATH"] = "/opt/swift-root/usr/bin:" + env.get("PATH", "")
    print(f"make_kit: exporting Release's poses ({SCRIPT}, {SLOPE}, {EXPORT_FPS} fps); the probe's first build takes minutes")
    subprocess.run([str(PROBE), "export-home", str(path), SCRIPT, "--slope", SLOPE, "--fps", str(EXPORT_FPS)],
                   check=True, env=env, cwd=str(ROOT))


PARTS_BOX = {name: v["bbox"] for name, v in json.loads((LAB_ART / "parts.json").read_text())["parts"].items()}
LANDMARKS = json.loads((LAB_ART / "landmarks.json").read_text())


def carry(pose, part: str, point) -> tuple[float, float]:
    """A point on her canvas (PSD px) carried into figure space by the part's strip nearest to it."""
    entry = next(p for p in pose if p["part"] == part)
    x, y = point[0] - PARTS_BOX[part][0], point[1] - PARTS_BOX[part][1]
    best = None
    for s in entry["strips"]:
        sx, sy, sw, sh = s[:4]
        distance = max(sx - x, x - sx - sw, sy - y, y - sy - sh, 0.0)
        if best is None or distance < best[0]:
            best = (distance, s)
    a, b, c, d, tx, ty = best[1][4:10]
    return a * x + c * y + tx, b * x + d * y + ty


def track(frames) -> list[dict]:
    """Per export frame: the hip, the near wrist, the near heel and the head's front, in figure units."""
    rows = []
    for f in frames:
        pose = f["pose"]
        rows.append(dict(hip=carry(pose, "thigh_near", LANDMARKS["hip"]), wrist=carry(pose, "hand_near", LANDMARKS["wristN"]),
                         heel=carry(pose, "shoe_near", LANDMARKS["heelN"]), head=carry(pose, "face", (960, 450))))
    return rows


def blinking(frame) -> bool:
    return any(p["part"] in EYE_SWAPS and p.get("attachment") for p in frame["pose"])


def moments(doc) -> dict:
    """The action's moments, from the export's clips and its poses (frame indices at EXPORT_FPS)."""
    frames = doc["frames"]
    rows = track(frames)
    n = len(frames)

    def first(cond, start=0, end=None):
        for i in range(start, n if end is None else end):
            if cond(i):
                return i
        raise SystemExit("make_kit: a moment of the action was not found; has the export changed?")

    down = first(lambda i: "sit_ground_down" in frames[i]["clips"])
    idle = first(lambda i: "sit_ground_idle" in frames[i]["clips"], down)
    up = first(lambda i: "sit_ground_up" in frames[i]["clips"], idle)
    step = first(lambda i: frames[i].get("loco") == "starting", up)
    hip_y = [r["hip"][1] for r in rows]
    stand_y, seat_y = hip_y[down - 1], hip_y[up - 1]
    drop = seat_y - stand_y  # > 0: y is down
    # The hips start down: the first frame from which the hip sinks more than a unit a frame for three frames (the breath
    # before it dips the hip a little, slowly).
    descent = first(lambda i: all(hip_y[j] - hip_y[j - 1] > 1.0 for j in range(i + 1, i + 4)), down + EXPORT_FPS // 2)
    land = first(lambda i: hip_y[i] >= seat_y - 3, descent)

    def still(i, k=6, eps=0.3):
        return all(math.dist(rows[j]["wrist"], rows[j - 1]["wrist"]) < eps for j in range(i, i + k))

    seat = first(lambda i: still(i), land + 1)
    heel_moved = first(lambda i: abs(rows[i]["heel"][0] - rows[i - 1]["heel"][0]) > 0.5, up)
    press = first(lambda i: all(abs(rows[j]["heel"][0] - rows[j - 1]["heel"][0]) < 0.05 for j in range(i, i + 3)), heel_moved)
    rising = first(lambda i: hip_y[i] < seat_y - 2, up)
    keys = {
        "stand": down - 1,
        "look-down": descent - 1,
        "hips-back": first(lambda i: hip_y[i] >= stand_y + 0.2 * drop, descent),
        "crouch": land - 6,
        "land": land,
        "seat": seat,
        "press": press,
        "hips-up": first(lambda i: hip_y[i] <= seat_y - 0.2 * drop, rising),
        "nearly-up": first(lambda i: hip_y[i] <= seat_y - 0.85 * drop, rising),
        "standing": step - 3,
    }
    for name, i in list(keys.items()):
        # Never mid-blink: the nearest open-eyed frame within three.
        for offset in (0, 1, -1, 2, -2, 3, -3):
            if 0 <= i + offset < n and not blinking(frames[i + offset]):
                keys[name] = i + offset
                break
    order = [keys[name] for name, _ in KEYS]
    if order != sorted(order) or len(set(order)) != len(order):
        raise SystemExit(f"make_kit: the keys are out of order: {keys}")
    breath = next((i for i in range(seat, up) if "seat_deep_breath" in frames[i]["clips"]), up)
    return dict(down=down, idle=idle, up=up, step=step, descent=descent, land=land, seat=seat, breath=breath, keys=keys,
                standHipY=stand_y, seatHipY=seat_y)


def windows(m: dict, n: int) -> dict:
    """The blocking videos' spans in export seconds (start inclusive, end inclusive)."""
    f = EXPORT_FPS
    last = 1.0 / VIDEO_FPS  # a span of S seconds holds S * VIDEO_FPS frames: its last frame starts one frame before S
    down = (m["keys"]["stand"] / f, min(m["seat"] / f + 1.0, m["keys"]["stand"] / f + 5.0 - last))  # the plan: 5 s or less
    up = (max(m["up"] / f - 1.0, m["keys"]["standing"] / f - 5.0), m["keys"]["standing"] / f)
    rest = (m["seat"] / f, m["seat"] / f + 4.0 - last)
    if rest[1] > m["breath"] / f:
        rest = (m["breath"] / f - 4.0, m["breath"] / f - last)
    return {"down": down, "up": up, "rest": rest, "all": (0.0, (n - 1) / f)}


def sample(span, fps: int, n: int) -> list[tuple[float, int]]:
    """Times at `fps` through `span` and the export frame nearest each (nearest time)."""
    start, end = span
    count = int(math.floor((end - start) * fps + 1e-9)) + 1
    out = []
    for k in range(count):
        t = start + k / fps
        out.append((round(t, 6), min(n - 1, max(0, int(math.floor(t * EXPORT_FPS + 0.5 + 1e-9))))))
    return out


# == drawing a pose =========================================================================================================

def blank() -> Image.Image:
    im = Image.new("RGB", (CANVAS, CANVAS), (255, 255, 255))
    d = ImageDraw.Draw(im)
    w = GROUND_LINE["width"]
    d.rectangle((0, GROUND_Y - w // 2, CANVAS - 1, GROUND_Y - w // 2 + w - 1), fill=GROUND_LINE["colour"])
    return im


def colour(pose) -> Image.Image:
    """The figure as Home draws it (figure_parts.draw_pose: the app's own part images, strip by strip, the same seam reach),
    without the scene's light, on white with the ground line."""
    figure = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    figure_parts.draw_pose(figure, pose, (HIPS_X, GROUND_Y), SCALE, REACH)
    out = blank().convert("RGBA")
    out.alpha_composite(figure)
    return out.convert("RGB")


def tone(part: str):
    if part in FAR:
        return TONES["far"]
    if part in NEAR:
        return TONES["near"]
    if part in SCARF:
        return TONES["scarf"]
    return TONES["body"]


def mannequin(pose) -> Image.Image:
    """The same pose as flat shapes: each part's coverage (drawn as Home draws it, its alpha made solid) filled with its group's
    tone, back to front, so the painted edges and colours are gone; a dark dot for the eye."""
    rgb = np.full((CANVAS, CANVAS, 3), 255.0, np.float32)
    w = GROUND_LINE["width"]
    rgb[GROUND_Y - w // 2:GROUND_Y - w // 2 + w, :, :] = GROUND_LINE["colour"]
    for part in pose:
        if part.get("attachment") == "none":
            continue
        layer = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
        figure_parts.draw_pose(layer, [part], (HIPS_X, GROUND_Y), SCALE, REACH)
        box = layer.getbbox()
        if not box:
            continue
        x0, y0, x1, y1 = box
        a = np.asarray(layer.getchannel("A").crop(box), np.float32) / 255.0
        a = np.clip(a * ALPHA_GAIN, 0.0, 1.0)[..., None]
        rgb[y0:y1, x0:x1] = rgb[y0:y1, x0:x1] * (1 - a) + np.asarray(tone(part["part"]), np.float32) * a
    image = Image.fromarray(np.clip(np.round(rgb), 0, 255).astype(np.uint8), "RGB")
    ex, ey = carry(pose, "face", EYE_PSD)
    cx, cy, r = HIPS_X + SCALE * ex, GROUND_Y + SCALE * ey, SCALE * EYE_RADIUS
    big = Image.new("L", (CANVAS * 4, CANVAS * 4), 0)
    ImageDraw.Draw(big).ellipse(((cx - r) * 4, (cy - r) * 4, (cx + r) * 4, (cy + r) * 4), fill=255)
    box = (math.floor(cx - r) - 2, math.floor(cy - r) - 2, math.ceil(cx + r) + 2, math.ceil(cy + r) + 2)
    mask = big.crop(tuple(v * 4 for v in box)).resize((box[2] - box[0], box[3] - box[1]), Image.BOX)
    image.paste(TONES["eye"], box, mask)
    return image


_DOC: dict = {}


def _render(job):
    index, cache = job
    pose = _DOC["frames"][index]["pose"]
    c, m = cache / "colour" / f"{index:04d}.png", cache / "mannequin" / f"{index:04d}.png"
    save_png(colour(pose), c)
    save_png(mannequin(pose), m)
    return index


def _init(path: str):
    _DOC.update(json.loads(Path(path).read_text()))
    figure_parts.use_body(_DOC.get("body"))


def render_all(export: Path, indices, cache: Path, jobs: int) -> None:
    todo = sorted(set(indices))
    print(f"make_kit: drawing {len(todo)} export frames, colour and mannequin ({jobs} jobs)")
    if jobs <= 1:
        _init(str(export))
        for i in todo:
            _render((i, cache))
        return
    with Pool(jobs, initializer=_init, initargs=(str(export),)) as pool:
        for k, _ in enumerate(pool.imap_unordered(_render, [(i, cache) for i in todo], chunksize=4)):
            if k % 100 == 99:
                print(f"  {k + 1} / {len(todo)}")


# == videos =================================================================================================================

def encode(frames: list[Path], out: Path, fps: int) -> None:
    """H.264, yuv420p, one thread and bit-exact flags so the same frames give the same file with the same ffmpeg."""
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=out.parent) as tmp:
        for k, src in enumerate(frames):
            os.symlink(src, Path(tmp) / f"{k + 1:05d}.png")
        subprocess.run(
            ["ffmpeg", "-v", "error", "-y", "-framerate", str(fps), "-i", str(Path(tmp) / "%05d.png"),
             "-c:v", "libx264", "-preset", "medium", "-crf", "16", "-pix_fmt", "yuv420p", "-threads", "1",
             "-x264-params", "threads=1", "-fflags", "+bitexact", "-flags:v", "+bitexact", "-map_metadata", "-1",
             "-movflags", "+faststart", str(out)],
            check=True,
        )


def side_by_side(cache: Path, index: int, t: float, clips, out: Path) -> None:
    c = Image.open(cache / "colour" / f"{index:04d}.png")
    m = Image.open(cache / "mannequin" / f"{index:04d}.png")
    half = CANVAS // 2
    page = Image.new("RGB", (CANVAS, half + 40), (255, 255, 255))
    page.paste(c.resize((half, half), Image.LANCZOS), (0, 40))
    page.paste(m.resize((half, half), Image.LANCZOS), (half, 40))
    label = f"{t:5.2f} s   {', '.join(clips) if clips else 'walking (figure space: the ground does not scroll)'}"
    ImageDraw.Draw(page).text((12, 8), label, font=font(22), fill=(40, 34, 30))
    save_png(page, out)


# == the run sheet ==========================================================================================================

TAIL = ("Plain pure white background, no cast shadow, no ground texture, no text, no border, no watermark. Fixed camera, "
        "exact side view, the character faces right.")
G0_PROMPT = ("The same character as in the reference image, redrawn standing in the same pose: a small child with short brown "
             "hair, a red scarf with a tail hanging behind, a yellow coat, brown trousers and grey shoes. The same hand-painted "
             "watercolour children's-book illustration style: soft flat watercolour washes with gentle paper grain, thin "
             "dark-brown hand-drawn outline, the same colours, the same proportions, full body. " + TAIL)
G1_PROMPT = ("A character turnaround sheet of the same character in the same watercolour style: four full-body views in a row "
             "at the same size: side view facing right, three-quarter front view, front view, three-quarter back view. Same "
             "clothes, colours, proportions and outline in every view. Plain pure white background, no text, no border, no "
             "watermark.")


def key_prompt(line: str) -> str:
    return ("Redraw the character of the first image in exactly the pose of the second image. The pose: " + line[0].lower() +
            line[1:] + " The same position of the head, the torso, both arms and both legs, the same proportions, the same size in the "
            "frame. Paint it as ONE whole hand-painted watercolour drawing in the style of the first image: soft watercolour "
            "washes, thin dark-brown outline, the coat and the sleeves folding naturally where the body bends, the scarf "
            "hanging by its own weight. No separate cut-out parts, no joints showing, nothing showing through anything else. "
            + TAIL)


V1_PROMPT = ("Hand-painted watercolour children's-book animation. The child from @Image1 sits down on the ground, following "
             "exactly the movement and the timing of @Video1: a look down and a breath, the knees bend, the hips go back and "
             "down, one hand reaches the ground beside the hip, the child settles sitting with the knees drawn up and the hands "
             "on the knees. The coat and the scarf move like soft cloth and hang by their weight. Keep the character's design, "
             "colours and outline from @Image1 in every frame. Hand-drawn feel, no motion blur. " + TAIL)
V2_PROMPT = ("Hand-painted watercolour children's-book animation. The child from the first frame sits down on the ground: a look "
             "down and a breath, the knees bend, the hips go back and down, one hand reaches the ground beside the hip, the "
             "child settles sitting with the knees drawn up and the hands on the knees, as in the last frame. The coat and the "
             "scarf move like soft cloth and hang by their weight. Keep the character's design, colours and outline in every "
             "frame. Hand-drawn feel, no motion blur. " + TAIL)
V3_PROMPT = ("Hand-painted watercolour children's-book animation. The child from @Image1, sitting on the ground, gets up, "
             "following exactly the movement and the timing of @Video1: the feet are drawn in close, one hand presses on the "
             "ground behind, the hips lift and the weight comes forward over the feet, the knees straighten and the child "
             "stands upright and balanced. The coat and the scarf move like soft cloth and hang by their weight. Keep the "
             "character's design, colours and outline from @Image1 in every frame. Hand-drawn feel, no motion blur. " + TAIL)
V4_PROMPT = ("The child sits still on the ground with the hands on the knees: breathes slowly, blinks once, the scarf's tail "
             "stirs a little in a light breeze. Nothing else moves. Hand-painted watercolour children's-book animation, the "
             "same design, colours and outline in every frame. " + TAIL)
GREEN = "a flat solid green (#00B140) background"


def record_fields(lang: str = "en") -> str:
    if lang == "zh":
        return ("| 记录 | 填写 |\n|---|---|\n| 页面上显示的模型名 | |\n| 消耗积分 | |\n| 种子（如显示） | |\n"
                "| 实际用到的设置 | |\n| 结论（一句话：过 / 不过，为什么） | |\n")
    return ("| Record | Fill in |\n|---|---|\n| Model name as the page shows it | |\n| Credits it cost | |\n"
            "| Seed (if shown) | |\n| Settings actually used | |\n| Verdict (one line: pass / fail, and why) | |\n")


def run_sheet(keys: list[dict], kit: dict) -> tuple[str, str]:
    """The generations of the lead's plan (G0, G1, stage 1 per key, V1 to V4, the background test) as steps, English and
    Chinese (the prompts stay in English)."""
    win = kit["videos"]
    en, zh = [], []
    en.append(f"""# Run sheet: the child sits down, rests and rises (kit {KIT_VERSION})

This sheet turns the generation plan into steps you can follow in the Dreamina web page, top to bottom. You need: the kit
folder (this file sits in it), a signed-in Dreamina account, and a folder `out/` next to this file for what you download.

## Before you start (read once)

1. **What the files are.** `character-sheet.png` is the child exactly as the illustrator painted it: it is always the FIRST
   reference. `colour/key-NN-*.png` are the poses drawn by our rig (the pose to copy, not the style to copy).
   `mannequin/key-NN-*.png` are the same poses as flat shapes (dark grey = the far arm and leg, light grey = the near arm and
   leg, mid grey = the head and the body, pinkish grey = the scarf, the black dot = the eye, so the child faces right). `videos/blocking-*.mp4` are the movements to follow.
2. **Image generations** (G0, G1, the K blocks) use Dreamina's image generator (its model is called Seedream; pick the newest
   version the page offers that accepts several reference images). **Video generations** (V1 to V4, the background test) use
   its video generator (Seedance): "Omni reference" (images plus a reference video) and "First and last frame".
   The mode names here are what the plan expected; if the page names them differently, use the closest one and write the
   page's name in the record.
3. **Every prompt is English and is pasted exactly as written** (copy the text inside the grey box). Do not add names.
4. **Settings for images:** aspect ratio 1:1, the highest resolution offered, 1 image per generation if you can choose (or note
   how many came out). Leave style presets off.
5. **Saving.** Download every output unedited and save it under the name given in the block (`out/...`). If one generation
   gives several images, save them as `-a`, `-b`, `-c`... and say which one you judge best.
6. **Recording.** Fill in the small table under each block: the model name as the page shows it, the credits, the seed if the
   page shows one, the settings you really used, and one line of verdict.
7. **Budget: about 20 generations in all.** Stop a branch as soon as it clearly fails (each block says when).
8. **How to judge "her character":** put the output next to `character-sheet.png` at a small size (about a thumbnail on a
   phone). Same face shape, same hair, red scarf with the tail behind, yellow coat, brown trousers, grey shoes, thin brown
   outline, soft watercolour. A different child, a different style, crisp digital shading or extra details = fail.
""")
    zh.append(f"""# 生成步骤表：孩子坐下、休息、站起来（工具包 {KIT_VERSION}）

这张表把生成计划拆成一步一步的操作，在即梦（Dreamina）网页里从上往下做就行。需要：这个工具包文件夹（本文件就在里面）、
已登录的即梦账号、在本文件旁边建一个 `out/` 文件夹放下载的结果。

## 开始前（读一遍）

1. **文件是什么。** `character-sheet.png` 是画师原画的孩子，原样拼好：永远作为**第一张**参考图。
   `colour/key-NN-*.png` 是骨架画出的姿势（只学姿势，不学画法）。`mannequin/key-NN-*.png` 是同样的姿势画成灰色色块
   （深灰 = 远侧的胳膊和腿，浅灰 = 近侧的胳膊和腿，中灰 = 头和身体，偏粉的灰 = 围巾，黑点 = 眼睛，所以孩子朝右）。`videos/blocking-*.mp4` 是要跟随的动作。
2. **图片生成**（G0、G1、各个 K）用即梦的图片生成（模型叫 Seedream，选页面上最新、能放多张参考图的版本）。
   **视频生成**（V1 到 V4、背景测试）用即梦的视频生成（Seedance）：“全能参考”（图片加参考视频）和“首尾帧”。
   名字以页面为准；不一样就选最接近的，把页面上的名字记下来。
3. **提示词都是英文，原样复制粘贴**（灰框里的文字），不要加名字。
4. **图片设置：** 比例 1:1，选最高分辨率，能选的话每次 1 张（不能选就记下出了几张）。不要开风格预设。
5. **保存。** 每个结果原样下载，按每块写的文件名存（`out/...`）。一次出了几张，就存成 `-a`、`-b`、`-c`……并写哪张最好。
6. **记录。** 每块下面的小表都填：页面显示的模型名、积分、种子（有就填）、实际设置、一句话结论。
7. **预算：一共大约 20 次生成。** 一条路明显不行就停（每块写了什么时候停）。
8. **怎么判断“是她的角色”：** 把结果和 `character-sheet.png` 并排、缩小到手机上缩略图那么大看：脸型、头发、红围巾尾巴在后面、
   黄外套、棕裤子、灰鞋、细棕色勾线、柔和水彩。换了个孩子、换了画风、数码感的硬阴影、多出细节 = 不过。
""")

    def block(title, title_zh, mode, mode_zh, refs, prompt, settings, settings_zh, outs, stop, stop_zh, about="", about_zh=""):
        refs_en = "\n".join(f"   {i + 1}. " + (f"`{r}`" if " " not in r else r) for i, r in enumerate(refs))
        en.append(f"""
## {title}
{about}
1. Open: {mode}.
2. Add the references in this order:
{refs_en}
3. Paste this prompt:

```text
{prompt}
```

4. Settings: {settings}
5. Generate. Save the result as {outs}.
6. {stop}

{record_fields()}""")
        zh.append(f"""
## {title_zh}
{about_zh}
1. 打开：{mode_zh}。
2. 按这个顺序放参考：
{refs_en}
3. 粘贴提示词：

```text
{prompt}
```

4. 设置：{settings_zh}
5. 生成。结果存为 {outs}。
6. {stop_zh}

{record_fields("zh")}""")

    img_settings = "1:1, highest resolution, 1 image if you can choose."
    img_settings_zh = "1:1，最高分辨率，能选就 1 张。"
    block("G0, identity check (image)", "G0：角色是否保持（图片）",
          "the image generator (Seedream), with reference images", "图片生成（Seedream），带参考图",
          ["character-sheet.png"], G0_PROMPT, img_settings, img_settings_zh, "`out/G0-a.png` (retries: `-b`, `-c`)",
          "Note: her drawing is mid-stride, so 'the same pose' is a walking step; that is expected. Pass if, at the phone's "
          "size, it reads as her figure and not a new character. If it fails, try again up to three "
          "times in all, changing the wording a little or a setting (write down what you changed). **If all three fail, stop "
          "here and report: this route does not work with this model.**",
          "注意：她画的是走路迈步的样子，所以“同样的姿势”就是迈步，这是正常的。缩小到手机大小看，是她的角色、不是新角色，就算过。不过就再试，最多一共三次，每次稍改措辞或设置（记下改了什么）。"
          "**三次都不过就停在这里，报告：这个模型走不通。**")
    block("G1, another angle: a turnaround (image)", "G1：其他角度（转面图，图片）",
          "the image generator (Seedream), with reference images", "图片生成（Seedream），带参考图",
          ["character-sheet.png"], G1_PROMPT, "16:9 or the widest ratio offered (four views in a row), highest resolution.",
          "16:9 或最宽的比例（四个角度排一行），最高分辨率。", "`out/G1-a.png`",
          "One or two tries. This is for Roger to look at; the action below does not need it.",
          "试一到两次。这是给 Roger 看的，后面的动作不依赖它。")

    hard = ("crouch", "seat")
    order = [k for k in keys if k["name"] in hard] + [k for k in keys if k["name"] not in hard]
    en.append("""
## Stage 1: the key poses as whole drawings (image, two references each)

Do the two hardest keys first (the crouch and the seat), each twice: once with the **colour** pose and once with the
**mannequin** pose as the second reference. Compare: whichever gives the cleaner drawing (the right pose, her character,
nothing cutting through anything) is the variant you use for all the other keys; write your choice here: ________.
Pass for a key: the pose matches the reference pose, it is her character, and the seat reads as a child sitting, with
nothing cutting through anything.
""")
    zh.append("""
## 第一步：把关键姿势画成完整的画（图片，每次两张参考）

先做最难的两个（蹲到最低、坐稳），每个做两次：第二张参考一次用**彩色**姿势图，一次用**灰色人偶**姿势图。比一比：哪个画得更干净
（姿势对、是她的角色、没有穿插穿模），其余的关键姿势就都用那种；在这里写下你的选择：________。
一个关键姿势算过：姿势和参考一致，是她的角色，坐姿看得出是孩子坐着，没有任何东西穿过别的东西。
""")
    for k in order:
        tag = f"K{k['index']:02d}-{k['name']}"
        variants = ("colour", "mannequin") if k["name"] in hard else ("colour or mannequin, as chosen above",)
        for variant in variants:
            folder = "colour" if variant == "colour" else "mannequin" if variant == "mannequin" else "<colour|mannequin>"
            suffix = {"colour": "-colour", "mannequin": "-mannequin"}.get(variant, "")
            variant_zh = {"colour": "彩色", "mannequin": "灰色人偶"}.get(variant, "按上面的选择")
            block(f"{tag} (pose reference: {variant})", f"{tag}（姿势参考：{variant_zh}）",
                  "the image generator (Seedream), with reference images", "图片生成（Seedream），带参考图",
                  ["character-sheet.png", f"{folder}/{k['file']}"], key_prompt(k["line"]), img_settings, img_settings_zh,
                  f"`out/{tag}{suffix}-a.png`",
                  "If the pose is wrong, try once more; if two tries fail, note it and go on.",
                  "姿势不对就再试一次；两次都不行，记下来继续往下做。",
                  about=f"\nThe pose: {k['line']} (export time {k['t']:.2f} s)\n", about_zh=f"\n姿势：{k['zh']}（导出时间 {k['t']:.2f} 秒）\n")

    d, u, r = win["down"], win["up"], win["rest"]
    vid_settings = ("5 s (or the nearest length offered), ratio 1:1 if offered, else 4:3, the highest resolution your plan "
                    "allows. If the page asks for a 'motion strength' or similar, leave it at its default.")
    vid_settings_zh = "5 秒（或最接近的时长），比例能选 1:1 就选 1:1，否则 4:3，选你的套餐允许的最高分辨率。有“运动强度”之类的选项保持默认。"
    block("V1, the main bet: the lowering, following the blocking video", "V1：主押方案：坐下，跟随动作视频",
          "the video generator (Seedance), mode **Omni reference** (images and a reference video)",
          "视频生成（Seedance），**全能参考**模式（图片加参考视频）",
          ["image 1: `out/K01-stand-...png` (your best stage-1 standing drawing; if stage 1 failed, `character-sheet.png`)",
           f"video 1: `videos/blocking-down-<colour|mannequin>.mp4` (the variant chosen in stage 1; {d['seconds']:.2f} s)"],
          V1_PROMPT, vid_settings, vid_settings_zh, "`out/V1-a.mp4`",
          "In the prompt, @Image1 and @Video1 must point at the two references; if the page tags them differently, change "
          "only those tags. Pass: it follows the blocking's movement and stays her character in every frame.",
          "提示词里的 @Image1 和 @Video1 要对应这两个参考；页面的标记方式不同，只改这两个标记。过：动作跟着参考视频，每一帧都是她的角色。")
    block("V2, the alternative: first and last frame", "V2：备选方案：首尾帧",
          "the video generator (Seedance), mode **First and last frame**", "视频生成（Seedance），**首尾帧**模式",
          ["first frame: `out/K01-stand-...png` (best standing drawing)", "last frame: `out/K06-seat-...png` (best seat drawing)"],
          V2_PROMPT, vid_settings, vid_settings_zh, "`out/V2-a.mp4`",
          "If V1 already follows the blocking well, run V2 only once, to compare how lively it is.",
          "如果 V1 已经很好地跟随了动作，V2 只跑一次，用来比较哪个更生动。")
    block("V3, the rise", "V3：站起来",
          "the video generator (Seedance), mode **Omni reference**; or, if V1 failed and V2 worked, **First and last frame** "
          "(first = the seat drawing, last = the standing drawing, prompt as written without the @ tags)",
          "视频生成（Seedance），**全能参考**；如果 V1 不行而 V2 行，就用**首尾帧**（首帧 = 坐着的画，尾帧 = 站着的画，提示词照用、去掉 @ 标记）",
          ["image 1: `out/K06-seat-...png` (best seat drawing)",
           f"video 1: `videos/blocking-up-<colour|mannequin>.mp4` ({u['seconds']:.2f} s)"],
          V3_PROMPT, vid_settings, vid_settings_zh, "`out/V3-a.mp4`",
          "Pass as V1.", "判断标准同 V1。")
    block("V4, the rest as a loop", "V4：休息（循环）",
          "the video generator (Seedance), mode **First and last frame**", "视频生成（Seedance），**首尾帧**模式",
          ["first frame: `out/K06-seat-...png`", "last frame: the same `out/K06-seat-...png`"],
          V4_PROMPT, vid_settings, vid_settings_zh, "`out/V4-a.mp4`",
          f"For comparison of the calm, `videos/blocking-rest-colour.mp4` shows the rig's rest ({r['seconds']:.2f} s); it is "
          "not a reference here. Pass: only breathing, a blink and the scarf move, and the last frame matches the first.",
          f"对照用：`videos/blocking-rest-colour.mp4` 是骨架版的休息（{r['seconds']:.2f} 秒），这里不当参考。过：只有呼吸、眨眼、围巾在动，"
          "最后一帧和第一帧一致。")
    block("Background test (once)", "背景测试（只做一次）",
          "the same mode as the better of V1 and V2", "用 V1、V2 里效果更好的那个模式",
          ["the same references as that generation"],
          V1_PROMPT.replace("Plain pure white background", "Plain " + GREEN),
          "the same as that generation.", "和那次一样。", "`out/BG-green-a.mp4`",
          "If you repeat V2 instead of V1, take V2's prompt and replace 'Plain pure white background' with 'Plain " + GREEN +
          "'. Nothing to judge by eye: the ingest tool says which background keys cleaner.",
          "如果重做的是 V2，就用 V2 的提示词，把 'Plain pure white background' 换成 'Plain " + GREEN + "'。不用肉眼判断：导入工具会比较哪种背景抠得更干净。")
    en.append("""
## When you are done

Leave `out/` as it is (the outputs unedited) and hand the folder and this filled-in sheet back. Nothing is uploaded anywhere else.
""")
    zh.append("""
## 做完以后

`out/` 里的东西保持原样（不要修改），把文件夹和填好的这张表交回来。不要上传到别的地方。
""")
    return "".join(en), "".join(zh)


KEYS_ZH = {
    "stand": "站定，两脚着地，双手自然下垂，看前方",
    "look-down": "低头看地面，吸一口气；近侧的脚往前挪了一点，身体还直立",
    "hips-back": "臀部开始往后往下，膝盖弯曲，上身前倾，手臂往前保持平衡",
    "crouch": "蹲到最低、还没坐地：膝盖完全弯曲，臀部低到脚跟后面，近侧的手往后伸去够地面",
    "land": "臀部落地，近侧的手撑在臀部旁的地上，膝盖竖在前面",
    "seat": "坐稳：膝盖收起，两手搭在膝盖上，背微微弓",
    "press": "准备起身：两脚收到臀部前，近侧的手在臀部旁撑地，身体前倾",
    "hips-up": "臀部离地，重心移到脚上，近侧的手离开地面",
    "nearly-up": "快站直了：膝盖伸直，上身回到脚的上方，近侧的手臂往前摆",
    "standing": "重新站稳，直立不动，准备迈步",
}


# == the contact sheet ======================================================================================================

def contact(out: Path, keys: list[dict], seqs: dict, cache: Path) -> None:
    cell = 230
    f = font(16)
    title = font(22)
    rows = []

    def row(label, images, captions):
        h = cell + 26
        page = Image.new("RGB", (220 + len(images) * (cell + 8), h), (245, 242, 236))
        d = ImageDraw.Draw(page)
        d.text((10, h // 2 - 12), label, font=title, fill=(40, 34, 30))
        for i, (im, cap) in enumerate(zip(images, captions)):
            x = 220 + i * (cell + 8)
            page.paste(im.resize((cell, cell), Image.LANCZOS), (x, 0))
            d.text((x + 4, cell + 4), cap, font=f, fill=(40, 34, 30))
        rows.append(page)

    def crop(im):
        # the figure's region, the same box for every cell: x round the hips, y from above the head to under the ground
        half = 560
        return im.crop((HIPS_X - half, GROUND_Y - 2 * half + 160, HIPS_X + half, GROUND_Y + 160))

    row("keys, colour", [crop(Image.open(out / "colour" / k["file"])) for k in keys], [f"{k['index']:02d} {k['name']} {k['t']:.2f}s" for k in keys])
    row("keys, mannequin", [crop(Image.open(out / "mannequin" / k["file"])) for k in keys], [f"{k['index']:02d} {k['name']}" for k in keys])
    for name in ("down", "up", "rest", "all"):
        frames = seqs[name]
        picks = [frames[round(i * (len(frames) - 1) / 5)] for i in range(6)]
        row(f"video {name}", [crop(Image.open(cache / "colour" / f"{e:04d}.png")) for _, e in picks], [f"{t:.2f} s" for t, _ in picks])
        row(f"{name}, mannequin", [crop(Image.open(cache / "mannequin" / f"{e:04d}.png")) for _, e in picks], [f"{t:.2f} s" for t, _ in picks])
    sheet = Image.open(out / "character-sheet.png").resize((sum(r.height for r in rows[:3]) + 16,) * 2, Image.LANCZOS)
    width = max(r.width for r in rows) + sheet.width + 24
    height = max(sheet.height + 40, sum(r.height + 6 for r in rows)) + 50
    page = Image.new("RGB", (width, height), (245, 242, 236))
    d = ImageDraw.Draw(page)
    d.text((10, 10), "Generation kit: the child sits down, rests and rises. Left: the character sheet (her painting). "
                     "Right: the keys and six frames of each blocking video, same framing.", font=title, fill=(40, 34, 30))
    page.paste(sheet, (10, 50))
    d.text((14, 50 + sheet.height + 6), "character-sheet.png", font=f, fill=(40, 34, 30))
    y = 50
    for r in rows:
        page.paste(r, (sheet.width + 24, y))
        y += r.height + 6
    page.save(out / "contact.jpg", quality=88)


# == the build ==============================================================================================================

def git_commit() -> str:
    try:
        sha = subprocess.run(["git", "-C", str(ROOT), "rev-parse", "HEAD"], capture_output=True, text=True, check=True).stdout.strip()
        dirty = subprocess.run(["git", "-C", str(ROOT), "status", "--porcelain", "--", "tools/figure-frames", "tools/watercolor-art",
                                "Sources/SceneRendering/Resources", "examples/character-parts-lab/art"],
                               capture_output=True, text=True, check=True).stdout.strip()
        return sha + ("+local-changes" if dirty else "")
    except (OSError, subprocess.CalledProcessError):
        return "unknown"


def build(out: Path, export: Path | None, jobs: int, probe_dir: Path) -> dict:
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)
    source = out / "source" / "export-home.json"
    if export:
        source.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(export, source)
    else:
        run_export(source, probe_dir)
    doc = json.loads(source.read_text())
    figure_parts.use_body(doc.get("body"))
    if doc.get("slopeDegrees") != 0 or doc.get("fps") != EXPORT_FPS:
        raise SystemExit("make_kit: the export is not the flat slope at 30 fps")
    frames = doc["frames"]
    n = len(frames)
    sheet_info = character_sheet(out)
    m = moments(doc)
    spans = windows(m, n)
    seqs = {name: sample(span, VIDEO_FPS, n) for name, span in spans.items()}
    twelve = {name: sample(spans[name], SEQUENCE_FPS, n) for name in ("down", "up", "rest")}
    cache = out.parent / f".{out.name}-frames"
    if cache.exists():
        shutil.rmtree(cache)
    needed = [e for s in seqs.values() for _, e in s] + list(m["keys"].values())
    render_all(source, needed, cache, jobs)

    def clip_of(i):
        f = frames[i]
        return dict(posture=f["posture"], clips=f["clips"], plays=f.get("plays"), loco=f.get("loco"))

    keys = []
    for index, (name, line) in enumerate(KEYS, start=1):
        e = m["keys"][name]
        file = f"key-{index:02d}-{name}.png"
        for variant in ("colour", "mannequin"):
            (out / variant).mkdir(exist_ok=True)
            shutil.copyfile(cache / variant / f"{e:04d}.png", out / variant / file)
        keys.append(dict(index=index, name=name, file=file, t=round(e / EXPORT_FPS, 4), exportFrame=e, line=line,
                         zh=KEYS_ZH[name], **clip_of(e)))
    (out / "keys.json").write_text(json.dumps({"keys": keys, "note": "t: seconds into source/export-home.json; exportFrame: "
                                               "its index (30 fps). Found by the rules in make_kit.py's moments()."}, indent=1,
                                              ensure_ascii=False) + "\n")

    print("make_kit: encoding the blocking videos")
    for name in ("down", "up", "rest"):
        for variant in ("colour", "mannequin"):
            encode([cache / variant / f"{e:04d}.png" for _, e in seqs[name]], out / "videos" / f"blocking-{name}-{variant}.mp4", VIDEO_FPS)
    with tempfile.TemporaryDirectory(dir=out.parent) as tmp:
        pages = []
        for k, (t, e) in enumerate(seqs["all"]):
            p = Path(tmp) / f"{k:05d}.png"
            side_by_side(cache, e, t, frames[e]["clips"], p)
            pages.append(p)
        encode(pages, out / "videos" / "blocking-all.mp4", VIDEO_FPS)

    timing = {"fps": SEQUENCE_FPS, "exportFps": EXPORT_FPS, "sampling": "nearest export frame to each 12 fps time",
              "sequences": {}}
    for name, items in twelve.items():
        rows = []
        for k, (t, e) in enumerate(items, start=1):
            for variant, folder in (("colour", name), ("mannequin", f"{name}-mannequin")):
                dst = out / "frames-12" / folder / f"{k:04d}.png"
                dst.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(cache / variant / f"{e:04d}.png", dst)
            rows.append(dict(frame=k, file=f"frames-12/{name}/{k:04d}.png", mannequin=f"frames-12/{name}-mannequin/{k:04d}.png",
                             t=t, exportFrame=e, tExport=round(e / EXPORT_FPS, 4), **clip_of(e)))
        timing["sequences"][name] = rows
    (out / "frames-12" / "timing.json").write_text(json.dumps(timing, indent=1) + "\n")

    videos = {}
    for name in ("down", "up", "rest", "all"):
        s = seqs[name]
        videos[name] = dict(start=round(spans[name][0], 4), end=round(spans[name][1], 4), frames=len(s),
                            seconds=round(len(s) / VIDEO_FPS, 4),
                            files=[f"videos/blocking-{name}-{v}.mp4" for v in ("colour", "mannequin")] if name != "all"
                            else ["videos/blocking-all.mp4"])
    f = EXPORT_FPS
    kit = {
        "kit": "the child sits down on the ground, rests and rises (D-UI-21 prototype)",
        "version": KIT_VERSION,
        "tool": "tools/figure-frames/kit/make_kit.py",
        "gitCommit": git_commit(),
        "export": {"file": "source/export-home.json", "command": f"tools/figure-rig/app-probe/run.sh export-home OUT.json {SCRIPT} "
                   f"--slope {SLOPE} --fps {EXPORT_FPS}", "script": SCRIPT, "slope": SLOPE, "slopeDegrees": 0, "fps": EXPORT_FPS,
                   "body": doc.get("body"), "frames": n, "picks": doc.get("picks")},
        "framing": {
            "canvas": [CANVAS, CANVAS], "background": "#FFFFFF",
            "scalePxPerFigureUnit": SCALE, "figureUnit": "one pixel of the illustrator's PSD (FigureRig's figure space)",
            "groundY": GROUND_Y, "groundLine": {"colour": "#%02X%02X%02X" % GROUND_LINE["colour"], "widthPx": GROUND_LINE["width"],
                                                "rows": [GROUND_Y - GROUND_LINE["width"] // 2, GROUND_Y - GROUND_LINE["width"] // 2 + GROUND_LINE["width"] - 1]},
            "hipsX": HIPS_X,
            "mapping": "pixel = (hipsX + scale * x, groundY + scale * y) for a figure-space point (x forward, y down, origin "
                       "the ground point under the standing hip)",
            "travel": "none: the export's poses are in figure space, which travels with the hip (FigureRig, Coordinates); Home "
                      "keeps the figure in place and scrolls the world. The kit pins figure space's origin at hipsX, so the "
                      "figure never travels; during the walk the feet slide back under the hip as on a treadmill.",
            "light": "none (the day's light; the scene's tints are off)",
            "seamReachPx": REACH,
            "colourVariant": "figure_parts.draw_pose: the app's own part images (Sources/SceneRendering/Resources, 0.375 of "
                             "the PSD's resolution, so softer than her originals at this size), strip by strip as Home",
            "mannequinVariant": {"body": TONES["body"], "farLimbs": TONES["far"], "nearLimbs": TONES["near"], "scarf": TONES["scarf"],
                                 "eye": TONES["eye"], "alphaGain": ALPHA_GAIN, "eyeRadiusFigureUnits": EYE_RADIUS},
            "standingFigureHeightPx": None,
        },
        "moments": {
            "strideStopped": round(m["keys"]["stand"] / f, 4), "sitGroundDownStarts": round(m["down"] / f, 4),
            "hipsStartDown": round(m["descent"] / f, 4), "hipsLand": round(m["land"] / f, 4),
            "seatSettled": round(m["seat"] / f, 4), "sitGroundIdleStarts": round(m["idle"] / f, 4),
            "seatDeepBreathStarts": round(m["breath"] / f, 4), "sitGroundUpStarts": round(m["up"] / f, 4),
            "standingBalanced": round(m["keys"]["standing"] / f, 4), "firstStep": round(m["step"] / f, 4),
            "standHipY": round(m["standHipY"], 2), "seatHipY": round(m["seatHipY"], 2),
        },
        "keys": [{k2: k[k2] for k2 in ("index", "name", "file", "t", "line")} for k in keys],
        "videos": {**videos, "fps": VIDEO_FPS, "codec": "H.264 (libx264, crf 16, preset medium, one thread), yuv420p, bit-exact",
                   "sampling": "nearest export frame to each 24 fps time"},
        "sequences12": {"fps": SEQUENCE_FPS, "timing": "frames-12/timing.json", "folders": {n2: [f"frames-12/{n2}", f"frames-12/{n2}-mannequin"] for n2 in twelve}},
        "characterSheet": sheet_info,
    }
    stand = Image.open(out / "mannequin" / keys[0]["file"]).convert("L")
    ys = np.nonzero((np.asarray(stand) < 250).any(axis=1))[0]
    ys = ys[ys < GROUND_Y - GROUND_LINE["width"]]
    kit["framing"]["standingFigureHeightPx"] = int(GROUND_Y - ys.min())
    en, zh = run_sheet(keys, kit)
    (out / "run-sheet.md").write_text(en)
    (out / "run-sheet.zh.md").write_text(zh)
    contact(out, keys, seqs, cache)
    shutil.rmtree(cache)
    hashes = {}
    for p in sorted(out.rglob("*")):
        if p.is_file() and p.name != "kit.json":
            hashes[str(p.relative_to(out))] = sha256(p)
    kit["files"] = hashes
    (out / "kit.json").write_text(json.dumps(kit, indent=1, ensure_ascii=False) + "\n")
    print(f"make_kit: {out} ({len(hashes)} files)")
    for k in keys:
        print(f"  key {k['index']:02d} {k['name']:10s} t = {k['t']:6.3f} s  {', '.join(k['clips']) or k['posture']}")
    for name, v in videos.items():
        print(f"  video {name:5s} {v['start']:6.3f} - {v['end']:6.3f} s, {v['frames']} frames")
    return kit


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--export", type=Path, help="an export-home JSON to build from instead of running the probe")
    parser.add_argument("--jobs", type=int, default=2, help="processes drawing frames (the result does not depend on it)")
    parser.add_argument("--probe-dir", type=Path, help="FIGURE_PROBE_DIR for the probe's build (default <out>/../probe)")
    parser.add_argument("--check", action="store_true", help="rebuild into a temporary directory and compare with <out>/kit.json")
    args = parser.parse_args()
    out = args.out.resolve()
    probe_dir = (args.probe_dir or out.parent / "probe").resolve()
    if not args.check:
        build(out, args.export, args.jobs, probe_dir)
        return 0
    recorded = json.loads((out / "kit.json").read_text())["files"]
    with tempfile.TemporaryDirectory(dir=out.parent, prefix="kit-check-") as tmp:
        fresh = build(Path(tmp) / out.name, args.export, args.jobs, probe_dir)["files"]
    differ = sorted(k for k in set(recorded) | set(fresh) if recorded.get(k) != fresh.get(k))
    if differ:
        print(f"make_kit --check: {len(differ)} of {len(recorded)} files differ from {out / 'kit.json'}:")
        for k in differ[:40]:
            print(f"  {k}: {recorded.get(k, 'missing')[:12]} -> {fresh.get(k, 'missing')[:12]}")
        return 1
    print(f"make_kit --check: all {len(recorded)} files identical to {out / 'kit.json'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
