# Validation Targets: the Slope Tier's RD-1 Probabilities (E3)

Date: 2 November 2026. Base: `claude/sleepy-meitner-fcf9up` after `a0aadf8d` (ModelEngine 2.19.0, AgeEngine 3.7.0, Insights 1.3.0,
forecast-scoring 1.1.0, `rd1-band-uncertainty 1.0.0`).
Status: **Approved by Roger on 2 November 2026** (see Approval). No record of the evaluation period had been read when it was approved.

A partial copy of the [validation targets template](templates/validation-targets.md): it declares the target, the references and
the minimums for endpoint E3 only, because those are the choices `lr-inspect` section 12 already applies to RD-1's tier
probabilities (`ForecastScoring.IssuedTierEvaluation`, settings `slopeTier`). Endpoints E1, E2 and E4, the success margins and the
participants are not declared here; a full copy of the template declares them before the evaluation. Source: RD-1, EV-3 and EV-4 in
the [backend and prediction research](../research/2026-11-01-backend-and-prediction-research.md).

## 1. Signal and record

- Signal: the slope tier on Home (Recover, Care, Steady, Go).
- Record scored: the `issuedReadiness` event (EV-1, `Insights.IssuedReadiness`, record version 1), one per cycle, the earliest per
  cycle after a merged backup. Cycles without a record are counted, not rebuilt.
- Form: ☑ a probability vector (RD-1, `IssuedReadiness.tierProbabilities`; shadow only, never shown). The vector is P(tier = k)
  for the tier shown that day; the band position's uncertainty comes from the engine run that decided the tier
  (`ModelEngine.SWCBandUncertainty`), and the acute and display rules are applied as the report applied them.
- Records under another engine or Insights version than the base: ☑ scored in their own stratum (lr-inspect reports the method
  version; strata are a full copy's task).

## 2. Declared target

- ☑ **T1, tomorrow's tier:** the issued record of the next local day (`IssuedReadiness.day` + 1), issued after the forecast.
  Primary for this draft. T2 (the same-morning energy answer) is not used here.

## 3. Endpoint E3: skill for T1 against simple forecasts

- Forecast scored: the day's RD-1 vector, read as a forecast of the next day's issued tier. It is a probability for today's tier,
  so this tests how far today's uncertainty already anticipates tomorrow's tier.
- Metric: the mean ranked probability score over the four tiers (`RankedProbability`), and CORP reliability for each cumulative
  event "tier ≤ k" with its miscalibration, discrimination and uncertainty (`RankedProbability.cumulativeReliability`).
- References, each reading only what was issued strictly before the forecast:
  - persistence, "same as yesterday": the forecast day's own issued tier as a point forecast (a one-member ensemble);
  - personal climatology: the frequencies of the tiers issued on the 28 local days before the forecast day, at least 14 of them
    (28 = the band's baseline length, 14 = its minimum nights). A case with fewer is counted and not scored.
- Skill: the classical RPSS of the vector against each reference (`SkillScore.classical`; an analytic distribution needs no ensemble
  correction).
- Small samples: ☑ no correction for the climatology estimated from at most 28 days, reported as optimistic. ☑ Weigel, Liniger and
  Appenzeller (2007) for the one-member reference: persistence's RPSS_D against the climatology, with D of each case's own
  climatology averaged over the cases (`RankedProbability.intrinsicUnreliability(…, members: 1)`), so a "same as yesterday" with no
  skill expects 0.
- Expected: no published value for a consumer tier. Consecutive 7-night means share six nights, so persistence is a strong
  reference; skill near zero against it is likely and is no failure by itself.
- Minimum: 28 scored cases before any score is reported; below that lr-inspect says "not enough data yet". Success margin: not
  declared in this draft.

## 4. Leakage

- The vector is computed by the engine run behind the record's engine facts (the same `recordedAt`), before the tier is drawn.
  Nothing that draws or tells the person anything reads it (`IssuedReadinessGuardTests`), so it cannot influence tomorrow's tier
  through the person.
- The climatology and persistence read only records issued before the forecast (day and issue time).

## 5. Code

`ForecastScoring.IssuedTierEvaluation` (forecast-scoring 1.1.0), called by `lr-inspect` section 12 (`IssuedTierScoreLines`). The
vector: `ModelEngine.SWCBandUncertainty` (`rd1-band-uncertainty 1.0.0`) and `Insights.TierProbabilities`.

## Approval

Approval: **Roger, 2 November 2026** ("按你的思路走可以"). E3 as declared above is the preregistered scoring of RD-1's tier
probabilities; lr-inspect section 12 is from now on a declared evaluation, not only an operations view. Endpoints E1, E2 and E4 still
need a full copy of the template before any of them is evaluated.