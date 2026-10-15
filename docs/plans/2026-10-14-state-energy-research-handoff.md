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

## Current owner instructions

- Explain work to Roger in plain Chinese.
- Write team-facing deliverables and all GitHub-facing content in English, including added comments, commits, PRs, issues, and agent instructions. This supersedes older repository instructions requiring Chinese.
- GitHub publication requires Roger's explicit authorization for the action. Research or local changes alone do not authorize publishing. This request authorizes publication of this research branch; it does not authorize a merge into `main`, changes to another active branch, or automatic adoption of the proposed algorithms.
- Preserve the active UI work and its owner decisions. This branch does not replace that work.

## Product requirements to preserve

1. **Comfort:** user preferences can influence presentation intensity, wording, and choices under ambiguity. The preference-sensitive display policy must have a declared objective and be evaluated separately from forecast accuracy.
2. **Composable scenes:** body, slope, spirit, and weather should have distinct meanings and update horizons. Coherent combinations should arise from the evidence; avoid a single category forcing every element to match, or artificial randomization of physiological claims.
3. **Scientific credibility:** explain actual algorithms, assumptions, approximations, and engineering decisions. Published foundations, numerical correctness, and real-world effectiveness are separate evidence levels. Do not claim world-leading accuracy, measured biological age, or finite-sample sequential guarantees without supporting results.

## Recommended algorithm stack

Retain the existing robust discount DLM and established numerical safeguards. Develop the energy forecast incrementally:

| Candidate | Contents | Status |
|---|---|---|
| F0 | Exact existing forecast/calibration | Production comparator |
| F1 | Event-aware sleep/circadian trajectory with daytime sleep and post-nap inertia | Local structural prototype only |
| F2 | F1 plus typed energy outcomes and prior-constrained ordinal personal calibration | Recommended first adaptive candidate; not implemented |
| F3 | F2 plus a small, regularized wearable/context residual | Conditional challenger; not implemented |
| F4 | Mechanistic features plus a nonlinear learned residual | Later research candidate requiring an adequate outcome cohort |

The ordinal proposal is `P(Y <= k) = logistic(c_k - eta)`, with `eta = alpha_i - beta_i R(t+h) + gamma' x`. Keep cutpoints ordered and the model identifiable. Initially adapt very few personal parameters with a defensible prior; do not assume the literature supplies a calibrated pooled model for Longroad's five-point energy scale.

A Gaussian-prior MAP estimate corresponds to minimizing negative log likelihood plus a penalty toward reference parameters. The statistical formulation is established; the particular feature set, priors, and combined Longroad model require prospective evaluation.

For composition, represent chronic body interpretation, daily readiness, current energy, and future energy separately. They may be correlated. A proposed display loss combines semantic fidelity, user comfort, and repetition over the set of meaningful renderings; the weights have not been validated.

## Findings that implementation should address

- `TwoProcessModel.homeostaticAtWake` clips episodes at the main wake anchor; the current post-wake trajectory does not react to a completed daytime nap. F1 demonstrates one possible structural extension.
- `FeelCheckInRules.forecastLabelValue` uses `energy ?? feel`; session ratings also enter calibration. A future-energy model needs an explicit outcome instead of silently mixing feeling, session satisfaction, and energy.
- Historical-parameter scorecards do not establish a prediction issued before its future outcome. Persist issue time, target time, model/parameter version, input availability, and the forecast distribution.
- `SceneComposer` derives slope and spirit from the same `effectiveStatusTier`. Independent meanings require new inputs and mapping contracts, not merely more artwork.
- Qn scaling, block-bootstrap calibration, and long-term HAC/GLS methods are not automatically production methods because their code exists. The research documents name the actual production selectors and previously rejected candidates.

## Completed local verification

The Swift prototype was run on macOS using unchanged SceneEngine/VitalsCore source at the reviewed baseline. **1,201 structural scenario checks passed**, including 1,158 no-nap component comparisons, two issue-time availability checks, one interval-order/duplicate check, and 40 checks across 20 nap scenarios. The experiment directory includes source hashes, the original nap-invariance diagnostic, the prototype, and its JSON output.

These are synthetic structural checks, not real-person forecast accuracy. Nap inertia reuses current constants as an explicit research assumption. The prototype is not linked into the app and does not include ordinal fitting, a sensor residual, storage changes, or scene-axis decoupling.

Historical replay tables were reviewed rather than rerun. They show why higher apparent detection does not by itself justify adopting more complex methods. The research report records version and synthetic-population limitations.

## Next engineering work

1. Define a typed energy outcome and an issued-forecast record. A proposed primary horizon is +60 minutes with a response window of +/-15 minutes; these are pilot choices to lock before examining comparative results.
2. Integrate observed daytime sleep using event availability times, interval canonicalization, a declared main-wake anchor, and a conservative inertia model. Validate source ingestion, missing records, night shifts, and travel separately.
3. Build an identifiable F2 mapping and compare it against F0/F1, clock time, personal category frequency, and strictly earlier energy persistence on later days and held-out users.
4. Use ranked probability score as the primary probabilistic metric, with calibration, ordinal error, and low-energy decision metrics as supporting measures. Use participant/block-level uncertainty and record missing outcomes.
5. Add sensor residual blocks only if F3 improves over F2 under source/quality stratification and ablation. Keep sensor types and unavailable inputs explicit.
6. Evaluate comfort and scene interpretation separately. An experimental display can influence subsequent ratings, so collect or model prediction exposure and avoid treating those ratings as unaffected labels.

Before parameter comparisons that trigger notifications, follow the existing preregistration requirements. Use Roger's latest instructions to determine implementation scope; research publication alone does not grant implementation or merge approval. Do not request approval again for an action already authorized. Existing versioning, compatibility, privacy, no-third-party-dependency, and release-validation rules remain applicable.

## What has not been established

- A real-world accuracy winner among F1-F4.
- A calibrated population prior for Longroad's explicit energy rating.
- The best personal sample threshold, uncertainty threshold, display loss, or comfort/diversity weight.
- Accurate inference for every sleep schedule, sensor source, or user group.
- Any disease-prediction capability or clinical validation.

The branch is ready for technical review and implementation planning. It is not an automatic change to the product specification.
