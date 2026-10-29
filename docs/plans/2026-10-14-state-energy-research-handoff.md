# State and Energy Algorithms: Research Handoff for Claude

Date: 14 October 2026 (America/Los_Angeles)
Branch: `codex/state-energy-research-2026-10-14`
Reviewed production baseline: `6e8b368fa853a0823f0fea3c063c356f809edb60`

## Read this first when resuming

Roger requested academic and industry research to improve Longroad's **daily state and subjective energy forecasting**. He explicitly excluded disease prediction from this research pass. He then authorized publishing the new thinking to a Codex branch so Claude can read it on resumption.

This is a research and prototype handoff. The mathematical foundations have been documented, a nap-aware structural prototype has been executed, and a prospective comparison protocol has been prepared. Production algorithms, storage, app wiring, visual behavior, and engine versions have not been changed. Proposed models have not been selected through real-user outcome evaluation.

Read in this order:

1. This handoff for intent, scope, status, and next steps.
2. [Algorithm combinations and industry research](../research/2026-10-14-state-energy-algorithm-combinations.md).
3. [Scientific foundations and production/candidate distinctions](../research/2026-10-14-scientific-algorithm-foundations.md).
4. [Archived prototype and reproduction instructions](../research/experiments/2026-10-14-nap-aware-forecast/README.md).

Do not repeat the completed literature survey or describe the prototype as a production fix. Recheck affected source paths against the actual implementation revision before making changes.

