# Two years of nights: what a long-time user's phone computes

31 October 2026. Roger: the picture must follow the body fast, and long-time users must not get a slow app. This note measures
what the pure code (engine, rows, reports, charts, the Apple night assembly) costs on two years of nights, for an Apple
Watch-only user (the public build) and a WHOOP user, names the hot spots, and records the three changes made. Every change
leaves every output byte as it was (section 4); no engine version moved.

## 1. Method

- **Harness:** `Tests/EngineReplayLabTests/TwoYearPerformanceTests.swift`, off by default. On the Mac:
  `DV_PERF_BENCH=1 swift test -c release -Xswiftc -enable-testing --filter TwoYearPerformanceTests`. `DV_PERF_BENCH_RUNS`
  (default 5), `DV_PERF_BENCH_STEPS` (a subset, for a profiler) and `DV_PERF_BENCH_NIGHTS` (default 730) change the run. Each
  step runs once to warm up, then `RUNS` times under `ContinuousClock`; the median, minimum and maximum are printed.
- **Bit identity:** every step's outputs (engine snapshots, every daily output, the checkpoints, reports, chart series, the
  weekly digest, the assembled Apple nights, the decoded records) are encoded after the clock stops, with the encoder their
  store uses (`.sortedKeys` JSON for the engine, `CanonicalJSON` for Insights), and folded into one digest per step.
  `DV_PERF_BENCH_RECORD=<file>` writes them, `DV_PERF_BENCH_EXPECT=<file>` fails on any difference. Digests are
  platform-specific (the math library rounds differently on Linux and macOS): compare files from the same machine.
- **Dataset:** the replay lab's phase-7 population, tuning seed 20 260 923, user 0 (male), 730 nights, generated
  deterministically by the lab (`SyntheticUser`, `PhysiologyModel`, `DaytimeHeartModel`) and assembled by the production
  code: Apple Watch through `AppleNightAssembler` (616 recorded nights, 616 cycles, 730 rows with the placeholders), WHOOP
  through the lab's `RecordAssembler` (681 cycles, 729 rows, 669 scored). For the Apple Watch user the store would hold 616
  night payloads (330 KB of JSON), 616 cycles (93 KB) and at least 616 reports (607 KB, one per night). Rows, labels and the
  engine run as `EngineService` runs them; the report, readiness and chart steps repeat the pure steps of
  `DailyReportAssembler`, `SeriesInputsAssembler` and `InsightsService` (those files read the store, so they build only on macOS).
- **Machine:** the Linux cloud container (4 cores, Swift 6.2, release build). Before and after were built side by side from
  the same tree (only the changed files differ) and run interleaved, two rounds of five runs each, on a quiet machine (load
  about 1); an earlier pair of rounds gave the same medians within 4 %. Round-to-round medians agree within 4 % for every step
  above 10 ms; single runs of sub-millisecond steps vary by up to 50 %. A phone runs the same code, single-threaded, at another
  speed: read the ratios, and take device numbers from the Mac or a device.
- **Not measured here:** SwiftData fetches and saves, HealthKit queries, CryptoKit digests (`FeatureRowDigest`), the widget.
  Sections 3 and 6 estimate the store's share from decode times.

## 2. Before: two years, per step

Medians of two rounds, milliseconds, code at `768686e`.

