#!/usr/bin/env python3
"""Contrast of the scene Home's words over the picture (product v3, 13 November 2026): the verdict and the why line on the sky, the
annotations on the sky and on the hill, in the ink the time of day gives them (`SceneInk` in the app).

Usage (needs numpy and Pillow; run with -I):
    python3 -I tools/watercolor-art/check_scene_ink.py [--min 4.5] [--save DIR]

For each weather (clear, cloudy, rain) and each light (day at noon, dusk at 18:00 when the twilight glow peaks, 18:45 as the night
falls, night at 22:00) the full-screen picture's washes are composed as `WatercolorBackdrop` draws them (the sky's wash filled to the
402 x 874 pt screen, the night's wash through its falling band, the twilight's glow multiplied over sky and hill, the hill's wash
filled to its band), then the words' regions are held against their ink: the contrast ratio (WCAG 2.x relative luminance) at the
5th percentile of the pixels of the region, which is where a stroke of a letter meets the worst of its wash. The least of each
group is printed; the run fails when one is under `--min` (4.5, the body-text ratio). Where it fails the app lays a soft
paper-coloured wash behind the words (`SceneInk.veil`), never a box; the numbers here are without it.

The Notebook's handle (SceneRendering 3.27.0, 21 November 2026) has one line of words under the ground notes, "Swipe up for the
Notebook", in the ground zone's first ink only (`FIRST_INK_ONLY`): the zone's second ink (chalk's) falls under 4.5:1 there after
the ground's flip, as the night falls and lifts under a clear sky (4.24:1 at the least, night share 0.65 to 0.82), so the app sets
the caption in the first. The ground's low end is at 0.75 of the height since 3.27.0 (0.707 before).

The ink is `SceneInk`'s, copied here. The night falls on the picture from the top down and the hill follows last, so each zone
of words (the verdict's block at the top, the annotations in the middle of the sky, the ground pair) flips from the day's ink to
chalk at its own share of the night (`ZONES`): the ink never passes through grey, which no wash holds apart from. Round the flip,
where the wash is neither light enough for the ink nor dark enough for chalk, a soft wash of the opposite tone (`SceneInk.veil`,
a blurred shape behind the words, never a box) lifts the contrast: its strength is a table of the night's share (`ZONES`). The check holds every region over the whole of the evening's and the morning's
fall, every 3 minutes, in all three skies.
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import render_sky_times as sky_times  # noqa: E402
import render_figure_still as still  # noqa: E402

W, H = 402, 874
SCALE = 2          # the pictures are composed at 2 px a point
GROUND_Y = 0.75    # SceneLayoutMetrics.FullScreen.groundY: the ground's low end (on the 402 x 874 pt screen the room over the foot
                   # does not bind)
# SceneInk: the words on the sky and the words on the ground, by day and at night: the mock's `--scene-ink` and `--scene-ink-2`,
# the second a little darker (day) and lighter (night) than the mock's so that the notes hold 4.5:1 on the rainy sky.
SKY_DAY = ((0x26, 0x2C, 0x38), (0x38, 0x40, 0x4F))
SKY_NIGHT = ((0xF0, 0xEA, 0xDF), (0xE2, 0xDC, 0xCE))
GROUND_DAY = ((0x2B, 0x26, 0x20), (0x3A, 0x32, 0x28))
GROUND_NIGHT = ((0xF2, 0xEA, 0xD8), (0xE4, 0xDA, 0xC4))
# The veil: the paper's tone behind the day's ink, the night's behind chalk.
VEIL_DAY = (0xF2, 0xEB, 0xDA)
VEIL_NIGHT = (0x1B, 0x1F, 0x30)
# Where each zone flips from the day's ink to chalk (the night's share), and how strong its veil is at each share of the night
# (linear between the points): derived by search over every sky and region at 5-minute steps (the least veil that holds 4.6:1 at
# the 5th percentile for the best flip), smoothed to an envelope. `SceneInk.zones` copies them.
ZONES = {
    "sky top": (0.30, [(0.0, 0.05), (0.1, 0.2), (0.15, 0.4), (0.25, 0.5), (0.3, 0.6), (0.4, 0.5), (0.5, 0.3), (0.6, 0.0)]),
    "sky middle": (0.55, [(0.0, 0.0), (0.3, 0.0), (0.35, 0.2), (0.4, 0.45), (0.45, 0.6), (0.55, 0.6), (0.65, 0.55), (0.72, 0.4), (0.8, 0.1), (0.85, 0.0)]),
    "ground": (0.45, [(0.0, 0.1), (0.15, 0.2), (0.3, 0.3), (0.45, 0.4), (0.5, 0.4), (0.6, 0.28), (0.7, 0.15), (0.8, 0.03), (0.85, 0.0)]),
}
ZONE_OF = {"date": "sky top", "verdict": "sky top", "why": "sky top", "energy beside the sun (right)": "sky middle",
           "energy beside the sun (left)": "sky middle", "you beside the head": "sky middle", "recovery": "ground", "day so far": "ground",
           "notebook handle": "ground"}
# Regions whose words are set in their zone's first ink only (the Notebook handle's caption, `SceneNotebookHandleView`).
FIRST_INK_ONLY = {"notebook handle"}

LIGHTS = {"noon": 12 * 60, "22:00": 22 * 60}
LIGHTS.update({f"{m // 60}:{m % 60:02d}": m for m in range(16 * 60 + 30, 20 * 60 + 1, 3)})
LIGHTS.update({f"{m // 60}:{m % 60:02d}": m for m in range(4 * 60 + 45, 7 * 60 + 31, 3)})
WEATHERS = ("clear", "cloudy", "rain")

# The words' regions in points (x0, y0, x1, y1), by what they are: the verdict's block (date, sentence, why line) over the sky, the
# annotations beside the sun and the figure, the ground pair (38 pt lower since 3.27.0, with the ground) and the Notebook handle's
# caption under them (centred in the band between the lowest ground note and the strip, its middle line near 741 pt). The sky's
# piece and the figure are not in them.
REGIONS = {
    "sky": {
        "date": (22, 70, 260, 96),
        "verdict": (22, 108, 374, 196),
        "why": (22, 196, 342, 252),
        "energy beside the sun (right)": (96, 300, 270, 338),
        "energy beside the sun (left)": (130, 300, 300, 338),
        "you beside the head": (60, 410, 200, 446),
    },
    "ground": {
        "recovery": (60, 684, 230, 714),
        "day so far": (190, 684, 386, 714),
        "notebook handle": (120, 726, 282, 754),
    },
}


def luminance(rgb: np.ndarray) -> np.ndarray:
    c = rgb / 255.0
    c = np.where(c <= 0.03928, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return 0.2126 * c[..., 0] + 0.7152 * c[..., 1] + 0.0722 * c[..., 2]


def ink_for(zone: str, night: float, inks_day, inks_night):
    """`SceneInk`: the zone's inks at the night's share, and the veil's (colour, strength) behind them."""
    flip, table = ZONES[zone]
    chalk = night >= flip
    veil = float(np.interp(night, [p[0] for p in table], [p[1] for p in table]))
    return (inks_night if chalk else inks_day), (VEIL_NIGHT if chalk else VEIL_DAY), veil


