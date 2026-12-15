#!/bin/bash
# The Linux self-check in the cloud: syncs the working tree's Sources / Tests / App / docs into a worktree that holds only the
# pure-logic packages and the replay lab (Package.swift.linux; Ingestion takes only the files with pure imports), builds and
# runs the tests.
# Usage: tools/linux-check/run.sh [swift test arguments, such as --filter InsightsTests]; run setup-swift.sh first.
# Every failure counts. Since TS-4 (1 November 2026) the bitwise fingerprint tests carry a glibc value beside the macOS one
# (`Tests/TestSupport/PlatformFingerprint.swift`: Linux and macOS round some libm results differently in the last place, B3), and
# the decisions they feed are pinned once for both platforms, so the run is expected to be fully green. The macOS values stay the
# authority; official numbers come from macOS.
# Slow type-checks (12 November 2026): after the build, typecheck-time.py type-checks every module again with the frontend's
# timing warnings and fails the run on an expression or function body over its limits (the Mac's type checker rejects what
# Linux's accepts slowly), about 1.5 minutes; LINUX_CHECK_TYPECHECK_TIME=0 skips it for a quick filtered run, never before a
# Mac round.
set -euo pipefail
ROOT=$(git -C "$(dirname "$0")" rev-parse --show-toplevel)
CHECK=${LINUX_CHECK_DIR:-/tmp/longroad-linux-check}
export PATH=/opt/swift-root/usr/bin:$PATH
# The Field Notebook's marks and color tokens (D-UI-9): the build goes on only when Shared/Notebook.xcassets (imagesets and
# colorsets) matches the generator byte for byte (the exported files are never edited by hand; Linux's output is the
# authority, see tools/notebook-icons/README.md).
if ! python3 "$ROOT/tools/notebook-icons/build.py" --check; then
    exit 1
fi
# The figure's art from the parts lab (examples/character-parts-lab/art, 28 October 2026): the rig's generated table (standard
# library only), and the app's part images and their table when this Python has numpy and Pillow.
if ! python3 -I "$ROOT/tools/figure-rig/gen_art.py" --lab "$ROOT/examples/character-parts-lab" --check; then
    exit 1
fi
python3 -I "$ROOT/tools/figure-rig/sync_clips.py" --lab "$ROOT/examples/character-parts-lab" --check || exit 1   # the rig's bundled clips
if python3 -I -c "import numpy, PIL.Image" 2> /dev/null; then
    # Her parts with the joint lines softened (9 November 2026), which the app's images are made from.
    if ! python3 -I "$ROOT/examples/character-parts-lab/tools/joint_lines.py" --check; then
        exit 1
    fi
    if ! python3 -I "$ROOT/tools/watercolor-art/build_figure_parts.py" --check; then
        exit 1
    fi
elif [ "${LONGROAD_REQUIRE_IMAGING:-}" = 1 ]; then
    echo "build_figure_parts --check needs numpy and Pillow, which this python3 lacks (LONGROAD_REQUIRE_IMAGING=1)" >&2
    exit 1
else
    echo "build_figure_parts --check skipped: this python3 has no numpy and Pillow"
fi
# The Python tools' own tests (20 November 2026, review B-8): the simulator check's and the widget bake's
# (tools/linux-check/python-tests.sh; the bake's are skipped without numpy, Pillow and fontTools unless
# LONGROAD_REQUIRE_IMAGING=1), about a minute. LINUX_CHECK_PYTHON_TESTS=0 skips them for a quick filtered run.
if [ "${LINUX_CHECK_PYTHON_TESTS:-1}" != 0 ]; then
    "$ROOT/tools/linux-check/python-tests.sh" || exit 1
else
    echo "linux-check: the Python tools' tests are skipped (LINUX_CHECK_PYTHON_TESTS=0)"
fi
if [ ! -d "$CHECK" ]; then
    git -C "$ROOT" worktree add --detach "$CHECK" HEAD -q
