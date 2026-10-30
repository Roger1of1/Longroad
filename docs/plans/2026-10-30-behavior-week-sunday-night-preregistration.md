# Preregistration (Draft): The Sleep-Midpoint SD Week Keeps Its Sunday Night

Date: 30 October 2026. Base: `main` at `4768719` (ModelEngine 2.19.0).
Status: **DRAFT, awaiting Roger's approval.** Nothing in sections 6–9 is implemented or run until the Approval line at the end is
filled in. This document was written before any code change and before any replay of the candidate; no number in it comes from a
run of the candidate.

It follows CLAUDE.md (preregistration: objectives, constraints, candidates and tie rules are committed before any replay; the grid
is not changed after results), CONTRIBUTING.md ("裁定与预注册"), and section 6.2 of the
[phase 7 plan](2026-09-25-phase7-algorithms-and-data.md) (seeds, hard budgets, tie rule,
recording rule). Models: [LP1](2026-10-22-lp1-nap-aware-preregistration.md) and [LP3](2026-10-22-lp3-issued-forecast-evaluation.md).
Source: an engine audit on 30 October 2026; the mechanism below was re-traced in the code for this document.

## 1. Problem (traced in code)

The behaviour layer (spec 7.3) runs once per ISO week, on the first engine day of the new week, in `EngineRunner` step 9:

```swift
// Sources/ModelEngine/Runner/EngineRunner.swift, lines 533–566 (abridged)
// 第 9 步：行为层（规格 7.3，每周；R-13-1）。周序号按起床日（R-1-1 规则 4，白天特征的日历锚点）的 ISO 周；
// 新周第一天评估 rows[0..<t]（已经收整的周；第 t 行自己那个白天尚未发生）。红色后 14 天内屏蔽，但屏蔽周也推进周序号。
if active.behavior,
   let weekIndex = BehaviorTrendTest.isoWeekIndex(
       of: BehaviorTrendTest.calendarAnchor(for: .steps, row: row, calendar: calendar), calendar: calendar
   ),
   weekIndex != snapshot.lastBehaviorEvalWeek {
    ...
        weekly: BehaviorTrendTest.latestWeeklyStatistics(
            rows: rows, before: t, channel: .mean(.steps), calendar: calendar        // line 551
        ),
    ...
        weekly: BehaviorTrendTest.latestWeeklyStatistics(
            rows: rows, before: t, channel: .sleepMidpointSD, calendar: calendar     // line 561
        ),
```

(The comment reads: "week index = ISO week of the wake day, the daytime calendar anchor; the first day of a new week evaluates
`rows[0..<t]`, the completed weeks; row t's own daytime has not happened yet.")

1. **The new week is detected from row t's wake time.** `calendarAnchor(for: .steps, …)` returns `row.sleepEnd ?? row.cycleStart`
   for daytime keys (`Sources/ModelEngine/LongTerm/BehaviorTrendTest.swift` lines 285–290; `daytimeFeatureKeys` in
   `Sources/ModelEngine/Parameters/EngineParameters+Behavior.swift` line 25). Row t is the cycle that begins with Sunday night's
   sleep and wakes on Monday, so it is the first row of the new week.
2. **Both channels aggregate `rows[0..<t]`.** `latestWeeklyStatistics` groups `rows[start..<t]` (`BehaviorTrendTest.swift`
   lines 42–48).
3. **For steps that is right.** Row t's steps are its own coming day (`FeatureRow` rule 1, `Sources/ModelEngine/Inputs/FeatureRow.swift`
   lines 33–37) and belong to the new week.
