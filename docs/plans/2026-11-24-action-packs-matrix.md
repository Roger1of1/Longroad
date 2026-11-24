# Action packs by age, slope and weather: the matrix

Written on the evening of 23 November 2026 in Seattle; the file name carries the UTC date (24 November). Dates below are
Seattle dates.

Status: **a discussion with Roger, in progress.** This page is its record. Sections 3 to 9 are the lead's proposal until
Roger answers; section 10 holds the questions put to him and his answers, section 11 his decisions in his own words. Nothing
here is built: no code, clip, art or engine output changes with this page, and implementation is planned separately once the
matrix is decided. Branch: `claude/action-packs-matrix`, cut from the work branch `claude/sleepy-meitner-fcf9up` at
`cbf649ee`.

Roger's request, as the coordinating session relayed it: a session of its own "跟我讨论怎么设置不同年龄坡度天气对应的动作包"
(to discuss with me how to set up the action packs for the different ages, slopes and weather).

It builds on the action pruning of 14 November 2026 ([research/2026-11-14-action-pruning.md](../research/2026-11-14-action-pruning.md),
section 10, built as `FigurePacks`), whose criterion stands: an action stays only if it shows the body's state and a signal
the app really has can start it. The pictures for Roger (the option comparisons, rendered on the rig in the lab) are in
[specs/ui-mocks/action-packs/](../specs/ui-mocks/action-packs/README.md).

## 1. Where the discussion stands

