# Longroad: Which Algorithm Combinations to Develop and Validate

Research branch handoff · 14 October 2026

Scope: daily physiological state and subjective energy forecasting. Disease prediction is excluded following Roger's clarification. This research and prototype do not change production runtime behavior.

Reviewed source revision: `6e8b368fa853a0823f0fea3c063c356f809edb60`.

## Recommendation

The strongest near-term development candidate is **the existing dynamic-state engine plus an event-aware sleep/circadian forecast, constrained personal calibration, explicit energy labels, and separate scene axes**. Add wearable recovery information as a challenger whose incremental value must be demonstrated. Keep a larger learned residual model for a later, sufficiently diverse outcome dataset.

This is an evidence-informed development ranking, not a measured ranking of real-user forecast accuracy. The material reviewed contains substantial synthetic engine replay, existing numerical tests, a limited field record, and forecast-validation templates. It does not provide a completed prospective energy-forecast dataset from which to select a real-world winner. The new local prototype tests structural behavior, not predictive accuracy.

## 1. What industry practice supports

| Public reference | Published behavior | Useful adaptation for Longroad | What the source does not establish |
|---|---|---|---|
| Oura Readiness | Combines recent sleep/activity and personal physiological signals; includes short- and longer-term contributors | Keep several time scales, personal comparisons, and separately explainable contributors | Its complete proprietary coefficients or superiority for Longroad's future-energy endpoint |
| Oura Nap Detection | Accounts for additional sleep periods in sleep/readiness scores, with timing-dependent updates | Incorporate observed daytime sleep into an event-driven forecast | That every nap improves energy immediately, or that its score logic should be copied |
| WHOOP Recovery | Publicly describes HRV, resting heart rate, sleep, and respiratory information | Test personal recovery residuals as additional inputs | An open reproducible recovery model or direct equivalence to subjective energy |
| Garmin Training Readiness | Combines sleep, recovery time, acute load, HRV status, sleep history, and stress history; updates during the day | Treat activity and recovery as changing inputs rather than a once-daily scalar | A universal training-readiness-to-energy conversion |
| 2B-Alert / Unified Model of Performance | Combines a mechanistic sleep/circadian model with individual learning from PVT outcomes | Start with mechanistic structure, then learn person-specific response from an explicit outcome | Transfer of PVT accuracy to a sparse five-level energy check-in |