| Step | When it runs | Apple Watch | WHOOP |
|---|---|---|---|
| `rows`: rows and labels from all records | every engine run | 4.5 | 5.5 |
| `replayCold`: full replay, empty calibration memo, with checkpoints | backup import (engine state is not in the backup); first run after a ModelEngine version bump (the memo is keyed by the version) | 1,408 | 1,331 |
| `replayWarm`: the same with the stored memo | a deleted night, an edit older than the checkpoints, a profile, holiday or device-date change | 146 | 184 |
| `encode`: 730 `engineRun` details, snapshot, 8 checkpoints | a replay that rewrites every `engineRun` | 62 | 63 |
| `crossSource` | every engine run | 1.5 | 1.6 |
| `morningAdvance`: one new night from the stored snapshot | the Apple Watch morning | 0.19 | 0.33 |
| `morningResume`: two days from the T−3 checkpoint | the WHOOP morning (yesterday closes) | 0.56 | 0.96 |
| `reportToday` | every settlement | 0.10 | 0.11 |
| `reportHistory`: every report rebuilt | first settlement after a ModelEngine, AgeEngine or Insights version bump | 40 | 45 |
| `readinessToday`: the day's explanation | every settlement, every check-in | 6.1 | 6.3 |
| `readinessHistory`: every report's explanation | with `reportHistory` | **811** | **1,184** |
| `series`: chart inputs (400 days) and 16 metric series | detail pages (once per metric in the app) | 35 | 41 |
| `weeklyDigest` | Sunday | 14 | 16 |
| `reportsDecode`: every stored report decoded | `DailyReportLog.latestReports(store:)`: the readiness context and every `reports(days:)` | 20 | 22 |
| `appleAssemble`, `appleNightsDecode`, `cyclesDecode` | every Apple night read (section 6) | 0.7, 7.9, 2.7 | — |

Growth with the history (before; one to four years, `DV_PERF_BENCH_NIGHTS`): `replayWarm` 74 → 146 → 212 → 283 ms (Apple
Watch, linear), `readinessHistory` 189 → 811 → 1,779 → **3,331 ms** (WHOOP 271 → 1,184 → 2,434 → 4,625 ms: quadratic). The
morning steps stay under 1 ms at every length.

## 3. Hot spots

1. **The level interval's t quantile (engine, every replay).** Each day every filter's output needs
   `studentTQuantile(0.95, df: n_t)`, a bisection over the incomplete beta function (about 60 evaluations of a continued
   fraction). The cache was per day. A two-year replay asked for about 5,700 (Apple Watch) and 6,900 (WHOOP) quantiles of only
   591 and 657 distinct `n_t`: every filter with the same variance discount walks the same `n_t = δ·n + 1` sequence, only
   shifted in time. Profile (`perf`, cpu-clock): 55 % of a warm replay.
2. **Readiness explanations in a history rebuild (Insights via AppCore, O(n²)).** `InsightsService.recomputeOutdatedHistory`
   explains each rebuilt report with `ReadinessInputsBuilder.measured(nights: Array(context.nights[...index]))`: a copy of the
   nights up to the report, on which `BandCalculator.swc28` steps the SWC band from the first night (each step recomputes from
   28 rows). Two years: about 270,000 band steps instead of 730. It runs in the report step, which the pipeline awaits up to
   `AppCoreConstants.Reports.stepTimeout` (5 s) before the scene refresh; at four years the WHOOP user's explanations alone take
   4.6 s here.
3. **Checkpoint capture (engine, every full replay).** `EngineRunnerDriver` stopped the replay at the earliest retained
   checkpoint (T−28) and advanced each later day with a run context of its own, so the last 28 days recomputed the quantiles,
   the models and, on a calibration day, every calibration residual. About 5 ms of a warm replay.
4. **Cold replay: the calibration's normal numbers (engine, backup import and version bumps).** About 25 calibrations in two
   years (the first at 56 scored nights, then every 28 days), each 10⁴ paths × 481 Box–Muller normals (log, sqrt, cos). With the
   same seed every calibration draws the same 4.8 million normals; only φ changes the paths. `log`, `sqrt` and `cos` are 51 % of
   a cold replay. Not changed (section 7).
5. **Calendar arithmetic in the behaviour layer (engine).** `BehaviorTrendTest.truncationStart` and `weeklyStatistics` look up
   ISO weeks with `Calendar.dateInterval(of: .weekOfYear)` and `dateComponents` on the rows of the last 8 qualifying weeks,
   twice per weekly evaluation and channel: 19 % of the warm replay after change 1. Not changed (section 7).
6. **Whole-history decodes on the morning path (Storage, macOS only).** Several readers decode a whole table on every trigger:
   `EngineService.loadInputs` (cycles, sleeps, recoveries, Apple days; skipped only when the store's `observationRevision` has not
   moved, which every settlement that writes moves), `AppleNightlyReader` (every Apple night and every cycle, section 6),
   `DailyReportAssembler.inputs` (every cycle and recovery), and `InsightsService.readinessContext` and `reports(days:)`
   (`DailyReportLog.latestReports(store:)`: every report event; decoding them alone is 20 ms here for one report per night, more
   with revisions and enrichments). Each is linear, a few to tens of milliseconds at two years, before the SQLite fetch.

