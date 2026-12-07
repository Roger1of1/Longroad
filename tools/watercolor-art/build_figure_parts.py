#!/usr/bin/env python3
"""The figure's part images for the app (D-UI-13; the parts lab on `claude/character-parts-lab`, 28 October 2026).

Usage (a Python with numpy and Pillow, as for build_scene_art.py; run with -I):
    python3 -I tools/watercolor-art/build_figure_parts.py                       # parts read from examples/character-parts-lab/art
    python3 -I tools/watercolor-art/build_figure_parts.py --parts DIR           # or from another folder: 20 PNGs and parts.json
    python3 -I tools/watercolor-art/build_figure_parts.py --ref REV             # or from a git revision's lab folder
    python3 -I tools/watercolor-art/build_figure_parts.py --check               # regenerate in memory and compare, write nothing

Input: the illustrator's PSD cut into 20 parts at the joints by the parts lab (`examples/character-parts-lab/art/`, on this
branch since the walk lab was merged on 28 October 2026: `<part>.png` cropped to the part's ink, and `parts.json` with each part's
box in PSD pixels on the 2571 x 1668 canvas and its layer index). Since 9 November 2026 those are her parts with the lines where
they join softened (examples/character-parts-lab/tools/joint_lines.py, from her untouched parts in `art/original/`). `--parts`
reads another folder; `--ref` reads the folder from a git revision (the lab's own branch, `claude/character-parts-lab`, holds the
first PSD's parts as she painted them).

What it writes:
- `Sources/SceneRendering/Resources/figure-part-<part>.png`, one per part (`<part>` is `FigurePart`'s raw value, the lab's file
  name): the part resampled onto the PSD canvas's pixel grid scaled by IMAGE_SCALE (Lanczos on premultiplied alpha, the
  ringing past full alpha not left to brighten the edge: `resample`), with one
  transparent pixel all round, so every image maps to PSD pixels by the same exact scale and its edges fade out when drawn.
- `Sources/SceneRendering/Resources/figure-part-<part>@<attachment>.png`, one per attachment with art of its own (31 October
  2026, the figure-animation handoff's backlog item 4): what a clip's part swap or a blink draws instead of the part
  (`PartPose.attachment`, clips/FORMAT.md "Part swaps"), resampled the same way. The illustrator's own attachments in
  `art/attachments/<part>@<name>.png` (in the part's box, or in a box of their own under `attachments` in parts.json) win; until
  she paints them, stand-ins cut from her first PSD: the half-closed and closed eyes the lab draws over the first PSD's parts
  (`features@eyesHalf`, `features@eyesClosed`, `eye_hi@eyesHalf`: makeEyeStandIns in lab/figure-gl.js, cut here with
  make_standins.py's own `lid_eye`), and the rig v2 hand stand-ins (`art/standins/hand_near.<name>.png` as `hand_near@<name>`)
  unless they are the part's own pixels: since round 6 (31 October 2026) tools/art_fill.py derives hand_near open, fist, scratch
  and hold and hand_far fist and scratch from her hands (interim; art/standins/parts.json lists how), and the other shapes stay
  copies, which are skipped: an attachment without an image draws the part's own. The rig v2 joint fills (`fills`) are not
  bundled: the app draws her 20 parts.
- `Sources/SceneRendering/FigurePartArt.swift`: the table the renderer reads (the scale, each part's PSD box and its image's
  pixels on the scaled grid, the PSD's layer order, the drawn figure's height, a point of the ground its soles stand on, and
  the attachments' boxes).
- `tools/watercolor-art/figure-parts.json`: the same table for the Python tools (render_figure_still.py, the mock-ups).
- Every other body in the lab's registry (`characters/index.json`; docs/handoffs/characters.md, "Adding a figure to the app"):
  its step 2 images (its own layers over the stand-ins the importer made for it, as tools/figure-rig/gen_art.py lists them in
  its `figure-body-<id>.json`) resampled the same way, as `figure-part-<id>-<key>.png` (`<key>` the lab's `slot` or
  `slot.attachment` with `@` for the dot: `figure-part-middle-eye@open.png`): in `Sources/SceneRendering/Resources` for a body
  that ships, in `App/Debug/FigureBodies` for a TEST-ONLY one (bundled only by the app's Debug configuration). The renderer
  finds each image's place from its box by the same grid (`FigureBodyImages`). The reference's 20 parts and attachments are
  the names without a `-` after `figure-part-`.

The scale: the figure is drawn largest on Home on a 440-pt-wide iPhone (Pro Max): the 386 : 428 frame is 424 pt wide there, the
scene inside its insets about 389 pt, so the layout's figure box is 0.26 x 389 = 101 pt and the figure (1.2 x the box,
`WatercolorArt.figureHeightShare`) about 121 pt tall: 364 px at @3x for the PSD's 1168, 0.31 image px per PSD px. The skeleton
stretches the far leg up to about 13 % along its bone (the parts lab), so a part may need 0.35. IMAGE_SCALE 0.375 (3/8) covers
both with a little to spare; widgets (about 61 pt) and the onboarding example (about 60 pt) need less.

Feet: the lowest row of ink (alpha over 40) of each shoe, at the mean x of that row's ink; the ground the drawn figure stands
on passes midway between them, where the five-piece figure stood (its `feet`). The drawn pose's origin is the point of that
ground under the hip, as the walk's is (FigureRig's `FigureOrigin`, 30 October 2026).

Interim (14 November 2026): the reference figure's `torso` is built from her part with the near arm's shadow lifted out of the coat
(tools/watercolor-art/fill_coat_shadow.py: the wash is her own flat coat colour, her outline and edge are kept, the alpha is
untouched), because the shadow stays behind when the arm moves (the walk's back swing, the run, the seated postures). The lab's
`art/torso.png` and `art/original/torso.png` stay hers; the table's `interim` entry says so. Skipped with `--ref` (a revision's own
parts) and for the other bodies. Remove it when she paints the coat evenly under the arm (docs/ui-artist/parts-v2-spec.md).

Everything is deterministic: the same parts, numpy and Pillow give the same pixels. `--check` compares decoded pixels (so a
different zlib does not matter) and the two text files byte for byte.
"""
from __future__ import annotations

