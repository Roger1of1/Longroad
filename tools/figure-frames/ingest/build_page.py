#!/usr/bin/env python3
"""Assembles the prototype page's files: the rig's assets, the ingested clips, their rulers, and the notes.

    python3 -I tools/figure-frames/ingest/build_page.py --rig RIG_DIR --clip DOWN_DIR --clip REST_DIR --clip UP_DIR \\
        [--turnaround SHEET.png] [--out docs/specs/ui-mocks/figure-frames]

RIG_DIR is rig.py page's output; each clip directory is ingest.py's (clip.json, atlas-0.png, rulers.json). Writes into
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


def js(name: str, data) -> str:
    return f"window.{name} = " + json.dumps(data, ensure_ascii=False, separators=(",", ":")) + ";\n"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--rig", type=Path, required=True)
    parser.add_argument("--clip", type=Path, action="append", default=[])
    parser.add_argument("--turnaround", type=Path)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    args = parser.parse_args()
    out = args.out
    out.mkdir(parents=True, exist_ok=True)
    for old in list(out.glob("rig-*.webp")) + list(out.glob("shadow-*.webp")) + list(out.glob("drawn-*.webp")):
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
    turnaround = None
    for old in out.glob("turnaround.*"):
        old.unlink()
    if args.turnaround:
        turnaround = "turnaround" + args.turnaround.suffix.lower()
        shutil.copyfile(args.turnaround, out / turnaround)
    data = dict(
        standIn=stand_in, label="占位：还不是 AI 画的",
        rig=dict(screen=rig["screen"], scale=rig["scale"], shadowScale=rig["shadowScale"], fps=rig["fps"], origin=rig["origin"],
                 figureHeight=rig["figureHeight"], duration=rig["duration"], actionStart=rig["actionStart"], spans=rig["spans"], phases=rig["phases"],
                 sheets=rig["sheets"], shadowSheets=rig["shadowSheets"],
                 frames=[[f["rig"], f["shadow"]] for f in rig["frames"]], source=rig["source"]),
        clips=clips, segments=segments, turnaround=turnaround)
    (out / "data.js").write_text("// Written by tools/figure-frames/ingest/build_page.py; do not edit.\n" + js("FIGURE_FRAMES", data))
    notes_path = out / "notes.json"
    if not notes_path.exists():
        fflib.write_json(EMPTY_NOTES, notes_path)
    notes = json.loads(notes_path.read_text())
    (out / "notes.js").write_text("// Written by tools/figure-frames/ingest/build_page.py from notes.json; edit notes.json.\n"
                                  + js("FIGURE_FRAMES_NOTES", notes))
    print(f"page assets: rig {len(rig['frames'])} frames, clips {', '.join(clips) or 'none'}"
          f"{' (STAND-IN)' if stand_in else ''} -> {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
