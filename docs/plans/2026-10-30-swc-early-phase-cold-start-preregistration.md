# Preregistration (Draft): The SWC Band's First-Eight-Weeks Rule Restarts After a Cold-Start Reset

Date: 30 October 2026. Base: `main` at `4768719` (ModelEngine 2.19.0, AgeEngine 3.6.0).
Status: **DRAFT, awaiting Roger's approval.** Nothing in sections 6–9 is implemented or run until the Approval line at the end is
filled in. This document was written before any code change and before any replay of the candidate; no number in it comes from a
run of the candidate.

It follows CLAUDE.md (preregistration: objectives, constraints, candidates and tie rules are committed before any replay; the grid
is not changed after results), CONTRIBUTING.md ("裁定与预注册"), section 6.2 of the
[phase 7 plan](2026-09-25-phase7-algorithms-and-data.md), and the slope-tier preregistration of phase 7 Task 16 (same plan, Task 16;
counting rules R-P7-H3 and R-P7-H4). Models: [LP1](2026-10-22-lp1-nap-aware-preregistration.md) and
[LP3](2026-10-22-lp3-issued-forecast-evaluation.md). Source: an engine audit on 30 October 2026; the mechanism below was re-traced in
the code for this document.

Under CONTRIBUTING.md (R-P7-I22 ⑤), a parameter that only affects the picture may be set without a preregistered grid. This change
is registered in full anyway: the same band also gives action D its "below band" source (spec 8.2, R-A5), and the decision should
be fixed before anything is measured.

## 1. Problem (traced in code)

The comparison quantity of the HRV decision band (spec 5.5) is the 7-day mean of ln rMSSD. Its minimum number of eligible nights
depends on the row index t:

```swift
// Sources/ModelEngine/Baseline/SWCBand.swift, lines 95–107
/// `rows[max(0, t−6)...t]` 的有效 ln rMSSD 均值(含当夜)。
/// 有效夜 < 5(t < 56)或 < 3(t ≥ 56)返回 nil。规格 5.5:「7 日窗内有效夜 ≥3 才评估(前 8 周 ≥5)」。
private static func rolling7Mean(
    rows: [FeatureRow], at t: Int, overrides: [Int: ContextLabel], floor: Int
) -> Double? {
    let start = max(0, t - (EngineParameters.SWC.rollingWindowCycles - 1))
    let values = eligibleValues(rows: rows, in: start..<(t + 1), overrides: overrides, floor: floor)
    let minimum = t < EngineParameters.SWC.earlyPhaseCycles
        ? EngineParameters.SWC.earlyRollingMinimumValidNights
        : EngineParameters.SWC.rollingMinimumValidNights
    guard values.count >= minimum else { return nil }
    return DeterministicStats.mean(values)
}
// Sources/ModelEngine/Parameters/EngineParameters.swift, lines 186–191 (inside `enum SWC`)
/// 规格 5.5、15「7 日窗有效夜 ≥3」。
public static let rollingMinimumValidNights: Int = 3
/// 规格 5.5、15：前 8 周 ≥5。
public static let earlyRollingMinimumValidNights: Int = 5
/// 「前 8 周」换成周期数：8 × 7 = 56。
public static let earlyPhaseCycles: Int = 56
```

(The doc comment reads: "fewer than 5 eligible nights (t < 56) or fewer than 3 (t ≥ 56) returns nil; spec 5.5: evaluate only with
≥ 3 eligible nights in the 7-day window (≥ 5 in the first 8 weeks)". t is the index into the engine's row history; placeholder rows
count, `FeatureRowBuilder`.)

The trace after a cold-start reset:

1. **When the reset happens.** `EngineRunner` step 0 reads the gate feature's consecutive missing count up to t − 1
   (`EngineRunner.swift` lines 153–166; the gate key is `sleepRHR`, `EngineParameters+Runner.swift` line 15).
   `ColdStartGate.resetKind` returns `.coldStart` above 60 days (`ColdStartGate.swift` lines 25–33;
   `coldStartResetMissingDays = 60`, `EngineParameters+Detection.swift` line 206). Spec 5.7: "连续缺失 >14 天重置检测器统计量；
   >60 天重新进入冷启动" (more than 60 days missing: re-enter cold start).
2. **What it resets.** `EngineSnapshot.resetColdStart()` (`EngineSnapshot.swift` lines 216–235) sets `swc = SWCState()`, sets
   `firstScoredDay = nil`, and zeroes every filter's `scoredNightCount` (R-13-1). So the band layer is off again until 28 scored
   nights have accumulated (`ColdStartGate.swift` line 20, R-1-10 / R-13-2), and the band is rebuilt from the 28 rows before that day.