import argparse
import io
import json
import math
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fill_coat_shadow  # noqa: E402  (interim: the near arm's baked shadow lifted out of the child's coat)

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
RESOURCES = ROOT / "Sources" / "SceneRendering" / "Resources"
SWIFT_TABLE = ROOT / "Sources" / "SceneRendering" / "FigurePartArt.swift"
JSON_TABLE = HERE / "figure-parts.json"
LAB_REF = "origin/claude/character-parts-lab"
LAB_ART = "examples/character-parts-lab/art"
# The rig v2 stand-ins' maker (its `lid_eye` cuts the eye attachments here as it cuts the slots' eyes there).
MAKE_STANDINS = ROOT / "examples" / "character-parts-lab" / "tools" / "make_standins.py"
# The eye stand-ins as makeEyeStandIns makes them (lab/figure-gl.js; make_standins.py's face_parts and its EYE_HALF): the upper
# lid dropped by `drop` PSD px and the eye cleared down to `keep_from` (rows of the features layer: 55, where the lowered lid
# ends, so her pupil goes on right under it; 58 until 14 November 2026, which showed a band of the eye white across the pupil),
# and the eye white cleared above the half lid. The app draws eye_hi under features, as her PSD layers them.
EYE_HALF = {"drop": 13, "keep_from": 55}
EYE_CLOSED_DROP = 27
EYE_WHITE_HALF_BELOW_LID = 6
# The hand slots whose rig v2 stand-ins keep their names as the first PSD's attachments (ArtSet's aliases drop `relaxed`).
HAND_SLOTS = ("hand_near", "hand_far")

IMAGE_SCALE = 0.375
# One transparent image pixel all round.
MARGIN = 1
# Ink: the threshold the five-piece figure's build used for its frame and feet.
INK_ALPHA = 40

# Other bodies (see the header): the lab's registry, and where a TEST-ONLY body's images go.
CHARACTERS = ROOT / "examples" / "character-parts-lab" / "characters"
DEBUG_BODIES = ROOT / "App" / "Debug" / "FigureBodies"


