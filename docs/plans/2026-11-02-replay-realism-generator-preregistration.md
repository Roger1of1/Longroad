# Preregistration (Draft): Realism Variants for the Replay Lab's Synthetic Users (TS-6, G1–G6)

Date: 2 November 2026. Base: `claude/sleepy-meitner-fcf9up` at `a0aadf8d` (ModelEngine 2.19.0, AgeEngine 3.7.0, SceneEngine 3.9.0,
Insights 1.3.0).
Status: **Approved by Roger on 2 November 2026** (see Approval); the text below was written before the approval.
This document was written before any code change, before any synthetic dump of a variant and before any replay. No
number in it comes from a run of a variant: the values marked "expected" are worked out by hand from the TS-6 report's numbers and
the generator's formulas, and the realism gate (section 4) decides.

It follows CLAUDE.md (preregistration: objectives, constraints, candidates and tie rules are committed before any replay; the grid
is not changed after results), CONTRIBUTING.md ("裁定与预注册"; the lab's random stream numbers are append-only), section 6.2 of the
[phase 7 plan](2026-09-25-phase7-algorithms-and-data.md) and the [replay preregistration template](templates/replay-preregistration.md).
Source: research TS-6, [Replay realism](../research/2026-11-01-replay-realism.md) (section 7, G1–G8), approved by Roger on
1 November 2026; on 2 November 2026 Roger asked to keep improving the research recommendations, and a generator change needs his
decision. Model: R-F3's slow-wander run (`HRVWander`, random stream 5, `docs/replay-results.md` section 15), which added realism as
a new null data variant on a new random stream and left every existing scenario as it was.

**In plain words.** TS-6 compared the replay lab's synthetic users with real wearable data and found them too tidy. They miss nights
one at a time, where real people miss them in long runs. Their nightly readings are too smooth and have too few odd nights. Their
weekends differ from their weekdays about twice as much as real people's do. This draft turns six of TS-6's fixes (G1–G6) into new,
separate kinds of synthetic data. Today's synthetic users and every recorded replay number stay exactly as they are. Each new kind
must first show, on summary statistics alone and before any engine sees it, that it looks like the real data within margins written
down here; a kind that cannot is dropped, not tuned further. The engines are then replayed on the kinds that pass. The results (false
alarms, pushes, detection, sleep regularity, LATE labels and the "something's off" budget) are reported beside today's numbers.
Nothing in the engines is changed or chosen from these results: any change they suggest needs its own preregistration. Nothing runs
until Roger approves.

## 1. Objective and why

### 1.1 What TS-6 found

The null population of `ReplayConfiguration.full` (phase 7 population, tuning seeds 20260923–25, 40 users each, 730 to 1,095 nights)
is the background of every false-alarm budget and detection rate in `docs/replay-results.md`. TS-6 measured it against LifeSnaps
(Fitbit Sense; 54 records from 52 people, about 68 nights each) with `tools/replay-realism/realism.py`, the synthetic users cut into
68-night windows so that both sides are scored over the same length (TS-6 section 4). The numbers this draft works from, with the
bootstrap 95 % interval of the real median where TS-6 gives one:

| Area | Statistic | LifeSnaps | Synthetic, WHOOP path | Synthetic, Apple path |
|---|---|---|---|---|
| Wear | Median coverage | 89.6 % | 92.6 % | 77.9 % |
| Wear | People below 80 % coverage | 37 % | 5 % | 54 % |
| Wear | P(missing ∣ previous night missing), pooled | 0.60 | 0.29 | 0.28 |
| Wear | Missing nights in runs of 8 or more | 43 % | 13 % | 0.3 % |
| Wear | Gaps of 8+ / 15+ nights per person-year | 2.3 / 0.7 | 0.35 / 0.22 | 0.02 / 0 |
| Noise | ln RMSSD within-person SD | 0.236 [0.188, 0.258] | 0.180 | 0.214 |
| Tails | Nights beyond 3 robust SD: ln RMSSD / respiratory rate | 2.40 % / 2.53 % | 0.62 % / 0.53 % | 0.62 % / 0.64 % |
| Noise | Skin temperature within-person SD (°C); lag-1 | 0.490 [0.441, 0.533]; 0.23 [0.20, 0.26] | 0.259; 0.50 | 0.358; 0.24 |
| Sleep | Sleep duration within-person SD (min) | 82.6 [76.5, 89.9] | 46.6 | 48.9 |
| Sleep | Sleep onset within-person SD (min) | 73.9 [64.0, 77.7] | 53.3 | 52.9 |
| Sleep | Recorded nights shorter than 3 h, per person (median) | 2.1 % | 0 | 0 |
| Weekly | Weekend − weekday sleep midpoint (min) | +34.1 [28.1, 45.0] | +71.3 | +71.1 |
| Weekly | Weekend − weekday sleep heart rate (bpm); share > 0 | +1.30 [0.27, 1.90]; 71 % | +2.70; 96 % | +2.65; 95 % |
| Spread | Between-person SD of mean sleep onset (min) | 72 | 37 | 37 |

Already close, and to be kept (TS-6 section 7): sleep heart rate's lag-1 autocorrelation (0.30 against 0.35) and tails (2.45 %
against 2.34 %), ln RMSSD's autocorrelation, sleep duration's lack of autocorrelation, the between-person spread of skin temperature,
and the WHOOP path's median coverage.

### 1.2 Where the generator makes these (traced in code)

- **Wear, WHOOP path.** Each night is missed independently with a per-person probability U(0.02, 0.10), doubled on trips
  (`Sources/EngineReplayLab/UserTraits.swift` line 301; `NightDraws.swift` line 193). On top come Poisson(U(1, 6) per year) gaps of
  1–3 nights and, with probability 0.3 per year, one gap of 8–25 nights (`UserTraits.swift` lines 302–303; `LifePlanner.drawGaps`,
  `LifePlanner.swift` lines 268–291). The first 7 nights are always worn (lines 99 and 154). Outside the drawn gaps, a missed night
  makes the next one no more likely, so missing nights rarely come in runs.
- **Wear, Apple path.** A night is worn when one uniform draw from stream 17 is below the person's wear rate U(0.60, 0.97)
  (`AppleReadingModel.swift` lines 32 and 46; `AppleMeasurementParameters.swift` line 14). Nights are independent, so the Apple path
  has almost no long gaps.
- **Nightly noise.** Every nightly residual is a Gaussian AR(1) (`NightDraws.swift` lines 199–217; `LifePlanner.ar1`, lines 159–171):
  ln RMSSD SD U(0.10, 0.20) and φ U(0.2, 0.5), respiratory rate SD U(0.3, 0.55), skin temperature SD U(0.15, 0.30) and φ U(0.3, 0.6)
  (`UserTraits.swift` lines 249–257). A Gaussian puts 0.27 % of values beyond 3 robust SD; the 0.5–0.9 % TS-6 measured comes from
  the known disturbances (drinking, training, late nights, luteal phase) added on top.
- **Sleep.** Onset = habitual onset U(−60, 75) minutes after 23:00 + a weekend delay U(20, 80) on Friday and Saturday nights +
  drinking, late-night and jet-lag delays + noise with SD U(20, 40) (`UserTraits.swift` lines 267–269; `PhysiologyModel.swift`
  lines 68–76). Before a workday, 60 % of a late onset's delay is taken from sleep (the wake time is held), but an early onset does
  not lengthen sleep (lines 78–84). Sleep duration has independent noise with SD U(30, 50) and is clamped to 180–660 minutes
  (`UserTraits.swift` line 271; `PhysiologyModel.swift` lines 80–90); the Apple path clamps again at 180 (`AppleReadingModel.swift`
  line 50).
- **Weekend physiology.** On Friday and Saturday nights the drinking probability is U(2, 4) times the weekday one, with the weekly
  number of drinking nights fixed (`UserTraits.swift` line 291; `NightDraws.swift` lines 139–151). Each night's drinks raise sleep RHR
  by 2.5·n^0.85 bpm and lower ln RMSSD by 0.065·n^0.85 (`PhysiologyModel.swift` lines 210–216); late hours add 1.1 bpm per hour
  (line 115).
