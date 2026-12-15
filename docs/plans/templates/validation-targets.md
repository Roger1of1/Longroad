# Template: Validation Targets for a Readiness Signal

*Template, 1 November 2026. Source: EV-4 in the [backend and prediction research](../../research/2026-11-01-backend-and-prediction-research.md)
(section "Readiness keeps the trial convention but lacks a scoreable record").*

**How to use it.** Copy this file to `docs/plans/<date>-<signal>-validation-targets.md`, fill in every blank, and commit it
before any record of the evaluation period is read. That is the preregistration rule (CLAUDE.md; CONTRIBUTING.md, "Rulings and preregistration").
After that commit the targets, endpoints, margins and minimums are not edited. A change is a new dated amendment, and it applies
only to data collected after it. Delete the hints in italics once the blanks are filled in.

Two documents are the models. [LP3](../2026-10-22-lp3-issued-forecast-evaluation.md) has an issued record, a declared outcome, a
deterministic matching rule, baselines that read only earlier data, and pilot choices named as pilot choices.
[LP6](../2026-10-22-lp6-calibration-trial-protocol.md) keeps development and final data apart, fixes a practical margin and a
resampling seed, gives a power note, and fixes the decision rule in advance.

A validation reads records only and changes no engine output. If its result suggests a change, that change is a lane (c) item with
its own preregistration ([replay preregistration template](replay-preregistration.md)).

---

*In the copy, replace the title with `# Validation Targets (Draft): <the signal, for example the slope tier>`, delete everything
above the rule, and keep these two lines under the title:*

Date: ____. Base: <branch> at <commit> (ModelEngine ____, AgeEngine ____, Insights ____, forecast-scoring ____).
Status: **DRAFT** until the Approval line is filled in. No record of the evaluation period has been read.

## 1. Signal and record

- Signal: ____ *(for example the slope tier on Home: Go, Steady, Care, Recover)*.
- Record scored: the tier as issued, never reconstructed from data that arrived later. For the slope tier this is the
  `issuedReadiness` event (EV-1, `Insights.IssuedReadiness`, record version ____): one per cycle, the earliest per cycle after a
  merged backup. Cycles without a record (before EV-1, or refused) are counted, not rebuilt.
- Form: □ a category only (a point forecast; its ranked probability score is the absolute ordinal error)　□ a probability vector
  (RD-1; shadow only until a preregistration covers display).
- Records under another engine or Insights version than the base: □ scored in their own stratum　□ excluded and counted.

## 2. Declared target (one primary, chosen now)

"Today's tier" is a nowcast of a latent state, so it has no observed outcome of its own. Choose one primary target; any other is
secondary. E1 scores T2 and E3 scores T1, so the primary target also names the primary endpoint.