4. **For the midpoint SD it is not.** That channel assigns weeks by the night anchor:

   ```swift
   // BehaviorTrendTest.swift, lines 231–242
   var usesNightAnchor: Bool {
       switch self {
       case .mean(let key): !EngineParameters.Behavior.daytimeFeatureKeys.contains(key)
       case .sleepMidpointSD: true
       }
   }
   func anchorInstant(of row: FeatureRow) -> Date {
       usesNightAnchor ? row.nightAnchorInstant : (row.sleepEnd ?? row.cycleStart)
   }
   // FeatureRow.swift, lines 313–315
   var nightAnchorInstant: Date {
       cycleStart.addingTimeInterval(-12 * 3600)
   }
   ```

   Row t's sleep onset is Sunday evening or just after midnight, so `cycleStart − 12 h` falls on Sunday: row t belongs to the week
   that just ended. Its sleep is already known at step t (`FeatureRow` rule 3, lines 41–42: row t's main-sleep fields are the night
   that starts cycle t; the acute layer reads them the same day), and reading `rows[t]` is allowed by the engine's
   "incremental = full replay" rule (phase 2 plan, Task 14: `advance` may read `rows[t]`).
5. **Result.** In every evaluation the newest week's midpoint SD comes from at most 6 nights (Monday to Saturday nights). The older
   weeks of the same 8-week window have up to 7, because each week's Sunday night is `< t` by the next evaluation.

**Where the rule came from.** The `rows[0..<t]` cut is the phase 2 Task 14 pipeline table (`docs/plans/2026-09-14-phase2-model-engine.md`,
row "行为层": "对 `rows[0..<t]`（当天白天尚未发生）评估 `.steps` 与睡眠中点 SD", citing spec 7.3, R-13-1 and R-1-1 rule 4). Its
justification ("today's daytime has not happened yet") is about the daytime channel. The night anchor for weekly grouping is
R-1-1 rule 4 as corrected at the 18 September 2026 foundation gate (cited in the code as R-1-13, `FeatureRow.swift` lines 43–48).
Under that anchor every Sunday night belongs to the ending week, so the two rules disagree for the night-anchored channel only.

**Why this needs preregistration.** Behaviour findings feed the weekly digest push (spec 7.4: long-term and behaviour events are
merged into one weekly digest notification; `WeeklyDigestPolicy`; digest v2 in `Sources/Insights/Digest/DigestFinding.swift`, where
`.sleepOnsetShift` becomes "sleep regularity"). A digest that carries a false finding counts toward the no-meaning-push budget
(phase 7 plan 6.2 item 4 and 6.3). The action engine reads only the steps finding (`Sources/ActionEngine/EngineSlice.swift` line 35),
so actions are not affected.

## 2. Hypotheses (declared before any run)

- **H1 (structural, must hold).** Under C1 the newest midpoint week can hold 7 nights. The steps finding, the evaluation days, the
  14-day suppression after red, and every other engine output are bitwise unchanged.
- **H2 (expected direction, reported, not required).** In the lab population the weekend nights are Friday and Saturday
  (`Sources/EngineReplayLab/LifePlanner.swift` line 9; `PhysiologyModel.swift` lines 68–70 add `weekendOnsetDelay` on those nights),
  and Sunday is an ordinary work-eve night. Without it, the newest week has 2 late nights out of 6 instead of 2 out of 7, so its SD
  is inflated relative to the older weeks. That biases the last point of the slope regression upward, which is the adverse
  direction for this channel. C1 is therefore expected to lower the null rate of midpoint-SD findings (section 37.E: 165 findings,
  0.59 per behaviour-active person-year on the tuning seeds) and possibly the detection of injected irregularity (37.G: 55%
  moderate, 88% large). The effect is expected to be small. The newest-week offset (metric (i) in section 6) measures the mechanism
  directly.

## 3. Candidates

| Id | Rule | Status |
|---|---|---|
| C0 | Current: both channels aggregate `rows[0..<t]`. | Production (ModelEngine 2.19.0) |
| C1 | The steps channel is unchanged. The midpoint channel aggregates `rows[0...t]`, that is `latestWeeklyStatistics(rows: rows, before: t + 1, channel: .sleepMidpointSD, …)`. Cadence, suppression and thresholds are unchanged. | Candidate |

