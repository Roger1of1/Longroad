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

- Done: this note; the [preregistration](../plans/2026-12-25-age-engine-3-8-preregistration.md), before any code.
- Next: the engine and its tests.
- Open: the inputs, the service and the chart; Methods; the specification; the sample; the page's two states; the full checks; the
  review of the whole diff.

## Decisions

1. **The simulation shows both formulas on the same people.** The rows named `OLD` in `tools/age-sim/watch_error.py` are the old discounts
   with the new reference, not today's formula, and no row said how many read 5 or more years younger. A last block prints today's
   formula with its own reference beside 3.8.0. The lines that were there print the same figures as before.

## Checks

| Command | Result |
|---|---|
| `python3 tools/age-sim/golden.py` | the ten people of the plan's 4.5, the sample person and today's two goldens, as the plan has them |
| `python3 tools/age-sim/simulate.py`, `watch_error.py` | the plan's 4.4, and the table of the preregistration's section 5 |

## For the Mac round and the phone

Nothing yet.
