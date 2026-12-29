#!/bin/bash
# Runs on Linux the tests that need Apple's frameworks (AppCore, AppPresentation, WidgetCore, SceneRendering, InspectCore,
# Ingestion, WhoopClient), built from the repository's own sources against the stand-ins in ../app-typecheck/stubs, which work as
# far as the tests need them. README.md says what a pass is worth and what stays the Mac's. About 8 minutes from scratch on 4 cores.
#
# Usage: run.sh [<test target>[.<suite>[/<function>]]] ...     (default: every target)
#   APP_TESTS_DIR    where the package is laid out, built and run (default: <repository>/.build/app-tests, git-ignored)
#   APP_TESTS_JOBS   test processes at a time (default: one for each processor)
# Exit status 0 only when every test passed that is not in known-gaps.txt. The logs: $APP_TESTS_DIR/logs/.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../../.." && pwd)
CHECK=$ROOT/tools/linux-check
STUBS=$CHECK/app-typecheck/stubs
OUT=${APP_TESTS_DIR:-$ROOT/.build/app-tests}
JOBS=${APP_TESTS_JOBS:-$(nproc)}
LOGS=$OUT/logs
SWIFT=/opt/swift-root/usr/bin/swift
TARGETS=(AppCoreTests SceneRenderingTests WidgetCoreTests IngestionTests InspectCoreTests AppPresentationTests WhoopClientTests)
wanted=("$@")
[ $# -gt 0 ] || wanted=("${TARGETS[@]}")
for name in "${wanted[@]}"; do
    case " ${TARGETS[*]} " in
        *" ${name%%.*} "*) ;;
        *) echo "app-tests: no target ${name%%.*} here (${TARGETS[*]})" >&2; exit 2 ;;
    esac
done
if [ ! -x "$SWIFT" ]; then
    echo "app-tests: no Swift at $SWIFT (tools/linux-check/setup-swift.sh installs it)" >&2
    exit 1
fi
if [ ! -f /usr/include/sqlite3.h ]; then
    echo "app-tests: no /usr/include/sqlite3.h (apt-get install libsqlite3-dev), which Storage's index step needs" >&2
    exit 1
fi

# ---- The package ---------------------------------------------------------------------------------------------------------
# Everything is a link to the checkout, so an edit is seen at once; what is written here is written again only where it changed, so a
# second build is short.
mkdir -p "$OUT/Sources" "$LOGS"
link() {  # link <what> <as>
    [ "$(readlink "$2" 2>/dev/null)" = "$1" ] || { rm -rf "$2"; ln -s "$1" "$2"; }
}
NEW=$(mktemp -d)
trap 'rm -rf "$NEW"' EXIT
give() {  # give <package>: what was written to $NEW/<package>
    [ ! -L "$OUT/Sources/$1" ] || rm "$OUT/Sources/$1"
    rsync -rc --links --delete "$NEW/$1/" "$OUT/Sources/$1/"
}
# The tests that guard the sources walk the repository from their own place, so the package's root shows what the repository's does.
git -C "$ROOT" -c core.quotePath=off ls-files --cached --others --exclude-standard | cut -d/ -f1 | sort -u | while read -r entry; do
    case "$entry" in Sources | Package.swift | Package.resolved) ;; *) link "$ROOT/$entry" "$OUT/$entry" ;; esac
