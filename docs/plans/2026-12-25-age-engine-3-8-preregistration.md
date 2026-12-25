# Preregistration: the body-age formula of AgeEngine 3.8.0

Date: 25 December 2026 in UTC (the evening of 24 December in Seattle). Branch: `claude/clear-age-engine`, cut from
`claude/clear-first-minute` at `5f2d97c1` (ModelEngine 2.19.0, AgeEngine 3.7.0, SceneEngine 3.14.0).
Status: written and committed **before any code of the change**. No candidate has been implemented in the app. Every number below
comes from the paper named in section 4 or from simulated people. **This lane has not read any real person's inputs, stored number
or new number**, and nobody computes one before this file is committed.

It follows CLAUDE.md (preregistration: objectives, constraints, candidates and tie rules are committed first; nothing is changed
after a result is seen) and carries out section 4 of [A clear first minute](2026-12-24-clear-first-minute.md) (D-UI-25), which
says what is built. This document fixes what is counted as success, what would stop it, and what is not claimed.

## 1. Objective

Body age should be **the formula's own answer**, once, in plain sight: it compares a person's cardio fitness, sleeping heart rate,
sleep regularity and, from age 50, walking speed with typical people of the same age and sex.

Today it does two things nobody asked for:

1. **It pulls everyone toward the real age twice more than it says.** After the overlap between the signals has been taken out
   (r), every signal is discounted again (w, 0.5 to 0.6), and the sum is multiplied by a factor that falls with age (s, 1.0 to
   0.7). w was a judgement. s converts a difference in age into years of life left, which an age is not.
2. **It compares fitness with people fitter than its users.** The HUNT means are Norwegian adults, 6 to 10 mL/kg/min fitter at every
   age than the US registry. The typical US wearer therefore reads about two years older than they are.

The objective is not a wider spread, a younger number or a more pleasing one. The spread that comes out is what the formula gives
when the two extra steps are gone.

## 2. What changes, and nothing else

| | 3.7.0 | 3.8.0 | Why |
|---|---|---|---|
| Second factor per signal (fitness, sleeping heart rate, sleep regularity) | w = 0.6, 0.6, 0.5 | c = 0.8, 0.9, 0.8 | c says one thing: how well a watch reading stands for the true value. It is our judgement, not a measured quantity, and Methods says so. |
| Factor on the total | s(age): 1.0 under 45, 0.9, 0.8, 0.7 from 65 | none | Under proportional hazards the shift in effective age is about the same at every age (Spiegelhalter 2016). s stays in the step ladder (microlives), which is about life left. |
| Fitness reference | HUNT means (Loe 2013) | FRIEND treadmill medians (Kaminsky 2015) | Section 4. It is also the registry Apple names for its own Cardio Fitness levels. |
| Fitness without a reading in the last 28 days | counts 0 years | the last reading of the past 90 days counts | A winter without outdoor walks must not pull people back to their real age. |

**Unchanged:** the overlap factors r (0.90, 0.75, 0.85, 0.55) and their ranges; b = 0.09 and its range; every hazard ratio; the
sleep-regularity curve and its reference (81); the sleeping heart-rate references (60 men, 64 women); walking speed's weight by age (0
under 50, 0.3 from 50, 0.5 from 65), reference and hazard ratio; the caps on the inputs; the cap of 10 years; the weekly rhythm; the
whole-number lag.

**Refused before anything was computed:** any offset, multiplier or spread added for effect; a correction for the watch's error (it
would be in most people's favour); the registry's 2022 update (its medians are 1.5 to 4.6 lower and would flatter everyone).

**All four or none.** Dropping the discount without changing the reference would make the typical US wearer read about 3 years
older (simulated: centre +3.1, 31% read 5 or more years older).

## 3. The arithmetic

```
delta = clamp( V + H + R + W , -10 , +10 )

V = 0.90 x 0.80 x ln(0.87)/0.09 x (vo2 - ref(sex, age)) / 3.5      = -0.318313 years per mL/kg/min
H = 0.75 x 0.90 x ln(1.12)/0.09 x (hr - 60 men, 64 women) / 10     = +0.084997 years per bpm
R = 0.85 x 0.80 x ( lnHR(SRI) - lnHR(81) ) / 0.09                  from -0.520550 (SRI 89.8 and above) to +2.174327 (65.1 and below)
W = 0.55 x w(age) x ln(0.88)/0.09 x (speed - 1.3) / 0.1            w = 0 under 50, 0.3 from 50, 0.5 from 65
```