| # | Question | Recommendation | Roger |
|---|---|---|---|
| 1 | One channel per variable (section 3), not a hand-made table of every cell | Yes | asked 23 November |
| 2 | How much the slope changes (section 4) | A: the manner of the walk and the fine figure's stops | asked 23 November |
| 3 | How the older man rests on the steep slope | A: a pause on the cane first; sitting when tired | asked 23 November |
| 4 | Whether the figure answers the weather (section 5) | B: one glance when the sky has changed, no props | not asked yet |
| 5 | Shading the eyes under a clear sky (the app icon's pose) | Optional; only with the sun ahead | not asked yet |
| 6 | An umbrella in the rain | No, not in the first version | not asked yet |
| 7 | The widget's drawn clips: which first (section 8) | The grown-up's walk, stand and seat, then the older man's | not asked yet |
| 8 | The widget ignores slope and weather for the figure's action | Yes | not asked yet |
| 9 | What the illustrator paints (section 9) | The two older bodies' half-closed and closed eyes first | not asked yet |
| 10 | The app's Home figure stays on the rig while this matrix is built (section 12) | Assumed; to confirm | not asked yet |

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

## 3. What each variable is, and the proposal: one channel each

Three facts shape everything below.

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
"灵活，有代表性而且在组合里合理" (flexible, representative, sensible in combination). So:

**Each variable owns one channel of the figure, and a cell is the channels laid over each other.**

| Variable (its time scale) | What it says | Its channel in the figure | State |
|---|---|---|---|
| Age (the day) | who walks today | the body, the gait's character, the age's own gestures and its way of resting | built |
| Energy (now) | how tired | tempo (cadence, foot lift), blinks, yawns, **how often and how long it stops** | built |
| Slope (the day) | how hard today's road is | **the manner of the walk on the hill** (stride, lean, arms) and whether a fine figure stops at all | only the lean |
| Weather (the next hours) | what is coming | **one glance when the sky has changed**; nothing held, nothing worn | nothing |
| Posture (now) | what the person is doing | which base plays: the walk, the stand, the seat, the book, the run | built |
| Recovering (after a workout) | just exercised | the after-exercise picks, ahead of everything else | built |

Two rules keep the channels apart, both from the idle-animation research: **tempo belongs to energy** (if the slope also
slowed the beat, a fine figure on the steep slope would look like a tired one on the gentle slope), and **age is carried by
stride, spine and how the body gets down and up**, never by tempo.

When several causes hold at once, one plays: recovering first, then a cue (the check-in's tell, the sky's change, a focus
session's end), then the cell's weighted picks.

## 4. The slope layer (proposal)

**The walk's manner, every age** (a tuning of parameters the rig already has; starting values for the lane to tune and show):

| Tier | The walk | A fine figure's stops |
|---|---|---|
| Flat (Go) | the stride opens (about +8 %), the arms swing freer, upright | none: the child and the grown-up walk on; the older man only pauses on his cane, rarely, and does not sit |
| Gentle (Steady) | as today | as today |
| Uphill (Care) | the stride shortens (about −8 %), more lean | as today |
| Steep (Recover) | the stride shortens (about −18 %), the most lean, the same beat | every age takes a breather now and then, the child too (a deep breath every 40–60 s); the older man sits as often as he pauses |

- **The tired column does not change with the slope.** Energy already sets how often a tired figure stops. The drained older
  man is stopped for about 54 % of a walk today (the pruning's lane B); if the steep slope also cut his walking between stops
  to, say, 0.7 of today's, that share would pass 60 %, which no longer reads as walking, and the posture says the person is
  walking now. No cell keeps a walking figure stopped for more than about 55 % of the time.
- **A stop on a hill is catching breath, in the age's own way:** the child stands and breathes deep; the grown-up puts a
  hand on his lower back; the older man folds both hands on his cane, and sits when tired. These are today's stop gestures:
  the slope adds no new clip.
- **Standing, the seats and the run** are unchanged (they already stand, sit and run on the slope).
- A steep slope must read as taking the hill slowly, never as struggling: the head stays up (the tired floor of 20 November
  2026 holds on every tier), nobody bends over with hands on knees unless recovering, the older man never folds over his cane.
- The downhill approved for planning on 10 November 2026 (not built) would take the flat's manner with a backward lean; it
  is not designed here.

**Option B, not recommended for the first version:** each tier its own signature walk (on the steep slope the grown-up
pushes a hand on his thigh as he climbs and the older man plants the cane ahead and draws himself up; on the flat the child
skips a step now and then). Three or four new gaits to make, judge on three bodies and keep through every later change, for
days that are one in four.

## 5. The weather layer (proposal)

- **A: nothing.** The weather stays scenery; it reaches the figure through energy, as today.
- **B, recommended: one glance when the sky has changed, and nothing else.** The first time the picture is seen after the
  sky turned (to cloudy, to rain, to clear), the figure looks up at the sky's piece once, then goes on with its cell's picks:
  under new rain the tired picks follow (the glance ties the cloud to the yawn); under a sky that cleared, a stretch follows
  (the older man: a deep breath). Once per change, never repeated while the sky holds, seated figures included (a look up from
  the seat). No prop, no new art; two retired clips come back with a cause (`look_up_sky`, `seat_look_up`), which reverses a
  part of the cut of 14 November 2026: then they played at random, now they would answer the sky.
  - *Optional, a separate yes:* under a clear sky, with the sun's piece ahead of the figure, the standing figure may shade
    its eyes and look along the road, rarely (`shade_eyes`, the app icon's pose, also cut on 14 November).
- **C, not recommended for the first version: props.** An umbrella in the rain, a hand held out to the drops. It needs the
  rain painted over the whole picture and an umbrella painted for three bodies (the older man's near hand holds his cane),
  and in the widget three or four more sets of frames for each age. It would say "it is raining", which the cloud says
  already, and nothing about the body. The hat is out by D-UI-13 (no hat, no backpack).

## 6. The matrix (as proposed)

Walking, the richest posture. "As built" is section 2's row for the age. The energy column sets the rate; the slope the
manner and the fine column's stops.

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
- **The weather, over every row:** the glance once after a change (section 5, B). Clear, cloudy and rain otherwise change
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

Proposal:

1. **The widget's figure ignores slope and weather.** No slope or weather variant is drawn; the picture around the figure
   carries both.
2. **Each age gets the same four roles, as two-second loops:** walk, stand, seat, and the age's one tell (the child's yawn;
   the grown-up's hand on his back; the older man's both hands on his cane). The long sequences stay the child's, or go
   first if space is short.
3. **Order:** (0) Roger's look at 2062.2, so nothing is paid for before the technique holds on his phone; (1) the grown-up's
   walk, stand and seat; (2) the older man's walk with the cane, stand on the cane, and seat; (3) the two tells; (4) the tired
   seat for each; (5) recovering last (the older man never bends to his knees: his stand on the cane serves).
4. **Cost:** steps 1 and 2 are six sets, about $90–150; with step 3, eight sets, about $120–200.

| Role (when it shows) | Child | Grown-up | Older man |
|---|---|---|---|
| Walk (walking, running; fine) | drawn (her own painting) | step 1 | step 2, with the cane |
| Stand (standing; fine) | drawn | step 1 | step 2, hands on the cane |
| Seat (reading, resting; fine) | drawn | step 1 | step 2, the cane beside him |
| The tell (tired, standing or walking) | drawn (standing yawn) | step 3: hand on his lower back | step 3: both hands folded on the cane, head level |
| Tired seat | drawn (seated yawn) | step 4 | step 4 |
| Recovering | drawn (hands on knees) | step 5, or his tell | his stand on the cane |
| Sequences | A (walk, stop, stretch), B (tired yawn) | none | none |

## 9. What the illustrator paints for each age

Nothing in sections 4 to 6 needs new paint: the rig moves the parts she has painted. What is owed or optional:

| For | What | Why | Needed for |
|---|---|---|---|
| Grown-up, older man | the eye half-closed and closed | the stand-ins are copies of the open eye, so neither body blinks: the tired column's heavy blinks, the yawn's shut eyes and the doze show on the child only | every tired cell of two of the three ages |
| Grown-up, older man | the yawn mouth; the far hand open | the yawn and the brow wipe reach with the far hand | the tired and recovering cells |
| Each age | her look at the generated frames before they ship, and the written consent | D-UI-21 left it open; owner to-do 3 in progress | the widget's steps 1 to 5 |
| Each age, optional | one key drawing for each widget role (walk, stand, seat, tell) in her own hand | generated frames follow her drawing more closely than a composed sheet of parts | the widget, if the generated frames read as generated |
| Optional, only if chosen | a rock to sit on | the older man would sit on a stone instead of the ground (the stone chain is retired, not deleted) | section 4 |
| Optional, only if chosen | an umbrella; rain over the whole picture | section 5, C | not recommended |

The scenery (six skies, two grounds, the sky's pieces) is already on her list (the art brief of 13 November 2026).

## 10. Questions put to Roger, and his answers

Three at a time, each with a recommendation; anything left unanswered follows the recommendation
(`docs/working-with-roger.md`).

**Round 1 (the evening of 23 November 2026): the frame and the slope.**

1. One channel per variable, laid over each other (section 3), or a hand-made table of every cell? Recommended: the
   channels. *Answer: pending.*
2. How much the slope changes: A, the walk's manner and the fine figure's stops (section 4); B, signature walks for each
   tier; C, nothing (today). Recommended: A. *Answer: pending.*
3. The older man on the steep slope: A, a pause with both hands on his cane first, sitting when tired; B, he always sits
   down; C, only a deep breath on his feet. Recommended: A. *Answer: pending.*

**Round 2: the weather** (questions 4 to 6 of section 1). Not asked yet.

**Round 3: the widget and the illustrator** (questions 7 to 9). Not asked yet.

**Round 4: what never plays, the premise of section 12, and the matrix as a whole.** Not asked yet.

## 11. Decisions (Roger's words)

None yet. Each answer is recorded here with its date and his words in Chinese, and section 1's table follows.

## 12. Assumptions and what is not verified

- **The app's Home figure stays on the rig while this matrix is built**, and drawn frames stay the widget's (and the
  unmerged Home prototype's on `claude/v3-figure-frames-app`). The matrix above is affordable only because a rig action is
  a clip, not a paid set of frames. If Roger means to move Home's figure to drawn frames soon, the matrix must shrink to what
  section 8 can carry. To confirm with him.
- The share of mornings on each slope tier and at each age comes from the replay lab's synthetic people, not from real use.
- Every number in section 4 (the stride's change, the intervals, the 55 % cap) is a starting value for the implementation
  lane to tune on review media and show Roger; none is measured.
- The option pictures are the lab's rig on the three bodies; nothing was built into the app or run on a Mac or a phone.
- The widget's space numbers at half height are the UI plan's measurement of 21 November 2026 on another branch.
- Not in this discussion: the day rhythm the idle-animation research proposes (a stretch after waking, more sitting and
  yawns before bed), a tap on the figure, the run's packs.
