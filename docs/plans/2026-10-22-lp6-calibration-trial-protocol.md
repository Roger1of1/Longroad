# LP6: Bounded Personal-Calibration Trial — Preregistration-Ready Protocol

Date: 22 October 2026 (revised 23 October 2026 after review)
Lane: LP4 + LP6 (design only; no production code)
Base: `77d408c`
Status: **draft protocol for Roger's review.** It becomes a preregistration when Roger accepts the decisions in §15 and the accepted text is committed **before any trial data are collected**. After that commit, the grid, tie rules, splits, metrics and promotion rule are not edited; changes are new, dated amendments that apply only to data collected after the amendment. The one exception is the interim amendment pre-declared in §9 step 2: it changes no rule and only fixes values this protocol leaves open (the selected λ, the analysis code hash, Δ* and the confirmation N of §12, and the divergent-share level of §13). Because it is committed before any final-evaluation data are read, it applies to all final-evaluation data, including data collected before it. Decisions are numbered LP6-Q1…LP6-Q12 so they do not clash with existing rulings (R-…) or the acute-layer rules R1–R4.

Integration note (23 October 2026, lanes integration): §2 describes `77d408c` (SceneEngine 3.6.0). On `claude/lanes-integration` (SceneEngine 3.7.0 and later; 3.8.0 there) LP2 removed the `energy ?? feel` fallback: only check-in `energy` labels calibrate and score F0-display (`ForecastCalibrator.trainsEnergyForecast`; session ratings and feeling answers are stored but do not train it), so §2 bullet 3 and the F0-display comparator of §4 and §12 read as "energy answers only" there. LP3 as integrated (`Sources/SceneEngine/IssuedForecast.swift`) stores the issued band, R at issue and target, the parameters, the SceneEngine version and a compact input summary (`IssuedForecast.Inputs`), but not the full `ForecastInputs` with each input's `availableAt`, an F0-fixed band or a shadow block, and LP3's plan (§7) gives shadow candidates their own records rather than an in-record block. So §6's recomputation of b̂ⱼ(δ) "from the issue-time inputs stored by LP3" and §11 LP3 items 1 and 5 remain open prerequisites: LP2 and LP3 being integrated does not meet them. Nothing else in this protocol changes.

Inputs read: [research handoff](2026-10-14-state-energy-research-handoff.md) (LP6, LP2, LP3, "Next engineering work" items 3–6), [algorithm combinations](../research/2026-10-14-state-energy-algorithm-combinations.md) §4 (F2) and §8 (comparison protocol), [scientific foundations](../research/2026-10-14-scientific-algorithm-foundations.md) §4, specification §10.3 "参数表与校准状态", "校准", "记分卡" ([spec](../specs/2026-09-12-dual-wearable-health-app-design.md)), CONTRIBUTING "裁定与预注册", and the code cited below.

## 1. Question

Does adapting **one personal offset**, with every other forecast parameter fixed at a declared reference, predict a person's **later explicit energy answer** better than (a) the forecast the app displays today and (b) the same forecast with no personalisation — on later days and on people whose data were not used to choose the method?

Out of scope: more personal parameters (a personal slope, the four-parameter grid), wearable residuals (F3), nonlinear models (F4), display or comfort changes, disease prediction.

## 2. What runs today (the comparator)

- The sky is the weather category of the two-process resistance R(t) (`Sources/SceneEngine/TwoProcessModel.swift:68`), classified with θ = 0.33 and hysteresis 0.02 (`Sources/SceneEngine/WeatherForecaster.swift:40-48`; constants `Sources/SceneEngine/SceneConstants+Forecast.swift:105-107`).
- Personal calibration moves **four** parameters (θ, A₁₂, general-exercise E₀, κ) by at most one grid step every four weeks, once ≥ 30 labels exist, maximising Spearman ρ(label, −weather rank) (`Sources/SceneEngine/ForecastCalibrator.swift:3-21`, `:114-140`, `:171-192`; grids `SceneConstants+Forecast.swift:123-147`).
- Labels mix session satisfaction and check-ins, with `energy ?? feel` (`Sources/Insights/CheckIn/FeelCheckInRules.swift:60-62`; `Sources/AppCore/Experiment/ForecastCalibrationJob.swift:10-20`), and each label stores the forecast inputs **at the time of the rating**, not at an earlier issue time (`Sources/AppCore/Experiment/ForecastLabelRecorder.swift:46-54`).
- The scorecard compares three-band hit rates with "always cloudy" and "previous label" baselines, recomputing each label under the parameters in force at its reference time (`Sources/SceneEngine/ForecastScorecard+Evaluation.swift:12-55`). It is a historical-parameter evaluation, not a prediction issued before its outcome.

