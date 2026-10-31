#!/bin/sh
# Xcode Cloud runs this after each xcodebuild command (docs/xcode-cloud.md). After a test action's build for testing, it runs
# the package's unit tests on the macOS host with SwiftPM, as tools/mac-close-out.sh does (the LongroadKit-Package scheme would
# run them on an iOS simulator instead), so a failing unit test fails the workflow. In a workflow's environment,
# LONGROAD_PACKAGE_TESTS=0 skips them and DV_SLOW_TESTS=1 runs the full suite (about 15 minutes more).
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
echo "== swift test --no-parallel (DV_SLOW_TESTS=${DV_SLOW_TESTS:-0})"
swift test --no-parallel
