#!/usr/bin/env python3
"""The page's comparison as an mp4 to send as a file: 骨架版 (the rig, 30 fps) beside the drawn side (a clip's frames, or
key drawings held pose to pose, each drawing held), on Home's backdrop, through the whole action once, at 30 fps.

    python3 -I tools/figure-frames/ingest/make_video.py OUT.mp4 [--page docs/specs/ui-mocks/figure-frames] [--close]
        [--loops 1] [--scale 1.25]

Reads the page's own files (data.js and the images build_page.py wrote), so the video shows exactly what the page shows.
Default: both whole phone screens at 1.25 px per point; `--close`: the figure's region at 2 px per point. While the right
side is a stand-in every frame carries the label "占位：还不是 AI 画的" in a band under the pictures.
"""
from __future__ import annotations

import argparse
import json
import math
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import fflib  # noqa: E402

FONT = "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc"
FPS = 30
CLIP_ZH = dict(down="坐下", rest="坐着休息", up="站起来")
KEY_ZH = {"stand": "站着", "look-down": "低头看", "hips-back": "屁股往后", "crouch": "蹲下", "land": "坐到地上",
          "seat": "坐好", "press": "手撑地", "hips-up": "屁股抬起", "nearly-up": "快站起来", "standing": "站直"}


def load_data(page: Path) -> dict:
    text = (page / "data.js").read_text()
    return json.loads(text[text.index("=") + 1:].strip().rstrip(";"))


