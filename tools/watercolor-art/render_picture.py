#!/usr/bin/env python3
"""Home's picture as picture 2 draws it (10 November 2026), for review off the Mac: stills over the slope tiers, the road,
the skies and the times of day, before and after, and the contact shadow close up.

Usage (a Python with numpy and Pillow; run with -I):
    tools/figure-rig/app-probe/run.sh export-home /tmp/walk-gentle.json walking:3 --slope gentle     # the app's own poses
    python3 -I tools/watercolor-art/render_picture.py stills --poses /tmp/walk-{flat,gentle,uphill,steep}.json \
        --out docs/specs/ui-mocks/picture-v2/slopes-before-after.jpg [--weather clear] [--time 10:30] [--u 0.15,0.5,0.85]
    python3 -I tools/watercolor-art/render_picture.py skies --poses /tmp/walk-gentle.json \
        --out docs/specs/ui-mocks/picture-v2/skies-before-after.jpg [--u 0.3]
    python3 -I tools/watercolor-art/render_picture.py shadow --poses /tmp/walk-gentle.json /tmp/stand-gentle.json \
        --out docs/specs/ui-mocks/picture-v2/shadow-close-up.jpg
    python3 -I tools/watercolor-art/render_picture.py frames --poses /tmp/walk-gentle.json [...] --start 2 --end 3 --count 8 \
        --out /tmp/steps.jpg [--whole]                              # one export's frames in a row, close up at the feet

Each picture is drawn as `WatercolorSceneView` draws it, from the app's own files and the composition scene_picture.py copies
from the Swift (`tools/figure-rig/app-probe/run.sh check` holds the two together): the sky's wash for the weather with the
night's painting and the twilight's glow of render_sky_times.py (`SceneDaylight`, `WatercolorArt.Daylight`), the hill under
the ground line, the pencil line, the sky's pieces at the weather place for where the figure stands (`WatercolorSky`), the
pool of ground pigment under the figure (`FigureGroundShadow`: the sprite multiplied, clipped to the ground), the figure
strip by strip as `WatercolorFigure` draws it in its light, then Home's frame (`WashFrame`) on the pad. `--before` draws
picture 1: the composition until 10 November 2026 (scene_picture.PICTURE_1), no shadow.

The poses are the app's (`RigPoseSource`, exported by tools/figure-rig/app-probe); a pose export names its slope tier.
Her painted parts and the stand-in washes only; nothing generated. Deterministic.
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import figure_parts  # noqa: E402
import render_figure_still as still  # noqa: E402
import render_sky_times as sky_times  # noqa: E402
import scene_picture as sp  # noqa: E402

K = still.K
REACH_PT = 0.5                                   # FigureDrawing.seamOverlap
FONT = Path("/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc")
SLOPE_NAME = {degrees: name for name, degrees in sp.SLOPE_DEGREES.items()}    # by the tier's raw value (scene_picture)
SLOPE_EN = dict(flat="downhill 6°", gentle="flat", uphill="uphill 11°", steep="very steep 18°")
WEATHER_EN = {"clear": "clear", "cloudy": "cloudy", "rain": "rain", None: "no forecast"}
POSTURE_EN = dict(walking="walking", standing="standing", running="running", resting="resting", reading="reading")
BODY_UNITS = figure_parts.TABLE["figureHeight"]  # FigurePartArt.figureHeight (PSD px)
DASHED_GROUND = dict(dash=(6, 4), width=1.5, opacity=0.6)   # SceneTheme.dashedGroundPattern, .sketchStrokeWidth, the palette's opacity

_ART: dict = {}


def art(name: str, dark: bool = False) -> Image.Image:
    key = (name, dark)
    if key not in _ART:
        _ART[key] = still.art(name, dark)
    return _ART[key]


def piece_layer(size, name: str, rect, night: float = 0.0, crossfades: bool = True) -> Image.Image:
    """One sky piece on a transparent sheet of `size` px: the art drawn in `rect` (points), the night's art over the day's at
    the night's share (`crossfades`)."""
    x, y, w, h = (v * K for v in rect)
    box = (max(1, round(w)), max(1, round(h)))
    image = art(name).resize(box, Image.LANCZOS)
    if crossfades and night > 0:
        image = image.copy()
        image.alpha_composite(sky_times.fade(art(name, True).resize(box, Image.LANCZOS), night))
    sheet = Image.new("RGBA", size, (0, 0, 0, 0))
    sheet.paste(image, (round(x), round(y)))
    return sheet