- □ **T1, tomorrow's tier:** the next cycle's issued record.
- □ **T2, the same-morning energy answer:** the explicit `energy` answer (1–5) of a check-in, typed by LP2. Feeling answers and
  session ratings are not outcomes (LP3 section 3). Pairing rule: ____ *(for example the first energy answer of the local day after
  the record's issue time and before 12:00 local; later answers that day are ignored)*.

Primary: ____. Secondary: ____.

## 3. The four endpoints

Expect modest results, spread over several endpoints. Across 56 studies, subjective measures tracked training load more sensitively
than objective markers and often did not correlate with them ([Saw et al. 2016](https://bjsm.bmj.com/content/50/5/281)). Next-day
rMSSD was hard to forecast from training load even within one athlete
([7 cyclists, 16 weeks](https://pmc.ncbi.nlm.nih.gov/articles/PMC13418909/)). The effect sizes quoted below come from abstracts or
search summaries; the report's "Figures to verify" table lists them, and they are checked against the full texts before a copy
uses them as margins.

**E1. Concordance with the morning energy answer.**
- Statistic: within-person Kendall τ_b between the tier's order and the energy answer, averaged over participants with equal
  weight. Uncertainty: a participant bootstrap, 10,000 resamples, seed ____ (LP6 section 7 fixes its seed the same way).
- Expected: a weak to moderate association within a person. A large one triggers the leakage check in section 5.
- Success margin: ____ *(for example a mean τ_b above 0 with the 95 % CI lower bound above 0)*.
- Minimum per participant: ____ pairs *(Insights' `SpiritShadowEvaluation` reads a group from 20 pairs: a precedent, not a power
  calculation)*.

**E2. Response to tagged stressors (an event study).**
- Stressor sources must not come from the signal itself. Allowed: the user's "feeling unwell" tags (`UserStateTag`); TRAVEL (a
  time-zone change of at least 2 hours); TRAINING (load at or above the personal 90th percentile on one of the two days before);
  WHOOP Journal answers imported from an export (alcohol, travel, sick, vaccine; `JournalQuestion`). HealthKit alcohol entries
  could serve only as validation labels, and Longroad does not read them today. Not allowed: EXOGENOUS and TRANSIENT_IMMUNE, which
  the acute rules R1 and R3 derive from the same physiology, so they are circular.
- The engine treats some tagged nights differently: FEELING_UNWELL and TRAVEL nights leave the SWC band, and FEELING_UNWELL counts
  the night's HRV and RHR as missing. Declare the window: ____ *(for example the 3 nights from a tag's first day, scored as issued,
  under Insights 1.3.0's band-unavailable rule; or the 3 nights before a tag, since tags often follow symptoms)*.
- Control nights: ____ *(for example the same person's untagged nights 14–28 days earlier, with the same weekday mix)*.
- Statistic: the standardized difference d (within-person SD) of the 7-night ln HRV mean behind the tier, and the share of event
  windows in Care or Recover against the control share; participant bootstrap.
- Expected: in free-living data from 28,175 people, sickness moved heart rate by +6 % (d = 0.97) and HRV by −10 % (d = 0.47), and
  heavy alcohol moved HRV by −12 % (d = 0.55) ([Altini & Plews 2021](https://www.mdpi.com/1424-8220/21/23/7932)). Those are nightly
  effects. A 7-night mean and four tiers dilute them, so the tier's effect will be smaller.
- Success margin, per stressor type: ____. Minimum: ____ events per stressor type per participant, or ____ pooled.

**E3. Skill for T1 against simple forecasts (`Sources/ForecastScoring`).**
- Forecast scored: ____ *(a forecast of tomorrow's tier, recorded at today's issue: for example RD-1's probability vector, or a
  projection with the DLM's trend. Today's issued tier is itself the persistence forecast, so against persistence it has zero skill
  by construction; it can still be scored against climatology.)*
- Metric: the mean ranked probability score over the four tiers (`RankedProbability.meanScore`). With a probability vector, also
  CORP reliability for each cumulative event (`RankedProbability.cumulativeReliability`) and its split into miscalibration,
  discrimination and uncertainty.
- References: persistence ("same as yesterday", a one-member forecast) and personal climatology (the person's tier frequencies over
  the ____ days strictly before issue, `OrdinalForecast.frequencies`). Skill: `SkillScore.classical` against each. Against one
  fixed climatology instead, the tier as a point forecast takes `SkillScore.debiased(…, members: 1)`.
- Small samples: ForecastScoring does not correct a climatology that is itself estimated from a few days, so a classical skill score
  against it is optimistic (the `SkillScore.debiased` documentation). Declare: □ no correction, reported as optimistic　□ correction
  ____.
- Expected: no published value for a consumer tier. Persistence is a strong reference, because consecutive 7-night means share six
  nights; skill near zero against it is likely and is no failure by itself.
- Success margin: ____ *(for example RPSS above 0 against both references, CI lower bound above 0)*. Minimum: ____ scored days after
  the climatology window.

**E4. Stability.**
- Statistic: transitions per 30 tiered days, counted as `AgeEngine.StatusTierStability` counts flips (untiered days skipped,
  R-P7-H3), and reversals within 3 days: a flip followed, within 3 tiered days, by a flip back to the earlier tier.
  `StatusTierStability` does not count reversals yet; name the code that will.
- Comparator: production's rate over the same days and people. The replay lab's section 37 values describe the synthetic
  population only.
- Success margin: ____ *(for example no more transitions than production)*. Minimum: ____ tiered days.

## 4. Success margins, combined

- The result is a profile. Each endpoint is reported against its own margin, with its CI; no single endpoint decides.
- A claim needs these endpoints: ____ *(for example "the slope reflects your recovery signal" needs E2 in the expected direction for
  sickness and E4 within its margin; E1 and E3 are reported)*.
- A null result at small n does not falsify the tier. It is reported as unresolved, with its CI.
- No p-values and no winner beyond these rules (LP3 section 6).
- Reference values when the target is an energy forecast rather than the tier: applied to individual ICU nurses, the
  Postnova–Robinson arousal model's mean absolute error was 1.55–1.64 KSS points, about a fifth of the scale
  ([Sleep 2021](https://academic.oup.com/sleep/article/44/11/zsab146/6295924)); person-specific EMA models reach a held-out R² of
  about 0.16–0.26 ([arXiv 2204.01689](https://arxiv.org/pdf/2204.01689)); LP6's practical margin is 0.05 bands of mean ordinal error.

## 5. Leakage and exposure

- Check-ins open from Home, where the tier is drawn, so most morning answers follow a shown tier. Split E1 by answer time against
  the record's issue time (before / after). If nearly every answer comes after, say that E1 cannot separate the tier from its
  exposure.
- Report LP2's exposure fields (the sky and spirit Home drew when the check-in opened) with E1.
- Every baseline and climatology reads only data available before the record's issue time (LP3 section 5).

## 6. Minimum data and participants

- Per participant: the band is established after 28 qualifying nights (`SWCBand`), so the evaluation starts after them. Then:
  ____ tiered days, ____ E1 pairs, ____ events per stressor type, a ____-day climatology window.
- Participants: ____. Longroad collects no data, so cross-person results need consented participants who share encrypted exports
  (LP6 section 12). A single-participant analysis is reported for operations only.
- Resampling: participants with equal weight; within a participant, 7-day blocks (LP6 section 7).
- Strata: night source (Apple Watch only, WHOOP), RMSSD or SDNN (an SDNN-only Watch), sex, and records issued while calibrating
  ____.

## 7. Always reported

Records issued; cycles without a record; provisional settlements; untiered days; unmatched energy answers by reason; events per
stressor type; nights per stratum; decoding failures.

## 8. Code

The analysis code and its version string, committed before any record of the evaluation period is read, and the `forecast-scoring`
version it calls: ____.

## Approval

Approval: ____________________ (Roger; date). Until this line is filled in, this document is a draft and no record is read.
