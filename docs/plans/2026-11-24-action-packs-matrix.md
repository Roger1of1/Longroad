# Action packs by age, slope and weather: the matrix

Written and decided on the evening of 23 November 2026 in Seattle; the file name carries the UTC date (24 November). Dates
below are Seattle dates.

**Status, 14 December 2026:** `claude/action-packs-matrix` is wholly in the work branch and was deleted on 6 December 2026
(D-18). Parts are built since. Row 7's first two steps: the drawn-figure widget plays the grown-up's walk, stand, seat and run
and the older man's walk, stand and seat as drawn packs ([widget-animation.md](../handoffs/widget-animation.md), "The drawn
packs"; [drawn-ages.md](../handoffs/drawn-ages.md)); no age's tell is drawn yet. Row 10 changed: the scene Home's figure plays
drawn frames since 1 December 2026 (D-UI-23, [drawn-home.md](../handoffs/drawn-home.md)). Row 8 changed: since 4 December 2026
the drawn widget's picture draws the weather and its figure is bent to the slope (widget-animation.md). The slope and weather
channels of sections 3–5 are not checked here; see [progress](../progress.md). The status as first written follows.

Status: **decided by Roger, not built.** He was shown what plays today, the proposal and the options
([the page](../specs/ui-mocks/action-packs/README.md), with the options played by the lab's rig), and answered every
question at once: "先全部按推荐吧，每个年龄/坡度/天气有各自的合理的动作就行" (take every recommendation for now; it is enough that
each age, slope and weather has its own sensible actions). "先" is "for now": he judges the result on review media, and every
number below stays a starting value. No code, clip, art or engine output changes with this page; implementation is planned
separately (section 10 is the lead's outline for that plan). Branch: `claude/action-packs-matrix`, cut from the work branch
`claude/sleepy-meitner-fcf9up` at `cbf649ee`. The decision has no number in the UI decisions yet: other branches are adding
decisions in parallel, so it is entered there when this branch is integrated.

Roger's request, as the coordinating session relayed it: a session of its own "跟我讨论怎么设置不同年龄坡度天气对应的动作包"
(to discuss with me how to set up the action packs for the different ages, slopes and weather).

It builds on the action pruning of 14 November 2026 ([research/2026-11-14-action-pruning.md](../research/2026-11-14-action-pruning.md),
section 10, built as `FigurePacks`), whose criterion stands: an action stays only if it shows the body's state and a signal
the app really has can start it.

## 1. What was decided

| # | Question | Decided (Roger, 23 November 2026) |
|---|---|---|
| 1 | A hand-made table of every cell, or one channel per variable (section 3) | **One channel per variable** |
| 2 | How much the slope changes (section 4) | **A: the manner of the walk, and whether a fine figure stops.** No signature walk for each tier |
| 3 | How the older man rests on the steep slope | **A: a pause with both hands on his cane first; he sits when tired** |
| 4 | Whether the figure answers the weather (section 5) | **B: one glance when the sky has changed, no props** |
| 5 | Shading the eyes under a clear sky | Not taken. It was offered as optional, outside the recommendations, so his answer does not cover it; it stays out unless he asks for it |
| 6 | An umbrella in the rain | **No** |
| 7 | The widget's drawn clips: which first (section 8) | **The grown-up's walk, stand and seat, then the older man's, then each age's tell**, after his look at the flicker on his phone |
| 8 | The widget's figure and the slope and weather | **It ignores both**; the picture around it shows them |
| 9 | What the illustrator paints (section 9) | **The grown-up's and the older man's half-closed and closed eyes first**; nothing new for the slope and the weather |
| 10 | The app's Home figure stays on the rig while this is built (section 11) | The premise, said to him in the same message and not contradicted; not a ruling of its own. **Changed on 26 November 2026:** Roger decided that generated frames go to Home's figure too, in a second step after the widget ("两处都用，分两步"; `docs/history/progress-2026-11-21-to-2026-11-30.md`, "Drawn frames for the two older bodies and the run") |

**The test he set**, in his words: "每个年龄/坡度/天气有各自的合理的动作". Each age, each slope and each weather must show its
own sensible action. Section 6 answers it row by row; section 10 makes it the acceptance check.

## 2. What plays today

As built on the work branch (`Sources/FigureRig/FigurePacks.swift`; SceneRendering's `RigPoseSource` picks the cell). A cell
is the age drawn, the energy column and whether the body is recovering from a workout; the posture picks the table.

| Age (body, walk) | Walking | Standing, fine (a pick every 3–8 s) | Tired (low, drained) |
|---|---|---|---|
| Child (the reference, `childDay`) | the livelier walk, no stops | weight shift, deep breath, stretch, a bounce on the toes | yawn, weight shift, deep breath; the walk stops for a deep breath every 20–30 s (drained 10–16 s) |
| Grown-up (`middle`) | a steadier walk; a stop with a hand on his lower back every 36–54 s | weight shift, deep breath, shoulder roll | hand on back, yawn, deep breath, weight shift; the stop every 18–27 s (drained 10–15 s), longer |
| Older man (`older`, the cane) | short steps on the cane; every 30–45 s a pause on the cane (two in three) or a seat on the ground | weight shift, deep breath, a pause on the cane | deep breath, cane pause, weight shift, yawn; stops every 15–22 s (drained 10–15 s), sitting more and longer |

- **Seated** (resting, reading; every age alike): a deep breath, a glance up from the book; tired adds a yawn and, resting
  only, a doze.
- **Recovering** after a workout, standing: hands on the knees once, a brow wipe, a deep breath (the older man: deep breath,
  cane pause, brow wipe).
- **Cues:** a focus session's end, a stretch (the older man a deep breath); a check-in, its tell (tired a yawn, high a stretch).
- **Energy** also sets the walk's cadence, foot lift and head, and the tired column's heavy blinks (painted lids exist on the
  child only).
- **The slope** reaches the figure as the ground it stands on and a forward lean of the walk (0.3° per degree of slope);
  the stride does not shorten (`strideSlope` 0 for the walks; the run has 0.6).
- **The weather** reaches the figure not at all.
- **The Home Screen widget's drawn figure** (Internal and Beta, D-UI-21) is the child whatever the day's age: six two-second
  loops (walk, stand, standing yawn, seat, seated yawn, hands on knees) and two sequences (walk, stop, stretch, 10 s; a tired
  yawn, 6 s), chosen by posture, energy column and recovering (`DrawnFigureDrawing`). A drawing stands on level ground on
  every slope.

## 3. One channel per variable

Three facts shaped the design.

1. **The weather is the energy forecast, and it already moves the figure.** The sky is the two-process forecast for the next
   one to three hours (spec 10.3), not the real weather; on the scene Home its piece carries the note "Energy · rain until
   12:19 PM". With no check-in in force, the figure's energy band is the same forecast read now (`CurrentEnergyPolicy`): clear
   implies high, rain is low or drained. So under a rain cloud the figure already plays the tired column. Only a check-in
   (valid three hours) separates the two: "rain, and I feel fine".
2. **The slope is the day's, and it is the gentle slope on about three mornings in four** (the picture-combinations plan,
   section 2, a Linux preview on synthetic people). Flat (Go), uphill (Care) and steep (Recover) are the unusual days. Work
   spent on a tier is seen in proportion.
3. **The rain is a piece in the sky, beside the figure, not rain falling on it** (the cloud with a few strokes, on the side
   the figure is not on). A figure sheltering from it would answer something the picture does not draw.

The full cross of age, slope, weather, energy, posture and recovering is 3 × 4 × 3 × 2 × 5 × 2 = 720 cells. Nobody can
judge 720 packs, and most would be alike. Roger's foundation of 10 November 2026 gives the way through: each variable is
"灵活，有代表性而且在组合里合理" (flexible, representative, sensible in combination). So, decided:

**Each variable owns one channel of the figure, and a cell is the channels laid over each other.**

| Variable (its time scale) | What it says | Its channel in the figure | State |
|---|---|---|---|
| Age (the day) | who walks today | the body, the gait's character, the age's own gestures and its way of resting | built |
| Energy (now) | how tired | tempo (cadence, foot lift), blinks, yawns, **how often and how long it stops** | built |
| Slope (the day) | how hard today's road is | **the manner of the walk on the hill** (stride, lean, arms) and whether a fine figure stops at all | to build; today only the lean |
| Weather (the next hours) | what is coming | **one glance when the sky has changed**; nothing held, nothing worn | to build; today nothing |
| Posture (now) | what the person is doing | which base plays: the walk, the stand, the seat, the book, the run | built |
| Recovering (after a workout) | just exercised | the after-exercise picks, ahead of everything else | built |

Two rules keep the channels apart, both from the idle-animation research: **tempo belongs to energy** (if the slope also
slowed the beat, a fine figure on the steep slope would look like a tired one on the gentle slope), and **age is carried by
stride, spine and how the body gets down and up**, never by tempo.

When several causes hold at once, one plays: recovering first, then a cue (the check-in's tell, a focus session's end, the
sky's change), then the cell's weighted picks.

## 4. The slope layer

**The walk's manner, every age** (a tuning of parameters the rig already has; starting values for the lane to tune and show):

| Tier | The walk | A fine figure's stops |
|---|---|---|
| Flat (Go) | the stride opens (about +8 %), the arms swing freer, upright | none: the child and the grown-up walk on; the older man only pauses on his cane, rarely, and does not sit |
| Gentle (Steady) | as today, unchanged to the bit | as today |
| Uphill (Care) | the stride shortens (about −8 %), more lean | as today |
| Steep (Recover) | the stride shortens (about −18 %), the most lean, the same beat | every age takes a breather now and then, the child too (a deep breath every 40–60 s); the older man sits as often as he pauses |

- **The tired column does not change with the slope.** Energy already sets how often a tired figure stops. The drained older
  man is stopped for about 54 % of a walk today (the pruning's lane B); if the steep slope also cut his walking between stops
  to, say, 0.7 of today's, that share would pass 60 %, which no longer reads as walking, and the posture says the person is
  walking now. No cell keeps a walking figure stopped for more than about 55 % of the time.
- **A stop on a hill is catching breath, in the age's own way:** the child stands and breathes deep; the grown-up puts a
  hand on his lower back; the older man folds both hands on his cane, and sits when tired (question 3). These are today's
  stop gestures: the slope adds no new clip.
- **Standing, the seats and the run** are unchanged (they already stand, sit and run on the slope).
- A steep slope must read as taking the hill slowly, never as struggling: the head stays up (the tired floor of 20 November
  2026 holds on every tier), nobody bends over with hands on knees unless recovering, the older man never folds over his cane.
- The downhill approved for planning on 10 November 2026 (not built) would take the flat's manner with a backward lean; it
  is not designed here.

**Not taken (option B):** a signature walk for each tier (on the steep slope the grown-up pushing a hand on his thigh as he
climbs, the older man planting the cane ahead and drawing himself up; on the flat the child skipping a step). Three or four
new gaits to make and keep, for days that are one in four. The older man's hand on his lower back was also shown as not
possible today: his near hand holds the cane, so it would be a new far-hand clip; it was not asked for.

## 5. The weather layer

**Decided (option B): one glance when the sky has changed, and nothing else.** The first time the picture is seen after the
sky turned, the figure looks up at the sky's piece once, then goes on with its cell's picks. Once per change, never repeated
while the sky holds, never during recovery. No prop, no new art; two clips the cut of 14 November 2026 retired come back as
cue-only clips with a cause (`look_up_sky`, `seat_look_up`): then they played at random, now they answer the sky.

| The sky turns | The figure's answer | What follows |
|---|---|---|
| to cloudy (a dip is coming) | the glance up at the cloud | its picks go on as before |
| to rain (in the dip now) | the glance up at the cloud | the tired column's picks, a yawn first; unless a check-in holds the band, then only the glance |
| to clear (a good window) | the glance up, then a stretch (the older man a deep breath) | the fine column's picks |

- Standing, the glance plays over the stand. Walking, the figure stops for it as for a walking stop and walks on (never
  during a focus session's walk). Seated, it is the look up from the seat, and no stretch follows.
- **Not taken:** nothing at all (option A); props (option C: an umbrella needs the rain painted over the whole picture, an
  umbrella for three bodies of whom one holds a cane, and three or four more sets of widget frames for each age, to say "it
  is raining", which the cloud says already). The hat is out by D-UI-13.
- **Not taken, and open to a later yes:** shading the eyes under a clear sky with the sun's piece ahead of the figure
  (`shade_eyes`, the app icon's pose, cut on 14 November). It was shown as optional, not as a recommendation.

## 6. The matrix, and his test

**Each age its own** (built; unchanged):

| Age | Its walk | Its own gestures | Its way of resting |
|---|---|---|---|
| Child | light and quick (`childDay`) | a bounce on the toes, a stretch | stands and breathes deep; walks on most of the time |
| Grown-up | steady (`middle`) | a shoulder roll, a hand on his lower back | stops with a hand on his back |
| Older man | short steps on the cane (`older`) | a pause with both hands on the cane | the pause on the cane, and a seat on the ground |

**Each slope its own** (to build):

| Slope | Its walk | What a fine figure does |
|---|---|---|
| Flat | open stride, free arms | walks on without a stop |
| Gentle | today's | the age's rare stop |
| Uphill | shorter stride, more lean | the age's rare stop |
| Steep | shortest stride, most lean | a breather now and then, at every age |

**Each weather its own** (to build): section 5's table. The glance alone for the cloud; the glance and then the yawns for
the rain; the glance and then a stretch for the clearing sky.

**The cells, walking** (the richest posture). "As built" is section 2's row for the age. The energy column sets the rate;
the slope the manner and the fine column's stops.

| Age | Slope | The walk | Fine (high, steady) | Tired (low, drained) |
|---|---|---|---|---|
| Child | flat | `childDay`, stride open | walks on | as built: stops for a deep breath |
| | gentle | `childDay` | walks on | as built |
| | uphill | shorter stride, more lean | walks on | as built |
| | steep | shortest stride, most lean | a deep breath every 40–60 s | as built |
| Grown-up | flat | `middle`, stride open | walks on (no stop) | as built: stops with a hand on his back |
| | gentle | `middle` | as built: the rare stop with a hand on his back | as built |
| | uphill | shorter stride, more lean | as built | as built |
| | steep | shortest stride, most lean | the stop every 30–45 s | as built |
| Older man | flat | `older`, a lighter cane | a pause on the cane every 45–70 s, no seat | as built: pauses and sits |
| | gentle | `older` | as built: pause 2, seat 1 | as built |
| | uphill | shorter stride, more lean | as built | as built |
| | steep | shortest stride, most lean | pause 1, seat 1 | as built, capped at about 55 % stopped |

- **Standing:** the age's picks by energy column, as built, on every slope.
- **Seated (resting, reading):** as built, every age and slope.
- **Running:** the run, no picks.
- **Recovering:** as built, ahead of the slope's and the weather's layers.
- **The weather, over every row:** the answer once after a change (section 5). Clear, cloudy and rain otherwise change
  nothing by themselves: rain already brings the tired column unless a check-in says otherwise.

## 7. What never plays

- Anything that reads sad or unwell: a head held down, hands on the knees outside recovery, the older man folded over his
  cane, a doze over the person's own reading.
- Anything aimed at the viewer or at nothing: a wave, a turn to the viewer, a point at the sky, a nod at nobody.
- A stop or a seat while a focus session's walk carries the figure along the road.
- An age's gesture on another body: the cane's pause is the older man's, the bounce on the toes the child's, the shoulder
  roll and the hand on the back the grown-up's.
- A weather answer more than once per change of the sky, or during recovery.
- A prop that is not painted.
- More than about 55 % of a walk spent stopped.

## 8. The widget's drawn clips: which cells first

Facts:

- Only the child is drawn. On a grown-up's day (about half of all days) and an old-timer's day (about a quarter) the
  prototype shows the child.
- A set of drawn frames costs roughly $15–25 to generate (the coordinating session's estimate; the raw generations recorded
  in `Widget/DrawnFigure/PROVENANCE.md` cost less, retries and rejected clips are the rest). Roger's line for such costs, 16
  November 2026: "100美元以下都没关系，主要是400美元重新生成所有视频就太亏了".
- **Space, not money, is the limit.** The child's set is 14.87 MB of fonts against a cap of 16 MB. With the figure at half
  the widget's height (U-3 of the UI plan on `claude/ui-plan`, approved 20 November 2026) the same set measures 21.47 MB, and
  the ten-second sequence alone 7.22 MB. A widget extension has about 30 MB of memory, and Internal and Beta bundle the fonts
  twice. Three ages cannot each carry today's eight clips.
- A drawing stands on level ground, so a slope costs nothing and shows nothing in the figure; the scene around it draws the
  slope and, with U-3, the sky's piece.
- The phone's verdict on the flicker (TestFlight 2062.2) is still owed.

Decided:

1. **The widget's figure ignores slope and weather.** No slope or weather variant is drawn; the picture around the figure
   carries both.
2. **Each age gets the same four roles, as two-second loops:** walk, stand, seat, and the age's one tell (the child's yawn;
   the grown-up's hand on his back; the older man's both hands on his cane). The long sequences stay the child's, or go
   first if space is short.
3. **Order:** (0) Roger's look at 2062.2, so nothing is paid for before the technique holds on his phone; (1) the grown-up's
   walk, stand and seat; (2) the older man's walk with the cane, stand on the cane, and seat; (3) the two tells; (4) the tired
   seat for each; (5) recovering last (the older man never bends to his knees: his stand on the cane serves).
4. **Cost:** steps 1 and 2 are six sets, about $90–150; with step 3, eight sets, about $120–200. The order and the estimate
   are decided; each generation run is still started with Roger's go at that time, as paid work on his accounts has been.

| Role (when it shows) | Child | Grown-up | Older man |
|---|---|---|---|
| Walk (walking, running; fine) | drawn (her own painting) | step 1 | step 2, with the cane |
| Stand (standing; fine) | drawn | step 1 | step 2, hands on the cane |
| Seat (reading, resting; fine) | drawn | step 1 | step 2, the cane beside him |
| The tell (tired, standing or walking) | drawn (standing yawn) | step 3: hand on his lower back | step 3: both hands folded on the cane, head level |
| Tired seat | drawn (seated yawn) | step 4 | step 4 |
| Recovering | drawn (hands on knees) | step 5, or his tell | his stand on the cane |
| Sequences | A (walk, stop, stretch), B (tired yawn) | none | none |

**Note, 28 November 2026 (Seattle; the decisions above are unchanged).** Drawn and installed as packs on
`claude/drawn-frames-handover` (Internal and Beta only): the grown-up's walk, stand and seat (step 1); the older man's stand
and seat (step 2); and, outside the table's roles, a run for the grown-up and for the child. The older man's walk (step 2) is
still being drawn: Roger turned down two versions on 27 and 28 November. Steps 3 to 5 are not drawn. The widget picks a pack
for each state through one table, WidgetCore's `DrawnFigurePlays`; its lists already name the tell (`tell`), the tired seat
(`tiredSeat`) and recovering (`recover`), so each plays once drawn and baked. Details: `docs/handoffs/drawn-ages.md`.

## 9. What the illustrator paints for each age

Nothing in sections 4 to 6 needs new paint: the rig moves the parts she has painted. What is owed or optional (the first
two rows are already what `docs/handoffs/characters.md` says to ask her for, and the P3 batch of her parts brief):

| For | What | Why | Needed for |
|---|---|---|---|
| Grown-up, older man | the eye half-closed and closed | the stand-ins are copies of the open eye, so neither body blinks: the tired column's heavy blinks, the yawn's shut eyes and the doze show on the child only | every tired cell of two of the three ages |
| Grown-up, older man | the yawn mouth; the far hand open | the yawn and the brow wipe reach with the far hand | the tired and recovering cells |
| Each age | her look at the generated frames before they ship, and the written consent | settled on 5 December 2026 (Roger: she has granted everything; owner to-do 3): not asked again | the widget's steps 1 to 5 |
| Each age, optional | one key drawing for each widget role (walk, stand, seat, tell) in her own hand | generated frames follow her drawing more closely than a composed sheet of parts | the widget, if the generated frames read as generated |
| Optional, not asked for | a rock to sit on | the older man would sit on a stone instead of the ground (the stone chain is retired, not deleted) | section 4 |

The scenery (six skies, two grounds, the sky's pieces) is already on her list (the art brief of 13 November 2026). No
umbrella and no rain over the whole picture: option C was not taken.

## 10. For the implementation plan (the lead's outline; nothing here is built)

The plan is written separately. What it has to cover, as read from the code on 23 November 2026:

- **The walk by slope** (the lab's `walk-variants.json` and `lab/rig.js`, FigureRig's `WalkGait` and `WalkSolver`): the
  stride and the arm swing by tier for the four walks (`childDay`, C, `middle`, `older`). The walks' `strideSlope` is 0
  today and only shortens; an open stride on the flat needs the gentle tier as the zero point. **At the gentle tier every
  walk stays identical to today's to the bit** (Roger's walk C of 28 October 2026 is untouched there), which the walk's
  fingerprints in `tools/test_player.js` and the Swift goldens can hold. The lab and the Swift port stay equal within 0.01 px.
- **The stops by slope** (`FigurePacks.swift`): the fine column's `FigureWalkBreaks` by tier (flat: none, and for the older
  man a rare cane pause without the seat; steep: a breather for every age, the older man's pause and seat one to one), the
  tired column untouched, and a test that no cell's stopped share passes the cap. The pack's cell, or `walkBreaks(for:)`,
  gains the slope tier.
- **The sky's change** (`FigureActionTriggers.Cue`, `RigPoseSource`): a cue beside `focusEnded` and `energyReported`, played
  once for a change of `SceneParameters.weather` when the picture is next seen; it needs the time of the last transition
  (the snapshot's weather timeline has it) and a memory of the change last answered. `look_up_sky` and `seat_look_up` leave
  `FigurePacks.retired` as cue-only clips. One cue a glance: the check-in's tell first, then a focus session's end, then
  the sky.
- **Versions:** SceneRendering's version and the fingerprints its walk and poses move; no SceneEngine change is expected
  (to verify: the weather's transitions already travel in the snapshot).
- **Evidence for Roger before anything is adopted**, at Home's size, light and dark, as video in the side panel: the three
  ages on the four slopes, 30 s of walking each, fine and tired; the three changes of the sky on each age, standing, walking
  and seated; the gentle tier before and after (identical).
- **The acceptance check is his sentence:** on those sheets each age is told apart by its gait and its rest on every slope;
  flat, gentle, uphill and steep are told apart by the walk and the stops at the same age and energy; each change of the sky
  has its own answer; nothing of section 7 appears.
- **Validation:** the Linux list of the pruning's section 8, then one Mac round on the integrated branch (CLAUDE.md).
- **The widget** is a lane of its own, gated by section 8's step 0 and Roger's go for each generation run; it also needs the
  space savings the UI plan lists (U-3) before three ages fit.
- **The illustrator's two rows** of section 9 go to her through Roger; the rig shows the heavy blinks on the two older
  bodies the day her eyes arrive, with no change of code.

## 11. Assumptions and what is not verified

- **The app's Home figure stays on the rig while this matrix is built**, and drawn frames stay the widget's (and the
  unmerged Home prototype's on `claude/v3-figure-frames-app`). The matrix above is affordable only because a rig action is
  a clip, not a paid set of frames. Roger was told this premise with the questions and did not contradict it; if Home's
  figure moves to drawn frames, the matrix must shrink to what section 8 can carry. **26 November 2026:** he decided
  that it does move, in two steps (the widget first, then Home, beginning with the grown-up's walk alone), and that
  nothing is generated yet. What of sections 4 to 6 survives on drawn frames has not been worked out.
- The share of mornings on each slope tier and at each age comes from the replay lab's synthetic people, not from real use.
- Every number in section 4 (the stride's change, the intervals, the 55 % cap) is a starting value for the implementation
  lane to tune on review media and show Roger; none is measured.
- The option pictures are the lab's rig on the three bodies; nothing was built into the app or run on a Mac or a phone.
- The widget's space numbers at half height are the UI plan's measurement of 21 November 2026 on another branch.
- Not in this decision: the day rhythm the idle-animation research proposes (a stretch after waking, more sitting and
  yawns before bed), a tap on the figure, the run's packs.

## 12. The discussion's record

**Asked** on the evening of 23 November 2026 (Seattle), in Chinese, with the page: what plays today, the three findings, the
proposal, and round 1's three questions (the frame; how much the slope changes; how the older man rests on the steep
slope), each with a recommendation; the page's lower half previewed rounds 2 to 4 (the weather, the widget, the illustrator
and what never plays) with their recommendations. The message also said that the stride's change on the steeper tiers is
not built and so not in the clips, and that the older man cannot put a hand on his back today.

**Roger's answer**, the same evening, in full: "先全部按推荐吧，每个年龄/坡度/天气有各自的合理的动作就行".

**The lead's reading of it** (interpretation, his to correct):

- "全部按推荐" covers the recommendations of all four rounds, since all were on the page he answered: section 1's rows 1 to
  4 and 6 to 9.
- An option shown as optional and not recommended is not covered: shading the eyes (row 5) stays out.
- "先" makes the decisions provisional on what he sees: review media come before anything is adopted in the app.
- "每个年龄/坡度/天气有各自的合理的动作就行" is the bar and the limit: every age, slope and weather has its own sensible
  action (section 6), and nothing more elaborate is wanted (no table of 720 cells, no signature gaits, no props).
- Paying for the widget's frames is not started by this answer: the order and the estimate are decided, each run still
  takes his go (section 8).
