#!/usr/bin/env python3
"""STAND-IN material for proving the ingest chain before any generated frame exists. Nothing here is AI-made: it is the
rig's own figure, dressed up with what a generated video will have, and every output says so.

    python3 -I tools/figure-frames/ingest/standin.py video SIT.json KIT_DIR OUT_DIR [--clips down,rest,up] [--bad]
    python3 -I tools/figure-frames/ingest/standin.py hard SIT.json OUT_DIR       # the matte's hard cases, with the truth

`video` writes `standin-<clip>.mp4` per clip: the figure alone on a white paper at 1080 x 1080 and 24 fps, H.264 4:2:0, with
a soft grey shadow under the feet, faint paper grain, a small corner watermark reading "占位：还不是 AI 画的", the figure
6 % larger than the blocking and shifted, and a deterministic one-pixel jitter per frame. The rest clip is 5 s (as the
model's loop will be). `--bad` also writes `standin-down-bad.mp4` with deliberate faults for the rulers: frames 18-19 with
the coat recoloured (a greener, paler yellow), frames 30-31 shifted 4 % of the height to the right and down, frames 42-43
blurred.

`--background blue|green` writes the clips on the operator's flat blue (#1040FF) or green instead of the paper
(`standin-<clip>-blue.mp4`), with the key's darker shadow.

`hard` writes still cases with the figure as drawn (`*-truth.png`, RGBA) for matte_cases.py: pale skin on white, a dark
shadow touching grey shoes, a seated figure's shadow under the seat; green and blue with spill and the key's shadow; blue
with a blue cast painted on the figure's outer rim; pale skin and a shadow under the shoes on blue.
"""
from __future__ import annotations

import argparse
import math
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import fflib  # noqa: E402
import rig  # noqa: E402

SIZE = 1080
FPS = 24
GROW = 1.06                  # the figure this much larger than the blocking's framing would put it
SHIFT = (37, -21)            # px, then the jitter
PAPER = (247, 245, 240)
LABEL = "占位：还不是 AI 画的"
FONT = "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc"
REST_SECONDS = 5.0
BLUE = (0x10, 0x40, 0xFF)    # the operator's prompt colour for the generations' background
GREEN = (0x00, 0xB1, 0x40)
SKIN = ("face", "hand_near", "hand_far", "neck")
SHOES = ("shoe_near", "shoe_far")
COAT = ("torso", "uarm_near", "farm_near", "uarm_far", "farm_far")