LP6 does not replace any of this during the trial. It adds shadow predictions next to LP3's issued forecasts.

## 3. Endpoint and matching

- **Outcome:** an explicit answer to the energy question, typed as `energy` by LP2 (§11). Feel/mood answers and session-satisfaction ratings are **not** outcomes. Legacy check-ins without a recoverable energy answer are excluded.
- **Outcome scale for the primary analysis:** three ordered bands, using the existing mapping (`Sources/SceneEngine/ForecastRatingBand.swift`, R-P7-32): 1–2 low (0), 3 mid (1), 4–5 high (2). Forecast weather maps rain → low, cloudy → mid, clear → high.
- **Horizon:** h = 60 minutes; **window:** ±15 minutes. These are the handoff's pilot choices, locked here; other horizons are separate analyses and cannot replace the primary.
- **Matching rule (deterministic):**
  1. Eligible responses: `observedAt` after that day's wake time; one response per correction group (answers within 5 minutes of a later answer are corrections; keep the last). This deliberately differs from the slot dedupe of R-P7-40 / R-P7-F5 (one label per local day and slot, latest wins; `FeelCheckInRules.effective`, `ForecastCalibrationJob.checkInLabels`). The trial outcome is a timed answer matched to a forecast issued 60 ± 15 minutes earlier; slot dedupe would drop valid outcomes at other times in the same slot and bias the sample toward late-in-slot answers. R-P7-40 / R-P7-F5 stay in force for the feel summary and for the production calibrator (F0-display) (LP6-Q12).
  2. Process eligible responses in `observedAt` order. For response r, candidate forecasts are LP3 issued records with `issuedAt ∈ [r.observedAt − 75 min, r.observedAt − 45 min]` (target within ±15 minutes) that are not yet matched.
  3. Pick the latest `issuedAt`; ties by record id. Each forecast and each response is used at most once.
  4. Unmatched responses and unmatched forecasts are counted and reported (coverage), never imputed.
- **Exposure:** LP2/LP3 record what was displayed when the answer was given (sky category, and spirit if LP4 ships). The primary analysis uses all matched responses. Every participant sees the F0-display sky (§10); if people lean their answer toward what they see, answers agree more with F0-display than with the shadow candidates. That biases Δ₁ upward (against C1) and makes it harder for F0-fixed to beat F0-display: conservative for promotion, but it can hide a real C1 benefit. §7 reports a separate exposure analysis, as the comparison protocol (algorithm combinations §8) requires, and stratifies by entry surface.

## 4. Models compared

All predictions are made **at issue time** from inputs available then (`availableAt ≤ issuedAt` for every input, including sleep episodes, per LP1/LP3).

| ID | Prediction for the target time | Personal parameters |
|---|---|---|
| F0-display | The weather band LP3 issued with the production personal parameters in force at `issuedAt` (what the user sees) | 4 (current calibrator) |
| F0-fixed | Same trajectory and classifier with the reference parameters (§5) | 0 |
| **C1** | Same trajectory and classifier with θᵢ = θ₀ + δᵢ, all else at the reference | **1** |
| B-mid | Always mid | 0 |
| B-freq | The person's most frequent band among training responses (add-one smoothing; ties → mid) | — |
| B-clock | The person's most frequent band in the same clock slot (before 12:00, 12:00–18:00, after 18:00, as `FeelCheckInRules.slot`), falling back to B-freq | — |
| B-persist | Band of the latest energy answer with `availableAt ≤ issuedAt` and `observedAt ≥ issuedAt − 6 h`; otherwise mid. The 6 h look-back is a baseline choice, not LP4's display validity (LP4-D2); §7 also reports B-persist error by answer age so the two can be compared | — |

Why one offset is θ: in the candidate ordinal model `P(Y ≤ k) = σ(c_k − η)`, `η = αᵢ − β(R(t+h) − θ₀)` (handoff "Recommended algorithm stack"), with shared cutpoints and fixed β, a personal intercept αᵢ shifts every category boundary on the R axis by αᵢ/β. For the categorical decision this is exactly a personal threshold shift δᵢ = αᵢ/β with the hysteresis width unchanged. C1 is therefore the intercept-only F2 candidate expressed in the units the app already uses; it needs no cutpoints until a probabilistic amendment (§8.2).

