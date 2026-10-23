# LP1 Preregistration: Nap-Aware Sleep Pressure and Post-Nap Inertia

Date: 22 October 2026. Lane: LP1 of the parallel follow-up lanes (see `docs/progress.md`).
Base: Field Notebook branch head `77d408c`. Committed **before** any implementation or replay of the change below.

This document fixes the objective, constraints, model, assumptions, test scenarios, and the reading rule for a later macOS replay.
It follows CONTRIBUTING.md ("裁定与预注册") and the research handoff
[State and Energy Algorithms](2026-10-14-state-energy-research-handoff.md#lp1-complete-daytime-sleep-event-handling) (LP1 acceptance
criteria are binding). The prototype it starts from is archived in
[docs/research/experiments/2026-10-14-nap-aware-forecast/](../research/experiments/2026-10-14-nap-aware-forecast/README.md).
Nothing here is an owner ruling; the constants are declared assumptions, not calibrated values.

## 1. Objective

Make the spirit forecast (`TwoProcessModel` / `WeatherForecaster`, SceneEngine) react to a **completed daytime sleep that is known at
forecast issue time**: propagate the homeostat S through the observed sleep and add a declared post-nap inertia term. Today
`TwoProcessModel.homeostaticAtWake` clips every episode at the main wake and the post-wake trajectory ignores a nap taken the same day
(`controlled-nap-response.json`: R at 16:00 is identical with and without a 14:00–14:30 nap).

Scope: SceneEngine output (R(t), the weather timeline, and therefore the snapshot sky, the Live Activity weather, forecast labels,
the calibrator and the scorecard, which all recompute from `ForecastInputs`), plus the data path that supplies observed naps.
Out of scope: ordinal calibration (F2), sensor residuals (F3), label typing (LP2), issued-forecast persistence (LP3), scene-axis
decoupling (LP4), and any change to the main-sleep recursion, the circadian process, the exercise term, or the sleep-debt term.

## 2. Constraints

1. **No-nap path bitwise identical.** When no daytime sleep qualifies (field absent, empty, or every record excluded by the rules in
   section 3), S₀, R(t) at every instant, and the weather timeline must be bitwise identical to SceneEngine 3.6.0. Proven by
   fingerprint tests: (a) the existing recorded 3.4.0 fingerprints keep passing on macOS and gain a scenario with a non-qualifying
   observation; (b) a platform-independent parity test compares the bit patterns of the old and new paths inside one binary so it
   also holds on Linux. Also bitwise identical: every instant up to and including the start of the first qualifying daytime sleep.
2. **Issue-time availability.** Every observation carries `availableAt`; the observation set carries `issuedAt`. A record contributes
   only if `availableAt <= issuedAt` and `end <= issuedAt` (completed). A record that became available only later must not change an
   earlier issued forecast, even when recomputed with today's full data. Unknown future sleep is treated as wakefulness (prototype
   assumption).
3. **Canonicalization.** Zero-length and inverted intervals are dropped; the part before the main wake is clipped (the main-sleep
   recursion owns it); the remaining intervals are sorted by (start, end) and overlapping or touching intervals are merged. Results do
   not depend on input order or duplicates (bitwise).
4. **Additive encoding.** `ForecastInputs` is stored inside forecast-label events. The new field is optional, decodes as nil from old
   payloads, and is not encoded when nil, so old labels keep their bytes and their recomputed weather.
5. **Versioning.** SceneEngine 3.6.0 → 3.7.0 with the reason recorded in `SceneEngine.version`'s documentation and the commit.
6. No new dependencies; no notification parameter changes; no new user-facing strings.

## 3. Model (declared)

Let `t_w` be the main wake, `S₀` the unchanged `homeostaticAtWake`, and `I₁ … I_n` the canonical qualifying intervals
`[a_k, b_k]` after `t_w`, sorted. Constants are the existing 3.6.0 parameters (`ForecastParameters`): τ_r = 18.2 h, τ_d = 4.2 h,
W₀ = 0.10, τ_W = 0.5 h.

