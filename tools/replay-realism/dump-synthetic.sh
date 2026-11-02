#!/bin/bash
# The replay lab's synthetic population as one CSV row per user-night (research TS-6), for realism.py:
#
#   tools/replay-realism/dump-synthetic.sh [--preset full|holdout] [--users N] [--variant CASE] [--levels SPEC]
#                                          [--mechanisms LIST] OUT.csv
#
# --variant, --levels and --mechanisms dump a TS-6 realism variant's null nights (synthetic-dump/main.swift; preregistration
# docs/plans/2026-11-02-replay-realism-generator-preregistration.md, section 5); without them the dump is production's, as before.
#
# Builds synthetic-dump/main.swift against the repository's own EngineReplayLab (and the packages it imports) in a scratch
# SwiftPM package outside the repository (REPLAY_REALISM_DIR, default $TMPDIR/longroad-replay-realism), with the sources linked
# in, not copied, and runs it optimized. Ingestion contributes only its pure files, chosen by the rule
# tools/linux-check/Package.swift.linux uses. The preset `full` is the phase 7 population on the three tuning seeds,
# 40 users each, 730 to 1,095 nights (`ReplayConfiguration.full`): about 110,000 user-nights, a 20 MB CSV.
# Nothing in the repository is written; the generator is only called, never changed.
set -euo pipefail
export PATH=/opt/swift-root/usr/bin:$PATH
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
WORK=${REPLAY_REALISM_DIR:-${TMPDIR:-/tmp}/longroad-replay-realism}
case "$WORK" in
    "$ROOT"|"$ROOT"/*) echo "dump-synthetic: REPLAY_REALISM_DIR must be outside the repository" >&2; exit 2 ;;
esac
OUT=${*: -1}
case "$OUT" in
    /*.csv) ;;
    *) echo "usage: dump-synthetic.sh [--preset full|holdout] [--users N] [--variant CASE] [--levels SPEC] [--mechanisms LIST] /absolute/path/OUT.csv" >&2; exit 2 ;;
esac
case "$OUT" in
    "$ROOT"/*) echo "dump-synthetic: write the CSV outside the repository" >&2; exit 2 ;;
esac
mkdir -p "$WORK/Sources/Probe"
for target in VitalsCore ModelEngine AgeEngine SceneEngine Insights FocusSession ActionEngine EngineReplayLab; do
    ln -sfn "$ROOT/Sources/$target" "$WORK/Sources/$target"
done
# Ingestion: only the files whose imports are all pure (as Package.swift.linux selects them).
rm -rf "$WORK/Sources/Ingestion"
mkdir -p "$WORK/Sources/Ingestion"
while IFS= read -r -d '' file; do
    rel=${file#"$ROOT/Sources/Ingestion/"}
    [ "$(basename "$file")" = "WhoopReadError+Budget.swift" ] && continue
    if grep -E '^import ' "$file" | sed -E 's/^import +//; s/[[:space:]]+$//' \
        | grep -vxE 'Foundation|VitalsCore|ModelEngine|AgeEngine|SceneEngine|Insights' | grep -q .; then
        continue
    fi
    mkdir -p "$WORK/Sources/Ingestion/$(dirname "$rel")"
    ln -sf "$file" "$WORK/Sources/Ingestion/$rel"
done < <(find "$ROOT/Sources/Ingestion" -name '*.swift' -print0)
ln -sf "$ROOT/tools/replay-realism/synthetic-dump/main.swift" "$WORK/Sources/Probe/main.swift"
cat > "$WORK/Package.swift" <<'MANIFEST'
// swift-tools-version: 6.2
import PackageDescription

// Written by tools/replay-realism/dump-synthetic.sh: the replay lab beside the packages it imports, and the dump tool.
let optimized: [SwiftSetting] = [.unsafeFlags(["-O"])]
let package = Package(
    name: "ReplayRealism",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "VitalsCore", resources: [.process("Resources")]),
        .target(name: "ModelEngine", dependencies: ["VitalsCore"], swiftSettings: optimized),
        .target(name: "AgeEngine", dependencies: ["VitalsCore", "ModelEngine"], resources: [.process("Resources")]),
        .target(name: "SceneEngine", dependencies: ["VitalsCore"]),
        .target(name: "Insights", dependencies: ["VitalsCore", "ModelEngine", "AgeEngine"]),
        .target(name: "FocusSession", dependencies: ["VitalsCore"]),
        .target(name: "ActionEngine", dependencies: ["VitalsCore", "ModelEngine", "AgeEngine", "FocusSession"]),
        .target(name: "Ingestion", dependencies: ["VitalsCore", "ModelEngine", "AgeEngine", "SceneEngine", "Insights"]),
        .target(name: "EngineReplayLab", dependencies: ["ModelEngine", "VitalsCore", "Ingestion", "AgeEngine", "ActionEngine", "Insights"]),
        .executableTarget(name: "Probe", dependencies: ["EngineReplayLab", "ModelEngine"]),
    ]
)
MANIFEST
cd "$WORK"
if ! swift build -c release --product Probe > build.log 2>&1; then
    { grep -E "error:" build.log || tail -20 build.log; } | sort -u | awk 'NR <= 40'
    echo "dump-synthetic: the build failed (log: $WORK/build.log)" >&2
    exit 1
fi
cd "$ROOT"
exec "$WORK/.build/release/Probe" "$@"
