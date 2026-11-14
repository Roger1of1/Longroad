# LP6 Trial Analysis: How to Run It and What It Reports

Date: 31 October 2026
Status: **analysis code ready, not run on real data.** No trial data exist yet; nothing here was chosen after looking at outcomes.
Protocol: [LP6 calibration-trial protocol](2026-10-22-lp6-calibration-trial-protocol.md) (Roger let the §15 recommendations stand on 30 October 2026). This note adds no rule; it says how the code applies the protocol's rules and lists the readings the protocol left to "the analysis code hash committed before final data".
Code: `Sources/CalibrationTrial` (analysis `lp6-analysis 1.2.0`, `TrialConstants.version`; 1.1.0 and 1.2.0 hold the review fixes of 31 October and 1 November 2026, listed in §6 and §7), `Sources/CalibrationTrialCLI`, `Sources/InspectCore/TrialStoreReading.swift` (`lr-inspect lp6`). Tests: `Tests/CalibrationTrialTests` (Linux), `Tests/InspectCoreTests/TrialStoreReadingTests.swift` (Mac).

## 1. What it computes

Both analyses start the same way, per participant:

- **Matching (§3).** Explicit energy answers are cleaned (energy 1–5, one per check-in id, a correction within 5 minutes replaces the earlier answer) and matched to issued records with horizon 60 minutes issued 45–75 minutes earlier (the latest unmatched record; each record and answer used once). It is the same rule the device trains C1 on (`PersonalOffsetCalibration.matchedPairs`); a test checks that both pair the same answers with the same records. Unmatched answers are counted as *uncovered* (no record in the window) or *displaced* (every record in the window taken); unmatched records as *missing an outcome* or *window still open*.
- **Methods (§4).** For each matched pair: F0-display (the issued band), F0-fixed and the five stored C1 entries (scored as stored, never recomputed), B-mid, B-freq, B-clock and B-persist, each made from answers available at issue time.
- **Allocation, roles and periods (§9).** `SHA-256(seed ‖ studyID)` first byte mod 3; D_dev; the development cohort; the 28-day development period from the first matched response; final evaluation after it (held-out participants: all final).

The **development analysis** (§9 step 1) reads only the development cohort's development periods. It selects λ by the lowest participant-weighted prequential ordinal error of the stored entries (ties → the larger λ), and reports the participant-level SD of the paired C1 − F0-display difference at the selected λ (σ for §12) and the missingness. It prints no contrast means and no promotion statistics, and says whether the run is the registered one (every cohort period ended, not before D_dev, or D_dev + 56 days passed); a cohort participant without a matched response yet counts as an open period until D_dev + 28 days. Its missingness counts only the development period (dropped answers on their own local day, undecodable events at their recorded time).

The **final analysis** (§9 step 3) refuses to run without the interim amendment's values (lock commit, λ, divergent-share level, confirmation size) and prints only counts until the confirmation size is reached. Then it reports, on the stored locked-λ entries:

