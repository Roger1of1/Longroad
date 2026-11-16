#!/usr/bin/env python3
"""Assembles the prototype page's files: the rig's assets, the ingested clips, their rulers, and the notes.

    python3 -I tools/figure-frames/ingest/build_page.py --rig RIG_DIR (--clip DOWN_DIR --clip REST_DIR --clip UP_DIR | --keys KEYS_DIR) \\
        [--turnaround SHEET.png] [--out docs/specs/ui-mocks/figure-frames]

RIG_DIR is rig.py page's output; each clip directory is ingest.py's (clip.json, atlas-0.png, rulers.json); --keys
is keys_clip.py's output (key drawings held pose to pose; the page then plays those instead of clips). Writes into
--out: backdrop.jpg, rig-N.webp, shadow-N.webp, drawn-<clip>.webp (the atlas, re-encoded like the rig's so both sides lose
the same), data.js (window.FIGURE_FRAMES: the rig's cells, each clip's cells, anchor and fps, the rulers' words and
numbers) and notes.js from notes.json (the list "看得出是生成的地方", which the lead edits; notes.json is created empty if
missing and never overwritten). index.html is hand-written and not touched. Files are plain scripts and images, so the
page works opened from disk and published with its files beside it.
"""
from __future__ import annotations

import argparse
import json
import shutil
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import fflib  # noqa: E402
import rig as rigmod  # noqa: E402

DEFAULT_OUT = fflib.ROOT / "docs" / "specs" / "ui-mocks" / "figure-frames"
STAND_IN_LABEL = "占位：还不是 AI 画的"
EMPTY_NOTES = dict(
    note="The lead edits this list after looking at real generated frames; build_page.py copies it into notes.js.",
    items=[],
)


def plan(rig: dict, clips: dict) -> list:
    """Which clip plays when, in the action's seconds: down from the start until its last drawing, up from its first
    drawing to the end, the rest looping in between (the kit's clips overlap the rig's phases: its down runs a second into
    the settled seat, its up starts a second before the rise). `start` is the action time of the clip's frame 0; down and
    up hold their first and last drawings outside their own time. Without a clip, the rig's phase spans."""
    t0, end = rig["actionStart"], rig["duration"]

    def own(name):
        c = clips.get(name)
        if not c or c.get("blockingStart") is None:
            return None
        start = c["blockingStart"] + c.get("offset", 0.0) - t0
        return start, start + c["frameCount"] / c["fps"]

    down, up = own("down"), own("up")
    down_end = min(down[1], end) if down else rig["spans"]["down"][1]
    up_start = max(up[0], down_end) if up else max(rig["spans"]["up"][0], down_end)
    return [
        dict(clip="down", start=round(down[0] if down else 0.0, 4), until=round(down_end, 4), mode="once"),
        dict(clip="rest", start=round(down_end, 4), until=round(up_start, 4), mode="loop"),
        dict(clip="up", start=round(up[0] if up else up_start, 4), until=round(end, 4), mode="once"),
    ]


KEY_ZH = {"stand": "站着", "look-down": "低头看", "hips-back": "屁股往后", "crouch": "蹲下", "land": "坐到地上",
          "seat": "坐好", "press": "手撑地", "hips-up": "屁股抬起", "nearly-up": "快站起来", "standing": "站直"}
GARMENT_ZH = dict(coat="外套", scarf="围巾", hair="头发", skin="皮肤", trousers="裤子", shoes="鞋")


def colour_words(de: float) -> str:
    return "看不出" if de < 2 else "小" if de < 4 else "稍有" if de < 6 else "明显" if de < 10 else "很大"


def key_words(k: dict) -> str:
    """One key's rulers in a line of plain Chinese."""
    r = k["rulers"]
    text = f"{k['tag']} {KEY_ZH.get(k['name'], k['name'])}：姿势与底稿重合 {round((r['iou'] or 0) * 100)}%"
    if r.get("colourWorst") is not None:
        g = GARMENT_ZH.get(r.get("colourWorstGarment"), "")
        text += f"，颜色偏差{colour_words(r['colourWorst'])}（最大在{g}，{r['colourWorst']:.1f}）"
    if r.get("contactPt") is not None:
        text += "，贴地" if abs(r["contactPt"]) <= 1 else f"，离地 {abs(r['contactPt']):.1f} 点"
    jump = k.get("jumpFromPrevious") or {}
    if abs(jump.get("headSize", 0)) >= 0.05:
        text += f"；比上一张{'大' if jump['headSize'] > 0 else '小'}了约 {abs(round(jump['headSize'] * 100))}%"
    if abs(jump.get("feetPt", 0)) >= 1.0:
        text += f"；脚的位置跳了 {abs(jump['feetPt']):.1f} 点"
    return text