def is_reference_image(path: Path) -> bool:
    """A reference image (`figure-part-<part>` or `figure-part-<part>@<attachment>`), not another body's (`figure-part-<id>-<key>`)."""
    return "-" not in path.stem[len("figure-part-"):]

# `FigurePart` (Sources/FigureRig/FigurePose.swift): raw value -> case name.
CASES = {
    "thigh_far": "thighFar", "shin_far": "shinFar", "shoe_far": "shoeFar", "uarm_far": "upperArmFar",
    "farm_far": "forearmFar", "hand_far": "handFar", "torso": "torso", "neck": "neck", "scarf_tail": "scarfTail",
    "face": "face", "features": "features", "eye_hi": "eyeHighlight", "hair": "hair", "scarf_collar": "scarfCollar",
    "thigh_near": "thighNear", "shin_near": "shinNear", "shoe_near": "shoeNear", "uarm_near": "upperArmNear",
    "farm_near": "forearmNear", "hand_near": "handNear",
}


# --- input --------------------------------------------------------------------------------------------------------------------

def read_from_folder(folder: Path):
    table = json.loads((folder / "parts.json").read_text())
    images = {name: Image.open(folder / f"{name}.png").convert("RGBA") for name in table["parts"]}
    return table, images


def read_attachments_from_folder(folder: Path):
    """The illustrator's attachments (`attachments/<part>@<name>.png`) and the rig v2 hand stand-ins (`standins/`, with their
    parts.json) in a lab art folder: ({key: image}, {key: bbox from parts.json}, {stand-in key: image}, the stand-ins' table)."""
    table = json.loads((folder / "parts.json").read_text())
    real = {}
    if (folder / "attachments").is_dir():
        for path in sorted((folder / "attachments").glob("*@*.png")):
            real[path.stem] = Image.open(path).convert("RGBA")
    boxes = {key: entry["bbox"] for key, entry in table.get("attachments", {}).items()}
    standins, standin_table = {}, None
    if (folder / "standins" / "parts.json").exists():
        standin_table = json.loads((folder / "standins" / "parts.json").read_text())
        for key in standin_table["images"]:
            if key.split(".")[0] in HAND_SLOTS:
                standins[key] = Image.open(folder / "standins" / f"{key}.png").convert("RGBA")
    return real, boxes, standins, standin_table


def read_from_git(ref: str):
    def show(name: str) -> bytes:
        return subprocess.run(["git", "-C", str(ROOT), "show", f"{ref}:{LAB_ART}/{name}"], check=True,
                              capture_output=True).stdout

    table = json.loads(show("parts.json"))
    images = {name: Image.open(io.BytesIO(show(f"{name}.png"))).convert("RGBA") for name in table["parts"]}
    return table, images


# --- the images ---------------------------------------------------------------------------------------------------------------

def scaled_grid(box):
    """The part's pixels on the canvas grid scaled by IMAGE_SCALE: [x0, y0, x1, y1], covering the box, plus the margin."""
    x0, y0, x1, y1 = box
    return [math.floor(x0 * IMAGE_SCALE) - MARGIN, math.floor(y0 * IMAGE_SCALE) - MARGIN,
            math.ceil(x1 * IMAGE_SCALE) + MARGIN, math.ceil(y1 * IMAGE_SCALE) + MARGIN]


