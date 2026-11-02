# Preregistration: External Comparator Arms for the Acute Layer (AC-1, Replay Lab Only)

Date: 2 November 2026. Base: `claude/sleepy-meitner-fcf9up` at `a0aadf8d` (ModelEngine 2.19.0, AgeEngine 3.7.0, SceneEngine 3.9.0).
Status: **a lab-only comparison (lane b of the [backend and prediction research](../research/2026-11-01-backend-and-prediction-research.md),
recommendation 32, AC-1).** No candidate is proposed for adoption, no engine output changes and nothing a user sees changes. This
document was committed before any comparator code existed and before any run of either arm; no number in it comes from a run of
an arm. Longroad's own numbers quoted here are the recorded section 37 of `docs/replay-results.md`.

It follows CLAUDE.md (the grid, the matching rule and the tie rules are committed before any run and are not changed after
results), section 6.2 of the [phase 7 plan](2026-09-25-phase7-algorithms-and-data.md) (tuning seeds select, holdout seeds confirm,
ties) and the [replay preregistration template](templates/replay-preregistration.md) (sections 7 and 8 below). Roger asked on
2 November 2026 to keep working on the research recommendations overnight; this comparison is descriptive, so the template's
approval line is replaced by the note at the end.

## 1. Question

The only large prospective real-time deployment of illness alerts from wearables is Alavi et al. 2022
([doi 10.1038/s41591-021-01593-2](https://doi.org/10.1038/s41591-021-01593-2); preprint medRxiv 2021.06.13.21258795). Its rule,
NightSignal, turns red when overnight resting heart rate (RHR) is at least 4 bpm above the participant's streaming median on two
consecutive nights; it detected 80% of positive cases, against 72% for an online CuSum after Mishra et al. 2020
([doi 10.1038/s41551-020-00640-6](https://doi.org/10.1038/s41551-020-00640-6)), at a day-level specificity of 87.7%. The research
report notes that 12.3% red days is about 3.7 red days per 30 person-days, while Longroad's replay budget is about 2.4–3.0 red
events per active person-year, so the published sensitivities cannot be compared with Longroad's 67.9% (section 37) unless the
alert rates are matched. This preregistration adds both published rules to the replay lab as **external comparator arms**,
reimplemented from the papers' Methods (no code from the authors' repository is read or reused: its licence is unverified, research
report, "Open code and datasets"), runs them on the lab's existing paired populations, and reports detection against alert rate
beside Longroad's production acute rule.

## 2. The two arms, as implemented

Each arm reads one value per night: the overnight sleeping RHR that Longroad's detector sees (`DayTrace.rhr`, from the production
feature row), in night order (`DayTrace.night`). A night without a value is missing. Neither arm reads labels, the second channels,
the lab's truth (injection schedule, cycle phase, drinking) or any later night. Details the papers' Methods (as available to this
session) do not fix are marked **A1…A12**; they are assumptions of this reimplementation, not of the papers.

### 2.1 NightSignal-style arm (Alavi et al. 2022)

- **Baseline:** the median of every earlier night's value (the "streaming median of the average overnight RHR"). Tonight is not in
  its own baseline (A1). Earlier alert nights stay in the baseline (A2). An even count takes the mean of the two middle values (A3).
  The arm alerts only once the baseline holds at least 14 nights (A4; it does not affect any count below, because counting starts
  where Longroad's confirmation layer is active, after at least 56 scored nights).
- **Night levels:** d = tonight − baseline. Elevated: d ≥ δ (published δ = 4 bpm). Yellow: d ≥ δ − 1 (published 3 bpm) and not red.
- **Red:** tonight and the n − 1 nights before it are all elevated and calendar-consecutive (published n = 2). A missing night breaks
  the run (A5: the paper's two nights are consecutive calendar nights). Red lasts while the run lasts.
- **Input** (A6): the paper averages heart rate between 00:00 and 07:00; the lab simulates one nightly sleeping-RHR value (WHOOP's
  integer resting heart rate, the Apple night assembler's lowest-decile statistic), so the arm reads that value. Its night-to-night
  noise is likely smaller than the paper's average, which favours the arm at a fixed δ.
- Not reproduced: the paper's six-state machine itself (only its published thresholds and its red rule are used; yellow is kept for
  completeness and never scored), and the green/red display to participants.

### 2.2 Snyder-style CuSum arm (Mishra et al. 2020, as run online in Alavi et al. 2022)

- **Residuals:** z_t = (x_t − mean) / SD over the valid nights among the 28 calendar nights before t (the published 28-day sliding
  baseline), sample SD; at least 14 valid nights (A7); no residual when the SD is 0.
- **Reference value:** k = ½ · Q_q of the calibration residuals: q = 0.90 for the published short-term setting, q = 0.99 for the
  long-term one; Q is the linear-interpolation quantile (R type 7, A8); k is floored at 0 (A9).
- **Statistic:** C_t = max(0, C_{t−1} + z_t − k) on each night with a residual; a night without one (missing, or too few nights in
  its window) leaves C unchanged and is not significant (A10).
- **Calibration and null:** the first 28 nights with a residual after a start or restart are the baseline (A11: the paper's
  baseline period, counted in nights). On the 28th, k is set from their residuals and C is run over them from 0; those 28 values
  are the null distribution, C continues from the last of them, and nothing alerts during the baseline. A night is
  **significant** when C_t > 0 and its empirical p-value #{null ≥ C_t} / 28 is below α = 0.01 (published), that is C_t above every
  null value, times the grid's multiplier m (published m = 1): significant iff C_t > m · max(null).
- **Red:** significant tonight and the night before (calendar-consecutive), with C still rising (C_t > C_{t−1}) or red already on
  the night before. This is the paper's confirmation, in nights: an alarm candidate is kept when the statistic keeps increasing
  for 24 hours (A12). The paper also removes a kept alarm whose statistic returns to zero within 48 hours; a real-time count cannot
  undo a night already shown, so a red night stays counted (Longroad's own R3-revoked reds also stay counted).
- **Restart:** more than 14 consecutive missing nights restart the arm: C = 0 and a new calibration (published: "missing more than
  14 successive days").
- **Input:** the same nightly value as 2.1; the paper works on hourly resting heart rate (steps zero in the 12 minutes before), so
  this is a nightly adaptation (A6).

### 2.3 Longroad (reference row)

The production engine (ModelEngine 2.19.0) on the same traces: red = `DayTrace.cusumIsRed` (the confirmation layer, its secondary
gate, R0 labels and R3 included). It is not swept.

### 2.4 Sources and what still needs checking

nature.com and NCBI/PMC were not reachable from this session. The rules above come from the published abstract and Methods as
quoted by search extracts of the paper and its preprint (the 28-day window, ½ of the 90% or 99% residual quantile, α 0.01, the
24-hour and 48-hour confirmation, the 14-day restart, the 00:00–07:00 average, the streaming median, the 3 and 4 bpm thresholds and
the two-night red rule) and from the team's earlier notes on both papers (`docs/research/01-六角度调研.md`, sections on Mishra 2020
and Alavi 2022). A1–A12 must be checked against the full Methods before any number from this comparison enters Methods copy or a
decision, as the research report's "Figures to verify" section asks for every extract-level figure.

## 3. The grid (fixed now)

| Arm | Family | Cells | Published cell |
|---|---|---|---|
| NightSignal-style | n = 2 nights | δ ∈ {3, 4, 5, 6, 7, 8, 9, 10} bpm | δ 4, n 2 |
| NightSignal-style | n = 3 nights | δ ∈ {3, 4, 5, 6, 7, 8, 9, 10} bpm | — |
| CuSum | q = 0.90 | m ∈ {0.5, 1, 1.5, 2, 3, 4, 6, 8} | q 0.90, m 1 (short-term) |
| CuSum | q = 0.99 | m ∈ {0.5, 1, 1.5, 2, 3, 4, 6, 8} | q 0.99, m 1 (long-term) |

32 cells, all computed offline on the same production-engine traces. Order of nearness to the published cell (used by the tie rule):
NightSignal by |δ − 4|, then n = 2 before n = 3, then the smaller δ; CuSum by |m − 1|, then q = 0.90 before 0.99, then the smaller m.

## 4. Populations, seeds and scenarios

- Phase 7 population (`ReplayPopulation.phase7`), 40 users per seed, 730–1,095 nights each, 10⁴ calibration paths: the `full` /
  `apple` construction. **Tuning seeds** 20260923–25 select; **holdout seeds** 20260926–28 confirm (6.2 item 2). One CLI run computes
  both.
- Scenarios, each run once by the production engine: the null (`.null`), the injected acute clusters (`.acute`: infection clusters of
  4–9 nights at +4…9 bpm peak, and 3-night vaccine clusters, about 90 nights apart), and the same two for the same people wearing only
  an Apple Watch (`.appleNull`, `.appleAcute`). Two panels: WHOOP-format data and Apple Watch data. No new scenario, data variant or
  random stream.

## 5. Metrics (definitions)

For each panel, Longroad and every cell:

- **Exposure:** the null run's rows on which Longroad's confirmation layer is active (`layers.acuteCUSUM`), the denominator of the
  lab's red-event rate (`NullTally.cusumDays`). Comparator red nights count only on rows where the run's own confirmation layer is
  active (in the null run and in the acute run alike); the arms themselves run from each user's first night.
- **Red events per active person-year:** red rows merged when within 7 rows of the previous red (`NullTally.mergedCount`, the same
  rule as Longroad's push count), ÷ (exposure ÷ 365.25). **Red days per 30 person-days:** red nights ÷ exposure × 30. Users with at
  least one red event (EV-5's always-healthy row) and the per-user red-event rate (median and quartiles).
- **Infection-cluster detection:** a cluster is detected when a red night falls in its window, first night to last night + 2
  (`EffectEvaluator.window`), with a 95% Wilson interval; **time to first red:** nights from the cluster's first night to the first
  red night in the window (median and quartiles); background hits: the paired null run red in the same window.
- **Reported only:** vaccine clusters with a red (6-night window); alert precision, the share of the acute run's red events whose
  first night is in an infection window (as table AL); mean red-cluster length in nights, in the null and in infection windows (AC-2's
  measure: Alavi's 6.2 days in positives against 3.5–3.7); and the look-alike shares of null red nights (drinking, hard training,
  luteal nights, travel, hot nights, none of these; `RedAttribution`) beside the same shares on all exposure nights with a value.

## 6. Matching rule (fixed now)

- **Budget:** B = Longroad's red events per active person-year on the same panel and seeds.
- **Matched cell of a family** (tuning seeds): the cell with the highest infection-cluster detection among the family's cells whose
  red-event rate is ≤ B. Ties: detection within 0.5 percentage points → the lower red-event rate; rates within 0.05 per person-year →
  the cell nearer the published one (section 3). No cell at or under B → "budget not reached in the grid", and the family's
  lowest-rate cell is shown instead, marked.
- **Matched cell of an arm:** the better of its two families' matched cells, by the same rule.
- **Secondary, reported:** each family's detection linearly interpolated at B between the two cells whose red-event rates are nearest
  below and above B ("not bracketed" otherwise).
- **Holdout seeds:** the cells chosen on the tuning seeds are reported as they are, beside Longroad on the same seeds; no reselection.
  The interpolation is repeated on the holdout seeds.
- **Also reported:** each arm's published cell unmatched, and its red days per 30 person-days beside Alavi's 12.3% (about 3.7).
- **No decision follows.** Whether Longroad's detection is above or below a matched comparator is descriptive. Any change to the
  acute layer motivated by it is a lane (c) item with its own preregistration, new seeds and Roger's decision.

## 7. Evaluation design (Nestor et al. 2023; EV-5)

| Criterion (Nestor et al. 2023) | How this comparison meets it |
|---|---|
| 1. Training data predate test data. | Both arms are causal: night t reads only nights before it (the median, the 28-night window, the calibration null). Cells are matched on the tuning seeds and confirmed on the holdout seeds. Nothing reads the lab's truth. |
| 2. The evaluation period is not cropped around events. | Alert rates are over each user's whole active period in the null run; detection is always shown beside the alert rate it costs, from the same runs. |
| 3. Participants who never test positive stay in. | The null run is the always-healthy population; every rate is over all its users, with the share of users with any red event and the per-user rate. |
| 4. Look-alikes are told apart. | The look-alike shares of section 5 for Longroad, the published cells and the matched cells; vaccine clusters reported apart from infections. |

## 8. What does not change (bitwise)

Every existing scenario, variant, tally, report section and preset of the lab; every engine, the app and its stores. Structural
checks: **S0**, Longroad's WHOOP row reproduces section 37 (tuning: 2.40 red events per active person-year and 390/574 infection
clusters; holdout: 2.63 and 386/579) — a difference is a defect to explain, not a result; **S1**, the existing report's `--preset smoke` output
is byte-identical before and after the change; **S2**, the comparator tallies are identical run in parallel and sequentially.

## 9. Commands

- Official (Roger's Mac, when asked): `swift run -c release EngineReplayCLI --comparators --preset full --output docs/replay-results.md`
  writes a new section between the markers `replay-results-ac1:begin` / `:end` (heading prefix 38., numbered by merge order;
  `--whoop-only` skips the Apple panel). `--preset smoke` is the test-sized run.
- Linux preview (informal): the same command with `--output` in a scratch file; the text goes into `docs/replay-previews-linux.md`
  without the marker lines.
- Never for this work: any command that writes an existing section of `docs/replay-results.md` (section 37 by `--final`, section 20.5
  by the plain `--preset full`, any other flag's section).

## Approval

Not required for this comparison: it adopts nothing and changes no output, and Roger asked on 2 November 2026 for the research
recommendations to be pursued overnight. Using its result in any decision (a change to the acute layer, a Methods or marketing
sentence) needs a separate preregistration and Roger's approval. **Confirmed by Roger on 2 November 2026** ("按你的思路走可以").
