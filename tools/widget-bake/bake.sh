#!/bin/bash
# The widget bake in one command (docs/plans/2026-11-02-widget-animation-plan.md, step 2; docs/research/2026-11-04-widget-bake.md):
# the production figure's poses from the app's own code, drawn with the illustrator's parts, packed into timer-font banks,
# checked, and described in a manifest. Linux or a Mac; that bake touches nothing in App/, Widget/ or Sources/, --film does.
#
#   tools/widget-bake/bake.sh [--install] [--only PREFIXES] [--no-repro] [--catalog FILE]
#   tools/widget-bake/bake.sh --film [--lids]
#
# --film (January 2027, docs/handoffs/widget-film-fonts.md): the widget in which he lives. The film of tools/widget-film is baked into
# fonts and a table (fonts.py bake), read back as a phone reads it and held against the film (phone.py), and only then put into
# Widget/DrawnFigure/ and registered in the widget's and the app's Info.plist (fonts.py install); then the tests that read them run: the
# one command after a new drawing or a change of the film. --lids first paints the child's lids (child_lids.py): new drawings, so only once
# Roger has seen them. Six to ten minutes; it needs HarfBuzz. Before the film, `--life` baked the clips of the widget of 26 December 2026
# (docs/handoffs/living-widget.md), and before those `--drawn` the loops of the one before it (docs/handoffs/widget-animation.md).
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
# manifest.json, report.json, mvp/), repro/; film/, film-pictures/. Python: WIDGET_BAKE_PYTHON, or a scratch virtual environment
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
FILM=0
LIDS=0
USAGE="usage: bake.sh [--install] [--only PREFIXES] [--no-repro] [--catalog FILE] | --film [--lids]"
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
        --install) INSTALL=1; RIG_OPTIONS="$RIG_OPTIONS $1" ;;
        --film) FILM=1 ;;
        --lids) LIDS=1 ;;
        --no-repro) REPRO=0; RIG_OPTIONS="$RIG_OPTIONS $1" ;;
        --only) needs_value "$@"; ONLY=(--only "$2"); RIG_OPTIONS="$RIG_OPTIONS $1"; shift ;;
        --catalog) needs_value "$@"; CATALOG=$(cd "$(dirname "$2")" && pwd)/$(basename "$2"); RIG_OPTIONS="$RIG_OPTIONS $1"; shift ;;
        *) echo "$USAGE" >&2
           exit 2 ;;
    esac
    shift
done
if [ "$FILM" = 1 ] && [ -n "$RIG_OPTIONS" ]; then
    echo "bake.sh: --film bakes the widget in which he lives; ${RIG_OPTIONS# } belong to the rig's catalog bake" >&2
    exit 2
fi
if [ "$LIDS" = 1 ] && [ "$FILM" = 0 ]; then
    echo "bake.sh: --lids needs --film" >&2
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

if [ "$FILM" = 1 ]; then
    if ! "$PY" -I -c "import ctypes.util, sys; sys.exit(ctypes.util.find_library('harfbuzz') is None)"; then
        echo "bake.sh: --film needs HarfBuzz: with it the fonts are read back (phone.py)" >&2
        exit 2
    fi
    if [ "$LIDS" = 1 ]; then
        "$PY" -I -B "$HERE/child_lids.py"
    fi
    "$PY" -I -B "$HERE/../widget-film/fonts.py" bake "$OUT/film"
    "$PY" -I -B "$HERE/../widget-film/phone.py" "$OUT/film" --pictures "$OUT/film-pictures"
    "$PY" -I -B "$HERE/../widget-film/fonts.py" install "$OUT/film"
    "$PY" -I -B "$HERE/../widget-film/tests/test_film.py"
    "$PY" -I -B "$HERE/../widget-film/tests/test_fonts.py"
    echo "bake.sh: the film is in Widget/DrawnFigure/. Look at $OUT/film-pictures: the film's own picture, the one out of the fonts, and the difference"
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