3. **What it does not reset.** The early phase is `t < 56` with t the row index, and nothing in the reset moves it. A cold-start
   reset needs at least 61 missing rows before it, so every reset row, and every row after it, has t ≥ 61 > 56. **The ≥ 5 rule
   therefore never applies to a re-established band.** On first install it applies to the band's first active days (rows 28–55 when
   every night scores).

**Where the rule came from.**

- Spec 5.5: "比较量 = 7 日滚动 ln rMSSD 均值；7 日窗内有效夜 ≥3 才评估（前 8 周 ≥5）" (the comparison quantity is the 7-day rolling
  ln rMSSD mean; evaluate only with ≥ 3 eligible nights in the 7-day window, ≥ 5 in the first 8 weeks).
- The spec 15 parameter row: "7 日窗有效夜 | ≥3（前 8 周 ≥5） | Plews 2014 | 高".
- Phase 2 Task 1 converted "first 8 weeks" into `earlyPhaseCycles = 56` ("「前 8 周」换成周期数：8 × 7 = 56"; spec-given numbers
  live in Task 1, R-1-2).
- Phase 2 Task 11's rule table, adopted with R-11-1 (`docs/plans/2026-09-14-phase2-model-engine.md`, row "比较量"), fixed
  "有效夜 ≥ 5（t < 56）/ ≥ 3（t ≥ 56）" with t the row index.
- Later, R-13-2 moved the band's start gate from the row-index reading of R-1-4 to the scored-night count, and R-13-1 zeroes that
  count at a cold-start reset. So the band's start restarts after a reset, but its early phase does not: the two are measured on
  different clocks.

**What the band drives.**

- The sustained band position becomes the slope tier: `StatusItem.tier`, AgeEngine 3.6.0
  (`Sources/AgeEngine/StatusItem.swift` line 20, `output.sustainedBand ?? output.band`; spec 6.5; R-P7-26).
- The daily band position is action D's "below band" source (`Sources/ActionEngine/EngineSlice.swift` line 30; spec 8.2; R-A5).
- No notification path reads the band (EngineRunner step 7; "带不进任何别的层" in `EngineVersionFingerprintTests.swift` line 194).

**Where the code differs from the audit's wording.**

- (a) The rule is not lost in some cases. It never applies after any cold-start reset.
- (b) A hardware change (spec 5.7, `EngineSnapshot.applyHardwareChange`, `EngineSnapshot.swift` line 212) also rebuilds the band without the ≥ 5 rule. But
  spec 5.7 does not restart the cold-start timeline there: the band is simply rebuilt after 14 eligible nights. So that path is out of
  scope (section 3).
- (c) The standard lab populations practically never produce a 61-night gap. `LifePlanner.drawGaps` (`LifePlanner.swift`
  lines 268–291) draws gaps of 1–3 and 8–25 nights, so a 61-night run would need several gaps chained end to end; check S1 counts
  any reset that does occur. No existing replay section has exercised this path, so the measurement needs a new outage scenario
  (section 6).
- (d) Separately, on first install "the first 8 weeks" are rows 0–55 of the engine's history, so leading placeholder or unscored
  rows shorten the early phase in practice. C1 deliberately leaves the first-install path as it is.

## 2. Hypotheses (declared before any run)