Under C1 an evaluation can see one row of the new week only when row t's night anchor itself falls in the new week (a sleep that
starts at or after Monday 12:00). That bucket then has one night, below `minimumDaysPerWeek` (4,
`EngineParameters+Behavior.swift` line 16), so it is dropped. The truncation shortcut (`truncationStart`, `BehaviorTrendTest.swift`
lines 59–96) stays exact because the added row only opens or extends the newest run.

Considered and not registered:

- Evaluating the midpoint channel on its own night-anchored week change (one day later, on the Tuesday row). This changes the
  cadence and its interaction with the red suppression, and it is a larger change for the same correction.
- Passing `rows[0...t]` to both channels. The steps result would be bitwise identical (row t's steps would form a one-day bucket
  in the new week, which is dropped), so this gains nothing and touches a path that has no defect.

## 4. Versioning and contracts

- **Stage A (lab only, before any decision).** `BehaviorVariant` (`Sources/EngineReplayLab/BehaviorVariant.swift`) gains a switch for
  C1. Its offline re-evaluation follows the engine's cadence exactly, and `BehaviorVariant.current` is already pinned equal to the
  engine (`Tests/EngineReplayLabTests/UserReplayTests.swift` line 237). Behaviour findings feed no other engine state (the only
  state is `lastBehaviorEvalWeek`, which C1 leaves alone), so the offline C1 equals an engine run with C1. Stage A adds a new CLI
  flag `--behavior-week` and new `ReplayReport.Section` cases with new markers (section 8). No engine change; ModelEngine stays 2.19.0.
- **Stage B (only if section 7 says adopt and Roger approves adoption).** Change line 561 to `before: t + 1` and the step 9 comment.
  ModelEngine 2.19.0 → **2.20.0**, or the next free minor if the SWC early-phase change
  ([its preregistration](2026-10-30-swc-early-phase-cold-start-preregistration.md)) lands first, as in LP1 addendum A5. The reason
  goes in `ModelEngine.version`'s documentation and in the commit message.
  - Fingerprints: `Tests/ModelEngineTests/Fixtures/EngineFingerprint.swift` includes `behaviorFindings`. Any recorded constant that
    moves must be explained by a changed midpoint-SD finding. A new "everything but the midpoint-SD findings" fingerprint (same shape as
    `everythingButTheBandMatchesTwoPointNine`, `EngineVersionFingerprintTests.swift` line 197) pins the rest.
  - The lab's `BehaviorVariant.current` becomes C1, and the parity test keeps engine = offline.
  - Storage: `BehaviorFinding` and the event encodings do not change. An engine-version change triggers a full replay in the app
    (`Sources/Ingestion/Engine/EngineService.swift` doc comment, line 31), so stored findings are recomputed under 2.20.0.
  - Spec 7.3 gains one sentence: the midpoint-SD week is Monday to Sunday nights by the night anchor, evaluated on the first day of
    the next week with its Sunday night included.

## 5. What does not change (bitwise)

- Every `DailyEngineOutput` field except `behaviorFindings` entries with key `.sleepOnsetShift`; the engine snapshot.
- The steps finding on every day; which days evaluate; the 14-day suppression after red.
- Acute rules, CUSUM and red events, the long-term layer, the SWC band and sustained band, Kiviniemi triggers, labels, DLM state.
- ActionEngine (it reads only steps), AgeEngine, SceneEngine, and the Insights code. The weekly digest and digest v2 change only where
  they read a changed midpoint-SD finding.
- Every lab table outside the new section, and every existing section of `docs/replay-results.md`.

## 6. What is measured

**Presets and seeds** (phase 7 plan 6.2 item 2; nothing is selected, so both seed sets are confirmations):

- `full` (tuning seeds 20260923–25) and `holdout` (20260926–28): phase 7 population, WHOOP-shaped rows.
- `apple` and `apple-holdout` (the same seeds): the Apple-Watch-only cohort (lane I). This is the population of the public
  Apple-Watch-only build ([release plan](2026-10-22-public-release-apple-watch-only.md)).
- Each preset keeps its population, users, nights and calibration budget unchanged; only the scenario list is the flag's own.
  Each scenario is its own seeded engine run, so C0's rows are comparable with section 37 (check S1).

