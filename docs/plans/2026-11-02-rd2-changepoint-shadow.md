# RD-2: an online changepoint detector for unlabelled level shifts, in shadow

*Design note, 2 November 2026. Recommendation RD-2 (lane b, shadow first) of the
[backend and prediction research](../research/2026-11-01-backend-and-prediction-research.md), section "Readiness keeps the trial
convention but lacks a scoreable record", and table row 37. **Shadow only, nothing adopted:** no engine output, state, version or
fingerprint changes, nothing is stored, shown or pushed. Every setting below was declared in this note before the replay
evaluation was run and was not changed after its results. Promoting anything is lane (c): Roger's decision, a preregistration
committed before any replay, a ModelEngine version bump and new fingerprints (last section).*

*Status, 2 November 2026: implemented (`d8638ec6`, `ModelEngine.LevelShiftShadow`, replay section 41); Linux preview in
[replay-previews-linux.md](../replay-previews-linux.md), "2 November 2026: RD-2's changepoint shadow". Nothing is adopted.*

*3 November 2026 (Roger: RD-2 stays in shadow; read it on a copy of his store): lr-inspect section 16
(`InspectCore.LevelShiftShadowSection`) runs `LevelShiftShadow.run(rows:labels:)` with the declared settings over section 3's rows,
with the labels the engine had on each night from section 3's replay (`DailyEngineOutput.labels`, as the lab reads
`DayTrace.labels`), so the clean nights and the restarts are this note's. Per series it lists the nights used and not used by
reason, the restarts with their reasons and the alarms (date, direction, change start, size in SDs, p); beside each alarm, the
tier production showed on the alarm night and its changes in the 56 nights after, and the long-term layer's reports on the
same feature from ĉ to the alarm and in those nights. No physiological value is printed, nothing is replayed again, and no
setting changed.*

## Why

The public build is Apple Watch only (Roger, 2 November 2026: Apple Watch is the main body). Some level shifts in its nightly
series carry no label: a new Watch of the same model, a watchOS update that changes how SDNN or RMSSD is aggregated, a move, a new
medication, a lasting change in fitness. Until the engine's windows have rolled past such a shift, they mix two regimes:

- the lagged robust baseline (nights t−21…t−7, spec 7.1) holds both regimes for 21 rows, so the acute layer's z is off by the
  shift for three weeks;
- the slope's SWC band is recomputed every day from the last 28 rows (R-F1), so for about four weeks the 7-night mean is compared
  with a band from the old regime, and the tier leans to Care or Go;
- the DLM's level follows at the speed of its discount;
- the long-term layer's 8-week cumulative-change test (spec 7.2, every 28 days) is the only production layer that reports a
  lasting change, and it cannot tell a device artefact from physiology. On an SDNN-only Apple Watch (Series 8–11, SE) ln SDNN
  reaches the band only (`FeatureRow.lnSDNN`, ModelEngine 2.16.0), so no production layer reports a lasting HRV change at all.

Production handles the shifts it is told about (next section). RD-2 asks, beside production and without changing it, which
unlabelled shifts a Bayesian online changepoint detector would find, how fast, and how often it would raise a false alarm.

## How production handles labelled shifts today

| Event | Production's response | Where |
|---|---|---|
| A registered WHOOP change, a detected Apple Watch model change (`AppleNightAssembler.deviceChanges`), a night-source switch | The first row after it is `hardwareChanged`: the level process noise of five physiological features ×10 for 14 days, the acute detectors and the SWC band reset, the lagged baseline and the band look back no further than that row | `EngineRunner` step 0, `EngineSnapshot.applyHardwareChange`, `HardwareChangeFloor`, `Ingestion.HardwareChanges` |
| More than 14 nights without the gate feature | Detector statistics reset | `ColdStartGate.resetKind`, `ColdStart.detectorResetMissingDays` |
| More than 60 nights without it | Cold start again | `ColdStart.coldStartResetMissingDays` |
| Travel, altitude, feeling unwell, R1's drinking pattern, R3's immune response | The night is left out of the lagged baseline and the band | `Baseline.excludedLabels`, `SWC.excludedLabels` |
| Luteal nights (naturally cycling women with records) | Same-phase baseline window and phase offsets | `BaselineOptions`, `PhaseOffsets` |
| Anything unlabelled | Absorbed as the windows roll (21 rows for the baseline, 28 for the band) and as the DLM level adapts; reported, if large and slow enough, by the long-term layer | — |