Trajectory and display lock: the trial locks the production trajectory at the start of data collection (SceneEngine version and, if LP1 has landed, the nap-aware F1 path). A trajectory change, an LP4 spirit-policy switch (LP4 Step C), or a change to how energy answers are collected or shown (a new energy entry point, a change to the check-in's prominence; LP4-D7/LP4-D8) during the trial closes the current evaluation block. Blocks are analysed separately and never pooled; λ is selected within a single block (LP6-Q10).

## 5. Fixed reference parameters and their basis

| Parameter | Reference | Basis |
|---|---|---|
| θ₀, hysteresis | 0.33, 0.02 | Specification initial values (§10.3 "三档阈值"); the values every uncalibrated user sees today |
| A₂₄, A₁₂, φ₁₂ | 0.18, 0.08, φ₂₄ + 9.5 h | Specification initial values with literature basis (§10.3 parameter table) |
| W₀, τ_W | 0.10, 0.5 h | Specification (owner ruling on W₀) |
| E₀ long/hard, E₀ general, τ_E | 0.20, 0, 90 min | Specification (R-P7-32, R-P7-F3) |
| κ | 0.006 | Specification (R-P7-32) |
| τ_r, τ_d, S steady state | 18.2 h, 4.2 h, 0.09 | Achermann et al. 1993 via the specification |
| Clear window | 90 min: clear needs max R < θ − h over [t, t + 90 min] on the 5-minute grid | Specification §10.3 "晴的最短窗" (`ForecastParameters.sunnyMinimumWindow`; `WeatherForecaster.swift:40-48`, `:120`) |
| Forecast window | 3 h | Specification §10.3 "预报窗" (`ForecastParameters.forecastWindow`); does not affect the band (kept for the Live Activity, `WeatherForecaster.swift:13`) |
| φ₂₄; sleep-debt term critical wake, time constant, window | habitual wake − 2 h; 16 h, 7 days, 14 days | Fixed `SceneConstants.Forecast` values, not `ForecastParameters` fields (`SceneConstants+Forecast.swift:41`, `:88-92`; R-P7-32) |

Stated basis and its limit: the reference is `ForecastParameters.initial` (all 15 fields, `Sources/SceneEngine/ForecastParameters.swift:76-92`) plus the fixed `SceneConstants.Forecast` values the trajectory uses (`Sources/SceneEngine/SceneConstants+Forecast.swift`). These two sources are authoritative, and both are locked with the trajectory version (§4). The set is the app's own default, not a validated population prior for the five-point energy scale (handoff, LP6 acceptance criteria). The trial measures whether a personal shift away from it helps; it does not claim the reference is calibrated.

## 6. Estimating the personal offset (C1)

- **Grid:** δ ∈ {−0.08, −0.06, …, +0.12} (11 points), i.e. θᵢ on the existing θ grid 0.25…0.45 step 0.02 (`SceneConstants+Forecast.swift:127`).
- **Objective:** `L(δ) = Σⱼ |b̂ⱼ(δ) − bⱼ| + λ · (δ / 0.02)²` over the person's training pairs j (matched responses with `availableAt` before the estimation cutoff), where b̂ⱼ(δ) is the band recomputed from the issue-time inputs stored by LP3 with θ₀ + δ. The penalty is a Gaussian-prior MAP surrogate centred on the reference; λ is in "errors per grid step squared".
- **Tie rule:** smallest |δ|, then smaller δ.
- **Schedule:** re-estimated weekly at the same cutoff as `ExperimentAnalysisJob.weekStart` (Monday 00:00 local, `Sources/AppCore/Experiment/ExperimentAnalysisJob.swift:95`), using only responses available before the cutoff. No per-person label-count threshold: with no data δ = 0 (F0-fixed), and the penalty controls early movement.
- **λ candidates:** {0.25, 0.5, 1, 2, 4}. Selected once, on development-cohort data only (§9), by the lowest participant-weighted prequential ordinal error of the stored development-period entries; ties → larger λ (more conservative). The selected λ and the analysis code hash are committed before any final-evaluation data are read.
- **Shadow only:** at each LP3 issue the device runs C1 once for each λ candidate and writes five shadow entries into the issued record's shadow block (candidate IDs `C1-λ0.25`, `C1-λ0.5`, `C1-λ1`, `C1-λ2`, `C1-λ4`), each with its band, δ, λ, training count and fallback reason. Each λ keeps its own weekly δ. λ selection reads the stored development-period entries; every final-evaluation metric and promotion condition (§7, §13, §14) scores the **stored** entry for the locked λ. No C1 band is recomputed offline for scoring, so the scored prediction is always the one saved at issue time; offline recomputation is only a reproducibility check (§11, LP3 item 5). Display code never reads the shadow block (§10).

## 7. Metrics

Primary (categorical outputs, available now):

- **Ordinal absolute error** on the three bands, per matched response; per participant the mean; overall the equal-weight mean across participants.
- **Primary contrast:** Δ₁ = MAE(C1) − MAE(F0-display). Secondary contrasts: C1 − F0-fixed, F0-fixed − F0-display, and C1 against each baseline.
- **Uncertainty:** paired participant bootstrap, 10,000 resamples, seed `0x4C5036` (fixed here). For single-participant reports, a moving-block bootstrap with 7-day blocks.

Secondary: exact-band agreement; low-band precision and recall under the rule "predicted low"; coverage (share of eligible responses matched; per participant matched counts); error by night source (WHOOP, Apple Watch only), by entry surface, by clock slot; B-persist error by answer age (≤ 3 h vs 3–6 h, for comparison with LP4-D2); learning curves at each participant's 15th, 30th, 60th and 120th matched response (checkpoints, not thresholds).

- **Exposure (research §8):** error and every contrast split by what was on screen when the answer was given. Strata use only fields known before the outcome; never stratify on agreement with the outcome: (a) sky visible at answer time and the displayed band equals the issued F0-display band; (b) sky visible and the displayed band differs from it; (c) no sky visible (for example a notification answer). Expected direction: anchoring on the displayed sky pulls answers toward F0-display, so exposed answers bias Δ₁ upward (against C1). Δ₁ in stratum (c) is reported beside the primary; a clearly smaller Δ₁ there points to anchoring. The exposure analysis is descriptive and cannot by itself satisfy or block promotion.
- **Comparator divergence:** the share of issued forecasts, and of matched forecasts, where F0-display ≠ F0-fixed, per participant and overall; the number of production calibrator runs and parameter moves during follow-up and the date of the first move; and Δ₁ and F0-fixed − F0-display restricted to matched forecasts where F0-display ≠ F0-fixed. This subset is defined at issue time, independently of the outcome.

When distributions exist (§8.2): ranked probability score over the five categories as the primary metric, with log loss, reliability by category and calibration intercept/slope as secondary.

## 8. Stages

### 8.1 Stage 1 — categorical pilot (this protocol)

Purpose: verify the data path, estimate variance and missingness, select λ, and evaluate C1 on locked data. Promotion is possible only on the final-evaluation data defined in §9.

### 8.2 Stage 2 — probabilistic amendment (later)

A probabilistic candidate (shared cutpoints c₁…c₄ and β fitted on development data, personal αᵢ with a Gaussian prior) is registered as a dated amendment **before** its evaluation period begins, with RPS primary. LP3 must then store issued distributions. No distribution is fabricated for the deterministic F0 output; F0 is compared on categorical metrics only.

## 9. Development versus final evaluation

- **Participants:** each enrolled installation receives a random study ID at enrolment. Allocation: `SHA-256(seed ‖ studyID)` first byte mod 3 ∈ {0, 1} → development, 2 → held-out. The seed is generated and committed with the accepted protocol before enrolment.
- **Development cohort:** the development-allocated installations enrolled on or before the development cutoff D_dev. D_dev is fixed with the accepted protocol, as a calendar date or as a rule (recommended: 8 weeks after the first enrolment). Enrolment continues after D_dev and is not paused; the hash allocation above still applies to later installations, so §12's `total ≈ 3 × n_H` is unchanged.
- **Time:** for development participants, the development period is the 28 consecutive local calendar days that begin on the local date of their first matched response (days without responses still count); responses observed on later local dates are final evaluation. Development-allocated installations enrolled after D_dev keep the same split: their 28-day development period is read by no analysis (not by λ selection, not as final evaluation) and is reported only as coverage (§14); their responses on later local dates are final evaluation, and they are analysed with the development arm, not the held-out group, in §13. Held-out participants contribute final-evaluation data only; they are scored on the stored shadow entry for the locked λ, whose δ the device learned prequentially from their own earlier responses (§6).
- **Validation:** selecting λ prequentially within the development period serves as the validation step of the research §8 split: every scored prediction is made before its outcome, only one hyperparameter is chosen from five values, and selection never reads final-evaluation data.
- **Lock:** λ selection, any bug fixes to the analysis code, and the matching implementation are frozen and committed before the final-evaluation extract is produced. The extract script refuses to run without the lock commit hash.
- **Analysis schedule (fixed):**
  1. *Development analysis*, run once, on the first day after every development-cohort participant's development period has ended, and no later than D_dev + 56 days: a cohort participant with no matched response by D_dev + 28 days contributes nothing to selection and is from then on treated like a development-allocated installation enrolled after D_dev (Time, above). It reads the development-period data of the development cohort only. It selects λ (§6) and reports, at the selected λ, the participant-level SD of the paired C1 − F0-display error difference and missingness. Its script outputs only these quantities: no contrast means and no promotion statistics. It makes no promotion decision and does not change the C1 definition.
  2. *Interim amendment*, committed before any final-evaluation data are read: the selected λ, the analysis code hash, the declared effect Δ* and the confirmation size (§12), which sets the total enrolment target. Final-evaluation data collected before and after the amendment are both included.
  3. *Exactly one final analysis* on all final-evaluation data once that target is reached. It is the confirmation analysis; there is no separate confirmation study. No early stopping for success.

## 10. Shadow guarantees

- Shadow predictions (one entry per λ candidate) are written into LP3's immutable issued-forecast records and never read by `SceneService`, the widget, the Field Notebook readouts or notifications.
- Test guard (when implemented): composing a snapshot with and without shadow candidates produces byte-identical `SceneSnapshotCodec` payloads; a source guard asserts that display modules do not reference the shadow block.
- The displayed forecast stays F0-display for every participant throughout, so model variants cannot change the answers they are scored against. Exposure is recorded (§3).

## 11. Prerequisites from LP2, LP3 and LP1

LP2 must provide, before enrolment:

1. A typed energy record: id, value 1–5, question id and version, `observedAt`, `availableAt`, time-zone offset, surface (app check-in, widget, notification, Live Activity), link to the check-in event.
2. Feel/mood and session satisfaction as separate kinds; legacy check-ins mapped to energy only when the energy answer exists, otherwise marked "energy unknown" (never relabelled).
3. Exposure fields: the sky category (and spirit reading, if LP4 ships) displayed when the answer was given.
4. The energy-answer correction rule (5 minutes, keep the last) recorded as a new ruling for this record (LP6-Q12); the feel summary and legacy labels keep R-P7-40.

LP3 must provide, before enrolment:

1. An append-only issued-forecast record: id, `issuedAt`, horizon, `targetTime`, outcome definition id (`energy-3band-v1`), SceneEngine version, trajectory id (F0 or F1), production parameter snapshot, the `ForecastInputs` used with each input's `availableAt`, the F0-display band, the F0-fixed band, R(target), issue trigger, and an extensible shadow block (`[candidateID, version, band, auxiliary]`) that holds several entries per record (five C1 entries in this trial).
2. Immutability: later imports, recalibration or engine upgrades never rewrite a record.
3. An issue schedule that does not depend on whether the person is about to answer (scene refreshes and a fixed background cadence are acceptable; opening the check-in page must not create the forecast it will be matched to).
4. The matching rule of §3 with unmatched counts; inclusion in the encrypted export; an `lr-inspect` reader.
5. Reproducibility: recomputing F0 bands from the stored inputs reproduces the stored bands bit-for-bit, and recomputing each stored C1 shadow entry from the stored inputs, the earlier responses and its λ reproduces its band and δ bit-for-bit (tests).

LP1, if adopted before enrolment, defines the trajectory version; sleep episodes must carry `availableAt` so a nap imported after `issuedAt` cannot affect that forecast.

## 12. Data volume, power and collection

- Longroad collects no data (`App/PrivacyInfo.xcprivacy:17-18`: no collected data types). Cross-participant evaluation therefore needs pilot participants who opt in and share their encrypted export (or a dedicated research export) with explicit consent. This is a precondition, not an implementation detail (decision LP6-Q3).
- Illustrative volume (assumptions to be replaced by pilot estimates): 1 energy answer per participant-day, 50 % matched → about 3.5 matched outcomes per participant-week; 20 participants × 8 weeks ≈ 560 matched outcomes, about 28 per participant.
- Final-evaluation volume under §9 (28 calendar days of development): an 8-week development participant has about 14 matched outcomes in development and about 14 in final evaluation; a held-out participant has about 28 in final evaluation. With 20 participants (about 13 development, 7 held out) that is about 180 development outcomes and about 380 final-evaluation outcomes, about half of them from the held-out group. The held-out-only check of §13 condition 1 would rest on about 7 participants. Development-allocated installations enrolled after D_dev (§9) also have about 14 final-evaluation outcomes over 8 weeks, but their development-period outcomes are not used for selection, so the development figure counts only the development cohort.
- Comparator cadence: under the current code a new installation's first production calibration can come no earlier than its fourth week. `ForecastCalibrationJob` runs every 4 weeks (`SceneConstants+Forecast.swift:135`; `WeeklyJobRunner.isDue`, `Sources/AppCore/WeeklyJobs/WeeklyJobRunner.swift:65-67`), a run with fewer than 30 labels (`SceneConstants+Forecast.swift:125`) changes nothing (`ForecastCalibrator.swift:122`) but still counts as that period's run (`Sources/AppCore/Experiment/ForecastCalibrationJob.swift:56-60` returns normally and `WeeklyJobRunner.swift:49-50` records the week), and each run moves each parameter by at most one step (`SceneConstants+Forecast.swift:137`). In an 8-week pilot from a fresh install, F0-display therefore equals F0-fixed for most forecasts (§13).
- Illustrative power: if the participant-level SD of the paired error difference is σ = 0.15 bands, 20 participants give a standard error ≈ 0.034 and a 95 % half-width ≈ 0.066 — larger than the proposed margin m = 0.05.
- Confirmation size for the registered rule: §13 condition 1 needs both a point estimate ≤ −m and a 95 % CI upper bound < 0, overall and in the held-out group alone (about one third of participants under LP6-Q4). At a true Δ₁ of exactly −m the point-estimate part passes only about half the time at any N, so the rule cannot be powered there: `((1.96 + 0.84) × 0.15 / 0.05)² ≈ 71` participants give 80 % power for "CI upper bound < 0" overall, but only about 28 % for the full condition 1 (simulated: 50 % for the overall part, 37 % for the held-out part). The confirmation is therefore sized for a declared true effect |Δ*| > m. The held-out group needs n_H ≥ max(((1.96 + 0.84) × σ / |Δ*|)², (0.84 × σ / (|Δ*| − m))²), and the total is about 3 × n_H under LP6-Q4. With σ = 0.15: Δ* = −0.10 gives n_H ≈ 18 and about 54 participants in total (simulated joint power ≈ 0.80); Δ* = −0.075 gives n_H ≈ 32 by the formula, and about 35 held out (≈ 105 in total) for a simulated joint power of 0.80. Each participant needs ≥ 8 weeks; the counts are of participants contributing final-evaluation data.
- The pilot estimates σ and a plausible effect; the interim amendment (§9) registers Δ* and the confirmation N, computed with this rule-specific formula or a simulation of §13 condition 1, before final data are read. If Roger wants power at a true effect of only m (LP6-Q1), condition 1 must change instead (for example a point estimate ≤ −m/2, or the margin test "CI upper bound < −m" sized with |Δ*| − m in the denominator), and N must be recomputed.
- A single-participant (N-of-1) analysis is reported for operations and stability only; it cannot promote C1.

## 13. Promotion rule

C1 replaces the four-parameter calibrator for the **displayed** sky only if every condition holds on the final-evaluation data (development participants' later periods and held-out participants, analysed together and separately), scoring the stored locked-λ entries (§6):

1. Δ₁ point estimate ≤ −m and the 95 % CI upper bound < 0, with m = 0.05 bands (decision LP6-Q1), overall and in the held-out group (sized in §12).
2. C1 − F0-fixed point estimate ≤ 0 (the offset helps relative to no personalisation).
3. No night-source stratum with a C1 − F0-display point estimate above +m.
4. Stability: after a participant's fourth week, the locked-λ weekly δ changes by at most one grid step in ≥ 90 % of participant-weeks; the shadow C1 timeline has no more weather transitions per day than F0-display plus 10 %.
5. Operations: the locked-λ C1 entry falls back to F0-fixed (missing stored inputs, estimation error) for ≤ 5 % of issued forecasts.

Δ₁ and the F0-fixed − F0-display contrast say something about the four-parameter calibrator only on records where F0-display ≠ F0-fixed; on every other record Δ₁ equals C1 − F0-fixed. Both contrasts are therefore also reported on the divergent subset (§7). If the divergent share of matched forecasts is below a level fixed in the interim amendment, the result is reported as C1 versus no personalisation: a favourable Δ₁ then supports C1 only over no personalisation, it is not grounds to replace the calibrator, and the "current grid may hurt" conclusion below is not drawn. In that case follow-up is lengthened (or the pilot includes installations with completed calibrator runs) before C1 can replace the calibrator.

If condition 1 is unresolved, keep F0-display and continue collecting the discriminating outcomes; the simpler method is retained by default. If F0-fixed beats F0-display (CI upper bound < 0) on a sufficiently divergent sample, report it as evidence that the current four-parameter grid may hurt; any simplification is a separate decision for Roger. Promotion changes engine output and therefore follows the versioning, fingerprint and Mac-validation rules.

## 14. Stability and fallback reporting

Per participant: δ trajectory for the locked λ, number of changes, weeks at a grid edge (a sign that the reference is far from the person), training count at each estimate. Overall: fallback counts by reason (no forecast inputs at issue, missing stored inputs, estimation failure) for the locked-λ entries, unmatched responses and forecasts, decoding failures, and on-device estimation time (all five λ entries).

## 15. Decisions for Roger (recommended default in bold)

1. **LP6-Q1 Practical margin:** **m = 0.05 bands** of mean ordinal error.
2. **LP6-Q2 Horizon and window:** **60 minutes ± 15 minutes**.
3. **LP6-Q3 Participants and data path:** **a consented TestFlight pilot sharing encrypted exports; no telemetry**.
4. **LP6-Q4 Allocation:** **two thirds development, one third held out**, by committed hash seed.
5. **LP6-Q5 Development period and cohort:** **28 local calendar days starting on the date of the first matched response; the development cohort is the development-allocated installations enrolled up to D_dev = 8 weeks after the first enrolment, and later development-allocated installations contribute only data after their first 28 days** (§9).
6. **LP6-Q6 Penalty grid:** **λ ∈ {0.25, 0.5, 1, 2, 4}**, ties to the larger λ; every candidate computed on device (§6).
7. **LP6-Q7 Re-estimation:** **weekly, Monday 00:00 local**.
8. **LP6-Q8 Prompting:** **no extra energy prompts during the trial** (prompts would change who answers and when); measure the natural rate.
9. **LP6-Q9 Outcome scope:** **energy answers only**; feel and session ratings excluded.
10. **LP6-Q10 Trajectory and display lock:** **lock the production trajectory and the check-in/spirit display at enrolment; an LP1 adoption, an LP4 Step C rollout or a check-in prominence change mid-trial starts a new block (preferably ship LP4 Step C before enrolment)**.
11. **LP6-Q11 If F0-fixed beats F0-display:** **report and bring to Roger; no automatic change**.
12. **LP6-Q12 Outcome dedupe:** **5-minute correction groups for trial outcomes; R-P7-40 / R-P7-F5 slot dedupe unchanged for production labels**; alternative: R-P7-F5 slot dedupe for trial outcomes too.

## Addendum, 31 October 2026: analysis code ready, not run on real data

The analysis of §3–§14 is implemented as `lp6-analysis 1.0.0`, `1.1.0` since the review fixes of the same day and `1.2.0` since those of 1 November 2026 (`Sources/CalibrationTrial`; `lr-inspect lp6` for copied stores and encrypted exports, `CalibrationTrialCLI` for plaintext exports and a synthetic check). [How to run it and what it reports](2026-10-31-lp6-trial-analysis.md). It changes no rule of this protocol. The readings it fixes where this text leaves a detail to "the analysis code hash committed before final data" (for example the bootstrap interval and random stream, B-freq's training set, how stability weeks and transitions are counted, the allocation's byte encoding) are listed in §3 of that note; the interim amendment (§9 step 2) records the commit that holds them. It has been run only on synthetic participants: no trial data exist, and no enrolment, consent path or allocation seed is in place yet.
