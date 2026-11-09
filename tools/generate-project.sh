#!/usr/bin/env bash
# Generates Longroad.xcodeproj (xcodegen).
#
# The `.xcodeproj` is generated (.gitignore) and its pbxproj is never edited by hand: change project.yml and run this again.
# It injects three environment variables for project.yml's ${…} substitutions:
#   MARKETING_VERSION        ← the VERSION file at the repository root (the package version, one value for both targets)
#   CURRENT_PROJECT_VERSION  ← the build number, from the first of (8 November 2026; the commit count alone depended on the
#                              clone: a shallow clone gave 1025 where Roger's Mac gave 1429 for the same commit):
#                                1. LONGROAD_BUILD_NUMBER, when set (a whole number);
#                                2. CI_BUILD_NUMBER, Xcode Cloud's own build number (set its "next build number" above the
#                                   floor below before an Xcode Cloud archive is uploaded);
#                                3. the commit count of HEAD, in a full clone only: a shallow clone stops here with a message
#                                   (`git fetch --unshallow`, or set LONGROAD_BUILD_NUMBER);
#                              Internal adds ".1" and Beta ".2" (project.yml).
#   DEVELOPMENT_TEAM         ← the caller's environment, for device builds; empty otherwise (simulator builds need none)
# The floor: the highest build number uploaded to App Store Connect so far, the largest whole number in the first column of
# docs/release/builds.md. A number at or below it cannot be uploaded again for the same version. It is a warning for
# simulator and test builds, and an error with LONGROAD_REQUIRE_UPLOADABLE=1 (tools/testflight-upload.sh sets it).
set -euo pipefail

cd "$(dirname "$0")/.."

if ! command -v xcodegen >/dev/null 2>&1; then
    echo "缺 xcodegen：brew install xcodegen" >&2
    exit 1
fi

MARKETING_VERSION="$(tr -d '[:space:]' < VERSION)"
if [[ ! "$MARKETING_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "VERSION 文件不是 x.y.z：'$MARKETING_VERSION'" >&2
    exit 1
fi

if [[ -n "${LONGROAD_BUILD_NUMBER:-}" ]]; then
    CURRENT_PROJECT_VERSION=$LONGROAD_BUILD_NUMBER
    BUILD_NUMBER_SOURCE="LONGROAD_BUILD_NUMBER"
elif [[ -n "${CI_BUILD_NUMBER:-}" ]]; then
    CURRENT_PROJECT_VERSION=$CI_BUILD_NUMBER
    BUILD_NUMBER_SOURCE="Xcode Cloud's CI_BUILD_NUMBER"
else
    if ! SHALLOW=$(git rev-parse --is-shallow-repository 2>/dev/null); then
        echo "generate-project: no git repository here to count commits in; set LONGROAD_BUILD_NUMBER=<build number>" >&2
        exit 1
    fi
    if [[ "$SHALLOW" != false ]]; then
        echo "generate-project: this clone is shallow, so its commit count is not the build number a full clone gives" >&2
        echo "  (it once gave 1025 where the Mac gave 1429). Run 'git fetch --unshallow', or set LONGROAD_BUILD_NUMBER." >&2
        exit 1
    fi
    CURRENT_PROJECT_VERSION=$(git rev-list --count HEAD)
    BUILD_NUMBER_SOURCE="the commit count of HEAD"
fi
if [[ ! "$CURRENT_PROJECT_VERSION" =~ ^[1-9][0-9]*$ ]]; then
    echo "generate-project: the build number from $BUILD_NUMBER_SOURCE is not a whole number above 0: '$CURRENT_PROJECT_VERSION'" >&2
    exit 1
fi

# The floor (docs/release/builds.md): the first cell of each table row, its whole-number part (1446.2 counts as 1446).
FLOOR=0
if [[ -f docs/release/builds.md ]]; then
    FLOOR=$(awk -F '|' '/^\| *[0-9]/ { cell = $2; gsub(/[^0-9.]/, "", cell); sub(/\..*/, "", cell); if (cell + 0 > max) max = cell + 0 }
        END { print max + 0 }' docs/release/builds.md)
fi
if (( CURRENT_PROJECT_VERSION <= FLOOR )); then
    MESSAGE="build number $CURRENT_PROJECT_VERSION (from $BUILD_NUMBER_SOURCE) is not above $FLOOR, the highest uploaded so far (docs/release/builds.md)"
    if [[ "${LONGROAD_REQUIRE_UPLOADABLE:-}" = 1 ]]; then
        echo "generate-project: $MESSAGE; App Store Connect would refuse it. Set LONGROAD_BUILD_NUMBER above $FLOOR." >&2
        exit 1
    fi
    echo "generate-project: warning: $MESSAGE; fine for the simulator, not for an upload" >&2
fi

export MARKETING_VERSION CURRENT_PROJECT_VERSION
export DEVELOPMENT_TEAM="${DEVELOPMENT_TEAM:-}"

xcodegen generate --spec project.yml --quiet
echo "已生成 Longroad.xcodeproj（MARKETING_VERSION=${MARKETING_VERSION} CURRENT_PROJECT_VERSION=${CURRENT_PROJECT_VERSION}，from ${BUILD_NUMBER_SOURCE}）"
