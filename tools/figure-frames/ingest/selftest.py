#!/usr/bin/env python3
"""Self-test of the ingest chain on a short STAND-IN: blocking kit, stand-in video, ingest, rulers, twice.

    python3 -I tools/figure-frames/ingest/selftest.py [--poses SIT.json] [--work DIR] [--keep]

Without --poses it runs the app probe's export (tools/figure-rig/app-probe/run.sh export-home ... walking:3,resting:12,
walking:8 --slope flat --fps 30; needs Swift on PATH, and the first build takes minutes; FIGURE_PROBE_DIR is passed on).
Then, on the first two seconds of the lowering: a stand-in kit (rig.py kit), a stand-in video and a faulty one
(standin.py video --bad), ingest and rulers on both, and checks:

- the stand-in's pose overlap is high (median IoU >= 0.95) and none of its frames is flagged for pose, colour or contact;
- the faulty clip's recoloured frame is flagged for colour, its shifted frame for pose or contact, its blurred frame for
  edges, and the frames next to them are not;
- the registration found the stand-in's 6 % enlargement (scale within 1 % of 1 / 1.06 in kit pixels per source pixel,
  after the source's own framing);
- ingest and rulers run twice give identical files (hashes).
"""
from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import fflib  # noqa: E402

PY = [sys.executable, "-I"]
SECONDS = 2.0


def run(*args):
    out = subprocess.run([*PY, *map(str, args)], check=True, capture_output=True, text=True)
    return out.stdout.strip()


def hashes(folder: Path) -> dict:
    return {str(p.relative_to(folder)): fflib.sha256(p) for p in sorted(folder.rglob("*")) if p.is_file()}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--poses", type=Path)
    parser.add_argument("--work", type=Path)
    parser.add_argument("--keep", action="store_true")
    args = parser.parse_args()
    work = args.work or Path(tempfile.mkdtemp(prefix="figure-frames-selftest-"))
    work.mkdir(parents=True, exist_ok=True)
    failures = []

    def check(ok, what):
        print(("ok    " if ok else "FAIL  ") + what)
        if not ok:
            failures.append(what)

    poses = args.poses
    if poses is None:
        poses = work / "sit.json"
        env = dict(os.environ)
        subprocess.run([str(fflib.ROOT / "tools/figure-rig/app-probe/run.sh"), "export-home", str(poses),
                        "walking:3,resting:12,walking:8", "--slope", "flat", "--fps", "30"], check=True, env=env)
    kit = work / "kit"
    print(run(HERE / "rig.py", "kit", poses, kit, "--clips", "down", "--seconds", SECONDS + 0.2))
    vids = work / "standin"
    print(run(HERE / "standin.py", "video", poses, kit, vids, "--clips", "down", "--bad", "--seconds", SECONDS))
    results = {}
    for name in ("down", "down-bad"):
        for attempt in (1, 2):
            out = work / f"{name}-{attempt}"
            print(run(HERE / "ingest.py", "--kit", kit, "--clip", "down", "--video", vids / f"standin-{name}.mp4", "--out", out))
            print(run(HERE / "rulers.py", out, "--kit", kit))
        a, b = hashes(work / f"{name}-1"), hashes(work / f"{name}-2")
        check(a == b, f"{name}: ingest and rulers give identical files twice ({len(a)} files)")
        results[name] = json.loads((work / f"{name}-1" / "rulers.json").read_text())
        results[name + "/clip"] = json.loads((work / f"{name}-1" / "clip.json").read_text())

    good = results["down"]
    s = good["summary"]
    check((s["poseIouMedian"] or 0) >= 0.95, f"stand-in pose overlap median {s['poseIouMedian']} >= 0.95")
    bad_flags = [f for f in good["frames"] if set(f.get("flags", [])) & {"pose", "colour", "contact"}]
    check(not bad_flags, f"stand-in: no frame flagged for pose, colour or contact ({[f['frame'] for f in bad_flags]})")
    clip = results["down/clip"]
    standin = json.loads((vids / "standin.json").read_text())
    expected = 1536 / standin["size"][0] / standin["grow"] if json.loads((kit / "kit.json").read_text())["canvas"][0] == 1536 else None
    if expected:
        got = clip["registration"]["scale"]
        check(abs(got / expected - 1) < 0.01, f"registration scale {got:.4f} within 1 % of {expected:.4f}")
    check(clip["standIn"] is True, "the ingested clip is labelled a stand-in")

    bad = {f["frame"]: f for f in results["down-bad"]["frames"]}
    # standin.py --bad: 24 fps frames 18-19 recoloured, 30-31 shifted, 42-43 blurred; at 12 fps: frames 9, 15, 21
    check("colour" in bad[9]["flags"], f"recoloured frame 9 flagged for colour ({bad[9]['flags']}, worst dE "
                                         f"{bad[9].get('colourWorst')} in {bad[9].get('colourWorstGarment')})")
    check(bool({"pose", "contact"} & set(bad[15]["flags"])), f"shifted frame 15 flagged for pose or contact "
                                                               f"({bad[15]['flags']}, IoU {bad[15].get('iou')})")
    check("edges" in bad[21]["flags"], f"blurred frame 21 flagged for edges ({bad[21]['flags']}, "
                                       f"edge share {bad[21].get('edgeShare')})")
    for k in (7, 12, 18):
        check(not ({"pose", "colour", "contact", "edges"} & set(bad[k]["flags"])),
              f"faultless frame {k} of the faulty clip not flagged ({bad[k]['flags']})")
    if not args.keep and args.work is None:
        shutil.rmtree(work)
    else:
        print(f"work kept in {work}")
    print("selftest:", "PASSED" if not failures else f"FAILED ({len(failures)})")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