The shadow detector restarts at the same labelled resets (hardware change, more than 60 nights without data) and skips the same
labelled nights, so it speaks only to shifts nobody labelled.

## What it watches

Two nightly series, each with its own detector (`ModelEngine.LevelShiftShadow`, method `rd2-level-shift 1.0.0`):

1. **Sleeping RHR** (`FeatureRow.sleepRHR`, bpm): Longroad's own lowest-10% statistic on Apple Watch, WHOOP's
   `resting_heart_rate` on WHOOP-format data. The lagged baseline, the acute layer, the DLM and the long-term layer read it.
2. **Nightly HRV as the slope reads it** (`FeatureRow.swcHRV`): ln RMSSD where the watch writes RMSSD (WHOOP; Series 12 and Ultra 4
   on iOS 27), otherwise ln SDNN. A switch between the two constructs restarts this series.

A night enters a series ("a clean night") when the row is detector-eligible (`isDetectorEligible`: scored, not calibrating),
carries a value, and none of its labels is in the baseline's excluded set (EXOGENOUS, TRANSIENT_IMMUNE, TRAVEL, ALTITUDE,
FEELING_UNWELL) or LUTEAL. The labels are those the engine had for that night when it ran (row labels, R1's same-night EXOGENOUS,
relabels known by then). LUTEAL nights are skipped because a luteal phase is a labelled, recurring level change of 2–4 bpm
(Jasinski et al. 2024; `UserTraits` draws 2.0–4.0 bpm) that the baseline treats as its own regime. Women who do not record their
cycle have no LUTEAL label; their cycle stays in the data, and the evaluation reports them separately.

Time advances one step per engine row (one night); a row without a clean value is a step with no observation.

## The model

Adams & MacKay's Bayesian online changepoint detection (BOCPD; R. P. Adams and D. J. C. MacKay, "Bayesian Online Changepoint
Detection", 2007, [arXiv:0710.3742](https://arxiv.org/abs/0710.3742)), exact apart from the declared truncation:

- **Segments.** The series is a sequence of segments. Within one, clean values are independent N(μ, 1/τ) with unknown μ and τ and
  the conjugate Normal-Gamma prior τ ~ Gamma(α₀, β₀), μ | τ ~ N(μ₀, 1/(κ₀τ)). Each hypothesis "the current segment began at row c"
  carries its posterior (μ, κ, α, β) and its posterior probability. The predictive of the next value is Student-t with 2α degrees
  of freedom, location μ and scale² β(κ + 1)/(ακ); the update with a value x is κ' = κ + 1, μ' = (κμ + x)/κ', α' = α + ½,
  β' = β + κ(x − μ)²/(2κ') (K. P. Murphy, "Conjugate Bayesian analysis of the Gaussian distribution", 2007, section 3).
