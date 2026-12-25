# The focus button names its minutes: a session's first stretch is no longer drawn

Date: 25 December 2026 (Seattle). Branch: `claude/clear-first-minute`. Experiment 1.2.0 → 1.3.0, protocol tag `rhythm-2x2-v1` → `rhythm-2x2-v2`.
Status: sections 1 to 5 were written and committed **before** the simulations of section 5 were run; section 6 holds what came out: everything passes on Linux. The Mac's
official run is still to come.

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
- *Added on 25 December, about 12:25 PST, after a review; sections 3 to 6 are not touched by it.* **A press hands over the minutes the button showed**, and the first stretch has them. The button reads
  the day a moment before it is pressed, and on the first look of a morning the settlement can turn the hill in between: "Focus 40 min" would have begun 25. When the two differ, that
  stretch has no level (nil, also where a winner is settled); the walk after it and the later stretches are planned for the new hill, and drawn as before. No drawn unit, no probability and no
  simulation changes: in the simulations nobody presses a button.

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

Run on Linux on 25 December 2026, from 11:33 to 11:48 PST, on the code of commit `924007ee`, which carries sections 1 to 5: first the 120-sequence version, then 1,000 sequences on
the whole grid. **All five criteria hold at every point, and nothing that would have stopped this came up.** The bound is 7.1% for 1,000 sequences. The full tables are in
[replay-previews-linux.md](../replay-previews-linux.md), section 45; the official numbers are the Mac's, still to be run.

| | Before (`rhythm-2x2-v1`, Mac) | Now (`rhythm-2x2-v2`, Linux) |
|---|---|---|
| Simulations 1 and 2, false verdicts with the gate, the highest of the grid: walk / reading length | 4.5% / 0.8% | 4.1% / 1.9% |
| Simulation 1, without the gate: reading length, the highest | 2.8% | 4.7% |
| Simulation 2, without the gate: reading length, the highest (only reported) | 17.9% at h = 0.02 | 8.1% at h = 0.01 |
| Simulation 3, answering depends on the state: walk / reading length | 4.3% / 3.5% | 4.9% / 4.4% |
| Simulation 4, a true effect called "probably no difference" | 0.7% / 0.5% | 0.8% / 0.6% |
| Simulation 5, "probably no difference" reached at 365 units | 87.8% / 86.9% | 88.7% / 87.4% |

- **Where it can speak.** At h = 0.005 and 0.01 there are 56 to 82 looks a sequence that can speak. At h = 0.02 there are 24 in simulation 1 and 0.1 in simulation 2; at h = 0.03 none.
  Where people stop that early, the comparison now says nothing within the year. Before, only the reading length had enough units there, from its first stretches, and the gate held it back
  in every sequence; the walk, which never counted a first stretch, had too few then as well. (Corrected on 25 December after a review: this paragraph had said that the walk could still
  be spoken about.)
- **The quick version's risk stays 0.01**, by the rule of section 5: in simulation 2 the reading length's false verdicts without the gate are 8.1% there and 5.6% at h = 0.005.
- **The weekly job's own example** (70 days with three stretches read a day; `ExperimentAnalysisJobTests`, which runs only on a Mac) was worked through on Linux with the pure packages. The reading
  length has 140 units there instead of 210, and both conclusions still come in the same weeks: the ten-minute walk "helps", the reading length "probably no difference".
