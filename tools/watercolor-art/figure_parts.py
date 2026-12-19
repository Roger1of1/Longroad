"""The figure's part images for Python tools (a module, not a script): the app's own `figure-part-*.png` composed as the
renderer draws the PSD's drawn pose (`RestPoseProvider`), or any pose strip by strip as `WatercolorFigure` draws it
(`draw_pose`), with the table `figure-parts.json` that build_figure_parts.py writes.

Used by render_figure_still.py, render_figure_walk.py and the mock-ups' picture compositors
(docs/specs/ui-mocks/*/src/picture.py), which still bend the five pieces of the figure as it was drawn until 28 October 2026
(`legacy_piece`). Needs Pillow.
"""
from __future__ import annotations

import json
import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
RESOURCES = ROOT / "Sources" / "SceneRendering" / "Resources"
TABLE = json.loads((HERE / "figure-parts.json").read_text())
SCALE = TABLE["imageScale"]
# The hip as drawn (PSD pixels; the lab's landmarks, FigureRig's `FigureOrigin.drawnHip`): the drawn pose's origin is the
# ground point under it, as the walk's is.
HIP = json.loads((ROOT / TABLE["source"] / "landmarks.json").read_text())["hip"]

# The five pieces the figure was drawn in from 24 to 28 October 2026 (build_scene_art.py's groups), on their shared frame
# (PSD pixels) at half the PSD's size: 321 x 584 px.
LEGACY_GROUPS = {
    "legs": ["shin_far", "thigh_far", "shin_near", "thigh_near", "shoe_near", "shoe_far"],
    "torso": ["neck", "hand_near", "hand_far", "uarm_far", "farm_far", "torso", "uarm_near", "farm_near"],
    "head": ["face", "eye_hi", "features", "hair"],
    "scarf-tail": ["scarf_tail"],
    "scarf-collar": ["scarf_collar"],
}
LEGACY_FRAME = (556, 288, 1198, 1456)
LEGACY_SIZE = (321, 584)


def part_image(name: str) -> Image.Image:
    return Image.open(RESOURCES / f"figure-part-{name}.png").convert("RGBA")


# Another body (FigureRig's `FigureBody`, docs/handoffs/characters.md): a pose of it names each part's image (`"image"`, the
# body's `slot` or `slot.attachment`), cut by build_figure_parts.py as `figure-part-<id>-<key>.png` (the dot an `@`) into
# SceneRendering's resources for a body that ships or App/Debug/FigureBodies for a TEST-ONLY one; its boxes are in its
# `figure-body-<id>.json` (tools/figure-rig/gen_art.py). `use_body` picks the body the poses are of.
DEBUG_BODIES = ROOT / "App" / "Debug" / "FigureBodies"
SHIPPED_BODIES = ROOT / "Sources" / "FigureRig" / "Resources"
_BODY: dict = {}
_BODIES: dict = {}


def use_body(cid: str | None) -> None:
    """Draws the poses' named images (`"image"`) as the body `cid`'s from now on; None or "young", the reference's parts only.
    Each body's table is read once."""
    _BODY.clear()
    if not cid or cid == "young":
        return
    if cid not in _BODIES:
        for folder, images in ((DEBUG_BODIES, DEBUG_BODIES), (SHIPPED_BODIES, RESOURCES)):
            table = folder / f"figure-body-{cid}.json"
            if table.exists():
                record = json.loads(table.read_text())
                _BODIES[cid] = dict(id=cid, images=images, boxes={k: v["bbox"] for k, v in record["images"].items()},
                                    landmarks=record["landmarks"], ground=record["ground"])
                break
        else:
            raise SystemExit(f"no body {cid}: no figure-body-{cid}.json in {DEBUG_BODIES} or {SHIPPED_BODIES}")
    _BODY.update(_BODIES[cid])


def body_image(key: str) -> Image.Image:
    return Image.open(_BODY["images"] / f"figure-part-{_BODY['id']}-{key.replace('.', '@')}.png").convert("RGBA")


def body_image_rect(key: str):
    """Where a body's image lies in its own space (its box), as `FigurePartArt.bodyImageRect(box:)`: the scaled grid
    (build_figure_parts.py's `scaled_grid`) brought back to the PSD's scale."""
    x0, y0, x1, y1 = _BODY["boxes"][key]
    gx0, gy0 = math.floor(x0 * SCALE) - 1, math.floor(y0 * SCALE) - 1
    gx1, gy1 = math.ceil(x1 * SCALE) + 1, math.ceil(y1 * SCALE) + 1
    return (gx0 / SCALE - x0, gy0 / SCALE - y0, (gx1 - gx0) / SCALE, (gy1 - gy0) / SCALE)


def compose(names=None):
    """The parts `names` (all of them by default) in the PSD's layer order, each at its cells of the scaled grid. Returns the
    sheet and the PSD point of its top-left corner."""
    names = [n for n in TABLE["layerOrder"] if names is None or n in names]
    grids = [TABLE["parts"][n]["image"] for n in names]
    x0, y0 = min(g[0] for g in grids), min(g[1] for g in grids)
    x1, y1 = max(g[2] for g in grids), max(g[3] for g in grids)
    sheet = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
    for name, grid in zip(names, grids):
        sheet.alpha_composite(part_image(name), (grid[0] - x0, grid[1] - y0))
    return sheet, (x0 / SCALE, y0 / SCALE)


