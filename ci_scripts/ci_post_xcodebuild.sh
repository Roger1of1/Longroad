#!/bin/sh
# Xcode Cloud runs this after each xcodebuild command (docs/xcode-cloud.md). After a test action's build for testing, it runs
# the package's unit tests on the macOS host with SwiftPM, as tools/mac-close-out.sh does (the LongroadKit-Package scheme would
# run them on an iOS simulator instead), so a failing unit test fails the workflow. In a workflow's environment,
# LONGROAD_PACKAGE_TESTS=0 skips them and DV_SLOW_TESTS=1 runs the full suite (about 15 minutes more).
# On a failure the end of this script's log names the errors and failing tests, so the log's last screen is enough to act on.
set -e
case "${CI_XCODEBUILD_ACTION:-}" in
    build-for-testing) ;;
    *)
        echo "ci_post_xcodebuild: action '${CI_XCODEBUILD_ACTION:-}', no package tests after it"
        exit 0
        ;;
esac
if [ "${CI_XCODEBUILD_EXIT_CODE:-0}" != 0 ]; then
    echo "ci_post_xcodebuild: the build for testing failed, package tests not run"
    exit 0
fi
if [ "${LONGROAD_PACKAGE_TESTS:-1}" = 0 ]; then
    echo "ci_post_xcodebuild: LONGROAD_PACKAGE_TESTS=0, package tests skipped"
    exit 0
fi
cd "$CI_PRIMARY_REPOSITORY_PATH"
xcodebuild -version || true
swift --version || true
LOG=$(mktemp -t longroad-swift-test)
echo "== swift test --no-parallel (DV_SLOW_TESTS=${DV_SLOW_TESTS:-0}), full output in $LOG and below"
set +e
swift test --no-parallel > "$LOG" 2>&1
status=$?
set -e
cat "$LOG"
if [ "$status" != 0 ]; then
    echo "== swift test exited with status $status. Compiler errors, crashes and failing tests (at most 80 lines):"
    grep -E "error:|Fatal error|unexpected signal|recorded an issue|failed after|Test Case .* failed" "$LOG" \
        | grep -v "Test run with" | sort -u | head -80 || true
    echo "== The run's summary:"
    grep -E "Test run with|Executed [0-9]+ tests" "$LOG" | tail -3 || true
    exit "$status"
fi