- participant-weighted ordinal error and exact-band agreement of every method, for all final-evaluation data, the held-out group and the development participants' later periods;
- Δ₁ = C1 − F0-display, C1 − F0-fixed, F0-fixed − F0-display and C1 against each baseline, with 95 % intervals from the paired participant bootstrap (10,000 resamples, seed 0x4C5036);
- comparator divergence (issued and matched shares with F0-display ≠ F0-fixed, Δ₁ and F0-fixed − F0-display on that subset, the production calibrator's runs and moves);
- strata: night source, entry surface, clock slot, exposure (a/b/c), B-persist by answer age, learning stages; low-band precision and recall;
- per participant: coverage, an N-of-1 Δ₁ with the 7-day moving-block bootstrap (operations only), the locked-λ weekly δ with its training count, grid-edge weeks, fallbacks by reason, unmatched records and answers, decoding failures (all of the final-evaluation period);
- the §13 decision: each of the five conditions with its values, the divergent-share check (below the level: "C1 beats no personalisation only"), and the LP6-Q11 flag when F0-fixed beats F0-display on a sufficiently divergent sample.

Reports are Markdown. The same input gives the same bytes on every platform (no clock, no locale, integer formatting, a fixed random stream).

## 2. How to run it

Write a manifest (JSON; ISO 8601 instants with an offset; relative paths are read from the manifest's folder):

```json
{
  "allocationSeed": "<hex seed committed with the accepted protocol>",
  "block": {"id": "B1", "sceneVersions": ["3.9.0", "3.10.0"], "start": "2026-11-16T00:00:00+08:00"},
  "lock": {"commit": "<interim amendment commit>", "lambda": 1, "divergentShareLevel": 0.2,
           "targetParticipants": 54, "targetHeldOut": 18, "declaredEffect": -0.1},
  "participants": [
    {"studyID": "<id>", "enrolledAt": "2026-11-16T09:12:00+08:00", "store": "stores/p01"},
    {"studyID": "<id>", "enrolledAt": "2026-11-18T20:40:00+08:00",
     "encryptedExport": "exports/p02.lrbackup", "passphraseEnvironment": "LP6_P02"},
    {"studyID": "<id>", "enrolledAt": "2026-11-20T08:05:00+08:00", "export": "exports/p03.json"}
  ]
}
```

- `block.sceneVersions`: every SceneEngine version the block's records may carry. SceneEngine 3.10.0 (9 November 2026) changed only
  the figure's sketch flags, not the forecast or anything an issued record holds besides its version, so 3.9.0 and 3.10.0 records
  belong to one block (the block is still Roger's to declare).
- `store`: a store folder copied with `tools/pull-device-store.sh` (as for `lr-inspect`); `encryptedExport`: a participant's `.lrbackup`, decrypted with the passphrase in the named environment variable (never in the manifest or on the command line); `export`: an export's plaintext JSON.
- Optional: `developmentCutoff` (D_dev; default first enrolment + 8 weeks), `asOf` (data at or after it are ignored; default one second after the latest record or answer), `block.end`. `lock` is needed only for `final`.

On the Mac (stores and encrypted exports):

```sh
swift run -c release lr-inspect lp6 development manifest.json > lp6-development.md
LP6_P02='…' swift run -c release lr-inspect lp6 final manifest.json > lp6-final.md
```

Anywhere (plaintext exports only): `swift run -c release CalibrationTrialCLI development|final manifest.json`.

A check on synthetic participants, Linux or Mac: `swift run -c release CalibrationTrialCLI synthetic [--participants 12] [--days 49]`. It makes the data the way the device does (records from `IssuedForecast.issue`, the five C1 entries from `PersonalOffsetCalibration` before each weekly cutoff), runs the development analysis, locks its λ under a synthetic lock and runs the final analysis. It is a check of the code, never trial data.

Schedule (§9): run `development` once, on the first day after every cohort participant's development period has ended (the report gives that date) and no later than D_dev + 56 days; commit the interim amendment (λ, this code's commit, Δ*, the confirmation size, the divergent-share level); then run `final` once, when the confirmation size is reached.

## 3. Readings the code fixes

The protocol leaves these to the analysis code; each is fixed in `Sources/CalibrationTrial` and covered by `lp6-analysis 1.2.0`:

1. **Wake.** "After that day's wake time" holds for every matched answer (records are issued only after the wake, the answer comes ≥ 45 minutes later), so no separate wake test is applied; eligible answers are the cleaned answers.
2. **Matching scope.** One matching over all of a participant's records and answers, as on the device. A pair is a trial outcome when its answer is at or after enrolment and inside the block's dates and its record is in the block (SceneEngine version listed, issued inside the dates, at or after enrolment); answers that took an out-of-block record are counted, not re-matched.
3. **Scored set.** Pairs whose record holds F0-fixed and all five C1 entries; every method is scored on exactly these. A fallback entry is scored as stored.
4. **Baselines.** B-freq's "training responses" are C1's: all cleaned answers available before the record's weekly cutoff as its C1 entries store it (not only matched ones), read by offline recomputation's rule (`PersonalOffsetCalibration.estimationCutoff(stored:issuedAt:timezoneOffset:)`: the stored cutoff when it is at or before the issue and within three hours of Monday 00:00 under the issue-time offset, else that Monday 00:00, also for a record without entries); any tie gives mid. B-clock uses the target's slot under the issue-time offset and each answer's own offset. B-persist cleans among the answers available at issue.
5. **Allocation bytes.** The seed is the bytes of its hexadecimal text, the study id its UTF-8 bytes.
6. **Cohort and due date.** D_dev = first enrolment + 56 days unless given. A cohort participant whose first matched response comes after D_dev + 28 days (or never) is treated like a late enrolment once that instant has passed; before it, one without a matched response yet stays in the cohort, its period not begun, and holds the run open. The registered run is the first day after every cohort period has ended and never before D_dev (the cohort enrols until then); it does not wait for D_dev + 28 days when every cohort participant has already answered and finished.
7. **Days.** An answer's local day uses its own offset; a record's uses its issue-time offset. A development period ends when its last local day has ended under the smallest offset among the first matched response and the answers and records on its days, so a fall-back during the 28 days (+2 h → +1 h) keeps it, and the run, open an hour longer; an offset that no answer or record has shown yet when the run is made is not known to it.
8. **λ selection.** Participants with at least one scored development pair; errors within 10⁻¹² are a tie. The development report prints each λ's C1 error (needed to check the selection); these are not contrasts with F0-display.
9. **SD.** The sample SD (n − 1) of the per-participant mean differences.
10. **Intervals.** Percentile intervals, the value at index ⌈p · B⌉ − 1 of the sorted replicates; each bootstrap (every group, subset and participant) restarts SplitMix64 at 0x4C5036 and draws indices by Lemire's method; the held-out group and the divergent subset resample their own participants.
11. **Moving blocks.** The participant's span of D calendar days (empty days included) rebuilt from ⌈D / 7⌉ blocks of 7 consecutive days with uniformly drawn starts, cut to D days; resamples without pairs are skipped.
12. **Conditions.** Condition 1 overall and held out, as written; conditions 2–5 on all final-evaluation data; a condition that cannot be evaluated counts as not met. The divergent share is of matched final-evaluation forecasts. The LP6-Q11 flag uses the overall F0-fixed − F0-display interval.
13. **Stability (condition 4).** A participant's weeks are the distinct weeks of the stored locked-λ estimates (fallback entries are not estimates) from the enrolment week on: the week a stored cutoff (read as in reading 4) opens under the record's issue-time offset (nearest local midnight), so two cutoffs in one week (a daylight-saving change, a flight) are one week, with its first record's estimate; changes into week 5 and later are counted against the previous estimate. Transitions are band changes between consecutive in-block records on the same local day, final-evaluation days only, C1 total ≤ 1.1 × F0-display total.
14. **Fallbacks (condition 5).** The denominator is the in-block records issued on final-evaluation days; a record without a shadow block or without the locked-λ entry counts as a fallback, with its reason.
15. **Night source.** The switch timeline, else the latest night started at or before the issue: a `cycle` observation, WHOOP or Apple Watch by its id (`aw-` is an Apple Watch night), in a store and in an export alike (an export's `appleNight` rows are the same nights' raw data and are not read); "unknown" is a stratum of its own and is checked by condition 3 too.
16. **Strata and secondary metrics.** Point estimates over participants with at least one pair in the stratum. Learning stages group final pairs by their rank among the participant's matched responses (1–15, 16–30, 31–60, 61–120, over 120). Low-band precision and recall pool all final pairs.
17. **Due.** The final report shows outcome statistics only when the participants with at least one scored final pair reach `targetParticipants` (and `targetHeldOut`, if given).
18. **Blocks.** Declared in the manifest; the report warns when answers carry more than one question version or entries more than one C1 version inside a block, and does not split it on its own.
19. **Availability.** A check-in's answer is available at its own time (the payload has no separate availability), as on the device.

## 4. Adapters and the payload change in flight

The analysis reads neutral types (`TrialRecord`, `TrialEntry`, `TrialAnswer`, `TrialCalibratorRun`). `Sources/CalibrationTrial/TrialAdapters.swift` is the only file that knows `IssuedForecast` and `FeelCheckIn` and how they sit in the event table; `TrialStoreReading` hands it what `InspectStoreLoader` read. When the check-in gains its question id and version, surface and exposure (LP2 items 1 and 3), `TrialAdapters.answer(_:)` fills `question`, `surface` and `exposure` (until then the exposure strata read "not recorded" and the surface is the check-in's `entry`). When issued records move out of the event table, `TrialAdapters.decode(events:)` and the loader's reading change; nothing else does.

## 5. Verification and limits

- Linux: `tools/linux-check/run.sh --filter "CalibrationTrialTests|VitalsCoreTests"`; the synthetic run above. The tests cover SHA-256 against the FIPS vectors, SplitMix64, both bootstraps, cleaning, matching (also against the device's), the baselines, the λ tie rule, roles and periods, missing outcomes, promotion and its refusals, stability and fallbacks, blocks, the adapters, the export reader and byte-identical reports.
- Mac: `InspectCoreTests` (`TrialStoreReadingTests`: a loaded store and an encrypted export) and an `lr-inspect lp6` run on a copied store. InspectCore and `lr-inspect` are type-checked on Linux against the stub modules only.
- Not covered: the zone the device took a weekly cutoff in (the record keeps the issue-time offset, not the zone; the stored cutoff is read back, see §6); an offset change no answer or record has shown when the development run is made (reading 7); on-device estimation time (not stored in the records); exposure and question version until the check-in payload carries them; the probabilistic stage (§8.2).

## 6. Changes in 1.1.0 (31 October 2026, review fixes; no trial data existed)

- **Export nights (reading 15).** An export's `cycle` observations were all read as WHOOP nights and its `appleNight` rows as Apple Watch nights; an Apple Watch night is both, at the same time, and the tie went to WHOOP, so Apple-only participants landed in the WHOOP stratum. Exports are now read like stores.
- **Due date and cohort (reading 6).** A cohort participant without a matched response yet was dropped from the cohort at once, so the run could report "due" (and select λ) before D_dev + 28 days, or with no cohort responses at all.
- **Missingness (§1).** The development report's dropped answers and undecodable events covered each participant's whole history; they now cover the development period.
- **Weekly cutoff (readings 4 and 13).** C1 candidate version 1.1.0 takes the weekly cutoff in the device's zone (`PersonalOffsetCalibration.weekCutoff(at:timezoneOffset:timeZone:)`): under the issue-time offset (1.0.0) the Sunday of a daylight-saving change got a second cutoff, and the stability count an extra participant-week. B-freq now trains before the stored cutoff, and a participant-week is the week a cutoff opens, so entries of either version count each week once. Offline recomputation reads the stored cutoff (`PersonalOffsetCalibration.estimationCutoff(of:)`), accepting it when it lies within three hours of Monday 00:00 under the issue-time offset.
- Outside the analysis: lr-inspect's F0-fixed reproducibility check compares weather and band exactly and R(target) within 10⁻⁹ (`IssuedForecast.referenceResistanceTolerance`: the stored instants' JSON round trip moves about half of sub-second times by one ulp, R by about 10⁻¹²).

## 7. Changes in 1.2.0 (1 November 2026, second review; no trial data existed)

- **Stored cutoff (readings 4 and 13).** B-freq, B-clock and the stability weeks read the stored C1 cutoff unchecked, so a record storing a cutoff after its issue trained the baselines on answers given after it (issued Thursday 09:00, a stored cutoff of Saturday 00:00, three answers of 5 on Friday: B-freq high). They now read it by the rule offline recomputation applies (`PersonalOffsetCalibration.estimationCutoff(stored:issuedAt:timezoneOffset:)`, which `estimationCutoff(of:)` now calls; no engine output changed): the stored cutoff when it is at or before the issue and within three hours of Monday 00:00 under the issue-time offset, else that Monday 00:00. The baselines read the first entry's, as recomputation does; the stability weeks the locked entry's.
- **End of a development period (reading 7).** It was midnight of local day first + 28 under the first matched response's offset, but an answer's period follows its own local day: after a fall-back during the 28 days (+2 h → +1 h) the period was reported ended, and the run due, at 22:00 UTC while answers until 23:00 UTC still fell on its last day, so a run at that instant missed them (224 pairs instead of 225 in the reviewer's case, and other λ errors). The end now uses the smallest offset among the answers and records on the period's days.
- **Decoding failures in the final report.** Each participant's count covered every stored failure, whatever its time; it now counts those of the final-evaluation period before the as-of instant (at or after enrolment, inside the block's dates), placed as the development report places its own.
