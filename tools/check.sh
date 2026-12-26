#!/usr/bin/env bash
# Every check this repository can run off the Mac, in one command (6 December 2026, Roger: "把检查什么的都提升一下水平",
# raise the checks): run it before a push. Until then the checks were eight commands in four documents, and each session ran
# the ones it remembered.
#
# Usage: tools/check.sh [--full] [--strict]
#   (default, about 4 minutes, the steps side by side):
#     repo       tools/repo-check/repo_check.py: conflict markers, broken links in the docs, secrets, files over 5 MiB, Python
#                the Mac's 3.9 cannot run, a tool tools/README.md does not name
#     strings    tools/strings.py check: the string catalogs
#     icons      tools/notebook-icons/build.py --check: the Notebook's icons and colors as generated
#     figure     tools/figure-rig/intake.py --check: the figure's clips, art and goldens as generated, the lab's tests (Node)
#     drawn-home tools/drawn-home/pack.py check: the scene Home's frames against their sources
#     coast      tools/coast/bake.py check: the scene Home's coast and the small set of the widget in which he lives against their sources
#     living     tools/watercolor-art/render_living_widget.py check: that widget's lighthouse, sea and sky on every size and slope
#     words      tools/watercolor-art/render_widget_words.py check: the contrast of every word on the widget's painted picture
#     python     tools/linux-check/python-tests.sh: the Python tools' tests, the imaging ones included
#     python39   the same suites on Python 3.9, the Mac's own python3 (the imaging ones skip there, as on the Mac)
#   --full     then, one after the other (about 40 more minutes): the pure-logic Swift package's tests with the slow type-check
#              guard (tools/linux-check/run.sh) and the App, Widget and UI tests type-checked against stub SDKs
#              (tools/linux-check/app-typecheck/run-all.sh): before a Mac round that follows such changes (CLAUDE.md)
#   --strict   a step that cannot run here fails instead of being skipped
# The imaging steps run in pinned scratch environments, made on first use (pip, about a minute) and kept in
# ${TMPDIR:-/tmp}: the figure's numpy and Pillow as .github/workflows/figure-linux.yml installs them, and the widget bake's
# PINS (tools/widget-bake/bake.sh, whose environment this shares). Python 3.9 is python3.9 on PATH, else `uv python find
# 3.9` (`uv python install 3.9` puts one there). LONGROAD_CHECK_LOGS sets the log folder (default: a new one in ${TMPDIR:-/tmp}).
# Prints a line a step as it ends, then a table (PASS, FAIL or SKIP and the minutes), the last lines of each failed step's
# log, and what the commits not yet on the branch's remote add to the history. Exit 1 when a step fails (or, with --strict, is
# skipped), 2 on bad arguments. Written for bash 3.2 too.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "${ROOT}"
FULL=0
STRICT=0
for argument in "$@"; do
  case "${argument}" in
    --full) FULL=1 ;;
    --strict) STRICT=1 ;;
    -h|--help) sed -n '2,/^set -uo/p' "$0" | sed '$d; s/^# \{0,1\}//'; exit 0 ;;
    *) echo "check.sh: unknown argument ${argument} (--full, --strict)" >&2; exit 2 ;;
  esac
done
LOGS=${LONGROAD_CHECK_LOGS:-$(mktemp -d "${TMPDIR:-/tmp}/longroad-check-XXXXXX")}
mkdir -p "${LOGS}"
SCRATCH=${TMPDIR:-/tmp}
echo "== tools/check.sh$([ "${FULL}" = 1 ] && echo " --full") on $(git rev-parse --short HEAD) (logs ${LOGS})"