def keys_data(folder: Path, out: Path) -> dict:
    """keys_clip.py's output for the page: the atlas re-encoded like the rig's, each key's time in the action, the pair
    images for looking at large, and each key's rulers in plain words."""
    doc = json.loads((folder / "keys.json").read_text())
    sheets = []
    for i, sheet in enumerate(doc["sheets"]):
        name = f"drawn-keys-{i}.webp"
        rigmod.save_webp(Image.open(folder / sheet).convert("RGBA"), out / name)
        sheets.append(name)
    keys = []
    for k in doc["keys"]:
        pair = f"key-{k['tag']}.jpg"
        shutil.copyfile(folder / "pairs" / f"{k['tag']}.jpg", out / pair)
        keys.append(dict(tag=k["tag"], name=k["name"], nameZh=KEY_ZH.get(k["name"], k["name"]), t=k["t"],
                         frame=k["atlas"], pair=pair, words=key_words(k), source=k["source"],
                         jump=k.get("jumpFromPrevious")))
    return dict(pxPerPoint=doc["pxPerPoint"], anchor=doc["anchor"], cell=doc["cell"], sheets=sheets, keys=keys,
                skipped=[dict(tag=f"K{s['index']:02d}", nameZh=KEY_ZH.get(s["name"], s["name"])) for s in doc["skipped"]])


def js(name: str, data) -> str:
    return f"window.{name} = " + json.dumps(data, ensure_ascii=False, separators=(",", ":")) + ";\n"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--rig", type=Path, required=True)
    parser.add_argument("--clip", type=Path, action="append", default=[])
    parser.add_argument("--keys", type=Path, help="keys_clip.py's output: key drawings played pose to pose")
    parser.add_argument("--turnaround", type=Path)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    args = parser.parse_args()
    out = args.out
    out.mkdir(parents=True, exist_ok=True)
    for old in (list(out.glob("rig-*.webp")) + list(out.glob("shadow-*.webp")) + list(out.glob("drawn-*.webp"))
                + list(out.glob("key-K*.jpg"))):
        old.unlink()
    rig = json.loads((args.rig / "rig.json").read_text())
    for name in ["backdrop.jpg"] + rig["sheets"] + rig["shadowSheets"]:
        shutil.copyfile(args.rig / name, out / name)
    clips = {}
    stand_in = False
    for folder in args.clip:
        clip = json.loads((folder / "clip.json").read_text())
        rulers = json.loads((folder / "rulers.json").read_text()) if (folder / "rulers.json").exists() else None
        sheets = []
        for i, sheet in enumerate(clip["atlas"]["sheets"]):
            name = f"drawn-{clip['clip']}-{i}.webp"
            rigmod.save_webp(Image.open(folder / sheet).convert("RGBA"), out / name)
            sheets.append(name)
        stand_in = stand_in or bool(clip.get("standIn"))
        clips[clip["clip"]] = dict(
            standIn=bool(clip.get("standIn")), fps=clip["fps"], frameCount=clip["frameCount"], pxPerPoint=clip["pxPerPoint"],
            cell=clip["cell"], anchor=clip["anchor"], sheets=sheets, frames=clip["atlas"]["frames"],
            offset=clip["blocking"].get("offsetSeconds", 0.0), blockingStart=clip["blocking"].get("start"), source=clip["source"].get("file") or clip["source"].get("folder"),
            registration=clip["registration"]["mode"],
            rulers=None if rulers is None else dict(words=rulers["words"], summary={
                k: v for k, v in rulers["summary"].items() if k not in ("flagged", "meanIouAtOffsets")},
                thresholdsNote=rulers["thresholdsNote"]))
    segments = plan(rig, clips)
    keys = keys_data(args.keys, out) if args.keys else None
    turnaround = None
    for old in out.glob("turnaround.*"):
        old.unlink()
    if args.turnaround:
        turnaround = "turnaround" + args.turnaround.suffix.lower()
        shutil.copyfile(args.turnaround, out / turnaround)
    data = dict(
        standIn=stand_in, label=STAND_IN_LABEL if stand_in else None,
        rig=dict(screen=rig["screen"], scale=rig["scale"], shadowScale=rig["shadowScale"], fps=rig["fps"], origin=rig["origin"],
                 figureHeight=rig["figureHeight"], duration=rig["duration"], actionStart=rig["actionStart"], spans=rig["spans"], phases=rig["phases"],
                 sheets=rig["sheets"], shadowSheets=rig["shadowSheets"],
                 frames=[[f["rig"], f["shadow"]] for f in rig["frames"]], source=rig["source"]),
        clips=clips, segments=segments, keys=keys, turnaround=turnaround)
    (out / "data.js").write_text("// Written by tools/figure-frames/ingest/build_page.py; do not edit.\n" + js("FIGURE_FRAMES", data))
    notes_path = out / "notes.json"
    if not notes_path.exists():
        fflib.write_json(EMPTY_NOTES, notes_path)
    notes = json.loads(notes_path.read_text())
    (out / "notes.js").write_text("// Written by tools/figure-frames/ingest/build_page.py from notes.json; edit notes.json.\n"
                                  + js("FIGURE_FRAMES_NOTES", notes))
    print(f"page assets: rig {len(rig['frames'])} frames, clips {', '.join(clips) or 'none'}, "
          f"keys {len(keys['keys']) if keys else 0}"
          f"{' (STAND-IN)' if stand_in else ''} -> {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