Primary public sources: [Oura Readiness](https://ouraring.com/blog/readiness-score/), [Oura Nap Detection](https://support.ouraring.com/hc/en-us/articles/1500009653181-Nap-Detection), [WHOOP Recovery](https://support.whoop.com/s/article/WHOOP-Recovery), [Garmin Training Readiness](https://www.garmin.com/en-US/garmin-technology/running-science/physiological-measurements/training-readiness/), [2B-Alert App 2.0 study](https://academic.oup.com/sleep/article/46/7/zsad080/7092866).

Oura's checked Readiness page was updated 1 October 2026 and its nap page 7 October 2026. WHOOP and Garmin sources were available through indexed official content; their live page extraction was limited by rendering. These are public product descriptions, not independently reproduced implementations or comparative trials.

The industry pattern suggests a **mechanistic and personal-baseline foundation with incremental adaptation**, rather than an immediate replacement of all models with a large neural network. That recommendation is an inference from public designs and Longroad's data situation.

## 2. Scientific evidence that changes the design

### Mechanistic structure and individual adaptation are complementary

Van Dongen et al. (2007) individualized a two-process model using Bayesian forecasting, population prior information, and observed PVT performance. They estimated personal traits and uncertain initial states, then predicted later performance. The development used ten subjects and three held-out subjects in a laboratory sleep-deprivation protocol. This supports testing prior-constrained personal adaptation, with clear limits on the endpoint and setting. It does not validate Longroad's present calibration or justify learning many personal parameters from a few energy ratings. [Original study](https://pubmed.ncbi.nlm.nih.gov/17910385/).

The 2B-Alert 2.0 study learns five personal parameters from repeated PVT sessions and evaluates predictions in a defined later period. Longroad should borrow the separation between learning and future evaluation, while matching its own lower-burden energy endpoint. [Original study](https://academic.oup.com/sleep/article/46/7/zsad080/7092866).

### Physiological recovery, feeling, and future energy require distinct targets

A 2025 randomized trial assigned 140 participants to a calculation task or rest; 133 were included in the per-protocol analysis. Both RMSSD and self-reported fatigue were associated with the task, but the subjective and HRV measures loaded differently in PCA. This supports retaining distinct measurements; the PCA does not prove statistical independence or a useful hourly forecast. [Yoshikawa et al., original trial](https://journals.plos.org/mentalhealth/article?id=10.1371/journal.pmen.0000240).

Ng et al. (2023) studied 119 university students over 2–6 weeks, using wearable sleep records and twice-daily assessments of mood, motivation, and sleepiness. The study's structure is relevant to separating targets and within-person from between-person effects. Its young sample and observational design limit transport to Longroad's broader intended users. [Original study record](https://pubmed.ncbi.nlm.nih.gov/37804715/).

Vallat et al. (2022) studied 833 adults and related morning subjective alertness to sleep, prior activity, and food-related factors. Their LightGBM analysis predicted between-person typical alertness, which is a different task from predicting a person's energy an hour ahead. This supports testing context and person effects; it does not supply a ready-made Longroad model. [Original study](https://www.nature.com/articles/s41467-022-34503-2).

### Forecast training should optimize the declared outcome

Longroad currently maximizes Spearman correlation between a rating and negative weather category on a local grid of four parameters. Correlation measures ordering; it does not ensure accurate probabilities or good absolute categories.

An ordinal model is a natural candidate for an explicitly ordered five-level energy response. McCullagh's framework supplies the statistical foundation. Proper scoring rules supply a principled way to evaluate probability forecasts. Both are method foundations, not evidence that the proposed combination already wins. [McCullagh, 1980](https://www.stat.uchicago.edu/~pmcc/pubs/paper2.pdf), [Gneiting and Raftery, 2007](https://sites.stat.washington.edu/people/raftery/Research/PDF/Gneiting2007jasa.pdf).

## 3. What the existing Longroad comparisons already tell us

### Preserve numerical correctness and the current stable baseline

The existing robust discount DLM, missing-regressor uncertainty handling, full-matrix Joseph partial updates, and reproducible replay are valuable foundations. A new energy predictor can be layered around these features instead of changing every physiological inference path simultaneously. This reduces the number of interacting changes that need explanation and validation.

### More complex trend inference did not win the recorded replay

The historical ModelEngine 2.16.0 comparison in `docs/replay-results.md`, §32, reports:

| Long-term inference method | Mean detection across five injected slow-change scenarios | Null long-term findings per active person-year |
|---|---:|---:|
| C0: DLM posterior | 44.7% | 0.448 |
| C1: HAC OLS | 83.0% | 7.343 |
| C2: AR(1) GLS | 74.8% | 4.951 |

C1 and C2 failed all four stated constraints. C0 was retained, though it also missed the strict noise-only HRV criterion: 0.080 versus a target of 0.05 per active person-year. This is a tradeoff with a remaining weakness, not proof of a perfect baseline. These are **previously recorded synthetic replay results from an earlier engine version**, not a fresh rerun or an energy-forecast comparison. [Pinned report](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/docs/replay-results.md#L8863).

### Moderate hysteresis has supporting synthetic evidence

The recorded slope-state study, §22, selected margin/persistence `(0.1, 1)`. In its held-out synthetic cohort, annual transitions fell from 62.9 to 51.8; median first entry to Care in the small downward-change scenario moved from 12 to 13 nights. Stronger persistence settings were rejected because of excessive delay. Keep this measured tradeoff as a starting point rather than imposing extra smoothing simply to make scenes look comfortable. The study did not have a ground-truth daily readiness category. [Pinned report](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/docs/replay-results.md#L6607).

## 4. Candidate forecast combinations

All candidates retain the current chronic-state and daily-state foundations unless a separate comparison justifies a change.

| Candidate | Forecast combination | Best development setting | Expected benefit | Evidence/status |
|---|---|---|---|---|
| F0 | Exact current forecast and calibration | Reference comparator | Establish what an upgrade improves over | Current source, retained as benchmark |
| F1 | Event-aware S/C trajectory, nap-aware inertia, current conservative defaults | Cold start or sparse outcome labels | Fix a known integration omission while preserving the non-nap path | Nap extension prototyped locally; user accuracy unmeasured |
| F2 | F1 + explicit energy outcome + prior-constrained ordinal personal calibration | Main near-term development candidate | Match the person's rating scale without fitting many physiological parameters prematurely | Scientific rationale; ordinal extension proposed, not implemented |
| F3 | F2 + a small, regularized wearable/context residual | Reliable wearable history and enough varied future outcomes | Capture information not explained by sleep/circadian dynamics | Conditional challenger; added value unmeasured |
| F4 | Mechanistic features + learned nonlinear residual, such as boosted trees | A larger, diverse, prospective outcome cohort | Learn interactions omitted by simpler models | Later research candidate; no Longroad performance result |

**Recommended order:** make F1 structurally correct, test F2 as the default adaptive candidate, and compare F3 against F2 in users whose sensor inputs are reliable. F4 is justified only after it beats these simpler candidates on later days and unseen users. No public evidence establishes a universal winner across these regimes.

### F1: integrate events using what was known at issue time

Continue the homeostat from the main wake anchor through observed wake/sleep segments:

\[
S_{wake}(d)=1-(1-S_0)e^{-d/\tau_r},\qquad
S_{sleep}(d)=S_0e^{-d/\tau_d}.
\]

Restart a short inertia contribution after an observed nap ends. Nap duration and sleep stage may affect inertia; the prototype reuses current constants only as a declared starting assumption.

Store `availableAt`, not just the event's physiological timestamp. A nap imported at 15:00 must not improve a forecast issued at 14:00. Overlapping or duplicated sleep events must be merged before propagation. Future unobserved naps remain unknown. Known future plans, if later supported, require a separate explicit input type.

### F2: personalize the outcome mapping before personalizing all physiology

A candidate cumulative ordinal model is:

\[
P(Y_{i,t+h}\le k)=\sigma(c_k-\eta_{i,t,h}),\qquad
\eta_{i,t,h}=\alpha_i-\beta_iR_i(t+h),\quad c_1<\cdots<c_4.
\]

Here `Y` is an explicitly asked energy rating, and `h` is a fixed forecast horizon. A population prior or validated pooled fit can constrain the personal intercept and slope. Start by adapting only `α_i`, keeping other terms fixed; consider a personal slope only when the observations span relevant conditions. Fitting all four cutpoints and an unrestricted intercept separately is not identifiable, so fix shared cutpoints or impose an explicit identifying constraint.

If there is no validated pooled energy dataset, use F1 as the fallback. The literature's physiological constants do not constitute a calibrated population probability model for Longroad's five-point scale. Personal shrinkage strength and any population priors should be fitted on development data and locked before evaluation.

The first pilot can examine learning curves at 15, 30, 60, and 120 eligible labels. Those counts are evaluation checkpoints, not evidence-based release thresholds. Sparse labels concentrated at one clock time cannot identify a person's full circadian phase or sleep sensitivity.

### F3: add a few reliable residual features

Extend the latent score with a small feature set:

\[
\eta=\alpha_i-\beta_iR_i(t+h)+\gamma^Tx_{i,t},
\]

Candidate `x` values include personal HRV/RHR deviations, recent activity/recovery load, and a strictly earlier energy observation with its age. Prefer quantities already supported by the existing quality and source handling. Evaluate each block by ablation to detect duplication of information already carried by S/C, sleep debt, and the daily state.

Missing or poor-quality sensor blocks should cause a declared fallback to F2, not an unexplained value that appears measured. Source and HRV measurement type remain explicit; an SDNN sample is not a direct replacement for a nightly RMSSD value. New sensors, CGM, and extensive food logging are not required for the first energy predictor merely because they appeared in an external study.

## 5. Changes with the highest expected practical value

1. **Separate label types.** Current `energy ?? feel` fallback and session ratings mix targets. New future-energy models should train on explicit energy responses. Keep feeling/mood and session satisfaction as distinct outcomes, or test an explicit multi-outcome model later.
2. **Save issued forecasts.** Persist issue time, target time, outcome definition, input availability times, model version, parameter snapshot, and predicted distribution. Current historical-parameter scorecards are useful, but do not establish an earlier-issued future prediction because their label inputs are recorded at the reference time.
3. **Fix the daytime-nap path.** Completed naps should update the same-day homeostat and post-nap inertia once their records are available.
4. **Learn few parameters initially.** Prior-constrained outcome mapping is more defensible than searching many physiological parameters from a small, mixed label set. This is a development hypothesis to compare prospectively.
5. **Expose uncertainty through presentation.** When evidence is weak, use a less categorical visual/message and retain a declared fallback. The probability forecast and the displayed decision should each have their own evaluation.
6. **Decouple scene axes by meaning.** Use chronic interpretation for body, daily state for slope, recent energy for spirit, and future energy for weather. Their statistical relationships can remain; the display need not force identical categories.

Source anchors: [current label fallback](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/Sources/Insights/CheckIn/FeelCheckInRules.swift#L59), [scorecard evaluation](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/Sources/SceneEngine/ForecastScorecard%2BEvaluation.swift#L7), [current homeostat](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/Sources/SceneEngine/TwoProcessModel.swift#L28), [current slope/spirit coupling](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/Sources/SceneEngine/SceneComposer.swift#L25).

## 6. Local prototype results

Executed artifact: `experiments/2026-10-14-nap-aware-forecast/nap-aware-forecast-prototype.swift`, linked against the unchanged copied SceneEngine and VitalsCore modules from the reviewed revision.

**1,201 structural scenario checks passed:**

- 1,158 comparisons of all five components on the no-nap path, across six main-sleep durations and 193 intraday points each: bit-identical to the source model.
- Two checks that unavailable or not-yet-completed naps cannot affect a forecast issued earlier.
- One check that ordering, overlap, and duplicate sleep records preserve the result after interval merging.
- Forty checks across 20 nap scenarios: S remains bounded; C/E/D are preserved; under the declared constants, resistance is lower than the no-nap path at the checked 90- and 180-minute post-nap points.

For a synthetic 7.25-hour final main sleep, a 30-minute nap from 14:00 to 14:30, and the existing constants:

| Target time | Current resistance | Prototype resistance | Interpretation within this prototype |
|---|---:|---:|---|
| 14:30 | 0.350192 | 0.389325 | Restarted inertia temporarily outweighs reduced sleep pressure |
| 16:00 | 0.342137 | 0.291064 | Inertia has decayed while reduced sleep pressure remains |

The current production trajectory ignores that completed daytime nap. The prototype adds the intended mechanism. These dimensionless resistance values are not measured energy, accuracy percentages, or proven nap benefits. Reusing the main-wake inertia amplitude for naps remains an empirical question. The full ordinal calibration, sensor extension, scene decoupling, and app ingestion changes have **not** been implemented.

Results are in `experiments/2026-10-14-nap-aware-forecast/nap-aware-prototype-diagnostics.json`. These checks do not cover unknown future behavior, incorrect sleep detection, all-day/night-shift ingestion, or clinical prediction. Structural success is the basis for evaluating F1 further, not selecting an accuracy winner.

## 7. Comfort and natural scene combinations

Estimate the state first, then choose an understandable display using an explicit preference-sensitive loss:

\[
v^*=\arg\min_{v\in\mathcal V(z)}
\{\mathbb E[L_{meaning}(v,Y)\mid\text{available data}]
+\lambda L_{comfort}(v,u)+\gamma L_{repetition}(v,\text{history})\}.
\]

This is a proposed decision formulation. `V(z)` contains renderings that preserve the agreed meaning; user preferences can affect intensity, detail, and the interpretation of ambiguous evidence. Test the selected visuals against user understanding and comfort. Proper scoring still evaluates the probability forecast independently of display preferences.

Natural combinations arise from distinct evidence and time scales:

| Example context | Chronic body interpretation | Morning slope/state | Current spirit | Future sky |
|---|---|---|---|---|
| Strong long-term state, unusually short sleep, later subjective tiredness | Favorable | More demanding | Tired | Low-energy risk |
| Less favorable long-term state, good recent recovery, positive current energy | Less favorable | Easier | Energetic | Stable or favorable forecast |
| Morning recovery concern, later completed nap and high energy report | Unchanged on this timescale | Morning concern persists until its defined refresh | Energetic | Updated forecast can improve |
| Good morning state, accumulating wakefulness, low evening energy | Favorable | Morning state | Tired | Lower future energy |
| Moderate morning state, positive current energy, uncertain later outcome | Stable | Moderate | Energetic | Ambiguous |

These are coherent scenario examples, not ground-truth visual prescriptions. Define exactly what each category means and how old a current-energy observation may be. Evaluate freshness/decay options rather than holding one rating all day.

A variety penalty can select semantically equivalent artwork or intensity options. It should not force every Cartesian combination to appear equally often. A downhill option requires an explicit meaning, such as lower present effort, and a dedicated mapping; the current source only has nonnegative slopes. Body styling and a person's actual age identity also remain separate from a risk-equivalent offset.

## 8. A concrete comparison protocol

**Primary endpoint:** predict an explicitly asked 1–5 energy response at `issuedAt + 60 minutes`, with a predeclared response window of ±15 minutes. The horizon and window are pilot design choices. Evaluate other horizons separately; do not pick a successful horizon after seeing results.

**Prediction-only phase:** collect outcomes while running F0–F3 in shadow. Keep displayed behavior consistent so model variants do not change the labels they are being compared against. If a rating is collected after showing a prediction, record that exposure and test its effect separately.

**Comparators:** exact F0, F1, pooled/shared F2, personal F2, F3, clock-time-only prediction, a smoothed personal category-frequency baseline, always-mid-category decisions, and strictly earlier energy persistence. Probability comparators must use training-only smoothing; a deterministic middle-category baseline can be reported separately as a decision baseline.

**Splits:** develop on early periods, validate settings on a later separate period, and evaluate on locked future days and unseen users. Estimate pooled priors and normalization from training data only. Hyperparameter selection never reads the final evaluation period. Report missing-outcome rates; observation availability times must be respected throughout.

**Metrics:**

- Primary: ranked probability score (RPS) across the five ordered categories.
- Secondary: log loss, ordinal absolute error, calibration, and low-energy precision/recall under a locked decision rule.
- Presentation: unnecessary discouraging displays, abrupt transitions, interpretation accuracy, comfort, and repeat-pattern recognition.
- Operational: source-specific missingness, sensor-quality strata, runtime, and fallback frequency.

Calculate improvement in RPS over each comparator using equal weighting of participants; obtain uncertainty from paired participant resampling, or blocks of days/weeks for a single-person analysis. Do not count many predictions sharing the same outcome as independent users or independent events. Any repeated analysis schedule and winner-selection rule must be fixed before comparison.

**Selection rule:** promote F2 over F1 only after prospective error and calibration improve without violating predeclared presentation and operational limits. Promote F3 only when its additional sensor information improves over F2, including quality/source strata. If the difference is unresolved, retain the simpler method and continue gathering the discriminating outcomes. This rule defines how to find the practical winner rather than assuming it from model complexity.

The exact acceptable error, comfort, and runtime margins need to be chosen during pilot design before results are examined. A pilot can estimate variance and missingness, then support an appropriately sized confirmation study; a convenient number of collected ratings is not sufficient evidence by itself.

## 9. Implementation sequence

| Order | Concrete work | Completion evidence |
|---|---|---|
| 1 | Typed energy outcomes and saved issued forecasts with input availability | A forecast issued earlier can be scored without reconstructing later inputs |
| 2 | Event-aware daytime sleep integration and conservative inertia | Structural invariants and source/app integration checks; local prototype is initial evidence |
| 3 | F2 ordinal mapping with identifiable, constrained personal adaptation | Numerical reference checks and locked prospective comparison |
| 4 | F3 wearable residual blocks | Measured incremental gain, ablations, and source-quality fallback behavior |
| 5 | Separate spirit/slope semantics and preference-sensitive rendering | User interpretation and comfort comparison, with stable underlying forecast evaluation |
| 6 | F4 nonlinear residual research | Sufficient outcome diversity and improvement over simpler candidates on unseen users/future days |

This sequence prioritizes the pieces most likely to change practical usefulness: correct event handling, a well-defined outcome, honest future evaluation, and limited personal adaptation. The first research contribution to formalize is the event-aware mechanistic forecast plus uncertainty-aware personal calibration under sparse real-world labels.

## Reproduction and review scope

The standalone Swift prototype imports the existing SceneEngine and VitalsCore modules. It was compiled with Swift 6.2.4 for `arm64-apple-macosx15.0` against unchanged copied modules and executed with a research output directory as its argument. Reproduction instructions accompany the archived experiment. Original source hashes and a clean source repository status were checked before branch publication.

Primary studies and official product material were consulted. Reported historical replay numbers were read from the pinned repository report, not rerun. No real-user outcome model was fitted. No proprietary vendor algorithm was reproduced. Proposed ordinal, residual, and display policies remain research candidates, with the nap extension explicitly labeled as a structural prototype.
