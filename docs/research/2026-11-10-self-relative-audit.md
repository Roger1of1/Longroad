# What Each Variable Is Compared With: an Audit for the "Relative to You" Pitch

Date: 10 November 2026. Status: **research note, facts only.** Nothing here proposes a new comparison, a new time-scale reading
or a new picture part (Roger, 10 November 2026: the idea is "只是给你做个参考", a reference, not a mandate; "也不用比得过多").
It answers one question for the pitch "all our calculations are relative to you" (spec §1; picture-combinations plan
section 0 and R8): for each thing a person sees, what is it compared with today?

Sources: the overview table of `docs/specs/ui-scene-elements.md`, the spec (`docs/specs/2026-09-12-dual-wearable-health-app-design.md`,
cited as §), and the engines' constants at this branch's head (`55437cd2`). No code, string, test or engine output changed.

Legend for the **Ref** column: **Self** = compared only with the person's own past; **Partly** = the person's own data,
but measured on a fixed scale, a population model, or a fixed target; **Not** = compared with other people or a fixed
number. **n/a** = no comparison (a raw reading, a data-presence state, the person's own answer).

## 1. Inventory and references

### 1.1 The picture

| # | Variable (what drives it) | Compared with, exactly | Time scale | Cold start (what stands in, how long) | Ref |
|---|---|---|---|---|---|
| P1 | Slope tier: flat / gentle / uphill / steep (`ModelEngine` SWC band and sustained band position; `Insights` `DailyReport` display tier; angles `SceneConstants.Scene.Slope`) | The 7-night rolling mean of ln RMSSD (geometric mean of HRV) against the person's band: centre and half-width 0.5 × SD from the 28 nights before last night, `rows[t−28..<t]`, ≥ 14 qualifying nights (§5.5, R-F1); hysteresis m 0.1, n 1. Overrides from the person's own baselines: acute yellow / red and "likely" → steep; "possible" caps at gentle; low confidence pulls toward gentle. One fixed number: the half-width floor 0.06 ln (0.20 for SDNN), the device's error | A week against the previous four weeks | No band before the first 28 days (and ≥ 14 qualifying nights) or with < 3 valid nights in the 7-night window (≥ 5 in the first 8 weeks): dashed gentle slope, no tier. Until 21 valid HRV nights the confidence is low and flat and uphill draw as gentle (§10.1 display tier) | Self |
| P2 | Spirit: eyes, head pitch, foot lift, cadence (`SpiritMapper.spirit(for:)`, `SceneConstants.Scene.SpiritByTier`) | In production a copy of P1's tier. Item 1 / LP4 Step C (approved for the plan, **shadow only** today, `CurrentEnergyPolicy`): the person's latest energy answer (valid 3 h), else the band of the two-process R(t) on the sky's θ and hysteresis (`SceneConstants.Scene.CurrentEnergy.drainedThetaOffset` 0.08) | Today P1's; Step C: now | As P1 (Steady when there is no tier) | Self (production); Partly (Step C, as P6) |
| P3 | The figure's daily age: child / grown-up / old-timer (`Insights` `DailyFigureAge` 1.0.0, `InsightsConstants.FigureAge`) | Score from last night's heart (lagged robust z against nights t−21…t−7: HRV, sleeping heart rate, breathing), last night's sleep (TST and bedtime innovations against the person's own filtered level, §5.1) and yesterday's steps (innovation, workday-adjusted), then **ranked among the person's own scored days in the previous 56 days** (≥ 21): < 25th percentile old, ≥ 75th child | A day against the last eight weeks | Before 21 days in the history: a fixed cut on the same score (≥ +0.25 child, ≤ −0.50 old; synthetic quartiles, field validation item 82). The heart part needs ≥ 10 valid nights in t−21…t−7 (about night 17). **Shadow only** (phase 1); not drawn | Self |
| P4 | Body build in Release: spine lean κ and stride σ (`BodyShapeSmoother`, `SceneConstants.Scene.Body`; drawn by `RigPoseSource`) | Body age Δ (P4 inherits N1 below): the person against the median person of the same age and sex. The 10 November adoption moves the figure off body age, but only in phase 2 (§6.4, §10.2); today κ and σ still follow Δ | Months (4-week half-life smoothing) | Locked at the "on par" tier while body age calibrates or is switched off | Not |
| P5 | Figure opacity α 0.7–1.0 (`SceneConstants.Scene.Opacity`) | The width of the body-age interval against fixed cut points (full at half-width ≤ 1.5 years, 0.7 at ≥ 3) | Weekly | Sketch opacity 0.55 only with no data today | Not (a certainty, not a judgement) |
| P6 | Sky: clear / cloudy / rain, and its timetable (`WeatherForecaster`, `SceneConstants.Forecast`) | A population model (Borbély two-process, Achermann 1993 constants, Åkerstedt & Folkard inertia) driven by the person's own data: last night's and the last 7 cycles' sleep, habitual wake (28-day median main-sleep end), 14-day sleep debt, own exercise. The threshold is a fixed θ = 0.33 ± 0.02 until the person's own energy answers calibrate θ, A₁₂, E₀ and κ (≥ 30 answers, every 4 weeks, one grid step per run) | Hours (5-minute grid, 3-hour window) | Population parameters until 30 energy answers; blank sky with no sleep record | Partly |
| P7 | Position on the road u, and "62% of today's road" (`PositionMapper`; §10.1 formula; `RoadReadout`) | A fixed ladder: last night's sleep (< 6 h is the bottom, 6–8.5 h the top) plus today's steps (0 → 4,000 → 10,000, Paluch 2022 quartile hazards, §6.6). k(age, sex) cancels in the normalisation, so u is the same for everyone with the same sleep and steps | Today so far | The same ladder from day 1 (first run: steps only) | Not |
| P8 | Projection û, the dashed line ahead (`SceneConstants.Scene.Projection`) | The person's own step rate in the last 120 minutes, carried to their own 28-day median bedtime, then placed on P7's fixed ladder | The next hours | Not drawn until û − u > 0.05 | Partly |
| P9 | Posture: stand, walk, read, run, rest (`ActivityRecognizer`, `PostureMapper`, `SceneConstants.Activity`) | Steps per 5-minute bucket against fixed counts (≤ 20, ≥ 100, ≥ 650) and heart rate against the person's own daytime baseline HR_base (14 days, else 7, else sleeping RHR + 8 bpm) plus fixed offsets (+10, +25, +30 bpm). Rest: post-exercise E > 0.1, today's tier Recover, or within 30 minutes of the person's own habitual bedtime | Now | Baseline falls back 14 → 7 days → sleeping RHR + 8; unknown → standing | Partly |
| P10 | Sketch states: dashed ground, empty sky, sketched figure, locked body (`SketchFlags`) | No comparison: whether today's data exists | Each refresh | They are the cold-start drawing | n/a |

