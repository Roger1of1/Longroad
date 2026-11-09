#!/bin/bash
# FigureRig's and SceneEngine's tests on Linux, quickly: a scratch SwiftPM package outside the repository
# (FIGURE_TESTS_DIR, default $TMPDIR/longroad-figure-tests) that declares only VitalsCore, SceneEngine, FigureRig, TestSupport
# and the two test targets, as tools/linux-check/Package.swift.linux declares them, over the repository's own folders (linked,
# so the tests' #filePath finds the fixtures, clips and docs they read). For CI (.github/workflows/figure-linux.yml) and for a
# quick look before the full tools/linux-check/run.sh, which builds every pure package and test target (about four times the
# work). Arguments go to `swift test` (e.g. --filter MeshTests).
#
#   tools/figure-rig/ci-tests.sh [--small-stack] [swift test arguments]
#
# --small-stack runs the tests (not the build) under `ulimit -s 512`: on Apple platforms Swift concurrency's worker threads,
# where Swift Testing runs the tests, have 512 KB stacks, and Linux threads take RLIMIT_STACK (8 MB by default). An
# unoptimized test build that copies large values into many frames overflows only the small stack: the Mac rounds of
# November 2026 died with SIGBUS in `ActionPlayerTests` (fixed in 7bf292f6), and this reproduces it on Linux (SIGSEGV).
set -euo pipefail
SMALL_STACK=0
STACK_NOTE=""
if [ "${1:-}" = --small-stack ]; then
    SMALL_STACK=1
    STACK_NOTE="; with 512 KB stacks"
    shift
fi
# The toolchain tools/linux-check/setup-swift.sh installs, as run.sh uses it.
export PATH=/opt/swift-root/usr/bin:$PATH
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
WORK=${FIGURE_TESTS_DIR:-${TMPDIR:-/tmp}/longroad-figure-tests}
mkdir -p "$WORK"
for d in Sources Tests App Widget Shared UITests tools docs examples ci_scripts; do
    ln -sfn "$ROOT/$d" "$WORK/$d"
done
ln -sf "$ROOT/project.yml" "$WORK/project.yml"
cat > "$WORK/Package.swift" <<'MANIFEST'
// swift-tools-version: 6.2
import PackageDescription

// Written by tools/figure-rig/ci-tests.sh: the figure's packages and tests, declared as tools/linux-check/Package.swift.linux does.
let package = Package(
    name: "FigureTests",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "TestSupport", path: "Tests/TestSupport"),
        .target(name: "VitalsCore", resources: [.process("Resources")]),
        .target(name: "SceneEngine", dependencies: ["VitalsCore"]),
        .target(name: "FigureRig", resources: [.process("Resources")]),
        .testTarget(name: "SceneEngineTests", dependencies: ["SceneEngine", "VitalsCore", "TestSupport"]),
        .testTarget(name: "FigureRigTests", dependencies: ["FigureRig"]),
    ]
)
MANIFEST
cd "$WORK"
if ! swift build --build-tests > build.log 2>&1; then
    { grep -E "error:" build.log || tail -20 build.log; } | sort -u | awk 'NR <= 40'
    echo "ci-tests: the build failed (log: $WORK/build.log)" >&2
    exit 1
fi
set +e
if [ "$SMALL_STACK" = 1 ]; then
    # The limit is set in a subshell, so it holds for this test run and its threads only.
    (ulimit -s 512 && swift test --no-parallel --skip-build ${1+"$@"}) > test.log 2>&1
else
    swift test --no-parallel --skip-build ${1+"$@"} > test.log 2>&1
fi
status=$?
set -e
grep -E "^✘ Test .* failed after" test.log | grep -v "^✘ Test run with" || true
tail -1 test.log
if [ "$status" != 0 ] || ! grep -qE "^✔ Test run with" test.log; then
    echo "ci-tests: tests failed or did not finish, status $status (log: $WORK/test.log)$STACK_NOTE" >&2
    # A run that died names its signal and what was running (tools/swift-test-triage.sh).
    "$ROOT/tools/swift-test-triage.sh" signal test.log | sed 's/^/ci-tests: the test process died with signal /' >&2 || true
    "$ROOT/tools/swift-test-triage.sh" unfinished test.log | sed 's/^/ci-tests: started and never finished: /' >&2 || true
    exit 1
fi