For launch planning, start with the [prelaunch priorities and acceptance criteria](#prelaunch-priorities-and-acceptance-criteria) below. Roger requested that these recommendations be added to the handoff. They are not completed work or automatic authorization to change production behavior.

## Current owner instructions

- Explain work to Roger in plain Chinese.
- Write team-facing deliverables and all GitHub-facing content in English, including added comments, commits, PRs, issues, and agent instructions. This supersedes older repository instructions requiring Chinese.
- GitHub publication requires Roger's explicit authorization for the action. Research or local changes alone do not authorize publishing. This request authorizes publication of this research branch; it does not authorize a merge into `main`, changes to another active branch, or automatic adoption of the proposed algorithms.
- Preserve the active UI work and its owner decisions. This branch does not replace that work.

## Product requirements to preserve

1. **Comfort:** user preferences can influence presentation intensity, wording, and choices under ambiguity. The preference-sensitive display policy must have a declared objective and be evaluated separately from forecast accuracy.
2. **Composable scenes:** body, slope, spirit, and weather should have distinct meanings and update horizons. Coherent combinations should arise from the evidence; avoid a single category forcing every element to match, or artificial randomization of physiological claims.
3. **Scientific credibility:** explain actual algorithms, assumptions, approximations, and engineering decisions. Published foundations, numerical correctness, and real-world effectiveness are separate evidence levels. Do not claim world-leading accuracy, measured biological age, or finite-sample sequential guarantees without supporting results.

## Prelaunch priorities and acceptance criteria

The recommended first-release scope is four focused changes plus two validation activities. Preserve the existing Bayesian state engine and its numerical safeguards while addressing event handling, target definitions, prospective evaluation, and scene semantics. The priority labels below are engineering recommendations, not newly adopted owner rulings or proof of effectiveness.

| ID | Recommended priority | Work | Current status |
|---|---|---|---|
| LP1 | P0: forecast correctness | Integrate completed daytime sleep and post-nap inertia | Implemented (SceneEngine 3.8.0; [preregistration](2026-10-22-lp1-nap-aware-preregistration.md)) and integrated with LP2, LP3 and LP5 on `claude/lanes-integration` (23 October 2026; in `main` since 26 October 2026): completed naps available at issue time move S and restart W (main-wake W₀/τ_W reused, an uncalibrated assumption); with no qualifying nap the forecast is the 3.7.0 one, bitwise. Awaits the Mac round (AppCore path, macOS fingerprints), Roger's adoption of the spec 10.3 draft note, his sign-off on the Methods sentence changed at integration ("any nap the app has recorded since you woke"; preregistration addendum A8), and the field check in `field-validation.md` §56 |
| LP2 | P0: learning-data correctness | Separate energy, feeling/mood, and session-satisfaction labels | Implemented (22 October 2026, SceneEngine 3.7.0) and integrated on `claude/lanes-integration` (23 October 2026; in `main` since 26 October 2026): typed `ForecastLabel.outcome`, energy-only calibration and scorecard, legacy recovery, pre-3.7.0 scorecards hidden; awaits Roger's Mac round and merge approval. Open owner decisions: it changes R-P7-32's label set (the R-P7-F5 per-check-in overwrite is kept), and personal parameters calibrated before 3.7.0 from mixed labels are kept rather than reset |
| LP3 | P0: evaluation foundation | Persist forecasts when issued, before the future outcome | Implemented ([pilot preregistration](2026-10-22-lp3-issued-forecast-evaluation.md)) and integrated on `claude/lanes-integration` (23 October 2026; in `main` since 26 October 2026): an immutable `issuedForecast` event per 30-minute slot and cycle (+60 min band, parameters, SceneEngine version, compact inputs including the daytime sleep the forecast used under LP1's rule), an evaluator against explicit energy answers, and lr-inspect section 6d. No comparison has been run; awaits the Mac round, a later preregistered confirmatory rule, and shadow records for F1–F3 |
| LP4 | P1: first-release scene requirement | Give slope and spirit distinct state inputs | Currently coupled through `effectiveStatusTier`; design proposed in [LP4 scene-axes design](2026-10-22-lp4-scene-axes-design.md) (22 October 2026, awaiting Roger's decisions LP4-D1–D16); implementation pending |
| LP5 | Prelaunch integration verification | Check existing quality/freshness/fallback rules through the complete output path | Audit on the `77d408c` baseline ([LP5 audit](../research/2026-10-22-lp5-quality-freshness-audit.md), gaps G1–G10), integrated on `claude/lanes-integration` (23 October 2026; in `main` since 26 October 2026): G7 fixed (charts only); G5 closed for evaluation by LP3's issued-forecast record; the other gaps documented and awaiting decisions or the Mac. The re-run on an integrated head that includes LP4 is still pending |
| LP6 | Bounded trial | Compare calibration with fewer personal parameters, initially in shadow | Protocol drafted in [LP6 calibration trial protocol](2026-10-22-lp6-calibration-trial-protocol.md) (22 October 2026, preregistration-ready once Roger accepts LP6-Q1–Q12; needs LP2 and LP3 first). LP2 and LP3 are integrated on `claude/lanes-integration`, but LP3's record keeps compact inputs, not the full issue-time `ForecastInputs`, F0-fixed band and shadow block the protocol's §11 requires (see its integration note), so that prerequisite is still open; promotion requires prospective evidence |

If the release schedule is tight, prioritize **LP1-LP3, then LP4**. Perform LP5 against the resulting integration. LP6 can remain a comparison experiment while first-release behavior uses stable, conservative parameters. A full ordinal model, multi-sensor residual, and nonlinear residual model can follow the new data foundation; they need not all be implemented before launch.

### LP1: complete daytime-sleep event handling

Propagate the sleep homeostat through observed daytime sleep, then account for a declared post-nap inertia model. Use availability time as well as sleep start/end time. A record imported later must not retroactively improve a previously issued forecast.

Acceptance criteria:

- A completed, available daytime nap affects subsequent predictions through sleep pressure and the declared inertia behavior.
- A nap may produce transient post-wake sluggishness; do not require every nap to improve predicted energy immediately. The prototype's inertia constants remain assumptions requiring calibration.
- With no newly known daytime sleep, preserve the established path unless an intentional, versioned change is documented.
- Overlapping/duplicate records are canonicalized. Test delayed imports, out-of-order updates, cross-midnight sleep, shift work, timezone changes, and missing records through the real app data path.
- Run appropriate engine/integration checks and follow output-versioning requirements. The archived 1,201 structural checks are starting evidence, not completion of these acceptance criteria.

### LP2: give each learning label a clear meaning

Use explicit target/source metadata for energy, feeling/mood, and session satisfaction. Continue using session satisfaction where it is the intended personal-experiment outcome; do not silently treat it as a future-energy label. Remove the `energy ?? feel` fallback from the new explicit energy-training path.

Acceptance criteria:

- The energy predictor learns from responses to the declared energy question; other outcomes remain separately identifiable.
- Preserve existing records and additive decoding compatibility. Recover label meaning from retained source records where possible; mark unrecoverable legacy meaning explicitly instead of guessing or relabeling it as energy.
- Verify the label-writing and label-reading paths, not only the new type declaration. Tests include energy missing, both answers present, session-only ratings, and old event payloads.

### LP3: save an actual prediction of a future outcome

Persist an issued-forecast record with issue time, target time/horizon, the declared outcome, prediction, model/parameter version, and the inputs available at issue time. An immutable issued category is sufficient to evaluate a categorical first-release model; add probability distributions when the model produces them rather than fabricating them for an existing deterministic output.

Acceptance criteria:

- A forecast issued earlier can be matched to a later explicit energy response using a predeclared matching rule.
- Score the saved prediction rather than reconstructing it using information that arrived afterward. Later imports and parameter updates do not overwrite the original prediction.
- Track unmatched/missing outcomes and prevent one response from being counted as many independent results.
- Compare against clock time, a personal frequency baseline, and strictly earlier energy persistence. Use ordinal error for categorical outputs and proper probability scores/calibration when distributions are available.
- Treat the proposed +60-minute horizon and +/-15-minute response window as pilot choices to lock before comparison, not validated universal defaults.

The prelaunch requirement is a reliable recording/evaluation path. A large completed outcome study is not implied by building that path; continue accumulating prospective evidence after launch.

### LP4: separate slope and current spirit

Use daily readiness for slope and a separately defined current-energy source for spirit. Retain chronic body interpretation and future-energy weather as separate quantities with their own update horizons. This enables coherent combinations such as a demanding morning state with improved spirit after a nap and a fresh energy report.

Acceptance criteria:

- Slope and spirit can differ because their evidence and meanings differ, not because of random reassignment.
- Define source, observation time, freshness/expiry policy, and missing-data behavior for current energy. One rating must not silently remain the current state all day.
- When current energy is unknown, use an explicitly unknown/neutral presentation rather than asserting a measured energy state.
- Verify composition and snapshot/widget behavior for mixed states, expired reports, and missing axes. Preserve genuine relationships between axes; equal frequency of all Cartesian combinations is not a requirement.

### LP5: verify quality and freshness end to end

Longroad already has data-quality and degradation rules. Check that they remain effective from source ingestion through algorithm output, saved snapshot, and widget/app rendering. This is an integration verification task; no new defect in every listed path is asserted.

Acceptance scenarios include no watch wear, missing sleep, missing sensors, late records, source changes, timezone changes, and stale snapshots. Check each axis independently where appropriate: a missing current-energy response does not erase valid chronic information. Keep sensor/source identity explicit, including SDNN versus RMSSD. Confirm that unavailable measurements and old values are not presented as fresh observations.

### LP6: trial a smaller personal-calibration problem

Retain stable first-release defaults while testing whether limited adaptation predicts later energy better. Initially consider one personal offset with the other parameters fixed; only introduce additional parameters when varied prospective outcomes support them. Any reference parameters, regularization strength, and promotion rule require a declared basis.

Acceptance criteria for promoting an adaptive candidate:

- Candidate predictions run in shadow against the same later outcomes as the baseline, without changing the display during the prediction-only comparison.
- Development/selection data and the final evaluation period remain separate. A better fit to the existing calibration window alone is not evidence of better forecasting.
- Report predictive error, uncertainty/calibration where available, stability, and fallback behavior. Add wearable residuals only after demonstrating incremental benefit over the simpler model.
- Do not introduce an arbitrary label-count release threshold or describe the literature's physiological constants as a validated prior for Longroad's five-point energy scale.

First-release advice: keep the stable state engine, correct event/label handling, establish prospective measurement, and make the scene axes meaningful. More complex adaptation should earn promotion through the resulting evidence.

## Recommended algorithm stack

Retain the existing robust discount DLM and established numerical safeguards. Develop the energy forecast incrementally:

| Candidate | Contents | Status |
|---|---|---|
| F0 | Exact existing forecast/calibration | Production comparator |
| F1 | Event-aware sleep/circadian trajectory with daytime sleep and post-nap inertia | Local structural prototype; its daytime-sleep and post-nap-inertia part is implemented in production as LP1 (SceneEngine 3.8.0, in `main` since 26 October 2026), so once merged the production comparator F0 includes it |
| F2 | F1 plus typed energy outcomes and prior-constrained ordinal personal calibration | Recommended first adaptive candidate; not implemented |
| F3 | F2 plus a small, regularized wearable/context residual | Conditional challenger; not implemented |
| F4 | Mechanistic features plus a nonlinear learned residual | Later research candidate requiring an adequate outcome cohort |

The ordinal proposal is `P(Y <= k) = logistic(c_k - eta)`, with `eta = alpha_i - beta_i R(t+h) + gamma' x`. Keep cutpoints ordered and the model identifiable. Initially adapt very few personal parameters with a defensible prior; do not assume the literature supplies a calibrated pooled model for Longroad's five-point energy scale.

A Gaussian-prior MAP estimate corresponds to minimizing negative log likelihood plus a penalty toward reference parameters. The statistical formulation is established; the particular feature set, priors, and combined Longroad model require prospective evaluation.

For composition, represent chronic body interpretation, daily readiness, current energy, and future energy separately. They may be correlated. A proposed display loss combines semantic fidelity, user comfort, and repetition over the set of meaningful renderings; the weights have not been validated.

## Findings that implementation should address

- `TwoProcessModel.homeostaticAtWake` clips episodes at the main wake anchor; the current post-wake trajectory does not react to a completed daytime nap. F1 demonstrates one possible structural extension. (Addressed by LP1, SceneEngine 3.8.0, integrated on `claude/lanes-integration` on 23 October 2026: completed naps available at issue time propagate S and restart W.)
- `FeelCheckInRules.forecastLabelValue` uses `energy ?? feel`; session ratings also enter calibration. A future-energy model needs an explicit outcome instead of silently mixing feeling, session satisfaction, and energy. (Addressed by the LP2 lane, 22 October 2026: the function is removed, labels declare an outcome, and only `.energy` labels calibrate and score the forecast.)
- Historical-parameter scorecards do not establish a prediction issued before its future outcome. Persist issue time, target time, model/parameter version, input availability, and the issued prediction (including a distribution when the model produces one). (Addressed by LP3, integrated on `claude/lanes-integration` on 23 October 2026: each record stores issue and target time, SceneEngine version, parameters, the issued band and a compact input summary read at issue time, including the daytime sleep available then; the current model gives no distribution, so none is stored.)
- `SceneComposer` derives slope and spirit from the same `effectiveStatusTier`. Independent meanings require new inputs and mapping contracts, not merely more artwork.
- Qn scaling, block-bootstrap calibration, and long-term HAC/GLS methods are not automatically production methods because their code exists. The research documents name the actual production selectors and previously rejected candidates.

## Completed local verification

The Swift prototype was run on macOS using unchanged SceneEngine/VitalsCore source at the reviewed baseline. **1,201 structural scenario checks passed**, including 1,158 no-nap component comparisons, two issue-time availability checks, one interval-order/duplicate check, and 40 checks across 20 nap scenarios. The experiment directory includes source hashes, the original nap-invariance diagnostic, the prototype, and its JSON output.

These are synthetic structural checks, not real-person forecast accuracy. Nap inertia reuses current constants as an explicit research assumption. The prototype is not linked into the app and does not include ordinal fitting, a sensor residual, storage changes, or scene-axis decoupling.

Historical replay tables were reviewed rather than rerun. They show why higher apparent detection does not by itself justify adopting more complex methods. The research report records version and synthetic-population limitations.

## Next engineering work

1. Implement the authorized subset of LP1-LP3: observed daytime sleep, typed learning targets, and immutable issued forecasts. Use the acceptance criteria above to determine completion.
2. Address LP4's separate current-energy input and expiry policy, then verify LP5 across ingestion, algorithm output, snapshots, and rendering.
3. Use LP6 to compare an identifiable, constrained F2 mapping against F0/F1 and simple baselines on later days and held-out users. Begin with fewer personal parameters and retain stable defaults while the comparison is unresolved.
4. For probabilistic candidates, use ranked probability score as the primary metric, with calibration, ordinal error, and low-energy decision metrics as supporting measures. Use participant/block-level uncertainty and record missing outcomes.
5. Add F3 sensor residual blocks only if they improve over F2 under source/quality stratification and ablation. Keep F4 as later research until an adequate outcome dataset supports comparison.
6. Evaluate comfort and scene interpretation separately. An experimental display can influence subsequent ratings, so collect or model prediction exposure and avoid treating those ratings as unaffected labels.

Before parameter comparisons that trigger notifications, follow the existing preregistration requirements. Use Roger's latest instructions to determine implementation scope; research publication alone does not grant implementation or merge approval. Do not request approval again for an action already authorized. Existing versioning, compatibility, privacy, no-third-party-dependency, and release-validation rules remain applicable.

## What has not been established

- A real-world accuracy winner among F1-F4.
- A calibrated population prior for Longroad's explicit energy rating.
- The best personal sample threshold, uncertainty threshold, display loss, or comfort/diversity weight.
- Accurate inference for every sleep schedule, sensor source, or user group.
- Any disease-prediction capability or clinical validation.

The branch is ready for technical review and implementation planning. It is not an automatic change to the product specification.