### 1.2 The Today line and the suggestions (`ActionEngine`, §8)

| # | Variable | Compared with, exactly | Time scale | Cold start | Ref |
|---|---|---|---|---|---|
| A1 | "Walk N minutes today" | Trigger: the behaviour layer's steps finding (own calendar-week means, ≥ 4 weeks), or yesterday's behaviour "years" ≥ +1.5 two days running (a fixed population table: about ≤ 4,640 steps when sleep is fine, `ActionConstants.Triggers.behaviorAgeYears`), or the 7-day micro-life mean below the person's own 60-day median − 1.0. N = (fixed target 8,000 steps, 6,000 from age 60 − the person's 28-day median steps) ÷ a fixed 100 steps/min, 15–45 min (`ActionConstants.Parameters.walkTargetSteps`) | Days to weeks | No daily actions before day 42 (`dailyActionsOpenDay`); N = 25 until 90 scored nights | Partly |
| A2 | "In bed by X tonight" | Last night's sleep onset later than the person's 60-day circular median by > 60 min; X from their own 60-day median midpoint and median sleep | A night against two months | Day 42 and ≥ 14 nights in the window | Self |
| A3 | "To bed M minutes earlier" | WHOOP's personal `sleep_needed` − last night's sleep ≥ 30 min; Apple only: the person's own 28-night median sleep (`PersonalSleepNeed`) | A night against four weeks | Day 42; ≥ 14 nights with sleep | Self (WHOOP: WHOOP's personal need) |
| A4 | "No intensity today" | The 7-night HRV mean below the person's band (P1), or a single night below their own 10-day mean − 1 SD with d_t ≤ −0.23 against their own level, or two days of load ≥ their own 90th percentile (60-day window) | A day against days to weeks | After 19 valid HRV nights (`easyDayMinimumHRVNights`) | Self |
| A5 | Consolidation line ("kept it up") or blank | Whether yesterday's suggestion was taken up, judged against the person's own 28-day same-hours steps, own median onset, own heart-rate zones | A day | Only once A1–A4 can appear | Self |
| A6 | "An outdoor aerobic session this week" (weekly push only) | A long-term decline in the person's own VO2 max, walking speed, walking heart rate or heart-rate recovery (8-week change) | Weeks to months | From week 12 (VO2 max with no sample for 4 weeks); trends from week 27 | Self |

