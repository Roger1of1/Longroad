#!/bin/bash
# The widget bake in one command (docs/plans/2026-11-02-widget-animation-plan.md, step 2; docs/research/2026-11-04-widget-bake.md):
# the production figure's poses from the app's own code, drawn with the illustrator's parts, packed into timer-font banks,
# checked, and described in a manifest. Linux or a Mac; nothing in App/, Widget/ or Sources/ is touched.
#
#   tools/widget-bake/bake.sh [--install] [--only PREFIXES] [--no-repro] [--catalog FILE]
#   tools/widget-bake/bake.sh --drawn FRAMES|standin [--sequences SEQ|assembled]... [--ages DIR] [--cycles DIR] [--install]
#
# --sequences SEQ (19 November 2026, with --drawn): the multi-second sequences in the folder SEQ too (its sequences.json:
# `walkStopStretch`, `tiredYawn`; drawn_bake.py's docstring), each from the first folder given that has it; `assembled` is the
# sequences cut together from the drawn loops (drawn_bake.py assemble), labelled so. The prototype's bake since then:
#   tools/widget-bake/bake.sh --drawn tools/widget-bake/drawn-frames --sequences tools/widget-bake/drawn-sequences \
#     --sequences assembled --install
# --ages DIR (27 November 2026, with --drawn): the drawn ages' clips in DIR too (its ages.json; drawn_bake.py's docstring), under
# the table's "ages". The prototype's bake since then:
#   tools/widget-bake/bake.sh --drawn tools/widget-bake/drawn-frames --sequences tools/widget-bake/drawn-sequences \
#     --sequences assembled --ages tools/widget-bake/drawn-ages --install
# --cycles DIR (2 December 2026, with --drawn): the cycles in DIR too (its cycles.json: a minute that rests and acts, on hold and
# relay lanes; drawn_bake.py's `bake_cycle`, lanes.py's cycles), under the table's "cycles". The prototype's bake since then:
#   tools/widget-bake/bake.sh --drawn tools/widget-bake/drawn-frames --sequences tools/widget-bake/drawn-sequences \
#     --sequences assembled --ages tools/widget-bake/drawn-ages --cycles tools/widget-bake/drawn-cycles --install
#
# --drawn FRAMES (18 November 2026, the drawn-figure widget prototype, D-UI-21): instead of the rig's catalog, the drawn frames
# in the folder FRAMES (its loops.json: `walk`, and any of `stand`, `standYawn`, `seated`, `seatedYawn`, `knees`; drawn_bake.py's
# docstring) become relay banks at 3x with their checks (drawn_bake.py bake; since 20 November 2026 a loop is its drawn second
# twice at 10 fps on 20 relay lanes, as the sequences are), baked a second time (every font byte-identical); with --install, the
# fonts and their table (drawn-loops.json) go into Widget/DrawnFigure/, with the Internal and Beta Info.plists that register the
# fonts (Widget/DrawnFigure/Info-Prototype.plist and App/Info-Prototype.plist), and the installed fonts are checked to be this
# bake's byte for byte (drawn_bake.py installed; without --install it only says whether they are); then the bake's tests, which
# read the installed table too. `--drawn standin` bakes a STAND-IN made from the walking still (drawn_bake.py standin),
# labelled as one all the way to the release harness, which refuses it in Internal and Beta. --only, --catalog and --no-repro
# are the rig's and are refused with --drawn. About 1.5 minutes for the six loops and the two sequences.
#
#   1. probe      the catalog's poses from the app's code (probe/probe.sh: FigureRig in loop mode via RigPoseSource's mapping,
#                 the action stage for bursts), twice (the second export must be byte-identical)
#   2. bake       every bank: frames at the tile size with her parts, fonts (font_builder.py), the manifest; the checks: loop
#                 seam, planted foot (contact with the line, slip), tile bounds in systemSmall and systemMedium, transparency
#                 against light and dark skies, the fonts re-opened, the lane timers simulated on the bank's own fonts, bytes
#                 and decoded memory against the budget. Exit 1 on any breach.
#   3. repro      the bake again from the second export (fonts only): every font byte-identical
#   4. lanes      the MVP's simulate_lanes.py (the three schemes' arithmetic); tests/test_widget_bake.py (the glyph plans, and
#                 each check failing on an injected fault: a broken seam, a sliding, sunken or floating foot, a halo, a figure
#                 leaving its tile, a bank over budget, a font in the wrong lane)
#   5. --install  the catalog's representative banks into examples/widget-animation-mvp/Banks (with the MVP's font names, for
#                 Tools/watercolor/use_bank.sh), the manifest and the report beside them, previews into
#                 docs/specs/ui-mocks/widget/bake/
#
# Outputs go to WIDGET_BAKE_OUT (default $TMPDIR/longroad-widget-bake, outside the repository): poses/, run/ (banks/<id>/Fonts,
# manifest.json, report.json, mvp/), repro/. Python: WIDGET_BAKE_PYTHON, or a scratch virtual environment
# (WIDGET_BAKE_VENV, default $TMPDIR/longroad-widget-bake-venv) with the pinned build-time tools below; never app dependencies.
# Swift: the toolchain tools/linux-check/setup-swift.sh installs (or Xcode's). About 4 minutes on 4 cores after the first
# probe build (about 2 minutes).
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
OUT=${WIDGET_BAKE_OUT:-${TMPDIR:-/tmp}/longroad-widget-bake}
CATALOG=$HERE/catalog.json
INSTALL=0
REPRO=1
ONLY=()
DRAWN=""
SEQUENCES=()
AGES=""
CYCLES=""
USAGE="usage: bake.sh [--install] [--only PREFIXES] [--no-repro] [--catalog FILE] | --drawn FRAMES|standin [--sequences SEQ|assembled]... [--ages DIR] [--cycles DIR] [--install]"
RIG_OPTIONS=""
# An option that takes a value, given none: the usage, not "unbound variable" (the review's B-34).
needs_value() {
    if [ $# -lt 2 ] || [ -z "$2" ]; then
        echo "bake.sh: $1 needs a value" >&2
        echo "$USAGE" >&2
        exit 2
    fi
}
while [ $# -gt 0 ]; do
    case "$1" in
        --install) INSTALL=1 ;;
        --no-repro) REPRO=0; RIG_OPTIONS="$RIG_OPTIONS $1" ;;
        --only) needs_value "$@"; ONLY=(--only "$2"); RIG_OPTIONS="$RIG_OPTIONS $1"; shift ;;
        --catalog) needs_value "$@"; CATALOG=$(cd "$(dirname "$2")" && pwd)/$(basename "$2"); RIG_OPTIONS="$RIG_OPTIONS $1"; shift ;;
        --drawn) needs_value "$@"; DRAWN=$2; shift ;;
        --sequences) needs_value "$@"; SEQUENCES+=("$2"); shift ;;
        --ages) needs_value "$@"; AGES=$2; shift ;;
        --cycles) needs_value "$@"; CYCLES=$2; shift ;;
        *) echo "$USAGE" >&2
           exit 2 ;;
    esac
    shift