vo2 is clamped to 15 to 80 (after the lab offset), hr to 40 to 90, SRI to 60 to 95, speed to 0.8 to 1.6. A signal that is not counted
adds 0.

**The number shown** = delta rounded to the nearest whole year (halves away from zero), then the whole-number lag, then raised if
needed so that the real age plus the number is not below 18. (For someone who is not yet 18 the floor is their own age: the number
is never below 0 and is never raised above what the formula gives.) Body age = the real age in whole years plus the number shown.

**Fitness (vo2)** = the mean of the qualified readings of the last 60 days; if there is none, the latest qualified reading of the last 90
days; nothing older. "Qualified" and the heat rule are today's.

**When there is a number.** One rule for every reader:

- *No number* when fitness or the sleeping heart rate is not counted, or with fewer than 7 scored nights. This holds for people who
  have been shown a number before; what they were shown last is kept, not advanced.
- *"Early"* from there until the gate opens: 21 scored nights; 3 qualified fitness readings, 1 of them in the last 8 weeks; 4 valid
  weeks of sleep regularity; from age 50 also walking speed in 4 of the last 8 weeks (waived after 8 weeks without any, as today).
  The 8-week waiver for fitness is removed.
- *The first number comes on the day the rule is met*: while there is none, the estimate is worked out again once per new cycle
  instead of once a week.

**The first settlement after the update** shows the new formula's whole number at once, one time, past the lag. Stored weeks are not
rewritten; the weekly chart leaves out weeks from older versions.

**The range** is computed by the same rule from the new factors. It gets wider. It is stored and exported; it is not shown any more. No
expected value is declared for it.

## 4. The fitness reference

Kaminsky LA, Arena R, Myers J. Reference Standards for Cardiorespiratory Fitness Measured With Cardiopulmonary Exercise Testing: Data From
the Fitness Registry and the Importance of Exercise National Database. Mayo Clin Proc 2015;90(11):1515-1523,
doi 10.1016/j.mayocp.2015.07.026, Table 3: treadmill, measured VO2max, 50th percentile, mL/kg/min. Linear between the anchors, flat
outside them.

| Anchor age | 25 | 35 | 45 | 55 | 65 | 75 |
|---|---|---|---|---|---|---|
| Men | 48.0 | 42.4 | 37.8 | 32.6 | 28.2 | 24.4 |
| Women | 37.6 | 30.2 | 26.7 | 23.4 | 20.0 | 18.3 |

Read from the author manuscript twice by script and compared cell by cell:
[the fitness reference check](../research/2026-12-24-fitness-reference-check.md).

## 5. What it does to people, simulated

`python3 tools/age-sim/simulate.py` (200,000 simulated US wearers per age and sex, six ages, equal weights, fixed seed). Its first line
reproduces two of today's Swift goldens, so the arithmetic is the engine's:

```
golden 40M -2.449803497848324 expect -2.449803; 70M -2.2617052043972232 expect -2.261705
## B today, typical US watch wearer
ALL (equal weights) mean +2.0 SD 1.83 P5/25/50/75/95 -0.9/+0.8/+1.9/+3.2/+5.2 | |rounded|<=1 38% <=2 62% <=4 91% >=+5 9.1% <=-5 0.0% clamp 0.01%
## B new gains but HUNT reference (wrong)
ALL (equal weights) mean +3.1 SD 2.78 P5/25/50/75/95 -1.4/+1.2/+3.1/+5.0/+7.8 | |rounded|<=1 24% <=2 40% <=4 69% >=+5 31.0% <=-5 0.3% clamp 0.78%
## B PROPOSED: new gains + FRIEND reference
ALL (equal weights) mean +0.1 SD 2.89 P5/25/50/75/95 -4.5/-1.9/+0.0/+2.0/+5.0 | |rounded|<=1 40% <=2 61% <=4 88% >=+5 6.9% <=-5 5.0% clamp 0.07%
```