def paper(seed: int = 7) -> np.ndarray:
    """A white paper with faint grain: low-frequency blotches and fine noise (deterministic)."""
    rng = np.random.default_rng(seed)
    low = rng.normal(0, 1, (SIZE // 24 + 2, SIZE // 24 + 2)).astype(np.float32)
    low = np.asarray(Image.fromarray(low).resize((SIZE, SIZE), Image.BICUBIC), np.float32)
    fine = rng.normal(0, 1, (SIZE, SIZE)).astype(np.float32)
    g = 1.6 * low + 1.1 * fine
    base = np.array(PAPER, np.float32)[None, None, :]
    return np.clip(base + g[..., None] * np.array([1.0, 1.0, 0.9])[None, None, :], 0, 255) / 255.0


def soft_shadow(cx: float, ground_y: float, length: float, darkness: float, depth: float = 0.16) -> np.ndarray:
    """A soft ellipse of grey (multiply factor 1 - darkness at its middle) along the ground under the feet."""
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
    d = ((xx - cx) / (length / 2)) ** 2 + ((yy - ground_y) / (length * depth / 2)) ** 2
    s = np.exp(-2.2 * d)
    return 1 - darkness * s


def watermark(image: Image.Image) -> None:
    draw = ImageDraw.Draw(image)
    font = ImageFont.truetype(FONT, 26)
    text = LABEL + "  stand-in"
    w = draw.textlength(text, font=font)
    draw.text((SIZE - w - 24, SIZE - 52), text, fill=(150, 150, 150, 255), font=font)


def frame_geometry(kit: dict) -> tuple[float, tuple[float, float]]:
    """The video's px per PSD pixel and the origin: the kit's framing mapped to 1080 px, made 6 % larger and shifted."""
    k = SIZE / kit["canvas"][0]
    px = kit["px_per_psd"] * k * GROW
    origin = (kit["hip_x"] * k + SHIFT[0], kit["ground_y"] * k + SHIFT[1])
    return px, origin


def render_frame(picture, pose, px: float, origin, jitter=(0, 0), parts=None) -> Image.Image:
    reach = rig.rp.REACH_PT * px * rig.rp.BODY_UNITS / picture.layout.figure_height
    if parts is not None:
        pose = [p for p in pose if p["part"] in parts]
    o = (origin[0] + jitter[0], origin[1] + jitter[1])
    return picture.figure_light(rig.draw_figure(pose, (SIZE, SIZE), o, px, reach))


def compose(fig: Image.Image, ground: np.ndarray, shadow: np.ndarray | None) -> np.ndarray:
    base = ground.copy()
    if shadow is not None:
        base = base * shadow[..., None]
    f = fflib.rgba_array(fig)
    a = f[..., 3:]
    return base * (1 - a) + f[..., :3] * a


def feet_x(fig: Image.Image) -> tuple[float, float]:
    a = np.asarray(fig.getchannel("A")) > 128
    ys, xs = np.nonzero(a)
    low = ys >= ys.max() - 0.05 * (ys.max() - ys.min())
    return float(xs[low].mean()), float(xs.max() - xs.min())


def recolour_coat(img: np.ndarray, coat_mask: np.ndarray) -> np.ndarray:
    """A greener, paler yellow where the coat is (a fault on purpose)."""
    out = img.copy()
    m = coat_mask[..., None]
    shifted = np.stack([img[..., 0] * 0.86, np.minimum(img[..., 1] * 1.04, 1), np.minimum(img[..., 2] * 1.25 + 0.06, 1)], -1)
    return out * (1 - m) + shifted * m


def command_video(args) -> int:
    export = rig.load_export(args.poses)
    kit = fflib.load_kit(args.kit)
    picture = rig.screen_picture()
    px, origin = frame_geometry(kit)
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    ground = paper()
    if args.background != "white":
        key = np.array(BLUE if args.background == "blue" else GREEN, np.float32) / 255
        ground = key[None, None, :] * (0.97 + 0.03 * (ground - ground.mean()) / 0.01)
    rng = np.random.default_rng(11)
    clips = args.clips.split(",")
    made = {}
    for clip in clips + (["down-bad"] if args.bad else []):
        base = clip.split("-")[0]
        # the kit's span when it names one (the kit lane's spans differ from the export's phases), else the export's
        t0, t1 = (kit["clips"][base]["start"], kit["clips"][base]["end"]) if base in kit["clips"] else export["spans"][base]
        seconds = min(REST_SECONDS, t1 - t0) if base == "rest" else t1 - t0
        n = int(math.floor(min(seconds, args.seconds or 1e9) * FPS + 1e-6))
        with tempfile.TemporaryDirectory(dir=out) as tmp:
            tmp = Path(tmp)
            for k in range(n):
                t = t0 + k / FPS
                pose = rig.pose_at(export, t)
                jitter = tuple(int(v) for v in rng.integers(-1, 2, size=2))
                fig = render_frame(picture, pose, px, origin, jitter)
                fx, fw = feet_x(fig)
                shadow = soft_shadow(fx, origin[1] + jitter[1] + 2, max(fw, 0.3 * px * rig.rp.BODY_UNITS) * 1.1, 0.22)
                img = compose(fig, ground, shadow)
                if clip == "down-bad":
                    if k in (18, 19):
                        coat = render_frame(picture, pose, px, origin, jitter, parts=COAT)
                        img = recolour_coat(img, fflib.rgba_array(coat)[..., 3])
                    if k in (30, 31):
                        dx, dy = [int(0.04 * px * rig.rp.BODY_UNITS)] * 2
                        fig2 = render_frame(picture, pose, px, (origin[0] + dx, origin[1] + dy), jitter)
                        img = compose(fig2, ground, shadow)
                    if k in (42, 43):
                        img = fflib.rgba_array(fflib.to_image(img).filter(ImageFilter.GaussianBlur(2.5)))[..., :3]
                frame = fflib.to_image(img).convert("RGBA")
                watermark(frame)
                fflib.save_png(frame.convert("RGB"), tmp / f"{k:04d}.png", level=1)
            name = f"standin-{clip}{'' if args.background == 'white' else '-' + args.background}.mp4"
            fflib.write_video(tmp, "%04d.png", FPS, out / name)
        made[clip] = dict(file=name, frames=n, seconds=round(n / FPS, 4), blockingStart=round(t0, 4))
        print(f"stand-in {clip}: {n} frames at {FPS} fps -> {out / name}")
    fflib.write_json(dict(
        standIn=True, label=LABEL,
        note="STAND-IN, not AI-made: the rig's own figure on white paper with a soft shadow, grain, a watermark, made 6 % "
             "larger and shifted, one-pixel jitter. Written by tools/figure-frames/ingest/standin.py.",
        size=[SIZE, SIZE], fps=FPS, background=args.background, grow=GROW, shift=list(SHIFT), kit=str(Path(args.kit).name),
        faults=dict(recoloured=[18, 19], shifted=[30, 31], blurred=[42, 43]) if args.bad else None,
        clips=made), out / "standin.json")
    return 0


# -- hard cases for the matte ---------------------------------------------------------------------------------------------

def command_hard(args) -> int:
    export = rig.load_export(args.poses)
    picture = rig.screen_picture()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    px = 0.6
    origin = (520.0, 900.0)
    t_stand = export["spans"]["down"][0] + 0.2
    t_sit = (export["spans"]["rest"][0] + export["spans"]["rest"][1]) / 2
    cases = {}

    def save(name, img, fig, notes):
        frame = fflib.to_image(img).convert("RGBA")
        watermark(frame)
        fflib.save_png(frame.convert("RGB"), out / f"{name}.png")
        fflib.save_png(fig, out / f"{name}-truth.png")           # the figure as drawn: its alpha and its own colours
        cases[name] = notes

    def keyed(name, fig, key_rgb, shadow, notes, spill=0.25, cast=0.0):
        """The figure on a flat key colour with faint paper texture, the key's darker shadow, its outer edge pixels mixed
        with the key (spill), and with `cast` its opaque outer rim (2 px) tinted with the key as a model may paint it."""
        key = np.array(key_rgb, np.float32) / 255
        base = key[None, None, :] * (0.97 + 0.03 * (ground - ground.mean()) / 0.01)
        f = fflib.rgba_array(fig)
        a = f[..., 3:]
        outside = fflib.dilate(fflib.flood(a[..., 0] < 0.02, fflib.border(a.shape[:2])), 2)[..., None]
        edge = (a > 0) & (a < 1) & outside
        colour = f[..., :3] * (1 - spill * edge) + key * spill * edge
        if cast:
            rim = (fflib.dilate(fflib.flood(a[..., 0] < 0.5, fflib.border(a.shape[:2])), 2)[..., None] & (a >= 1))
            colour = colour * (1 - cast * rim) + key * cast * rim
        img = np.clip(base * shadow[..., None], 0, 1) * (1 - a) + colour * a
        save(name, img, fig, notes)

    ground = paper(3)
    for name, t in (("stand", t_stand), ("sit", t_sit)):
        pose = rig.pose_at(export, t)
        fig = render_frame(picture, pose, px, origin)
        fx, fw = feet_x(fig)
        if name == "stand":
            # pale skin: the skin's light pixels 60 % of the way to white with the dark outline kept as painted; and an
            # extreme case, 85 % of the way to white with the outline paled too (a model that drops the outline)
            skin = fflib.rgba_array(render_frame(picture, pose, px, origin, parts=SKIN))[..., 3]
            for case, share, outline in (("pale-skin", 0.4, True), ("pale-skin-no-outline", 0.15, False)):
                f = fflib.rgba_array(fig)
                light = f[..., :3].mean(axis=2) > 0.55 if outline else np.ones(skin.shape, bool)
                pale = 1 - (1 - f[..., :3]) * share
                m = (skin * light)[..., None]
                f[..., :3] = f[..., :3] * (1 - m) + pale * m
                pale_fig = fflib.to_image(f)
                if outline:
                    pale_fig_kept = pale_fig
                save(case, compose(pale_fig, ground, soft_shadow(fx, origin[1] + 2, fw * 1.1, 0.18)), pale_fig,
                     f"skin (face, hands, neck) {round((1 - share) * 100)} % of the way to white, "
                     + ("the dark outline kept" if outline else "the outline paled too"))
            # a dark shadow that touches and runs under grey shoes
            shoes = fflib.rgba_array(render_frame(picture, pose, px, origin, parts=SHOES))[..., 3]
            save("shadow-on-shoes", compose(fig, ground, soft_shadow(fx, origin[1] - 6, fw * 1.6, 0.42, depth=0.22)), fig,
                 "a dark (42 %) shadow centred 6 px above the soles, so it runs under and round the grey shoes")
            np.save(out / "shadow-on-shoes-shoes.npy", (shoes > 0.5))
            np.save(out / "pale-skin-skin.npy", (skin > 0.5))
            np.save(out / "pale-skin-no-outline-skin.npy", (skin > 0.5))
            # keyed backgrounds: green (#00B140) and the operator's blue (#1040FF), each with its darker shadow and spill
            keyed("green", fig, GREEN, soft_shadow(fx, origin[1] + 2, fw * 1.1, 0.35),
                  "the figure on #00B140 with a darker green shadow; edge pixels 25 % green (spill)")
            keyed("blue", fig, BLUE, soft_shadow(fx, origin[1] + 2, fw * 1.1, 0.35),
                  "the figure on #1040FF with paper texture, a darker blue shadow; edge pixels 25 % blue (spill)")
            keyed("blue-cast", fig, BLUE, soft_shadow(fx, origin[1] + 2, fw * 1.1, 0.35),
                  "as blue, and the opaque outer 2 px of the figure (the coat's edge among them) tinted 30 % blue",
                  cast=0.3)
            keyed("blue-pale-skin", pale_fig_kept, BLUE, soft_shadow(fx, origin[1] + 2, fw * 1.1, 0.35),
                  "skin 60 % of the way to white (outline kept) on #1040FF with spill")
            keyed("blue-shadow-on-shoes", fig, BLUE, soft_shadow(fx, origin[1] - 6, fw * 1.6, 0.42, depth=0.22),
                  "a dark (42 %) blue shadow running under and round the grey shoes, on #1040FF")
            for case in ("blue-pale-skin",):
                np.save(out / f"{case}-skin.npy", (skin > 0.5))
            np.save(out / "blue-shadow-on-shoes-shoes.npy", (shoes > 0.5))
        else:
            save("sit-shadow", compose(fig, ground, soft_shadow(fx - 10, origin[1] + 1, fw * 1.15, 0.30)), fig,
                 "the seated figure with a 30 % shadow under the seat and feet")
    fflib.write_json(dict(standIn=True, label=LABEL, cases=cases), out / "hard.json")
    print(f"hard cases: {', '.join(cases)} -> {out}")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sub = parser.add_subparsers(dest="command", required=True)
    v = sub.add_parser("video")
    v.add_argument("poses", type=Path)
    v.add_argument("kit", type=Path)
    v.add_argument("out", type=Path)
    v.add_argument("--clips", default="down,rest,up")
    v.add_argument("--bad", action="store_true")
    v.add_argument("--background", choices=["white", "blue", "green"], default="white",
                   help="the paper, or the operator's flat blue (#1040FF) or green (#00B140) with faint texture")
    v.add_argument("--seconds", type=float, help="at most this long a clip (the self-test's short stand-in)")
    h = sub.add_parser("hard")
    h.add_argument("poses", type=Path)
    h.add_argument("out", type=Path)
    args = parser.parse_args()
    return command_video(args) if args.command == "video" else command_hard(args)


if __name__ == "__main__":
    sys.exit(main())
