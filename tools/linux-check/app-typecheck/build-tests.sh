#!/bin/bash
# Step 5 (8 November 2026): the Mac-only test targets and package bodies, type-checked against the stubs with Swift Testing, as
# `swift test` builds them on the Mac (DEBUG). Before this, sessions ran these checks by hand and no script did; a test that does
# not compile on the Mac costs a 40-minute round. Run after build-real.sh, build-sys.sh, build-upper.sh and build-ui.sh (they emit
# the packages for testing, so that `@testable import` works here).
#
#   - full bodies of the Mac-only packages that build-sys.sh emits without them: Storage (SwiftData macros expanded by
#     prep-storage.py), WhoopClient, HealthKitSource, Ingestion; and InspectCore (with CalibrationTrial and ForecastScoring, API
#     only: their bodies run on Linux in tools/linux-check/run.sh);
#   - the test targets: AppCoreTests, AppPresentationTests, WidgetCoreTests, InspectCoreTests, WhoopClientTests, StorageTests and
#     IngestionTests (every file; Linux runs only their Foundation-only ones), HealthKitSourceTests (its HealthKit files) and
#     VitalsCoreTests (its Mac-only file, USFederalHolidaysTests.swift, with the rest). SceneRenderingTests is build-ui.sh's.
#
# Usage: build-tests.sh [check ...]   (default: all; a check is a test target's name, or StorageBodies, WhoopClientBodies,
# HealthKitSourceBodies, IngestionBodies)
# Exit status 0 only when every check has 0 errors and 0 warnings. Logs in $OUT/logs/tests-<name>.log.
# shellcheck disable=SC1091,SC2046,SC2086 # env.sh is sourced from this folder; $(src …) and $(tests …) are file lists (no
# spaces); $TIMING is two flag pairs (env.sh).
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
source "$HERE/env.sh"
M=$OUT/mods
S=$HERE/stubs
G=$OUT/gen
LOG=$OUT/logs
mkdir -p "$M" "$G" "$LOG"
src() { find "$WT/Sources/$1" -name '*.swift' | sort; }
tests() { find "$WT/Tests/$1" -name '*.swift' | sort; }
wanted() { [ -z "$SELECTED" ] || [[ " $SELECTED " == *" $1 "* ]]; }
SELECTED="$*"
status=0

# One check: rc, errors and warnings; the bar is zero for each (swiftc exits 0 with warnings).
report() {  # report <name> <rc> (STARTED: the check's start, in $SECONDS)
    local name=$1 rc=$2 log="$LOG/tests-$1.log" errors warnings
    errors=$(grep -cE '^(/|<unknown>).*error:' "$log")
    warnings=$(grep -cE '^(/|<unknown>).*warning:' "$log")
    echo "-- $name: rc=$rc errors=$errors warnings=$warnings ($((SECONDS - STARTED)) s)"
    grep -E '^(/|<unknown>).*(error|warning):' "$log" | sort -u | awk 'NR <= 40'
    if [ "$rc" != 0 ] || [ "$errors" != 0 ] || [ "$warnings" != 0 ]; then status=1; fi
}
emit() {  # emit <module> <swiftc arguments...>: API only, for testing
    local name=$1; shift; STARTED=$SECONDS
    "$SW" -parse-as-library -swift-version "${MODE:-6}" -I "$M" -emit-module -module-name "$name" -enable-testing $TIMING \
        ${SKIP:+-Xfrontend -experimental-skip-all-function-bodies} -emit-module-path "$M/$name.swiftmodule" "$@" \
        > "$LOG/tests-$name.log" 2>&1
    local rc=$?
    report "$name" "$rc"
    [ "$rc" = 0 ] || { echo "build-tests: could not emit $name"; exit 2; }
}
# `import Foundation` on the Mac is more than swift-corelibs-foundation: the Darwin-only surface (AppleFoundation, as
# typecheck.sh imports it for the App), and Security, which Darwin's Foundation re-exports (NSURLCredential.h imports it;
# `SecRandomCopyBytes` needs no `import Security`). Both are imported into every file here.
check() {  # check <name> <swiftc arguments...>: full bodies, DEBUG, as swift test builds them
    local name=$1; shift; STARTED=$SECONDS
    "$SW" -typecheck -continue-building-after-errors -parse-as-library -swift-version 6 -D DEBUG -I "$M" -module-name "$name" $TIMING \
        -Xfrontend -import-module -Xfrontend AppleFoundation -Xfrontend -import-module -Xfrontend Security \
        "$@" > "$LOG/tests-$name.log" 2>&1
    report "$name" $?
}
prep() {  # prep <dir> <files...>: SwiftData macros expanded, into $G/<dir>/
    local dir=$G/tests-$1 f; shift
    rm -rf "$dir"; mkdir -p "$dir"
    local relative
    for f in "$@"; do
        relative=${f#"$WT"/}
        python3 "$HERE/prep-storage.py" "$f" "$dir/${relative//\//__}"
    done
}

# Stubs and pure packages the tests need beyond the earlier steps' (API only).
MODE=5 SKIP=1 emit CoreData "$S/CoreData.swift"
SKIP=1 emit TestSupport $(tests TestSupport)
SKIP=1 emit CalibrationTrial $(src CalibrationTrial)
SKIP=1 emit ForecastScoring $(src ForecastScoring)
# InspectCore: never compiled off the Mac before; emitted with its bodies.
emit InspectCore $(src InspectCore)

# The Mac-only packages' bodies (build-sys.sh emits their API only).
if wanted StorageBodies; then prep Storage $(src Storage); check StorageBodies "$G"/tests-Storage/*.swift; fi
if wanted WhoopClientBodies; then check WhoopClientBodies $(src WhoopClient) "$S/LinuxNetworking.swift"; fi
if wanted HealthKitSourceBodies; then check HealthKitSourceBodies $(src HealthKitSource); fi
if wanted IngestionBodies; then check IngestionBodies $(src Ingestion) "$S/BundleModule.swift" "$S/LinuxNetworking.swift"; fi

# The test targets.
for target in AppCoreTests AppPresentationTests WidgetCoreTests InspectCoreTests WhoopClientTests HealthKitSourceTests VitalsCoreTests; do
    if wanted "$target"; then check "$target" $(tests "$target"); fi
done
if wanted StorageTests; then prep StorageTests $(tests StorageTests); check StorageTests "$G"/tests-StorageTests/*.swift; fi
if wanted IngestionTests; then prep IngestionTests $(tests IngestionTests); check IngestionTests "$G"/tests-IngestionTests/*.swift; fi
exit $status