def compose(weather: str, minute: float):
    """The sky and the hill of the full-screen picture at 2 px a point, as arrays: (sky, hill, ground mask is not needed: the
    ground regions lie wholly under the line)."""
    light = sky_times.daylight(minute)
    w, h = W * SCALE, H * SCALE
    night = light["night"]
    glow = light["glow"] * sky_times.GLOW_SHARE[weather]
    horizon = GROUND_Y * H * SCALE  # the ground's mean y is near its low end on a gentle slope (`WatercolorBackdrop.horizon`)
    sky = still.fill(still.art(f"sky-{weather}", False), w, h)
    if night > 0:
        stops = sky_times.night_stops(night)
        y = (np.arange(h, dtype=np.float32) + 0.5) / horizon
        alpha = np.interp(np.clip(y, 0, 1), [p[0] for p in stops], [p[1] for p in stops])
        dark = still.fill(still.art(f"sky-{weather}", True), w, h)
        mask = Image.fromarray(np.round(np.repeat(alpha[:, None], w, axis=1) * 255).astype(np.uint8), "L")
        sky = Image.composite(dark, sky, mask)
    sky = sky_times.multiply(sky, sky_times.gradient(h, w, horizon, light["dawn"]), glow)
    # The hill's wash fills the band from the top of the ground (less 24 pt) to the bottom, in its own proportions.
    top = int((GROUND_Y * H - 24 - 60) * SCALE)
    band = h - top
    hill = sky_times.blend(still.fill(still.art("hill", False), w, band), still.fill(still.art("hill", True), w, band), night)
    hill = sky_times.multiply(hill, np.full((band, w, 3), sky_times.HILL_GLOW, np.float32), glow * sky_times.HILL_GLOW_SHARE)
    return light, np.asarray(sky.convert("RGB"), np.float32), np.asarray(hill.convert("RGB"), np.float32), top


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--min", type=float, default=4.5)
    parser.add_argument("--save", type=Path, help="write each composed picture here (PNG) for a look")
    args = parser.parse_args()
    worst: dict[str, tuple[float, str]] = {}
    failures = 0
    for weather in WEATHERS:
        for name, minute in LIGHTS.items():
            light, sky, hill, top = compose(weather, minute)
            night = light["night"]
            if args.save and name in ("noon", "17:54", "18:30", "18:48", "19:03", "22:00"):
                args.save.mkdir(parents=True, exist_ok=True)
                full = sky.copy()
                full[top:] = hill
                Image.fromarray(full.astype(np.uint8)).save(args.save / f"scene-{weather}-{name.replace(':', '')}.png")
            for kind, regions in REGIONS.items():
                source, offset = (sky, 0) if kind == "sky" else (hill, top)
                for region, (x0, y0, x1, y1) in regions.items():
                    zone = ZONE_OF[region]
                    day, chalk = (SKY_DAY, SKY_NIGHT) if kind == "sky" else (GROUND_DAY, GROUND_NIGHT)
                    inks, veil_color, strength = ink_for(zone, night, day, chalk)
                    box = source[y0 * SCALE - offset:y1 * SCALE - offset, x0 * SCALE:x1 * SCALE]
                    box = box * (1 - strength) + np.array(veil_color, np.float32) * strength
                    bg = luminance(box).ravel()
                    labels = ("name/value",) if region in FIRST_INK_ONLY else ("name/value", "note")
                    for index, label in enumerate(labels):
                        ink = luminance(np.array(inks[index], np.float32))
                        ratio = (np.maximum(bg, ink) + 0.05) / (np.minimum(bg, ink) + 0.05)
                        p5 = float(np.percentile(ratio, 5))
                        key = f"{kind}: {region} ({label})"
                        if key not in worst or p5 < worst[key][0]:
                            worst[key] = (p5, f"{weather}, {name}")
                        if p5 < args.min:
                            failures += 1
                            print(f"FAIL {key}: {p5:.2f}:1 on {weather} at {name} (night {night:.2f})")
    for key, (ratio, where) in sorted(worst.items()):
        print(f"{ratio:5.2f}:1  {key}  (least: {where})")
    print(f"check_scene_ink: {'all' if not failures else 'not all'} regions hold {args.min}:1 at the 5th percentile "
          f"({failures} failing combinations)")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
