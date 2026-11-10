# Picture Combinations: As Many As the Science Supports

Date: 10 November 2026. Status: **approved for the plan by Roger on 10 November 2026** (items 1 and 2: "这两个可以，写到计划里";
the principle and the review of pinned rules: "我现在主要是要尽可能打出最多的组合同时背后的科学依据要makesense所以过去钉死的一些规则
也要酌情修改"). Nothing here is built or adopted in code yet; each item says what it still needs before it changes what a person
sees. **Section 5's proposals: "基本同意" (Roger, 10 November 2026)**, so R3, R4 and R6 go ahead to their preregistration and
simulation; each still comes back to him with numbers and renders before it ships.

## 0. The foundation (Roger, 10 November 2026)

> "我们以后广告的一个pitch会是：我们的数据计算都是相对于自己（此刻，几小时前，几天前，几周前，一个月前……）所以我们每个变量都要灵活，
> 有代表性而且在组合里合理，这是整个app的foundation"

Every quantity the app shows is the person against themselves at a stated time scale. Each variable must be **flexible** (it
really moves at its scale), **representative** (it stands for one real thing about the body) and **sensible in combination**.
It is the product's foundation and a future advertising pitch; spec §1 carries it.

| Time scale | Part of the picture | Compared with | State |
|---|---|---|---|
| Now | Posture; spirit | What the person is doing; their energy now against their own day | Posture built; spirit is item 1 |
| Hours | The sky; the position on the road | The next hours' forecast; today so far | Built |
| Days | The figure's age | Last night and yesterday against the person's own recent nights | Shadow (phase 1); R4 moves its reference to the last 7 nights |
| Weeks | The slope; the weight carried | This week against the person's own month; two weeks' sleep debt | Slope built, the downhill is item 2; the weight is R6 |
| A month or more | (none that is relative to self) | Body age compares with peers of the same age and sex, not with the person | **Gap**, see R7 and R8 |

## 1. The principle

The picture should show as many different combinations of its parts as the body's signals honestly support. Two tests, both
required:

- **Variety.** A person sees many different pictures over a month, and surprising ones (an old man striding downhill, a child
  trudging up a hill) really occur.
- **It makes sense.** Every combination that can appear has a plain, true story behind it ("a strong week, a rough night, and a
  second wind this afternoon"). A combination with no honest story must not appear.

Rules pinned in earlier phases are open to revision where they cost combinations without a scientific reason. A rule that
changes an engine output still goes through the usual route: a preregistration before any replay run, versions and fingerprints
(CLAUDE.md).

**How the two tests are measured** (a replay-lab section, to build with item 2's simulation):

- Coverage: per person, how many distinct pictures (age × slope × spirit × sky) appear in four weeks, and the share of mornings
  in each cell.
- Independence: for each pair of parts, how much one tells about the other (the conditional split tables, as section 43.D7 does
  for age and slope).
- Sense: a table with one line of story for every cell that can appear; a cell without a story is a defect in the rules.

## 2. Where the picture stands today

| Part of the picture | Follows | Time scale | Changes |
|---|---|---|---|
| The figure's age (new, `DailyFigureAge`) | Last night's heart and sleep and yesterday's steps, against the person's own normal | A day | About half of all mornings |
| The slope (flat, gentle, uphill, steep) | The sustained HRV band of the last week against the person's own four weeks | A week | Slowly; about three quarters of mornings are the gentle slope |
| The spirit (head up or down, foot lift, cadence) | A copy of the slope's tier | (the slope's) | With the slope |
| The posture (walk, stand, read, run, rest) | What the person is doing now | Now | Any time |
| The sky | The energy forecast | An hour | Hourly |

The age and the slope can disagree (replay section 43.D7, a Linux preview on synthetic people: an old-timer on the flat on about
19% of Go mornings, a child on the uphill on about 17% of Care mornings, each about five or six days a year). But the figure's
energy can never disagree with the slope, no slope goes down, and on a strain day every part collapses to one picture (steep
slope, lowest spirit, old-timer).

**The idea that organizes the changes: one time scale per part.** The body's state is read at several time scales that the
literature treats separately: the hour (sleep pressure and the circadian rhythm, the two-process model), the night against
recent nights (day-to-day HRV and resting heart rate), the week against the month (the rolling 7-day mean against the person's
baseline, as in HRV-guided training), and months (fitness and the slow markers behind body age). If each part of the picture
reads one scale, and reads what its slower neighbour does not already explain, the parts are independent by construction and
every combination has a story: "this month", "this week", "last night", "right now".

## 3. Item 1 (approved): spirit follows current energy (LP4 Step C)

**What changes for a person.** The figure's head, step height and cadence follow how much energy the person has now (their
latest answer to "How do you feel?", else the body's prediction from the same forecast as the sky), no longer the morning's
slope tier. An old-timer's day with a bright afternoon strides; a child's day in the afternoon dip drags its feet. The spirit
can change during the day; the slope still does not.

**Where it stands.** The design is [LP4](2026-10-22-lp4-scene-axes-design.md): Steps A and B are built and in `main` with no
visible change (`CurrentEnergyPolicy`, `SpiritReading`, the shadow reading on every snapshot), and since 31 October 2026 each
check-in records what the figure would have shown (lr-inspect section 6f scores it against the energy then answered). Step C,
the switch, waited for Roger's go and for two to three weeks of check-ins on his phone.

**Decision (Roger, 10 November 2026): do it.** The look at the evidence becomes a check before the switch ships, not a gate on
planning it.

**Steps.**

1. Read lr-inspect section 6f on Roger's own store (the same store copy as the daily age's device check 82; one pull serves
   both). Report exact matches, the mean ordinal error and the bias for the Step C picture against the morning-tier spirit, as
   counts and differences, never his values. If Step C is not at least as close as the morning tier, bring the numbers to Roger
   before switching.
2. Step C as the LP4 addendum lists it: `spiritPolicy: .currentEnergy` in the composition root; `SceneParameters.spiritReading`
   and the snapshot's predicted timeline with their transitions, so widgets change the spirit on time with the app asleep; the
   Energy readout ("estimated" when predicted); the VoiceOver words; `ReloadBudget.Reason.checkIn` (LP4-D16); the spec (§1,
   §10.1, §10.2, §10.6), the Methods page and the scene-elements reference.
3. A SceneEngine version bump with its fingerprints (the composition changes), the goldens of the legacy policy kept as the
   proof that `.morningTier` still reproduces the old picture.
4. Linux checks, a Mac round, then a TestFlight build; Roger looks at it on his phone for a week.

**Open choices (LP4's defaults stand unless Roger says otherwise).** How long an answer stays valid (3 hours, cut by recorded
sleep and the 04:00 scene day, LP4-D2–D4); the band mapping of the 1–5 answer (LP4-D5).

## 4. Item 2 (approved): a downhill

**What changes for a person.** On mornings when the week is clearly better than the person's own usual, the road goes gently
down instead of lying flat. Today the best tier (Go) is the flat, so nothing in the picture says "easier than usual".

**This is a new meaning, so it is designed and simulated first.** The slope's tier is an engine output that the replay results
judge (tables 37.P and 37.Z), so the rule is preregistered: objectives, constraints, candidates and tie rules are committed
before any replay run, and the grid is not changed after seeing results.

**Steps.**

1. A preregistration draft for Roger's approval. Objectives: a downhill on roughly 5–10% of mornings per person, similar across
   ages and sexes and across Apple Watch classes; never on a strain day or within a week of a red night; no flapping (a
   downhill lasts at least two mornings on median). Candidates to compare, all from signals already computed:
   - the Go tier held for N mornings in a row (N in 3, 5, 7);
   - the 7-day rolling ln rMSSD above the SWC band's upper edge by a margin (1×, 1.5×, 2× the band's half-width), with the
     tier's hysteresis;
   - either of those and no behaviour finding open (short sleep, late nights).
   Tie rule: the simplest candidate that meets every objective; if none does, no downhill.
