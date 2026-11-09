# Preregistration: Closing the Apple Watch Gap in the Acute Layer

Date: 2 November 2026. Base: `claude/sleepy-meitner-fcf9up` at `31a21a3f` (ModelEngine 2.19.0, AgeEngine 3.7.0, SceneEngine 3.9.0).
Status: **Approved by Roger on 3 November 2026** ("都按建议": every section 13 question as recommended; see Approval). No candidate had
been implemented or run when it was approved. This document was written before any code change for a candidate and before any replay of a candidate; no number in it
comes from a run of a candidate. The numbers in section 2 come from the diagnosis (replay section 39, Linux preview), which removes
parts of the production rule to locate the loss and evaluates no candidate.

It follows CLAUDE.md (preregistration: objectives, constraints, candidates and tie rules are committed before any replay that
decides; the grid is not changed after results; an engine output change needs Roger's decision, a version bump and fingerprints),
CONTRIBUTING.md ("裁定与预注册"), section 6.2 of the [phase 7 plan](2026-09-25-phase7-algorithms-and-data.md) and the
[replay preregistration template](templates/replay-preregistration.md). Models: T33d in the
[lane I plan](2026-09-26-phase7-lane-i-apple-only.md) (an Apple-only gate change, a precision guard, by-sex budgets) and
[AC-1](2026-11-02-ac1-external-comparators-preregistration.md) (the matched-budget rule). Sources: AC-1's Linux preview (replay
section 38), the diagnosis (section 39) and the [backend and prediction research](../research/2026-11-01-backend-and-prediction-research.md)
(AC-2, AC-3, RD-3, DQ-1, DQ-2). Priority: Roger, 2 November 2026: Apple Watch is the product's main body
([working-with-roger.md](../working-with-roger.md)).

**Adopting any candidate is an engine output change.** It needs Roger's decision on the result, a ModelEngine version bump
(2.19.0 → 2.20.0), new fingerprints for the outputs that move, a "Changed outputs" line in CHANGELOG.md, spec 7.1's text and the
Methods copy. Approving this document approves the experiment, not a change.

## 1. Problem (traced in code)

Longroad's red is the confirmation layer's (spec 7.1), in `EngineRunner` step 5:

```swift
// Sources/ModelEngine/Runner/EngineRunner.swift, lines 322–324 (the residual) and 343–354 (the red)
let residual: Double? = row.isDetectorEligible && labels.isDisjoint(with: Runner.cusumExcludedLabels)
    ? baseline?.z[.sleepRHR]
    : nil
...
if step.isConfirmedRed {
    if secondaryGateOpen(snapshot, at: t, gate: tuning.gate) {
        cusumIsRed = true
        snapshot.acute.lastRedDay = t
        snapshot.cusum.resetDetector()
    } else {
        cusumGateWithheld = true
        ...
```

1. **The residual** is the night's sleeping-RHR z against the lagged robust baseline: median and 1.4826 × MAD of nights t−21…t−7,
   at least 10 valid nights (`EngineParameters+Detection.swift` lines 12, 14, 17, 21). Nights the acute layer calls R1
   (EXOGENOUS) or relabels TRANSIENT_IMMUNE feed nothing (`Runner.cusumExcludedLabels`).
2. **The CUSUM** is S = max(0, S + z − 0.5), h calibrated per person to ARL0 = 120 nights by AR(1) simulation (lines 83, 89); a night
   is over when S > h × the R0 multiplier (1.5, CLOCK_SHIFT alone 1.25; `EngineParameters+Labels.swift` line 16); two consecutive
   observed over-threshold nights confirm (line 93; `UnivariateCUSUM.step`).
3. **The secondary gate** opens when the confirming night or the two before carry respiratory-rate z ≥ 2 or skin-temperature z ≥ 2,
   skin temperature not counting on a night the acute layer calls an R4 hot night (lines 100, 102; `EngineRunner.swift` lines
   722–739). R4 is skin z ≥ 2 with RHR up or HRV down and respiratory-rate z < 1 (`AcuteRuleEngine.swift` line 101; line 70 of the
   parameters).

