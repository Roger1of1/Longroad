# Clarity pass, lane B: AgeEngine 3.8.0

Dated 25 December 2026 in UTC (the evening of 24 December in Seattle). Branch `claude/clear-age-engine`, cut from
`claude/clear-first-minute` at `5f2d97c1`. The specification is the
[plan](../plans/2026-12-24-clear-first-minute.md), section 4 and 6.2 (D-UI-25).

## What this lane builds

The body-age formula of AgeEngine 3.8.0, all of it or none of it:

1. One discount per signal instead of two judgements and an age factor; the FRIEND treadmill medians instead of the HUNT means;
   the last cardio fitness reading holds for 90 days.
2. One rule for when there is a number, and the first number on the day the rule is met.
3. The change reaches the shown whole number at the first settlement after the update, once.
4. What reads the number: the weekly chart, the replay lab, Methods, the specification, the sample person.

It does not build the page: that is lane A (`claude/clear-body-age`). It adds two states without a number to it, after lane A's
work is on `claude/clear-first-minute`.

## State

- Done: this note; the [preregistration](../plans/2026-12-25-age-engine-3-8-preregistration.md), before any code, and its amendment
  (section 10); **AgeEngine 3.7.1**, the rule for when there is a number, on today's arithmetic.
- Next: 3.8.0, the four changes of the arithmetic, with their tests.
- Open: the chart; the replay lab; the rest of Methods; the specification; the sample person; the page's two states; the full checks; the
  review of the whole diff.

## Decisions

1. **The simulation shows both formulas on the same people.** The rows named `OLD` in `tools/age-sim/watch_error.py` are the old discounts
   with the new reference, not today's formula, and no row said how many read 5 or more years younger. A last block prints today's
   formula with its own reference beside 3.8.0. The lines that were there print the same figures as before.
2. **Two versions, two steps.** 3.7.1 is the rule for when there is a number (plan 4.3) on 3.7.0's arithmetic; 3.8.0 is the four changes
   of 4.1. If Roger says no to the formula, the branch up to the last 3.7.1 commit is what ships: the plan's 4.8 wants the state "no
   cardio fitness reading" in that case too.
3. **The first weeks' sleeping heart rate is the nights' mean** (preregistration, section 10). Without it the first number would have
   come after 15 nights instead of 7, and never for someone who wears the watch three nights a week.
4. **Someone without a number is asked for at every written settlement**, not once per cycle: the day's first settlement can be provisional,
   and the second one brings the scored night. The event log gets a row only when the answer changes, because `ageWeekly` events are never
   deleted and the page reads the latest.
5. **The integer lag and the body shape are stored only by a week with a released number.** Before, a calibrating week saved both rows
   unchanged but with the new engine version on them. The one-time change of 3.8.0 is recognised by that version, so a week without a
   number must not touch the row.
6. **Cardio fitness is named before the nights** when both are missing: the sentence for the nights promises a body age after a week.
7. **The report's haze sentence** said "Body age is still calibrating". It also stands for somebody whose last fitness reading is too old
   now, so it says "Body age is waiting for more readings". Nothing in the app shows this sentence yet; it is stored with a report.

## Checks

| Command | Result |
|---|---|
| `python3 tools/age-sim/golden.py` | the ten people of the plan's 4.5, the sample person and today's two goldens, as the plan has them |
| `python3 tools/age-sim/simulate.py`, `watch_error.py` | the plan's 4.4, and the table of the preregistration's section 5 |

## For the Mac round and the phone

Nothing yet.