- **Recursion.** Each row, every hypothesis continues with probability 1 − H, weighted by its predictive density of the row's
  value, and a new segment begins with probability H, weighted by the prior predictive; the weights are normalised. The new
  segment's first value is evaluated under the prior predictive in the same row, so evidence for a change shows on its first
  night (Adams & MacKay's Algorithm 1 evaluates it one step later; the model is the same up to that index). A row without a clean
  value applies the hazard and no likelihood. Densities are combined in log space with the maximum subtracted, so nothing
  underflows.
- **Hazard.** Constant, **H = 1/180** (an expected segment length λ = 180 nights). The research report suggests λ = 90–180 days
  as a design value, not a published one; no consumer application reports a hazard. The upper end makes the run-length prior
  favour long runs, the conservative side for false alarms; it corresponds to about two unlabelled lasting shifts a year.
- **Prior, per restart.** After a restart the detector collects a **warm-up of 28 clean nights** (the band's 28-row window,
  `SWC.establishmentWindowCycles`, counted in clean nights) and reports nothing. From them: μ₀ = their median; σ₀ = max(1.4826 ×
  MAD, floor); **κ₀ = 0.1** (a new segment's mean is a priori within about ±3σ₀ of the person's usual level, SD √(1/κ₀)·σ ≈ 3.2σ);
  **α₀ = 2** (the smallest integer shape with a finite prior mean of σ², worth four nights of variance information, so a new
  segment learns its own spread within about a week); **β₀ = (α₀ − 1)σ₀² = σ₀²** (prior mean of σ² is σ₀²). The floors are the
  devices' resolution as production already declares it: **1.0 bpm** for RHR (WHOOP reports whole beats), **0.06** for ln RMSSD
  (spec 5.5's band floor, WHOOP against ECG ±5.9%), **0.20** for ln SDNN (`SWC.sdnnMinimumHalfWidth`, section 29's table AN). The
  warm-up nights then form the first segment (the prior updated with them), marked as begun at the restart, not at a change.
  The prior is fixed until the next restart.
- **Truncation.** At most **R = 365 hypotheses** per series (a year of rows, so a whole seasonal cycle fits in the longest run).
  When a step would make 366, the oldest merges into the next oldest: their probabilities add and the merged hypothesis keeps the
  younger one's statistics, which are those of the clean values in the last 365 rows. Memory and work per row are bounded, the
  longest run's information is bounded too, and on a series shorter than 365 rows nothing merges, so the result equals the
  untruncated recursion bit for bit.
- **Determinism.** No randomness, no clock, a fixed iteration order (youngest hypothesis first) and sums in that order. `lgamma`,
  `log` and `exp` come from the platform's libm, so Linux and macOS may differ in the last bits (B3, TS-4); nothing here feeds a
  fingerprinted output.

## The alarm rule

On each clean night after the warm-up, for each series:

1. **A recent change is likely.** p = P(14 ≤ age ≤ 56 | data) ≥ **0.5**, where age is the number of rows since the hypothesis's
   segment began (the first night counts as 1) and only hypotheses that began at a change count. The minimum age of **14 nights**
   is longer than the episodes the engine already handles as transient: a luteal phase (`Menstrual.lutealWindowNights` = 13), an
   infection's red cluster (6.2 days in positives, Alavi et al. 2022, [doi:10.1038/s41591-021-01593-2](https://doi.org/10.1038/s41591-021-01593-2)),
   R3's immune response (5 nights). The maximum age of **56 nights** is the long-term layer's 8-week window (spec 7.2), so the
   detector speaks about the same span the long-term layer tests.
2. **Where it began.** ĉ is the start of the most probable hypothesis with age in 14…56, and at least **7 clean nights** lie in
   rows ĉ…t (half the minimum age, so a segment that is mostly gap does not alarm).
3. **The level before it.** The clean nights in rows ĉ − 28…ĉ − 1 (the band's 28-row window) number at least **14**
   (`SWC.baselineMinimumValidNights`); their median is the reference level m and σ = max(1.4826 × MAD, floor) its spread.
4. **A worthwhile size.** Δ = median of the clean nights in ĉ…t − m, and |Δ| ≥ **0.5 σ**: the smallest worthwhile change of the
   slope's band (spec 5.5, SWC = 0.5 × SD; for ln RMSSD with SD 0.15 this is the long-term layer's MCID 0.075). This step also
   removes a known weakness of BOCPD with independent segments: after a short episode the level returns, the model can only
   express that as a new segment, and that segment has Δ ≈ 0 against the nights before it.
5. **Held.** Steps 1–4 hold, with the same sign of Δ, on **3** consecutive clean nights; the alarm fires on the third. It fires once:
   the series is re-armed by a clean night on which they fail. Rows without a clean value neither advance nor break the count.
   *Clarification added while writing the unit tests, before any replay:* one change gives one alarm. A later alarm needs its ĉ at
   least 14 rows (the minimum age) after the previous alarm's ĉ, so a second hold on the same candidate after a night that fails
   does not fire again.

So an alarm needs about two weeks of a new level plus three nights. Each night the detector reports per series its status
(warming up or running), p, ĉ, Δ, m, σ, the hold count and whether an alarm fires.

## Restarts (the labelled resets)

A series restarts, clearing its hypotheses, warm-up and alarm state, at:

- a row with `hardwareChanged` (both series; that row's value is the new warm-up's first);
- a switch of HRV construct between clean nights, ln SDNN to ln RMSSD or back (HRV only);
- a clean night after more than 60 rows without one in that series (`ColdStart.coldStartResetMissingDays`; production starts
  cold again after such a gap).

## What it reports, and what it never does

It reports per night and series the values listed above, and per alarm the row, ĉ, Δ, m, σ, p and the direction. The detector
is a pure function of the rows and their labels: `LevelShiftShadow.run(rows:labels:)` and the incremental
`LevelShiftShadow.Tracker`.

It never feeds anything: no engine output, snapshot, version or fingerprint reads it; it does not reset, relabel, inflate a
variance or move a baseline; nothing is stored, drawn, written to a widget or pushed. The engine does not call it. It runs in the
replay lab (section 41, below), in lr-inspect section 16 on a copied store (since 3 November 2026), and in tests.

## The replay evaluation (section 41, `EngineReplayCLI --level-shift`)

Lab only; no existing section, scenario, data variant, random stream or preset changes (the existing `--preset smoke` report stays
byte-identical). Numbered 41 by merge order (40 is the TS-6 realism variants'; marker `replay-results-rd2`). Settings declared here,
before any run:

- **Population.** The tuning seeds 20260923–25 (`--preset full`, 120 users, 2–3 years each); the holdout seeds stay untouched for
  a later preregistration. Apple Watch panel first, WHOOP-format data second, the same people (AC-1's pairing).
- **Null runs.** Each person's production null run (`.appleNull`, `.null`), the traces AC-1 already uses.
- **Injected shifts.** Six unlabelled steps, each its own production engine run on the shifted rows: HRV **−0.20**, **−0.10** and
  **+0.20** ln (about −18%, −10% and +22%: a new Watch or an aggregation change; Apple's SDNN read 8.31 ms low against a chest
  strap, O'Grady et al. 2024, [Sensors 24, 6220](https://www.mdpi.com/1424-8220/24/19/6220)), and sleeping RHR **−3**, **−2** and
  **+3** bpm (a sustained fall from training, the long-term layer's MCID of 2 bpm, and a rise such as a medication change). Whole
  bpm, so WHOOP's integer readings stay integers. The step starts at life-plan night s = 420 + (11 × user index mod 84), which
  spreads the starts over twelve weeks of weekdays after both layers are established, and adds to the reading of every night
  from s (sleeping RHR; ln RMSSD and ln SDNN). Nothing else changes: other channels, labels, wear, the random streams.
- **Detector metrics.** Detected: an alarm on the shifted series with the shift's sign within 120 nights after s; the delay in
  nights (median, quartiles); the error of ĉ. The same rule applied to the person's null run at the same s gives the chance level.
  Null alarms per person-year (after warm-up) by series and panel, by sex and cycle recording, and by Apple Watch class; the share
  of people with at least one.
- **Production metrics, on the same injected runs.** The long-term layer: a finding on the shifted key with the shift's sign within
  120 nights after s (rate, delay, and the same rule on the null run). The slope: nights in the 56 after s whose sustained band
  position differs from the null run's. The acute layer (RHR shifts): red events and yellow nights in the 56 nights after s,
  against the null run. HRV results are split by construct (ln SDNN, ln RMSSD).
- *Reporting added after the 8-user smoke run, before the full run (no setting changed):* gate-withheld nights beside red and
  yellow, and for the null alarms two look-alikes, the share of drinking nights (life plan) and of TRAINING-labelled nights in the
  alarms' new segments against their share of all running nights.
- Nothing is selected, adopted or compared with a target.

## Promotion is lane (c)

Promotion means letting an alarm change production, for example treating it like a labelled reset: restart the lagged baseline
and the band from ĉ, raise the DLM's level variance for a while, or mark the long-term layer's next finding as a possible device
artefact. Each of these changes engine outputs. It would need Roger's decision; a preregistration committed before any replay
(objectives, a null-alarm budget per person-year, candidates, tie rules, the holdout seeds and fresh seeds never run); a ModelEngine
version bump and new fingerprints. The settings above would be its starting candidates, not its result. A dependence-aware
likelihood (nightly values are autocorrelated, φ about 0.3–0.6, while the model assumes independence) is a natural candidate
there.
