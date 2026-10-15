# Longroad: Scientific Algorithm Foundations

Scientific research brief · 14 October 2026

Source revision: `6e8b368fa853a0823f0fea3c063c356f809edb60`. This brief distinguishes algorithms selected by the current production configuration, implemented research candidates, and proposed upgrades. Production configuration means the checked source selects that method; it does not establish adoption, clinical validation, or superiority in a deployed product.

The strongest technical account of Longroad is a combination of Bayesian dynamic estimation, serial-dependence-aware change detection, and randomized personal experimentation. Sleep physiology supplies a mechanistic forecasting foundation. Epidemiological risk conversion supplies an interpretation layer. These are different scientific jobs with different validation requirements.

## 1. Bayesian dynamic estimation with uncertainty

**Current implementation:** discount dynamic linear models (DLMs), with feature-specific state blocks and observation handling.

The underlying state-space structure is:

\[
y_t=F_t^T\theta_t+\epsilon_t,\qquad
\theta_t=G_t\theta_{t-1}+\omega_t.
\]

The filter forecasts an unobserved physiological level, trend, and relevant regression components, rather than treating every observation as a direct reading of the person's stable state. Its one-step prior and forecast are:

\[
a_t=G_tm_{t-1},\quad
R_t=D_t(G_tC_{t-1}G_t^T)D_t,\quad
f_t=F_t^Ta_t,\quad Q_t=F_t^TR_tF_t+V_t.
\]

Each block's discount contributes `δ⁻¹ᐟ²` to `D`. Different blocks can therefore adapt at different rates. Observation variance is learned online using a discounted conjugate variance update; the implementation uses Student-t predictive distributions.