def drawn_origin(slope_degrees: float = 0.0):
    """The drawn pose's figure-space origin on the PSD canvas (px), as `RestPoseProvider` places it (FigureRig's
    `FigureOrigin.drawnMap`): the point under the hip of the ground line through the soles' midpoint (`TABLE["ground"]`), that
    line rising `slope_degrees` to the right."""
    ground = TABLE["ground"]
    tangent = math.tan(math.radians(slope_degrees)) if math.isfinite(slope_degrees) else 0.0
    return HIP[0], ground[1] + (ground[0] - HIP[0]) * tangent


def rest_figure(pixels_per_unit: float, slope_degrees: float = 0.0):
    """The PSD's drawn pose at `pixels_per_unit` image pixels per PSD pixel, standing on a ground of `slope_degrees`. Returns the
    image and its ground point (the renderer's figure-space origin, under the hip: `drawn_origin`) in that image's pixels."""
    sheet, (left, top) = compose()
    size = (max(1, round(sheet.width * pixels_per_unit / SCALE)), max(1, round(sheet.height * pixels_per_unit / SCALE)))
    image = sheet.resize(size, Image.LANCZOS)
    sx, sy = size[0] / sheet.width * SCALE, size[1] / sheet.height * SCALE
    origin = drawn_origin(slope_degrees)
    return image, ((origin[0] - left) * sx, (origin[1] - top) * sy)


def legacy_piece(name: str) -> Image.Image:
    """One of the five former pieces (`legs`, `torso`, `head`, `scarf-tail`, `scarf-collar`) on their frame, 321 x 584 px:
    the group's parts on the whole PSD canvas at the images' scale, the frame cut out and resampled."""
    width, height = TABLE["canvas"]
    sheet = Image.new("RGBA", (round(width * SCALE) + 2, round(height * SCALE) + 2), (0, 0, 0, 0))
    for part in TABLE["layerOrder"]:
        if part in LEGACY_GROUPS[name]:
            grid = TABLE["parts"][part]["image"]
            sheet.alpha_composite(part_image(part), (grid[0], grid[1]))
    return sheet.resize(LEGACY_SIZE, Image.LANCZOS, box=tuple(v * SCALE for v in LEGACY_FRAME))


def image_rect(name: str, attachment: str | None = None):
    """Where a part's image lies in its part space (PSD px), as `FigurePartArt.imageRect(_:attachment:)`: x, y, width, height;
    an attachment's (`<part>@<name>`) image measured from the part's box."""
    box = TABLE["parts"][name]["box"]
    grid = TABLE["attachments"][attachment]["image"] if attachment else TABLE["parts"][name]["image"]
    return (grid[0] / SCALE - box[0], grid[1] / SCALE - box[1], (grid[2] - grid[0]) / SCALE, (grid[3] - grid[1]) / SCALE)


def drawn_attachment(part) -> str | None:
    """The attachment a pose's part draws (`FigurePartArt.drawnAttachment`): its key when the table has its image, else None
    for the part's own image. A hidden part ("none") is skipped by the caller."""
    name = part.get("attachment")
    if not name or name == "none":
        return None
    key = f"{part['part']}@{name}"
    return key if key in TABLE.get("attachments", {}) else None


_IMAGES: dict = {}


