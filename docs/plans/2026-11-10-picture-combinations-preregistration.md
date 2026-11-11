# Preregistration (Draft): The Picture's Combinations (a Downhill, the Age's Reference Window, the Strain Day)

Date: 10 November 2026. Base: `claude/sleepy-meitner-fcf9up` at `55437cd2` (ModelEngine 2.19.0, AgeEngine 3.7.0, SceneEngine
3.10.0, Insights 1.4.0, `DailyFigureAge` 1.0.0).
Status: **Approved by Roger on 11 November 2026** (see Approval at the end); runs follow section E.7. Was: draft. Nothing in sections A–E runs over the replay populations until the Approval line at
the end is filled in. The measuring instruments (section E.4) are built and tested on small hand-made traces only; **no candidate
has been run over any replay population**, and no number in this document comes from a run of a candidate. The numbers quoted
come from the shipped rule's own section 43 (Linux preview) and from section 37.

It follows CLAUDE.md (preregistration: objectives, constraints, candidates and tie rules are committed before any replay; the grid
is not changed after results), CONTRIBUTING.md ("裁定与预注册"), section 6.2 of the
[phase 7 plan](2026-09-25-phase7-algorithms-and-data.md) and the [template](templates/replay-preregistration.md). Source: the
[picture-combinations plan](2026-11-10-picture-combinations-plan.md) (item 2 and R3, R4; Roger: "基本同意", then "不用比得过多", so the
grid is kept as small as each question allows) and the [daily age's design note](2026-11-10-figure-daily-age-design.md).

**Approving this document approves the experiment, not a change.** Adopting any part changes what a person sees: it needs Roger's
decision on the result, versions and fingerprints (section E.5).

## Summary for Roger (plain language)

Three questions, one shared yardstick, one run on the tuning seeds and one confirmation on the holdout seeds.

- **A. A downhill.** On the best weeks the road could go gently down instead of lying flat. Twelve ways to decide "clearly better
  than usual" are compared (the Go tier held 3, 5 or 7 mornings in a row; or the week's HRV clearly above the person's band by
  1, 1.5 or 2 band half-widths; each with and without "no open sleep habit finding"). The winner is **the simplest one** that
  shows a downhill on about 5–10% of each person's mornings, equally for young and old, men and women and every Apple Watch, never
  on a strain day or in the week after a red night, and in runs of at least two mornings. If none passes, there is no downhill.
- **B. What the daily age compares last night with.** Today the heart part compares last night with nights 7–21 days back, which
  the slope also reads, so a child shows on 36% of Go mornings and 17% of Care mornings. Two alternatives: last night against the
  person's own last 7 nights, and a half-way mix. The winner must cut the age's dependence on the slope by at least a quarter
  (measured as mutual information) **and** still react to 3+ drinks, a short night, a late night, a good-sleep streak, a hard
  training day and an infection as today's rule does (within 10 points). Otherwise today's rule stays.
- **C. The strain day.** Today a strain morning (an infection-like night or the week after a red night) is always old. The
  alternative: the score decides, but never a child. The run shows how the age splits on those mornings; the choice is Roger's.
  The run recommends the change only if old still holds at least half of those mornings and middle reaches a fifth.
- **The yardstick.** How many different pictures (age × slope, the downhill included) a person sees in four weeks; how much
  knowing the slope tells you about the age; and a "sense" table with one honest sentence for every picture that can appear.
  One picture must never appear: a child on the steep slope.
- **What it costs.** No engine changes; nothing a person sees changes. Each seed set should take about as long as section 43's run
  (13 minutes on four Linux cores; the same engine runs, the candidates only reread their traces); then the Mac for the official
  numbers.

## 0. What is already decided and what this document does not change

- Section 37's hard budgets (37.Ω: red events, infection detection, no-meaning pushes, the long-term and behaviour layers, "something's
  off") and the slope's four tiers (37.P, 37.Z) are not candidates. Part A only subdivides production Go mornings; parts B and C
  only change the daily age, which nothing pushes, notifies or stores in a report (phase 1 is shadow only). Section E.3 says how
  this is verified.
- The shipped rule `DailyFigureAge.Parameters.production` (rule A, 1.0.0) and every existing test, golden and fingerprint stay bit
  for bit: the variants are two new parameters whose production values switch them off (`heartReferenceWeight` 0,
  `strainDayScored` false), so production reads nothing new (`DailyFigureAgeVariantTests.weightZeroIsProduction`).