def sheet_part(size, name: str, rect, part, night: float = 0.0, motion=(1.0, 0.0, 0.0, 0.0)) -> Image.Image:
    """One part of a sky piece's sheet (`WatercolorBackdrop.art`'s `part` and `motion`) on a transparent sheet of `size` px: the whole
    sheet, the sun inside or outside `SUN_DISC_CUT`, the moon without its stars or one star's disc; moved by (scale, degrees about
    the sheet's middle, dx, dy points)."""
    scale, degrees = motion[0], motion[1]
    dx, dy = (motion[2] * K, motion[3] * K) if len(motion) > 2 else (0.0, 0.0)
    x, y, w, h = (v * K for v in rect)
    box = (max(1, round(w)), max(1, round(h)))
    image = art(name).resize(box, Image.LANCZOS)
    if name in ("cloud", "rain") and night > 0:
        image = image.copy()
        image.alpha_composite(sky_times.fade(art(name, True).resize(box, Image.LANCZOS), night))
    yy, xx = np.mgrid[0:box[1], 0:box[0]].astype(np.float32)

    def disc(cx, cy, r):
        return np.clip((r - np.hypot(xx - cx, yy - cy)) + 0.5, 0, 1)

    if part == "disc":
        mask = disc(box[0] / 2, box[1] / 2, sp.SUN_DISC_CUT * box[0])
    elif part == "rays":
        mask = 1 - disc(box[0] / 2, box[1] / 2, sp.SUN_DISC_CUT * box[0])
    elif part == "without_stars":
        mask = np.ones(box[::-1], np.float32)
        for sx, sy, r, _ in sp.STARS:
            mask = mask * (1 - disc(sx * box[0], sy * box[1], r * box[0]))
    elif isinstance(part, tuple) and part[0] == "star":
        sx, sy, r, _ = sp.STARS[part[1]]
        mask = disc(sx * box[0], sy * box[1], r * box[0])
    else:
        mask = None
    if mask is not None:
        a = np.asarray(image, np.float32).copy()
        a[..., 3] *= mask
        image = Image.fromarray(np.clip(np.round(a), 0, 255).astype(np.uint8), "RGBA")
    if scale != 1.0 or degrees:
        pad = round(0.2 * max(box))
        canvas = Image.new("RGBA", (box[0] + 2 * pad, box[1] + 2 * pad), (0, 0, 0, 0))
        canvas.paste(image, (pad, pad))
        if scale != 1.0:
            canvas = canvas.resize((round(canvas.width * scale), round(canvas.height * scale)), Image.BICUBIC)
        if degrees:
            canvas = canvas.rotate(-degrees, resample=Image.BICUBIC)        # SwiftUI turns clockwise, PIL counter-clockwise
        left = round(x + w / 2 + dx - canvas.width / 2)
        top = round(y + h / 2 + dy - canvas.height / 2)
        sheet = Image.new("RGBA", size, (0, 0, 0, 0))
        sheet.paste(canvas, (left, top))
        return sheet
    sheet = Image.new("RGBA", size, (0, 0, 0, 0))
    sheet.paste(image, (round(x + dx), round(y + dy)))
    return sheet


