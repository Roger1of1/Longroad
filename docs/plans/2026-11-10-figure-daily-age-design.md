# The figure's daily age: today's state against the person's own normal

*Design note, 10 November 2026, a design-and-simulation lane on `claude/sleepy-meitner-fcf9up`. **Status: adopted on 10 November
2026; phase 1 built; phase 2 built on 11 November 2026, pending the Mac round.** Phase 2 (Roger, 10 November 2026: "a complete
version" now that figures of other ages are painted): the cycle's recorded level reaches the picture through
`SettlementFacts.figureAge` and `SceneParameters.figureAge` (SceneEngine 3.12.0; never recomputed for display), Home and the
widgets resolve it with the person's figure family (`AppPreferences.figureFamily`, default `first`) to a painted body
(`SceneFigureBody.resolved(family:level:)`), Home's summary line leads with the day's age, Notes has "Today's age" with the
one-line reason and a page with the three parts, the week strip (backfilled once for the last seven settled cycles) and the method
sentence, the Methods page has a section, VoiceOver names it, and the Beta and Internal builds add a drawing-only preview. Not
built: the child's-day moment (section 8, item 3) and a family picker. The text below is the proposal as Roger answered it; the
phase 2 entry of `docs/progress.md` lists the choices made in building it. Roger answered "可以" to every recommendation of section 11 (docs/history/progress-2026-11-06-to-2026-11-20.md, "Takeover audit
and fixes"). Phase 1 (no UI): the rule ships in Insights as `DailyFigureAge` (rules version 1.0.0; named so because FigureRig already has
a `FigureAge`, the resolver's age scale) with the level `FigureAgeLevel` in VitalsCore; each morning's settlement records the level
once, in shadow, as a `figureAgeShadow` event (a separate append-only record, not yet a `DailyReport` field, so no stored report is
rebuilt and nothing reads it); lr-inspect section 17 replays a copied store through it
([field validation](../field-validation.md), item 82); the spec carries the adopted decisions. The replay lab's section 43 now
calls the shipped function (`Sources/EngineReplayLab/DailyAge.swift`, `DailyAgeEvaluation.swift`) and its numbers are unchanged
(a Linux preview, [replay-previews-linux.md](../replay-previews-linux.md), "10 November 2026: the figure's daily age"; official
replay numbers come from macOS, CLAUDE.md). Phase 2, after the real-data check and once a second age is painted: the level in the
report and the picture, the resolver call, the week strip, the one-line reason and the Methods copy. Sections 1–12 below are the
proposal as Roger answered it.*

## 1. Summary

- **What it is.** Each morning, once last night has settled, the figure on Home is drawn at one of three ages: a child, a
  middle-aged person or an old person, in the look the person chose. The age says how today compares with the person's **own**
  recent days, never with their real age or with other people.
- **Inputs.** Only what the engines already compute every day, each against the person's own baseline: last night's heart
  (sleeping heart rate, nightly HRV where the watch records RMSSD, breathing rate; the acute layer's lagged robust baseline),
  last night's sleep length and bedtime, and yesterday's steps (the DLM's standardized innovations, which know the person's own
  workday and weekend pattern). All of them exist for an Apple Watch-only person.
- **Score.** 0.45 × night + 0.35 × sleep + 0.20 × movement, each part a clipped z, renormalized over the parts present.
- **Level.** Today's score ranked among the person's own scored days of the last 56 days: the best quarter is a child's day, the
  hardest quarter an old person's day, the middle half a middle-aged day. Before 21 such days exist a fixed cut on the score
  stands in. Overrides: an acute yellow night or a red night in the last seven makes the day old, as does the person's own
  "I'm feeling unwell"; travel is a middle-aged day.
- **What the simulation says** (120 synthetic people, 22–60 years old, 2–3 years each, Apple Watch only; section 7): every
  person, whatever their age, sees all three levels (24% child, 48% middle, 28% old, the same in each age band and on every
  watch); the level changes on about half of all mornings; three or more drinks, a short night or a late night make an old day
  about two times in three, a good-sleep streak a child's day about one time in two, and infection nights are old 67% of the
  time against 27% on the same nights without the infection.
- **Where it lives.** A pure, versioned function in Insights, beside the readiness it already builds; its level travels with the
  daily report, sticks once shown (as the slope's tier does), and reaches the picture as a new `FigureAgeLevel` that the figure
  resolver turns, with the person's chosen figure family, into a painted body.

## 2. What Roger asked, and what it rules out

Roger, 10 November 2026 (docs/history/progress-2026-11-06-to-2026-11-20.md, "Roger's answers to the five questions", item 2; his words translated):

> "Age is relative to your own body's state. Everyone is different, and it changes every day. Don't make it dull and
> one-dimensional; it should be playful. A young person who doesn't look after their body and diet can show as old; an older
> person who is healthy relative to themselves can live a child's day."

This replaces the first proposal of 9 November (real-age bands moved one band by body age's ±5 category, weekly). It rules out:

- **Real age.** A 58-year-old and a 25-year-old both get child's days and old days.
- **Body age against peers.** Body age (AgeEngine, weekly, against people of the same age and sex) stays what it is: a Notes entry
  with its range. It no longer drives the drawn figure.
- **A weekly pace.** The level is set every morning.

It also has to respect the reason spec §6.1 deleted the old "today's equivalent age": putting lifetime hazard ratios on a single
day's behaviour is a methodological overreach (Spiegelhalter 2012), and the one daily age metric in the industry draws the most
complaints. The daily age is therefore **a picture, not a number**: it has no years, no mortality method, no comparison with
anyone else, and the app never states it as an age.

## 3. Inputs

What the engines already compute each day (`DailyEngineOutput`, `Sources/ModelEngine/Runner/DailyEngineOutput.swift`, and its
neighbours), what each one is relative to, whether an Apple Watch-only person has it, and whether the proposal reads it.

| Signal | Where | Relative to | Apple Watch only | Cold start | Read? |
|---|---|---|---|---|---|
| `baselineZ[.sleepRHR]` | lagged robust baseline (spec §7.1) | the person's nights t−21…t−7, median and MAD | yes | from about night 17 (≥ 10 valid nights in the window) | **yes**, night part |
| `baselineZ[.lnRMSSD]` | same | same | Series 12 / Ultra 4 only (RMSSD); SDNN-only watches have none, because ln SDNN reaches only the slope's band | same | **yes** where present |
| `baselineZ[.respiratoryRate]` | same | same | yes | same | **yes**, only above usual |
| `baselineZ[.skinTemp]` | same, 60-day detrended | same | Series 8+ (not SE) | about night 29 | no: a warm bedroom and the cycle move it more than the day's state does |
| `features[.totalSleepTime].standardizedInnovation` | the TST DLM (level + workday indicator, spec §5.1) | the person's own level and their workday / weekend pattern | yes | from night 1, small at first (wide prior) | **yes**, sleep part |
| `features[.sleepOnsetShift].standardizedInnovation` | the onset DLM | same | yes | same | **yes**, later bedtime only |
| `features[.steps].standardizedInnovation` (previous row) | the steps DLM | same | yes | same | **yes**, movement part |
| `band` / `sustainedBand` | SWC band (spec §5.5) | the person's last 28 nights | yes (ln SDNN on older watches) | about night 28 | no: it is the slope and today's spirit; reading it a third time would draw the same thing three times |
| `acute`, `acuteIsYellow`, `cusumIsRed` | acute and confirmation layers (spec §7.1) | the lagged baseline | yes | confirmation layer from night ~56 | **override** (old), question 3 |
| `labels` | context labels (spec §5.2) | — | yes | yes | TRAINING, LUTEAL, TRAVEL, FEELING_UNWELL, TRANSIENT_IMMUNE (section 4–5) |
| `behaviorFindings` | behaviour layer (spec §7.3), weekly | 8-week windows | yes | 8 weeks | no: weekly; it belongs to the weekly summary |
| Micro-life | AgeEngine `DailyMicrolifeSettler` (spec §6.6) | population tables (Paluch steps quartiles, < 6 h sleep) | yes | yes | no: against the population, flat over most days (6–8.5 h sleep is 0; steps above 10,000 are capped); the steps innovation carries the same behaviour against the person's own usual |
| SRI | AgeEngine, weekly 7-day window | population knots (Windred 2024) | yes | 4 weeks | no: weekly; the bedtime innovation is its daily, self-relative stand-in |
| Energy forecast R(t), sleep debt κ·D | SceneEngine two-process model (spec §10.3) | a population model with the person's sleep | yes (needs a sleep record) | yes | no: it is the sky (and spirit after LP4 Step C), and changes by the hour |
| Check-in energy | AppCore check-ins (LP4-D1) | the person's own answer | yes | yes | no in v1 (section 6) |
| Off-signal "possible / likely" | Insights `OffSignalGrader` | the person's typical ranges | yes | yes | "likely" is the same red period as the override; "possible" no |

Two things this table shows. First, every part the proposal reads is relative to the person, and all of them exist for an Apple
Watch-only person; what an older Apple Watch (SDNN only) lacks is the nightly HRV z, so its night part is heart rate and breathing
alone (renormalized). Second, the slope's band is deliberately left out: the slope and the figure's spirit already read it every
morning, and Roger asked for something that is not one-dimensional.

## 4. The score

For the morning after night t (all z clipped at ±3):

```
night    = [ 0.4·z_HRV − 0.4·z_RHR − 0.2·max(0, z_breathing) ] / (weights present)
           TRAINING night: a negative night part counts half
           LUTEAL night (people who record their cycle): + the amount by which the person's own luteal nights in the history
           run below their other nights (never negative; at least 7 of each)
sleep    = [ 0.6·clip(innovation(TST), −2.5, +1.5) − 0.4·clip(innovation(bedtime), 0, 2.5) ] / (weights present)
movement = clip(innovation(yesterday's steps), −2.5, +1.5)
score    = (0.45·night + 0.35·sleep + 0.20·movement) / (weights of the parts present)
```

- **Night (0.45).** Last night's heart against the person's own recent nights: the strongest daily signal of how the body is
  doing, and the one a drinking night, a short night or the start of an illness moves first. Breathing counts only when it is above usual.
- **Sleep (0.35).** Longer than usual helps up to +1.5 SD (oversleeping is not rewarded without limit); a later bedtime than usual
  counts against; an earlier one does not. The DLMs know the person's own weekend lie-in, so a usual Saturday is not extra sleep.
- **Movement (0.20).** Yesterday's steps against the person's usual for that kind of day. It is the behaviour part that lets "a
  young person who doesn't look after their body" show as old even before the heart says so. It is the smallest weight because
  steps alone say little about the body's state, and a rest day after a hard week is not neglect.
- **A hard session is not neglect.** On a TRAINING night (spec §5.2: the day's load at the person's 90th percentile) a negative
  night part counts half.
- **The cycle is not neglect.** In the lab the night part still reads the luteal rise in heart rate as a harder night: without
  an adjustment, women who record their cycle got 36% old days in the luteal phase against 22% in the follicular phase (variant
  F); with it, 33% against 24% (section 7). Women who do not record their cycle get no LUTEAL label and cannot be adjusted (42%
  against 22%); onboarding's cycle question is the remedy, as for the engine itself.
- **No score** without a night or sleep part (movement alone never sets a day). Such a day has no level: the picture is the
  no-data sketch anyway (spec §10.6), drawn at the middle age.

The weights are product judgements (confidence low), chosen so that each of Roger's examples moves the level: a night out, a
short or late night, a lazy day, a good-sleep streak. The simulation shows what they do (section 7); real-data checks come from
lr-inspect on Roger's own phone before anything ships (question 10).

## 5. The level

- **From the person's own history.** Today's score is ranked among the scores of the person's scored days without an override in
  the previous 56 calendar days (at least 21 of them). Percentile p = (days below + half the ties) / days. p ≥ 0.75 → **child**;
  p < 0.25 → **old**; otherwise **middle**. So everyone, whatever their real age, has about a quarter child's days and a quarter
  old days, and a run of hard weeks shows as more old days until the 56 days catch up (about two months). Override and travel
  days and days without a score are not in the history.
- **Before 21 days of history** (a new watch: an Apple Watch owner with Health history gets the 90-day backfill on day one, so
  this is rare) a fixed cut stands in: score ≥ +0.25 → child, ≤ −0.50 → old. The cut is asymmetric because the score leans
  negative (breathing and bedtime count only one way, sleep and steps are capped higher up); the two values are about the pooled
  quartiles of the preview's steady period, so they are synthetic and should be rechecked on real data.
- **Overrides**, in this order (none of their days enters the history):
  1. **Strain → old:** an acute yellow night, or a confirmed red night in the last seven (the report's "likely" period). The
     slope is already at Recover on these days (spec §10.1, the display tier). See question 3: spec §7.4 and §10.6 say the
     picture adds nothing on acute days beyond the slope, and LP4-D14 kept spirit free of an acute override.
  2. **"I'm feeling unwell" → old** (FEELING_UNWELL, and TRANSIENT_IMMUNE once the engine relabels a vaccine cluster): the
     person said so; an old person's slow day is the kind reading.
  3. **Travel → middle:** across time zones the night readings are jet lag, and the engine itself stops comparing them (TRAVEL
     keeps the baseline and the band out). A middle-aged day says "not compared today".
- **Room for more levels.** The level is an ordered type with string raw values (`child`, `middle`, `old`), encoded by name, never
  by rank. A fourth or fifth level (for example a teenager between child and middle, or a very old person) is a new case and a
  new split of the percentile (20 / 20 / 20 / 20 / 20, say), with no change to the score.

## 6. When it is set

- **Each morning, once last night has settled** (the default). The level is a fact of the settlement, decided once and
  recorded. Before today's settlement the figure keeps yesterday's level, so nothing jumps at midnight; at settlement it changes
  once. A provisional settlement sets it from what is there; a later correction is a revision, never a change of what was shown
  (section 10).
- **During the day: recommended, nothing moves it in v1.** Two candidates were weighed:
  - *A nap* (LP1 already knows completed daytime sleep) could lift an old day one step for the rest of the day ("a nap turned
    the clock back"). Playful, but it makes the record two-valued and needs a scene refresh rule; worth a look after a month of
    real use.
  - *The check-in's energy answer* already has an axis: spirit, under LP4 Step C. Letting the same tap also move the age would
    let one answer drive two axes and invite tapping 5 to look young.
  The day's movement is in tomorrow's level ("yesterday's steps"), and the figure's posture and the sky already follow the day.

## 7. What the simulation says (Linux preview, replay section 43)

Tuning seeds 20260923–25: 120 synthetic people aged 22–60, 2–3 years each, the standard phase 7 population, the production
engine (ModelEngine 2.19.0). Apple Watch only first (the public build); WHOOP-format nights in brackets. The steady period starts
in the ninth week; the holdout seeds (20260926–28, Apple Watch only) agree within two points on every number below. The full
tables are replay section 43 in the [Linux preview](../replay-previews-linux.md).

**Everyone sees every level, whatever their age (rule A).**

| Group | Child / middle / old | Change rate | Median run · P95 · longest |
|---|---|---|---|
| Everyone | 24% / 48% / 28% (24 / 47 / 29) | 53% (52%) | 1 · 4 · 21 days |
| Aged 22–34 | 24 / 48 / 28 | 53% | 1 · 4 · 15 |
| Aged 35–47 | 24 / 47 / 28 | 53% | 1 · 4 · 18 |
| Aged 48–60 | 24 / 47 / 29 | 53% | 1 · 4 · 21 |
| Series 12 (RMSSD) / Series 8–11 / SE | 24 / 47 / 29 · 24 / 48 / 28 · 25 / 48 / 27 | 53% · 53% · 54% | 1 · 4 |

- All 120 people have at least 10% of mornings at each level; 99% of 28-night windows hold all three; across people the child
  share runs 23–26% and the old share 25–31% (P10–P90). Overrides add old days on top of the ranked 25 / 50 / 25.
- Each person's longest run of one level has a median of 10 days; 8% of changes are straight jumps between child and old. The
  score's day-to-day correlation is 0.23, so the level is mostly today's news.

**What a night does (rule A, the morning after).**

| Night | Child / middle / old |
|---|---|
| 3 or more drinks | 3% / 34% / 63% (2 / 31 / 68) |
| 1–2 drinks | 11 / 50 / 38 |
| An occasional late night (≥ 60 min later) | 5 / 33 / 62 |
| A short night (90 min under the person's own median) | 2 / 30 / 68 |
| Third or later night of a good-sleep streak | 46 / 45 / 9 |
| A TRAINING night (hard session) | 24 / 57 / 19 |
| On a trip | 22 / 53 / 25 |
| Infection cluster nights · the same nights without it | 5 / 28 / 67 (83% old) · 24 / 49 / 27 |
| The infection's first night · the two nights after | 47% old · 51% old |
| Vaccine nights · without | 44% old · 27% old |
| Luteal · follicular, women recording their cycle | 33% old · 24% old (F, no adjustment: 36% · 22%) |
| Luteal · follicular, women not recording it | 42% old · 22% old |

**The variants.**

| Rule | Child / middle / old | Change rate | Old after 3+ drinks | Old after a short night | Child in a good-sleep streak | Old on infection nights |
|---|---|---|---|---|---|---|
| A, proposed | 24 / 48 / 28 | 53% | 63% | 68% | 46% | 67% |
| B, hysteresis 0.10 | 27 / 43 / 31 | 48% | 66% | 69% | 52% | 71% |
| C, 20 / 60 / 20 | 20 / 57 / 24 | 48% | 56% | 62% | 39% | 62% |
| D, fixed cut every day | 24 / 48 / 28 | 52% | 67% | 68% | 47% | 69% |
| E, night heart only | 25 / 45 / 30 | 48% | 67% | 38% | 35% | 77% |
| G, no strain override | 25 / 50 / 25 | 55% | 61% | 66% | 48% | 57% |

What the variants say: no rule makes the level much calmer without losing child's and old days (B and C both stay near 48%
change); the night heart alone misses behaviour (a short night is old 38% instead of 68%), which is the "one-dimensional" figure
Roger did not want; and the fixed cut (D) spreads synthetic people almost as evenly as the own-history rank, because every part is
already a z against the person's own normal. The rank (A) is still recommended because it guarantees the spread for real people,
whose parts will not be as well behaved as the lab's.

**Other readings.**

- *Not the slope in disguise.* On Go mornings the level is a child's 36% of the time, on Care mornings 17% (old 19% and 39%); the
  Steady mornings, 77% of all, spread 25 / 48 / 27.
- *The line a day would get.* A child's day names the night heart 56% of the time, sleep length 29%, movement 16%; an old day the
  night heart 52%, strain 16%, sleep length 20%, a late bedtime 6%, movement 5%.
- *The first four weeks* (the fixed cut): 26 / 46 / 27; the first child's day and the first old day each come on night 3 (P90
  nights 9 and 8).
- *No level* on 22% of Apple Watch nights (9% WHOOP-format): the lab's Apple wear leaves nights without a reading; the picture is
  the no-data sketch then.
- *Realism.* TS-6 V1a (realistic Apple Watch wear) gives 24 / 48 / 28 and 54% change; V7 on WHOOP-format nights 24 / 47 / 29 and
  52%.

## 8. Playfulness

Proposals, each with a recommendation. All copy follows the wellness wording rules
([audit](../research/2026-11-01-wellness-wording-audit.md)): readings only against the person's own usual, no condition, no cause
the app cannot see (it never says "drinks"), no years, no comparison with other people, never blame.

1. **One plain line for why** (recommended). The line names the stand-out part in the level's direction (the largest weighted
   contribution), or the override. In the notebook layer under the figure, and as the picture's VoiceOver phrase. Drafts:

   | Level · reason | English | 中文 |
   |---|---|---|
   | Child · night heart | A child's day: your heart was calmer than usual last night. | 今天是小孩的一天：昨晚心跳比平常更平稳。 |
   | Child · sleep length | A child's day: you slept longer than usual. | 今天是小孩的一天：比平常多睡了一会儿。 |
   | Child · movement | A child's day: you moved more than usual yesterday. | 今天是小孩的一天：昨天比平常走得多。 |
   | Middle · usual | A grown-up's day: about your usual. | 今天是大人的一天：和平常差不多。 |
   | Middle · travel | A grown-up's day: you're travelling, so today isn't compared. | 今天是大人的一天：在路上，今天不作比较。 |
   | Old · night heart | An old-timer's day: your heart ran above its usual last night. Take it gently. | 今天是老人的一天：昨晚心率比平常高，慢慢来。 |
   | Old · sleep length | An old-timer's day: a shorter night than usual. | 今天是老人的一天：昨晚比平常睡得少。 |
   | Old · late bedtime | An old-timer's day: a later night than usual. | 今天是老人的一天：昨晚比平常睡得晚。 |
   | Old · movement | An old-timer's day: yesterday was quieter than usual. | 今天是老人的一天：昨天比平常动得少。 |
   | Old · strain | An old-timer's day: your nights point to extra strain. An easy day. | 今天是老人的一天：这几晚显示身体负荷偏大，今天放轻松。 |
   | Old · unwell | An old-timer's day: you said you're not feeling well. Rest is the plan. | 今天是老人的一天：你说身体不适，今天以休息为主。 |

   The names (child / grown-up / old-timer; 小孩 / 大人 / 老人) are question 6. The line never says "younger" or "older", which
   are body age's peer words (spec §6.4).
2. **A week strip** (recommended, in the notebook layer, not on Home): the last seven mornings as seven small pencil heads of the
   chosen figure at each day's age (cut from the illustrator's paintings, D-UI-2), today ringed (D-UI-14's ring). Tapping a day shows its line. It is what makes the daily change
   visible and playful without a number, and it shows that old days pass.
3. **"A child's day" moment** (recommended, small): the first time Home opens on a child's day that follows two or more old days,
   the figure plays one cheerful clip from the library (`cheer` or `look_up_sky`) before its usual idle; an old day's idle picks
   lean towards `yawn`, `hands_on_knees` and `wipe_sweat`. No notification, no sound, no streak counter or badge: a streak to
   keep turns a picture into a chore.
4. **First time at each age** (optional): the first child's day and the first old day each get a one-time margin note on the
   week strip explaining that the age follows the person's own days ("Your figure's age follows your own days, not your
   birthday."). Recommended only if onboarding's tour does not already say it.
5. **The weekly summary** (later): "This week: 2 child's days, 4 grown-up's days, 1 old-timer's day." Recommended for after the
   week strip has been lived with, because the summary push has its own budget and wording review.

## 9. How it relates to what exists

- **The picture's axes (spec §10.1–10.2).** Today the figure's body is axis one, "a few months": the weekly body-age Δ smoothed
  with a 4-week half-life, five tiers of spine curvature κ, stride σ and backpack ρ, and the cane at Δ ≥ +5. Since D-UI-13 only κ
  has a carrier (the painted figure has no backpack, its stride is the walk's) and the cane belongs to the older figure's painting.
  (Checked against the code on 12 November 2026: σ has a carrier too. `RigPoseSource.parameters(for:)` passes the body's
  `strideScale` to the rig, whose step length and arm swing scale with it, so a body-age tier still lengthens or shortens the
  walk's stride on every painted figure.)
  The daily age **replaces axis one in the picture**: the body is the chosen figure family's painting at today's age. Body age
  itself stays as the veiled Notes entry, the detail page and the widget's tapped age line.
- **Spirit and slope (axis two, spec §10.1).** Both read the morning tier; LP4 Step C would move spirit to current energy. The
  daily age is a third, different reading (night, sleep, movement against the person's own days); the cross-table in section 7
  shows it is not the tier in disguise.
- **The acute picture rule (spec §7.4, §10.6: "急性层黄 / 红 → 画面无任何变化").** The strain override would add the figure's
  age to what the picture shows on acute days. Question 3.
- **The Settings switch "body age off" (spec §6.4, §10.2).** Today it hides every age, locks the body at the middle tier and drops
  the age linework. The daily age has no years and no peer comparison, but people turn body age off because age framing upsets
  them (Bonner 2022, spec §6.4), and a figure that turns old can do the same. Question 4.
- **Calibration (spec §6.4, §10.6).** Today the body is locked while body age calibrates. The daily age does not need body age's
  four gates; it needs 21 days of its own history (or the fixed cut before). The lock goes.
- **D-UI decisions.** D-UI-13 ("the body tiers will choose between painted figures by age; the cane belongs to the older
  figure's painting") is the hook this design fills; D-UI-16 (walk C; walks by age in the lab's `walk-variants.json`, which Roger
  has not reviewed); D-UI-14 (Home shows little: the line and the week strip go one tap deeper); D-UI-2 (every age is the
  illustrator's painting); D-UI-17 (daylight lights every age alike).
- **The figure's names.** The lab's registry calls the current figure `young`; Roger calls it the child. The resolver maps the
  `child` level to the first family's `young` body until the registry is renamed (question 7).

**Spec sections to change once Roger decides** (not edited here):

| Section | Today | Change |
|---|---|---|
| §1 one-sentence goal | "体型是几个月才变的基准年龄" | the figure's age is today against the person's own days |
| §6.1 | micro-life is "the only daily number" | add: the picture's daily age is a level, not a number; §6.1's reasons against a daily age in years stand |
| §6.4 display rules | the cane tied to "older" (≥ +5); opt-out locks the body; calibration locks the body | the cane leaves body age; opt-out per question 4; no lock |
| §10.1 table | "小人本身: 体型（几个月）… Δ 五档" | the figure's age (daily) from the daily-age level |
| §10.2 axis one | five tiers, κ σ ρ, cane, 4-week smoothing, opt-out, calibration lock | rewritten as the daily age; κ, σ, ρ and the smoothing leave the picture |
| §10.6 sketch states | "基准年龄校准中 → 体型锁持平"; acute yellow / red "画面无任何变化" | the daily age's own states (no data → middle; travel → middle); question 3 |
| §10.8 assets | "人物身体（5 姿态 × 5 体型…）" | figure families × ages × postures |
| §11.1 packages | SceneEngine "体型平滑" | Insights computes the daily age; SceneEngine maps it |
| §13 tests | body smoothing goldens; 25 body × posture snapshots | the daily-age goldens; family × age × posture snapshots |
| §14 cold start | "第 1–4 周 体型锁持平" | the fixed cut for the first 21 days |
| §15 parameters | the "体型五档" row | weights, clips, the 56 / 21-day history, the cuts, the overrides |
| §16 honesty | — | the daily age is a picture of the person's own days, not a measurement |

Also: `docs/specs/ui-scene-elements.md` ("月尺度：小人的身板与虚实"), the Methods page (`MethodsContent`), the onboarding tour's
picture page, and `docs/architecture.md` §6 (the versions table).

## 10. Where it lives

- **The level type.** `FigureAgeLevel` in VitalsCore (`child`, `middle`, `old`; string raw values; an `ageRank` for ordering that
  is never encoded), because Insights produces it and SceneEngine, SceneRendering, WidgetCore and Storage read it, and the widget
  process does not link Insights (the same reason `StatusTier` lives there).
- **The function.** A pure, deterministic `FigureAge` in **Insights** (`Sources/Insights/FigureAge/`): `FigureAge.score(today:)`
  from one `DailyEngineOutput` and the previous output's steps, and `FigureAge.level(score:history:)` from the scores of the
  previous 56 calendar days, recomputed from the stored engine outputs (as `Ingestion.InsightsNightRows` already rebuilds the
  engine's windows for Insights), so it depends only on engine outputs and labels. It carries its own rules version
  (`FigureAge.rulesVersion`, starting at 1) beside Insights' version; changing a weight or a cut bumps both. Insights is where the
  morning's display tier, confidence and haze are made, and the daily report is "the single source for the picture and its
  details" (R-P7-3), so the figure's age belongs there. AgeEngine was considered: it owns body age, but the daily age is not an
  age estimate and must not inherit its weekly ledger or its version's recompute.
- **Recorded so a past day never changes.** The `DailyReport` gains an additive `figureAge` summary (level, score, percentile or
  fallback, reason, the history's size, rules version). `ReportStickiness` already pins the first-shown display tier of a cycle and
  turns every later change into a revision; the figure's age joins it the same way (`ReportShown` records the level shown).
  Corrections, late Apple data and engine upgrades append revisions; the week strip reads the shown level. No engine output
  changes, so no ModelEngine or AgeEngine bump; Insights bumps once (the report's shape grows) and stored reports rebuild once,
  as for Insights 1.3.0.
- **To the picture.** `SettlementFacts` gains `figureAge: FigureAgeLevel?` (additive key, absent in old snapshots), `SceneComposer`
  passes it into `SceneParameters.figureAge`, and the snapshot carries it to the widget. Nil (no report yet, no data, old
  snapshots) draws the middle age. SceneEngine's version bumps with that output change. `BodyShape` and `BodyShapeSmoother` stay
  for decoding, and the renderer stops reading κ once every painted age exists.
- **The seam for the resolver lane.** The other lane builds `(figure family chosen by the person, FigureAgeLevel) → painted body`.
  The contract this design proposes: the resolver gets exactly those two values; when a family has no painting for that age yet it
  takes the nearest painted age (ties toward middle), then the reference figure; it never reads a score, a real age or body age.
  Until the middle-aged and older figures arrive, every level resolves to the current figure, so wiring the level in changes
  nothing visible.

## 11. Questions for Roger

Each has a recommendation; anything left unanswered follows it.

1. **The rule.** The figure's age each morning from last night's heart, last night's sleep and yesterday's steps, each against
   your own normal; the best quarter of your own recent days child, the hardest quarter old, the rest middle-aged.
   *Recommended: yes (rule A).*
2. **How lively.** Rule A changes the figure on about half of all mornings (a typical run lasts one or two days). Calmer options:
   hysteresis (rule B, 48% of mornings) or 20 / 60 / 20 (rule C, 48%, fewer child's and old days).
   *Recommended: A, since Roger asked for an age that changes every day; revisit after two weeks on his own phone.*
3. **Strain days.** On an acute yellow night, or for a week after a red night, force an old day (the slope is already at its
   steepest), or let the score decide (rule G: 57% of infection-cluster nights old instead of 67%)?
   *Recommended: force old, and change spec §7.4 / §10.6's "the picture adds nothing on acute days" for the figure's age only;
   the line says "your nights point to extra strain", the wording Roger already approved for the alert.*
4. **Body age off.** When body age is turned off in Settings, should the figure's age still change? *Recommended: one switch.
   Turning body age off also keeps the figure at the middle age, and there is no separate switch for the figure's age (fewer
   settings). Ask again if testers want the daily age without body age.*
5. **During the day.** *Recommended: set once each morning; nothing moves it during the day in v1 (spirit and the sky already
   follow the day). A nap lift is reconsidered after a month.*
6. **The names.** child / grown-up / old-timer (小孩 / 大人 / 老人) in the line, or child / middle-aged / old (小孩 / 中年 /
   老人)? *Recommended: child / grown-up / old-timer: "middle-aged" sounds like a verdict, "grown-up" like a day.*
7. **The current figure.** Is it the child (Roger's word) or the young adult (the lab's `young`)? *Recommended: the child level
   for now; when the illustrator paints a younger child, the current figure becomes `young` and a fourth level is added
   between child and middle.*
8. **The week strip and the child's-day moment** (section 8, items 2 and 3). *Recommended: both, in the notebook layer; no
   streaks, badges or notifications.*
9. **Women who do not record their cycle** get more old days in the second half of their cycle (42% against
   22% in the lab). *Recommended: accept for v1 and say in Methods that recording the cycle in Health makes the figure fair
   to it; onboarding already asks for the cycle.*
10. **Real-data check before it ships.** *Recommended: an lr-inspect section that replays Roger's own store through the rule and
    shows his last 90 days as a strip, before any UI; then a TestFlight build with the week strip.*

## 12. What is uncertain

- **Synthetic people.** Drinking, late nights, trips and the cycle are the lab's assumptions about how much they move the readings
  (`docs/replay-results.md`, sections 2–16), not measurements. The shares by construction are 25 / 50 / 25; what the preview tests
  is how levels spread over time and what each kind of night does.
- **The weights and the cut** are product judgements; the fallback cut comes from the synthetic population's quartiles.
- **The cycle adjustment** narrows the luteal gap for women who record their cycle from 14 to 9 points (36% / 22% → 33% / 24%
  old); a better fix (ranking a luteal morning only among the person's luteal mornings, or the engine's own phase-stratified
  baseline on more nights) is a follow-up.
- **SDNN-only Apple Watches** (Series 8–11, SE) have no nightly HRV z, so their night part is heart rate and breathing only. In
  the lab they spread the same (24 / 48 / 28 and 25 / 48 / 27 against 24 / 47 / 29 on Series 12), but whether their old days mean
  as much is not something the lab can tell.
- **How it feels** cannot be simulated: whether a 30-year-old enjoys an old-timer's day, or a 60-year-old a child's, is for
  Roger's phone and the testers.