**Scenarios.**

- `full` and `holdout`: null (production data), null · noise only (no missing nights, so the night counts are clean), slow change
  moderate, slow change large. The irregularity ramp starts at night 560 ± 14 (`EffectSchedule.irregularityStart`).
- `apple` and `apple-holdout`: WHOOP null (paired reference for R-P7-I20), Apple null, Apple slow change moderate and large. If the
  Apple data path cannot carry the slow injection, those detection rows are reported as not run. That is not a grid change, because
  detection does not enter the decision.

**Metrics** (C0 and C1 side by side; counting as in phase 7 plan 6.3 and section 37):

- Null scenarios:
  - (a) Behaviour findings per behaviour-active person-year: total, steps, midpoint SD (37.C column "行为", 37.E split).
  - (b) Behaviour segments per behaviour-active person-year (37.C "行为段").
  - (c) Weeks whose digest carries a false finding, per behaviour-active person-year (37.C "误报周报"). Also the number of those
    weeks whose only finding is a midpoint-SD finding: that digest exists only because of this channel.
  - (d) No-meaning pushes per person-year = red events + false-finding digests (6.3; 37.K definition). The red-event term must be
    identical for C0 and C1.
  - (e) By sex. WHOOP-shaped presets use the 37.D subgroups (male, female with period records, female without) for (a) midpoint SD,
    (c) and (d). Apple presets use male and female for (c) and (d), as in 37a (iii).
- Slow-change scenarios:
  - (f) Midpoint-SD rise detection rate with its 95% interval, delay median and quartiles, and same-window background (37.G definition).
  - (g) Steps detection: must be identical for C0 and C1.