def multiply_sprite(pic: Image.Image, sprite: Image.Image, center, length: float, depth: float, slope_degrees: float,
                    opacity: float, ground_polygon) -> Image.Image:
    """The ground shadow's sprite multiplied onto `pic` (RGBA, px): its ground line (row `sp.SHADOW_LINE` of the sheet) on the
    ground through `center`, `length` px along it and `depth` px under it, turned to the slope, clipped to `ground_polygon`."""
    line = sp.SHADOW_LINE / sp.SHADOW_SHEET[1]
    w, h = max(2, round(length)), max(2, round(depth / (1 - line)))
    stroke = sprite.resize((w, h), Image.LANCZOS)
    big = Image.new("RGBA", (2 * w + 8, 2 * (h + w) + 8), (0, 0, 0, 0))
    ax, ay = big.width // 2, big.height // 2
    big.paste(stroke, (ax - w // 2, ay - round(h * line)))
    turned = big.rotate(slope_degrees, resample=Image.BICUBIC, center=(ax, ay))
    layer = Image.new("RGBA", pic.size, (0, 0, 0, 0))
    layer.paste(turned, (round(center[0] - ax), round(center[1] - ay)))
    clip = Image.new("L", pic.size, 0)
    ImageDraw.Draw(clip).polygon(ground_polygon, fill=255)
    a = np.asarray(layer, np.float32)
    alpha = a[..., 3:] / 255 * opacity * (np.asarray(clip, np.float32)[..., None] / 255)
    p = np.asarray(pic, np.float32).copy()
    p[..., :3] = p[..., :3] * (1 - alpha + alpha * a[..., :3] / 255)
    return Image.fromarray(np.clip(np.round(p), 0, 255).astype(np.uint8), "RGBA")


class Picture:
    """Home's picture in one state: the slope tier, where the figure stands, the weather (None: a blank sky), the local time
    (minutes after midnight), in the composition of `picture` (2, or 1 for before); `dashed`: the hill of a day without a slope."""

    def __init__(self, slope: str = "gentle", u: float = 0.62, projected: float | None = None, weather: str | None = "clear",
                 minute: float = 630, picture: int = 2, body_scale: float = 1.0, body_height: float = 1.0, dashed: bool = False):
        self.body_scale, self.body_height, self.dashed = body_scale, body_height, dashed
        self.slope, self.u, self.projected, self.weather, self.minute, self.version = slope, u, projected, weather, minute, picture
        self.layout = sp.home_layout(slope, picture)
        self.light = sky_times.daylight(minute)
        self.size = (sp.HOME_FRAME[0] * K, sp.HOME_FRAME[1] * K)
        self.place, self.side = self.layout.weather_place(u)
        self._ground = None
        self._washes = None

    # -- the backdrop -----------------------------------------------------------------------------------------------------

    @property
    def glow(self) -> float:
        return self.light["glow"] * (sky_times.GLOW_SHARE[self.weather] if self.weather else 1.0)

    @property
    def ground_polygon(self):
        W, H = self.size
        return [(x * K, y * K) for x, y in self.layout.ground_polyline] + [(W, H), (0, H)]

    def washes(self) -> Image.Image:
        """The sky's wash and the hill under the ground line, lit by the time of day (`WatercolorBackdrop`'s sky and hill)."""
        if self._washes is not None:
            return self._washes
        W, H = self.size
        L = self.layout
        night = self.light["night"]
        horizon = (L.ground_start[1] + L.ground_end[1]) / 2 * K         # WatercolorBackdrop.horizon: between the road's two ends
        if self.weather is None:
            paper = sky_times.mix((0xF7, 0xF4, 0xEE), (0x17, 0x1B, 0x26), night)     # SceneTheme.light/.dark paper
            sky = Image.new("RGBA", (W, H), tuple(round(v) for v in paper) + (255,))
        else:
            sky = still.fill(art(f"sky-{self.weather}"), W, H)
            if night > 0:
                stops = sky_times.night_stops(night)
                y = (np.arange(H, dtype=np.float32) + 0.5) / horizon
                alpha = np.interp(np.clip(y, 0, 1), [p[0] for p in stops], [p[1] for p in stops])
                mask = Image.fromarray(np.round(np.repeat(alpha[:, None], W, axis=1) * 255).astype(np.uint8), "L")
                sky = Image.composite(still.fill(art(f"sky-{self.weather}", True), W, H), sky, mask)
            sky = sky_times.multiply(sky, sky_times.gradient(H, W, horizon, self.light["dawn"]), self.glow)
        # WatercolorBackdrop.hillWash: over the whole screen the wash fills the band the hill can occupy, from `hillTop` down.
        top = round(L.hill_top * K)
        band = H - top
        hill = sky_times.blend(still.fill(art("hill"), W, band), still.fill(art("hill", True), W, band), night)
        if self.weather == "rain":
            # The rainy day's shade over the hill (the day's gray-blue, the night's paper).
            shade = sky_times.mix((0x6F, 0x7F, 0xA6), (0x17, 0x1B, 0x26), night)
            hill = Image.blend(hill, Image.new("RGBA", hill.size, tuple(round(v) for v in shade) + (255,)), 0.2)
        hill = sky_times.multiply(hill, np.full((band, W, 3), sky_times.HILL_GLOW, np.float32), self.glow * sky_times.HILL_GLOW_SHARE)
        ground = Image.new("L", (W, H), 0)
        ImageDraw.Draw(ground).polygon(self.ground_polygon, fill=255)
        pic = sky.copy()
        pic.paste(hill, (0, top), ground.crop((0, top, W, H)))
        self._washes = pic
        return pic

    def lines(self) -> Image.Image:
        """The pencil ground line and the projection's dashes (`WatercolorBackdrop.drawLines`)."""
        W, H = self.size
        L = self.layout
        sheet = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        draw = ImageDraw.Draw(sheet)
        ink = self.light["ink"]
        pencil = tuple(round(v) for v in sky_times.mix(still.PENCIL[False], still.PENCIL[True], ink))
        line = [(x * K, y * K) for x, y in L.ground_polyline]
        if self.dashed:
            (ax, ay), (bx, by) = line[0], line[-1]
            length = math.hypot(bx - ax, by - ay)
            on, off = (v * K for v in DASHED_GROUND["dash"])
            for k in range(math.ceil(length / (on + off))):
                s, e = k * (on + off) / length, min((k * (on + off) + on) / length, 1)
                draw.line([(ax + (bx - ax) * s, ay + (by - ay) * s), (ax + (bx - ax) * e, ay + (by - ay) * e)],
                          fill=pencil + (round(255 * still.PENCIL_OPACITY * DASHED_GROUND["opacity"]),),
                          width=round(DASHED_GROUND["width"] * K))
        else:
            draw.line(line, fill=pencil + (round(255 * still.PENCIL_OPACITY),), width=round(still.PENCIL_WIDTH * K), joint="curve")
        if self.projected is not None:
            a, b = L.projection_segment(self.u, self.projected)
            length = math.hypot(b[0] - a[0], b[1] - a[1])
            if length > 1e-9:
                ux, uy = (b[0] - a[0]) / length, (b[1] - a[1]) / length
                ochre = tuple(round(v) for v in sky_times.mix(still.OCHRE[False], still.OCHRE[True], ink)) \
                    + (round(255 * still.PROJECTION["opacity"]),)
                s = 0.0
                while s < length:
                    e = min(s + still.PROJECTION["dash"][0], length)
                    draw.line([((a[0] + ux * s) * K, (a[1] + uy * s) * K), ((a[0] + ux * e) * K, (a[1] + uy * e) * K)], fill=ochre,
                              width=round(still.PROJECTION["width"] * K))
                    s += sum(still.PROJECTION["dash"])
                r = still.PROJECTION["end"] * K
                draw.ellipse((b[0] * K - r, b[1] * K - r, b[0] * K + r, b[1] * K + r), fill=ochre)
        return sheet

    def sky_still(self) -> Image.Image:
        """The sky's pieces at their still places (`WatercolorBackdrop.weatherArt`), on a transparent sheet."""
        sheet = Image.new("RGBA", self.size, (0, 0, 0, 0))
        if self.weather is None:
            return sheet
        light = self.light
        for name, rect in sp.sky_pieces(self.weather, self.layout, self.u):
            if name == "sun":
                if light["sun"] > 0:
                    drop = sky_times.SUN_DROP * self.layout.weather_size * (1 - light["sun"])
                    sun = piece_layer(self.size, "sun", (rect[0], rect[1] + drop, rect[2], rect[3]), crossfades=False)
                    sun = sky_times.tint(sun, sky_times.SUNRISE_SUN if light["dawn"] else sky_times.SUN_GLOW, light["glow"])
                    sheet.alpha_composite(sky_times.fade(sun, light["sun"]))
            elif name == "moon":
                if light["moon"] > 0:
                    sheet.alpha_composite(sky_times.fade(piece_layer(self.size, "moon", rect, crossfades=False), light["moon"]))
            else:
                sheet.alpha_composite(piece_layer(self.size, name, rect, light["night"]))
        return sheet

    def sky_alive(self, elapsed: float) -> Image.Image:
        """The sky's pieces `elapsed` seconds into the living sky (`SkyLife`, `WatercolorBackdrop.weatherLayers`), on a transparent
        sheet: the rays breathe and turn about the sun's middle, the clouds sway, the rain slides down, the stars twinkle."""
        sheet = Image.new("RGBA", self.size, (0, 0, 0, 0))
        if self.weather is None:
            return sheet
        light = self.light
        pieces = sp.sky_pieces(self.weather, self.layout, self.u)
        dx, cloud_opacity = 0.0, 1.0
        if self.weather != "clear":
            dx = sp.life_cloud(elapsed, sp.RAIN_SWAY_PERIOD if self.weather == "rain" else sp.CLOUDY_SWAY_PERIOD)
        for name, rect in pieces:
            if name == "sun":
                if light["sun"] <= 0:
                    continue
                drop = sky_times.SUN_DROP * self.layout.weather_size * (1 - light["sun"])
                moved = (rect[0], rect[1] + drop, rect[2], rect[3])
                scale, degrees = sp.life_rays(elapsed)
                parts = []
                for part, motion in (("disc", (1.0, 0.0)), ("rays", (scale, degrees))):
                    layer = sheet_part(self.size, "sun", moved, part, motion=motion)
                    layer = sky_times.tint(layer, sky_times.SUNRISE_SUN if light["dawn"] else sky_times.SUN_GLOW, light["glow"])
                    parts.append(layer)
                for layer in parts:
                    sheet.alpha_composite(sky_times.fade(layer, light["sun"]))
            elif name == "moon":
                if light["moon"] <= 0:
                    continue
                moon = Image.new("RGBA", self.size, (0, 0, 0, 0))
                moon.alpha_composite(sheet_part(self.size, "moon", rect, "without_stars"))
                for i in range(len(sp.STARS)):
                    moon.alpha_composite(sky_times.fade(sheet_part(self.size, "moon", rect, ("star", i)), sp.life_star(i, elapsed)))
                sheet.alpha_composite(sky_times.fade(moon, light["moon"]))
            elif name == "cloud":
                sheet.alpha_composite(sky_times.fade(sheet_part(self.size, "cloud", rect, "whole", night=light["night"], motion=(1, 0, dx, 0)),
                                                     cloud_opacity))
            else:
                phase = sp.life_rain_phase(elapsed)
                step = sp.RAIN_STEP * rect[3]
                for dy, alpha in ((phase * step, 1 - phase), ((phase - 1) * step, phase)):
                    layer = sheet_part(self.size, "rain", rect, "whole", night=light["night"], motion=(1, 0, dx, dy))
                    sheet.alpha_composite(sky_times.fade(layer, cloud_opacity * alpha))
        return sheet

    def backdrop(self) -> Image.Image:
        """The picture without the figure and its shadow, at @3x (RGBA, opaque)."""
        pic = self.washes().copy()
        pic.alpha_composite(self.lines())
        pic.alpha_composite(self.sky_still())
        return pic

    # -- the figure -------------------------------------------------------------------------------------------------------

    @property
    def unit(self) -> float:
        """Pixels per PSD pixel of the figure (`FigurePlacement.scene`)."""
        return self.layout.figure_height * self.body_scale * K / BODY_UNITS

    def shadow(self, pose) -> dict:
        """The pool under `pose` in this picture's light (`FigureGroundShadow`)."""
        height = BODY_UNITS * self.body_height
        pool = sp.shadow_pool(sp.shadow_cover(pose, self.layout.slope_degrees, height), height)
        return sp.shadow_lit(pool, self.side, self.light["glow"], self.light["night"], self.weather)

    def figure_light(self, figure: Image.Image) -> Image.Image:
        """`WatercolorArt.Daylight.figure`: the figure multiplied by the night's cool light and the glow's warm one."""
        return sky_times.tint(sky_times.tint(figure, sky_times.FIGURE_NIGHT, self.light["night"]), sky_times.FIGURE_GLOW, self.glow)

    def compose(self, pose, backdrop: Image.Image | None = None, shadow: bool | None = None, book: bool = False) -> Image.Image:
        """The picture with `pose` at @3x, before Home's frame: the backdrop, the pool under the feet, the figure (with `book`,
        the reading figure's book after the torso, as `FigureDrawing` draws it)."""
        pic = (backdrop if backdrop is not None else self.backdrop()).copy()
        foot = self.layout.ground_point(self.u)
        origin = (foot[0] * K, foot[1] * K)
        if shadow if shadow is not None else self.version in (2, 3):
            pool = self.shadow(pose)
            tangent = math.tan(self.layout.slope_radians)
            cx = origin[0] + pool["center"] * self.unit
            center = (cx, origin[1] - pool["center"] * self.unit * tangent)
            pic = multiply_sprite(pic, art("shadow"), center, pool["length"] * self.unit, pool["depth"] * self.unit,
                                  self.layout.slope_degrees, sp.shadow_opacity(pool), self.ground_polygon)
        figure = Image.new("RGBA", pic.size, (0, 0, 0, 0))
        if book:
            import render_figure_action as action            # here, not at the top: it is a script of its own with its own arguments

            action.draw_figure(figure, pose, origin, self.unit, True, self.body_height)
        else:
            figure_parts.draw_pose(figure, pose, origin, self.unit, REACH_PT * K)
        pic.alpha_composite(self.figure_light(figure))
        return pic

    def framed(self, pose, dark_page: bool = False, **kw) -> Image.Image:
        """The picture with `pose` in Home's frame on the pad (RGB, @3x)."""
        return still.finish(self.compose(pose, **kw), dark_page)

    def feet_box(self, wide: float = 0.62, above: float = 0.42, below: float = 0.26):
        """A close-up box round the feet (px): `wide` of the figure's height either side of the ground point."""
        foot = self.layout.ground_point(self.u)
        h = self.layout.figure_height * K
        return tuple(round(v) for v in (foot[0] * K - wide * h, foot[1] * K - above * h, foot[0] * K + wide * h, foot[1] * K + below * h))


# -- poses ----------------------------------------------------------------------------------------------------------------

def load_poses(path: Path) -> dict:
    """An app-probe export-home document: its frames with poses, and its slope tier's name."""
    document = json.loads(path.read_text())
    figure_parts.use_body(document.get("body"))          # another body's own images (export-home --body ID), else the reference's
    frames = [f for f in document["frames"] if "pose" in f]
    return dict(slope=SLOPE_NAME[float(document["slopeDegrees"])], frames=frames, fps=document.get("fps", 30))


def frame_at(poses: dict, seconds: float) -> dict:
    """The export's frame at `seconds`: its pose, and whether the figure holds its book there (`book`)."""
    return poses["frames"][min(len(poses["frames"]) - 1, max(0, round(seconds * poses["fps"])))]


def pose_at(poses: dict, seconds: float):
    return frame_at(poses, seconds)["pose"]


# -- sheets ---------------------------------------------------------------------------------------------------------------

def label_font(size: int):
    return ImageFont.truetype(str(FONT), size) if FONT.exists() else ImageFont.load_default()


def sheet(rows, out: Path, scale: float, quality: int = 86, pad=(0xE6, 0xE1, 0xD6), caption_px: int = 15) -> None:
    """`rows`: lists of (image, caption); each image reduced by `scale`, a caption under it."""
    gap, cap = 10, caption_px + 9
    font = label_font(caption_px)
    cells = [[(im.resize((max(1, round(im.width * scale)), max(1, round(im.height * scale))), Image.LANCZOS), text) for im, text in row]
             for row in rows]
    widths = [max(row[i][0].width for row in cells if i < len(row)) for i in range(max(len(r) for r in cells))]
    heights = [max(im.height for im, _ in row) for row in cells]
    page = Image.new("RGB", (sum(widths) + gap * (len(widths) + 1), sum(heights) + (cap + gap) * len(cells) + gap), pad)
    draw = ImageDraw.Draw(page)
    y = gap
    for j, row in enumerate(cells):
        x = gap
        for i, (im, text) in enumerate(row):
            page.paste(im, (x, y))
            draw.text((x + 2, y + heights[j] + 3), text, font=font, fill=(40, 34, 30))
            x += widths[i] + gap
        y += heights[j] + cap + gap
    out.parent.mkdir(parents=True, exist_ok=True)
    page.save(out, quality=quality, optimize=True)
    shown = out.relative_to(ROOT) if out.is_relative_to(ROOT) else out
    print(f"{shown}: {page.size[0]} x {page.size[1]}, {out.stat().st_size:,} bytes")


def minute_of(text: str) -> float:
    hours, minutes = text.split(":")
    return int(hours) * 60 + int(minutes)


def command_stills(args) -> int:
    """Before and after on every slope tier, along the road."""
    us = [float(v) for v in args.u.split(",")]
    rows = []
    for path in args.poses:
        poses = load_poses(path)
        pose = pose_at(poses, args.at)
        for version, label in ((1, "before"), (2, "after")):
            row = []
            for u in us:
                picture = Picture(poses["slope"], u, None, args.weather, minute_of(args.time), version)
                row.append((picture.framed(pose, args.dark), f"{label} · {SLOPE_EN[poses['slope']]} · figure at {round(u * 100)}% of the road"))
            rows.append(row)
    sheet(rows, args.out, args.scale)
    return 0


def command_skies(args) -> int:
    """Before and after under every sky, by day, at dusk and at night."""
    poses = load_poses(args.poses[0])
    pose = pose_at(poses, args.at)
    times = [("10:30", "day"), ("18:00", "dusk"), ("22:00", "night")]
    rows = []
    for weather in ("clear", "cloudy", "rain", None):
        for version, label in ((1, "before"), (2, "after")):
            row = []
            for time, name in times:
                picture = Picture(poses["slope"], args.u_one, None, weather, minute_of(time), version)
                row.append((picture.framed(pose, args.dark), f"{label} · {WEATHER_EN[weather]} · {name} {time}"))
            rows.append(row)
    sheet(rows, args.out, args.scale)
    return 0


def command_shadow(args) -> int:
    """The contact shadow close up: without and with, through a step, standing, and by the light."""
    walk = load_poses(args.poses[0])
    stand = load_poses(args.poses[1]) if len(args.poses) > 1 else walk
    rows = []
    for with_shadow, label in ((False, "no shadow"), (True, "shadow")):
        row = []
        for seconds in (2.0, 2.13, 2.27, 2.4, 2.53):
            picture = Picture(walk["slope"], 0.3, None, "clear", 630)
            row.append((picture.framed(pose_at(walk, seconds), shadow=with_shadow).crop(picture.feet_box()), f"{label} · walking t = {seconds:.2f} s"))
        rows.append(row)
    row = []
    for weather, time, name in (("clear", "10:30", "clear, day"), ("clear", "17:30", "clear, dusk (longer, lighter)"), ("clear", "22:00", "night (almost none)"),
                                ("cloudy", "10:30", "cloudy (light, no side)"), ("rain", "10:30", "rain (lighter)")):
        picture = Picture(stand["slope"], 0.3, None, weather, minute_of(time))
        row.append((picture.framed(pose_at(stand, 3.0)).crop(picture.feet_box()), f"standing · {name}"))
    rows.append(row)
    row = []
    for u, name in ((0.3, "sun ahead (right): shadow behind"), (0.8, "sun behind (left): shadow ahead")):
        picture = Picture(stand["slope"], u, None, "clear", 630)
        row.append((picture.framed(pose_at(stand, 3.0)).crop(picture.feet_box()), name))
    rows.append(row)
    sheet(rows, args.out, args.scale)
    return 0


def command_bodies(args) -> int:
    """The three bodies Release draws on Home, side by side: before (the first picture 2: the child 38 % of the frame, each body at
    its own scale so the grown-up fits the child's clearances, 0.806 of the child's) and after (one common scale, the child 34 %),
    by day on the gentle slope, at 15 %, 50 % and 85 % of the road. `--poses` is the child's walk, then the grown-up's, then the
    older man's (export-home --body)."""
    bodies = [("child", 1.0, 1.0, 1.0), ("grown-up", 0.806, 1.0, 1.189), ("older man", 1.0, 1.0, 0.992)]
    rows = []
    for version, label in ((3, "before"), (2, "after")):
        row = []
        for path, (name, fit, _, height) in zip(args.poses, bodies):
            poses = load_poses(path)
            for u in (0.15, 0.5, 0.85):
                picture = Picture("gentle", u, None, "clear", minute_of(args.time), version,
                                  body_scale=fit if version == 3 else 1.0, body_height=height)
                share = 100 * picture.layout.figure_height * (fit if version == 3 else 1.0) * (height if name != "child" else 1.0) / sp.HOME_FRAME[1]
                row.append((picture.framed(pose_at(poses, args.at), args.dark), f"{label} · {name} · u {round(u * 100)} % · {share:.0f} % of the frame"))
        rows.append(row)
    sheet(rows[:1] and [rows[0][i:i + 3] for i in range(0, 9, 3)] + [rows[1][i:i + 3] for i in range(0, 9, 3)], args.out, args.scale)
    return 0


def command_sky(args) -> int:
    """The living sky as a clip (GIF): the clear day (the rays breathe and turn), the cloudy day (the cloud sways), the rain (the cloud
    sways, the rain falls) and the night (the stars twinkle), the top of Home's picture, `--seconds` long at `--fps`, real time
    (`--speed` 1) or sped up. The figure is not drawn: the sky alone."""
    panels = [("clear, day", "clear", 630), ("cloudy, day", "cloudy", 630), ("rain, day", "rain", 630), ("clear, night", "clear", 1320)]
    pictures = [Picture("gentle", args.u_one, None, weather, minute) for _, weather, minute in panels]
    backdrops = [p.washes().copy() for p in pictures]
    for b, p in zip(backdrops, pictures):
        b.alpha_composite(p.lines())
    W, H = pictures[0].size
    crop = (0, 0, W, round(H * 0.40))
    font = label_font(15)
    frames = []
    count = int(args.seconds * args.fps)
    for k in range(count):
        elapsed = k / args.fps * args.speed
        cells = []
        for (title, _, _), picture, backdrop in zip(panels, pictures, backdrops):
            frame = backdrop.copy()
            frame.alpha_composite(picture.sky_alive(elapsed))
            cell = still.finish(frame, False).crop(crop)
            cell = cell.resize((round(cell.width * args.scale), round(cell.height * args.scale)), Image.LANCZOS)
            ImageDraw.Draw(cell).text((6, 4), f"{title} · {elapsed:4.1f} s", font=font, fill=(40, 34, 30))
            cells.append(cell)
        cw, ch = cells[0].size
        page = Image.new("RGB", (2 * cw, 2 * ch), (0xE6, 0xE1, 0xD6))
        for i, cell in enumerate(cells):
            page.paste(cell, ((i % 2) * cw, (i // 2) * ch))
        frames.append(page.quantize(colors=args.colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE))
    args.out.parent.mkdir(parents=True, exist_ok=True)
    frames[0].save(args.out, save_all=True, append_images=frames[1:], duration=round(1000 / args.fps), loop=0, optimize=True)
    print(f"{args.out}: {count} frames of {frames[0].size[0]} x {frames[0].size[1]}, {args.out.stat().st_size:,} bytes")
    return 0


def command_frames(args) -> int:
    """Frames of one export in a row per file, close up at the feet (or whole with --whole): how the pool moves under a
    step, a run, a sit."""
    rows = []
    for path in args.poses:
        poses = load_poses(path)
        picture = Picture(poses["slope"], args.u_one, None, args.weather, minute_of(args.time))
        backdrop = picture.backdrop()
        row = []
        for index in range(args.count):
            seconds = args.start + (args.end - args.start) * index / max(args.count - 1, 1)
            frame = poses["frames"][min(len(poses["frames"]) - 1, max(0, round(seconds * poses["fps"])))]
            image = picture.framed(frame["pose"], args.dark, backdrop=backdrop)
            if not args.whole:
                image = image.crop(picture.feet_box(wide=0.5, above=0.5, below=0.2))
            row.append((image, f"{SLOPE_EN[poses['slope']]} · {POSTURE_EN.get(frame.get('posture'), frame.get('posture', ''))} · t = {seconds:.2f} s"))
        rows.append(row)
    sheet(rows, args.out, args.scale)
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("command", choices=["stills", "skies", "shadow", "frames", "sky", "bodies"])
    parser.add_argument("--poses", type=Path, nargs="*", default=[], help="app-probe export-home JSONs (not needed by sky)")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--weather", default="clear", choices=["clear", "cloudy", "rain"])
    parser.add_argument("--time", default="10:30", help="the local time the picture is lit at")
    parser.add_argument("--u", default="0.15,0.5,0.85", help="stills: where the figure stands, comma-separated")
    parser.add_argument("--u-one", type=float, default=0.3, help="skies: where the figure stands")
    parser.add_argument("--at", type=float, default=2.0, help="the second of the export whose pose is drawn")
    parser.add_argument("--dark", action="store_true", help="on the dark pad")
    parser.add_argument("--scale", type=float, default=0.3, help="output pixels per @3x pixel")
    parser.add_argument("--start", type=float, default=2.0, help="frames: the first second drawn")
    parser.add_argument("--end", type=float, default=3.0, help="frames: the last second drawn")
    parser.add_argument("--count", type=int, default=8, help="frames: how many, evenly spaced")
    parser.add_argument("--seconds", type=float, default=12.0, help="sky: how long the clip runs")
    parser.add_argument("--fps", type=float, default=6.0, help="sky: frames a second")
    parser.add_argument("--speed", type=float, default=1.0, help="sky: seconds of the sky's life per second of the clip")
    parser.add_argument("--colors", type=int, default=48, help="sky: the GIF's palette")
    parser.add_argument("--whole", action="store_true", help="frames: the whole picture instead of the feet")
    args = parser.parse_args()
    commands = {"stills": command_stills, "skies": command_skies, "shadow": command_shadow, "frames": command_frames, "sky": command_sky, "bodies": command_bodies}
    return commands[args.command](args)


if __name__ == "__main__":
    sys.exit(main())