fi
# examples/: the source guards scan it too (ThirdPartyDependencyGuardTests), and the parts lab lives there since 28 October 2026.
# ci_scripts/: the Xcode Cloud scripts, checked by ProjectSchemeGuardTests.
for d in Sources Tests App Widget Shared UITests tools docs examples ci_scripts; do rsync -a --delete "$ROOT/$d/" "$CHECK/$d/"; done
cp "$ROOT/tools/linux-check/Package.swift.linux" "$CHECK/Package.swift"
# The source guards read the project's declarations (ThirdPartyDependencyGuardTests); the real Package.swift is read only on
# the Mac (this is the Linux manifest).
cp "$ROOT/project.yml" "$CHECK/project.yml"
# HealthKitSource's stand-in for os (Package.swift.linux's `os` target).
mkdir -p "$CHECK/Sources/os"
cp "$ROOT/tools/linux-check/os-shim/os.swift" "$CHECK/Sources/os/"
# The system SQLite as the module `SQLite3` (Package.swift.linux's `SQLite3` target, 9 November 2026): Storage's index step and
# its tests build here when libsqlite3-dev's header is installed (setup-swift.sh installs it), and are left out otherwise.
mkdir -p "$CHECK/Sources/SQLite3"
cp "$ROOT/tools/linux-check/sqlite3-shim/module.modulemap" "$ROOT/tools/linux-check/sqlite3-shim/shim.h" "$CHECK/Sources/SQLite3/"
if [ ! -f /usr/include/sqlite3.h ]; then
    echo "linux-check: no /usr/include/sqlite3.h (apt-get install libsqlite3-dev): the store index tests are left out of this run"
fi
cd "$CHECK"
# The manifest picks its files from the folders when it is evaluated (Package.swift.linux), and SwiftPM's manifest cache looks
# only at the manifest's own text: a newly added pure file or test would not be built (only an "unhandled" warning). So the
# manifest is evaluated afresh every time.
if ! swift build --build-tests --manifest-cache none > build.log 2>&1; then
    grep -E "error:" build.log | sort -u | head -40
    exit 1
fi
# The tests run either way; an offender fails the run at the end.
typecheck_time=0
if [ "${LINUX_CHECK_TYPECHECK_TIME:-1}" != 0 ]; then
    python3 -I "$ROOT/tools/linux-check/typecheck-time.py" package "$CHECK" || typecheck_time=1
else
    echo "linux-check: the slow type-check guard is skipped (LINUX_CHECK_TYPECHECK_TIME=0)"
fi
set +e
swift test --no-parallel --skip-build --manifest-cache none "$@" > test.log 2>&1
status=$?
set -e
failed=$( { grep -E "^✘ Test .* failed after" test.log | grep -v "^✘ Test run with" | sed -E 's/ failed after.*//'
    grep -E "^Test Case .* failed" test.log; } | sort -u || true)
[ -z "$failed" ] || echo "$failed"
tail -1 test.log
# Exit 1 on any failed test (there are no known failures since TS-4, see above), on a run that failed without naming a test, and
# on a run that never reached its summary (a crash): the full log is $CHECK/test.log. Known issues (`withKnownIssue`) are not
# failures and do not count.
if [ -n "$failed" ]; then
    echo "linux-check: failed tests (log: $CHECK/test.log)" >&2
    exit 1
fi
if [ "$status" != 0 ]; then
    echo "linux-check: swift test exited with status $status without naming a failed test (log: $CHECK/test.log)" >&2
    exit 1
fi
# A run that traps ends before Swift Testing prints its summary. Every finished run prints the summary line, so its absence is a
# crash even when no test was named.
if ! grep -qE "^(✔|✘) Test run with" test.log; then
    echo "linux-check: the run ended before the Swift Testing summary, status $status (a crash?): log $CHECK/test.log" >&2
    exit 1
fi
if [ "$typecheck_time" != 0 ]; then
    echo "linux-check: slow type-checks, listed after the build above (logs: $CHECK/typecheck-time/)" >&2
    exit 1
fi