- Structure and mechanism:
  - (h) Distribution of nights in the newest midpoint week (C0 at most 6, C1 at most 7), and the share of evaluations whose newest
    week qualifies (n ≥ 4).
  - (i) Newest-week offset: the mean over evaluations of (newest week's SD − mean SD of the other weeks in the window), for C0 and C1.
  - (j) Evaluation days where the findings differ: midpoint findings added or removed by C1, and steps differences (must be 0).

## 7. Budgets and decision rule (fixed now)

**Hard budgets.** These are the owner's budgets from phase 7 plan 6.2 item 4 and spec 7.4, as checked in 37.Ω. Each is compared as an
unrounded point estimate (R-P7-C5).

- Behaviour layer: ≤ 4.00 findings per behaviour-active person-year.
- No-meaning pushes: ≤ 6.00 per person-year, on tuning seeds and holdout seeds alike (6.2 item 4: not relaxed on holdout).
- Apple cohort, by sex: no-meaning pushes ≤ 6.00 per person-year. Where same-sex WHOOP on the same engine already exceeds the
  budget, the Apple constraint becomes "not above same-sex WHOOP" (R-P7-I20).
- Red events, infection detection and the long-term budget cannot move: C1 changes no input of those layers. This is checked
  structurally (S2 below) rather than re-tested.

**Structural checks.** If any of these fails, it is a defect, not a result, and nothing else is read.

- S1: C0 reproduces section 37 for the same seeds and scenarios:
  - for `full`/`holdout`, the behaviour and digest columns of 37.C, 37.D, 37.E and 37.G (and of 37h);
  - for `apple`/`apple-holdout`, the no-meaning-push columns of 37a.AG / 37ah.AG and the (iii) rows of 37a.AJ / 37ah.AJ.

  If it does not, the lab or engine has moved since 7 October; stop and investigate before reading C1.
- S2: steps findings, evaluation days and red events are identical between C0 and C1.
- S3: the newest-week night counts behave as in H1 (C0 at most 6, C1 at most 7; noise-only modal counts 6 and 7).

**Decision.**

1. Adopt C1 if and only if S1–S3 pass and C1 meets every hard budget on `full`, `holdout`, `apple` and `apple-holdout`.
2. Nothing is optimized and nothing is selected. C1 is a correctness fix: the engine defines the week as Monday to Sunday nights,
   and every one of those nights is known on the evaluation day. As in LP1 section 5 item 5, its effect is reported, not used to
   choose. C1 is not required to lower false alarms. A rise is acceptable within the budgets, and it is reported.
3. Tie thresholds (6.2 item 5) only describe differences: below 0.05 per person-year for a rate, or 0.5 percentage points for a
   detection rate, the write-up calls a difference "no material change". They decide nothing.
4. If a budget fails under C1: C1 is not adopted. Stop and report to Roger. Candidates, scenarios and budgets are not changed after
   seeing results (6.2 item 1). A new attempt needs a new preregistration with new seeds.
5. Recording (6.2 item 6): the new section lists C0 and C1 rows in every table and states "preregistered in
   `docs/plans/2026-10-30-behavior-week-sunday-night-preregistration.md`, unchanged".

## 8. Commands

The flag `--behavior-week` and its sections are written in Stage A; they do not exist yet. It writes only new markers:
`replay-results-behavior-week`, `-holdout`, `-apple` and `-apple-holdout`, in a new section numbered by merge order (38 or 39; the
markers are named, so they cannot collide).

Linux preview (informal; writes only a scratch file; copied without its marker lines into `docs/replay-previews-linux.md`):

```sh
tools/linux-check/setup-swift.sh                          # once per container
tools/linux-check/run.sh --filter EngineReplayLabTests    # syncs and builds the Linux tree in /tmp/longroad-linux-check
cd /tmp/longroad-linux-check && export PATH=/opt/swift-root/usr/bin:$PATH
SCRATCH=<session scratchpad directory, outside the repository>
swift run -c release EngineReplayCLI --behavior-week --preset full    --output "$SCRATCH/behavior-week-full.md"
swift run -c release EngineReplayCLI --behavior-week --preset holdout --output "$SCRATCH/behavior-week-holdout.md"
swift run -c release EngineReplayCLI --behavior-week --preset apple   --output "$SCRATCH/behavior-week-apple.md"
swift run -c release EngineReplayCLI --behavior-week --preset apple-holdout --output "$SCRATCH/behavior-week-apple-holdout.md"
```

Official numbers (Roger's Mac, on the Stage A work branch):

```sh
cd ~/Longroad && git fetch origin && git checkout <work branch> && git pull --rebase
caffeinate -i swift run -c release EngineReplayCLI --behavior-week --preset full          --output docs/replay-results.md
caffeinate -i swift run -c release EngineReplayCLI --behavior-week --preset holdout       --output docs/replay-results.md
caffeinate -i swift run -c release EngineReplayCLI --behavior-week --preset apple         --output docs/replay-results.md
caffeinate -i swift run -c release EngineReplayCLI --behavior-week --preset apple-holdout --output docs/replay-results.md
caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow
```

Never run these for this work:

- `--final … --output docs/replay-results.md`, or `tools/mac-close-out.sh` without `--skip-replay`. Both write section 37, the
  ModelEngine 2.19.0 close-out record; after Stage B they would overwrite it with 2.20.0 numbers.
- A plain `--preset full` or `--preset holdout` with `--output docs/replay-results.md`, which writes section 20.5.
- Any other existing flag or preset with `--output docs/replay-results.md`; each writes its own record section.

## 9. Order of work

1. Roger approves this document (Approval line below). Until then it is a draft and nothing runs.
2. Stage A on a `claude/...` work branch:
   - the variant, the flag and the section markers;
   - tests: C0 = engine; C1's newest-week count; the noise-only structural case; steps identical;
   - Linux preview;
   - `docs/progress.md` updated in the same commit.
3. Mac run (the four commands above). Section 37's rows are the reference for S1. The analysis goes beside the generated section.
4. Decision by section 7, explained to Roger in plain Chinese. Stage B only with his approval of adoption. Merging into `main` only
   with his explicit approval of that action, after the Mac validation (CLAUDE.md).

## Approval

Approval: ____________________ (Roger; date). Until this line is filled in, this preregistration is a draft and nothing in
sections 6–9 runs.