## 4. Changes (outputs identical)

| Step | Apple Watch before → after | WHOOP before → after |
|---|---|---|
| `replayWarm` (changes 1 and 2) | 146 → **70 ms** (−52 %) | 184 → **80 ms** (−56 %) |
| `replayCold` (changes 1 and 2) | 1,408 → 1,339 ms (−5 %) | 1,331 → 1,239 ms (−6 %) |
| `readinessHistory` (change 3) | 811 → **76 ms** (−91 %) | 1,184 → **91 ms** (−92 %) |

Every other step is unchanged within the noise (the code it runs did not change). After the changes, one to four years:
`replayWarm` 33 → 72 → 106 → 143 ms, `readinessHistory` 34 → 79 → 116 → 156 ms (Apple Watch; WHOOP 41 → 95 → 137 → 193 ms):
both linear.

1. **`EngineRunContext.takeLevelQuantiles()` / `keepLevelQuantiles(_:)`** (ModelEngine): step 6 of `EngineRunner.advance`
   takes the run's quantile table instead of a new one each day. `studentTQuantile` at one fixed p is a pure function of df and
   the lookup is the same exact-df dictionary as before, so the stored value is the value the day would compute. The public
   single-day `advance` still builds a fresh context: the morning computes what it computed.
2. **`EngineRunner.replay(…memo:capturingAt:)`** (ModelEngine) copies the snapshot at each retained index inside the one loop;
   `EngineRunnerDriver.replay(…capturingAt:)` (Ingestion) calls it. The plain memo replay is that function with no indices. The
   run context only memoizes pure functions of the rows and the profile, and `advance` reads `rows[0...t]` only (its contract),
   so the snapshots, outputs, checkpoints and the calibration memo's calls are those of the old path.
3. **`ReadinessInputsBuilder.NightHistory` and `measured(history:at:options:)`** (Insights): the rows and the SWC band of every
   night computed once; `measured(nights:options:)` is now the special case at the last night. `InsightsService`'s
   `ReadinessContext` (AppCore) builds the history once and measures each report's night on it. Each range reads the nights up
   to `t` only (the band steps forward; the rolling ranges and `RobustBaseline.assess` look back from `t`), and the bedtime band
   keeps only the 28 days `circularMedian28` reads, in the same order.

**Evidence of bit identity (Linux):**
- The benchmark's digests of every step: identical before and after, in all four interleaved rounds, and identical to the
  first run on the unchanged code (`replayCold`, `replayWarm`, `morning*` include every output, the final snapshot and every
  checkpoint; `readinessToday` and `readinessHistory` every measured value and range).
- `ReadinessNightHistoryTests` (new): 150 nights that switch bands, outputs, a device change, an R1 night, SDNN-only nights and
  missing values on and off; every night measured on the full history equals the nights up to it. It fails when the 7-day HRV
  measure is taken from the whole history (checked by mutating a scratch copy).
- The known Linux bitwise-fingerprint tests (16, named with 指纹 or 逐位) fail with exactly the same 30 reported issues
  (hashes and values) before and after; `AcuteTuningParityTests`, which does not print its values, printed the same three
  fingerprints before and after in a scratch copy. All other tests pass (section 8).

## 5. The morning, after

For one new night on two years the pure work is under 7 ms here: rows 4.5 ms, the engine 0.2 ms (Apple Watch) or 1.0 ms
(WHOOP), the cross-source check 1.5 ms, the report 0.1 ms, the explanation 6 ms. The morning is bound by the store reads of
section 3, item 6, and by HealthKit, not by the computation.

## 6. The Apple night reader per trigger (two years, Apple Watch user)

`AppleNightlyReader.recentCycles()` (every daily page, that is every settlement trigger) reads 72 hours from HealthKit, then
`assembleStored()` decodes every stored night (`store.appleNights(from: .distantPast, to: .distantFuture)`) and re-assembles
them, and `reclosedSinceStored` decodes every stored cycle from the first assembled one (the first cycle of the history) to
compare starts and ends.