The engine treats WHOOP and Apple Watch nights alike here: since T33a (ModelEngine 2.14.0) only the main filter's structure is per
night source (`profile.nightSource`). T33d (section 26) tried the Apple gate's respiratory-rate threshold and kept production
(lowering it cost precision). AC-1 then found that on Apple Watch data a plain NightSignal-style rule (sleeping RHR at least 5 bpm
above the median of all earlier nights on three consecutive nights) detects 50.0% of infection clusters at 1.52 red events per
active person-year against Longroad's 43.0% at 1.73 (tuning seeds; holdout 49.2% at 1.89, over the budget, against 46.6% at 1.78,
interpolated at the budget 47.4%), while on WHOOP-format data Longroad is far ahead (67.9% against 44.4% at the matched budget).

## 2. Evidence: the diagnosis (replay section 39, Linux preview, tuning seeds only)

`EngineReplayCLI --acute-gap` (`Sources/EngineReplayLab/AcuteGapDiagnostics.swift`) reads the production traces of AC-1's runs and
places each infection cluster by which rule detects it. The reference is AC-1's matched cell (Apple δ 5 · n 3, WHOOP δ 6 · n 3). The
holdout seeds were not read. Full tables: [replay-previews-linux.md](../replay-previews-linux.md), "2 November 2026: the Apple
acute-gap diagnosis".

| Finding (Apple Watch data unless noted) | Number | Table |
|---|---|---|
| Clusters: both / reference only / Longroad only / neither | 152 / 135 / 95 / 192 of 574 (WHOOP-format 205 / 50 / 185 / 134) | AG1 |
| Gap by watch: Series 12, Series 8–11, SE (reference − Longroad) | +27, −1, +14 clusters; the Series 12 people are also harder on WHOOP-format data (63.6% vs 73.4%) | AG1 |
| Reference-only clusters withheld by the gate | 28 of 135 (21%; SE 35%) | AG2 |
| ... never over the threshold / over on one night only / no residual at all | 73 (54%) / 20 (15%) / 14 (10%) | AG2 |
| Reference's elevated nights in those clusters without a Longroad residual: no lagged baseline (< 10 of 15 valid nights) | 37% (caught clusters: 5%) | AG5 |
| Lagged scale 1.4826 × MAD on the fed nights; residual z | 4.4 bpm, z 1.56 (caught clusters 3.0 bpm, z 3.00), at the same 8.3 vs 8.4 bpm above the streaming median | AG5 |
| Infection windows with gate evidence: respiratory rate / skin / either | 63% / 45% / 74% (WHOOP-format 91% / 67% / 94%; SE 60%) | AG7 |
| Null nights on which the gate would open by chance | 15.9% (WHOOP-format 15.3%) | AG7 |
| Withheld clusters: best respiratory z < 1.5; skin z ≥ 2 only on R4 hot nights; no skin z | 24 of 28; 9; 9 | AG3 |
| Removals (one at a time): no gate; hot-night skin counted; R1 and R3 nights fed; no R0 multiplier | +5.6 / +2.6 / +5.2 / +4.7 points for +1.59 / +0.25 / +1.01 / +0.38 red events per person-year; precision 35.1% → 24.2 / 33.6 / 27.4 / 32.1% | AG8 |
| Longroad's null reds: let through by respiratory rate only / skin only / both | 63% / 28% / 10%; drinking on 2+ nights 35% (base 27%) | AG9 |
| The reference's null reds: drinking on 2+ nights; no gate evidence; R1 nights | 89%; 80%; 15% | AG9 |