- **Between-person spread** of the habitual onset is U(−60, 75), 22:00 to 00:15 (SD 39 minutes).

### 1.3 Why a preregistration, and why new variants

A generator change changes replay output, so it needs a preregistration and Roger's decision (TS-6 section 7; CLAUDE.md). TS-6
names the safe route, which this draft follows: each change becomes a new null data variant drawn from new random streams (R-P7-43),
so every existing scenario stays bit for bit; the engines are measured on it beside production; and only after that does Roger decide
whether a realistic population should become the lab's reference.

The objective is limited to adding realism and reporting what the engines do on it. This preregistration changes no engine, no
budget and no production population, and it contains no rule that changes an engine parameter (section 9). Any engine change the
results motivate needs its own preregistration with fresh seeds.

## 2. Hypotheses (declared before any run)

- **H1 (structural, must hold).** Production and every existing data variant give bitwise the same plans, observations, records and
  engine outputs as before Stage A, on every preset. Each realism variant differs from production only in the quantities section 3
  names for it and in what the model derives from them; its replays differ from production only through those.
- **H2 (expected directions, reported, not required).** From TS-6 section 7:
  - Wear (G1): about three times as many detector resets (more than 14 missing days reset CUSUM, the acute state machine and the
    baseline); later activation of the acute rules (28 scored nights) and the confirmation layer (56 nights) for low-coverage users,
    so fewer active person-years; lower coverage in the Apple tables. With wear forced around injected clusters, as today, detection
    moves little; with real wear (section 7), clusters that follow a gap are detected less often. Red events and pushes per active
    person-year could move either way.
  - Heavier tails (G2): more yellow clusters, more "possible" days (T21's budget of 12 / 13 per confirmation-active person-year was
    set on thin tails and could be exceeded), the R2 secondary-channel gate opening more often on noise; red changes little, because
    the RHR tails already match.
  - ln RMSSD noise (G3): lower power for HRV declines (the long-term ln rMSSD rows); false long-term findings move less, because the
    per-person filters scale to the noise. Not in TS-6: possibly more slope-tier flips.
  - Skin temperature (G4): a weaker luteal signal against the noise and fewer infection confirmations through skin temperature.
  - Sleep (G5): lower and wider SRI; the sleep-irregularity injection detected less often against a noisier background; more nights
    carrying LATE, an R0 context label (the confirmation threshold × 1.5 and no single-night trigger), so sensitivity falls on more
    nights; more "slept under 6 hours" days in the behaviour tables, since late workday nights are now short nights.
  - Weekend drinking (G6): fewer weekend nights with a raised RHR z, so fewer null yellow and red events attributed to alcohol and
    weekends (table F), and a weaker alcohol association in the behaviour layer (section 28's AA table).
  - All together: lower detection, more counts that depend on single-night thresholds in the secondary channels, fewer weekend and
    alcohol attributions. The net effect on red events per active person-year is not predictable from here.

## 3. Variants

### 3.1 Conventions (every variant)

1. A variant is a new case appended to `ReplayScenario.DataVariant`. Production and every existing case compute exactly as today.
2. A variant is the same person as in production: for a given (population seed, user) every production draw is the same, and the
   variant changes only the quantities named below.
   - A changed per-person parameter is the person's own production draw mapped linearly onto the new interval. "U(a, b) → U(c, d)"
     means x' = c + (x − a)·(d − c)/(b − a): the person keeps their rank, and no random number is added.
   - A changed nightly quantity reuses that night's production draws where one exists: the Gaussian innovations of `NightDraws`
     (lines 207–217) and the drinking draws `uDrink` and `zDrinks` (lines 146–147). Stage A keeps these draws in the plan, which
     changes no value.
   - New random numbers come only from the new streams 20–24 (section 3.8). Each takes a fixed number of draws per person and per
     night, whatever the outcome, and only through `nextUnitOpen()` and `nextGaussian()` (`SeededGenerator+Sampling.swift`).
3. A variant changes the person everywhere the lab reads them, not only in the engine's records: behaviour truth and the journal,
   check-ins, daytime heart rate, the SRI's sleep truth and the attribution tables read the variant's plan. Under G6, for example,
   the journal's alcohol answers follow the variant's drinking nights.
4. Each setting has three declared levels: **primary**, **stronger** (further from production) and **weaker**. The primary is
   TS-6's suggestion where TS-6 gave one and a hand budget of the generator's terms keeps it inside the targets; otherwise it is
   derived in the text, and TS-6's value is kept as a fallback level where it fits (G5, section 3.6). Section 4.5 says how one level
   is chosen, before any replay.
5. "Both paths" means the change is to the latent person, whom the WHOOP path reports directly and the Apple path measures through
   `AppleReadingModel`. Changes to Apple's measurement are named separately. The latent person is the same on both paths, as in
   production, so the paired WHOOP–Apple comparison (R-P7-I20) still compares one person with two devices.

### 3.2 G1: wear as a persistent, heterogeneous process (both paths)

Under G1 the WHOOP path's independent nightly misses and drawn gaps, and the Apple path's independent nightly wear draw, are replaced
by the process below. The production draws are still taken, so nothing else moves; their results are not used.

- **Wear class** (stream 20, one uniform per person): an intermittent wearer with probability s, otherwise a steady wearer. TS-6's
  long gaps belong to a minority: all 26 gaps of 8 or more nights sit in 11 of the 54 LifeSnaps records, about 2.4 gaps each, which
  at about 13 nights a gap is about 45 % of a 68-night span.
- **Long gaps** (stream 20; shared by both paths, so a person's long gaps are the same nights on WHOOP and Apple). On a night d ≥ 7
  outside a gap, a gap starts with hazard h = g/(1 − g·E[L]), where g = λ/365.25, λ = 13.5 per year for intermittent wearers and 0.3
  for steady ones, and E[L] = 12.82. This makes λ the realised number of gaps per year: h = 0.0702 and 0.00083. The length is
  L = 8 + X, with X truncated geometric on 0…21 (p = 0.158; P(L ≥ 15) = 0.284), drawn by inverse CDF from one uniform. Gaps stop at
  29 nights (section 3.9).
- **Short misses, WHOOP** (stream 20) on nights outside long gaps: a two-state chain. Its stationary missed share is
  m_s = c·(0.02 + 0.25·u²), where u is the person's production `nightMissProbability` mapped onto [0, 1), so the person keeps their
  rank. P(missed ∣ previous missed) = q_s; P(missed ∣ previous worn) = m_s·(1 − q_s)/(1 − m_s), doubled on trip nights as today. A
  long gap ends in the worn state. The first 7 nights stay worn.
- **Short misses, Apple** (stream 21): the same chain with persistence q_a and stationary unworn share
  m_a = max(0.01, (1 − w − ℓ)/(1 − ℓ)), where w is the person's production wear rate and ℓ the class's expected long-gap share
  (0.474 intermittent, 0.0105 steady). A steady wearer keeps coverage w, so the Apple wear level stays the lab's assumption; an
  intermittent wearer sits near 50 %. The Apple wear level is a question for Roger (section 13).
- Wear stays forced around injected clusters, as today (`InjectedEffect.forcedWornNights`: cluster ±3 nights), except in the
  real-wear variants (section 3.8).
- Draws: stream 20, one per person and three per night (chain, gap start, gap length); stream 21, one per night.

| Setting | Production | Primary | Stronger | Weaker | Judged by (stronger moves it) |
|---|---|---|---|---|---|
| s, share of intermittent wearers | one gap of 8–25 nights per year with probability 0.3 | 0.15 | 0.22 | 0.10 | T1.5 (up) |
| c, scale of the short-miss share | independent misses, U(0.02, 0.10) | 1.0 | 1.3 | 0.75 | T1.1 (down) |
| q_s, WHOOP short-miss persistence | none | 0.35 | 0.45 | 0.25 | T1.3 (up) |
| q_a, Apple short-miss persistence | none | 0.40 | 0.50 | 0.30 | T1a.2 (up) |

Expected at the primary levels: 2.28 gaps of 8+ nights and 0.65 of 15+ per person-year; median coverage about 89 %; about a third of
windows below 80 %; about 18 % of nights missing; P(missing ∣ missing) about 0.61; about 46 % of missing nights in runs of 8+. Apple:
median coverage about 75 %, P(missing ∣ missing) about 0.56.

### 3.3 G2: heavier tails (both paths)

For three channels, each night's Gaussian innovation e becomes e·√((ν − 2)/W), with W = z₁² + … + z_ν² from stream 22: a Student-t
with ν degrees of freedom scaled to unit variance. The SD stays the same and only the tails get heavier, so G2 can be judged apart
from G3 and G4; the sign and base size of each night's innovation are production's. A value is clamped at |e'| ≤ 6.

- ln RMSSD: the HRV-specific part of the innovation (`innovationHRV`); the part shared with RHR stays Gaussian.
- Respiratory rate and skin temperature: their innovations.
- Sleep heart rate stays Gaussian: its tails already match (2.45 % against 2.34 %).
- Apple path: the device noise of respiratory rate (0.8 rpm), ln RMSSD (0.12) and wrist temperature (0.25 °C) is made unit-variance t
  with the same ν as its channel, from stream 23.
- Draws: 24 Gaussians per night on each of streams 22 and 23 (8 per channel, the largest ν among the levels; a smaller ν uses the
  first ν).
- Sleep duration's tail belongs to G5: in LifeSnaps it comes largely from nights under 3 hours, which only G5 produces.

A pure t puts this share beyond 3 robust SD: ν = 3, 4.24 %; ν = 4, 3.01 %; ν = 6, 1.88 %; ν = 8, 1.38 % (Gaussian 0.27 %). The AR(1)
recursion and the other components dilute it, so each primary is heavier than the pure t that would hit the target on its own:
ν = 4 for ln RMSSD and respiratory rate (targets about 2.5 %), ν = 6 for skin temperature (about 1.5 %).

| Channel | Production | Primary ν | Stronger | Weaker | Judged by (stronger moves it) |
|---|---|---|---|---|---|
| ln RMSSD | Gaussian | 4 | 3 | 6 | T2.1 (up) |
| Respiratory rate | Gaussian | 4 | 3 | 6 | T2.2 (up) |
| Skin temperature | Gaussian | 6 | 4 | 8 | T2.3 (up) |

### 3.4 G3: more nightly noise in ln RMSSD (both paths)

`lnRMSSDSD` U(0.10, 0.20) → U(0.13, 0.27) (primary, TS-6); stronger U(0.15, 0.31); weaker U(0.12, 0.24). φ is unchanged. Expected:
the residual's mean square rises from 0.0233 to 0.0416; with about 0.009 from the known disturbances, the within-person SD is about
√0.0506 ≈ 0.225, inside the real interval [0.188, 0.258]. Judged by T3.1 (stronger moves it up), with guard K3 (lag-1).

On the Apple path the same latent change plus the 0.12 device noise gives an expected 0.255, inside the band but near its top. Apple
setting, judged only in the combined Apple variant: the ln RMSSD device noise stays 0.12 (primary, production), and the declared
alternative 0.08 is used only if the Apple column's T3.1 lies above its band.

### 3.5 G4: skin temperature, less persistence and more nightly noise (both paths)

`skinTempSD` U(0.15, 0.30) → U(0.38, 0.56) (primary); stronger U(0.44, 0.64); weaker U(0.32, 0.48). Judged by T4.1 (stronger moves
it up). `skinTempPhi` U(0.3, 0.6) → U(0.10, 0.30) (primary, TS-6); stronger, less persistent, U(0.05, 0.20); weaker U(0.15, 0.40).
Judged by T4.2 (stronger moves it down). The AR(1) series is recomputed from the night's production innovations. The luteal, hot-night,
seasonal and drinking terms are unchanged.

Derivation. In production the residual's mean square is 0.0525 and its lag-1 covariance about 0.024, of a within-person variance of
0.259² = 0.067 at lag-1 0.50; the other components add about 0.015 of variance and 0.010 of lag-1 covariance. To reach 0.490² = 0.240
at lag-1 0.23 the residual needs a mean square near 0.225 and φ near 0.2, which the primary levels give. TS-6's "total SD about
0.45 °C" was approximate; this targets the real 0.490 directly.

Apple setting, judged only in the combined Apple variant. The wrist temperature is the latent value plus a per-person offset plus a
0.25 °C device noise, so the latent change alone is expected to give about 0.55 °C at lag-1 0.18, just outside both bands. The wrist
temperature device noise stays 0.25 (primary, production), and the declared alternative 0.15 (expected about 0.51 °C at lag-1 0.21)
is used only if the Apple column's T4.1 lies above or its T4.2 below its band. This reverses TS-6's "raise the Apple path's noise
moderately", which assumed the latent stayed as it is: the Apple path's 0.358 °C came from a too-clean latent plus device noise, and
raising white device noise alone would bring lag-1 down to about 0.16 by the time the SD reached the bottom of the real interval. It
is a question for Roger (section 13).

### 3.6 G5: sleep, more irregular and less weekly (both paths)

**Why G5 departs from TS-6's recipe.** In LifeSnaps, late nights are short nights. The three within-person SDs (onset 73.9, sleep
duration 82.6, midpoint 59.6 minutes) imply a correlation near −0.6 between a night's onset and its duration, which is what a wake
time held by an alarm gives. In the lab it is near 0: the duration noise is independent of the onset, and before a workday only the
late part of an onset's deviation is taken from sleep; an early onset does not lengthen it (`PhysiologyModel.swift` lines 78–84).
A hand budget of `PhysiologyModel`'s terms, scaled so that it reproduces production's measured values, puts TS-6's literal recipe
(onset noise near 70 minutes, duration noise U(50, 80), weekend delay U(0, 60)) at a midpoint SD near 77 minutes, a weekend midpoint
shift near 57 and a weekend − weekday duration near 25: three targets outside the real intervals. G5 therefore takes most of the
extra duration variability from onset variability with the wake time held on workday nights, and keeps TS-6's values as fallback
levels where they fit.

| Setting (in the order the gate fixes them) | Production | Primary | Stronger | Weaker | Judged by (stronger moves it) |
|---|---|---|---|---|---|
| (e) habitual onset, minutes after 23:00 (between people) | U(−60, 75), 22:00–00:15 | U(−45, 210), 22:15–02:30 | U(−40, 245) | U(−50, 175) | T5.8 (up) |
| (d) short nights: per-person probability per night | none (clamp at 180 min) | U(0, 0.05) | U(0, 0.07) | U(0, 0.03) | T5.3 (up) |
| (b) onset noise SD, min | U(20, 40) | U(45, 80) | U(55, 95) | U(40, 70) | T5.5 (up) |
| (g) share of a workday-eve onset deviation taken from or added to sleep | 0.6, late minutes only | 0.8, late and early minutes | 1.0 | 0.6, late and early minutes | T5.6 (down) |
| (c) sleep-duration noise SD, min | U(30, 50) | U(35, 55) | U(45, 70) | U(30, 50) | T5.1 (up) |
| (f) weekend lie-in (extra sleep on Friday and Saturday nights), min | U(0, 45) | U(0, 30) | U(0, 15) | U(0, 45) | T5.9 (down) |
| (a) weekend onset delay (Friday and Saturday nights), min | U(20, 80) | U(0, 40) | U(0, 20) | U(0, 60) (TS-6) | T5.7 (down) |

- (g) is the one structural change: under G5 an early onset before a workday lengthens sleep by the same share that a late one
  shortens it, as a fixed alarm would. On other nights the share stays 0.15, applied both ways. The sleep-irregularity injection
  still shifts the whole sleep period (onset and wake together), as today.
- (d) draws from stream 24: one uniform per person (the probability) and two per night (whether the night is short, and its length).
  A short night's total sleep is U(60, 180) minutes; its onset is unchanged and the wake time moves earlier. Under G5 the lower clamp
  becomes 60 minutes, in `PhysiologyModel` and in `AppleReadingModel`. Stage A checks that the lab's WHOOP and Apple record
  assemblers keep such a night as the main sleep, as production's would.
- (f) is not in TS-6. A smaller weekend delay takes less sleep from weekend nights and, with G6, fewer weekend drinks do too
  (8 minutes per drink), which by the budget would push the weekend − weekday duration difference to about 18.5 minutes, the top of
  the real interval (production 15.7, real +10.3 [−5.5, 18.5]). A smaller lie-in keeps it near the real value.
- (e) is a between-person change. TS-6 put it in G5, and it gives the later chronotypes that LifeSnaps shows (P90 midpoint 05:48;
  U(−45, 210) gives about 05:40). Whether it stays in G5 is a question for Roger (section 13).
- Expected at the primary levels, from the same scaled budget: onset SD about 71 minutes; sleep-duration SD about 69 on nights of
  3 hours or more and about 86 on all nights; midpoint SD about 61; weekend midpoint shift about 39 (about 34 with G6); weekend −
  weekday duration about 7 (about 11 with G6); weekend onset shift about 33 (about 28 with G6; real +29.4). TS-6's duration noise
  U(50, 80) would put the duration SD on nights of 3 hours or more near 86, above its band, and is not a level; TS-6's weekend delay
  U(0, 60) is (a)'s weaker level (expected weekend midpoint about 48). More onset noise also feeds the late-hours terms of RHR and
  ln RMSSD (1.1 bpm and −0.03 per hour), which raises sleep heart rate's SD a little, towards the real value.

### 3.7 G6: weaker weekend drinking (both paths)

`weekendDrinkingMultiplier` U(2, 4) → U(1.2, 2.5) (primary, TS-6); stronger U(1.0, 1.8); weaker U(1.5, 3.0). Judged by T6.1 (stronger
moves it down). The weekly number of drinking nights is unchanged, because the base probability is renormalised as today
(`NightDraws.swift` line 141). The night's production uniform decides whether it is a drinking night under the new probability, and a
night that drinks under both keeps its number of drinks.

G6 is judged with G5 in place (variant V6 = G5 + G6). TS-6 ties G6 to G5's smaller weekend delay, which adds about 0.9 bpm to the
weekend difference today. Expected with both: for a drinker, about 1.6 bpm from drinking; for everyone, about 0.4 from later weekend
nights; with a quarter of people abstaining, a median near 1.5 bpm, inside [0.27, 1.90].

TS-6 also quotes the share of people whose weekend sleep heart rate is higher (71 % real, 96 % synthetic). It is reported, not tested
(section 4.3): it depends on how much people differ in their weekend habits, a between-person spread this preregistration does not
calibrate (G7), and the expected value with G5 and G6 is still about 85 %.

### 3.8 The variants

| Id | `DataVariant` case (appended) | Mechanisms | Path | Used in |
|---|---|---|---|---|
| P | `production`, `appleWatch` (existing) | none | WHOOP / Apple | Reference rows |
| V1 | `realismWear` | G1 | WHOOP | Gate; null and acute |
| V1a | `appleWatchRealismWear` | G1 | Apple | Gate; null and acute |
| V2 | `realismTails` | G2 | WHOOP | Gate; null and acute |
| V3 | `realismHRVNoise` | G3 | WHOOP | Gate; null, acute, ln rMSSD decline |
| V4 | `realismSkinTemperature` | G4 | WHOOP | Gate; null and acute |
| V5 | `realismSleep` | G5 | WHOOP | Gate; null, acute, slow changes |
| V6 | `realismSleepWeekend` | G5 + G6 | WHOOP | Gate; null and acute |
| V7 | `realismAll` | G1–G6 | WHOOP | Gate; null, acute, slow changes, ln rMSSD decline |
| V7r | `realismAllRealWear` | as V7; wear not forced around injected clusters | WHOOP | Null (check S5) and acute |
| V7a | `appleWatchRealismAll` | G1–G6 with their Apple measurement parts | Apple | Gate; null and acute |
| V7ar | `appleWatchRealismAllRealWear` | as V7a; wear not forced around injected clusters | Apple | Null (check S5) and acute |

New random streams, appended after `appleLoad` = 19 (`ReplaySeed.swift` lines 11–50):

| Raw value | Name | Draws |
|---|---|---|
| 20 | `realismWear` | Per person: 1 uniform (wear class). Per night: 3 uniforms (short-miss chain, gap start, gap length) |
| 21 | `realismAppleWear` | Per night: 1 uniform (Apple short-miss chain) |
| 22 | `realismTails` | Per night: 24 Gaussians (8 each for ln RMSSD, respiratory rate, skin temperature) |
| 23 | `realismAppleTails` | Per night: 24 Gaussians (8 each for Apple's ln RMSSD, respiratory and wrist-temperature device noise) |
| 24 | `realismSleep` | Per person: 1 uniform (short-night probability). Per night: 2 uniforms (short night, its length) |

G3, G4, G5's settings other than (d), and G6 draw nothing new: they are maps of the person's production draws and reuse the night's
stored production draws.

### 3.9 Out of scope, and considered but not registered

- **G7, wider between-person spread** (respiratory rate means from U(13, 17) to about 11–19 rpm, a lower ln RMSSD tail, sleep-duration
  means with SD about 40 minutes). Out of scope. The engines standardise within each person, so the effect on them is small; it
  matters for population constants (cold-start defaults, the absolute floors in robust z, AgeEngine's population mapping), which this
  preregistration does not measure. TS-6 ranks it lowest, and its targets rest on one sample of young European adults. It would be a
  separate preregistration if Roger wants it.
- **G8, daily resting heart rate.** Out of scope. Fitbit's daily value is smoothed over days (lag-1 0.86), and whether Apple's
  `restingHeartRate` is smoothed the same way is unknown. TS-6 recommends no change until device data show it; changing it now would
  calibrate the cross-source check (table X) to a construct Apple may not use.
- **Sleep heart rate's within-person SD** (4.53 against 3.79). Not registered. TS-6 did not recommend a change: its tails and
  autocorrelation match, and Fitbit's `nremhr` is a different construct from WHOOP's and Apple's sleep RHR. Changing it would move
  the red-event rate directly, without evidence on the right construct.
- **The WHOOP path's respiratory-rate SD** (0.42 against Fitbit's 0.83). Not registered: WHOOP reports a very stable respiratory rate
  (spec 7.1 cites 0.51 rpm). G2 changes only its tails.
- **Gaps of 30 or more nights, cold-start re-entry and declining engagement over years.** Not registered. LifeSnaps records are split
  at 30-night runs and last about two months, so they cannot show any of these. The draft preregistration of the
  [SWC early phase after a cold-start reset](2026-10-30-swc-early-phase-cold-start-preregistration.md) has its own outage scenario.
- **Main sleeps starting outside 18:00–06:00** (1.5 % per person in LifeSnaps). Not registered: daytime and shift-work sleeps need a
  model of how the main sleep is chosen among a day's sleeps, a structural change, and they touch open decision 11 (the night-shift
  SRI fix). Reported only.
- **A contamination share instead of Student-t tails.** Not registered: a contamination share needs two parameters and raises the SD
  with the tails, which would mix G2 with G3 and G4.
- **Changing the production null itself.** Rejected: it would change every existing section of `docs/replay-results.md` and every
  comparison made on it.

## 4. Acceptance tests: the realism gate

The gate runs before any replay of a realism variant. It reads only synthetic null nights and LifeSnaps summaries: no engine runs, and
no injected effect is involved.

### 4.1 How the statistics are computed

- With `realism.py` exactly as in TS-6 (section 4 of the report and the tool's README). LifeSnaps records are split at runs of 30 or
  more missing nights. A person is included with a span of at least 28 nights and at least 20 recorded nights; a channel needs 20
  values and 10 consecutive pairs. Synthetic users are cut into 68-night windows, the median real span, and each window is scored as
  one person, with the same inclusion rule. Medians are across people or windows; "pooled" shares are over all included nights.
- Gap rates per person-year are counted on whole synthetic records, split at 30-night runs as the real side is.
- The real side is the LifeSnaps download TS-6 used (Zenodo record 7229547, version 4; `fetch.py lifesnaps --sleep-times`).
- The synthetic side is the dump of each variant (`dump-synthetic.sh` with Stage A's `--variant` and `--levels`), on `full` (tuning
  seeds 20260923–25, 120 users) to choose levels and on `holdout` (20260926–28) to confirm.
- Values are compared unrounded with closed intervals (as R-P7-C5 compares budgets).

### 4.2 How the tolerances were set

1. Where TS-6 gives a bootstrap 95 % interval for the real median, the tolerance is that interval.
2. Pooled shares beyond 3 robust SD, the short-night share and gap rates: within a factor of 1.5 of the LifeSnaps value (× 2/3 to
   × 1.5). They rest on 52 people and on Fitbit's constructs; the gaps being closed are factors of 3 to 6.
3. Other statistics: a declared band, with its reason in the table.
4. The Apple path's wear level is kept by design (section 3.2), so its coverage is held to production's ± 4 points and its run-class
   shares are reported, not tested.

### 4.3 Targets

WHOOP-path columns unless the Id ends in "a". "Variants" lists where the target is tested; the combined variants test every target of
the mechanisms they hold.

| Id | Statistic | LifeSnaps | Production (WHOOP / Apple) | Tolerance | Variants |
|---|---|---|---|---|---|
| T1.1 | Median coverage | 89.6 % | 92.6 % / — | [84.0, 95.0] %: about the median's 95 % interval for 54 records with IQR 73–96 | V1, V7 |
| T1.2 | Windows below 80 % coverage | 37 % | 5 % / — | [25, 50] %: ± 2 binomial standard errors for 54 records | V1, V7 |
| T1.3 | P(missing ∣ previous missing), pooled | 0.60 | 0.29 / — | [0.50, 0.70]: declared; the pooled value leans on the 11 records with long gaps | V1, V7 |
| T1.4 | Missing nights in runs of 8 or more | 43 % | 13 % / — | [30, 55] %: declared; it rests on 26 gaps | V1, V7 |
| T1.5 | Gaps of 8+ nights per person-year | 2.3 | 0.35 / — | [1.53, 3.45] (rule 2) | V1, V7 |
| T1.6 | Gaps of 15+ nights per person-year | 0.7 | 0.22 / — | [0.5, 1.0] (TS-6's own range) | V1, V7 |
| T1a.1 | Apple median coverage | — | — / 77.9 % | [73.9, 81.9] % (rule 4) | V1a, V7a |
| T1a.2 | Apple P(missing ∣ previous missing), pooled | 0.60 | — / 0.28 | [0.50, 0.70] | V1a, V7a |
| T1a.3 | Apple gaps of 8+ nights per person-year | 2.3 | — / 0.02 | [1.53, 3.45] | V1a, V7a |
| T1a.4 | Apple gaps of 15+ nights per person-year | 0.7 | — / 0 | [0.5, 1.0] | V1a, V7a |
| T2.1 | ln RMSSD nights beyond 3 robust SD, pooled | 2.40 % | 0.62 % / 0.62 % | [1.60, 3.60] % | V2, V7, V7a |
| T2.2 | Respiratory rate, the same | 2.53 % | 0.53 % / 0.64 % | [1.69, 3.80] % | V2, V7, V7a |
| T2.3 | Skin temperature, the same | about 1.5 % (TS-6 G2) | not printed in TS-6 | [1.00, 2.25] % | V2, V7, V7a |
| T3.1 | ln RMSSD within-person SD | 0.236 | 0.180 / 0.214 | [0.188, 0.258] | V3, V7, V7a (Series 12) |
| T4.1 | Skin temperature within-person SD (°C) | 0.490 | 0.259 / 0.358 | [0.441, 0.533] | V4, V7, V7a |
| T4.2 | Skin temperature lag-1 autocorrelation | 0.23 | 0.50 / 0.24 | [0.20, 0.26] | V4, V7, V7a |
| T5.1 | Sleep-duration within-person SD, nights of 3 h or more (min) | 69.1 | 46.6 / 48.9 | [62.2, 76.0]: ± 10 %, no interval in TS-6 | V5, V6, V7, V7a |
| T5.2 | Sleep-duration within-person SD, all nights (min) | 82.6 | 46.6 / 48.9 | [76.5, 89.9] | V5, V6, V7, V7a |
| T5.3 | Recorded nights shorter than 3 h, per person (median) | 2.1 % | 0 / 0 | [1.4, 3.2] % (rule 2) | V5, V6, V7, V7a |
| T5.4 | Sleep duration nights beyond 3 robust SD, pooled | 3.90 % | 0.88 % / 0.95 % | [2.60, 5.85] % | V5, V6, V7, V7a |
| T5.5 | Sleep-onset within-person SD (min) | 73.9 | 53.3 / 52.9 | [64.0, 77.7] | V5, V6, V7, V7a |
| T5.6 | Sleep-midpoint within-person SD (min) | 59.6 | 53.4 / 53.4 | [52.8, 70.2] | V5, V6, V7, V7a |
| T5.7 | Weekend − weekday sleep midpoint, median (min) | +34.1 | +71.3 / +71.1 | [28.1, 45.0] | V5, V6, V7, V7a |
| T5.8 | Between-person SD of mean sleep onset (min) | 72 | 37 / 37 | [58, 86]: ± 2 standard errors of an SD from 52 people | V5, V6, V7, V7a |
| T5.9 | Weekend − weekday sleep duration, median (min) | +10.3 | +15.7 / +17.1 | [−5.5, 18.5] | V5, V6, V7, V7a |
| T6.1 | Weekend − weekday sleep heart rate, median (bpm) | +1.30 | +2.70 / +2.65 | [0.27, 1.90] | V6, V7, V7a |
| T6.2 | Weekend − weekday ln RMSSD, median | −0.045 | −0.075 / −0.080 | [−0.077, −0.013] | V6, V7, V7a |
| R6.1 | Share of people with weekend − weekday sleep heart rate > 0 | 71 % | 96 % / 95 % | Reported, not tested (section 3.7) | V6, V7, V7a |

### 4.4 Guards: what already looks right must stay right

Tested on the WHOOP path for every WHOOP variant (and reported on the Apple path, where production already differs: Apple sleep heart
rate tails are 1.45 %):

| Id | Statistic | LifeSnaps | Production (WHOOP) | Band |
|---|---|---|---|---|
| K1 | Sleep heart rate lag-1 autocorrelation | 0.30 | 0.35 | [0.26, 0.36] (the real interval) |
| K2 | Sleep heart rate nights beyond 3 robust SD, pooled | 2.45 % | 2.34 % | [1.63, 3.68] % (rule 2) |
| K3 | ln RMSSD lag-1 autocorrelation | 0.26 | 0.33 | [0.19, 0.36] (the real interval) |
| K4 | Sleep-duration lag-1 autocorrelation | −0.03 | 0.02 | [−0.10, 0.10] |
| K5 | Between-person SD of mean skin temperature (°C) | 0.584 | 0.549 | [0.47, 0.70] (± 2 standard errors) |
| K6 | Weekend − weekday sleep duration, median (min), variants without G5 (T5.9 for those with it) | +10.3 | +15.7 | [−5.5, 18.5] (the real interval) |
| K7 | Median coverage (variants other than V1 and V7) | 89.6 % | 92.6 % | [84.0, 95.0] % |

Reported for every variant, not tested: sleep heart rate within-person SD, the respiratory rate SD, the midpoint lag-1, the
weekend − weekday onset and daily RHR, pooled missing share, mean missing-run length, run-class shares, coverage in the first and last
30 nights, main sleeps outside 18:00–06:00, and skin temperature SD by sex.

### 4.5 Procedure

1. Stage A types sections 4.3 and 4.4 into `realism.py`'s gate in the same commit that adds the variants, before any variant is
   dumped. The gate prints the table it used.
2. Re-run `realism.py` on a fresh production dump. If it does not reproduce TS-6's tables to the digits shown, stop (check S0g).
3. Dump each single variant at its primary levels on `full`. Then fix each setting in this order: G1 s, c, q_s and q_a; G2's three
   channels together; G3; G4's SD, then its φ; G5 (e), (d), (b), (g), (c), (f), (a), the order of its table; G6. For each setting
   read its own target ("judged by"):
   - inside the band: keep the primary level;
   - outside, beyond the band in the direction the stronger level moves it: take the weaker level;
   - outside on the other side: take the stronger level;
   - with an alternative, dump once more (earlier settings at their chosen levels, later ones at primary). If the alternative is
     inside, keep it; otherwise the variant fails.

   At most one alternative per setting is tried, and no value other than the declared levels.
4. With every setting fixed, the variant must meet all its targets and the guards on `full`, and then the same on a `holdout` dump.
   Otherwise it fails.
5. The combined variants. V7 holds every mechanism whose single variant passed; G6 enters only if V6 passed (V6 holds G5). V7a holds
   the same mechanisms on the Apple path, with V1a's q_a if V1a passed, and chooses its two Apple device-noise settings (sections 3.4
   and 3.5) by the same rule, primary first. Each combined variant must meet every target of the mechanisms it holds, and the guards,
   on `full` and on `holdout`. A combined variant that fails is not replayed; the single variants that passed still are.
6. The gate record lists every dump: its levels, every statistic of sections 4.3 and 4.4, and pass or fail. It is committed as a new
   section 9 of the TS-6 report, with `docs/progress.md`, before any replay of a realism variant, the Linux preview included.

### 4.6 If a variant cannot pass

- It is not replayed. The gate record gives its statistics and the targets it missed. No other level, no new target and no wider
  tolerance is tried.
- A new attempt is a new preregistration, approved by Roger, whose gate uses seeds that no preset, test or replay has used (checked
  as R-P7-C12 did).
- If no variant passes, nothing is replayed, and the gate record is the result.
- Once any replay of a realism variant has run, the Linux preview included, nothing in sections 3, 4 and 7 changes. A change is a new
  preregistration with fresh seeds.

## 5. Versioning and contracts

- **Stage A only (the lab and its tools, before any decision).** The eleven `DataVariant` cases of section 3.8 and streams 20–24 are
  appended. The variant person is built from the production person; the Apple measurement changes sit in `AppleReadingModel` under the
  Apple variants. A new CLI flag `--realism` and new `ReplayReport.Section` cases with new markers are added (section 11). Existing
  presets keep their scenario lists; the flag's presets keep the population, users, nights and calibration budget of `full`, `holdout`,
  `apple` and `apple-holdout`, and only the scenario list is the flag's own.
- **Tools.** `dump-synthetic.sh` and `synthetic-dump/main.swift` gain `--variant` and `--levels` and call the same entry points as
  `UserReplay.run`; `--variant realismWear` and `--variant realismAll` also fill the Apple columns with V1a and V7a. Stage A checks
  that the dump runs on macOS too. `realism.py` gains `--gate <variant>` and prints gap rates per person-year on whole records. Its
  existing output for the production dump does not change.
- **No Stage B.** No engine, app, storage, spec or budget changes: ModelEngine 2.19.0, AgeEngine 3.7.0, SceneEngine 3.9.0, Insights
  1.3.0 and ActionEngine 1.2.0 keep their versions, and no engine fingerprint is touched. Making a realism variant the lab's reference
  null is not decided here (section 9).

## 6. What does not change (bitwise)

- Every engine and every app, widget and storage output.
- Every existing data variant and scenario on every preset: plans, observations, records, engine traces and tables. Random streams 1–19
  keep their draws and draw counts.
- Every existing section of `docs/replay-results.md`, none of which gains a row because `DataVariant.allCases` grew.
- The production synthetic dump and TS-6's numbers computed from it.

## 7. What is measured

### 7.1 Presets, seeds and scenarios

- `--realism --preset full` (tuning seeds 20260923–25) and `--preset holdout` (20260926–28): the phase 7 population, 40 users per
  seed, 730–1,095 nights, the production calibration budget (10⁴ simulations).
- `--realism --preset apple` and `--preset apple-holdout`: the same seeds, the paired WHOOP and Apple rows.
- Nothing is selected, so both seed sets are reports; the holdout seeds repeat the tuning seeds' rows.
- Only variants that passed the gate run; the others' rows read "not run (gate)".

| Data | Null | Acute injection | Slow changes (moderate, large) | ln rMSSD decline (−0.12 over 8 weeks) |
|---|---|---|---|---|
| Production (reference) | yes | yes | yes | yes |
| V1, V2, V4, V6 | yes | yes | — | — |
| V3 | yes | yes | — | yes |
| V5 | yes | yes | yes | — |
| V7 | yes | yes | yes | yes |
| V7r | yes (check S5) | yes | — | — |

`apple` and `apple-holdout`: WHOOP production, WHOOP V7, Apple production, V1a, V7a and V7ar (check S5 on its null), each with the null
and the acute injection. That is 27 scenarios on each WHOOP-shaped preset and 12 on each Apple preset.

### 7.2 Metrics

Every realism row is shown beside the production row of the same run. Definitions are those of phase 7 plan section 6.3 and of the
section 37 tables named in brackets.

- Null scenarios:
  - (a) False alarms and pushes (37.C): red nights, red events, threshold-crossing segments, yellow clusters, long-term findings,
    behaviour findings and weeks whose digest carries a false finding, each per active person-year of its layer; no-meaning pushes per
    person-year (red events + false-finding digests); the active person-years of each layer and their share of calendar person-years.
  - (b) Resets and activation: detector resets after more than 14 missing days and cold-start re-entries after more than 60 (spec 5.7)
    per person-year, and the share of users with at least one; nights until the acute rules' 28 scored nights and the confirmation
    layer's 56 (median, P90).
  - (c) Always-healthy users (37.AB): red events per user-year, the share of users with at least one red event.
  - (d) Subgroups (37.D): male, female with period records, female without; abstainers and drinking groups.
  - (e) Red attribution (37.F): every row with its base rate among residual nights, including alcohol, weekend or late nights, and red
    with an R0 label.
  - (f) Labels: the share of scored nights carrying LATE, WEEKEND, TRAINING and TRAVEL, and any R0 label; red and yellow nights
    carrying an R0 label.
  - (g) T21, "something's off" (the Y-table definitions, sections 30 and 30b, production setting): possible and likely days per
    confirmation-active person-year; likely against red-event periods (must agree day by day); possible days by source (yellow, gate,
    two channels, consecutive).
  - (h) Slope tier and band (37.P, 37.Z): tier shares, flips per SWC-active person-year, Care segment lengths, Kiviniemi share.
  - (i) SRI (37.U): weekly SRI, observed and truth (mean, P10, P50, P90); evaluable weeks; observed − truth by missed nights in the
    window; the four-week smoothed SRI and body age's SRI term in years (AgeEngine 3.7.0).
  - (j) Behaviour (37.E, 37.AA, section 28): steps and midpoint-SD findings; the truth and detection of the alcohol association; the
    "slept under 6 hours" association.
- Injection scenarios:
  - (k) Detection (37.G): infection clusters (rate, 95 % interval, same-window background, delay median and quartiles, R2 yellow) and
    vaccine clusters (with R3's relabel) on the acute injection; VO2 max, steps and midpoint-SD rises on the slow changes; the
    long-term ln rMSSD decline.
  - (l) Real wear (V7r, V7ar): infection detection overall, for clusters whose first night falls within 28 nights after a gap of 8+
    nights, and for clusters with no recorded night in their first three nights; beside V7's and V7a's forced-wear rates.
- Apple presets:
  - (m) 37a.AG, AI and AJ: pushes and detection paired with WHOOP, by sex; Apple coverage by device model; T37's by-sex reading
    (R-P7-I20).
- Readings (section 9):
  - (n) For every null row, the 37.Ω rows: red events ≤ 3.00 (holdout 3.15) per active person-year, infection detection against
    production, no-meaning pushes ≤ 6.0, long-term ≤ 2, behaviour ≤ 4, possible ≤ 12 (holdout 13); Apple by sex. Each is printed as
    "within" or "above".
  - (o) The gate statistics of each replayed variant, beside its rows (from the gate record).

## 8. Evaluation design (Nestor et al. 2023; EV-5)

### 8.1 The four criteria

| Criterion (Nestor et al. 2023) | How this preregistration meets it |
|---|---|
| 1. The latest training data predate the earliest test data. | Met by construction. Nothing about the engines is fitted or chosen. The gate chooses generator levels from realism statistics of null nights only, on the tuning seeds, and confirms them on the holdout seeds; it never reads an engine output or an injection. The engines run night by night and read no lab truth. |
| 2. The evaluation period is not cropped around events. | Alert rates are counted over each user's whole active period, and detection is always shown beside the alert rate from the same runs. The standard detection rows force wear for three nights either side of each injected cluster, which crops the missing-data process around events; the real-wear rows (V7r, V7ar; metric (l)) remove that crop and are shown beside them. |
| 3. Participants who never test positive stay in. | Every null variant is an always-healthy population; every rate is over all its users, with the per-user distribution (metric (c)). |
| 4. The condition is told apart from look-alikes. | Every null variant carries table F's look-alike rows (metric (e)); vaccine clusters are reported apart from infections in every acute run (metric (k)). G6 changes the alcohol look-alike itself, so the alcohol rows are the main readout of V6. |

### 8.2 The null set: always-healthy users and benign look-alikes

| Row | In this preregistration |
|---|---|
| Always-healthy users | Every null variant: red events per user-year and the share of users with at least one red event |
| Alcohol | Table F rows for every null variant; G6 changes their base rate, so the share of red with alcohol is read beside it |
| Hard training | Table F row for every null variant (no variant changes training) |
| Luteal nights | Table F row; G4 changes the skin-temperature luteal signal against its noise |
| Vaccination | Vaccine clusters of every acute run, reported apart from infections, with R3's relabel |
| Others | Travel, hot nights and holidays (table F). Altitude and daylight-saving changes are not in these presets: no variant changes them, and table W is unchanged |

## 9. Structural checks, readings and the decision rule

**Structural checks.** If one fails, it is a defect, not a result, and nothing else is read until it is explained.

- S0: the production rows reproduce section 37 for the same seeds and scenarios: the null and acute rows of 37.C, 37.G and 37.U (37.
  and 37h.), and 37a.AG / 37ah.AG. Rows that Insights computes (metric (g)) are compared with 37.Ω; a difference must be explained by
  Insights 1.3.0, otherwise it is a defect. S0g: `realism.py` on a fresh production dump reproduces TS-6's tables to the digits shown.
- S1: Stage A leaves existing outputs bit for bit: the lab's existing tests pass unchanged; `--final --preset full` and
  `--final --preset apple`, written to a scratch file, equal sections 37. and 37a. apart from the run-information lines.
- S2: each variant changes only what section 3 names, checked per variant on the smoke population: every plan, observation and Apple
  reading field the variant does not name equals production bit for bit.
- S3: G2 keeps the SDs: in the V2 dump the within-person SD medians of ln RMSSD, respiratory rate and skin temperature are within 3 %
  of the production dump's.
- S4: draw counts are fixed: a new stream's state after each night does not depend on what was drawn (a test).
- S5: V7r's null equals V7's, and V7ar's null equals V7a's, bit for bit (forced wear only acts around injected clusters).
- S6: two runs on one platform are identical; the Linux preview and the Mac run agree to the digits shown, apart from the known
  last-bit differences of the math library (B3).
- S7: the gate record's commit precedes the first replay of any realism variant, and the new section names the levels used.

**Readings, not decisions.** Metric (n) prints each budget of 37.Ω for each null variant as "within" or "above". A budget above its
limit on a realism variant is a finding reported to Roger. It changes no engine parameter, threshold, label rule, budget or production
generator setting in this preregistration.

**Decision rule.**

1. This preregistration decides one thing: which variants, at which levels, pass the realism gate (section 4). Everything else is
   reported.
2. Tie thresholds only describe differences: below 0.05 per person-year for a rate, or 0.5 percentage points for a detection rate,
   the write-up says "no material change". They decide nothing.
3. After the run Claude explains the results to Roger in plain Chinese and lists the follow-ups they suggest. Each is Roger's
   decision and each needs its own preregistration:
   - (i) making a realism variant the lab's reference null, with the budgets re-read on it;
   - (ii) any engine change the results motivate, with fresh seeds;
   - (iii) Apple-specific targets, once BIDSleep or Longroad's own device weeks give Apple Watch data.
4. Recording (phase 7 plan 6.2 item 6): the new section lists production and every variant in every table, names the gate's levels,
   and states "preregistered in `docs/plans/2026-11-02-replay-realism-generator-preregistration.md`, unchanged".

## 10. Constraints

- **Data licences.**
  - LifeSnaps (Zenodo record 7229547, version 4) is CC BY 4.0: any use, including commercial, with attribution, a link to the licence
    and a note of changes. This document and every document that uses its numbers carry the attribution below. Only summary numbers
    enter the repository; the only change is that summary statistics were computed.
  - sleep-accel (PhysioNet) is ODC-By 1.0. This document uses one number from it (overnight wear, section 13), so it carries the
    notice below. The gate does not read it.
  - PMData is not used. Its licence statements conflict (CC BY 4.0 on the Simula page, CC BY-NC 4.0 in the authors' own OSF
    `license.txt`), and Longroad is a commercial product. It is not downloaded, and no number from it is used.
  - BIDSleep is not used: it was unreachable on 1 November 2026. Apple-specific targets from it would be a new preregistration.
  - Raw data stays outside the repository: `fetch.py` and `dump-synthetic.sh` refuse paths inside it. Downloaded files are untrusted
    data, kept in their own directory and read with `python3 -I`.
- **Determinism.** A variant is a pure function of (population seed, user, variant, levels): the same inputs give the same person bit
  for bit on one platform. New random numbers come only from streams 20–24, through `SeededGenerator`'s own primitives (never the
  standard library's `random(in:using:)`), with fixed draw counts. Stream numbers are append-only (R-P7-43). No wall clock or
  environment value enters a variant.
- **Linux preview and official macOS numbers.**
  - The gate reads only the generator, and is decided on Linux, as TS-6 was. The Mac round repeats the production and V7 dumps for
    the record; a gate statistic that differs at the digits shown is a defect to explain (B3 reaches only last bits), and the gate
    decision is not reopened.
  - The replay's Linux preview is informal: it is written to a scratch file and copied without its marker lines into
    `docs/replay-previews-linux.md`. Official replay numbers come from Roger's Mac (CLAUDE.md).
- **Cost.**
  - Stage A: lab code and tests (no engine and no app change) and the two tool flags.
  - Gate: at most about 35 dumps (seven at the primary levels, at most 18 with a fallback level, seven on the holdout seeds and the
    production check), each a few seconds plus about 30 seconds of `realism.py`; well under an hour on Linux.
  - Replay: 78 scenario runs of 120 users (27 on each WHOOP-shaped preset, 12 on each Apple preset). Section 23 ran 4 scenarios in
    about 3.6 minutes on a hosted macOS runner, so this is roughly 70 minutes of Mac time, run apart from a close-out round. The Linux
    preview takes longer.
  - Nothing reaches the app, its size, its battery use or any user.

## 11. Commands

The flags `--realism`, `--variant`, `--levels` and `--gate` are written in Stage A; they do not exist yet. `--realism` writes only new
markers: `replay-results-realism`, `-holdout`, `-apple` and `-apple-holdout`, in a new section numbered by merge order.

The gate (Linux; summary numbers only; `DATA` outside the repository):

```sh
DATA=<scratch directory outside the repository>
python3 -I tools/replay-realism/fetch.py lifesnaps --sleep-times --out "$DATA"
tools/replay-realism/dump-synthetic.sh --preset full "$DATA/production.csv"                      # S0g
python3 -I tools/replay-realism/realism.py --synthetic "$DATA/production.csv" --lifesnaps "$DATA"
tools/replay-realism/dump-synthetic.sh --preset full --variant realismWear --levels primary "$DATA/V1-primary.csv"
python3 -I tools/replay-realism/realism.py --synthetic "$DATA/V1-primary.csv" --lifesnaps "$DATA" \
    --gate realismWear --json "$DATA/V1-primary.json"
# … one pair per dump (section 4.5), then the same on --preset holdout with the chosen levels; delete $DATA when done
```

Linux preview of the replay (informal; writes only a scratch file):

```sh
tools/linux-check/setup-swift.sh                          # once per container
tools/linux-check/run.sh --filter EngineReplayLabTests    # syncs and builds the Linux tree in /tmp/longroad-linux-check
cd /tmp/longroad-linux-check && export PATH=/opt/swift-root/usr/bin:$PATH
SCRATCH=<session scratchpad directory, outside the repository>
swift run -c release EngineReplayCLI --realism --preset full          --output "$SCRATCH/realism-full.md"
swift run -c release EngineReplayCLI --realism --preset holdout       --output "$SCRATCH/realism-holdout.md"
swift run -c release EngineReplayCLI --realism --preset apple         --output "$SCRATCH/realism-apple.md"
swift run -c release EngineReplayCLI --realism --preset apple-holdout --output "$SCRATCH/realism-apple-holdout.md"
```

Official numbers (Roger's Mac, on the Stage A work branch):

```sh
cd ~/Longroad && git fetch origin && git checkout <work branch> && git pull --rebase
caffeinate -i swift run -c release EngineReplayCLI --realism --preset full          --output docs/replay-results.md
caffeinate -i swift run -c release EngineReplayCLI --realism --preset holdout       --output docs/replay-results.md
caffeinate -i swift run -c release EngineReplayCLI --realism --preset apple         --output docs/replay-results.md
caffeinate -i swift run -c release EngineReplayCLI --realism --preset apple-holdout --output docs/replay-results.md
caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow
```

Never run these for this work:

- `--final … --output docs/replay-results.md`, or `tools/mac-close-out.sh` without `--skip-replay`: both write section 37.
- A plain `--preset full` or `--preset holdout` with `--output docs/replay-results.md`, which writes section 20.5.
- Any other existing flag or preset with `--output docs/replay-results.md`; each writes its own record section.
- Any dump, download or gate output inside the repository, and any download of PMData.

## 12. Order of work

1. Roger approves this document (Approval line below). Until then it is a draft and nothing runs.
2. Stage A on a `claude/...` work branch:
   - the variants with every declared level, streams 20–24, the `--realism` flag and its markers, the tool flags and the typed gate
     table;
   - tests for S1–S5;
   - `docs/progress.md` updated in the same commit.

   No variant is dumped before this commit.
3. The gate on Linux (section 4.5). Its record is committed (TS-6 report section 9 and `docs/progress.md`) before any replay.
4. The Linux preview of the replay, on the variants that passed.
5. The Mac run (the four commands above), with the production and V7 dumps repeated for the record. The analysis goes beside the
   generated section.
6. The report to Roger in plain Chinese (section 9). No engine change follows from this preregistration. Merging into `main` only with
   Roger's explicit approval of that action, after the Mac validation (CLAUDE.md).

## 13. Questions for Roger before approval

1. **Targets now or later.** TS-6 advised checking the exact targets on Apple Watch data before a preregistration fixes them. This
   draft fixes LifeSnaps targets now and labels every variant as LifeSnaps-calibrated; Apple-specific targets would come later, as a
   new preregistration. [Recommended: now; the directions are clear, and the variants change nothing that exists.]
2. **Apple wear level.** The draft keeps the lab's per-person Apple wear rate, U(0.60, 0.97), and takes from LifeSnaps only the
   persistence and the long gaps. The alternative moves Apple coverage to LifeSnaps' level (median about 90 %). The evidence points
   both ways: LifeSnaps participants were enrolled and asked to wear the watch, while in sleep-accel, people asked only for daytime
   steps wore the Apple Watch the night after a worn day 31 % of the time. [Recommended: keep the level.]
3. **Apple device noise.** If the shared latent changes overshoot on the Apple path, the draft lowers Apple's device noise (ln RMSSD
   0.12 → 0.08, wrist temperature 0.25 → 0.15 °C), the reverse of TS-6's suggestion to raise it (section 3.5).
   [Recommended: accept; both are the lab's own assumptions: the ln RMSSD noise is marked [L] in `AppleMeasurementParameters`, and
   the wrist-temperature noise carries no evidence tag.]
4. **G5 differs from TS-6's recipe** (section 3.6). By a hand budget, TS-6's duration noise U(50, 80) and weekend delay U(0, 60)
   would leave three sleep targets outside the real intervals, because in the lab a late night is not a short night. The draft holds
   the wake time on workday nights (an early night lengthens sleep as a late night shortens it), uses smaller duration noise, a
   smaller weekend delay and a smaller weekend lie-in, and keeps TS-6's weekend delay as a fallback level. It also keeps TS-6's
   habitual-onset spread (a between-person change: later chronotypes, habitual onset up to about 02:30) in G5 rather than in G7.
   [Recommended: accept both; the gate still decides whether G5 looks real.]
5. **One fallback level per setting.** The draft allows one declared alternative per setting, chosen on realism statistics before any
   replay (section 4.5). The stricter option is one value per setting, where a miss ends the variant. [Recommended: the fallback; it
   reads no engine output.]
6. **Mac time.** About 70 minutes for the four presets: a separate run, or alongside the next close-out round?

## Approval

Approval: **Roger, 2 November 2026** ("按你的思路走可以", on the summary of this draft). The section 13 questions are answered as
recommended: (1) LifeSnaps targets now, Apple-specific targets later in a new preregistration; (2) the lab's Apple wear level stays;
(3) Apple's device noise may be lowered as section 3.5 states; (4) G5 as drafted, with the habitual-onset spread in G5; (5) one
declared fallback per setting; (6) the official macOS run goes with the next close-out round. Roger also set the priority the same
day: Apple Watch is the product's main body and WHOOP stays a hidden feature, kept but not pursued, so the Apple forms of the
variants come first and the WHOOP forms are run only as the draft already lists them. Sections 4 and 7–12 may now run in order.

## Attribution

- LifeSnaps: Yfantidou S, Karagianni C, Efstathiou S, Vakali A, Palotti J, Giakatos DP, Marchioro T, Kazlouski A, Ferrari E,
  Girdzijauskas Š. LifeSnaps, a 4-month multi-modal dataset capturing unobtrusive snapshots of our lives in the wild. *Scientific
  Data* 9, 663 (2022), doi:10.1038/s41597-022-01764-x. Data: Zenodo, doi:10.5281/zenodo.7229547, licensed under CC BY 4.0
  (https://creativecommons.org/licenses/by/4.0/). Changes: only summary statistics were computed (in TS-6); no data are
  redistributed.
- sleep-accel: Walch O. Motion and heart rate from a wrist-worn wearable and labeled sleep from polysomnography (version 1.0.0).
  PhysioNet (2019), doi:10.13026/hmhs-py35; Walch O, Huang Y, Forger D, Goldstein C. *SLEEP* 42(12), zsz180 (2019); Pollard T et
  al., PhysioNet as a global platform for biomedical research, *Nature Health* (2026), doi:10.1038/s44360-026-00096-z. Contains
  information from sleep-accel, which is made available under the ODC Attribution License
  (https://opendatacommons.org/licenses/by/1-0/).
