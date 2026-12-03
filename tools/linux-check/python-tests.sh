#!/bin/bash
# The Python tools' own tests (20 November 2026, review B-8 and D-2: neither suite ran in any routine check, so a hand edit of
# the bake's table or of the simulator check's analysis broke nothing that anyone saw):
#   - the simulator check's (tools/widget-sim-check/tests: the analysis and its verdict, film.py, the script itself with
#     stand-ins for the Mac's tools, the timed check, the names the UI test relies on); standard library only, so they run on
#     the Mac's own python3 too;
#   - the Mac's build lock's (tools/mac-build-lock/tests, 27 November 2026: tools/mac-build-lock.sh with real processes as its
#     owners); standard library only;
#   - the T7's build volume's (tools/mac-build-volume/tests, 28 November 2026: tools/mac-build-volume.sh with a stand-in for
#     hdiutil, and where tools/mac-close-out.sh and tools/testflight-upload.sh stop when the volume cannot be had); standard
#     library only;
#   - the Mac kept awake (tools/mac-stay-awake/tests, 30 November 2026: tools/mac-stay-awake.sh with a stand-in caffeinate, and
#     where the three build scripts call it); standard library only;
#   - the Metal compiler (tools/mac-metal-toolchain/tests, 3 December 2026: tools/mac-metal-toolchain.sh with stand-ins for xcrun
#     and xcodebuild, and where the three build scripts call it); standard library only;
#   - the drawn Home's packer (tools/drawn-home/tests, 1 December 2026), which needs numpy and a Pillow that writes WebP,
#     skipped likewise; since 3 December 2026 also the figure on sloped ground (test_ground_contact.py: the rules of
#     tools/widget-bake/ground_contact.py and the Metal function's twin, on the real frames);
#   - the widget bake's (tools/widget-bake/tests/test_widget_bake.py), which need numpy, Pillow and fontTools: skipped with a
#     line saying so when this python3 lacks one, and a failure instead when LONGROAD_REQUIRE_IMAGING=1 (the CI workflow).
# Run by tools/linux-check/run.sh, tools/mac-close-out.sh and .github/workflows/tools-linux.yml; PYTHON picks the interpreter
# (default python3). Prints one line a suite ("python-tests: ..."), and the last lines of a suite that fails. Exit 1 when a
# test fails or a required suite cannot run. Written for the bash 3.2 that macOS ships.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
PYTHON=${PYTHON:-python3}
LOGS=$(mktemp -d)
trap 'rm -rf "${LOGS}"' EXIT
failed=0

# One suite: $1 its name, $2 its log's name, the rest the command.
suite() {
  local name=$1 log="${LOGS}/$2.log" ran ok
  shift 2
  if "$@" >"${log}" 2>&1; then
    ran=$(grep -E '^Ran [0-9]+ tests? in' "${log}" | tail -1 || true)
    ok=$(grep -E '^OK' "${log}" | tail -1 | sed 's/^OK *//' || true)
    echo "python-tests: ${name}: ${ran:-no unittest summary}${ok:+ ${ok}}"
  else
    tail -40 "${log}"
    echo "python-tests: ${name}: FAILED (its last lines above)" >&2
    failed=1
  fi
}

suite "the simulator check (tools/widget-sim-check/tests)" widget-sim-check \
  "${PYTHON}" -I -B -m unittest discover -s "${ROOT}/tools/widget-sim-check/tests" -p 'test_*.py'
suite "one build at a time on the Mac (tools/mac-build-lock/tests)" mac-build-lock \
  "${PYTHON}" -I -B -m unittest discover -s "${ROOT}/tools/mac-build-lock/tests" -p 'test_*.py'
suite "the T7's build volume (tools/mac-build-volume/tests)" mac-build-volume \
  "${PYTHON}" -I -B -m unittest discover -s "${ROOT}/tools/mac-build-volume/tests" -p 'test_*.py'
suite "the Mac kept awake (tools/mac-stay-awake/tests)" mac-stay-awake \
  "${PYTHON}" -I -B -m unittest discover -s "${ROOT}/tools/mac-stay-awake/tests" -p 'test_*.py'
suite "the Metal compiler on the Mac (tools/mac-metal-toolchain/tests)" mac-metal-toolchain \
  "${PYTHON}" -I -B -m unittest discover -s "${ROOT}/tools/mac-metal-toolchain/tests" -p 'test_*.py'

missing=$("${PYTHON}" -I -c 'import importlib.util as u; print(" ".join(m for m in ("numpy", "PIL", "fontTools") if u.find_spec(m) is None))')
if [ -z "${missing}" ]; then
  suite "the widget bake (tools/widget-bake/tests)" widget-bake "${PYTHON}" -I -B "${ROOT}/tools/widget-bake/tests/test_widget_bake.py"
elif [ "${LONGROAD_REQUIRE_IMAGING:-}" = 1 ]; then
  echo "python-tests: the widget bake's tests need ${missing}, which this python3 lacks (LONGROAD_REQUIRE_IMAGING=1)" >&2
  failed=1
else
  echo "python-tests: the widget bake's tests skipped: this python3 has no ${missing} (tools/widget-bake/bake.sh's PINS line names the versions)"
fi

# The drawn Home's packer (tools/drawn-home, 1 December 2026): numpy and a Pillow that writes WebP; skipped likewise.
webp=$("${PYTHON}" -I -c 'import importlib.util as u
if u.find_spec("numpy") is None or u.find_spec("PIL") is None: print("numpy or PIL")
else:
    from PIL import features
    print("" if features.check("webp") else "WebP in Pillow")')
if [ -z "${webp}" ]; then
  suite "the drawn Home's packer and the ground contact (tools/drawn-home/tests)" drawn-home \
    "${PYTHON}" -I -B -m unittest discover -s "${ROOT}/tools/drawn-home/tests" -p 'test_*.py'
elif [ "${LONGROAD_REQUIRE_IMAGING:-}" = 1 ]; then
  echo "python-tests: the drawn Home's packer tests need ${webp}, which this python3 lacks (LONGROAD_REQUIRE_IMAGING=1)" >&2
  failed=1
else
  echo "python-tests: the drawn Home's packer tests skipped: this python3 has no ${webp}"
fi
exit "${failed}"
