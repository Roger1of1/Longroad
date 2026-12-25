#!/bin/bash
# Step 7 (18 December 2026): the release harness's needles, searched on Linux in object code.
#
# tools/check-release-harness.sh fails a shipping build whose bundle holds one of its needles, byte for byte: a DEBUG harness
# in any of them, what the test builds alone compile in found in the public build, the testers' tools found in Beta. It runs on
# the Mac only: on the round's shipping builds (tools/mac-close-out.sh --with-app) and on the archive, where a finding stops
# tools/testflight-upload.sh with nothing uploaded. So a change that brings a needle's word into a build it must stay out of
# was found a round or an archive later, on Roger's Mac.
#
# This step compiles the App and the Widget to object code here (nothing is linked), against the stub modules and under each
# configuration's compilation conditions, and searches the objects for the harness's own lists by its own rule
# (`check_needles`): NEEDLES in Release, Internal and Beta, RELEASE_ONLY_NEEDLES in Release, RELEASE_AND_BETA_NEEDLES in
# Release and Beta. The objects are made without optimisation, so they hold every literal and every type the configuration
# compiles: more than the Mac's optimised build keeps, never less.
#
# Controls, so that a clean result means something: each needle must be found where its code is compiled in on purpose (the
# every-build needles in Debug, the Release-only ones in Beta and in Internal, the Release-and-Beta ones in Internal). A
# needle found nowhere guards nothing: its word left the source (a renamed type, a renamed key), and the harness would pass a
# build that holds the code. The needles no code holds are listed below, each with the file that does.
#
# Limits. App and Widget code only. Not searched: the packages' object code (the same in every configuration: a package
# cannot see the flags), resources (the strings catalog, Info.plists, tables, fonts, drawings), what Apple's toolchain adds
# to a bundle, and the harness's other parts (privacy manifests, the drawn figure's files). The Mac's check is the one that
# counts; this one finds the common mistake early.
#
# Usage: needles.sh               compile and search (run typecheck.sh first: it prepares src-app / src-widget)
#        needles.sh --self-test   after a clean run: objects put in another configuration's place must be reported
# Exit status: 0 clean (self-test: every case as expected); 1 a finding, a failed control or an object that did not compile.
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
source "$HERE/env.sh"
M=$OUT/mods
LOG=$OUT/logs
OBJ=$OUT/needles
HARNESS=$WT/tools/check-release-harness.sh
mkdir -p "$LOG"

# Needles that no object code holds, each with what does and a tracked file that shows it (checked below, so an entry cannot
# outlive its reason):
#   content  a resource's text: the marker in the TEST-ONLY figure bodies' tables, a drawing's name in the drawn widget's
#            table, the clips' font names in their table;
#   name     a source file's name that is no type's: the DEBUG composition is `extension AppEnvironment`, so the Mac finds
#            this needle only where a build carries debug information (the other DEBUG needles guard the same code).
NOT_IN_CODE=(
    "LONGROAD-TEST-ONLY-FIGURE-BODY content App/Debug/FigureBodies/figure-body-test_elder.json"
    "drawn-standing content Widget/DrawnFigure/drawn-figure.json"
    "LRDrawn content Widget/DrawnFigure/drawn-loops.json"
    "UITestComposition name App/Debug/UITest/UITestComposition.swift"
)

# The harness's three lists, from the script itself (each is one line there).
NEEDLES=()
RELEASE_ONLY_NEEDLES=()
RELEASE_AND_BETA_NEEDLES=()
eval "$(grep -E '^(NEEDLES|RELEASE_ONLY_NEEDLES|RELEASE_AND_BETA_NEEDLES)=\(.*\)$' "$HARNESS")"
if [ "${#NEEDLES[@]}" = 0 ] || [ "${#RELEASE_ONLY_NEEDLES[@]}" = 0 ] || [ "${#RELEASE_AND_BETA_NEEDLES[@]}" = 0 ]; then
    echo "FAIL could not read the three needle lists from tools/check-release-harness.sh (each is expected on one line)"
    exit 1
fi