done
cmp -s "$HERE/Package.swift.linux" "$OUT/Package.swift" || cp "$HERE/Package.swift.linux" "$OUT/Package.swift"
for package in "$ROOT"/Sources/*/; do
    name=$(basename "$package")
    case "$name" in Storage | AppCore | Ingestion | WhoopClient | SceneRendering) ;; *) link "$ROOT/Sources/$name" "$OUT/Sources/$name" ;; esac
done
# SwiftData's macros are expanded by hand.
mkdir -p "$NEW/Storage"
find "$ROOT/Sources/Storage" -name '*.swift' | while read -r file; do
    python3 -I "$CHECK/app-typecheck/prep-storage.py" --run "$file" "$NEW/Storage/$(basename "$file")"
done
give Storage
# Packages that need a file more here (what Darwin's Foundation or CoreFoundation has and Linux's lacks), or one less (`#Preview` is
# Xcode's macro): folders of links.
with() {  # with <package> <stand-in file> ...
    local name=$1 entry
    shift
    mkdir -p "$NEW/$name"
    for entry in "$ROOT/Sources/$name"/*; do
        case "$entry" in *Previews.swift) ;; *) ln -s "$entry" "$NEW/$name/" ;; esac
    done
    [ $# = 0 ] || cp "$@" "$NEW/$name/"
    give "$name"
}
with AppCore "$STUBS/CFTypeID.swift"
with Ingestion "$STUBS/LinuxNetworking.swift"
with WhoopClient "$STUBS/LinuxNetworking.swift"
with SceneRendering
# The stand-ins, a folder each.
python3 -I "$CHECK/app-typecheck/split-modules.py" --folders "$STUBS/AuthSecCrypto.swift" "$NEW/kits"
python3 -I "$CHECK/app-typecheck/split-modules.py" --folders "$STUBS/ui/SystemKits.swift" "$NEW/kits"
kit() {  # kit <framework> <file> ...
    local name=$1
    shift
    mkdir -p "$NEW/kits/$name"
    cp "$@" "$NEW/kits/$name/"
}
for name in os SwiftData HealthKit CoreData Metal QuartzCore UIKit; do kit "$name" "$STUBS/$name.swift"; done
for name in AppleFoundation CoreGraphics ImageIO UniformTypeIdentifiers; do kit "$name" "$STUBS/ui/$name.swift"; done
kit SwiftUI "$STUBS"/ui/SwiftUI*.swift
kit WidgetKit "$STUBS"/ui/WidgetKit*.swift
kit SQLite3 "$CHECK"/sqlite3-shim/*
for folder in "$NEW"/kits/*/; do
    name=$(basename "$folder")
    mkdir -p "$OUT/Sources/$name"
    rsync -rc --delete "$folder" "$OUT/Sources/$name/"
done

# ---- The build -----------------------------------------------------------------------------------------------------------
began=$(date +%s)
if ! "$SWIFT" build --package-path "$OUT" --build-tests > "$LOGS/build.log" 2>&1; then
    grep -E 'error:' "$LOGS/build.log" | sort -u | head -40
    echo "app-tests: the build failed (log: $LOGS/build.log)" >&2
    exit 1
fi
echo "app-tests: built in $(($(date +%s) - began)) s"

# ---- The tests -----------------------------------------------------------------------------------------------------------
# A process for each target, in a home and a temporary folder of its own: the tests keep preferences and files.
targets=$(printf '%s\n' "${wanted[@]%%.*}" | awk '!seen[$0]++')
rm -rf "$OUT/run" "$LOGS"/*Tests.log "$LOGS"/*-swift-testing.xml "$LOGS"/*Tests.xml
one() {  # one <target> <filter> ...
    local target=$1 filters=() filter
    shift
    for filter in "$@"; do filters+=(--filter "$filter"); done
    mkdir -p "$OUT/run/$target/home" "$OUT/run/$target/tmp"
    HOME=$OUT/run/$target/home TMPDIR=$OUT/run/$target/tmp "$SWIFT" test --package-path "$OUT" --skip-build --no-parallel \
        "${filters[@]}" --xunit-output "$LOGS/$target.xml" > "$LOGS/$target.log" 2>&1 || true
}
began=$(date +%s)
for target in $targets; do
    filters=()
    for name in "${wanted[@]}"; do
        [ "${name%%.*}" = "$target" ] || continue
        # A whole target, or one suite or test of it; the parentheses of a function's name are not a pattern's.
        escaped=$(printf '%s' "$name" | sed -E 's/[.()]/\\&/g')
        if [ "$name" = "$target" ]; then filters+=("^$escaped\\."); else filters+=("^$escaped"); fi
    done
    while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do wait -n || true; done
    one "$target" "${filters[@]}" &
done
wait
rm -rf "$OUT/run"
echo "app-tests: ran in $(($(date +%s) - began)) s (logs: $LOGS/)"
python3 -I "$HERE/judge.py" "$LOGS" "$HERE/known-gaps.txt" "${wanted[@]}"