- **S, propagated:** `S(a_1) = 1 − (1 − S₀)·exp(−(a_1 − t_w)/τ_r)` (the original expression); during `I_k`:
  `S(t) = S(a_k)·exp(−(t − a_k)/τ_d)`; after `b_k` until the next interval or the target:
  `S(t) = 1 − (1 − S(b_k))·exp(−(t − b_k)/τ_r)`. Before `a_1` the original expression is evaluated unchanged.
- **W, post-nap inertia (assumption):** `W(t) = max(W_main(t), W₀·exp(−(t − b_last(t))/τ_W))`, where `W_main` is the original
  main-wake inertia and `b_last(t)` is the end of the latest interval with `b_k ≤ t`. During a nap no new inertia starts. The
  amplitude and decay **reuse the main-wake constants**, exactly as the prototype; nap duration and sleep stage do not modulate it.
  This is the research assumption that requires calibration (handoff LP1 bullet 2). A nap may therefore make the next 30–60 minutes
  heavier and only later lighter; the model does not require every nap to improve predicted energy immediately.
- **C, E, D:** unchanged (the debt term stays evaluated at the main wake; today's nap enters tomorrow's S₀ and debt through the
  existing `episodes` recursion).
- **Which records are daytime sleep (data path):** sleep records flagged `isNap` whose end is after the main wake and at or before the
  issue time. Non-nap records after the wake are excluded because a new main sleep redefines the wake through the cycle path; this
  also keeps an overlapping duplicate of the main sleep from another source from being read as a nap.
- **Availability on the live path:** a record read from the local store at refresh time `now` is known at `now`. Its `availableAt` is
  `min(now, max(end, updatedAt))`: `updatedAt` (the WHOOP revision time, or the Apple night's fetch time) is never earlier than first
  availability, so a later recomputation with an earlier `issuedAt` is conservative and can only exclude, never leak.

## 4. Test scenarios (engine tests on Linux; data-path tests where the code compiles on Linux)

Ported from the prototype's structural checks:

- P1 no-nap invariance: 6 last-night lengths × 5-minute grid over 16 h, observation absent vs. present-but-nonqualifying; bitwise.
- P2 issue-time availability: a nap available 15 minutes after it ends does not change forecasts issued before availability.
- P3 duplicates and overlap: shifted duplicate and repeated records give bitwise-identical results regardless of order.
- P4 nap structure for 15/30/60/90-minute naps at 0/5/30/90/180 minutes after waking: S stays in [0, 1]; C, E, D unchanged;
  R lower than the no-nap path from 90 minutes after the nap on.

Added for the LP1 acceptance criteria:

- Delayed import: the same nap with `availableAt` after the issue time is ignored; once available it applies.
- Out-of-order updates: a revised record (later `updatedAt`, shifted interval) plus its earlier version canonicalize by merging.
- Cross-midnight sleep: a daytime sleep that crosses local midnight (late-shift wake, evening sleep past 00:00) propagates continuously.
- Shift work: a main wake in the afternoon with an evening nap; and a non-nap record after the wake is excluded by the data path.
- Timezone change: an observation with a different record offset and a `travel` transition; S and W depend only on absolute times.
- Missing records: no nap records, a record still in progress (end after issue time), and a record before the main wake.
- Timeline: the weather timeline equals the old one up to the nap start and reacts after it; hysteresis and the clear window still use
  the same grid.

## 5. How a later macOS replay will be read

There is no forecast section in the replay lab today (`EngineReplayLab` does not run `WeatherForecaster`), so no Linux preview is
produced by this lane and no replay numbers are claimed. If a forecast replay or the LP3 issued-forecast evaluation is later run on
Roger's Mac, it will be read as follows, fixed now:

1. Primary check (structural, must hold): on days without qualifying daytime sleep, 3.7.0 and 3.6.0 produce identical timelines
   (byte-for-byte). Any difference is a defect, not a result.
2. Comparison set: only days with at least one qualifying daytime sleep known before the outcome's reference time. Outcomes are
   explicit energy responses (LP2) matched to issued forecasts (LP3) by that lane's predeclared rule; until LP2/LP3 exist, no accuracy
   claim is made.
3. Metric: ordinal error of the issued weather class against the response (sunny/cloudy/rain vs. high/middle/low energy), reported
   separately for 0–60 minutes and > 60 minutes after the nap end, against 3.6.0 recomputed on the same issue-time inputs.
4. The inertia constants are not tuned on that comparison. A change to W₀ or τ_W for naps requires a new preregistration with its own
   grid and held-out period.
5. No promotion rule is implied: 3.7.0 is a correctness fix (the established model applied to observed events); its effect size is
   reported, not used to select parameters.

## 6. Addenda after registration (23 October 2026, LP1 review)

Written after the implementation and a three-reviewer review, before any replay. Sections 1–5 above are left as registered. None of
these addenda changes the model, a constant, a candidate, or the metric; A3 records that label inputs cannot define the section 5 comparison set.

- **A1. Availability on the live path (corrects section 3).** The registered rule `availableAt = min(now, max(end, updatedAt))` rested
  on a false premise: for WHOOP records `updatedAt` is the server's `updated_at`, which can precede the app's fetch (late sync,
  backfill); the store keeps the real import time separately (`RawObservation.fetchedAt`), and `SleepRecord` does not carry it. The
  implementation uses `availableAt = issuedAt` (the store-read time), the only true upper bound on this path. Forecast output does not
  change (every episode already had `availableAt <= issuedAt`); only the stored `availableAt` values do (3.7.0 is not merged). Constraint
  2's "even when recomputed with today's full data" therefore holds through issue-time snapshots of `ForecastInputs` (forecast labels
  freeze their inputs; LP3 will persist issued forecasts), not by re-running `ObservedDaytimeSleep.observed` with an earlier issue time
  on a later store, which cannot exclude a later import until the ingest time is exposed on the read path.