def strip_layers(pose, origin, scale: float, reach: float, antialiased: bool = True):
    """A pose's strips as `FigureDrawing` draws them, back to front: (part name, the part's strip count, image, clip, left,
    top). `image` is the part image mapped onto the strip's bounding box on the sheet (RGBA, unclipped); `clip` the coverage of
    the strip's slice grown by `reach` (L: 4 x 4 supersampled when `antialiased`, else 0 or 255). `pose`: parts back to front,
    each {"part": name, "strips": [[sx, sy, sw, sh, a, b, c, d, tx, ty], ...]} (source rect in part space, map into figure
    space), as tools/figure-rig/app-probe exports them. `origin`: where figure space's origin lands (px); `scale`: px per PSD
    px; `reach`: px (the app's 0.5 pt). Bicubic sampling of the part image. A part may carry `attachment` (an action's part
    swap or blink): "none" is not drawn; a name with an image in the table draws that image (`figure-part-<part>@<name>.png`)."""
    ox, oy = origin
    for part in pose:
        name = part["part"]
        if part.get("attachment") == "none":
            continue
        if part.get("image"):
            # Another body's slot: its own image, in the image's own space.
            art = f"body:{_BODY['id']}:{part['image']}"
            if art not in _IMAGES:
                _IMAGES[art] = body_image(part["image"])
            rx, ry, _, _ = body_image_rect(part["image"])
        else:
            key = drawn_attachment(part)
            art = key or name
            if art not in _IMAGES:
                _IMAGES[art] = part_image(art)
            rx, ry, _, _ = image_rect(name, key)
        image = _IMAGES[art]
        count = len(part["strips"])
        for sx, sy, sw, sh, a, b, c, d, tx, ty in part["strips"]:
            det = a * d - b * c
            if abs(det) < 1e-12:
                continue
            grow = reach / (scale * math.sqrt(abs(det)))
            corners = [(sx - grow, sy - grow), (sx + sw + grow, sy - grow), (sx + sw + grow, sy + sh + grow), (sx - grow, sy + sh + grow)]
            quad = [(ox + scale * (a * x + c * y + tx), oy + scale * (b * x + d * y + ty)) for x, y in corners]
            left = math.floor(min(p[0] for p in quad)) - 1
            top = math.floor(min(p[1] for p in quad)) - 1
            width = math.ceil(max(p[0] for p in quad)) + 1 - left
            height = math.ceil(max(p[1] for p in quad)) + 1 - top
            # Device px -> part space -> image px.
            ia, ib, ic, id_ = d / det / scale, -c / det / scale, -b / det / scale, a / det / scale
            dx, dy = left - (ox + scale * tx), top - (oy + scale * ty)
            data = (SCALE * ia, SCALE * ib, SCALE * (ia * dx + ib * dy - rx),
                    SCALE * ic, SCALE * id_, SCALE * (ic * dx + id_ * dy - ry))
            layer = image.transform((width, height), Image.AFFINE, data, resample=Image.BICUBIC)
            n = 4 if antialiased else 1
            clip = Image.new("L", (width * n, height * n), 0)
            ImageDraw.Draw(clip).polygon([((x - left) * n, (y - top) * n) for x, y in quad], fill=255)
            if antialiased:
                clip = clip.resize((width, height), Image.BOX)
            yield name, count, layer, clip, left, top


CREASE_AREA = 0.3   # FigureDrawing.creaseArea, StripPose.creaseArea
TURN_AREA = 0.0     # StripPose.turnArea: a limb's strip turned over
SHOES = ("shoe_near", "shoe_far")
LIMBS = ("thigh_near", "thigh_far", "shin_near", "shin_far", "uarm_near", "uarm_far", "farm_near", "farm_far")


def area_scale(strip) -> float:
    """`StripPose.areaScale`: the share of its slice's area the strip's map keeps (negative where it folds the paint over)."""
    a, b, c, d = strip[4:8]
    return a * d - b * c


def creases(part) -> bool:
    """`PartPose.creases`: a shoe in several strips, one squeezed under CREASE_AREA, or (9 November 2026) a limb in several
    strips, one turned over (under TURN_AREA). FigureRig cuts its strips to meet on their own then, and `FigureDrawing` draws them
    without the seam's reach (docs/research/2026-11-04-shoe-specks.md, docs/research/2026-11-09-run-cycle.md)."""
    strips = part["strips"]
    if len(strips) < 2:
        return False
    if part["part"] in SHOES:
        return any(area_scale(s) < CREASE_AREA for s in strips)
    return part["part"] in LIMBS and any(area_scale(s) < TURN_AREA for s in strips)


def seam_reach(part, reach: float) -> float:
    """The seam's reach (px) a part's strips are drawn with: `reach`, or 0 for a creasing shoe (`creases`)."""
    return 0.0 if creases(part) else reach


def joined_layers(strips):
    """`FigureDrawing.joinedLayers`: a part's strips in one layer, or, where the deformation folds over, the strips before the
    first one squeezed under CREASE_AREA and the rest."""
    crease = next((i for i, strip in enumerate(strips) if area_scale(strip) < CREASE_AREA), None)
    return [strips[:crease], strips[crease:]] if crease else [strips]


def draw_pose(sheet: Image.Image, pose, origin, scale: float, reach: float, strips_out: list | None = None) -> None:
    """Draws a pose onto an RGBA sheet as `FigureDrawing` does: a part in one strip straight, its clip antialiased; a part in
    several strips in a layer of its own (two where it folds, `joined_layers`), where each strip replaces what lies under its
    aliased clip (`.copy`), each layer then composited over the sheet. A creasing shoe's strips are drawn without the reach
    (`seam_reach`). `strips_out`, when given, receives the strips of the parts in several strips as drawn, back to front:
    (image, aliased clip, left, top), as `strip_layers` yields them (check_figure_seams.py builds its reference from them)."""
    for part in pose:
        if len(part["strips"]) < 2:
            for _, _, image, clip, left, top in strip_layers([part], origin, scale, reach):
                image.putalpha(ImageChops.multiply(image.getchannel("A"), clip))
                sheet.alpha_composite(image, (left, top))
            continue
        part_reach = seam_reach(part, reach)
        for strips in joined_layers(part["strips"]):
            layer = Image.new("RGBA", sheet.size, (0, 0, 0, 0))
            for _, _, image, clip, left, top in strip_layers([{**part, "strips": strips}], origin, scale, part_reach,
                                                             antialiased=False):
                layer.paste(image, (left, top), clip)
                if strips_out is not None:
                    strips_out.append((image, clip, left, top))
            sheet.alpha_composite(layer)