# ---- The pinned environments ---------------------------------------------------------------------------------------------
# $1 the folder, the rest the pins ("name==version"); prints the folder's python once it has exactly those, else nothing.
pinned() {
  local folder=$1
  shift
  local check='import sys
from importlib import metadata
sys.exit(0 if all(metadata.version(pin.split("==")[0]) == pin.split("==")[1] for pin in sys.argv[1:]) else 1)'
  if [ -x "${folder}/bin/python" ] && "${folder}/bin/python" -I -c "${check}" "$@" 2>/dev/null; then
    echo "${folder}/bin/python"
    return
  fi
  echo "   preparing ${folder} ($*)" >&2
  rm -rf "${folder}"
  if python3 -m venv "${folder}" >"${LOGS}/venv-$(basename "${folder}").log" 2>&1 &&
     "${folder}/bin/pip" install --quiet "$@" >>"${LOGS}/venv-$(basename "${folder}").log" 2>&1 &&
     "${folder}/bin/python" -I -c "${check}" "$@" 2>/dev/null; then
    echo "${folder}/bin/python"
  fi
}
FIGURE_PINS=$(sed -n 's/.*pip install --quiet \(numpy==[^ ]*\) \(pillow==[^ ]*\).*/\1 \2/p' .github/workflows/figure-linux.yml | head -1)
BAKE_PINS=$(sed -n 's/^PINS="\(.*\)"$/\1/p' tools/widget-bake/bake.sh)
# shellcheck disable=SC2086 # the pins are separate words
FIGURE_PY=$( [ -n "${FIGURE_PINS}" ] && pinned "${SCRATCH}/longroad-check-figure-venv" ${FIGURE_PINS})
# shellcheck disable=SC2086
BAKE_PY=$( [ -n "${BAKE_PINS}" ] && pinned "${WIDGET_BAKE_VENV:-${SCRATCH}/longroad-widget-bake-venv}" ${BAKE_PINS})
PY39=$(command -v python3.9 2>/dev/null || (uv python find 3.9 2>/dev/null) || true)

# ---- The steps -----------------------------------------------------------------------------------------------------------
NAMES=()
PIDS=()
SKIPPED=()
STARTED=$(date +%s)

# $1 the step's name, the rest its command, started in the background with its log.
start() {
  local name=$1
  shift
  ( began=$(date +%s)
    "$@" >"${LOGS}/${name}.log" 2>&1
    status=$?
    echo "$(( $(date +%s) - began ))" >"${LOGS}/${name}.seconds"
    exit "${status}" ) &
  NAMES+=("${name}")
  PIDS+=("$!")
}
# $1 the step's name, $2 why it cannot run here.
skip() {
  SKIPPED+=("$1: $2")
  echo "-- $1: SKIP ($2)"
}

start repo python3 -I tools/repo-check/repo_check.py
start strings python3 -I tools/strings.py check
start icons python3 tools/notebook-icons/build.py --check
if [ -z "${FIGURE_PY}" ]; then
  skip figure "no environment with ${FIGURE_PINS:-the figure pins} (log ${LOGS}/venv-longroad-check-figure-venv.log)"
elif ! command -v node >/dev/null; then
  skip figure "no node (the parts lab's tools run on Node 22)"
else
  start figure env LONGROAD_REQUIRE_IMAGING=1 "${FIGURE_PY}" -I tools/figure-rig/intake.py --check
fi
if [ -z "${BAKE_PY}" ]; then
  skip drawn-home "no environment with ${BAKE_PINS:-the bake pins}"
  skip coast "no environment with ${BAKE_PINS:-the bake pins}"
  skip living "no environment with ${BAKE_PINS:-the bake pins}"
  skip words "no environment with ${BAKE_PINS:-the bake pins}"
  skip python "no environment with ${BAKE_PINS:-the bake pins}, so the imaging suites cannot run"
else
  start drawn-home "${BAKE_PY}" -I tools/drawn-home/pack.py check
  start coast "${BAKE_PY}" -I tools/coast/bake.py check
  start living "${BAKE_PY}" -I tools/watercolor-art/render_living_widget.py check
  start words "${BAKE_PY}" -I tools/watercolor-art/render_widget_words.py check
  start python env PYTHON="${BAKE_PY}" LONGROAD_REQUIRE_IMAGING=1 tools/linux-check/python-tests.sh
fi
if [ -z "${PY39}" ]; then
  skip python39 "no Python 3.9 (uv python install 3.9)"
else
  start python39 env PYTHON="${PY39}" LONGROAD_REQUIRE_IMAGING=0 tools/linux-check/python-tests.sh
fi

FAILED=()
RESULTS=()
index=0
while [ "${index}" -lt "${#PIDS[@]}" ]; do
  name=${NAMES[${index}]}
  if wait "${PIDS[${index}]}"; then
    verdict=PASS
  else
    verdict=FAIL
    FAILED+=("${name}")
  fi
  seconds=$(cat "${LOGS}/${name}.seconds" 2>/dev/null || echo 0)
  RESULTS+=("$(printf '%-10s %s %5.1f min' "${name}" "${verdict}" "$(echo "${seconds}" | awk '{ print $1 / 60 }')")")
  echo "-- ${name}: ${verdict} ($(tail -1 "${LOGS}/${name}.log" 2>/dev/null | cut -c1-140))"
  index=$((index + 1))
