# LP3: Issued-Forecast Recording and Evaluation (Pilot Preregistration)

Date: 22 October 2026
Lane: LP3 of the 22 October parallel follow-up lanes ([research handoff, LP3](2026-10-14-state-energy-research-handoff.md#lp3-save-an-actual-prediction-of-a-future-outcome))
Status: **locked before any comparison has been run**; the matching wording was amended on 22 October 2026 and clarified on 23 October 2026, and the recorded nap summary was aligned with LP1 at integration on 23 October 2026, all before any issued-forecast data existed (see [Amendments](#amendments)). No issued-forecast data exists yet; nothing in this document was chosen after looking at outcomes.

The horizon, response window, issue cadence, matching rule, response cleaning, baselines, and metrics below are **pilot choices**, not validated defaults. They were taken from the research protocol ([algorithm combinations § 8](../research/2026-10-14-state-energy-algorithm-combinations.md#8-a-concrete-comparison-protocol)) or chosen here for simplicity and determinism. Changing any of them requires a new dated preregistration committed before the changed comparison is run; results already computed under this version remain reported under this version.

## 1. What is being forecast today

The production "energy forecast" is the sky (weather) of the Home picture and widget: SceneEngine's two-process model (`TwoProcessModel`, SceneEngine 3.6.0 when this was written; 3.8.0 after integration, which adds the daytime sleep known at issue time, LP1; R-P7-F1…F6) computes resistance R(t) from sleep, circadian phase, sleep inertia, exercise, and sleep debt; `WeatherForecaster.timeline` turns it into a day of `clear` / `cloudy` / `rain` transitions using the personal parameters from the 4-weekly calibration (`ForecastCalibrationJob`). `SceneService.writeSnapshot` (AppCore) stores that timeline in every scene snapshot; the app, the widget, and the Live Activity show the category in effect at each moment. Notifications do not use the weather.

The existing scorecard (`ForecastScorecard`, Methods "How your forecast has done") reconstructs the weather at each rating's reference time from inputs recorded with the rating. It is a useful historical check, but the inputs are recorded at the reference time, so it does not prove that a prediction existed before its outcome. Scene snapshots are trimmed (`trimSceneSnapshots`), so issued timelines were not kept. LP3 adds that record without changing what users see.

## 2. The issued-forecast record (`issuedForecast` event)

- **Prediction:** the weather category the just-written scene snapshot shows at the target time (`SceneTimelineBuilder` semantics), mapped to a three-level band by the existing rule R-P7-32: rain = low, cloudy = mid, clear = high. The model produces no probabilities; none are fabricated. The underlying resistance values at issue and at target are stored as model diagnostics only; they are not scored in this pilot.
- **Horizon:** target time = issue time + 60 minutes.
- **Declared outcome:** the next explicit energy response (section 3) near the target time.
- **Issue cadence:** at most one stored record per 30-minute issue slot and settlement cycle (slot = floor(Unix seconds of issue time / 1,800)). The first successful snapshot write in a slot issues that cycle's record; later snapshot writes in the same slot and cycle (after imports, recalibration, or anything else) never add, replace, or edit it. If the latest settlement's cycle changes inside a slot (for example, the refresh after the morning settlement follows an earlier refresh in the same slot), the first write under the new cycle stores a second record. Evaluation keeps only the earliest record per slot and reports the others as duplicate slots.
- **Not issued when:** forecast inputs are missing; the sky is blank (`emptySky` or no weather); the issue time is before the forecast wake time; or the target is after the end of the issued timeline (habitual bedtime, else wake + 16 h).
- **Recorded with it:** issue time, slot, target time, horizon and window in seconds, outcome identifier, predicted weather and band, the weather shown at issue time (exposure context), SceneEngine version, the full forecast parameter set in use, and a compact input description: wake time and its source (main sleep, first heart-rate sample, or the 06:00 clock fallback), steady-state flag, habitual wake clock, time-zone offset, last workout end and class, travel transition, homeostatic value at wake, number of sleep episodes, latest sleep end known at issue, and the daytime sleep the forecast used under LP1's issue-time rule (the number of canonical daytime-sleep intervals and the end of the latest one; see the integration amendment). Every input was available at issue time because it was read during the refresh that wrote the snapshot: from the store (sleep episodes, settlement, WHOOP workouts), from live HealthKit queries (intraday heart-rate buckets, which give the first-heart-rate wake, and Apple workouts), or from the app's saved activity-recognition and calibration state.
- **Storage:** an append-only event (`EventLogEntry`, kind `issuedForecast`, detail = `CanonicalJSON` of `IssuedForecast`). No schema change; old payloads are untouched; new optional fields may be added later and must decode as absent from old records. The record is never rewritten. Like forecast labels, it is removed by "delete WHOOP data" and "delete all data", and travels with the encrypted backup's event table.

## 3. Outcome responses

- **Response:** a stored `feelCheckIn` event whose explicit `energy` field is 1–5. Its time is the check-in's `recordedAt`. Feeling-only check-ins, the `energy ?? feel` forecast-label fallback, session ratings, and forecast-label events are **not** outcomes. This lane reads only the explicit energy field; label typing is LP2's work.
- **Band:** energy 1–2 = low, 3 = mid, 4–5 = high (the same bands as the scorecard, R-P7-32).
- **Cleaning:** duplicates of the same check-in id keep one copy (latest `recordedAt`, then higher energy). If another energy response follows within less than 15 minutes, the earlier one is treated as corrected and dropped (applied pairwise in time order, so a chain keeps only its last response).

## 4. Matching rule

1. A forecast and a response are eligible for each other when the response time is within ±15 minutes (inclusive) of the forecast's target time **and** strictly after its issue time. The window used is the one stored in the record (900 seconds for this version).
2. All eligible pairs are sorted by (absolute distance to target, forecast issue time, response time, response id), and accepted greedily when neither side is already matched. Each forecast gets at most one response; each response counts at most once.
3. At evaluation time E, only forecasts issued before E and responses recorded before E are considered. Only forecasts whose window has closed (target + window < E) take part in the matching of step 2. A closed forecast is **matched** or **missing** (no accepted response); a forecast whose window is still open is **pending**: it is counted in issued and pending (so matched + missing + pending = issued), and its window is used only to classify unmatched responses as awaiting (step 4); it takes no part in matching, the missing count, scores, or baselines.
4. A response is **matched** or **unmatched**. Unmatched responses are reported in three groups: **displaced** (a closed forecast's window covered it, but every such forecast took a closer response), **awaiting** (covered only by pending windows), or **uncovered** (no window covered it).

## 5. Baselines

Each baseline predicts a band for each matched forecast using only cleaned responses recorded **strictly before the forecast's issue time** (never the matched response, never later data):

- **Persistence:** the band of the most recent such response. None yet → mid.
- **Personal frequency:** the most frequent band among all such responses. None yet → mid.
- **Clock time:** the most frequent band among such responses whose local clock time (each response in its own time zone) falls in the same 3-hour bin of the day ([00, 03), [03, 06), … [21, 24)) as the target time (in the issue-time zone recorded with the forecast). None in that bin → mid.
- **Always mid:** a decision baseline equivalent to the scorecard's "always cloudy".

Frequency ties are broken in the order mid, low, high. Every fallback to mid is counted and reported per baseline.

## 6. Metrics and reporting

On the set of matched forecasts (every method scored on exactly the same set):

- **Primary:** mean absolute ordinal error over the three bands (|predicted − observed| in {0, 1, 2}).
- **Secondary:** exact-agreement rate; for each baseline, the paired counts of forecast better / worse / tied (by absolute error) and the mean paired error difference (forecast − baseline).
- **Always reported:** issued (after per-slot dedup) and the number of duplicate slots dropped, matched, missing, pending, total cleaned responses, responses dropped as corrections, unmatched responses by reason, fallback counts per baseline, and the number of distinct local days with a matched outcome.

Matched forecasts on the same day are not independent; the day count is reported so they are not read as independent events. This pilot computes **no p-values and selects no winner**. A confirmatory test (for example day-block resampling of the paired differences), its minimum sample, and any decision rule must be preregistered in a later dated document before such a comparison is run, together with any probabilistic metric (RPS, log loss, calibration) for a model that actually produces distributions.

## 7. Known limitations

- **Exposure:** check-ins are usually entered while the sky is visible. The weather shown at issue time is stored, but this pilot does not separate any effect of exposure on ratings.
- **Response-driven sampling:** outcomes exist only where people chose to check in, and the cadence of snapshot writes (app opens, background deliveries) decides which slots issue a record. Missing-outcome and pending counts are reported so this is visible.
- **Three bands vs. five points:** the forecast has three categories, so scoring uses the three bands; the raw 1–5 energy is kept in the response data for later candidates.
- **No shadow candidates yet:** F1–F3 (research handoff) are not implemented. When they are, their issued predictions need their own records with the same timing rules; they must not be reconstructed afterwards.

## 8. Implementation map (this branch)

- `Sources/SceneEngine/IssuedForecast*.swift`: the record, its compact inputs, and the pure issue function (`IssuedForecast.issue`), plus constants in `SceneConstants.Forecast.Issued`. LP3 changes no existing engine output and bumps no version; each record stores the `SceneEngine.version` in use (3.8.0 once LP2 and LP1 are integrated).
- `Sources/Insights/IssuedForecast/`: neutral input types, response cleaning, the matching rule, the baselines, and the report (`IssuedForecastEvaluator.evaluate`), plus the pilot constants in `InsightsConstants.ForecastEvaluation` (`Sources/Insights/Constants/InsightsConstants+ForecastEvaluation.swift`). Pure and deterministic, Linux-compiled and tested.
- `Sources/AppCore/Scene/IssuedForecastRecorder.swift` and the `SceneService.writeSnapshot` hook (macOS only): one atomic check-and-append per snapshot write behind the data-erasure write fence; failures are logged and never block the snapshot.
- `lr-inspect` section 6d (`Sources/InspectCore/IssuedForecastLines.swift`, macOS only): loads `issuedForecast` events and the explicit energy answers of `feelCheckIn` events, maps each record's saved band to the evaluator's input, and prints the counts and scores above at a cutoff one second after the latest stored record or response. Nothing user-facing changes; the Methods scorecard text stays true (it describes the separate historical scorecard).

## Amendments

- **22 October 2026, commit 807109d** (same day, made while writing the evaluator; before any issued-forecast record, response matching, or comparison existed). The originally locked wording is in commit b9996d9.
  - Section 4 step 3: only forecasts whose window has closed (target + window < E) take part in step 2's matching. Before, every forecast issued before E took part, so a still-open forecast could take a response.
  - Section 4 step 4: unmatched responses are reported in three groups (displaced / awaiting / uncovered) instead of two.
  - Section 8 (implementation map, not a pilot choice): lr-inspect section 6d (`Sources/InspectCore/IssuedForecastLines.swift`) replaces the planned `IssuedForecastLog` (AppCore).
  - Once every window has closed, matched, missing, and unmatched results are the same under both wordings; only interim counts at an E with open windows differ. No results exist under the first version.
- **23 October 2026, review follow-up** (wording only, no rule changes; still before any issued-forecast data existed): section 2 now names where the recorded inputs are read from (store, HealthKit, saved app state); section 4 step 3 states that pending forecasts count in issued and pending and classify awaiting responses; section 8 gives the evaluator's actual directory and constants file.
- **23 October 2026, issue-cadence wording** (wording only, no rule changes; before any issued-forecast data existed): section 2 now states that the recorder stores at most one record per slot *per settlement cycle*, because its duplicate check reads only the current cycle's events. A settlement that changes the cycle inside a slot can store a second record without any race. The locked evaluation rule (keep the earliest record per slot) already removes it, so no counts or scores change; section 6 names the duplicate-slot count that lr-inspect already prints.
- **23 October 2026, integration with LP2 and LP1** (`claude/lanes-integration`; before any issued-forecast data existed; no pilot choice in sections 3–6 changes):
  - Section 2, recorded inputs: with LP1 the forecast propagates sleep pressure through completed daytime sleep that was available at the issue time (`ForecastInputs.daytimeSleep`). The compact inputs' nap summary (`sleepEpisodesAfterWake`) now counts exactly the daytime sleep the issued prediction used (`DaytimeSleep.knownIntervals`: nap records that ended after the wake and by the issue time, available by then, clipped at the wake and merged), instead of every episode that started after the wake, and the record adds the optional `latestDaytimeSleepEnd`, which LP1's preregistration (section 5 item 3) needs to split results by time since the nap. No record existed under the old definition.
  - Sections 1 and 8: the forecast being recorded is SceneEngine 3.8.0's (3.7.0 = LP2's typed labels, 3.8.0 = LP1's nap-aware pressure). The version is stored per record; nothing in the matching, baselines, or metrics depends on it.
  - Section 3 agrees with LP2: the outcome is a check-in's explicit `energy` answer at its `recordedAt`, the same answer and time LP2 writes as an `energy` label; feeling answers and session ratings are other label outcomes and are never responses here. LP2's same-slot overwrite (R-P7-F5) applies to calibration labels only; this pilot keeps its own cleaning rule (section 3).
- **31 October 2026, storage form** (implementation only; no pilot choice in sections 2–6 changes, and no record is rewritten): since the LP6 groundwork each record also holds the full issue-time `ForecastInputs`, mostly the 35-day sleep history repeated from record to record. The recorder now stores each distinct set of sleep episodes once per cycle as an `issuedForecastSleepHistory` event (`IssuedForecast.SleepHistory`, addressed by the SHA-256 of its canonical encoding) and the record keeps every other input with that digest (`sharedSleepInputs`). Readers (`IssuedForecastLog` in AppCore, the lr-inspect loader) join the two and get the record as issued, with the same canonical bytes as a record stored whole; records stored whole before this keep reading unchanged. The histories are events, so the encrypted backup carries them and "delete WHOOP data" / "delete all data" remove them with the records. On a 30-day fixture a record goes from about 4.7–4.9 KB to about 2.9 KB including its share of the histories; the rest is mostly the five C1 entries and the two parameter sets.