**Reading.** Longroad beats a plain RHR rule through its secondary gate: on WHOOP-format data the gate sees 94% of infection windows
and strips the drinking runs that dominate a plain rule's false reds, so the z-CUSUM can stay sensitive. On Apple data the gate
sees 74% while opening by chance as often, and the z-CUSUM's own losses show: a 15-night scale that is wide in exactly the clusters
it misses, and, with Apple's wear, often no baseline at all. The plain rule reads bpm against all earlier nights and loses neither.
Two cautions: AC-1's Apple advantage shrinks on the holdout seeds (+2.6 points at an over-budget rate; +0.8 interpolated), and the
lab forces wear around injected clusters while missing nights in the null run break three-night runs, which flatters any rule that
needs consecutive nights (the reference's Apple null rate at δ 5 · n 3 is 1.52 red events against 2.61 on WHOOP-format data).

## 3. Hypotheses (declared before any run)

- **H1 (structural, must hold):** every candidate acts only on nights of a person whose night source is Apple Watch
  (`profile.nightSource == .appleWatch`). On WHOOP-format data every output is bitwise C0's. On Apple data the outputs that can
  differ are the acute layer's (red, `cusumGateWithheld`, the CUSUM statistic after a changed red or reset) and, through them,
  whatever reads a red: the DLM freeze signal, the behaviour layer's 14-day suppression, the push policy, the tier. C5 also changes
  the baseline z of every acute channel on the nights it extends. Nothing else moves.
- **H2 (expected direction, reported, not required):** at C0's red-event rate, a candidate that reaches the clusters the z-CUSUM
  never confirms (C1, C2, C5) gains more than one that only reopens the gate (C3, C4), and the gain is larger on SE and on low-wear
  people.

## 4. Candidates (fixed now)

### 4.1 Shared definitions (C1–C3)

- **Route baseline M_t:** the median of the sleeping RHR of rows t−63…t−7 (57 rows) that are detector-eligible (scored, not a
  calibration night), carry a sleeping RHR and whose effective labels are disjoint from `EngineParameters.Baseline.excludedLabels`
  (EXOGENOUS, TRANSIENT_IMMUNE, TRAVEL, ALTITUDE, FEELING_UNWELL; relabels as of night t), at least 14 such rows; otherwise none. An
  even count takes the mean of the two middle values. Design choices: a median without a scale (the reference's bpm rule); the
  lagged end t−7 of the existing baseline (Miller 2020; the illness's first nights do not lift it); a bounded 57-row window instead
  of the reference's expanding median, so seasonal drift and a hardware change wash out (a hardware change also floors it, as
  `HardwareChangeFloor` floors the lagged baseline).
- **Route-elevated night:** a detector-eligible row r with a sleeping RHR ≥ M_r + δ, each row against its own baseline (a row
  without M_r is not elevated). R0 labels do not matter (as in the reference).
- **Route red:** night t is route-elevated, and so are the n − 1 rows before it, calendar-consecutive (a row without a sleeping RHR
  breaks the run), and row t − n is not route-elevated: the red fires once, on the night the run reaches n. Only on rows where the
  confirmation layer is active. A route red is a red like the CUSUM's: `cusumIsRed`, `lastRedDay = t`, the CUSUM reset. The rule is
  stateless (rows and relabels only), so incremental equals full replay without a new snapshot field.

### 4.2 The grid

m is the existing threshold scale (`AcuteTuning.thresholdScale`: each calibrated h × m), applied on Apple profiles only; it lets a
family buy back the alert budget its change spends.

| Id | Rule on Apple Watch nights (WHOOP-format nights unchanged) | Cells | Addresses (section 2) |
|---|---|---|---|
| C0 | Production (ModelEngine 2.19.0) | 1 | — |
| C1 | **Plain RHR rule instead of the confirmation's red.** The CUSUM runs as now (its statistic and freeze signal), but a confirmation is never red; the red is the route red (n = 3) | δ ∈ {5, 6, 7} bpm: 3 | Never over, no baseline, gate: 79% + 21% |
| C2 | **Route beside the confirmation.** Red = C0's red or the route red (n = 3); h × m | δ ∈ {6, 7} × m ∈ {1, 1.25}: 4 | Never over, no baseline |
| C3 | **Sleeping-RHR co-gate (RD-3, transposed to the acute layer).** A confirmation is red when the gate is open, or when the confirming row and the two before are all route-elevated; h × m | δ ∈ {4, 5} × m ∈ {1, 1.15}: 4 | Withheld (21%), SE |
| C4a | **Gate counts skin temperature on R4 hot nights** (ModelEngine 2.2.0's gate); h × m | m ∈ {1, 1.1}: 2 | Withheld with skin only on hot nights (9 of 28) |
| C4b | **Respiratory-rate gate on the two-night merged z** (z_t + z_{t−1}) / √2 ≥ 2, single-night z when the night before has none (T33d's carried candidate, progress "Next steps" 6) | m = 1: 1 | Withheld with respiratory z 1–2 |
| C4c | C4a and C4b together; h × m | m ∈ {1, 1.1}: 2 | Both |
| C5 | **Baseline fallback window.** When rows t−21…t−7 hold fewer than 10 valid nights, the robust baseline (every acute channel, same median, MAD and floors, still ≥ 10 valid) uses rows t−35…t−7; h × m | m ∈ {1, 1.1}: 2 | No baseline (37% of elevated nights) |
| C6 | **R0 multiplier 1.25** for every R0 label (CLOCK_SHIFT stays 1.25); h × m | m ∈ {1, 1.1}: 2 | Context nights (AG4, AG8) |
| C7 | **DQ-1's coverage gate feeding the acute layer.** A night with heart-rate coverage below 50% of the main sleep, or without heart rate in one half, has no sleeping RHR for R1–R4, the CUSUM and the route | Registered, **not runnable**: the lab has no heart-rate coverage model (DQ-1 design note) | Low-quality nights |

20 runnable cells. C7 is decided later, on the selected cell (or C0), once the lab models coverage; it needs Roger's approval of
that run and has no effect on this selection.

**Combination (registered now, tuning seeds only).** After the 20 single cells: if two or more of the families {C2 or C3 (the better
by the selection rule), C4, C5, C6} have a feasible cell that gains at least 2.0 points (section 9), their selected cells are
combined (one per family) at m = the largest of their m and at that m + 0.1, as two more cells that enter the same selection. C1
replaces the confirmation's red and combines with nothing.

**Considered and not registered:** no gate on Apple (AG8: +1.59 red events, precision 24.2%); feeding R1 and R3 nights (+1.01, 27.4%);
a lower respiratory-rate threshold (T33d: every such cell failed the precision guard); a confirmation that tolerates missing nights
(section 25: detection and false alarms rise together); HRV out of the gate (it is not in the gate; AC-3's item has nothing to act on
here); the daytime heart-rate gate (T13: no gain); a vaccine tag and a SHORT_SLEEP label (AC-3: they target false reds on both
devices and need their own preregistration); anything fitted to data beyond m and δ (no learned weights, no third-party code).

## 5. Versioning and contracts

- **Stage A (lab only, after approval, before any decision).** New `AcuteTuning` parts with production defaults, read only when
  `profile.nightSource == .appleWatch`: the route (δ, n, off by default), the route mode (replace or beside), the co-gate (δ, off),
  the gate's hot-night skin and merged respiratory statistic (current by default), the baseline fallback window (off), the Apple R0
  multiplier (current), and an Apple-only threshold scale (1). Defaults reproduce 2.19.0 bit for bit, so no version moves and every
  fingerprint stays (S3). A new CLI flag `--apple-acute-gap` with `--preset full` (tuning), `holdout` and `apple-gap-fresh` (the
  fresh seeds of section 7; the existing `fresh` preset is 20261001–03 and is not used), and `ReplayReport.Section` markers
  `replay-results-apple-acute-gap-grid`, `-holdout` and `-fresh`; no new data variant and no new random stream. Every cell runs the
  engine (exact for every output); any offline cross-check uses the engine's R0 multipliers
  (`AcuteGapDiagnostics.contextMultiplier`: CLOCK_SHIFT alone 1.25), not `CUSUMVariant`'s 1.5.
- **Stage B (only if section 9 says adopt and Roger approves adoption).** The default becomes the selected cell on Apple profiles:
  ModelEngine 2.19.0 → 2.20.0, the reason in the version documentation and the commit message. Apple-profile fingerprints and golden
  tests move (the acute outputs of Apple fixtures); WHOOP fingerprints stay, and one that moves is a defect. Storage: none (the
  rules are stateless). CHANGELOG "Changed outputs" line in the same commit (TS-5). Spec 7.1 gains the Apple rule; Methods copy and
  `MethodsContent` follow. Device checklist: the Apple values (respiratory-rate noise, wear) go to field validation.

## 6. What does not change (bitwise)

Every WHOOP-format output of every cell; every existing scenario, data variant, tally, report section and preset of the lab (the
existing `--preset smoke`, `--comparators --preset smoke` and `--acute-gap --preset smoke` outputs are byte-identical before and
after Stage A); every engine other than ModelEngine; the app and its stores.

## 7. What is measured

- **Seeds** (phase 7 plan 6.2 item 2): **tuning** 20260923–25 select; **holdout** 20260926–28 confirm; **fresh** 20261102–04
  confirm (checked on 2 November 2026: no preset, test or document uses them; AC-1 and the diagnosis have read the tuning seeds and
  AC-1 the holdout seeds, so the fresh set is the only one no one has seen). Phase 7 population, 40 users per seed, 730–1,095 nights,
  10⁴ calibration paths.
- **Scenarios:** `.appleNull` and `.appleAcute` for every cell; `.null` and `.acute` once per cell for S2. Robustness rows (section
  9): `AppleAblation.quietRespiration` (section 25's "+ respiratory rate without noise"), and the realism generator's
  `appleWatchRealismAllRealWear` (V7ar, wear not forced) if its Stage A is on the branch. (Update, 2 November 2026: Stage A is
  on the branch, but V7a failed the realism gate, so V7ar is not run under the realism preregistration; see question 2 for the
  replacement row R-a′.)
- **Metrics** (Apple panel, the definitions of AC-1 section 5 and table 37.G): infection-cluster detection (a red night in the first
  night … last + 2), with Wilson interval and the paired count of clusters gained and lost against C0 (exact McNemar p, reported);
  red events per active person-year (null, merged over 7 rows) and red days per 30 person-days; no-meaning pushes per person-year;
  the long-term layer per active person-year; alert precision (the acute run's red events whose first night is in an infection
  window); time to first red; vaccine clusters with a red; the look-alike rows of 38.AC4 (drinking, drinking on 2+ nights,
  training, luteal, travel, hot nights, none); users with at least one red event and the per-user rate; by sex and by Apple Watch
  class; for each family, detection interpolated at C0's red-event rate (AC-1's secondary row, reported).

## 8. Evaluation design (Nestor et al. 2023; EV-5)

| Criterion (Nestor et al. 2023) | How this preregistration meets it |
|---|---|
| 1. Training data predate test data. | Every rule is causal: night t reads rows up to t (M_t up to t−7). Selection on the tuning seeds; confirmation on the holdout and on fresh seeds no one has run. No candidate reads the lab's truth. |
| 2. The evaluation period is not cropped around events. | Alert rates over each user's whole active period in the null run; detection always beside the alert rate it costs, from the same runs; the matched budget is C0's own rate. |
| 3. Participants who never test positive stay in. | The null run is the always-healthy population: every rate over all its users, with users with any red event and the per-user rate. |
| 4. Look-alikes are told apart. | The look-alike rows of 38.AC4 for every cell, a binding drinking constraint (section 9 (e)), vaccine clusters apart from infections. Gaps: no vaccine-only null and no short-sleep look-alike (AC-3), and wear is forced around injected clusters (robustness row R-a). |

## 9. Budgets and decision rule (fixed now)

**Feasible** (tuning seeds, Apple panel, unrounded point estimates, each against C0 on the same seeds):

- (a) **matched budget:** red events per active person-year ≤ B₀, C0's own rate ("no more false alarms");
- (b) no-meaning pushes per person-year ≤ C0's + 0.05;
- (c) the by-sex hard budgets (R-P7-I20): red events ≤ 3.00, pushes ≤ 6.0, long-term ≤ 2 per active person-year, for men and women
  separately;
- (d) the precision guard (R-P7-I22): alert precision ≥ C0's − 0.5 points;
- (e) the drinking look-alike: null red events whose first red night's window (that night and the 3 before) has drinking on 2+
  nights (`RedAttribution.multiNightDrinking`), per active person-year, ≤ C0's + 0.05.

**Selected:** the feasible cell with the highest infection detection. Ties: detection within 0.5 points → fewer changed parts (each
of the route, the co-gate, C4a, C4b, C5, C6 and m ≠ 1 counts one), then the lower red-event rate, then the family order C4 < C6 < C5
< C3 < C2 < C1 (smaller engine change first), then the stricter cell (larger δ, then larger m). Rates within 0.05 are a tie on rate.

**Minimum gain:** the selected cell's detection must be at least C0's + 2.0 points on the tuning seeds (about 12 of 574 clusters
net). Otherwise the answer is no change.

**Confirmation (binding; no reselection):** on the holdout seeds and, separately, on the fresh seeds, the selected cell against C0 on
the same seeds: detection ≥ C0's + 1.0 point; red events ≤ C0's + 0.10; (b), (c) with the holdout tolerance (red events ≤ 3.15),
(d) with ≥ C0's − 1.0 point, (e) ≤ C0's + 0.10. Both sets must pass.

**Robustness:** R-a, wear not forced (V7ar): if V7ar exists when the confirmation runs, adoption also needs the selected cell's
detection ≥ C0's there on the tuning seeds (binding); if it does not, Roger decides whether to wait (question 2). R-a′, proposed
in question 2 because V7ar will not exist: V1a (Apple wear, which passed the realism gate) with wear not forced around injected
clusters, binding in the same way if Roger accepts it. R-b, no
respiratory-rate noise: reported, with the gain's change. R-c, by sex and Apple Watch class, time to first red, interpolation:
reported.

**Structural checks** (a failure is a defect, not a result; nothing else is read): S0, C0 reproduces sections 38 and 39 on the same
seeds (Apple tuning 1.73 red events and 247 of 574 clusters; holdout 1.78 and 270 of 579); S1, the smoke outputs of section 6 are
byte-identical; S2, every cell's WHOOP-format outputs equal C0's bit for bit; S3, every fingerprint and golden test unchanged at
Stage A; S4, the parallel run equals the sequential one.

**Recording** (6.2 item 6): every cell in every table, the look-alike rows included, and "preregistered in
`docs/plans/2026-11-02-apple-acute-gap-preregistration.md`, unchanged".

## 10. What makes "no change" the answer

Any of: no feasible cell gains 2.0 points on the tuning seeds; the selected cell fails the holdout or the fresh confirmation; R-a
fails where it is binding; a structural check fails (then the defect is fixed and the run repeated, nothing read before). Then
production stays, the report says so, and a new attempt needs a new preregistration with new seeds. "No change" is a likely answer:
the gap AC-1 found is +7.0 points on the tuning seeds but +2.6 (over budget) on the holdout seeds, and the forced wear around injected
clusters favours the candidates that need consecutive nights.

## 11. Commands

- Stage A, Linux preview (informal, a scratch file; `docs/replay-previews-linux.md` gets a copy without the marker lines):
  `swift run -c release EngineReplayCLI --apple-acute-gap --preset full --output <scratch>`, then `--preset holdout` and
  `--preset apple-gap-fresh`.
- Official (Roger's Mac, when asked): the same three with `--output docs/replay-results.md` (a new section numbered by merge order).
- Never for this work: a command that writes an existing section of `docs/replay-results.md` (section 37 by `--final`, 20.5 by the
  plain `--preset full`, 38 by `--comparators`, 39 by `--acute-gap`).

## 12. Order of work

1. Roger approves this document (or edits it: a changed grid is a new draft, committed before any run). Until then nothing runs.
2. Stage A on a `claude/...` work branch: the tuning parts and their tests (production defaults bit for bit, each part on hand-built
   rows, WHOOP untouched), the flag and the markers, the Linux preview, `docs/progress.md` in the same commit.
3. The Mac run of the three seed sets; the analysis beside the generated section.
4. The decision by section 9, explained to Roger in plain Chinese. Stage B only with his approval of adoption; a merge into `main`
   only with his explicit approval of that action, after the Mac validation (CLAUDE.md).

## 13. Questions for Roger

1. **Budget.** Is "no more red events than today on Apple" (section 9 (a)) the right bar, or may Apple spend up to the existing
   budget (3.00 per person-year, by sex) when detection rises? Recommendation: today's rate; Apple users would otherwise get more
   alerts than now for a gain that may not survive real wear.
2. **Forced wear.** The realism generator's Apple real-wear variant (V7ar) will not exist: its Stage A is on the branch, but V7a
   failed the realism gate on wrist temperature (the realism record of 2 November 2026), so the realism preregistration does not
   run V7ar, and building it would need a new realism preregistration. Wait for that, decide without a real-wear check, or use
   R-a′ (V1a with wear not forced)? Forced wear only changes the nights around injected clusters, so V1a without it has the gate
   statistics V1a passed with (the gate reads runs without injected clusters). Recommendation (updated 2 November 2026): R-a′ as
   the binding real-wear row; the plain rule's advantage is the kind that forced wear inflates, and R-a′ tests that without
   waiting.
3. **C1, a plain rule on Apple.** Is replacing Longroad's statistical rule with a NightSignal-style rule on Apple acceptable in
   principle (it would be the published rule, adapted), if it wins? Recommendation: yes as an experiment; Methods copy would say so.
4. **Fresh seeds.** Confirm 20261102–04 as the fresh set. Recommendation: yes.
5. **A lab defect found by the diagnosis.** `CUSUMVariant` (the "current" row of table H, said to equal the engine bit for bit) and
   `DayTrace.isOverThreshold` use the R0 multiplier 1.5 on nights whose only R0 label is CLOCK_SHIFT, where the engine has used
   1.25 since phase 7 Task 15; on the tuning seeds 10 of 480 runs differ by a red night. Fix it in the lab (future runs of the tables that
   read them would change; recorded sections stay as recorded), or leave it with a note? Recommendation: fix it in its own small
   commit before Stage A, with a note in the next official replay section; it touches no engine and no candidate.

Anything not answered follows the recommendation.

## Approval

Approval: **Roger, 3 November 2026** ("都按建议"), every question of section 13 as recommended:
1. The budget is today's Apple rate: no more red events than production on Apple (section 9 (a)).
2. R-a′ (V1a, which passed the realism gate, with wear not forced around injected clusters) is the binding real-wear row in
   place of V7ar.
3. A NightSignal-style plain rule on Apple (C1) is acceptable in principle if it wins, as an experiment; the Methods copy would say
   so.
4. The fresh seeds are 20261102–04.
5. The lab's CLOCK_SHIFT defect (`CUSUMVariant`, `DayTrace.isOverThreshold`: ×1.5 where the engine uses ×1.25) is fixed in its own
   commit before Stage A, with a note in the next official replay section.

Adoption of any candidate stays a separate decision of Roger's after the Mac run (section 12 item 4): an engine output change,
ModelEngine 2.20.0, new Apple fingerprints.
