# DQ-1: Apple night quality gates in shadow

*Design note, 2 November 2026. Recommendation DQ-1 (lane b, shadow first) of the
[backend and prediction research](../research/2026-11-01-backend-and-prediction-research.md), section "Apple Watch signals are
sparse and shifting, so quality gates matter more than models". Roger asked on 2 November 2026 to keep improving the research
recommendations overnight. **Shadow only, nothing adopted:** no engine output, version or fingerprint changes. Promoting any rule is
DQ-2, which needs Roger's decision, a preregistration committed before any replay, a ModelEngine version bump and new
fingerprints.*

## What it does

The public build is Apple Watch only, and its nights are thin. Before Series 12, background SDNN arrives every 2–4 hours, so a
night holds 0–4 readings. Heart rate can cover a night only partly: a Watch that dies at 02:00 still gives a sleeping RHR, drawn only from early
sleep. RMSSD (Series 12, iOS 27) is written while the person lies awake too. DQ-1 asks what the night's inputs to ModelEngine
would be under three quality rules, and how often and how much they would differ from what production feeds.

`Ingestion.AppleNightQualityShadow` (version `dq1-apple-night-shadow 1.0.0`) answers this per night. It reads the assembler's own
production values (`AppleNightAssembler.assemble`) and puts the shadow's values beside them. lr-inspect section 14 counts the
result over the stored nights. Production never calls it.

## The rules and their thresholds

