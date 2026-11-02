# CY-1: a temperature-anchored ovulation detector in shadow

*Design note, 2 November 2026. Recommendation CY-1 (number 31, lane b, shadow first) of the
[backend and prediction research](../research/2026-11-01-backend-and-prediction-research.md), section "The menstrual cycle
ramps over three weeks, so a binary luteal window misfits RHR". Roger asked on 2 November 2026 to keep working through the
research recommendations. **Shadow only, nothing adopted:** no engine output, version or fingerprint changes, and nothing is
stored. Promoting anything, a temperature-anchored LUTEAL label or graded cycle offsets (CY-2), is Roger's decision and needs a
preregistration committed before any replay, a ModelEngine version bump and new fingerprints.*

## Why

The research argues that the luteal phase is better found from the person's temperature than from the calendar. Calendar
prediction misses by 3 days or more in about a quarter of cycles (Gonzalez et al. 2026, npj Digit Med,
[doi 10.1038/s41746-026-02799-9](https://doi.org/10.1038/s41746-026-02799-9)). Apple's wrist-temperature algorithm placed
ovulation retrospectively with a mean absolute error of 1.22–1.59 days in about 80% of cycles (Wang et al. 2025, Hum Reprod,
[doi 10.1093/humrep/deaf005](https://doi.org/10.1093/humrep/deaf005)). Oura's physiology method reached 1.26 days, against 3.44
for the calendar method (Thigpen et al. 2025, JMIR, [doi 10.2196/60667](https://doi.org/10.2196/60667)). Nocturnal RHR also
ramps across the cycle: in 45,811 WHOOP cycles it fell to a low near day 5 (−1.83 bpm) and peaked near day 26 (+1.64 bpm), an
amplitude of 2.73 ± 1.95 bpm in naturally cycling users against 0.28 bpm on the pill (Jasinski et al. 2024, npj Digit Med,
[doi 10.1038/s41746-024-01394-0](https://doi.org/10.1038/s41746-024-01394-0)). These figures are as the research report quotes
them; its verification table asks for Jasinski's amplitude and its inclusion rules to be re-checked against the full text before
they become priors. The Wang, Thigpen and Gonzalez figures were not re-read for this note either.

## What production does today (a correction to the report's wording)

The report says that `CycleModel` labels as LUTEAL the 13 nights before the predicted next period. That is the anchored rule of
phase 7 Task 12 (R-P7-17), which two preregistrations did not adopt (R-P7-M12, R-P7-M13). Production is still
`MenstrualTuning.production = .legacy` (ModelEngine 2.19.0): `ContextLabelSequencer` labels LUTEAL every night in the second
half of the cycle counted from the latest logged period start, modulo the profile's cycle length (`MenstrualAnchor.isLuteal`).
LUTEAL nights use the stratified luteal baseline and are in R0's label set (threshold × 1.5). The shadow therefore compares the
temperature-anchored window with both calendars: production's actual labels (read from the rows, what the engine sees) and the
anchored rule's window (`CycleModel.phase`).

## Inputs: nothing new is stored

- The rows lr-inspect already builds (`InspectAnalysis.rows`, labelled as production labels them). `FeatureRow.skinTemp` is
  Apple Watch's sleeping wrist temperature (`appleSleepingWristTemperature`, the night's median, `AppleNightPhysiology
  .wristTemperature`, through `AppleNightAssembler`) or, on WHOOP nights, WHOOP's skin temperature. `FeatureRow.sleepRHR` is
  the night's sleeping RHR.
- Only nights the engine's baseline would use: detector-eligible (scored, not calibrating) and none of
  `EngineParameters.Baseline.excludedLabels` (travel, altitude, feeling unwell, the acute layer's labels), the nights
  `PhaseOffsets` reads.
- The cycle model of the stored snapshot (`CycleModel`: logged period starts, the profile's cycle length). Only completed cycles
  are judged (`CycleModel.completedCycles`: two logged starts 20–45 nights apart, not starting in a reproductive gate).

No store, record or schema changes; the verdicts are computed when lr-inspect runs, so a preregistered grid can vary the
thresholds over the same nights.

## The detector (`ModelEngine.TemperatureOvulationShadow`, `cy1-temperature-ovulation-shadow 1.0.0`)

Retrospective, per completed cycle. Day 1 is the period's first night. A night c is a candidate when it lies in the acceptance
window and the cycle has enough temperature nights before and from it. With the level L, the median of the cycle's temperature
nights before c, c is accepted when all four tests pass:

1. **It starts the high run:** the last temperature night before c is below L + 0.2 °C.
2. **The step is sustained:** c and the next two temperature nights (within four calendar nights) are each at least L + 0.2 °C.
3. **It holds:** the median of the cycle's temperature nights from c to the night before the next period is at least L + 0.2 °C.
   A luteal high phase lasts until menses; a short bump (a hot spell, a short illness) does not.
4. **The fever guard:** over the two nights before c and the three confirming nights, no three consecutive nights have a median
   sleeping RHR more than the expected luteal amplitude above the median of the nights before c.

Of the accepted nights the detector takes the one whose confirming nights stand highest above L (the earliest on a tie). The
temperature-anchored luteal window runs from it to the night before the next period. Ovulation would be placed on the night
before; the window covers the nights the shift is on, which is what a LUTEAL label is for.

| Constant | Value | Source |
|---|---|---|
| `minimumShift` | 0.2 °C | Research CY-1, "a sustained step of at least 0.2 °C"; the shift Apple's validated algorithm acts on (Wang et al. 2025) |
| `confirmingNights` | 3 | Research CY-1, "over three or more nights" |
| `maximumConfirmationSpan` | 4 nights | **Design choice**: one missing night tolerated among the three |
| `minimumReferenceNights` | 4 | **Design choice**: the level is a median of at least four nights; four fit before the window opens even in a 21-night cycle |
| Window | cycle days 8–25 of a 28-night cycle, scaled: round(8·E/28) to round(25·E/28) | Research CY-1, "accepted only between about days 8 and 25 of the expected cycle length". Scaling with E is a **design choice**: in a 40-night cycle ovulation falls near day 26, which a fixed day 25 rejects (E = 22 gives days 6–20, E = 40 days 11–36) |
| Expected length E | the median of the up to six logged cycles before the cycle (three or more), else the profile's length | The anchored rule's as-of length (`CycleModel`), else the length production's calendar uses |
| `feverRHRRise` | 2.73 bpm | Research CY-1, "rejected when an RHR cluster exceeds the expected luteal amplitude"; Jasinski et al. 2024's mean amplitude |
| Personal bound | the person's established amplitude (below) when larger | **Design choice**: "expected" read as the person's own once measured |
| `illnessRuleRHRRise` | 4 bpm, the guard's ceiling | The published two-night illness rule's rise over baseline as the report quotes it (NightSignal, Alavi et al. 2022): a cluster that rule would flag is never accepted |
| `guardLeadNights` | 2 | **Design choice**, from the lab check: on a fever's tail the three confirming nights alone can sit under the bound |
| RHR nights for the guard | 2 of each 3 nights, 3 before c | **Design choice**; a step with too little RHR is rejected, not accepted unguarded |

## The amplitude and the fall-back

Per completed cycle, each night's sleeping RHR minus the cycle's median: the median over the last five nights before the next
period minus the median over cycle days 3–7. Jasinski et al. 2024 place the low near day 5 and the peak near day 26; Gonzalez
et al. 2026 report that the RHR and HRV extremes stay near days 4–5 whatever the cycle length, so the low bin is fixed in days
since menses, and the high bin is counted back from the next period, where the luteal phase is the stable part (Bull et al.
2019, as `EngineParameters.Menstrual.lutealWindowNights`). A cycle needs three nights in each bin. The person's amplitude pools
the centred values of the most recent six cycles that have one; with three such cycles it is established. Both bin widths are
design choices.

The fall-back, research CY-1: "a naturally cycling user whose amplitude stays near zero for three or more cycles (anovulatory
cycles, unrecorded contraception, perimenopause) should fall back to no offset rather than a wrong one". The shadow's state is
**no offset** when the most recent three cycles pool to under 1.0 bpm, **offset** when they pool to 1.0 bpm or more, and **not
established** with fewer than three. The 1.0 bpm line is a **design choice** between the pill users' 0.28 bpm and the
naturally cycling mean of 2.73 ± 1.95 bpm (Jasinski et al. 2024). Pooling the three cycles, rather than requiring each to be
near zero, keeps one noisy cycle from deciding. The section also prints the days-since-menses curve: pooled centred medians in
four-night bins (cycle days 1–4, 5–8, …, 25–28, 29 on).

## What it reports: lr-inspect section 15

"Cycle temperature shift in shadow (CY-1)", for a woman with a recorded cycle (as section 10):

- the rule with its thresholds, from the constants; completed cycles found, without a shift, and not judged (no expected
  length, too few temperature nights, no night in the window to test); the steps the fever guard rejected, and those with too
  little RHR for it;
- per cycle: start, length and expected length, window, temperature nights, the shift night and its confirmation night, the
  step (°C over the level), production's first LUTEAL night and the disagreement in nights, the anchored rule's first luteal
  night and its disagreement, production's LUTEAL labels that would be lost and gained, the guard's bound, the cycle's RHR
  amplitude;
- over the cycles with a shift: the disagreement's median and range and the cycles 3 nights or more apart; the labels on scored
  nights that would flip against production and against the anchored rule where it has a window; the high phase's length and
  how many nights after its first night the step is known;
- the amplitude, its fall-back state and the curve;
- **the counterfactual**: section 3's full replay against a second full replay of the same rows with the temperature-anchored
  LUTEAL labels in the cycles with a shift (same profile, seed and calibration budget, starting from section 3's calibration
  memo), counting the rows relabelled, the days whose sustained tier changes (by pair) and the red days. Cycles without a shift
  keep their calendar labels. It prints no absolute physiological value, only counts, nights and differences.

## What it never does

- It never changes a label, an engine input or an output: production never calls it, and nothing here is in
  `DailyEngineOutput`, `EngineSnapshot`, the store or a fingerprint. ModelEngine stays 2.19.0.
- It never relabels a fever as luteal when the fever's RHR shows: a step whose surrounding nights carry a fever-sized RHR
  cluster is rejected, and the cycle keeps its calendar labels. (On the lab's noisiest nights this held in 201 of 204 infected
  cycles, not all; see below.)
- It never judges the open cycle, a cycle with one logged start, or a cycle inside a reproductive gate.
- It shows nothing in the app and names nothing to the user.

## Lab check (Linux, 2 November 2026; `TemperatureOvulationLabTests`, no lab source changed)

On the lab's Bull cycles (300 cycles' worth, follicular 16 ± 4, luteal 12.5 ± 1.5, the lab's luteal ramp to +0.3 °C over three
nights and +2 bpm, 0.05 °C nightly noise): the shift was found in 241 of 275 ovulatory cycles, 203 of them within two nights
after ovulation, and in none of 19 anovulatory cycles. An injected follicular infection (the lab's shape, 5 nights, +0.5 °C and
+6 bpm at the peak) was never taken for the shift at 0.05, 0.1 or 0.2 °C noise; the guard fired in 142, 111 and 82 of 259
cycles, and the step's other tests removed the rest.

On the lab's own women (20 naturally cycling women of the phase 7 population, seed 20260923, two years each; the guard as
lr-inspect applies it), nights are much noisier: skin temperature with an AR noise of 0.15–0.3 °C (plus 0.25 °C and a
per-person offset on the Apple readings), RHR noise of 1.3–2.6 bpm plus drinking, training and late nights, and a luteal RHR
step of 2–4 bpm (around spec 5.1's +2.7–3.9) reached within three nights. WHOOP-format skin temperature: 168 of 419 ovulatory
cycles found (329 without the guard), median shift one night after ovulation, 64 within two nights after it, 103 within three
nights either way;
7 of 32 anovulatory cycles had a false shift. Apple Watch readings: 107 of 419 ovulatory cycles not judged (no wrist temperature
on SE, the five-night warm-up, wear), 116 found (211 without the guard), median one night after ovulation, 38 within two nights
after it; 5 of 32 anovulatory cycles had a false shift. With the lab's infections, 3 of 204 cycles that overlap an infection put
the shift inside it, each where the nights before the step already carried raised RHR (drinking nights) or the infection began
on the night of ovulation. These numbers are a Linux preview of a synthetic population; they choose nothing.

## Open calibration questions (for the preregistration, not answered here)

1. **The guard's bound.** On the lab's population the guard costs about half the detections, because the lab's luteal RHR rises
   2–4 bpm within three nights, as fast as a fever's. Jasinski et al. 2024's ramp, low at day 5 and peak at day 26, would leave
   the early luteal nights well under 2.73 bpm, but no Longroad data shows it yet. Candidates: 2.73 bpm, the person's amplitude
   (as now), 4 bpm, or the cluster's rise relative to the person's own early-luteal rise.
2. **Respiratory rate.** A luteal rise in respiratory rate of about 0.4–0.5 rpm (the report's arithmetic), against the audit's
   0.17 rpm noise, could make respiratory rate "confirm" a luteal RHR rise in the acute layer's secondary gate (z ≥ 2 over a
   0.3 rpm floor) unless `PhaseOffsets` removes it. Production does not subtract phase offsets (`.stratifiedR0`), and the offsets'
   prior is +0.2 rpm. CY-2 would tie the respiratory-rate and temperature offsets to the ovulation-anchored window.
3. **The skin-temperature floor.** The female skin-temperature z floor is 0.3 °C (`Baseline.femaleSkinTempScaleFloor`), larger
   than the 0.2 °C shift Apple's algorithm acts on, so a 0.2 °C step is at most z 0.67 in the acute layer: the luteal step cannot
   open the gate, but neither can a fever of that size. Whether the floor should move with a temperature-anchored offset is open.
4. **The window.** Scaled with the expected length (as here) or fixed at days 8–25 as the report's literal reading; and whether
   to require a plausible high phase (Bull et al. 2019: luteal 12.4 ± 2.4 days), since the window allows a high phase of three or
   four nights.
5. **Labels in time.** The window is retrospective; the step is known two nights after its first night at the earliest. Real-time
   labels (R-P7-M1, as-of) would start at the confirmation night; retrospective ones need the replay from the shift night that
   `EngineService` already runs when a late period start changes the cycle (`menstrualAnchorChanged`).
6. **Apple's warm-up and real noise.** Apple builds its wrist-temperature baseline over about five nights (field validation 71), and
   the nightly noise of `appleSleepingWristTemperature` is unmeasured. Field validation 80 asks for both.
7. **The fall-back line** (1.0 bpm over three pooled cycles) and the amplitude's bins.

Once the amplitude is measured, the research notes that a wellness-framed Insight ("your overnight heart rate usually runs about
X bpm higher in the days before your period") becomes possible; that too would be Roger's decision, after CY-2.

## Promotion

Nothing here is adopted. CY-2 (graded RHR/HRV offsets, an ovulation-anchored window for respiratory rate and temperature, the
fall-back) or any LUTEAL label from this detector changes engine output: Roger's decision, a preregistration with objectives,
constraints, candidates and tie rules committed before any replay, a ModelEngine version bump and new fingerprints. The lab's
synthetic temperature model would need to be checked against field validation 80 first, so that the preregistered replay is not
tuned to the lab's noise.

## Tests

- `TemperatureOvulationShadowTests` (ModelEngine, Linux, 26): the step and its four tests on hand-built nights (the threshold,
  short bumps, a rise before the window, the largest step and ties), the window for 21–45-night cycles, a short and a long
  cycle, the fever guard (a fever at the shift, a follicular fever before a real shift, the bound, the lead nights, the personal
  bound and its ceiling, too little RHR), missing nights, sparse cycles, input order, the amplitude, the near-zero fall-back, the
  curve, and stored rows against production's legacy labels and the anchored rule, with the counterfactual rows.
- `TemperatureOvulationLabTests` (EngineReplayLab, Linux, 3): the lab check above.
- `CycleTemperatureShadowSectionTests` (InspectCore, Mac only, 4; type-checked on Linux): the table, the disagreement and label
  lines, the amplitude, a fever cycle, the counterfactual against real replays, and the sections' order.
