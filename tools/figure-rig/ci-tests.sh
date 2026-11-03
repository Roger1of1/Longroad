#!/bin/bash
# FigureRig's and SceneEngine's tests on Linux, quickly: a scratch SwiftPM package outside the repository
# (FIGURE_TESTS_DIR, default $TMPDIR/longroad-figure-tests) that declares only VitalsCore, SceneEngine, FigureRig, TestSupport
# and the two test targets, as tools/linux-check/Package.swift.linux declares them, over the repository's own folders (linked,
# so the tests' #filePath finds the fixtures, clips and docs they read). For CI (.github/workflows/figure-linux.yml) and for a
# quick look before the full tools/linux-check/run.sh, which builds every pure package and test target (about four times the
# work). Arguments go to `swift test` (e.g. --filter MeshTests).
#
#   tools/figure-rig/ci-tests.sh [swift test arguments]
set -euo pipefail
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
swift test --no-parallel --skip-build "$@" > test.log 2>&1
status=$?
set -e
grep -E "^✘ Test .* failed after" test.log | grep -v "^✘ Test run with" || true
tail -1 test.log
if [ "$status" != 0 ] || ! grep -qE "^✔ Test run with" test.log; then
    echo "ci-tests: tests failed or did not finish, status $status (log: $WORK/test.log)" >&2
    exit 1
fi
