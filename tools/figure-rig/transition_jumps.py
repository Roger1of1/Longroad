#!/usr/bin/env python3
"""How smoothly the figure changes posture: the frame-to-frame jumps in an `app-probe export-home` file.

Usage (run with -I; standard library only):
    tools/figure-rig/app-probe/run.sh export-home /tmp/a.json walking:4,resting:12,walking:6 --slope gentle
    python3 -I tools/figure-rig/transition_jumps.py /tmp/a.json [--limit 12] [--json]

For every frame with a pose, each drawn part is reduced to one point (the centre of its first strip's source rectangle, carried
through the strip's transform, in the PSD's pixels; Home draws about 0.095 pt per pixel) and the frame's jump is the largest
distance any part's point moved since the previous frame. A part that appears or disappears (a hidden part) is skipped. The report
lists, for each posture change in the file's script:

  * the change's time, and from what to what;
  * the clips that played after it (a stop, a stand, the sit down) with the time each started, from the file's `clips`;
  * the largest jump in the window from the change to `--window` seconds after the hold began (and the frame it falls in);
  * the standing time: how long the figure's parts stayed within `--still` px per frame of rest (a stand) before the next move.

It reads files only; the figure's own checks are the tests (`GroundSitTests`, the pose source's posture tests).
"""
from __future__ import annotations

import argparse
import json
import math
import sys

PX_TO_PT = 0.095


def points(pose: list[dict]) -> dict[str, tuple[float, float]]:
    out: dict[str, tuple[float, float]] = {}
    for part in pose:
        strips = part.get("strips") or []
        if not strips:
            continue
        sx, sy, sw, sh, a, b, c, d, tx, ty = strips[0]
        x, y = sx + sw / 2, sy + sh / 2
        out[part["part"]] = (a * x + c * y + tx, b * x + d * y + ty)
    return out


LOWER = ("shoe_", "shin_", "thigh_", "torso")


def frame_jumps(frames: list[dict]) -> list[tuple[float, float, str, float]]:
    """(time, largest jump in px since the previous frame with a pose, the part that moved most, the largest jump of the legs
    and the torso alone: scarf, hair and arms breathe and sway while the figure stands)."""
    jumps: list[tuple[float, float, str, float]] = []
    previous: dict[str, tuple[float, float]] | None = None
    last_t = -math.inf
    for frame in frames:
        if "pose" not in frame or frame["t"] - last_t > 0.5:
            previous = None   # no pose, or a gap in the frames (the picture was out of sight)
        last_t = frame["t"]
        if "pose" not in frame:
            continue
        now = points(frame["pose"])
        if previous is not None:
            worst, who, lower = 0.0, "", 0.0
            for name, (x, y) in now.items():
                if name in previous:
                    gap = math.hypot(x - previous[name][0], y - previous[name][1])
                    if gap > worst:
                        worst, who = gap, name
                    if name.startswith(LOWER):
                        lower = max(lower, gap)
            jumps.append((frame["t"], worst, who, lower))
        previous = now
    return jumps


def changes(frames: list[dict]) -> list[tuple[int, str, str]]:
    found: list[tuple[int, str, str]] = []
    for k in range(1, len(frames)):
        if frames[k]["posture"] != frames[k - 1]["posture"]:
            found.append((k, frames[k - 1]["posture"], frames[k]["posture"]))
    return found


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("file")
    parser.add_argument("--window", type=float, default=8.0, help="seconds after a change to look at (default 8)")
    parser.add_argument("--still", type=float, default=0.6, help="px a frame below which the figure counts as standing (default 0.6)")
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args()
    doc = json.load(open(args.file))
    frames = doc["frames"]
    jumps = {round(t, 4): (j, who, low) for t, j, who, low in frame_jumps(frames)}
    report = []
    for k, old, new in changes(frames):
        t0 = frames[k]["t"]
        window = [f for f in frames[k:] if f["t"] - t0 <= args.window and f["posture"] == new]
        starts: list[tuple[float, str]] = []
        seen: list[str] = []
        for f in window:
            for clip in f.get("clips", []):
                if clip not in seen:
                    starts.append((round(f["t"] - t0, 2), clip))
            seen = f.get("clips", [])
        worst = max(((jumps.get(round(f["t"], 4), (0.0, "", 0.0))[0], f["t"] - t0, jumps.get(round(f["t"], 4), (0.0, "", 0.0))[1]) for f in window),
                    default=(0.0, 0.0, ""))
        # Standing: the longest run of frames after the change in which no part moved more than --still px.
        best = run = 0
        for f in window:
            j = jumps.get(round(f["t"], 4), (math.inf, "", math.inf))[2]
            run = run + 1 if j <= args.still else 0
            best = max(best, run)
        fps = doc.get("fps", 30)
        # What the postures themselves do frame to frame: the largest jump in the 3 s before the change, and in the last 3 s of
        # the window (a walk's swing foot moves a lot; a change is a seam only when it moves more than they do).
        before = [jumps[round(f["t"], 4)][0] for f in frames[max(0, k - 3 * int(fps)):k] if round(f["t"], 4) in jumps]
        after = [jumps[round(f["t"], 4)][0] for f in window[-3 * int(fps):] if round(f["t"], 4) in jumps]
        report.append({"before_px": round(max(before, default=0.0), 2), "after_px": round(max(after, default=0.0), 2),
            "change": f"{old} -> {new}", "at": t0, "clips": starts, "largest_jump_px": round(worst[0], 2),
            "largest_jump_pt": round(worst[0] * PX_TO_PT, 2), "largest_jump_at_s_after": round(worst[1], 2), "part": worst[2],
            "longest_still_s": round(best / fps, 2),
        })
    if args.json:
        json.dump(report, sys.stdout, indent=1)
    else:
        for r in report:
            print(f"{r['change']} at {r['at']:.2f} s: largest jump {r['largest_jump_px']} px ({r['largest_jump_pt']} pt, {r['part']}) at "
                  f"+{r['largest_jump_at_s_after']} s (the postures' own: {r['before_px']} / {r['after_px']} px); longest still {r['longest_still_s']} s; clips {r['clips']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
