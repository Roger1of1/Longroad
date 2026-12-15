# Template: Replay Preregistration

*Template, 1 November 2026. The structure follows the two 30 October drafts,
[the behaviour week's Sunday night](../2026-10-30-behavior-week-sunday-night-preregistration.md) and
[the SWC early phase after a cold-start reset](../2026-10-30-swc-early-phase-cold-start-preregistration.md), and section 6.2 of the
[phase 7 plan](../2026-09-25-phase7-algorithms-and-data.md). Section 7 is EV-5 in the
[backend and prediction research](../../research/2026-11-01-backend-and-prediction-research.md) (section "Illness detection: a
two-night RHR rule matched machine learning, and real-time trials lose specificity").*

**How to use it.** Copy this file to `docs/plans/<date>-<change>-preregistration.md`. Fill in every section before any code change
and before any replay of a candidate, commit it, and ask Roger to fill in the Approval line. After that, the objectives,
constraints, candidates, grid and tie rules are not changed once results have been seen (CLAUDE.md; phase 7 plan 6.2 item 1). A
change needs a new preregistration with new seeds. Delete the hints in italics once a section is filled in.

Section 7 is required whenever the change touches a layer that can push or notify (acute, confirmation, long-term, behaviour) or
whenever the document reports detection. Elsewhere, write "Not applicable" there, with the reason. For a readiness or energy signal
scored against later outcomes, use the [validation-targets template](validation-targets.md) as well.

---

*In the copy, replace the title with `# Preregistration (Draft): <what changes, in one line>`, delete everything above the rule,
and keep these lines under the title:*

Date: ____. Base: `<branch>` at `<commit>` (ModelEngine ____, AgeEngine ____, SceneEngine ____).
Status: **DRAFT, awaiting Roger's approval.** Nothing in sections 6–10 is implemented or run until the Approval line at the end is
filled in. This document was written before any code change and before any replay of the candidate; no number in it comes from a
run of the candidate.

It follows CLAUDE.md (preregistration: objectives, constraints, candidates and tie rules are committed before any replay; the grid
is not changed after results), CONTRIBUTING.md ("Rulings and preregistration") and section 6.2 of the phase 7 plan. Models: ____. Source: ____.

## 1. Problem (traced in code)

*Quote the code with file and line numbers, then trace the mechanism step by step. Say where the rule came from (spec section,
ruling, plan task) and what reads the output. Say where the code differs from the wording of the audit or report that raised it.*

## 2. Hypotheses (declared before any run)

- **H1 (structural, must hold):** *which outputs can differ, on which rows, from when; every other output is bitwise identical.*
- **H2 (expected direction, reported, not required):** ____.

## 3. Candidates

| Id | Rule | Status |
|---|---|---|
| C0 | Current: ____ | Production (<engine> <version>) |
| C1 | ____ | Candidate |

Considered and not registered: *each with its reason.*

## 4. Versioning and contracts

- **Stage A (lab only, before any decision).** A variant entry point whose default is C0, so engine output does not change and no
  version is bumped. A new CLI flag and new `ReplayReport.Section` markers. New lab data variants are appended enum cases, and no
  existing run's random draws change (CONTRIBUTING.md: the lab's random stream numbers are append-only).
- **Stage B (only if section 8 says adopt and Roger approves adoption).** The default becomes C1: <engine> ____ → ____, the reason in
  the version's documentation and in the commit message. Storage changes are additive. Fingerprints: *which are expected to move and
  which to stay; a value that moves unexpectedly is a defect to explain, not a new constant.* The same commit adds a line to the
  "Changed outputs" list in CHANGELOG.md (TS-5). Spec sections that change: ____.

## 5. What does not change (bitwise)

*List the outputs, layers and packages that must stay bit for bit, and on which histories.*

## 6. What is measured

- **Presets and seeds** (phase 7 plan 6.2 item 2): tuning seeds 20260923–25 (`--preset full`), holdout seeds 20260926–28
  (`--preset holdout`); Apple-Watch-only rows `apple` and `apple-holdout` on the same seeds. A selection reads the tuning seeds
  only; the holdout seeds confirm.
- **Current:** C0 on the same population and seeds.
- **Scenarios:** ____ *(the null `ReplayScenario.Effects.none` and the injection scenarios used; any new data variant)*.
- **Windows and metrics:** ____ *(by reference to their definitions: phase 7 plan section 6.3 for alert counts, R-P7-H3 for tier
  stability, the section 37 tables)*.

## 7. Evaluation design (Nestor et al. 2023; EV-5)

Evaluation design can inflate detection results. In Nestor et al.'s data, AUROC fell by 0.057 from a random split to a prospective
one, and adding week of year let a retrospective test beat the deployed model by 0.302
([Nestor et al. 2023](https://doi.org/10.1016/S2589-7500(23)00045-6)). Specificity is the cost to watch: in the randomized COVID-RED
trial, wearable-plus-symptom alerts came earlier, but day-level specificity fell to 38–50 %, against 93–97 % for symptoms alone
([Zwiers et al. 2025](https://doi.org/10.1371/journal.pone.0325116)). Nestor et al. set four criteria for a credible detection
claim. The lab's paired null and injection runs meet most of them by construction; the gap was explicit rows for always-healthy
users and for look-alike events (research report, EV-5). Fill in the last column of each table. "Met by construction" needs the
reason.

### 7.1 The four criteria

| Criterion (Nestor et al. 2023) | In the replay lab | On real data (lr-inspect, a pilot) | How this preregistration meets it |
|---|---|---|---|
| 1. The latest training data predate the earliest test data. | Candidates and thresholds are chosen on the tuning seeds and confirmed on the holdout seeds. The engine runs each user night by night, so no decision on night t reads a later night. Anything fitted (a calibration, a quantile) uses only nights before the one it is applied to. No candidate reads the lab's truth: the injection schedule, `NightPlan.seasonal`, the true cycle phase. | The tuning period ends before the evaluation period starts. No random split of days or nights. No calendar feature (week of year, season) unless it is known at issue time and declared here. | ____ |
| 2. The evaluation period is not cropped around events. | Alert rates are counted over each user's whole active period: red events per active person-year and no-meaning pushes per person-year (phase 7 plan 6.3), never only in windows around injected events. Detection is always reported beside the alert rate it costs, from the same runs. | Day-level specificity over all participant-days; detection with its alert rate. | ____ |
| 3. Participants who never test positive stay in. | The null run (`Effects.none`, no injected infection) is the always-healthy population. Every rate is computed over all its users, and the per-user distribution is reported (table AB's per-user red-event rate). No rate is computed on infected users only. | Participants with no illness tag stay in every rate and every denominator. | ____ |
| 4. The condition is told apart from look-alikes with similar signs. | Every null table carries the look-alike rows of 7.2. | Labelled look-alikes get the same rows: WHOOP Journal alcohol, vaccine and travel answers, TRAVEL, TRAINING and LUTEAL nights. | ____ |

### 7.2 The null set: always-healthy users and benign look-alikes

Each row reports, for C0 and each candidate: red events and yellow clusters per active person-year and per 100 look-alike events
(or nights), the share of red nights with that cause beside its base rate among all residual nights (table F's ratio), and
"something's off" days (table Y).

| Row | In the lab today | Required |
|---|---|---|
| Always-healthy users | The null run; table AB's per-user red-event rate | The red-event rate over all users, and the share of users with at least one red event in the run |
| Alcohol | `NightPlan.drinks` in the null; table F "窗内饮酒" and "窗内 ≥2 夜饮酒" | Yes |
| Hard training | Training load from daytime strain (`PhysiologyModel`); table F "大强度训练" | Yes |
| Luteal nights | Bull cycles (`NightPlan.lutealWeight`); table F "当夜黄体期"; table V by sex × record status × phase | Yes |
| Vaccination | Only in the injection scenario (`Effects.acute`, `EffectSchedule.vaccineAnchors`: 3-night clusters, about 90 nights from each infection); none in the null | Yes: either a vaccination-only null variant (an appended case whose vaccine clusters equal those of `Effects.acute`), or the vaccine clusters of `Effects.acute` reported apart from the infections, with R3's relabel |
| Others | Travel, hot nights and holidays (table F); altitude and daylight-saving changes (table W); late caffeine and late workouts (`BehaviorTruth`) | When the change touches their handling |

A candidate that gains lead time or sensitivity by loosening the secondary gate shows these rows first: both studies above argue
against it (research report, EV-5).

## 8. Budgets and decision rule (fixed now)

- **Hard budgets:** the owner's budgets in phase 7 plan 6.2 item 4 (red events, infection detection, no-meaning pushes, the
  long-term and behaviour layers), with their holdout tolerances, compared as unrounded point estimates (R-P7-C5). *Name each
  budget the change can move; show structurally (section 5) that the others cannot move.*
- **Look-alike constraint (optional, declared now or not at all):** ____ *(for example: no row of 7.2 rises above C0 by more than
  ____ per active person-year)*.
- **Structural checks:** S0, C0 reproduces the recorded section for the same seeds; S1…, ____. If one fails, it is a defect, not a
  result, and nothing else is read.
- **Decision:** adopt C1 if and only if ____. Ties (6.2 item 5): a difference below 0.5 percentage points (detection) or 0.05 per
  person-year (rates) is a tie, and the smaller change wins. If a constraint fails, C1 is not adopted: stop and report to Roger.
  Nothing is changed after seeing results; a new attempt needs a new preregistration with new seeds.
- **Recording** (6.2 item 6): the new section lists every candidate in every table, the rows of 7.2 included, and states
  "preregistered in `docs/plans/<this file>`, unchanged".

## 9. Commands

*The flag and its sections are written in Stage A. Name the new section markers. Linux preview, informal, written only to a scratch
file (`docs/replay-previews-linux.md` gets a copy without the marker lines). Official numbers come from Roger's Mac on the Stage A
work branch. List the commands never to run for this work, as the 30 October drafts do: any command that writes an existing record
section of `docs/replay-results.md` (section 37, section 20.5, another flag's own section).*

## 10. Order of work

1. Roger approves this document (Approval line below). Until then it is a draft and nothing runs.
2. Stage A on a `claude/...` work branch: the variant and its tests, the flag and the markers, the Linux preview, and
   `docs/progress.md` in the same commit.
3. The Mac run; the analysis goes beside the generated section.
4. The decision by section 8, explained to Roger in plain Chinese. Stage B only with his approval of adoption. A merge into `main`
   only with his explicit approval of that action, after the Mac validation (CLAUDE.md).

## Approval

Approval: ____________________ (Roger; date). Until this line is filled in, this preregistration is a draft and nothing in
sections 6–10 runs.