def resample(part: Image.Image, box, grid) -> Image.Image:
    """The part (at PSD pixels, top-left at the box's corner) resampled onto its cells of the scaled grid."""
    pad = 8  # transparent PSD pixels round the part: the grid reaches at most 2 / IMAGE_SCALE beyond the box
    padded = Image.new("RGBA", (part.width + 2 * pad, part.height + 2 * pad), (0, 0, 0, 0))
    padded.paste(part, (pad, pad))
    gx0, gy0, gx1, gy1 = grid
    source = (gx0 / IMAGE_SCALE - box[0] + pad, gy0 / IMAGE_SCALE - box[1] + pad,
              gx1 / IMAGE_SCALE - box[0] + pad, gy1 / IMAGE_SCALE - box[1] + pad)
    assert source[0] >= 0 and source[1] >= 0 and source[2] <= padded.width and source[3] <= padded.height
    # Pillow resamples RGBA on premultiplied alpha, so transparent pixels do not bleed their colour into the edges.
    size = (gx1 - gx0, gy1 - gy0)
    out = np.array(padded.resize(size, Image.LANCZOS, box=source))
    # Just inside an edge, the filter's ringing takes the alpha past full; Pillow clips the alpha and each colour channel on its
    # own, so the colour there comes back up to about 4 % brighter than the paint: a light one-pixel ring inside every edge,
    # hidden by her outline but a light line where the joint lines are softened (examples/character-parts-lab/tools/
    # joint_lines.py, 9 November 2026). Those pixels take the colour the filter gives before clipping (the premultiplied
    # colour over the same unclipped alpha); every other pixel is Pillow's.
    premultiplied_float = np.asarray(padded, np.float64) / 255.0
    premultiplied_float[..., :3] *= premultiplied_float[..., 3:4]
    channels = [np.asarray(Image.fromarray(premultiplied_float[..., c].astype(np.float32), "F").resize(size, Image.LANCZOS, box=source),
                           np.float64) for c in range(4)]
    alpha = channels[3]
    over = alpha > 1.0 + 0.5 / 255
    for c in range(3):
        out[..., c][over] = np.round(np.clip(channels[c][over] / alpha[over], 0.0, 1.0) * 255).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def lowest_ink(part: Image.Image, box):
    """The bottom of a shoe's ink: [mean x, y just below it], in PSD pixels."""
    alpha = np.asarray(part.split()[3])
    for y in range(alpha.shape[0] - 1, -1, -1):
        xs = np.where(alpha[y] > INK_ALPHA)[0]
        if len(xs):
            return [box[0] + float(xs.mean()), float(box[1] + y + 1)]
    raise SystemExit("a shoe without ink")


def premultiplied(image: Image.Image):
    a = np.asarray(image, np.float64) / 255.0
    a[..., :3] *= a[..., 3:4]
    return a


def straight(a) -> Image.Image:
    """Premultiplied float RGBA -> a straight RGBA image of the same size."""
    alpha = a[..., 3:4]
    rgb = np.where(alpha > 0, a[..., :3] / np.maximum(alpha, 1e-12), 0)
    return Image.fromarray(np.round(np.clip(np.concatenate([rgb, alpha], axis=2), 0, 1) * 255).astype(np.uint8), "RGBA")


def load_make_standins():
    import importlib.util
    spec = importlib.util.spec_from_file_location("make_standins", MAKE_STANDINS)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def eye_standins(table, sources):
    """The first PSD's eye attachments as the lab draws them over her parts (makeEyeStandIns in lab/figure-gl.js), each in its
    part's box: `features@eyesHalf` and `features@eyesClosed` (her upper-lid stroke moved down over the eye, by
    make_standins.py's `lid_eye`), and `eye_hi@eyesHalf` (the eye white's rows above the half-closed lid cleared)."""
    ms = load_make_standins()
    fbox, ebox = table["parts"]["features"]["bbox"], table["parts"]["eye_hi"]["bbox"]
    feat = premultiplied(sources["features"])
    half = ms.lid_eye(feat, EYE_HALF["drop"], EYE_HALF["keep_from"])
    closed = ms.lid_eye(feat, EYE_CLOSED_DROP, ms.LID["bottom"])
    white = premultiplied(sources["eye_hi"])
    white[: max(0, fbox[1] + ms.LID["top"] + EYE_HALF["drop"] + EYE_WHITE_HALF_BELOW_LID - ebox[1])] = 0
    return {
        "features@eyesHalf": (straight(half), fbox, "the upper-lid stroke moved down halfway (makeEyeStandIns)"),
        "features@eyesClosed": (straight(closed), fbox, "the upper-lid stroke at the bottom of the eye (makeEyeStandIns)"),
        "eye_hi@eyesHalf": (straight(white), ebox, "the eye white below the half-closed lid (makeEyeStandIns)"),
    }