done
if [ -n "$DRAWN" ] && [ -n "$RIG_OPTIONS" ]; then
    echo "bake.sh: --drawn bakes the drawn frames; ${RIG_OPTIONS# } belong to the rig's catalog bake" >&2
    exit 2
fi
if [ -z "$DRAWN" ] && [ ${#SEQUENCES[@]} -gt 0 ]; then
    echo "bake.sh: --sequences needs --drawn" >&2
    exit 2
fi
if [ -z "$DRAWN" ] && [ -n "$AGES" ]; then
    echo "bake.sh: --ages needs --drawn" >&2
    exit 2
fi
if [ -z "$DRAWN" ] && [ -n "$CYCLES" ]; then
    echo "bake.sh: --cycles needs --drawn" >&2
    exit 2
fi
case "$OUT" in
    "$ROOT"|"$ROOT"/*) echo "bake.sh: WIDGET_BAKE_OUT must be outside the repository" >&2; exit 2 ;;
esac
if [ "$INSTALL" = 1 ] && [ ${#ONLY[@]} -gt 0 ]; then
    echo "bake.sh: --install needs the whole catalog (no --only)" >&2
    exit 2
fi

# The build-time Python tools, pinned so the fonts' bytes (zlib, libjpeg, fontTools) are the same on every machine
# (drawn_bake.py's PINNED says the same). A scratch environment whose versions are not these is made again (the review's B-18:
# until 20 November 2026 any environment that could import them was taken); WIDGET_BAKE_PYTHON with other versions is refused
# unless WIDGET_BAKE_UNPINNED=1, and the report records what baked either way (report.json, "environment").
PINS="pillow==13.0.0 numpy==2.4.6 fonttools==4.67.0"
PIN_CHECK='import sys, PIL, numpy, fontTools; sys.exit(0 if (PIL.__version__, numpy.__version__, fontTools.version) == ("13.0.0", "2.4.6", "4.67.0") else 1)'
if [ -n "${WIDGET_BAKE_PYTHON:-}" ]; then
    PY=$WIDGET_BAKE_PYTHON
    if ! "$PY" -I -c "$PIN_CHECK" 2> /dev/null; then
        if [ "${WIDGET_BAKE_UNPINNED:-}" != 1 ]; then
            echo "bake.sh: $PY has not the pinned $PINS: the fonts' bytes would differ (WIDGET_BAKE_UNPINNED=1 bakes anyway)" >&2
            exit 2
        fi
        echo "bake.sh: WARNING $PY has not the pinned $PINS: the fonts' bytes may differ from the committed ones" >&2
    fi
else
    VENV=${WIDGET_BAKE_VENV:-${TMPDIR:-/tmp}/longroad-widget-bake-venv}
    if [ ! -x "$VENV/bin/python" ] || ! "$VENV/bin/python" -I -c "$PIN_CHECK" 2> /dev/null; then
        echo "bake.sh: a scratch virtual environment in $VENV ($PINS)"
        rm -rf "$VENV"
        python3 -m venv "$VENV"
        "$VENV/bin/pip" install --quiet $PINS
        "$VENV/bin/python" -I -c "$PIN_CHECK" || { echo "bake.sh: $VENV did not get $PINS" >&2; exit 2; }
    fi
    PY=$VENV/bin/python
fi
# Fonts carry a creation time; a fixed one makes two runs byte-identical (fontTools honours SOURCE_DATE_EPOCH).
export SOURCE_DATE_EPOCH=${SOURCE_DATE_EPOCH:-1793750400}   # 4 November 2026, 00:00 UTC

if [ -n "$DRAWN" ]; then
    # The drawn frames' banks (drawn_bake.py): bake with the checks, bake again and compare, the tests, then --install.
    if [ "$DRAWN" = standin ]; then
        DRAWN=$OUT/drawn-standin
        "$PY" -I -B "$HERE/drawn_bake.py" standin "$DRAWN"
    fi
    SEQ_ARGS=()
    for seq in ${SEQUENCES[@]+"${SEQUENCES[@]}"}; do
        if [ "$seq" = assembled ]; then
            seq=$OUT/sequences-assembled
            "$PY" -I -B "$HERE/drawn_bake.py" assemble "$seq"
        fi
        SEQ_ARGS+=(--sequences "$seq")
    done
    if [ -n "$AGES" ]; then
        SEQ_ARGS+=(--ages "$AGES")
    fi
    if [ -n "$CYCLES" ]; then
        SEQ_ARGS+=(--cycles "$CYCLES")
    fi
    "$PY" -I -B "$HERE/drawn_bake.py" bake "$DRAWN" ${SEQ_ARGS[@]+"${SEQ_ARGS[@]}"} --out "$OUT/drawn"
    "$PY" -I -B "$HERE/drawn_bake.py" bake "$DRAWN" ${SEQ_ARGS[@]+"${SEQ_ARGS[@]}"} --out "$OUT/drawn-repro" --fonts-only > /dev/null
    "$PY" -I -B "$HERE/drawn_bake.py" compare "$OUT/drawn" "$OUT/drawn-repro" | tee "$OUT/drawn/compare.txt"
    if [ "$INSTALL" = 1 ]; then
        "$PY" -I -B "$HERE/drawn_bake.py" install "$OUT/drawn"
        # Installed means byte for byte this bake (the review's B-20).
        if ! "$PY" -I -B "$HERE/drawn_bake.py" installed "$OUT/drawn" | tee "$OUT/drawn/installed.txt"; then
            echo "bake.sh: BREACH: the installed fonts are not this bake's" >&2
            exit 1
        fi
    elif ! "$PY" -I -B "$HERE/drawn_bake.py" installed "$OUT/drawn" > "$OUT/drawn/installed.txt"; then
        echo "bake.sh: NOTE the fonts in Widget/DrawnFigure are not this bake's ($(cat "$OUT/drawn/installed.txt")); --install puts them there"
    else
        echo "bake.sh: the fonts in Widget/DrawnFigure are this bake's, byte for byte"
    fi
    # The tests after the install: some read the installed table and plists.
    if ! "$PY" -I -B "$HERE/tests/test_widget_bake.py" > "$OUT/drawn/tests.txt" 2>&1; then
        tail -20 "$OUT/drawn/tests.txt" >&2
        echo "bake.sh: BREACH: the bake's tests (see $OUT/drawn/tests.txt)" >&2
        exit 1
    fi
    tail -1 "$OUT/drawn/tests.txt"
    echo "bake.sh: the drawn loops and sequences pass every check; outputs in $OUT/drawn"
    exit 0
fi
export WIDGET_BAKE_PROBE_DIR=${WIDGET_BAKE_PROBE_DIR:-${TMPDIR:-/tmp}/longroad-widget-bake-probe}

started=$(date +%s)
mkdir -p "$OUT/poses" "$OUT/poses-again"
"$PY" -I -B "$HERE/widget_bake.py" jobs "$CATALOG" "$OUT/jobs.json"
"$HERE/probe/probe.sh" export "$OUT/jobs.json" "$OUT/poses"
probed=$(date +%s)
"$HERE/probe/probe.sh" export "$OUT/jobs.json" "$OUT/poses-again" > /dev/null
if ! diff -rq "$OUT/poses" "$OUT/poses-again" > /dev/null; then
    echo "bake.sh: BREACH: two pose exports differ" >&2
    exit 1
fi
echo "bake.sh: two pose exports identical"

status=0
"$PY" -I -B "$HERE/widget_bake.py" bake "$CATALOG" --poses "$OUT/poses" --out "$OUT/run" ${ONLY[@]+"${ONLY[@]}"} || status=$?
baked=$(date +%s)
if [ "$REPRO" = 1 ]; then
    "$PY" -I -B "$HERE/widget_bake.py" bake "$CATALOG" --poses "$OUT/poses-again" --out "$OUT/repro" --fonts-only ${ONLY[@]+"${ONLY[@]}"}
    "$PY" -I -B "$HERE/widget_bake.py" compare "$OUT/run" "$OUT/repro" | tee "$OUT/run/compare.txt" || status=1
fi
"$PY" -I -B "$ROOT/examples/widget-animation-mvp/Tools/watercolor/simulate_lanes.py" > "$OUT/run/lane-simulation.txt" || status=1
tail -1 "$OUT/run/lane-simulation.txt"
# The bake's own tests: the glyph plans, the lane simulation on synthetic fonts, and each check failing on an injected fault.
WIDGET_BAKE_POSES="$OUT/poses" "$PY" -I -B "$HERE/tests/test_widget_bake.py" > "$OUT/run/tests.txt" 2>&1 || status=1
tail -1 "$OUT/run/tests.txt"
finished=$(date +%s)
printf 'probe export %ss, bake and checks %ss, total %ss (%s cores)\n' "$((probed - started))" "$((baked - probed))" \
    "$((finished - started))" "$(getconf _NPROCESSORS_ONLN 2> /dev/null || echo ?)" | tee "$OUT/run/timings.txt"
if [ "$status" != 0 ]; then
    echo "bake.sh: BREACH (see $OUT/run/report.json)" >&2
    exit "$status"
fi
if [ "$INSTALL" = 1 ]; then
    "$PY" -I -B "$HERE/widget_bake.py" install "$OUT/run" --catalog "$CATALOG" --docs "$ROOT/docs/specs/ui-mocks/widget/bake"
fi
echo "bake.sh: all checks pass; outputs in $OUT/run"