- Not in this document: the spirit (item 1, LP4 Step C: its own route), the sky (hourly, not simulated in the lab), the backpack (R6,
  withdrawn), any months-scale reading (R8, a note only).

## A. The downhill (plan item 2)

### A.1 Question

Which rule, if any, should mark a production Go morning as a downhill: a fifth slope step beyond the flat, meaning "this week is
clearly better than your own usual"? The flat keeps meaning "a good, ordinary week" (plan section 4's recommendation).

### A.2 Constraints (structural, must hold for every candidate)

- A downhill morning is a production Go morning (`DayTrace.productionTier == .go`, the tier `StatusItem.tier` gives the settlement).
  The four tiers and their shares do not change: Go = downhill + flat.
- Never on an acute yellow night, and never on a morning with a confirmed red night on any of the last seven nights, today
  included (the same window as the daily age's strain override, `InsightsConstants.FigureAge.redWindowNights`).
- Reads only signals the engines already compute: the tier, the SWC numbers the sustained band advanced with
  (`swcRolling7Mean`, `swcCenter`, `swcHalfWidth`, `swcStateReset`), the acute flags and the behaviour findings. No new engine
  state, no lab truth (no injection schedule, no `NightPlan`).

### A.3 Candidates (13, the plan's list and a control)

| Id | Rule (on a production Go morning that passes A.2's gate) |
|---|---|
| A0 | No downhill (the control; also the answer when no candidate meets A.5) |
| G3, G5, G7 | The Go tier on N consecutive calendar mornings, today included (N = 3, 5, 7); a missing morning or another tier restarts the count |
| M1, M1.5, M2 | The 7-day rolling mean of ln rMSSD x, band centre c and half-width w on the same evaluable morning: enter when x > c + w·(1 + k + 0.1), stay while x > c + w·(1 + k − 0.1) (yesterday a downhill and no SWC state reset), k = 1, 1.5, 2; 0.1 is the tier's own hysteresis margin (`EngineParameters.SustainedBand.marginHalfWidths`). Not evaluable → no downhill |
| G3b … M2b | The same six, and the engine has no behaviour finding open that morning (`DayTrace.behaviorFindings` empty: short sleep, late nights) |

Code: `DownhillCandidate` (`Sources/EngineReplayLab/PictureCombinations.swift`); pure and deterministic.

### A.4 Metrics (null run, steady period from night 56, per panel)

- Share: downhill mornings over the steady mornings with a production tier; pooled and per person (median, P10, P90).
- By group: the three age bands (22–34, 35–47, 48–60), men and women, the three Apple Watch classes.
- Runs: lengths of consecutive calendar downhill mornings (median, P90); the slope on the morning before a run and after it.
- The daily age (rule A) on downhill mornings, child / middle / old.
- Violations: downhill mornings that break A.2 (must be 0).

### A.5 Objectives (binding on the Apple Watch panel of the tuning seeds)

| # | Objective | Bound |
|---|---|---|
| O1 | Pooled share | 5.0–10.0% |
| O2 | Per person | median 5.0–10.0%, P10 ≥ 2.0%, P90 ≤ 15.0% |
| O3 | Similar across groups | every group of A.4 with ≥ 10 people within 2.5 points of everyone's share |
| O4 | Never on strain | 0 violations |
| O5 | No flapping | median run ≥ 2 mornings |

The WHOOP-format panel and the realism variants are reported, not binding (the public build is Apple Watch only).

### A.6 Tie rule (selection on the tuning seeds)

Among G3…M2b, those that meet O1–O5. The simplest wins: first no behaviour gate before the gate, then the Go-held family (it reads
only the tier the picture already shows) before the margin family. Within the winning class, the pooled share closest to 7.5%,
then the smaller parameter. None feasible → A0, no downhill. (`DownhillAssessment.select`.)

### A.7 Confirmation (holdout seeds, the selected candidate only, no reselection)

The selection holds if, on the holdout's Apple Watch panel: share 4.0–11.0%, per-person median 4.0–11.0%, P10 ≥ 1.5%,
P90 ≤ 17.0%, every group within 3.5 points, 0 violations, median run ≥ 2. Otherwise no downhill, and a new attempt is a new
preregistration with new seeds.

### A.8 Who decides

The run selects by A.6 and confirms by A.7; Roger decides whether to build it (plan item 2, steps 3–5: the picture, renders, words),
looking at the PA2 table (before and after a run, the age on downhill mornings) and the sense table.

## B. The daily age's reference window (R4)

### B.1 Question

Should the night part of the daily age read last night against the person's own last seven nights (so the age is "last night
against this week" and the slope "this week against this month"), rather than against nights t−21…t−7, which the slope's band
partly shares?

### B.2 Constraints

- Only the three heart z's of the night part change (ln rMSSD, sleeping heart rate, breathing rate). Sleep and movement, the
  weights, the 56-day ranking, the cuts, the cycle adjustment and every override stay as in rule A.
- Each variant is `DailyFigureAge.Parameters.production` with one new value; R0 is production itself.
- The reference reads only earlier nights (no look-ahead).

### B.3 Candidates (3)

Let z be one of the night's heart z's as the engine gives it (the lagged robust baseline's, t−21…t−7) and m its mean over the
**reference nights** among the previous 7 calendar days (t−7…t−1): nights with a finite value of that z, not acute yellow, and
without a label of the engine's baseline exclusions (`EngineParameters.Baseline.excludedLabels`: EXOGENOUS, TRANSIENT_IMMUNE,
TRAVEL, ALTITUDE, FEELING_UNWELL). At least 4 such nights, otherwise that z is no reading for the night (the part renormalizes
over what is present, as rule A does when a z is missing).

| Id | Heart z used | `heartReferenceWeight` |
|---|---|---|
| R0 | z (today's rule, production) | 0 |
| R7 | z − m: last night against the person's own last 7 nights | 1 |
| RH | z − 0.5·m: the reference half-way between the two | 0.5 |

Constants: `InsightsConstants.FigureAge.recentReferenceNights` = 7, `recentReferenceMinimum` = 4 (lab only; read only when the
weight is not 0).

### B.4 Metrics (null run for the dependence; null and acute runs for the events; steady period)

- **Dependence on the slope.** On mornings that are not strain mornings (acute yellow, or a red night in the last seven: the
  override makes those old under every B rule, and every Recover morning is one), the table of the age (child, middle, old) against
  the production tier (Go, Steady, Care): the child and old shares conditional on each tier, and the plug-in **mutual information**
  I(age; tier) in bits from the pooled counts. 0 means knowing the tier tells nothing about the age.
- **Face validity** (section 43.D3's events, same definitions): old after 3+ drinks, after a short night, after a late night; child
  from the third night of a good-sleep streak; old after a TRAINING night; old on infection cluster nights (acute run); child on
  the two nights after a cluster.

### B.5 Objectives (binding on the Apple Watch panel of the tuning seeds)

- **Lower dependence:** I(age; tier) ≤ 0.75 × R0's.
- **Face validity within bounds of R0** (points of share):

| Morning | Level | Bound |
|---|---|---|
| After 3+ drinks | old | ≥ R0 − 10 |
| After a short night | old | ≥ R0 − 10 |
| After a late night | old | ≥ R0 − 10 |
| Good-sleep streak, third night on | child | ≥ R0 − 10 |
| After a TRAINING night | old | ≤ R0 + 5 |
| Infection cluster nights | old | ≥ R0 − 10 |
| The two nights after a cluster | child | ≤ R0 + 5 |

### B.6 Tie rule

Among R7 and RH, those meeting B.5; the lower mutual information wins, but R7 wins whenever its mutual information is within 10%
of the other's (it is the standard daily HRV reading and the cleaner story). None → R0 stays. (`ReferenceAssessment.select`.)

### B.7 Confirmation (holdout seeds)

The selected rule must keep I(age; tier) ≤ 0.85 × R0's on the same holdout seeds and pass every face-validity bound. Otherwise R0
stays.

### B.8 Who decides

Roger decides whether a confirmed rule replaces rule A (a new `DailyFigureAge` version, section E.5), before phase 2 shows the
age (plan R4: "must run before phase 2 shows the age").

## C. The strain day (R3)

### C.1 Question

On a strain morning should the age stay forced old (as shipped), or follow its own score, never a child?

### C.2 Constraints

The slope keeps its steep step on acute yellow and red nights (strain is what the slope means that day; plan R3). Under C1 a strain
morning still never enters the history; an unwell or travel label decides it as on any day (old, middle); without a score it stays
old. Every other morning is bit for bit C0's (structural check S3).

### C.3 Candidates (2)

| Id | Rule | Parameters |
|---|---|---|
| C0 | Forced old (production) | production |
| C1 | The score ranked like any day, child → middle, no cycle shift | `strainDayScored` = true |

### C.4 Metrics (Apple Watch binding; null and acute runs together; steady period)

The level split child / middle / old on acute yellow nights, on red nights, on the six nights after a red night (neither yellow nor
red), on all three together, and on every other morning.

### C.5 Recommendation rule (the decision is Roger's)

Recommend C1 when, on all strain mornings together, old stays ≥ 50% and middle reaches ≥ 20% (child is 0 by construction); else
recommend C0 (the change would be too small, or would make strain look ordinary). The holdout reports the same split; the
recommendation stands only if it holds there too. (`StrainRecommendation.recommendsScored`.)

### C.6 Who decides

Roger, on the PC1 table: C1 reverses part of his answer of 10 November, so the run only recommends.

## D. The common yardstick (plan section 1)

Measured for today's picture (A0, R0, C0) and for the selected combination (A.6, B.6 and C.5's recommendation), on every panel.

### D.1 Coverage

A picture is one cell of age (child, middle, old) × slope (downhill, flat, gentle, uphill, steep): 15 cells. Per person, in each
consecutive 28-night block of the steady period with at least 14 mornings that have both an age and a tier, the number of
distinct cells; reported as median (P10–P90) over blocks, with the share of mornings in each cell and the number of cells seen.

### D.2 Independence

The one pair of parts the lab can measure: the age against the slope (the mutual information of D.1's cells). The spirit copies
the slope until item 1's Step C, and the sky is hourly and not simulated, so the other pairs are not measured here (Step C carries
its own check, lr-inspect section 6f).

### D.3 The sense table

| Slope | Child | Middle | Old |
|---|---|---|---|
| Downhill | A clearly strong week and a good night: the easiest day | A clearly strong week; last night was ordinary | A clearly strong week, but a short or hard night: tired legs on a kind road |
| Flat | A good week and a better night than usual | A good week, an ordinary night | A good week, but a short or hard night |
| Gentle | An ordinary week and a better night than usual | An ordinary week, an ordinary night (the most common picture) | An ordinary week and a short or hard night |
| Uphill | A week below the person's usual, but last night went well | A week below usual, an ordinary night | A week below usual and a hard night |
| Steep | **Never** (strain tonight; no child's day has an honest story) | Strain tonight, yet an ordinary score (C1 only): the body is working on something | Strain tonight: the hardest picture |

Steep is the Recover tier, which only an acute yellow or a red night gives (`StatusItem.tier`), so it is always a strain morning:
under C0 it is old, under C1 old or middle. **A morning in the never cell is a defect in the rules**, reported in PD1, not a result.

## E. Populations, seeds, verification, commands and what follows

### E.1 Populations and seeds

- Panels: the daily age's (`DailyAgeEvaluation.Panel`): Apple Watch only (binding), WHOOP-format nights (reported), and the TS-6
  realism variants V1a (Apple Watch, realistic wear) and V7 (WHOOP, every passing mechanism) as a robustness read (null run only,
  reported, never binding).
- Tuning seeds 20260923–25 (`--preset full`, 120 people, 2–3 years each) select; holdout seeds 20260926–28 (`--preset holdout`)
  confirm the tuning selection without reselecting. The production engine's own null run and (on the two production panels) acute
  run; every candidate reads their day traces offline, so one engine run per user and panel serves every candidate.
- Linux previews first, then Roger's Mac for the official numbers (CLAUDE.md).

### E.2 What is reported (section 44, marker `replay-results-picture-combinations`; holdout 44h., marker
`replay-results-picture-combinations-holdout`)

44.A run information; 44.PA1 every downhill candidate with O1–O5; 44.PA2 the selected one by group, before and after, and the age
on its mornings; 44.PB1 the age against the tier with mutual information for R0, R7, RH; 44.PB2 face validity; 44.PC1 the strain
split for C0 and C1; 44.PD1 coverage and independence for today and the selection, every panel; 44.PD2 the sense table with each
cell's share; 44.PR the realism variants; 44.S the structural checks; 44.N the selection and the holdout command. Every candidate
appears in every table that measures it, "preregistered in this document, unchanged".

### E.3 Structural checks and how section 37 is protected

- **S0:** R0 + C0 is the shipped rule; PB2's R0 column equals section 43.D3's rule A row on the same seeds and panel (read by hand
  against section 43).
- **S1:** every downhill morning of every candidate on every panel is a production Go morning, not acute yellow and outside the
  seven-night red window (counted in `DownhillStats.violations`).
- **S2:** downhill ≤ Go for every candidate and panel.
- **S3:** C1's split on every non-strain morning equals C0's.
- **Section 37.** No engine code is touched by any candidate: the run uses the production engine and reads its traces, so section
  37's tables and 37.Ω's budgets are those of the engine as it is (the same seeds give the same section 37). The budgets read red
  events, pushes and findings, never the tier or the daily age, so no candidate can move them. Tables 37.P and 37.Z count the four
  `StatusTier` values: Go = downhill + flat by S1–S2, so their shares and tier changes are unchanged; changes between downhill and
  flat are picture changes, reported in PA1–PA2 (runs), not tier changes. If a part is adopted, Stage B keeps this true by
  construction: the downhill is derived where the slope is drawn (SceneEngine), the four-tier `StatusTier` and every ModelEngine and
  AgeEngine output stay bit for bit (their fingerprint tests unchanged), and the daily age is versioned on its own.

If S1–S3 fail, it is a defect, not a result, and nothing else is read.

### E.4 The instruments (Stage A, built before approval, tested on hand-made traces only)

- `Sources/EngineReplayLab/PictureCombinations.swift`: `SlopeMorning`, `PictureSlope`, `DownhillCandidate` (part A),
  `PictureAgeVariants` (parts B and C as `DailyFigureAge.Parameters` variants).
- `Sources/EngineReplayLab/PictureCombinationsMetrics.swift`: `DownhillStats`, `AgeSlopeTable` (conditional shares, mutual
  information), `StrainSplit`, `CoverageStats`, `PictureSense`, and A.5–A.7, B.5–B.7, C.5 as pure functions.
- `Sources/EngineReplayLab/PictureCombinationsEvaluation.swift` and `ReplayReport+PictureCombinations.swift`: the run and section 44's
  writer.
- `Sources/Insights/FigureAge/`: the two lab-only parameters (`heartReferenceWeight`, `strainDayScored`), off in production.
- Tests: `Tests/EngineReplayLabTests/PictureCombinationsTests.swift`, `Tests/InsightsTests/DailyFigureAgeVariantTests.swift`.
- The CLI flag `--picture-combinations` refuses to run without `--approved`.

### E.5 Versions if a part is adopted (Stage B, only with Roger's approval of that adoption)

- A: a fifth `SlopeTier` case `downhill` (additive; an older build reading it falls back to the flat), the rule in SceneEngine (or
  AgeEngine if it must travel with the status), SceneEngine and SceneRendering bumps with their fingerprints, a CHANGELOG line;
  the picture work of plan item 2, steps 3–4.
- B and C: `DailyFigureAge` 1.0.0 → 1.1.0 with the adopted parameters as production, its goldens moved and explained, the shadow
  record's version, a CHANGELOG line, the design note and spec §10.2.
- Nothing else moves; a fingerprint that moves unexpectedly is a defect to explain.

### E.6 Commands (after approval only)

Linux preview (informal; to a scratch file, then copied without the marker lines into `docs/replay-previews-linux.md`):

```sh
swift run -c release EngineReplayCLI --picture-combinations --approved --preset full --output <scratch>.md
swift run -c release EngineReplayCLI --picture-combinations --approved --preset holdout --selected <A>,<B>,<C> --output <scratch>.md
```

`<A>,<B>,<C>` is the tuning run's selection, printed in 44.N (for example `G5,R7,C1`; `A0` for no downhill).

Official, on Roger's Mac, on the work branch:

```sh
swift run -c release EngineReplayCLI --picture-combinations --approved --preset full --output docs/replay-results.md
swift run -c release EngineReplayCLI --picture-combinations --approved --preset holdout --selected <A>,<B>,<C> --output docs/replay-results.md
```

Never run for this work: any command that writes another flag's section of `docs/replay-results.md` (section 37 `--final`, section
43 `--daily-age`, section 20.5, …); `--preset smoke` over a population before approval.

### E.7 Order of work

1. Roger approves this document (below). Until then nothing runs.
2. The Linux preview of the tuning seeds, then the holdout with the printed selection; `docs/progress.md` in the same commit.
3. The Mac run; the analysis beside the generated section.
4. Each part explained to Roger in plain Chinese; Stage B only with his approval of that adoption.

## Approval

Approval: **Roger, 11 November 2026** ("可以啊，按照要求计划继续做", in answer to "回一句'可以'，我就让 Opus 开始跑"). Approved as
written; the grid, the objectives and the tie rules above are fixed from this commit on. Sections A–E may now run.