**The same table under other errors of the watch** (`python3 tools/age-sim/watch_error.py`, last block: 60,000 per age and sex, the same
people read by both formulas; an error of 4.5 mL/kg/min per person on top of the shift named in the first column):

| Watch's fitness reading | Formula | Centre | Spread | Within 1 year | Exactly the real age | 5+ older | 5+ younger | Men of 25: centre, 5+ older |
|---|---|---|---|---|---|---|---|---|
| as the validation studies found it (about 6 low at 48, right at 30) | 3.7.0 | +2.0 | 1.8 | 38% | 12% | 9% | 0% | +3.0, 25% |
| | 3.8.0 | +0.1 | 2.9 | 40% | 14% | 7% | 5% | +1.9, 21% |
| right on average (0) | 3.7.0 | +1.9 | 2.2 | 35% | 12% | 11% | 1% | +1.5, 17% |
| | 3.8.0 | 0.0 | 3.3 | 35% | 12% | 8% | 9% | 0.0, 14% |
| 3 low (-3) | 3.7.0 | +2.4 | 2.2 | 27% | 9% | 15% | 0% | +2.2, 23% |
| | 3.8.0 | +0.8 | 3.2 | 34% | 12% | 12% | 6% | +0.9, 20% |
| 6 low (-6) | 3.7.0 | +2.9 | 2.1 | 20% | 6% | 21% | 0% | +3.0, 31% |
| | 3.8.0 | +1.6 | 3.1 | 32% | 11% | 17% | 3% | +1.9, 27% |

**Read plainly.** About four in ten people will still read within a year of their real age, because many people are average. The number
moves more from person to person (2.9 years instead of 1.8). Young men read older than others under both formulas, a little less under
the new one: about one in five of them reads 5 or more years older. If the watch reads low across the board, the new number leans old
too, less than today's.

**Without a fitness reading** the number would be within a year of the real age for 97% of these people (3.7.0; standard deviation 0.7).
That is why there is no number then.

**The first number's error** at 7 nights and one fitness reading, one standard deviation: 0.4, 0.65 and 0.96 years for a watch whose
readings scatter by 1.2, 2 and 3 mL/kg/min.

## 6. Expected values

`python3 tools/age-sim/golden.py`, an implementation separate from the Swift one. The engine's tests must give them to 1e-5. An empty
3.7.0 cell means the row does not exist in today's tests.

| Person | vo2 | hr | SRI | speed | 3.7.0 | 3.8.0 | shown |
|---|---|---|---|---|---|---|---|
| man, 40, reference + 7 | 47.10 | 52 | 93 | 1.5 | | -3.428716 | -3 |
| man, 40, today's golden inputs | 55.15 | 52 | 93 | 1.5 | -2.449803 | -5.991138 | -6 |
| man, 70, reference + 7 | 33.30 | 52 | 93 | 1.5 | | -4.209919 | -4 |
| man, 36 | 48 | 54 | 85 | 1.3 | -0.305026 | -2.730620 | -3 |
| man, 36 | 55 | 50 | 86 | 1.3 | -2.235510 | -5.351089 | -5 |
| man, 36 | 34 | 64 | 72 | 1.3 | +4.454013 | +3.935902 | +4 |
| woman, 30 | 38 | 56 | 81 | 1.3 | +0.382258 | -1.985057 | -2 |
| man, 45 | 36 | 56 | 80 | 1.3 | +2.253434 | +0.323604 | 0 |
| man, 25 | 42 | 56 | 78 | 1.3 | +2.903804 | +1.842131 | +2 |
| woman, 60 | 24 | 60 | 83 | 1.2 | +1.604392 | -0.983577 | -1 |
| the sample person: man, 40 | 47 | 54 | 84 | 1.3 | | -2.925088 | -3 |

References: men 40 = 40.10, 36 = 41.94, 70 = 26.30; women 30 = 33.90, 60 = 21.70. The first row's terms: V -2.228193, H -0.679972,
R -0.520550, W 0. All people in this table are made up.

## 7. What must not move

Bit for bit the same before and after: microlives and the step ladder (`MicrolifeConverter`, which keeps s), so the place on the road
and the daily actions; the morning status; the figure's daily age, which never reads body age; the slope and the sky; the weekly
outdoor-walk action, which keeps its own 28 days. Stored rows keep their bytes, and rows stored by older versions still decode.