done

# ---- The Swift steps (--full), one after the other -----------------------------------------------------------------------
swift_step() {
  local name=$1
  shift
  local began
  began=$(date +%s)
  echo "-- ${name}: running (log ${LOGS}/${name}.log)"
  if "$@" >"${LOGS}/${name}.log" 2>&1; then
    verdict=PASS
  else
    verdict=FAIL
    FAILED+=("${name}")
  fi
  RESULTS+=("$(printf '%-10s %s %5.1f min' "${name}" "${verdict}" "$(echo "$(( $(date +%s) - began ))" | awk '{ print $1 / 60 }')")")
  echo "-- ${name}: ${verdict} ($(tail -1 "${LOGS}/${name}.log" 2>/dev/null | cut -c1-140))"
}
if [ "${FULL}" = 1 ]; then
  if [ ! -x /opt/swift-root/usr/bin/swift ]; then
    echo "-- Swift 6.2: installing (tools/linux-check/setup-swift.sh, log ${LOGS}/setup-swift.log)"
    tools/linux-check/setup-swift.sh >"${LOGS}/setup-swift.log" 2>&1 || true
  fi
  if [ ! -x /opt/swift-root/usr/bin/swift ]; then
    skip swift "no Swift 6.2 (tools/linux-check/setup-swift.sh failed: ${LOGS}/setup-swift.log)"
    skip app "no Swift 6.2"
  else
    if [ -n "${FIGURE_PY}" ]; then
      swift_step swift env LINUX_CHECK_PYTHON_TESTS=0 PATH="$(dirname "${FIGURE_PY}"):${PATH}" tools/linux-check/run.sh
    else
      swift_step swift env LINUX_CHECK_PYTHON_TESTS=0 tools/linux-check/run.sh
    fi
    swift_step app tools/linux-check/app-typecheck/run-all.sh
  fi
fi

# ---- The table ------------------------------------------------------------------------------------------------------------
echo
echo "== tools/check.sh: $(( ($(date +%s) - STARTED + 30) / 60 )) min"
for line in "${RESULTS[@]}"; do
  echo "   ${line}"
done
for line in ${SKIPPED[@]+"${SKIPPED[@]}"}; do
  echo "   SKIP ${line}"
done
for name in ${FAILED[@]+"${FAILED[@]}"}; do
  echo
  echo "== ${name}: the last 30 lines of ${LOGS}/${name}.log"
  tail -30 "${LOGS}/${name}.log"
done

# What the commits not yet on the remote add to the history (every version of a file stays there: review D-14).
upstream=$(git rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' 2>/dev/null || true)
if [ -z "${upstream}" ] && git rev-parse --verify -q "origin/$(git rev-parse --abbrev-ref HEAD)" >/dev/null; then
  upstream="origin/$(git rev-parse --abbrev-ref HEAD)"
fi
if [ -n "${upstream}" ]; then
  ahead=$(git rev-list --count "${upstream}..HEAD")
  git rev-list --objects "${upstream}..HEAD" | git cat-file --batch-check='%(objecttype) %(objectsize:disk) %(rest)' |
    awk -v ahead="${ahead}" -v upstream="${upstream}" '
      $1 == "blob" { total += $2; if ($2 > largest) { largest = $2; name = $3 } }
      END {
        line = sprintf("   history: the %d commits not on %s add %.1f MiB", ahead, upstream, total / 1048576)
        if (largest > 1048576) line = line sprintf(" (the largest file: %s, %.1f MiB)", name, largest / 1048576)
        print line
      }'
fi

if [ "${#FAILED[@]}" -gt 0 ]; then
  echo "check.sh: FAILED: ${FAILED[*]}" >&2
  exit 1
fi
if [ "${STRICT}" = 1 ] && [ "${#SKIPPED[@]}" -gt 0 ]; then
  echo "check.sh: --strict, and ${#SKIPPED[@]} step(s) could not run here" >&2
  exit 1
fi
echo "check.sh: all passed${SKIPPED[0]+ (${#SKIPPED[@]} skipped)}"
