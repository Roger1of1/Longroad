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


def rest_figure(pixels_per_unit: float):
    """The PSD's drawn pose at `pixels_per_unit` image pixels per PSD pixel. Returns the image and its ground point (the
    renderer's figure-space origin, `FigurePartArt.groundX`/`groundY`) in that image's pixels."""
    sheet, (left, top) = compose()
    size = (max(1, round(sheet.width * pixels_per_unit / SCALE)), max(1, round(sheet.height * pixels_per_unit / SCALE)))
    image = sheet.resize(size, Image.LANCZOS)
    sx, sy = size[0] / sheet.width * SCALE, size[1] / sheet.height * SCALE
    ground = TABLE["ground"]
    return image, ((ground[0] - left) * sx, (ground[1] - top) * sy)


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
        key = drawn_attachment(part)
        art = key or name
        if art not in _IMAGES:
            _IMAGES[art] = part_image(art)
        image = _IMAGES[art]
        rx, ry, _, _ = image_rect(name, key)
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


def draw_pose(sheet: Image.Image, pose, origin, scale: float, reach: float) -> None:
    """Draws a pose onto an RGBA sheet as `FigureDrawing` does: a part in one strip straight, its clip antialiased; a part in
    several strips in a layer of its own, where each strip replaces what lies under its aliased clip (`.copy`), the layer then
    composited over the sheet."""
    for part in pose:
        joined = len(part["strips"]) > 1
        part_layer = Image.new("RGBA", sheet.size, (0, 0, 0, 0)) if joined else None
        for _, _, image, clip, left, top in strip_layers([part], origin, scale, reach, antialiased=not joined):
            if part_layer is not None:
                part_layer.paste(image, (left, top), clip)
            else:
                image.putalpha(ImageChops.multiply(image.getchannel("A"), clip))
                sheet.alpha_composite(image, (left, top))
        if part_layer is not None:
            sheet.alpha_composite(part_layer)