**Foundation:** West and Harrison, *Bayesian Forecasting and Dynamic Models*, second edition (1997). The code explicitly attributes unknown observation variance to §4.6 and block discounting to §6.3. The publisher confirms the book and edition; those section-level attributions were checked in the implementation, rather than independently verified against subscription-only chapter text. [Publisher](https://link.springer.com/book/10.1007/b98971).

**Engineering content worth explaining:**

- A missing physiological observation executes prediction without an observation update: the state advances and uncertainty changes; it is not silently replaced by a measured normal value.
- Missing regressors add moment-based uncertainty of the form `Var(x_j) × (a_j² + R_jj)`. This accounts for an uncertain input instead of treating an estimated input as exact. It is not a claim that the complete product-distribution likelihood is analytically Gaussian.
- Unusual observations receive a Student-t-inspired weight `w = (ν + 1)/(ν + z²)` and a clipped residual. The actual `z` used for the weight is clipped. This is a one-step robust approximation with bounded influence, not an exact posterior under a fully specified heavy-tailed generative model.
- Selective updates use the full Joseph covariance formula, including cross-block terms. This is essential when freezing baseline components while allowing regression components to update:

\[
C_t=(I-KF^T)R_t(I-KF^T)^T+KVK^T.
\]

The restricted-gain branch uses its corresponding restricted observation vector. Merely replacing a smaller covariance submatrix while retaining every old cross-covariance can invalidate the state. Existing tests compare all entries against an independent NumPy calculation and check numerical behavior over repeated updates.

These are credible implementation strengths: explicitly modeled uncertainty, bounded observation influence, and consistent covariance updates under partial learning. The classical DLM itself is prior art.

**Code:** [DiscountDLM](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/Sources/ModelEngine/Filter/DiscountDLM.swift#L3), [independent Joseph reference test](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/Tests/ModelEngineTests/RegressionOnlyJosephTests.swift#L158).

## 2. Personal robust baselines and calibrated sequential detection

**Current production selection:** lagged median/MAD baselines and a one-sided resting-heart-rate CUSUM, with unit-marginal-variance AR(1) calibration.

A simplified standardized deviation is:

\[
z_t=\frac{x_t-\operatorname{median}(x_{t-21:t-7})}
{\max(1.4826\operatorname{MAD},\text{channel floor})}.
\]

The actual implementation also contains eligibility, context, cycle, and channel-specific handling. Lagging the baseline helps prevent the latest potentially abnormal nights from immediately becoming the new comparison standard. Median/MAD reduces sensitivity to contaminated observations.

The cumulative detector is:

\[
U_t=\max(0,U_{t-1}+z_t-k),\qquad k=0.5.
\]

The production detection path adds confirmation and supporting-channel rules; this equation describes the accumulator, not the entire final decision.

**Foundation:** Page's original CUSUM work, *Continuous Inspection Schemes* (1954). [Original publication](https://doi.org/10.1093/biomet/41.1-2.100). Alwan and Roberts (1988) explain why ordinary control charts can be misleading when observations are autocorrelated; their method is relevant prior art, not an assertion that Longroad implements their exact procedure. [Original publication](https://www.tandfonline.com/doi/abs/10.1080/07350015.1988.10509640).

Longroad estimates first-order dependence from personal residuals and simulates:

\[
x_t=\phi x_{t-1}+\sqrt{1-\phi^2}\,\varepsilon_t,
\quad\varepsilon_t\sim N(0,1).
\]

A deterministic Monte Carlo search calibrates the threshold using 10,000 paths, a 480-day simulation horizon, and an average in-control run-length target of approximately 120 days. That target describes the simulated CUSUM calibration under its assumptions. It is not a measured real-world false-alarm interval for the full product, which adds confirmation, exclusions, missingness, and other decision rules.

**Important configuration distinction:** `AcuteTuning.production = a3Adopted` inherits `mad15`, the spliced Yule–Walker estimator, and `unitVarianceAR1`. Qn scaling, empirical-variance AR(1), adjacent-calendar-pair dependence estimation, and stationary block bootstrap are available candidate components. They must not be listed as current production methods merely because their implementations exist. Qn's theory comes from Rousseeuw and Croux (1993). [Authors' paper](https://wis.kuleuven.be/stat/robust/papers/publications-1993/rousseeuwcroux-alternativestomedianad-jasa-1993.pdf).

**Main validation gap:** discarded or missing nights are spliced before production dependence estimation. Calendar-aware estimation, non-Gaussian tails, changing residual variance, and the complete downstream alarm policy need separate evaluation. A calibrated parametric simulation is a strong engineering step, with model-dependent limits.

**Code:** [baseline implementation](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/Sources/ModelEngine/Baseline/RobustBaseline.swift#L50), [production defaults](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/Sources/ModelEngine/Acute/AcuteTuning.swift#L107), [production selection](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/Sources/ModelEngine/Acute/AcuteTuning.swift#L144), [AR calibration](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/Sources/ModelEngine/Acute/ARCalibrator.swift#L3).

## 3. Long-term changes must exceed uncertainty and practical thresholds

**Current production selection:** DLM slope-posterior inference for an eight-week cumulative change.

For estimated daily slope `β̂`:

\[
\widehat\Delta=56\widehat\beta,\qquad
\operatorname{Var}(\widehat\Delta)=56^2\operatorname{Var}(\widehat\beta).
\]

Findings pass an observation-count requirement, a configured Student-t credible-interval requirement, and the configured magnitude gate. The default magnitude gate requires:

\[
|\widehat\Delta|>\max(\mathrm{MDC}_{95,week},\mathrm{MCID}).
\]

This distinguishes a change larger than measurement error from a change large enough to matter. De Vet et al. (2006) provide the conceptual distinction between minimally detectable and minimally important changes; their questionnaire study does not establish Longroad's wearable-specific thresholds. [Original paper](https://pmc.ncbi.nlm.nih.gov/articles/PMC1560110/).

The formula converting single-measurement error to weekly error includes a square-root sample-count reduction. Its appropriateness depends on dependence and measurement conditions; it should be tested rather than treated as a universal clinical guarantee. The posterior is also conditional on the filter model and its robust approximation.

HAC OLS and Prais–Winsten AR(1) GLS exist as long-term research candidates. The production configuration explicitly selects `dlmPosterior`, with year-over-year inference disabled. Newey–West is used in the personal-experiment analyzer discussed below, which is a separate path.

**Code:** [change test](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/Sources/ModelEngine/LongTerm/LongTermChangeTest.swift#L3), [production inference configuration](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/Sources/ModelEngine/LongTerm/LongTermInference.swift#L25).

## 4. Mechanistic sleep-pressure and circadian forecasting

**Current implementation:** a two-process-inspired fatigue-resistance trajectory extended with sleep inertia, exercise recovery, and sleep debt:

\[
R(t)=S(t)+C(t)+W(t)+E(t)+\kappa D.
\]

The homeostatic component rises while awake and decays during sleep:

\[
S_{awake}(t)=1-(1-S_0)e^{-t/\tau_r},\qquad
S_{sleep}(t)=S_0e^{-t/\tau_d}.
\]

The circadian component combines 24-hour and 12-hour harmonics. Initial rise/decay constants are 18.2 and 4.2 hours. The foundational S/C distinction comes from Borbély (1982); Achermann et al. (1993) provide quantitative sleep-homeostasis modeling based on EEG slow-wave activity. [Original Borbély paper record](https://pubmed.ncbi.nlm.nih.gov/7185792/), [Achermann et al., original publication](https://www.sciencedirect.com/science/article/pii/0361923093900165).

This permits a trajectory to distinguish sleep history from time of day. It does not validate every value of Longroad's total `R(t)` as subjective energy or objective task performance. The added terms, circadian phase rules, weather thresholds, and their integration are project-specific adaptations.

Personal adaptation currently maximizes Spearman rank correlation between self-ratings and negative weather category using a local parameter grid. It is not Bayesian posterior learning of sleep-model parameters and does not produce calibrated outcome probabilities. Weather here is a visual fatigue forecast, not a meteorological forecast.

The prior source-executed audit also found that a completed daytime nap does not update the same day's post-wake trajectory. That is a specific integration gap to fix before presenting the model as a complete all-day sleep/wake simulator.

**Code:** [mechanistic trajectory](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/Sources/SceneEngine/TwoProcessModel.swift#L3), [actual calibration objective](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/Sources/SceneEngine/ForecastCalibrator.swift#L3). The earlier source-only diagnostic is included in `experiments/2026-10-14-nap-aware-forecast/controlled-nap-response.json`.

## 5. Randomized personal experiments and centered causal estimation

**Current implementation and production wiring:** micro-randomization of walking duration and reading interval, recorded assignment probabilities, centered regression, day-aggregated HAC covariance, and sequential display gates.

The simplified two-factor model is:

\[
Y_t=g(H_t)^T\alpha+(A_{w,t}-p_{w,t})\beta_w
+(A_{i,t}-p_{i,t})\beta_i
+(A_{w,t}-p_{w,t})(A_{i,t}-p_{i,t})\beta_{wi}+\epsilon_t.
\]

During randomized exploration the factors use fixed probability 0.5. Assignments are deterministic given the installation seed and experiment-unit identity, making them reproducible for audit. When lifecycle decisions fix a factor, its subsequent deterministic observations do not masquerade as newly randomized evidence in the treatment column. The experiment path logs units before returning a randomized plan; failure to save the units falls back to an unrandomized rhythm.

**Foundation:** Boruvka et al., *Assessing Time-Varying Causal Effect Moderation in Mobile Health*, JASA (2018 issue; published online 2017). Their centered/weighted estimation framework motivates the centered treatment terms. With the fixed matching assignment probabilities used here, the relevant weighting simplifies. [Original paper](https://pmc.ncbi.nlm.nih.gov/articles/PMC6241330/).

Centering exploits `E[A_t − p_t | H_t] = 0` under the randomization design. Under the relevant identification, missing-outcome, and model conditions, this supports estimating an intervention effect rather than a simple association between chosen behavior and feeling better. It does not resolve informative outcome missingness or establish every secondary, distal, or moderator interpretation automatically.

The covariance estimator aggregates scores within calendar day before applying Bartlett-weighted Newey–West terms over seven calendar-day lags:

\[
V=(X^TX)^{-1}\Omega(X^TX)^{-1}.
\]

Same-day observations are therefore not simply counted as independent days. **Foundation:** Newey and West (1987), with the authors' original working-paper version available through NBER. [Original work](https://www.nber.org/papers/t0055).

The sequential interval multiplier follows an asymptotic normal-mixture confidence-sequence construction:

\[
m(n)=\sqrt{\left(1+\frac1{n\rho^2}\right)
\left[2\log(1/\alpha)+\log(1+n\rho^2)\right]}.
\]

Its theory is related to Waudby-Smith et al., *Time-uniform central limit theory and asymptotic confidence sequences* (Annals of Statistics, 2024), with boundary tuning attributed in code to Howard et al. [Authors' paper](https://arxiv.org/abs/2103.06476).

**Precise claim boundary:** Longroad plugs HAC coefficient standard errors and factor-specific counts into this multiplier. The paper supplies asymptotic theory, not a turnkey finite-sample theorem for that exact correlated single-person regression, eligibility filtering, and lifecycle policy. Call the implementation an *asymptotic sequential interval with simulation-tested display gates*. A universal finite-sample 95% anytime-valid claim is not established by the checked code.

Production display gates require at least 60 informative factor units and 56 observed days, with additional attrition and lifecycle handling. Existing simulation-test comments document why the day-count gate was added: early HAC uncertainty was underestimated in the simulator. Those recorded simulation results were not independently rerun in this research pass. This is a useful engineering example of empirical validation refining a theoretical method.

**Code:** [centered analyzer](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/Sources/Experiment/ExperimentAnalyzer.swift#L3), [calendar-day HAC](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/Sources/Experiment/DayClusteredHAC.swift#L3), [sequential multiplier](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/Sources/Experiment/ConfidenceSequence.swift#L3), [production wiring](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/Sources/AppCore/Experiment/ExperimentWiring.swift#L19), [simulation-test design](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/Tests/ExperimentTests/ConfidenceSequenceSimulationTests.swift#L6).

## 6. Epidemiological risk-equivalent age interpretation

**Current implementation:** a weighted, shrunk, bounded conversion of cohort-associated risk differences to an age-equivalent offset. Under a Gompertz-style hazard approximation:

\[
h(a)\propto e^{ba}\quad\Rightarrow\quad
\Delta a=\frac{\log(HR)}b.
\]

The algebra follows by equating a multiplicative hazard ratio to an age shift. Longroad combines component contributions with its own weights, retention factors, age-dependent shrinkage, and bounds; sleep regularity uses a piecewise log-risk dose curve.

Spiegelhalter's 2012 work is the implementation's cited risk-communication reference. [Original publication](https://www.bmj.com/content/345/bmj.e8223). This is a rationale for communicating chronic risk, not validation of a combined wearable estimate as measured biological age. Component associations do not establish that a weighted sum is a jointly calibrated survival model.

The appropriate technical name is **risk-equivalent age difference**. Higher-level code descriptions of the reference population also need care: HUNT VO₂ values are implemented as arithmetic means, and not every metric has a fully age-specific population reference.

**Code:** [formula and component contributions](https://github.com/Roger1of1/Longroad/blob/6e8b368fa853a0823f0fea3c063c356f809edb60/Sources/AgeEngine/BaselineAgeCalculator.swift#L3).

## 7. Where the engineering contribution can be strongest

The scientific contribution worth developing is the behavior of the integrated system under realistic longitudinal data:

1. **Context-aware learning with mathematically consistent uncertainty.** Show how training, travel, device changes, unusual observations, and missing covariates affect learning, without corrupting cross-block covariance. Report ablations and numerical invariants.
2. **Personalized detection with measured operating characteristics.** Report false alarms and detection delay for the complete decision path under dependence, gaps, variance drift, and contamination. A simulation target for one accumulator is only one part of this evidence.
3. **A causal personalization loop.** Make recorded random assignment, outcome attribution, clustered uncertainty, attrition diagnostics, and decision gates inspectable. Evaluate whether conclusions remain reliable under the way users actually start, stop, and rate sessions.
4. **Different time scales with composable scene semantics.** Model chronic body interpretation, daily readiness, current reported energy, and future predicted energy as distinct quantities. Preserve real relationships between them while removing accidental identity constraints from their display.

The fourth item is partly an upgrade proposal. Current slope and spirit both derive from `effectiveStatusTier`, so fully separated scene axes should not be described as already implemented. A factorized state representation does not assert statistical independence or imply that every Cartesian combination is equally plausible.

For comfort and variety, a proposed display decision can minimize a declared loss over semantically valid renderings:

\[
v_t^*=\arg\min_{v\in\mathcal V(z_t)}
\{L_{meaning}(v,z_t)+\lambda L_{comfort}(v,u)
+\gamma L_{repetition}(v,v_{t-1:t-k})\}.
\]

Here `z_t` is the estimated state, `u` contains user preferences, and `V(z_t)` restricts choices to renderings with a defensible meaning. This is a proposed decision-theoretic formulation, not a published or implemented Longroad algorithm. Its practical value is making the two product requirements explicit and testable. Weights and acceptable meaning loss require user studies; diversity penalties cannot establish the existence of an unsupported physiological combination.

## 8. Evidence needed for a leading-performance claim

| Technical claim | Required comparison and endpoint |
|---|---|
| Dynamic estimation is more reliable | Compare against rolling mean, EWMA, and simpler state-space models on chronological held-out data; measure prediction error, interval coverage, and uncertainty behavior during gaps |
| Change detection is better calibrated | Compare against fixed thresholds and unadjusted CUSUM; report full-policy false alarms per person-time and event detection delay, including changing variance and calendar gaps |
| Fatigue forecasting is personalized | Save the forecast before the outcome, freeze its evaluation horizon, and compare against time-of-day and sleep-duration baselines; use prospective outcome error and calibration when probabilities are available |
| Personal intervention conclusions are reliable | Evaluate repeated monitoring, correlated outcomes, informative attrition, changing effects, and two-factor multiplicity; report both false conclusions and detection power |
| Scene composition is comfortable and expressive | Measure semantic accuracy, repeated-combination frequency, comfort, and interpretation across users; keep this endpoint distinct from physiological prediction accuracy |

Published theories support method choice. Numerical references and replay tests support implementation correctness. Prospective user evidence and explicit baselines support performance claims. The current review establishes the first two forms of groundwork where described; it does not establish world-leading comparative performance or the originality of a new statistical estimator.

## Suggested technical description

> Longroad combines Bayesian dynamic state estimation, robust personal baselines, autocorrelation-calibrated sequential detection, mechanistic sleep-pressure forecasting, and micro-randomized personal experiments. Its engineering focus is explicit uncertainty, reproducible decisions, and context-aware learning across physiological time scales.

Use this as a research draft, with the production/candidate distinctions above. A research paper should center on one measurable new contribution and its validation, rather than present the entire stack of established methods as a newly invented algorithm.

## Verification scope

This pass checked source formulas, production selectors, app wiring, and existing test/reference designs at the revision above, and consulted primary publications or their publisher/author records. Some historical papers were available only through metadata or abstracts; full theorem-level verification was not performed for every cited work. No new numerical test suite or clinical dataset analysis was run in this pass. Earlier scene diagnostics are separate local artifacts. The research was prepared against the pinned revision; publishing this research branch does not change production runtime behavior.