def drawn_at(D: dict, t: float):
    """The page's drawnAt: key drawings held pose to pose (the last key at or before t, the first before it); else
    build_page.py's plan says which clip plays when; down and up hold their ends, the rest loops."""
    if D.get("keys"):
        at = t + D["rig"]["actionStart"]
        k = 0
        for n, key in enumerate(D["keys"]["keys"]):
            if key["t"] <= at + 1e-9:
                k = n
        return "keys", D["keys"], k
    seg = D["segments"][-1]
    for s in D["segments"]:
        if t < s["until"] - 1e-9:
            seg = s
            break
    clip = D["clips"].get(seg["clip"])
    if not clip:
        return seg["clip"], None, None
    k = math.floor((t - seg["start"]) * clip["fps"] + 1e-6)
    k = k % clip["frameCount"] if seg["mode"] == "loop" else max(0, min(clip["frameCount"] - 1, k))
    return seg["clip"], clip, k


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("out", type=Path)
    parser.add_argument("--page", type=Path, default=fflib.ROOT / "docs" / "specs" / "ui-mocks" / "figure-frames")
    parser.add_argument("--close", action="store_true")
    parser.add_argument("--loops", type=int, default=1)
    parser.add_argument("--scale", type=float)
    args = parser.parse_args()
    D = load_data(args.page)
    R = D["rig"]
    k = args.scale or (2.0 if args.close else 1.25)
    sw, sh = R["screen"]
    backdrop = Image.open(args.page / "backdrop.jpg").convert("RGB").resize((round(sw * k), round(sh * k)), Image.LANCZOS)
    rig = [Image.open(args.page / s).convert("RGBA") for s in R["sheets"]]
    shadow = [Image.open(args.page / s).convert("RGB") for s in R["shadowSheets"]]
    drawn = {n: [Image.open(args.page / s).convert("RGBA") for s in c["sheets"]] for n, c in D["clips"].items()}
    if D.get("keys"):
        drawn["keys"] = [Image.open(args.page / s).convert("RGBA") for s in D["keys"]["sheets"]]
    ox, oy = R["origin"]
    if args.close:
        H = R["figureHeight"]
        view = (ox - 0.75 * H, oy - 1.2 * H, ox + 0.75 * H, oy + 0.25 * H)
    else:
        view = (0, 0, sw, sh)
    vw, vh = round((view[2] - view[0]) * k), round((view[3] - view[1]) * k)
    title_h = round(44 * max(1.0, k / 1.25))
    font = ImageFont.truetype(FONT, round(26 * max(1.0, k / 1.25)))
    small = ImageFont.truetype(FONT, round(18 * max(1.0, k / 1.25)))
    gap = 12
    footer = round(48 * max(1.0, k / 1.25)) if D.get("standIn") else 0   # the stand-in's label, under the pictures
    W, Hh = 2 * vw + gap, vh + title_h + footer
    W += W % 2
    Hh += Hh % 2

    def place(img, cell, x_pt, y_pt, src_scale):
        x, y, w, h = cell
        piece = img.crop((x, y, x + w, y + h)).resize((max(1, round(w / src_scale * k)), max(1, round(h / src_scale * k))),
                                                      Image.LANCZOS)
        return piece, (round(x_pt * k), round(y_pt * k))

    def base(i):
        pic = backdrop.copy()
        s = R["frames"][i][1]
        piece, pos = place(shadow[s[0]], s[1:5], s[5], s[6], R["shadowScale"])
        region = pic.crop((pos[0], pos[1], pos[0] + piece.width, pos[1] + piece.height))
        pic.paste(ImageChops.multiply(region, piece), pos)
        return pic.convert("RGBA")

    n = round(R["duration"] * FPS) * args.loops
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        for f in range(n):
            t = (f / FPS) % R["duration"]
            i = min(len(R["frames"]) - 1, math.floor(t * R["fps"] + 1e-6))
            left = base(i)
            c = R["frames"][i][0]
            piece, pos = place(rig[c[0]], c[1:5], c[5], c[6], R["scale"])
            left.alpha_composite(piece, pos)
            right = base(i)
            name, clip, kk = drawn_at(D, t)
            if clip is not None:
                a = clip["keys"][kk]["frame"] if name == "keys" else clip["frames"][kk]
                ppp = clip["pxPerPoint"]
                x0, y0 = ox - clip["anchor"][0] / ppp, oy - clip["anchor"][1] / ppp
                piece, pos = place(drawn[name][a[0]], a[1:5], x0 + a[5] / ppp, y0 + a[6] / ppp, ppp)
                right.alpha_composite(piece, pos)
            box = tuple(round(v * k) for v in view)
            frame = Image.new("RGB", (W, Hh), (246, 242, 234))
            frame.paste(left.convert("RGB").crop(box), (0, title_h))
            frame.paste(right.convert("RGB").crop(box), (vw + gap, title_h))
            draw = ImageDraw.Draw(frame)
            draw.text((10, 6), "骨架版（每秒 30 帧）", fill=(47, 38, 32), font=font)
            if name == "keys":
                title = f"AI 关键帧（{len(clip['keys'])} 张，没有中间帧）"
                key = clip["keys"][kk]
                where = f"{key['tag']} {KEY_ZH.get(key['name'], key['name'])}  {t:4.1f} 秒"
            else:
                title = f"逐帧版（每秒 {clip['fps'] if clip else 12:g} 张画）"
                where = f"{CLIP_ZH[name]}  {t:4.1f} 秒"
            tf = font
            while draw.textlength(title, font=tf) > vw - 20 and tf.size > 12:
                tf = ImageFont.truetype(FONT, tf.size - 2)
            draw.text((vw + gap + 10, 6 + (font.size - tf.size) // 2), title, fill=(47, 38, 32), font=tf)
            draw.text((vw + gap + 10, title_h + 8), where, fill=(90, 70, 55), font=small)
            if clip is None:
                draw.text((vw + gap + 10, title_h + 40), "这一段还没有画", fill=(150, 40, 20), font=font)
            if D.get("standIn"):
                label = D["label"] + "（右边）"
                tw = draw.textlength(label, font=font)
                draw.rectangle((0, title_h + vh, W, Hh), fill=(255, 233, 199))
                draw.text(((W - tw) / 2, title_h + vh + (footer - font.size) / 2 - 2), label, fill=(138, 46, 18), font=font)
            frame.save(tmp / f"{f:05d}.png")
        fflib.write_video(tmp, "%05d.png", FPS, args.out, crf=20)
    print(f"make_video: {n} frames at {FPS} fps, {W} x {Hh} -> {args.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
