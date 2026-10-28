"""The figure's part images for Python tools (a module, not a script): the app's own `figure-part-*.png` composed as the
renderer draws the PSD's drawn pose (`RestPoseProvider`), with the table `figure-parts.json` that build_figure_parts.py writes.

Used by render_figure_still.py and by the mock-ups' picture compositors (docs/specs/ui-mocks/*/src/picture.py), which still
bend the five pieces of the figure as it was drawn until 28 October 2026 (`legacy_piece`). Needs Pillow.
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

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