def attachment_art(table, sources, real, boxes, standins, standin_table):
    """{key: (image at PSD px, its box, stand-in note or None)}: the illustrator's attachments, else the stand-ins (the eyes,
    and the hand stand-ins that are not the part's own pixels)."""
    out = {}
    if "features" in sources and "eye_hi" in sources:
        out.update(eye_standins(table, sources))
    for key, image in standins.items():
        slot, name = key.split(".", 1)
        if name == "relaxed" or slot not in table["parts"]:
            continue
        box = standin_table["images"][key]["bbox"]
        own = table["parts"][slot]["bbox"]
        if box == own and np.array_equal(np.asarray(image), np.asarray(sources[slot])):
            continue  # a copy of the part: the renderer draws the part's own image for it
        out[f"{slot}@{name}"] = (image, box, standin_table["images"][key].get("from", "a stand-in"))
    for key, image in real.items():
        part = key.split("@", 1)[0]
        if part not in table["parts"]:
            raise SystemExit(f"attachments/{key}.png: no part {part}")
        box = boxes.get(key) or table["parts"][part]["bbox"]
        out[key] = (image, box, None)
    return out


def build(table, sources, attachments=None, interim=()):
    names = sorted(table["parts"], key=lambda n: table["parts"][n]["layerIndex"])
    if set(names) != set(CASES):
        raise SystemExit(f"expected the 20 parts of FigurePart, found {sorted(names)}")
    images, parts = {}, {}
    for name in names:
        box = table["parts"][name]["bbox"]
        part = sources[name]
        if name in interim:
            part = fill_coat_shadow.repair(part)
        if part.size != (box[2] - box[0], box[3] - box[1]):
            raise SystemExit(f"{name}: image {part.size} does not match its box {box}")
        grid = scaled_grid(box)
        images[name] = resample(part, box, grid)
        parts[name] = {"box": box, "image": grid}
    top = min(p["box"][1] for p in parts.values())
    bottom = max(p["box"][3] for p in parts.values())
    feet = {side: lowest_ink(sources[f"shoe_{side}"], table["parts"][f"shoe_{side}"]["bbox"]) for side in ("far", "near")}
    ground = [round((feet["far"][0] + feet["near"][0]) / 2, 2), round((feet["far"][1] + feet["near"][1]) / 2, 2)]
    extras = {}
    for key in sorted(attachments or {}):
        image, box, note = attachments[key]
        if image.size != (box[2] - box[0], box[3] - box[1]):
            raise SystemExit(f"{key}: image {image.size} does not match its box {box}")
        grid = scaled_grid(box)
        images[key] = resample(image, box, grid)
        extras[key] = {"part": key.split("@", 1)[0], "box": box, "image": grid, "standIn": note is not None}
        if note:
            extras[key]["from"] = note
    record = {
        "source": LAB_ART,
        "canvas": table["canvas"],
        "imageScale": IMAGE_SCALE,
        "figureHeight": bottom - top,
        "feet": {side: [round(v, 2) for v in xy] for side, xy in feet.items()},
        "ground": ground,
        "layerOrder": names,
        "parts": parts,
        "attachments": extras,
    }
    if interim:
        record["interim"] = {name: fill_coat_shadow.INTERIM[name] for name in sorted(interim)}
    return images, record


# --- other bodies -----------------------------------------------------------------------------------------------------------

def body_images():
    """{path: image} for every registered body other than the reference (see the header)."""
    registry = json.loads((CHARACTERS / "index.json").read_text()) if (CHARACTERS / "index.json").exists() else {"characters": []}
    out = {}
    for entry in registry["characters"]:
        cid = entry["id"]
        if cid == registry.get("default", "young"):
            continue
        if not cid.replace("_", "").isalnum() or cid != cid.lower():
            raise SystemExit(f"{cid}: a body's id is lowercase letters, digits and underscores (its images are named by it)")
        folder = CHARACTERS.parent / entry["dir"]
        info = json.loads((folder / "character.json").read_text())
        art = (folder / (info.get("art") or ".")).resolve()
        meta = json.loads((art / "parts.json").read_text())
        if meta.get("version") != 2:
            raise SystemExit(f"{cid}: the app draws another body in its step 2 slots; its parts.json is version {meta.get('version')}")
        sources = {}
        for key, m in (meta.get("images") or {}).items():
            if (art / f"{key}.png").exists():
                sources[key] = (art / f"{key}.png", m["bbox"])
        standins = art / "standins" / "parts.json"
        if standins.exists():
            table = json.loads(standins.read_text())
            for key, m in list(table["images"].items()) + list((table.get("fills") or {}).items()):
                if key not in sources:
                    sources[key] = (art / "standins" / f"{key}.png", m["bbox"])
        folder_out = DEBUG_BODIES if entry.get("testOnly") else RESOURCES
        # a delivery's whole-sweater or features layer is split into slots by the stand-ins; the app draws the slots, not the
        # layer (tools/figure-rig/gen_art.py WHOLE_LAYERS)
        for key in sorted(k for k in sources if k not in ("torso", "features", "eye_hi")):
            path, box = sources[key]
            image = Image.open(path).convert("RGBA")
            if image.size != (box[2] - box[0], box[3] - box[1]):
                raise SystemExit(f"{cid} {key}: image {image.size} does not match its box {box}")
            name = f"figure-part-{cid}-{key.replace('.', '@')}.png"
            out[folder_out / name] = resample(image, box, scaled_grid(box))
    return out