## 8. How it is decided

1. This file is committed. 2. The engine and its tests; the values of section 6 to 1e-5. 3. The checks on Linux, then on the Mac.
4. Roger sees **one table, before and after**, on his own inputs: the four signals as they went in, each term in years, the total and
the number shown, 3.7.0 beside 3.8.0. 5. He says yes or no, by 2 January 2027.

(Outcome, added on 25 December 2026: Roger said yes that day, about 11:14 Seattle, on the recommendation and the tables of made-up people in
[lane B's note](../reviews/2026-12-25-clear-age-engine.md). Step 4's table on his own inputs had not been made yet, since it needs his phone's store on the Mac; it
is made with the Mac round, for him to look at.)

**What would make us not ship it:**

- Roger says no, or has not said yes by 2 January 2027. The launch then ships today's formula in the new display, together with the
  state "no cardio fitness reading", without which the page would show the real age back.
- A value of section 6 is missed by more than 1e-5, or anything in section 7 moves.
- The table in section 4 turns out not to be what the paper prints, or Apple's levels turn out to rest on another one.
- The new number cannot be shown to arrive at the first settlement after the update, once, on a store written by 3.7.0; or the weekly
  chart joins weeks of the two formulas.
- One of the four changes of section 2 has to be left out.

**What is not a reason, either way:** that a number is older or younger than someone hoped, or that it did not move. No constant, reference,
window or rule of this document is changed because of a real person's number. If the answer to the table is "not like this", 3.8.0 does
not ship, and another formula starts with another preregistration.

## 9. What is not claimed

- **Not a measurement of biological age, and not a forecast.** The number compares habits and fitness with typical people. It does not
  predict how long anyone will live.
- **Not validated against any outcome.** c is a judgement. r is put together from several cohorts, none of which had all four signals.
- **Not more accurate because it spreads more.** The wider spread is the arithmetic without two discounts, not evidence.
- **The simulated shares are not shares of our users.** The people are made up: the spread of fitness within an age, the links between
  the signals, the sleeping heart rate and the watch's error are assumptions written in the script.
- **FRIEND is not a random sample of the country.** It pools treadmill tests from laboratories in the United States, and 2015's medians
  are not today's. We take them because they are measured and because Apple uses them.
- **The watch's error is not corrected**, only simulated. For a very fit person the watch reads low (12 mL/kg/min in one study), and body
  age then reads older than it should. A lab value entered in Settings corrects it for that person.

## 10. Amendment, 25 December 2026 (UTC), before any real person's number was looked at

Building the rule for "when there is a number" (section 3) showed three things the plan did not know. Sections 2, 4, 6 and 8 stand as they
are. Nothing here was chosen with a real person's data, and no value of section 6 changes: those people have settled inputs.

1. **The sleeping heart rate of the first weeks is the plain mean of the nights.** The engine reads the filter's trend level, and the
   filter takes in no night before the 15th, because its covariates need 14 nights behind them. Until then the level is the starting
   value, the same 60 bpm for everybody, and it does not count as observed: "a number from 7 nights on" would have been "from 15 nights
   on", and for someone who wears the watch three nights a week, never. So, in this order:
   - the trend level, once it has taken in 7 nights since it last started from nothing, and one of them within the last 28;
   - until then, the plain mean of the last 28 days' nights, from 7 nights on: only nights the filter itself would take (scored, not after
     drinks or a vaccine, not while unwell, travelling or at altitude), with its standard error;
   - with fewer than 7 such nights, what 3.7.0 takes: the trend level if it has one recent night, nothing otherwise.

   A person with a settled trend gets the same bits as before. When the trend takes over, around the 21st night, the number may move: 1 bpm
   between the two is 0.085 years.
2. **Cardio fitness is named first** when both it and the nights are missing. The page's sentence for the nights promises a body age after a
   week, which is only true for someone whose fitness reading is there.
3. **While there is no number, every settlement asks again**, not one per cycle. The day's first settlement can be a provisional one, before
   the night is scored; the one that follows it the same day is the one that can bring the seventh night.

**The work lands in two steps**, so that a "no" leaves something whole: 3.7.1 is section 3's "when there is a number" on today's
arithmetic, 3.8.0 is the four changes of section 2. If the answer is no, 3.7.1 is what ships.