| Rule | Threshold | Value | Source |
|---|---|---|---|
| 1. Heart-rate coverage gate (sleeping RHR) | `minimumCoverage`: below it, or with no heart rate in one half of the main sleep, the night feeds no sleeping RHR | 50% | Research DQ-1: "at least 50% of the main sleep covered, with buckets in both halves" |
| | `fullCoverage`: below it the RHR's observation variance is raised | 80% | Research DQ-1: "doubles the noise between 50% and 80%" |
| | `partialCoverageVarianceMultiplier` | ×2 | Research DQ-1 ("doubles the noise"). Reading "noise" as the observation **variance**, the convention of the engine's other noise multipliers, is a design choice |
| 2. SDNN sample count (ln SDNN, the slope of an SDNN-only Watch) | `minimumSDNNSamples`: below it the night feeds no SDNN (production's floor is 1) | 2 | Research DQ-1: "requires at least two SDNN samples per night" |
| | The variance of the others scales as V·(1 + c/n); `sampleCountVarianceConstant` is c | c = 1 | **Design choice.** The research leaves c to a replay ("c fixed by replay"). With c = 1 a one-sample night counts half as much as a well-sampled one |
| 3. RMSSD over asleep stages (ln RMSSD) | The night's RMSSD is the median of the samples whose midpoints lie in an asleep stage; with none, no RMSSD | — | Research DQ-1: "the median of samples whose midpoints fall inside asleep stages" |
| | `wellSampledNight`: below it a night is weighted like an SDNN night, V·(1 + c/n) | 12 | Research DQ-1: "weights nights with fewer than 12 samples like SDNN nights". Ending rule 2's weighting at the same 12 is a **design choice** (one rule for both channels; from 12 samples the multiplier would be at most 1 + c/12 anyway) |

Rule 1 gates the sleeping RHR only: the night stays scored and keeps its HRV, unlike production, where a night without a
sleeping RHR is unscorable. For rule 2 the research offers the gate and the weighting as alternatives, and the shadow records
both. The sample count only weights a value and never becomes a signal itself, so switching AFib History on or off causes no step.
Every threshold is a judgment to preregister. None comes from a measured Longroad distribution, which is what the device check
(field validation item 79) and the replay are for.

A rule judges a night only when production feeds its channel and the night carries the rule's inputs. Rule 1 reads HK-4's
heart-rate coverage, stored from 1 November 2026. Rule 3 reads the asleep-stage RMSSD, stored from 2 November 2026. Rule 2 reads
the SDNN sample count, which every night has. A night stored before its rule's input keeps production's value and is counted as
not judged.

## What is stored

Rules 1 and 2 need nothing new: the coverage (HK-4) and the SDNN sample count are already in the stored night. Rule 3 needs the
times of the RMSSD samples and the asleep stages, which only the read has. So the read now records one more optional value in the
night's quality record: `AppleNightQuality.asleepRMSSD` (`AsleepRMSSD`: median and sample count). It is computed in
`HealthKitSource.appleNight` from the same RMSSD query, which now also returns the samples' end dates
(`HealthQuerying.rmssdSampleIntervals`; `rmssdSamples` is derived from it, so there is still one query). `hrvRMSSD` and
`rmssdSampleCount` stay the whole main sleep's.

- Additive: a new optional key inside the `appleNight` payload's `quality` object. nil is not encoded, so a night without it
  keeps HK-4's bytes, and older payloads decode with nil. No SwiftData change (schema 5.0.0) and no new observation kind.
- Not a new version of the night: `quality` is outside `hasSameMeasurements`, so a re-read that adds it is written in place
  without a new stamp (HK-4's path in `VitalsStore.ingest(appleNight:fetchedAt:)`). Nothing settles again, nothing replays.
- Nights older than the 72-hour re-read get it when a backfill reads them again.

The shadow's verdicts are not stored. They are a pure function of the stored night and the rule constants, so lr-inspect
evaluates them when it runs. A stored verdict would freeze one point of the grid a preregistration will want to vary (the
thresholds, c), and it would go stale with every change of the constants.

## What is reported

lr-inspect section 14, "Apple night quality in shadow (DQ-1)", over all stored Apple nights (as section 13):

- per rule: nights with a production value, nights judged, dropped, replaced (rule 3), variance raised, changed in any way;
- by how much, in feature units: the dropped nights' value minus the median of the nights the rule keeps (bpm, or ln ms), the
  replaced nights' shadow minus production (ln ms), and the variance multipliers (median and range each);
- the nights not judged, because they were stored before the rule's input;
- **the counterfactual tier**: the sustained tier (`StatusItem.tier(output:isScored:)`, what the settlement writes) of section 3's
  full replay against a second full replay of the same rows with the shadow's values, for each rule alone and for all three. It
  counts the rows changed, the days whose tier differs, and each (production → shadow) pair. Section 3's profile, seed and
  calibration budget are reused, so this is deterministic, and it is cheap: the
  [two-year performance note](../research/2026-10-31-two-year-performance.md) timed a cold two-year replay at about 1.4 s and a
  warm one at about 0.15 s (Linux, release build), and the replays share section 3's calibration memo, which changes no result
  but skips every calibration whose φ is unchanged. A rule set that changes no row is not replayed; at most four replays run.

The counterfactual replays only the **value** changes, the dropped and replaced values. The variance multipliers are reported
but not replayed: `FeatureRow` has no per-night noise input, and the slope that reads ln SDNN (the SWC band's 7-night mean) has no
per-night variance at all. Replaying them would need an engine change, which is part of DQ-2: an optional per-row
observation-variance input in ModelEngine, and for the slope a weight 1/(1 + c/n) in the 7-night mean. Like section 13, the
section prints no physiological value, only counts, differences and multipliers.

## Production is unchanged

- `AppleNightAssembler`, `FeatureRowBuilder`, ModelEngine, AgeEngine, SceneEngine and ActionEngine are untouched, and no version
  moves. The only production change is the read recording `asleepRMSSD` from the query it already ran.
- Tests: `AppleNightQualityShadowTests.productionUnchanged` (nights carrying every shadow input assemble, build rows and replay the
  engine bit for bit as without them), `AppleNightReadTests.recordsAsleepRMSSD` (the read's measurements equal those of a read
  without end dates; one RMSSD query), and the additive encoding tests in `AppleNightQualityTests`.

## Open

- **Device check, field validation item 79**: the RMSSD samples' duration and how many fall in awake stages, the coverage of
  ordinary worn nights against the 50% and 80% lines, the SDNN count per night with AFib History off and on, and section 14's
  numbers after a week.
- **Replay lab**: its synthetic Apple reading model has no heart-rate coverage and no stage-level RMSSD, so DQ-1 cannot be replayed
  on the synthetic population yet. That model has to come first, then the preregistration (grid: the two coverage lines, ×2, the
  SDNN gate against the weighting, c, the 12).
- **DQ-2** (Roger's decision): promote what the device check and the replay support, together with the 1–3 h short nights, the
  watchOS 26 staging epoch and the z-based REM rule.