def existing_body_images():
    found = [p for p in RESOURCES.glob("figure-part-*.png") if not is_reference_image(p)]
    if DEBUG_BODIES.is_dir():
        found += sorted(DEBUG_BODIES.glob("figure-part-*.png"))
    return sorted(found)


def check_bodies(images) -> list:
    problems = []
    for path, image in images.items():
        if not path.exists():
            problems.append(f"missing {path.relative_to(ROOT)}")
            continue
        found = Image.open(path)
        if found.mode != "RGBA" or found.size != image.size:
            problems.append(f"{path.name}: {found.mode} {found.size}, expected RGBA {image.size}")
            continue
        delta = np.abs(np.asarray(found, np.int16) - np.asarray(image, np.int16)).max()
        if delta:
            problems.append(f"{path.name}: pixels differ (largest channel difference {delta})")
    problems += [f"stale {p.relative_to(ROOT)}" for p in existing_body_images() if p not in images]
    return problems


# --- the tables ---------------------------------------------------------------------------------------------------------------

def number(value) -> str:
    """A Swift literal that reads back exactly the value written (integers bare, others as Python's shortest repr)."""
    if float(value).is_integer():
        return str(int(value))
    return repr(float(value))


def swift_table(record) -> str:
    rows = []
    for name in record["layerOrder"]:
        x0, y0, x1, y1 = record["parts"][name]["box"]
        gx0, gy0, gx1, gy1 = record["parts"][name]["image"]
        rows.append(f"        case .{CASES[name]}:\n"
                    f"            Entry(box: RigRect(x: {x0}, y: {y0}, width: {x1 - x0}, height: {y1 - y0}), "
                    f"image: PixelRect(x: {gx0}, y: {gy0}, width: {gx1 - gx0}, height: {gy1 - gy0}))")
    order = ",\n".join(f"        .{CASES[name]}" for name in record["layerOrder"])
    ground = record["ground"]
    keys = sorted(record["attachments"])
    key_list = "".join(f"        \"{key}\",\n" for key in keys)
    attachment_rows = []
    for key in keys:
        a = record["attachments"][key]
        x0, y0, x1, y1 = a["box"]
        gx0, gy0, gx1, gy1 = a["image"]
        attachment_rows.append(
            f"        case \"{key}\":\n"
            f"            Attachment(\n"
            f"                part: .{CASES[a['part']]}, isStandIn: {'true' if a['standIn'] else 'false'},\n"
            f"                entry: Entry(box: RigRect(x: {x0}, y: {y0}, width: {x1 - x0}, height: {y1 - y0}), "
            f"image: PixelRect(x: {gx0}, y: {gy0}, width: {gx1 - gx0}, height: {gy1 - gy0}))\n"
            f"            )")
    attachment_rows.append("        default:\n            nil")
    return f"""// Generated by tools/watercolor-art/build_figure_parts.py from the parts lab's art
// ({record["source"]}).
// Do not edit by hand: change the script and run it again; `--check` compares this file with what it would write.

import FigureRig

/// The figure's bundled part images (`Resources/figure-part-<raw value>.png`) and where they lie in the illustrator's PSD
/// (D-UI-13; the parts lab). Art units are the PSD's pixels, as in `FigurePose`.
enum FigurePartArt {{

    /// A rectangle of whole pixels.
    struct PixelRect: Sendable, Equatable {{
        let x: Int
        let y: Int
        let width: Int
        let height: Int
    }}

    /// One part.
    struct Entry: Sendable, Equatable {{
        /// The part's box on the PSD canvas (PSD pixels): its part space's origin and size.
        let box: RigRect
        /// The bundled image's pixels on the PSD canvas's grid scaled by `imageScale`: it covers the box and a transparent
        /// pixel all round.
        let image: PixelRect
    }}

    /// Image pixels per PSD pixel, the same for every part (sharp at @3x for the figure on Home on the largest iPhone, with
    /// room for the skeleton's stretch; the script's header has the arithmetic).
    static let imageScale: Double = {number(record["imageScale"])}

    /// The PSD's canvas (pixels).
    static let canvasWidth: Double = {number(record["canvas"][0])}
    static let canvasHeight: Double = {number(record["canvas"][1])}

    /// The drawn figure's height (PSD pixels): the hair's top to the lowest sole.
    static let figureHeight: Double = {number(record["figureHeight"])}

    /// A point of the ground the drawn soles stand on (PSD pixels): midway between the lowest ink of the two shoes. The drawn
    /// pose's origin is the point of that ground under its hip (`RestPoseProvider`, FigureRig's `FigureOrigin`).
    static let groundX: Double = {number(ground[0])}
    static let groundY: Double = {number(ground[1])}

    /// The PSD's layer order, back to front: drawn in this order the parts are the illustrator's picture.
    static let layerOrder: [FigurePart] = [
{order},
    ]

    static func entry(_ part: FigurePart) -> Entry {{
        switch part {{
{chr(10).join(rows)}
        }}
    }}

    /// An attachment with a bundled image (`Resources/figure-part-<part>@<attachment>.png`): what a clip's part swap or a blink
    /// draws instead of the part (`PartPose.attachment`; clips/FORMAT.md, "Part swaps").
    struct Attachment: Sendable, Equatable {{
        let part: FigurePart
        /// Cut from the first PSD until the illustrator paints it (the script's header says how), not her own art.
        let isStandIn: Bool
        /// Its box on the PSD canvas (the part's, or its own) and its image's pixels on the scaled grid, as a part's.
        let entry: Entry
    }}

    /// The attachments with a bundled image, by key (`PartPose.attachmentKey`, `<part>@<attachment>`). An attachment without
    /// one draws its part's own image.
    static let attachmentKeys: [String] = [
{key_list}    ]

    static func attachment(_ key: String) -> Attachment? {{
        switch key {{
{chr(10).join(attachment_rows)}
        }}
    }}
}}
"""