- **A2. Timeline identity before the nap (corrects section 4, "Timeline").** "The weather timeline equals the old one up to the nap
  start" does not hold as worded. The clear rule reads R over [t, t + 90 min] (`sunnyMinimumWindow`), so timeline points less than
  90 minutes before a known nap can change class while R itself is still bitwise identical (review probe: last night 5 h, wake 07:00,
  nap 08:30–10:00 adds a clear entry at 08:15). Constraint 1 holds for S, W and R up to and including the nap start; the timeline is
  identical for points at or before nap start − `sunnyMinimumWindow`. `DaytimeSleepTests.timelineReactsAfterNapOnly` checks that bound.
- **A3. Forecast labels (clarifies section 5 item 2).** A label is recorded at the rating time but describes the weather at its
  reference time (a session's end, a reading segment's end). Its daytime sleep is cut at the reference time by end
  (`ForecastInputs.daytimeSleepEnded(by:)`): a nap that ended after the reference time would otherwise reach the class there through
  the clear window. `issuedAt` and `availableAt` keep the store-read time: `SceneService.currentForecastInputs()` reads the clock
  afresh after the rating's own time was taken (for a check-in also after two store round trips), so `availableAt == issuedAt >
  referenceTime` for every label, check-ins included. Under the rule "known before the outcome's reference time ⇔ `availableAt <=
  referenceTime`" no label qualifies, so label inputs cannot define the section 5 item 2 comparison set. That set comes from LP3's
  persisted issued forecasts (a forecast issued at or before the outcome's reference time, whose naps have `availableAt <= issuedAt`),
  or from a stored ingest time (`RawObservation.fetchedAt`) once the read path exposes it. Label rows still carry the reference-time
  cut: their naps are known by the rating read, not provably by the reference time. Stamping the rating time as `issuedAt` instead
  was rejected: it would date availability before the actual store read, breaking A1's true-upper-bound premise.
- **A4. Data-path limits found in the code (section 3, "Which records are daytime sleep"; not yet field-checked).**
  - Apple Watch: a nap record exists only for a sleep block with at least 1 h asleep (`SleepSessionBuilder.minimumNap`), and sleep
    within 90 minutes of the main sleep merges into it (`maximumGap`), extending the main sleep and moving the wake. So 15–30-minute
    naps, and naps starting within 90 minutes of waking, never reach the forecast as daytime sleep on Apple data; P4's short naps are
    engine-only cases there.
  - WHOOP: once the day is settled, daytime polls need 4 h spacing and at least 8 of the 12 daily requests left
    (`WhoopPollPolicy.correctionSpacing` / `correctionReserve`). A nap arrives the same day through the HealthKit sleep observer (if
    WHOOP writes it to HealthKit; full pull, 5-minute spacing) or a correction poll, otherwise with the next morning's cycle.
  - The sleep-observer path refreshes the scene only when the settlement result changes (`TriggerHub.takeNewSettlement`); otherwise a
    newly stored nap enters the forecast at the next foreground, unlock or background refresh.
  - Consequence for section 5: the comparison set will contain few Apple days with qualifying naps. Open owner question: should a
    sleep-observer delivery on a settled day also refresh the scene, or spend one WHOOP sleep request? Field check:
    `docs/field-validation.md` section 56.

## 7. Integration addendum (23 October 2026, `claude/lanes-integration`)

Written when the LP1 lane was merged together with LP2, LP3 and LP5, before any replay. Sections 1–6 are left as written. Nothing
here changes the model, a constant, a candidate, or the metric.

- **A5. Version number.** LP2 (typed forecast labels) was integrated first and took SceneEngine 3.7.0, so LP1 ships as **3.8.0**.
  Every "3.7.0" in sections 1–6 names the LP1 change, now 3.8.0. LP2 changed which labels calibrate and score the forecast, not R or
  the weather timeline, so the no-nap baseline that sections 2 and 5 call "3.6.0" is the same forecast as 3.7.0: constraint 1 and
  section 5 item 1 hold against 3.7.0 unchanged.
- **A6. Labels after LP2.** Labels now declare an outcome, and only check-in `energy` labels calibrate and score the forecast. A
  check-in's reference time is its rating time, so the reference-time cut of A3 removes at most a nap that ended between the check-in
  and the store read; the cut matters mainly for session and reading-stretch ratings (`sessionRating`), which no longer train the
  energy forecast but keep honest inputs.
- **A7. Comparison set (section 5 item 2, with A3).** LP3's persisted issued forecasts are integrated on the same branch. Each
  `issuedForecast` record is issued from the scene snapshot's own forecast inputs, so its prediction already uses the daytime sleep
  known at its issue time under this document's rule, and its compact inputs now summarise exactly that daytime sleep
  (`IssuedForecast.Inputs.sleepEpisodesAfterWake`, the count of `DaytimeSleep.knownIntervals`, and `latestDaytimeSleepEnd`). The
  section 5 comparison set can therefore be taken from issued records with a non-zero count, and item 3's split by time since the
  nap end from `latestDaytimeSleepEnd`. The record does not hold the no-nap reference for the same issue (it stores the issued 3.8.0
  prediction and compact inputs, not the full `ForecastInputs`), so item 3's comparison needs a reference issued alongside it, as
  LP3's plan requires for shadow candidates, or a recomputation from stored data, which A1 limits.
- **A8. Methods copy (deviation from constraint 6; integration review, 23 October 2026).** The Methods page's forecast section said
  "Your personal inputs are only last night's sleep and your exercise times" / 「你个人的输入只有昨夜的睡眠与运动时段」, which is
  false under 3.8.0: `SceneService` issues the forecast with `issuedAt: now`, and nap records stored by then reach `TwoProcessModel`
  through `ObservedDaytimeSleep.observed`. Constraint 6 ("no new user-facing strings") kept the lane from touching it. To keep the copy
  true, the integration branch changes that one sentence (`Sources/AppCore/Settings/MethodsContent.swift`, both languages) to
  "Your personal inputs are last night's sleep, any nap the app has recorded since you woke, and your exercise times, …" /
  「你个人的输入是昨夜的睡眠、起床后 app 已记下的小睡与运动时段，……」, pinned in `MethodsContentTests.keyFacts` (Mac), and marks spec
  §16 item 19 (the honesty note behind that sentence) as proposed with the 10.3 note. This is a deviation for Roger's copy
  sign-off, together with the spec 10.3 adoption question; if he rejects LP1 or the wording, the sentence goes back or is reworded.
  No model, constant, candidate or metric changes.