emit() {  # emit <module> <srcdir> <label> <flags...>
    local module=$1 dir=$2 label=$3; shift 3
    echo "== object $module $label"
    "$SW" -emit-object -wmo -Onone -o "$OBJ/$module-$label.o" -swift-version 6 -module-name "$module" -I "$M" \
        -Xfrontend -import-module -Xfrontend AppleFoundation -Xfrontend -import-module -Xfrontend CoreGraphics \
        "$@" "$dir"/*.swift > "$LOG/needles-$module-$label.log" 2>&1
    local rc=$?
    grep -E '^(/|<unknown>).*error:' "$LOG/needles-$module-$label.log" | sort -u
    echo "   rc=$rc"
    [ "$rc" = 0 ] && [ -s "$OBJ/$module-$label.o" ]
}

holds() {  # holds <dir> <config> <needle>: the needle is in the App's or the Widget's object code of that configuration
    grep -q -a -F -- "$3" "$1/Longroad-$2.o" || grep -q -a -F -- "$3" "$1/LongroadWidget-$2.o"
}

must_hold() {  # must_hold <dir> <config> <needle>: a control
    local dir=$1 config=$2 needle=$3 entry
    for entry in "${NOT_IN_CODE[@]}"; do
        if [ "${entry%% *}" = "$needle" ]; then return 0; fi
    done
    if ! holds "$dir" "$config" "$needle"; then
        echo "FAIL control: needle '$needle' is in no object code of $config, which compiles its code in: it guards nothing"
        FINDINGS=$((FINDINGS + 1))
    fi
}

# Searches the objects in <dir> and prints what it finds; FINDINGS holds the number of findings.
search_objects() {
    local dir=$1 config needle module hits needles
    FINDINGS=0
    # A search over an object that is not there would read as clean.
    for config in debug release internal beta; do
        for module in Longroad LongroadWidget; do
            if [ ! -s "$dir/$module-$config.o" ]; then
                echo "FAIL no object code of $module $config (run needles.sh without arguments first)"
                FINDINGS=$((FINDINGS + 1))
            fi
        done
    done
    if [ "$FINDINGS" != 0 ]; then return 0; fi
    for config in release internal beta; do
        needles=("${NEEDLES[@]}")
        if [ "$config" = release ]; then needles+=("${RELEASE_ONLY_NEEDLES[@]}"); fi
        if [ "$config" != internal ]; then needles+=("${RELEASE_AND_BETA_NEEDLES[@]}"); fi
        hits=0
        for needle in "${needles[@]}"; do
            for module in Longroad LongroadWidget; do
                if grep -q -a -F -- "$needle" "$dir/$module-$config.o"; then
                    echo "FAIL $config: needle '$needle' in $module's object code"
                    hits=$((hits + 1))
                fi
            done
        done
        echo "   $config: ${#needles[@]} needles searched, $hits found"
        FINDINGS=$((FINDINGS + hits))
    done
    for needle in "${NEEDLES[@]}"; do must_hold "$dir" debug "$needle"; done
    for needle in "${RELEASE_ONLY_NEEDLES[@]}"; do
        must_hold "$dir" beta "$needle"
        must_hold "$dir" internal "$needle"
    done
    for needle in "${RELEASE_AND_BETA_NEEDLES[@]}"; do must_hold "$dir" internal "$needle"; done
}

if [ "${1:-}" = "--self-test" ]; then
    # The search's own check, on the objects a clean run left: an object put in another configuration's place must be
    # reported, by the search and by the controls.
    T=$OUT/needles-self-test
    cases=0
    good=0
    expect() {  # expect <case> <output> <line that must be in it>...
        local name=$1 output=$2 line missing=0; shift 2
        cases=$((cases + 1))
        for line in "$@"; do
            if ! grep -q -F -- "$line" <<<"$output"; then
                echo "self-test, $name: not reported: $line"
                missing=1
            fi
        done
        if [ "$missing" = 0 ]; then good=$((good + 1)); fi
    }
    fresh() { rm -rf "$T"; mkdir -p "$T"; cp "$OBJ"/*.o "$T/" || exit 1; }
    lines=()
    # 1. Internal's objects in Beta's place: what is Internal's alone is reported for Beta, in the module that holds it.
    fresh; cp "$OBJ/LongroadWidget-internal.o" "$T/LongroadWidget-beta.o"; cp "$OBJ/Longroad-internal.o" "$T/Longroad-beta.o"
    for needle in "${RELEASE_AND_BETA_NEEDLES[@]}"; do lines+=("FAIL beta: needle '$needle' in "); done
    expect "Internal's objects as Beta's" "$(search_objects "$T")" "${lines[@]}"
    # 2. Beta's objects in Internal's place: the controls say the needles of what is Internal's alone guard nothing.
    fresh; cp "$OBJ/Longroad-beta.o" "$T/Longroad-internal.o"; cp "$OBJ/LongroadWidget-beta.o" "$T/LongroadWidget-internal.o"
    lines=()
    for needle in "${RELEASE_AND_BETA_NEEDLES[@]}"; do lines+=("FAIL control: needle '$needle' is in no object code of internal"); done
    expect "Beta's objects as Internal's" "$(search_objects "$T")" "${lines[@]}"
    # 3. The Debug app in Release's place: the DEBUG harness is reported for Release.
    fresh; cp "$OBJ/Longroad-debug.o" "$T/Longroad-release.o"
    expect "the Debug app as Release's" "$(search_objects "$T")" "FAIL release: needle 'DVUITest' in Longroad's object code" \
        "FAIL release: needle 'ScriptedPurchaseStore' in Longroad's object code"
    # 4. Beta's app in Release's place: what the test builds compile in is reported for Release.
    fresh; cp "$OBJ/Longroad-beta.o" "$T/Longroad-release.o"
    expect "the Beta app as Release's" "$(search_objects "$T")" "FAIL release: needle 'drawn-prototype' in Longroad's object code" \
        "FAIL release: needle 'NotebookOpensCount' in Longroad's object code"
    rm -rf "$T"
    echo "needles self-test: $good of $cases cases as expected"
    [ "$good" = "$cases" ]
    exit $?
fi

status=0
rm -rf "$OBJ"; mkdir -p "$OBJ"
# Each configuration's `-D` flags are project.yml's conditions, as in typecheck.sh (BuildVariantGuardTests compares these lines
# with project.yml's too).
emit Longroad "$OUT/src-app" debug -D DEBUG -D LONGROAD_APP -D LONGROAD_WHOOP || status=1
emit Longroad "$OUT/src-app" release -D LONGROAD_APP || status=1
emit Longroad "$OUT/src-app" internal -D LONGROAD_APP -D LONGROAD_WHOOP -D LONGROAD_FREE -D LONGROAD_MOTION_TEST || status=1
emit Longroad "$OUT/src-app" beta -D LONGROAD_APP -D LONGROAD_FREE || status=1
emit LongroadWidget "$OUT/src-widget" debug -D DEBUG -D LONGROAD_WHOOP || status=1
emit LongroadWidget "$OUT/src-widget" release || status=1
emit LongroadWidget "$OUT/src-widget" internal -D LONGROAD_WHOOP -D LONGROAD_FREE -D LONGROAD_MOTION_TEST || status=1
emit LongroadWidget "$OUT/src-widget" beta -D LONGROAD_FREE || status=1
if [ "$status" != 0 ]; then
    echo "FAIL needles: an object did not compile (logs: $LOG/needles-*.log); nothing searched"
    exit 1
fi

echo "== needles (tools/check-release-harness.sh: ${#NEEDLES[@]} for every build, ${#RELEASE_ONLY_NEEDLES[@]} Release only, ${#RELEASE_AND_BETA_NEEDLES[@]} Release and Beta)"
search_objects "$OBJ"
findings=$FINDINGS
# The needles no code holds: each is still one of the harness's, and its file still shows why.
for entry in "${NOT_IN_CODE[@]}"; do
    read -r needle kind path <<<"$entry"
    listed=0
    for known in "${NEEDLES[@]}" "${RELEASE_ONLY_NEEDLES[@]}" "${RELEASE_AND_BETA_NEEDLES[@]}"; do
        if [ "$known" = "$needle" ]; then listed=1; fi
    done
    if [ "$listed" = 0 ]; then
        echo "FAIL needles.sh lists '$needle' as held by no code, and the harness has no such needle any more"
        findings=$((findings + 1))
    fi
    shown=0
    case "$kind" in
        content) if grep -q -a -F -- "$needle" "$WT/$path" 2>/dev/null; then shown=1; fi ;;
        name) if [ -f "$WT/$path" ] && [[ "$(basename "$path")" == *"$needle"* ]]; then shown=1; fi ;;
    esac
    if [ "$shown" = 0 ]; then
        echo "FAIL needles.sh says '$needle' is held by $path ($kind), which no longer shows it"
        findings=$((findings + 1))
    fi
done
echo "   needles: $findings findings"
[ "$findings" = 0 ]
