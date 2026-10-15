# Nap-Aware Forecast: Archived Research Experiment

This directory contains a standalone, nonproduction structural prototype. It imports `SceneEngine` and `VitalsCore`; no new dependency or package target is added to Longroad.

- `nap-aware-forecast-prototype.swift`: event-aware homeostat and inertia prototype with executable structural checks.
- `nap-aware-prototype-diagnostics.json`: 1,201 passed checks and 20 synthetic nap scenarios from the recorded macOS run.
- `controlled-nap-response.json`: earlier source-only diagnostic showing that the current day's completed nap leaves the production trajectory unchanged.
- `source-hashes.json`: SHA-256 hashes of the 101 unchanged production source/resource files used in the original copied-module build.

Reviewed source revision: `6e8b368fa853a0823f0fea3c063c356f809edb60`. Recorded compiler: Swift 6.2.4; target: `arm64-apple-macosx15.0`.

## Reproduce on an Apple Silicon Mac

From the repository root, build the original modules and compile the standalone source. The shell variables below describe task-local paths; they do not change system or user configuration.

```bash
swift build --target SceneEngine
research_bin_path="$(swift build --show-bin-path)"
research_source="docs/research/experiments/2026-10-14-nap-aware-forecast"
research_output="$(mktemp -d "${TMPDIR:-/tmp}/longroad-nap-research.XXXXXX")"
swiftc -target arm64-apple-macosx15.0 \
  -module-cache-path "$research_output/module-cache" \
  -I "$research_bin_path/Modules" \
  "$research_source/nap-aware-forecast-prototype.swift" \
  "$research_bin_path"/SceneEngine.build/*.o \
  "$research_bin_path"/VitalsCore.build/*.o \
  -o "$research_output/nap-aware-prototype"
"$research_output/nap-aware-prototype" "$research_output"
```

Expected terminal result: `Passed 1201 structural checks; exported 20 nap scenarios.` Compare the generated `nap-aware-prototype-diagnostics.json` with the archived result. Use the pinned revision for exact reproduction; revalidate differences if the engine changes.

The original run used a workspace-local copied-module build to preserve the production checkout. The commands above describe the equivalent standalone build from a normal repository checkout. The checks and their expected output were executed; the archived JSON is not a manually invented benchmark.

## Interpretation

The prototype accounts only for completed daytime sleep known at forecast issue time, merges duplicate/overlapping intervals, and reuses the original S constants. The original C/E/D components remain unchanged. Post-nap inertia reuses the original main-wake amplitude and decay, an assumption requiring calibration.

These results establish structural behavior under the archived synthetic inputs. They do not demonstrate improved observed energy prediction, validate nap detection, or authorize adopting the prototype in production. See the [handoff](../../../plans/2026-10-14-state-energy-research-handoff.md) for scope and next steps.