- **H1 (structural, must hold).**
  - A history without a cold-start reset gives bitwise-identical output under C0 and C1. This covers every first install and the
    standard lab scenarios (check S1 counts any chained-gap reset there).
  - With a reset at row s, the only outputs that can differ are the band position, the sustained band position and the 7-day mean
    (and the snapshot's `swc.sustained`).
  - A difference can first appear only on a day t with s ≤ t < s + 56 whose 7-day window holds exactly 3 or 4 eligible nights.
    After s + 56 a difference can persist only through the sustained band's carried state.
  - The band's centre and half-width (`SWCState.bandHalfWidth`, `baselineMean`, `lastRecomputeDay`) and Kiviniemi triggers never
    differ, because neither reads the early-phase rule.
- **H2 (expected direction, reported, not required).** After a return, C1 leaves the days with only 3–4 eligible nights untiered in
  the band's first weeks, as on first install. So C1 is expected to give a lower share of tiered days in that window, and no more
  flips and no more Care → Go jumps. For a decline that starts as the band is re-established, Care may be entered slightly later.

## 3. Candidates

| Id | Rule | Status |
|---|---|---|
| C0 | Current: the 7-day mean needs ≥ 5 eligible nights when t < 56, otherwise ≥ 3. | Production (ModelEngine 2.19.0) |
| C1 | The 7-day mean needs ≥ 5 eligible nights when t − s < 56, otherwise ≥ 3. s is the latest row at which step 0 applied a cold-start reset (`ColdStartGate.resetKind(...) == .coldStart`); s = 0 if there has been none. A hardware change does not move s. | Candidate |

The reset is applied on every row whose step sees more than 60 missing days before it: from the 62nd missing row through the first
row back. So s is the first row after the gap. The existing test `longGapResetsDetectorsThenColdStart` (`Tests/ModelEngineTests/EngineRunnerTests.swift`
line 648) shows this: with rows 70–130 missing, the reset is applied on row 131, which is also the new `firstScoredDay`. On first
install s = 0, so C1 equals C0 there by construction.

Considered and not registered. Each is a broader change of meaning, and each changes first-install output:

- Count the early phase in scored nights (< 56 scored nights, after spec 7.5's "9+（≥56 夜）"). This changes first-install output
  for every history with a missed night in its first 8 weeks.
- Use the band layer's first 28 active days. This changes output whenever the band activates after row 28.
- Use days since `firstScoredDay`. This changes output when the history starts with unscored rows.
- Also restart the early phase at a hardware change. Spec 5.7 does not restart the cold-start timeline there.

## 4. Versioning and contracts

- **Stage A (lab only, before any decision).** `EngineRunner` gains a variant entry point (for example
  `swcEarlyPhase: SWCEarlyPhaseRule = .production`, passed to `SWCBand.step`). The production default stays C0, so engine output does
  not change and the version is not bumped. This follows phase 7 Task 10 ("变体注入口…不改默认值、不升版") and the
  per-candidate engine reruns of `--daytime-gate` and `--long-term-inference`. The lab reruns the engine once per candidate. A new
  CLI flag `--swc-early-phase` and new `ReplayReport.Section` cases with new markers are added (section 8). The new lab data
  variants are appended enum cases and consume no random stream (CONTRIBUTING: lab random streams are append-only).
- **Stage B (only if section 7 says adopt and Roger approves adoption).**
  - The default becomes C1. ModelEngine 2.19.0 → **2.20.0**, or the next free minor if the midpoint-SD week change
    ([its preregistration](2026-10-30-behavior-week-sunday-night-preregistration.md)) lands first, as in LP1 addendum A5. The reason
    goes in `ModelEngine.version`'s documentation and in the commit message.
  - `EngineSnapshot` gains one optional field: the latest cold-start reset row. It is set in `resetColdStart`, not touched by
    `applyHardwareChange`, decoded with `decodeIfPresent`, and not encoded when nil. Additive, per CLAUDE.md. It lives in the
    snapshot rather than in `SWCState` for two reasons. A hardware change replaces `SWCState` and would erase it. And
    `longGapResetsDetectorsThenColdStart` pins `snapshot.swc == SWCState()` after the reset, which stays true as written.
  - Fingerprints: `EngineFingerprint` encodes the SWC state in its 2.12.0 shape and has no cold-start reset in its sequences
    (`EngineVersionFingerprintTests.swift`, sequences of at most 120 rows), so its constants are expected to stay. If one moves, that
    is a defect to explain, not a new constant.
  - An engine-version change triggers a full replay in the app (`EngineService.swift` doc comment, line 31). The new field is therefore
    computed over the whole history; no migration is needed.
  - AgeEngine stays 3.6.0, because its code does not change.
  - Spec 5.5's bullet and the spec 15 row gain one clause: after a cold-start reset, the first 8 weeks count again from the reset
    row.

## 5. What does not change (bitwise)

- Every output on every history without a cold-start reset: all first installs, every standard lab scenario, and every existing
  replay section.
- With a reset: everything except `band`, `sustainedBand` and `swcRolling7Mean` (and `SWCState.sustained`). That includes the
  band's centre and half-width, the Kiviniemi trigger, acute rules, CUSUM and red events, the long-term and behaviour layers,
  labels, DLM state, and therefore every notification and every no-meaning-push count.
- The hardware-change path, including when it follows a cold-start reset.
- ActionEngine, AgeEngine and Insights code. Their outputs (tier, action D, display tier, series) change only where they read a
  changed band position.

## 6. What is measured

**Presets and seeds** (phase 7 plan 6.2 item 2; nothing is selected, so both seed sets are confirmations):

- `full` (tuning seeds 20260923–25) and `holdout` (20260926–28): WHOOP-shaped rows.
- `apple` and `apple-holdout` (the same seeds): Apple-Watch-only rows. Watches that record only SDNN put ln SDNN in the band (T38);
  the rule is the same.
- Each preset keeps its population, users, nights and calibration budget unchanged; only the scenario list is the flag's own.

**Scenarios.** The data variants are new and appended (for example `coldStartOutage`, `appleWatchColdStartOutage`).

- **Outage null.** The production null, except that nights 147–221 (75 nights) are not worn, for every user. They are marked
  unrecorded the same way as the lab's own gaps (`recorded`, `LifePlanner.swift` line 99) and consume no random numbers, so every
  other night equals the paired production run. The first night back is 222, so s ≈ 222. If every night scores, the band layer is
  active again from row 250 and C1's early phase lasts until row 277.
- **Outage + slow HRV decline.** The same outage plus the T16 injection: ln rMSSD −0.12 over 8 weeks from night 250 ± 14
  (`EffectSchedule.hrvDeclineStart`, `hrvDeclineTotal`). The decline therefore starts around the time the band is re-established.
- **Standard null** (production data): structural only.
- Apple presets: the same three scenarios on Apple rows.

**Windows** (per user, by that user's own s):

- E (early): SWC-active rows with s ≤ t < s + 56.
- F (follow-on): s + 56 ≤ t < s + 112.
- R (reference): SWC-active rows with t < 56 in the same run, the first-install early phase, where C0 = C1.

**Metrics** (C0 and C1 side by side; definitions as in section 37 and R-P7-H3):

- (a) SWC-active days; the share with a tier; and Go / Steady / Care / Recover / no tier, through `StatusItem.tier` (37.P categories).
  Reported for E, F and R.
- (b) For E ∪ F:
  - flips per SWC-active person-year;
  - segment length, median and P90;
  - Care segments: median, P90 and longest;
  - seen and adjacent Care → Go counts.

  All as defined in 37.Z and R-P7-H3: flips skip untiered days; seen Care → Go counts across untiered days.
- (c) Action D below-band days per SWC-active person-year (37.P definition).
- (d) Days whose tier differs between C0 and C1; the last such day relative to s (median, P90, max).
- (e) Outage + decline: ramp-window (nights 0–55 after the decline start) Care share, the paired outage-null Care share, and their
  difference; first-Care entry delay median (R type 7, with the +∞ rule of R-P7-H3).
- (f) By sex. WHOOP-shaped presets use the 37.D subgroups (male, female with period records, female without) for (a) and (b);
  Apple presets use male and female.
- (g) Structural:
  - cold-start resets per scenario, with user counts (expected 0 on standard scenarios and every user on outage scenarios);
  - rows differing between C0 and C1, by output field;
  - the eligible-night count of the 7-day window on the days where they differ (expected 3 or 4 only).
- (h) Push side on the outage null: red events, false-finding digests, no-meaning pushes (6.3), shown for C0 and C1 so the identity
  is visible.

## 7. Budgets and decision rule (fixed now)

**Hard budgets.** The owner's push budgets (phase 7 plan 6.2 item 4) cannot move under C1, because no notification path reads the
band. That is checked structurally (S2), not re-tested. The constraints that apply are the slope-tier constraints already
preregistered in phase 7 Task 16 (37.Z; R-P7-H3, R-P7-H4), read here with C0 as "current" and the return window in place of the
first-install timeline. All are compared as unrounded point estimates (R-P7-C5):

- (i) C1's ramp Care share minus the paired outage-null Care share is ≥ C0's same difference − 1 percentage point.
- (ii) C1's first-Care entry delay median is ≤ C0's + 3 nights.
- (iii) C1's seen Care → Go count in E ∪ F of the outage null is ≤ C0's.

**Structural checks.** If any fails, it is a defect, not a result, and nothing else is read.

- S0: on the standard null of `full`/`holdout`, C0 reproduces the tier row of 37.P / 37h.P for the same seeds. If it does not, the
  lab or engine has moved since 7 October; stop and investigate.
- S1: standard scenarios have 0 cold-start resets and identical output under C0 and C1. If a standard user does reset, every
  differing row must lie in [s, s + 112) and is reported.
- S2: on outage scenarios every output other than `band`, `sustainedBand` and `swcRolling7Mean` is identical, and the push-side
  rows (h) are identical.
- S3: no difference before s, and the first difference of each user falls on a day in E whose 7-day window has 3 or 4 eligible
  nights.

**Decision.**

1. Adopt C1 if and only if S0–S3 pass and (i)–(iii) hold on `full`, and (i)–(iii) hold again on `holdout`, `apple` and
   `apple-holdout`. There are no relaxed tolerances, as with T16's holdout confirmation (R-P7-H4).
2. Nothing is optimized and nothing is selected. C1 restores spec 5.5's "first 8 weeks" after spec 5.7's re-entry into cold start.
   Flips, tiered share and action D counts are reported in full. Below 0.05 per SWC-active person-year (6.2 item 5, R-P7-H4) a
   difference is called "no material change"; that label decides nothing.
3. If any constraint fails: C1 is not adopted. Stop and report to Roger. The outage nights, windows and constraints are not changed
   after seeing results (6.2 item 1). A new attempt needs a new preregistration with new seeds.
4. Recording (6.2 item 6): the new section lists C0 and C1 rows in every table and states "preregistered in
   `docs/plans/2026-10-30-swc-early-phase-cold-start-preregistration.md`, unchanged".

## 8. Commands

The flag `--swc-early-phase` and its sections are written in Stage A; they do not exist yet. It writes only new markers:
`replay-results-swc-early-phase`, `-holdout`, `-apple` and `-apple-holdout`, in a new section numbered by merge order (38 or 39;
the markers are named, so they cannot collide).

Linux preview (informal; writes only a scratch file; copied without its marker lines into `docs/replay-previews-linux.md`):

```sh
tools/linux-check/setup-swift.sh                          # once per container
tools/linux-check/run.sh --filter EngineReplayLabTests    # syncs and builds the Linux tree in /tmp/longroad-linux-check
cd /tmp/longroad-linux-check && export PATH=/opt/swift-root/usr/bin:$PATH
SCRATCH=<session scratchpad directory, outside the repository>
swift run -c release EngineReplayCLI --swc-early-phase --preset full    --output "$SCRATCH/swc-early-phase-full.md"
swift run -c release EngineReplayCLI --swc-early-phase --preset holdout --output "$SCRATCH/swc-early-phase-holdout.md"
swift run -c release EngineReplayCLI --swc-early-phase --preset apple   --output "$SCRATCH/swc-early-phase-apple.md"
swift run -c release EngineReplayCLI --swc-early-phase --preset apple-holdout --output "$SCRATCH/swc-early-phase-apple-holdout.md"
```

Official numbers (Roger's Mac, on the Stage A work branch):

```sh
cd ~/Longroad && git fetch origin && git checkout <work branch> && git pull --rebase
caffeinate -i swift run -c release EngineReplayCLI --swc-early-phase --preset full          --output docs/replay-results.md
caffeinate -i swift run -c release EngineReplayCLI --swc-early-phase --preset holdout       --output docs/replay-results.md
caffeinate -i swift run -c release EngineReplayCLI --swc-early-phase --preset apple         --output docs/replay-results.md
caffeinate -i swift run -c release EngineReplayCLI --swc-early-phase --preset apple-holdout --output docs/replay-results.md
caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow
```

Never run these for this work:

- `--final … --output docs/replay-results.md`, or `tools/mac-close-out.sh` without `--skip-replay`. Both write section 37, the
  ModelEngine 2.19.0 close-out record; after Stage B they would overwrite it.
- A plain `--preset full` or `--preset holdout` with `--output docs/replay-results.md`, which writes section 20.5.
- `--preset apple-slope`, `apple-t37b` or any other existing flag or preset with `--output docs/replay-results.md`; each writes its
  own record section.

## 9. Order of work

1. Roger approves this document (Approval line below). Until then it is a draft and nothing runs.
2. Stage A on a `claude/...` work branch:
   - the entry point (default C0), the two data variants, the flag and the section markers;
   - tests: C1 = C0 without a reset; C1 = C0 at s = 0; the ≥ 5 rule after a hand-built 61-row gap; a hardware change does not
     move s; incremental = full replay with the new field;
   - Linux preview;
   - `docs/progress.md` updated in the same commit.
3. Mac run (the four commands above). The analysis goes beside the generated section.
4. Decision by section 7, explained to Roger in plain Chinese. Stage B only with his approval of adoption. Merging into `main` only
   with his explicit approval of that action, after the Mac validation (CLAUDE.md).

## Approval

Approval: ____________________ (Roger; date). Until this line is filled in, this preregistration is a draft and nothing in
sections 6–9 runs.