def json_table(record) -> str:
    return json.dumps(record, indent=1) + "\n"


# --- main ---------------------------------------------------------------------------------------------------------------------

# The versions the repository's images were made with: the CI jobs install exactly these (.github/workflows/figure-linux.yml and
# tools-linux.yml). Another Pillow resamples differently, so --check fails on every resized part with nothing wrong in the
# repository (28 November 2026: Pillow 13.0.0, the widget bake's pin, gave 9 false differences up to 255).
PINNED_VERSIONS = {"numpy": "2.5.3", "Pillow": "12.3.0"}


def version_note() -> str:
    """One line for a failed check: whether this python3's numpy and Pillow are the pinned ones."""
    import PIL
    found = {"numpy": np.__version__, "Pillow": PIL.__version__}
    other = [f"{name} {found[name]} (pinned {pin})" for name, pin in PINNED_VERSIONS.items() if found[name] != pin]
    if not other:
        return f"numpy {found['numpy']} and Pillow {found['Pillow']} are the pinned versions, so the differences are real."
    return ("This python3 has " + ", ".join(other) + ": differences may come from the versions alone. Check again with "
            + " and ".join(f"{name.lower()}=={pin}" for name, pin in PINNED_VERSIONS.items())
            + " before regenerating anything.")


def check(images, record) -> int:
    problems = []
    for name, image in images.items():
        path = RESOURCES / f"figure-part-{name}.png"
        if not path.exists():
            problems.append(f"missing {path.relative_to(ROOT)}")
            continue
        found = Image.open(path)
        if found.mode != "RGBA" or found.size != image.size:
            problems.append(f"{path.name}: {found.mode} {found.size}, expected RGBA {image.size}")
            continue
        delta = np.abs(np.asarray(found, np.int16) - np.asarray(image, np.int16)).max()
        if delta:
            problems.append(f"{path.name}: pixels differ (largest channel difference {delta})")
    stale = sorted(p.name for p in RESOURCES.glob("figure-part-*.png")
                   if is_reference_image(p) and p.stem[len("figure-part-"):] not in images)
    problems += [f"stale {name}" for name in stale]
    bodies = body_images()
    problems += check_bodies(bodies)
    for path, text in ((SWIFT_TABLE, swift_table(record)), (JSON_TABLE, json_table(record))):
        if not path.exists() or path.read_text() != text:
            problems.append(f"{path.relative_to(ROOT)} differs from what the script writes")
    if problems:
        print("build_figure_parts --check: the generated files differ from the repository:")
        for problem in problems:
            print("  " + problem)
        print("Generated files are not edited by hand; run python3 -I tools/watercolor-art/build_figure_parts.py")
        print(version_note())
        return 1
    parts = [name for name in images if "@" not in name]
    extras = [name for name in images if "@" in name]
    total = sum((RESOURCES / f"figure-part-{name}.png").stat().st_size for name in parts)
    extra = sum((RESOURCES / f"figure-part-{name}.png").stat().st_size for name in extras)
    print(f"build_figure_parts --check: {len(parts)} part images ({total:,} bytes) and {len(extras)} attachments "
          f"({extra:,} bytes), FigurePartArt.swift and figure-parts.json match; {len(bodies)} images of other bodies "
          f"({sum(p.stat().st_size for p in bodies):,} bytes) match")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    source = parser.add_mutually_exclusive_group()
    source.add_argument("--parts", type=Path, help="a folder with the lab's 20 part PNGs and parts.json")
    source.add_argument("--ref", help=f"a git revision holding {LAB_ART} (for example {LAB_REF})")
    parser.add_argument("--check", action="store_true", help="compare with the repository, write nothing")
    args = parser.parse_args()

    if args.ref:
        table, sources = read_from_git(args.ref)
        attachments = {}  # a revision's lab folder: the parts only
        interim = ()
    else:
        folder = args.parts or ROOT / LAB_ART
        table, sources = read_from_folder(folder)
        attachments = attachment_art(table, sources, *read_attachments_from_folder(folder))
        interim = tuple(fill_coat_shadow.INTERIM)
    images, record = build(table, sources, attachments, interim)
    if args.check:
        return check(images, record)

    for stale in RESOURCES.glob("figure-part-*.png"):
        if is_reference_image(stale):
            stale.unlink()
    for name, image in images.items():
        image.save(RESOURCES / f"figure-part-{name}.png", optimize=True)
    SWIFT_TABLE.write_text(swift_table(record))
    JSON_TABLE.write_text(json_table(record))
    parts = [name for name in images if "@" not in name]
    extras = [name for name in images if "@" in name]
    total = sum((RESOURCES / f"figure-part-{name}.png").stat().st_size for name in parts)
    extra = sum((RESOURCES / f"figure-part-{name}.png").stat().st_size for name in extras)
    print(f"{len(parts)} part images at {IMAGE_SCALE} image px per PSD px, {total:,} bytes; {len(extras)} attachments "
          f"({', '.join(sorted(extras))}), {extra:,} bytes; figure height {record['figureHeight']} PSD px, "
          f"ground {record['ground']}")
    bodies = body_images()
    for stale in existing_body_images():
        if stale not in bodies:
            stale.unlink()
    for path, image in bodies.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        image.save(path, optimize=True)
    shipped = [p for p in bodies if p.parent == RESOURCES]
    print(f"{len(bodies)} images of other bodies ({sum(p.stat().st_size for p in bodies):,} bytes; "
          f"{len(shipped)} shipped, {len(bodies) - len(shipped)} TEST-ONLY in {DEBUG_BODIES.relative_to(ROOT)})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
