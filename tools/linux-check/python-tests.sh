#!/bin/bash
# The Python tools' own tests (20 November 2026, review B-8 and D-2: neither suite ran in any routine check, so a hand edit of
# the bake's table or of the simulator check's analysis broke nothing that anyone saw):
#   - the simulator check's (tools/widget-sim-check/tests: the analysis and its verdict, film.py, the movies' recorder, reader and
#     judge, the script itself with stand-ins for the Mac's tools, the names the UI test relies on); standard library only, so they
#     run on the Mac's own python3 too;
#   - the Mac's build lock's (tools/mac-build-lock/tests, 27 November 2026: tools/mac-build-lock.sh with real processes as its
#     owners); standard library only;
#   - the T7's build volume's (tools/mac-build-volume/tests, 28 November 2026: tools/mac-build-volume.sh with a stand-in for
#     hdiutil, and where tools/mac-close-out.sh and tools/testflight-upload.sh stop when the volume cannot be had); standard
#     library only;
#   - the Mac kept awake (tools/mac-stay-awake/tests, 30 November 2026: tools/mac-stay-awake.sh with a stand-in caffeinate, and
#     where the three build scripts call it); standard library only;
#   - the room on the Mac's own disk (tools/mac-disk-room/tests, 6 December 2026: tools/mac-disk-room.sh with a stand-in df
#     and a scratch HOME: what it clears, what it only names, and the one command it prints); standard library only;
#   - the Mac steps' own report (tools/mac-report/tests, 19 December 2026: tools/mac-report.sh with a bare repository for
#     the remote, what it takes out of every line, and what the round, the archive and the simulator check leave on the
#     branch on each way out); standard library only;
#   - the one line from the checks to the upload window (tools/mac-beta/tests, 28 December 2026: tools/mac-beta.sh with
#     stand-ins for the round, the widget's check and the archive: which step runs, in which order, what it waits for);
#     standard library only;
#   - the release harness (tools/release-harness/tests, 28 December 2026: tools/check-release-harness.sh on a stand-in bundle, with
#     stand-ins for plutil and nm: Release is asked for everything the Beta is asked for); standard library only;
#   - the drawn figure's moves table (tools/drawn-moves/tests, 2 December 2026: moves.py, the one reader the app's packer and
#     the widget's bake share, its seeded draws the app's); standard library only;
#   - the round's screenshots kept when unchanged (tools/screenshot-diff/tests, 6 December 2026: its PNG reader against
#     textbook-filtered pictures, its verdict, `keep` in a git checkout, and where tools/mac-close-out.sh calls it); standard
#     library only;
#   - the UI tests whose app the simulator did not start (tools/ui-again/tests, 30 December 2026: which they are, what their second
#     run settles, and what it does not); standard library only;
#   - the repository's hygiene (tools/repo-check/tests, 6 December 2026: each check on a small checkout, and this checkout
#     clean: no conflict marker, broken link, secret, file over 5 MiB or Python the Mac's 3.9 cannot run); standard library
#     only;
#   - what the Linux run of the Mac-only tests calls new (tools/linux-check/app-tests/tests, 28 December 2026: judge.py on made-up
#     results); standard library only;
#   - the Linux package's tests side by side (tools/linux-check/tests, 29 December 2026: run-tests.py with a stand-in bundle: the
#     order, what it calls failed, a target that crashes or leaves tests out); standard library only;
#   - the drawn Home's packer (tools/drawn-home/tests, 1 December 2026), which needs numpy and a Pillow that writes WebP,
#     skipped likewise;
#   - the coast's bake (tools/coast/tests, 25 December 2026: its lights' arithmetic, its strips' joins, App/Coast/ and Widget/Coast/
#     against the sources) and the words over it (26 December: ink.py's zones, inks and places are the app's); with the packer's,
#     skipped likewise;
#   - the table of the living widget's life (tools/widget-bake/tests/test_life.py, 26 December 2026): it fits together with the packs there are;
#   - the living widget's bake (tools/widget-bake/tests/test_clip_bake.py, 26 December 2026), which the film's stands on: what each lane reads, the joins;
#   - the widget's film (tools/widget-film/tests, 1 January 2027): the score, its rules and the change of the person (test_film.py), the small acts
#     made from the drawings (test_small_acts.py), and the fonts with what a phone reads out of them (test_fonts.py; the small bake in it needs
#     HarfBuzz too, and is skipped without); three to four minutes, with the widget bake's, skipped likewise;
#   - the sky's pieces (tools/watercolor-art/tests, 26 December 2026: the package's files are what build_sky_pieces.py paints,
#     within their weight, and the paint says what the picture means: how much of the light the cloud hides, and how light and
#     dark each stands on its sky); with the packer's, skipped likewise;
#   - the widget bake's (tools/widget-bake/tests/test_widget_bake.py), and the moving ground's (test_ground_bake.py, 26 December 2026:
#     its places, the painted strip, its font's rules, his planted shoe), which need numpy, Pillow and fontTools: skipped with a
#     line saying so when this python3 lacks one, and a failure instead when LONGROAD_REQUIRE_IMAGING=1 (the CI workflow).
# Run by tools/linux-check/run.sh, tools/mac-close-out.sh and .github/workflows/tools-linux.yml; PYTHON picks the interpreter
# (default python3). Prints one line a suite ("python-tests: ..."), and a failing suite's red tests and last lines. Exit 1 when a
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
    grep -E '^(FAIL|ERROR): ' "${log}" || true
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
suite "the room on the Mac's own disk (tools/mac-disk-room/tests)" mac-disk-room \
  "${PYTHON}" -I -B -m unittest discover -s "${ROOT}/tools/mac-disk-room/tests" -p 'test_*.py'
