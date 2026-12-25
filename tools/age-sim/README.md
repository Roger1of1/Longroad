# How far body age moves from real age

Four small scripts behind the body-age change of AgeEngine 3.8.0 (docs/plans/2026-12-24-clear-first-minute.md, section 4; the fitness
reference is checked in docs/research/2026-12-24-fitness-reference-check.md). They need Python 3 with numpy, read nothing from the app and
use made-up people only.

- `simulate.py`: today's formula and the proposal for simulated wearers, by age and sex: mean, spread, how many read within 1, 2 and 4 years of
  their real age. Its first line reproduces two of the engine's golden values.
- `watch_error.py`: the same with other assumptions about how far the watch's fitness reading is off. Its last block reads the same people with
  today's formula and with the proposal: the table of docs/plans/2026-12-25-age-engine-3-8-preregistration.md.
- `golden.py`: the expected values for the engine's tests, term by term.
- `everyday.py`: two short tables of the same people for the decision: how often the number falls on the real age, and what everyday people
  read, today beside the proposal.