### 1.3 Readouts, Notes rows and detail pages

| # | Variable | Compared with, exactly | Time scale | Cold start | Ref |
|---|---|---|---|---|---|
| R1 | Slope readout: 7-night HRV and "Your usual" range (`SlopeReadout`, `SlopeDetailPage`) | The same 28-night band as P1 ("Your past 4 weeks") | A week against four weeks | "Not yet" until P1 has a tier | Self |
| R2 | Weather readout and Live Activity "rain at 15:30" (`WeatherReadout`) | As P6 | Hours | As P6 | Partly |
| R3 | Forecast scorecard ("48 of your energy answers") | The forecast against the person's own energy answers and two simple baselines | Four weeks | Not shown before 20–21 answers | Self |
| R4 | Today's road: percent, steps, "slept 7 h 20 min" | Percent: P7's fixed ladder. Steps and sleep: raw readings | Today | Steps only on the first run | Not (percent); n/a (raw) |
| N1 | Body age number and "Likely range" (`BodyAgeFigures`, `AgeEngine` `BaselineAgeCalculator`) | **Peers**: Δ = how the person's four slow signals compare with the median person of the same age and sex (§6.2), using population hazard ratios (b = 0.09/year). References: VO2 max against HUNT 3 sex-by-decade means (Loe 2013, `AgeParameters.Norms`); sleeping heart rate against 60 bpm (men) / 64 (women); sleep regularity against SRI 81 (Windred 2024 cohort median); walking speed against 1.3 m/s (Studenski 2011, weight 0 under 50) | Weekly; display moves over weeks | Early estimate with one confidence notch until four gates pass (21 scored nights, 4 SRI weeks, VO2 max, walking speed) | Not |
| N2 | Body age category ("on par with people your age", younger, older) | \|Δ\| ≤ 4 on par; ≤ −5 younger; ≥ +5 older (fixed; Oura ±5) | Weekly | As N1 | Not |
| N3 | "What moves it" (helps / adds years / not counted) | Each signal's contribution against its peer reference above | Weekly | Greyed signals until they have data | Not |
| N4 | Micro-life (drives P7; the Methods page explains it) | Population hazard ratios for steps and sleep length (Paluch 2022, UK Biobank), scaled by the local life table's remaining life expectancy, k(age, sex) (§6.6) | A day | From day 1; the 28-day mean is never shown in the first 6 weeks | Not |

### 1.4 Charts and ranges (detail pages, the export; `InsightsConstants.Series`, `MetricStyleCatalog`)