suite "the Mac steps' own report (tools/mac-report/tests)" mac-report \
  "${PYTHON}" -I -B -m unittest discover -s "${ROOT}/tools/mac-report/tests" -p 'test_*.py'
suite "one line from the checks to the upload window (tools/mac-beta/tests)" mac-beta \
  "${PYTHON}" -I -B -m unittest discover -s "${ROOT}/tools/mac-beta/tests" -p 'test_*.py'
suite "the release harness (tools/release-harness/tests)" release-harness \
  "${PYTHON}" -I -B -m unittest discover -s "${ROOT}/tools/release-harness/tests" -p 'test_*.py'
suite "the drawn figure's moves table (tools/drawn-moves/tests)" drawn-moves \
  "${PYTHON}" -I -B -m unittest discover -s "${ROOT}/tools/drawn-moves/tests" -p 'test_*.py'
suite "the table of the living widget's life (tools/widget-bake/tests)" widget-life "${PYTHON}" -I -B "${ROOT}/tools/widget-bake/tests/test_life.py"
suite "the round's screenshots kept when unchanged (tools/screenshot-diff/tests)" screenshot-diff \
  "${PYTHON}" -I -B -m unittest discover -s "${ROOT}/tools/screenshot-diff/tests" -p 'test_*.py'
suite "the UI tests whose app the simulator did not start (tools/ui-again/tests)" ui-again \
  "${PYTHON}" -I -B -m unittest discover -s "${ROOT}/tools/ui-again/tests" -p 'test_*.py'
suite "the repository's hygiene (tools/repo-check/tests)" repo-check \
  "${PYTHON}" -I -B -m unittest discover -s "${ROOT}/tools/repo-check/tests" -p 'test_*.py'
suite "the Mac-only tests run on Linux (tools/linux-check/app-tests/tests)" app-tests \
  "${PYTHON}" -I -B -m unittest discover -s "${ROOT}/tools/linux-check/app-tests/tests" -p 'test_*.py'
suite "the Linux package's tests side by side (tools/linux-check/tests)" linux-check \
  "${PYTHON}" -I -B -m unittest discover -s "${ROOT}/tools/linux-check/tests" -p 'test_*.py'

missing=$("${PYTHON}" -I -c 'import importlib.util as u; print(" ".join(m for m in ("numpy", "PIL", "fontTools") if u.find_spec(m) is None))')
if [ -z "${missing}" ]; then
  suite "the widget bake (tools/widget-bake/tests)" widget-bake "${PYTHON}" -I -B "${ROOT}/tools/widget-bake/tests/test_widget_bake.py"
  suite "the living widget's bake (tools/widget-bake/tests)" widget-clips "${PYTHON}" -I -B "${ROOT}/tools/widget-bake/tests/test_clip_bake.py"
  suite "the ground that moves (tools/widget-bake/tests)" widget-ground "${PYTHON}" -I -B "${ROOT}/tools/widget-bake/tests/test_ground_bake.py"
  suite "the widget's film (tools/widget-film/tests)" widget-film "${PYTHON}" -I -B "${ROOT}/tools/widget-film/tests/test_film.py"
  suite "the film's small acts (tools/widget-film/tests)" film-acts "${PYTHON}" -I -B "${ROOT}/tools/widget-film/tests/test_small_acts.py"
  suite "the film's fonts (tools/widget-film/tests)" film-fonts "${PYTHON}" -I -B "${ROOT}/tools/widget-film/tests/test_fonts.py"
elif [ "${LONGROAD_REQUIRE_IMAGING:-}" = 1 ]; then
  echo "python-tests: the widget bake's tests and the film's need ${missing}, which this python3 lacks (LONGROAD_REQUIRE_IMAGING=1)" >&2
  failed=1
else
  echo "python-tests: the widget bake's tests and the film's skipped: this python3 has no ${missing} (tools/widget-bake/bake.sh's PINS line names the versions)"
fi

# The drawn Home's packer (tools/drawn-home, 1 December 2026) and the coast's bake (tools/coast, 25 December 2026): numpy and a
# Pillow that writes WebP; skipped likewise.
webp=$("${PYTHON}" -I -c 'import importlib.util as u
if u.find_spec("numpy") is None or u.find_spec("PIL") is None: print("numpy or PIL")
else:
    from PIL import features
    print("" if features.check("webp") else "WebP in Pillow")')
if [ -z "${webp}" ]; then
  suite "the drawn Home's packer (tools/drawn-home/tests)" drawn-home "${PYTHON}" -I -B "${ROOT}/tools/drawn-home/tests/test_pack.py"
  suite "the drawn figure's road (tools/drawn-home/tests)" drawn-road "${PYTHON}" -I -B "${ROOT}/tools/drawn-home/tests/test_road.py"
  suite "the coast's bake (tools/coast/tests)" coast "${PYTHON}" -I -B "${ROOT}/tools/coast/tests/test_bake.py"
  suite "the words over the coast (tools/coast/tests)" coast-ink "${PYTHON}" -I -B "${ROOT}/tools/coast/tests/test_ink.py"
  suite "the sky's pieces (tools/watercolor-art/tests)" sky-pieces "${PYTHON}" -I -B "${ROOT}/tools/watercolor-art/tests/test_sky_pieces.py"
elif [ "${LONGROAD_REQUIRE_IMAGING:-}" = 1 ]; then
  echo "python-tests: the drawn Home's packer tests, the coast's and the sky's pieces' need ${webp}, which this python3 lacks (LONGROAD_REQUIRE_IMAGING=1)" >&2
  failed=1
else
  echo "python-tests: the drawn Home's packer tests, the coast's and the sky's pieces' skipped: this python3 has no ${webp}"
fi
exit "${failed}"