| Part (two years: 616 nights, 616 cycles) | Linux, release |
|---|---|
| `AppleNightAssembler.assemble` over every night | 0.7 ms |
| Decoding the 616 night payloads (330 KB, the store's `JSONDecoder`) | 7.9 ms |
| Decoding the 616 cycle payloads (93 KB) | 2.7 ms |
| SwiftData fetch of 1,232 `RawObservation` rows | not measured (macOS); likely of the order of the decodes |

The decode is about 24–29 µs per KB of payload, so the reader costs roughly 11 ms per trigger here before SQLite and HealthKit,
growing linearly (about 5.5 ms a year). The assembly itself is negligible; the decode is the cost. Not changed here:

- **Cache the assembly keyed on a store revision.** Gain: the decode and assembly (about 9 ms here) on a trigger whose nights
  did not change. Risk: `VitalsStore.observationRevision` moves on every observation write of any kind, so between two
  settlements it almost always moves; a useful key needs a revision of its own for Apple nights and the night-source timeline
  (a Storage change), and a missed invalidation would hand the settlement stale cycles. Recommended only with that revision and
  a test for each write path.
- **Bound `reclosedSinceStored`.** Fetch only the stored cycles' ids and stamps (`sourceUpdatedAt`) and decode those whose
  stamp is older than the assembled cycle's: most of the 2.7 ms and the fetch's materialization. A removal by the backfill's
  own reader can restamp a cycle anywhere in the history, so a time bound is not safe; the stamp filter is (same comparison,
  fewer decodes). Storage API change; small gain.

## 7. Not done, with the expected gain

| Item | Expected gain (two years, Linux) | Why not now |
|---|---|---|
| Keep the calibration's 4.8 million normals for the run (the same for every calibration of a seed) | cold replay −50 % (about −0.65 s) | 38.5 MB held during the replay: a memory decision for the phone |
| Simulate the calibration paths in parallel (generator states per path are cheap to precompute in order) | cold replay ÷ cores | the engine is single-threaded by rule (architecture, determinism) |
| Key the calibration memo on a calibration-algorithm version instead of `ModelEngine.version` | no cold replay after a version bump that leaves the calibration alone (−1.3 s that morning) | changes the memo's contract; a bump that changes the calibration must then remember the second version |
| Multi-week cache for `BehaviorTrendTest`'s week lookups (per evaluation, or per run and offset) | warm replay −10 to −15 % | subtle equivalence (`WeekLookup`), modest gain |
| Hand-written encoder for `DailyEngineOutput` | `encode` −50 % or more | the event JSON is a stored contract; a second encoder must give the same bytes forever |
| Store level: per-kind revisions so `EngineService` and the readers skip unchanged tables; one `latestReports` per pipeline pass | most of the morning's decode time | Storage and AppCore changes, macOS-only tests |
| `previousTiers` in `InsightsService.readinessInputs(for:)` filters and sorts every report for every report of a rebuild | tens of milliseconds per rebuild (O(n² log n)) | small; AppCore |

Changes that would move an output bit (summation order, a faster libm, a different quantile algorithm) were not considered.

## 8. Validation

- Linux, full `tools/linux-check/run.sh`: 2,422 tests, exit 0; the only failures are the 16 known bitwise-fingerprint tests,
  whose 30 reported issues are line for line those of the run before the change.
- `tools/linux-check/app-typecheck/run-all.sh` (AppCore's `ReadinessContext` change): status 0; every step 0 errors and 0
  warnings, except the known Linux-only UITests errors the script ignores (`NSPredicate(format:)`, `NSNumber` as `CVarArg`).
- On the Mac the bitwise fingerprint tests carry macOS constants, so they pass only if the engine is bit-identical there too.
  The benchmark gives device-class numbers: `DV_PERF_BENCH=1 swift test -c release -Xswiftc -enable-testing --filter
  TwoYearPerformanceTests` (record with `DV_PERF_BENCH_RECORD` to compare later runs with `DV_PERF_BENCH_EXPECT`). The commit
  before has no benchmark; the Linux before/after comparison built both trees with this benchmark file, the old tree's
  `readinessHistory` step calling the form it has (`measured(nights: Array(nights[...index]))`).