| # | Chart and its range | Compared with, exactly | Ref |
|---|---|---|---|
| C1 | HRV, 28 nights (`swc28`) | P1's band | Self |
| C2 | Sleeping heart rate, breathing rate, skin temperature, blood oxygen (`laggedTypicalRange`) | Median ± 2 × MAD of nights t−21…t−7 (≥ 10 valid) | Self |
| C3 | Daytime resting heart rate | Days d−21…d−7, ≥ 8 values | Self |
| C4 | Sleep length (`personalNeed`) | WHOOP's sleep need ± 0.5 h; Apple only, the own 28-night median | Self |
| C5 | Bedtime | Own 28-day circular median ± 60 min (≥ 14 nights) | Self |
| C6 | Sleep regularity | Own 8-week median weekly SRI ± 5 points (≥ 4 weeks) | Self |
| C7 | Steps, activity equivalents, walking speed, walking heart rate | Own 28-day median ± IQR (≥ 14 values) | Self |
| C8 | Body age, 12 weeks (`onParBand`) | The ±4-year "on par with peers" band | Not |
| — | VO2 max, heart-rate recovery | No range (raw values; smoothed 60 / 28 days) | n/a |

Built but on no screen today (only the port exists, `InsightsPort`): the series summaries ("the last 7 days against the 28
before", ≥ 4 days each, 1.96 SE and a practical-size gate), the long-term trend statements (export), the weekly digest v2, the
behaviour associations (own 120 days) and the feel agreement report. All compare the person with their own past: **Self**.

### 1.5 Alerts and the weekly push

| # | Variable | Compared with, exactly | Time scale | Cold start | Ref |
|---|---|---|---|---|---|
| L1 | "Something's off": possible / likely (`Insights` `OffSignalGrader`) | Last night's channels against nights t−21…t−7 (median and MAD), threshold z 2.75; likely = the acute red episode | A night against the two weeks before last week | Needs ≥ 10 valid nights in the window | Self |
| L2 | Acute yellow / confirmed red, the strain push ("Your body is showing signs of strain"; §7.1) | The same lagged baseline t−21…t−7; rule R2 adds a fixed size (sleeping heart rate ≥ baseline + 4 bpm, Alavi 2022) or z ≥ 2 for 2 nights, with breathing or skin temperature; CUSUM confirms | Nights | Weeks 1–4 silent; weeks 5–8 yellow only; push from week 9 (≥ 56 nights) | Self |
| L3 | Weekly push (Sunday 20:00) | Long-term layer: the person's own 8-week change with a 90% interval and a minimum size (MDC, MCID); behaviour layer: own calendar-week means over ≥ 4 weeks | Weeks to two months | Behaviour from week 9; long-term from week 27 | Self |

### 1.6 The focus session (`FocusSession`, §10.5)

| # | Variable | Compared with, exactly | Time scale | Cold start | Ref |
|---|---|---|---|---|---|
| F1 | Rhythm: read 50/40/30/25 min, walk 5/5/10/10 (`FocusConstants`) | Today's tier (P1), mapped to a fixed table | The day's tier | Steady (40 + 5) | Self |
| F2 | Cost line ("HR a bit high", "usual drop after walks") | Session heart rate against the person's own daytime baseline HR_base with fixed cuts (≤ +5 as usual, ≤ +15 a bit high); the rise slope against a fixed +2 bpm per 10 min; the drop after walks against **fixed** minutes (≤ 5 fast, ≤ 10 "usual"), not the person's usual drop | Now | HR_base fallback as P9; < 60% heart-rate coverage says only the minutes | Partly |
| F3 | 1–5 self ratings, "How do you feel?" | The person's own answer | Now | — | n/a |

**Count** (39 variables: n/a rows excluded, R2 counted with P6 and R4 with P7 since they show the same quantity): **26 relative to the person only, 5 partly, 8 not.** Of the 26, six are not on a
screen yet (the daily age in shadow and the five Insights products listed under 1.4); counting only what a person sees in
the release today: **20 self, 5 partly, 8 not.** The 8: body build, opacity, position (and the road's percent, folded into
it), body age's number, category, "what moves it" and its chart band, and micro-life.

## 2. The pitch, checked

What would be true in an advertisement today, by time scale:

| Time scale | What the app compares | With what | Plain words that are true today |
|---|---|---|---|
| Now | Posture; the focus cost line | Heart rate against the person's own usual daytime heart rate (last two weeks) | "Right now, whether your heart is working harder than your own usual day." |
| Hours | The sky; the dashed line ahead | A standard sleep-and-body-clock model fed by your own sleep, wake time and exercise, tuned to your own energy answers once there are about 30; your own pace of the last two hours, to your usual bedtime | "Your next few hours, forecast from your own sleep and body clock, and tuned to how you say you feel." (Not "compared with your past".) |
| Days | Bedtime and sleep suggestions; "no intensity today"; "something's off"; the daily age once it ships | Last night against your own last 2 to 8 weeks (bedtime: 60 nights; sleep: 28; the overnight check: the nights 1 to 3 weeks back; the daily age: 56 days) | "Last night, against your own recent nights." |
| Weeks | The slope and the spirit; every "your usual" range | Your last 7 nights against your previous 4 weeks; ranges from your own last 4 to 8 weeks | "This week, against your own month." |
| A month or more | The weekly report's trends; body age | Your own last 8 weeks (from about week 9 for habits, week 27 for heart trends); **body age is against people of your age and sex** | "Over months, how your own numbers have moved. One number, body age, sets you beside people your age." |

**Every place that compares with other people or a fixed number**, with wording options that stay honest:

| Place | What it compares with | Wording option 1 | Wording option 2 |
|---|---|---|---|
| Body age: number, range, category, "what moves it", its chart band (N1–N3, C8) | The median person of the same age and sex; population hazard ratios and norms (HUNT, Windred, Studenski) | "Everything is measured against you, except body age, which shows how your slow signals compare with people your age." | "Your day, your week and your month are measured against your own normal. Body age is the one comparison with others: people your age and sex." |
| The figure's build: spine lean and stride (P4), and its opacity (P5) | Body age (peers) and its interval width | Keep "every part of the picture is relative to you" out of the pitch until phase 2 takes the figure off body age; say "the road and the figure's spirit follow your own week". | "The figure's posture over months reflects body age, the one measure set beside people your age." |
| Position on the road and "62% of today's road" (P7, R4) | A fixed ladder: under 6 h sleep to 6–8.5 h; 0 to 10,000 steps | "Today's road is the same for everyone: a good night's sleep and about 10,000 steps reach the top." | "How far you walk today is measured on a fixed scale from sleep and step research, not against your average." |
| Micro-life (N4), behind the road | Population study hazards and the local life table | "Converted with population study figures, not your own history." | Leave micro-life out of the pitch; Methods already says it is a population conversion. |
| "Walk N minutes" (A1) | Your usual steps against a fixed 8,000-step target (6,000 from 60), at 100 steps a minute; one trigger uses a fixed population table | "A walk sized to close the gap between your usual steps and a common daily goal." | "Your recent steps, against a simple daily goal of 8,000 (6,000 from 60)." |
| The sky (P6, R2) | A population model, with a fixed threshold until about 30 energy answers | "Forecast from a standard sleep-and-body-clock model, fed your own sleep and wake times, and learning from your answers." | Describe it as personalised, not as "you against your past". |
| The cost line's "usual drop after walks" (F2) and the fixed size gates (posture, alerts) | Fixed minutes; fixed bpm and z sizes on top of the person's own baseline | Fine under "against your own baseline", since the baseline is the person's; do not claim the drop is "your usual". | "A change has to be bigger than the measurement's noise before the app says anything." |

## 3. Cold start: what "relative to you" means in the first days and weeks

In the first days there is no "you" to compare with: the slope is dashed, actions are silent until day 42, the overnight check
waits about two weeks (yellow from week 5, pushes from week 9) and the long-term trends start at week 27; what does show is the
fixed-scale part (the road, steps and sleep), the population-model sky and an early, peer-based body-age estimate. The
personal comparisons arrive in stages: the slope after about 2 to 4 weeks (with low confidence until 21 HRV nights), the
daily age's own ranking after 21 scored days, the sky's own tuning after about 30 energy answers. An honest pitch says "the
app learns your normal over the first weeks" rather than "relative to you from day one".