2. The replay-lab simulation (Linux preview, then the Mac for official numbers): frequency per person, run lengths, what comes
   before and after, how often each age walks it, and section 1's coverage, independence and sense tables.
3. The picture: a fifth `SlopeTier` (`downhill`, a small negative angle, about −5°), the ground line and wash descending, the
   walk and the standing holds on a descent (its own check of the lean, the feet and the scarf, with renders for Roger), the
   position and projection along a descending road, widgets and the lock screen's monochrome slope, the words ("Downhill" /
   「下坡」 in the slope line, VoiceOver, Methods).
4. Storage and versions: the tier is stored by name, so a new case is additive, and an older build reading it falls back to the
   flat; the engine that holds the rule and SceneRendering bump with their fingerprints.
5. Roger's decision on the simulated rule and the renders, then the build.

**Open questions for that draft.** Whether the downhill replaces the flat for the best mornings or is a fifth step beyond it
(recommended: a fifth step, so the flat keeps meaning "a good, ordinary day"); whether the walking suggestion changes on a
downhill day (recommended: no new advice in v1, the picture only).

## 5. Pinned rules to revisit (proposals; each awaits Roger's word)

Each row: the rule as pinned, what it costs in combinations, the proposed revision and why it still makes sense.

| # | Pinned rule | Cost | Proposal | Scientific sense | Needs |
|---|---|---|---|---|---|
| R1 | Spirit copies the slope's tier (spec §10.2) | Spirit never disagrees with the slope | Item 1 | The hour's alertness (two-process model) is a different quantity from the week's recovery | Approved; section 3 |
| R2 | The best tier is the flat (spec §10.1) | Nothing shows "better than usual" | Item 2 | A sustained rise of the 7-day HRV mean above the person's band is as real as a fall | Approved; section 4 |
| R3 | A strain day forces everything: steep slope, lowest spirit, old-timer (spec §7.4, §10.6; the daily age's override, approved earlier on 10 November) | One picture for every strain day | Keep the steep slope (strain is what the slope means that day). Let the age follow its score but never a child's day. Let the spirit follow current energy but never above the middle band | A strain night varies: some people feel fine by the afternoon, and the score already makes about 57% of such nights old without the override. A child's day or a bouncing figure on a strain night has no honest story | Roger's word (it reverses part of his answer of the same day); a replay check of the split |
| R4 | The age's heart part compares last night with the nights 7–21 days back, so it shares the slope's signal (design note §3) | Age and slope lean the same way (child 36% on Go, 17% on Care) | Compare last night with the person's own last 7 nights for the heart part, so the age reads "last night against this week" and the slope "this week against this month" | Daily HRV against its own 7-day rolling mean is the standard daily reading in HRV-guided training; the week against the baseline is the standard trend reading | A preregistered comparison in the replay lab: today's rule, the 7-night reference, and a half-way blend; judged on section 1's tables and on what drinks, a short night and a good streak do. Must run before phase 2 shows the age |
| R5 | The slope has four fixed angles and the gentle slope on about three quarters of mornings | The road rarely changes | **No change recommended.** Varying the angle inside the band would draw noise | The band is the smallest worthwhile change: movement inside it is by definition not meaningful. Variety comes from the other parts | Nothing |
| R6 | Sleep debt over two weeks (κ·D) is computed for the forecast and drawn nowhere (scene-elements reference, "not on screen") | A two-week signal with no picture | Draw it as the weight the figure carries (the backpack of spec §10.2's build row): light when the last two weeks' sleep is paid up, heavy when it is owed | Sleep debt is an established quantity in the fatigue models the forecast already uses, on its own time scale between the night and the month | Roger's word; whether the illustrator paints a backpack per figure; a replay check of how often each weight appears |
| R7 | The build (stoop, stride, cane) follows body age against peers and moves over months (spec §6.4, §10.2) | With painted ages it has no clear place | Decide with phase 2 of the daily age: the painted age shows the day; the slow body-age signal keeps its own line in the details and no longer bends the figure | Two "ages" bending one figure cannot both be read; the note for the daily age already moved the cane and the lock away from body age | Phase 2 design |
| R8 | Body age is measured against peers (spec §6.2: the median person of the same age and sex) | It is the one number that is not the person against themselves, so it sits outside the foundation and the pitch | Add a months-scale reading that is relative to self: the slow markers (cardio fitness, sleeping heart rate, sleep regularity, walking speed) now against the person's own values three months ago, as "this season against last". Keep the peer comparison as an optional line in the details | The same markers and hazard conversions as body age, differenced against the person's own past instead of a population norm; a change within the measurement's own noise (MDC95) shows as no change | An audit of every variable's reference first (section 7, step 0); then a design note; how it is drawn is open (a candidate: the season of the landscape) |

Not proposed, for the record: letting the posture follow the body's state instead of what the person is doing (the posture is
the only part that answers "now, what am I doing", and Focus depends on it); showing a child's day on the steepest slope.

## 6. Not in this plan

- A run cycle for the running posture (workouts): not approved yet; it is a clip to make with the figure-motion tools.
- The Home redesign discussed the same day (the picture as the whole screen, tappable parts, the notebook layer one level
  down): under discussion, three questions open with Roger (progress, "Home direction, under discussion").

## 7. Order

0. An audit of every variable a person can see: what it is compared with (the person at which window, a population, or an
   absolute number), its time scale, and whether it meets the foundation's three tests; with a proposal for each that does
   not (`docs/research/2026-11-10-self-relative-audit.md`).
1. The daily age's phase 1 Mac round and device check 82 on Roger's store (already planned), reading section 6f in the same
   pass (item 1, step 1).
2. Item 1, Step C (code exists up to the switch; the smaller change).
3. In parallel: one preregistration draft covering item 2's downhill and R4's reference window (and R3's split if Roger
   agrees), with section 1's coverage, independence and sense tables as its common yardstick; then the simulation.
4. Item 2's picture work after Roger approves a rule; R6 after his word and the illustrator's.
5. The daily age's phase 2 (the figure's age on screen, R7) when a second age is painted.
