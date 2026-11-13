#!/bin/bash
# Draws the evidence of the calm figure (13 November 2026): every clip and contact sheet in this folder, before and after.
#
#   docs/specs/ui-mocks/figure-natural/make.sh BEFORE_CHECKOUT [OUT_DIR]
#
# BEFORE_CHECKOUT is a checkout of the commit before the change (`git archive c264cb0c | tar -x -C DIR`, with this branch's
# tools/figure-rig/app-probe/main.swift copied over its own: only that file knows the `away:` token); this checkout is the after.
# Needs Swift (tools/linux-check/setup-swift.sh), Python with Pillow (PYTHON, default /usr/bin/python3) and ffmpeg with libx264.
# A JSON already in FIGURE_NATURAL_DIR is reused (delete it to export again). Each case is exported twice by the
# probe (export-home) and drawn side by side by tools/watercolor-art/render_figure_home.py.
set -euo pipefail
BEFORE=${1:?usage: make.sh BEFORE_CHECKOUT [OUT_DIR]}
ROOT=$(cd "$(dirname "$0")/../../../.." && pwd)
OUT=${2:-$ROOT/docs/specs/ui-mocks/figure-natural}
WORK=${FIGURE_NATURAL_DIR:-${TMPDIR:-/tmp}/figure-natural}
mkdir -p "$WORK" "$OUT"

export_both() {   # NAME SCRIPT SLOPE_TIER BODY (reference: the child; old: the older man)
    local name=$1 script=$2 slope=$3 body=$4
    local bodyArgs=()
    if [ "$body" != reference ]; then bodyArgs=(--body "$body"); fi
    [ -s "$WORK/$name-before.json" ] || FIGURE_PROBE_DIR="$WORK/probe-before" "$BEFORE/tools/figure-rig/app-probe/run.sh" export-home "$WORK/$name-before.json" "$script" --slope "$slope" ${bodyArgs[@]+"${bodyArgs[@]}"} > /dev/null
    [ -s "$WORK/$name-after.json" ] || FIGURE_PROBE_DIR="$WORK/probe-after" "$ROOT/tools/figure-rig/app-probe/run.sh" export-home "$WORK/$name-after.json" "$script" --slope "$slope" ${bodyArgs[@]+"${bodyArgs[@]}"} > /dev/null
}

draw() {   # NAME DEGREES SECONDS [SHEET_EVERY]
    local name=$1 degrees=$2 seconds=$3 every=${4:-1.5}
    "${PYTHON:-/usr/bin/python3}" -I "$ROOT/tools/watercolor-art/render_figure_home.py" --poses "$WORK/$name-before.json" "$WORK/$name-after.json" \
        --labels "之前,现在" --slope "$degrees" --scale 0.8 --seconds "$seconds" --out "$OUT/$name.mp4" --sheet "$OUT/$name-sheet.jpg" --sheet-every "$every"
}

# (a) walking, then the posture becomes resting: gentle and steep, the child and the older man.
for tier in gentle:5 steep:18; do
    for body in reference old; do
        slope=${tier%%:*}; degrees=${tier##*:}
        name="walk-to-rest-$slope-$body"
        export_both "$name" walking:4,resting:11 "$slope" "$body"
        draw "$name" "$degrees" 0-15
    done
done
# (b) 40 s of standing idle.
export_both standing-idle standing:40 gentle reference
draw standing-idle 5 0-40
# (c) the picture comes into sight with the figure already seated: a cold launch, and a sheet closing over the walk.
export_both come-into-sight-cold resting:14 gentle reference
draw come-into-sight-cold 5 0-14
export_both come-into-sight-sheet walking:3,away:20,resting:9 gentle reference
draw come-into-sight-sheet 5 0-40 4
# (d) a seat to the walk.
export_both rest-to-walk resting:5,walking:9 gentle reference
draw rest-to-walk 5 0-14
