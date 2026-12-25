# The focus button names its minutes: a session's first stretch is no longer drawn

Date: 25 December 2026 (Seattle). Branch: `claude/clear-first-minute`. Experiment 1.2.0 → 1.3.0, protocol tag `rhythm-2x2-v1` → `rhythm-2x2-v2`.
Status: sections 1 to 5 were written and committed **before** the simulations of section 5 were run; section 6 holds what came out.

**Where this comes from.** Three first-time readers did not know what "Start focus" with an open book was; all three would touch "Focus 40
min" with a timer ([A clear first minute](2026-12-24-clear-first-minute.md), 3.10 (i) and 3.12 (g)). Roger said yes on 25 December 2026,
about 11:14 PST ("三件事都按建议"). This paper is about the one thing those words change underneath.

## 1. The problem

The button names the length before it is pressed. With the personal comparison on, which is the default, the first stretch was drawn: 25 or 50
minutes at random, whatever the day. The button would say 40, the day's own length, and the session would run 25 or 50.

## 2. The rule

**A session's first stretch has the day's own length: the one the button names. The walk after it and every later stretch are drawn as
before.**

- The day's own length is `ExperimentContext.fallbackRhythm`'s: the person's own times from Settings, else the walk rhythm table for the
  day (Go 50, Steady 40, Care 30, Recover 25), with a settled comparison's winner in it. The button and the planner read the same rule
  (`PersonalRhythm.resolve`).
- In the comparison's record that stretch is outside the reading-length factor (its level and probability are nil), like a factor that went
  back to the table. The analysis needs no change: a treatment is centred on the unit's own probability, so this stretch's column is 0, and
  the next stretch's carry-over of it is 0 too; "first stretch" was always a column of the regression. The analysis tag stays `analysis-v2`.
- Sessions from before keep their own probabilities, so units of both protocols go into one analysis.
- While a workout is recognised the session has no stretches, and the button says "Start focus".

## 3. What it costs

The reading-length comparison now learns from the second stretch on, as the walk comparison always has.

| Stretches read in a session | Units for the reading length before | now |
|---|---|---|
| 1 | 1 | 0 |
| 2 | 2 | 1 |
| 3 | 3 | 2 |
| 4 | 4 | 3 |

A person who always stops after one stretch teaches the comparison nothing, and gets the day's own length every time. A person who reads two
or more a day waits longer for a verdict: at one session of two stretches a day, 60 units take 60 days instead of 30, against a floor of
56 days either way.

## 4. What was considered and not done

- **Draw first and name the drawn length.** People may start more readily on 25 than on 50, so the stretches that do get started would no
  longer be alike, and the comparison would answer the wrong question. The number would also change from one look to the next for no reason
  a person can see.
- **Draw the first stretch only where no minutes are named** (the widget, Siri). The same press would give two lengths by where it was made.
- **Switch the comparison off.** Not needed: the later stretches can still be compared honestly.
- **Leave the minutes out.** That is the button people did not understand.

## 5. The checks, written before they were run

The stopping and answering simulations of phase 7 Task 9 (`Tests/ExperimentTests/AttritionNullSimulationTests.swift`; plan of 25 September
2026, Task 9, ruling R-P7-B9; results in `docs/replay-results.md`) are run again on the new planner.

**Unchanged:** the made-up person (a session on 85% of days, 2 to 4 stretches meant, day effect AR(1) 0.3 with SD 0.5, noise SD 0.85), the
stopping risks h ∈ {0.005, 0.01, 0.02, 0.03} a minute with ×1.5 for a 50-minute stretch and ×2 in a bad state, the looks (days 56, 63, …,
364), α = 0.05, the bound α + 3·√(α(1 − α)/N), and the five criteria:

1. Stopping depends on the length only: false verdicts, with and without the gate, within the bound.
2. Stopping depends on the length and the state: false verdicts **with** the gate within the bound; without it, reported.
3. Answering depends on the state only: false verdicts within the bound, and the gate blocks nothing.
4. A true effect of 0.6 points is called "probably no difference" within the bound.
5. With no effect, "probably no difference" is reached at 365 units in at least 80%.

**Changed, because the first stretch no longer counts:**

- *Where the checks on the check stand.* The simulation also asks that the comparison can speak at all (at least 5 looks a sequence with 60
  units on 56 days) and that the gate visibly blocks the reading length (at least 90% of sequences at the last look). At the harsh end
  few sessions outlive their first stretch, so within the year no factor reaches 60 units and nothing is ever claimed. These two are therefore
  asked for at h = 0.005 and h = 0.01 only. At h = 0.02 and 0.03 the bound on false verdicts is asserted and the looks are reported.
- *The quick version's risk* (12 sequences, the default suite) follows the rule it always had: the point of the grid where the reading
  length's false verdicts without the gate are highest in simulation 2, taken from the 1,000-sequence run, among the points that can speak;
  on a tie the larger h. Until that run it is 0.01.
- *The 120-sequence version* keeps h = 0.01 and 0.02.

**What would stop this:** a false-verdict rate with the gate above the bound at any point, criterion 4 or 5 failing, or no look that can speak
at h = 0.005 or 0.01. Then the first stretch stays drawn and the button carries the timer without minutes until it is solved.

**Seen before this was written:** the default suite's quick run of the new planner at h = 0.02 with 12 sequences. Simulations 1, 3, 4 and 5
passed; in simulation 2 there was no look that could speak, which is why the first change above exists. Nothing else has been run.

Linux numbers are previews and go to `docs/replay-previews-linux.md`; the official run is the Mac's:
`DV_SLOW_TESTS=1 DV_EXPERIMENT_MC_FULL=1 swift test --filter AttritionNullSimulationTests` (about 20 minutes).

## 6. What came out

Not run yet.
