# Action pruning: the library by body state, and per-age packs (14 November 2026)

**Status, 14 December 2026:** built on the work branch on 14–15 November 2026 from section 10 (the plan to build; lane B):
FigureRig's `FigurePacks`, SceneEngine 3.13.0's `recovering`, SceneRendering 3.22.0 (`CHANGELOG.md`, "The action pruning, lane
B"; [the figure-animation handoff](../handoffs/figure-animation.md), its first lines;
[progress, 6 to 20 November 2026](../history/progress-2026-11-06-to-2026-11-20.md), "The action pruning and its lanes"). Not in
`main`. The status as first written follows.

Status: **proposal, phase 1** (an audit off `claude/sleepy-meitner-fcf9up` at `46e76da5`). Documentation only: no code, clip, art,
manifest or engine output changed, nothing adopted. A reviewer checks this note; implementation lanes build it after Roger's
answers to section 7.

## Roger's request

Roger reviewed the option D prototype ([the prototype note](2026-11-14-option-d-prototype.md): a half-closed blink, a yawn, the
sad walk, the happy cheer, the look-around that turns to the viewer, the wave, the head scratch, the point at the sky and the
sweater under the swinging arm). He said, in Chinese (“有很多动作都是无用功，而且只是给自己徒添麻烦的……像眨眼、打哈欠，能体现出一个劳累的身体状态。但是伤心的走……会给人一种负面的能量，我觉得用户就肯定不想看到它……所以我觉得得做一次比较大的精简，就是看哪些交互姿势是真的有用，能体现出身体状态，而哪些姿势就是完全为了做姿势而做的……老头走着要坐下来，然后中年人走着走着可能要扶一下腰，或者是休息一下，然后小孩走的话可以活泼一点……得给不同年龄段分出真正有意义的走路的姿势包与相对应的交互体验，不然的话只是在做无用功”), in a faithful English translation:

> Many actions are wasted effort and only make trouble for ourselves. Some are necessary — blinking, yawning — because they show
> a tired body state. The sad walk gives off negative energy; users certainly won't want to see it. The happy cheer might be OK
> but is a bit out of nowhere. The look-around that turns to look at you is completely unnecessary, and the interaction is stiff.
> The wave hello is completely unnecessary. The head scratch could become a simple interaction, but the hand is still unnatural.
> Pointing up at the sky is out of nowhere, totally unnecessary. The sweater showing while walking makes basically no difference;
> don't gild the lily. So we need a big pruning: find which interactions/poses are truly useful and show the body state, and which
> exist only for the sake of having a pose. Screen the whole action library and keep only those, mapping specific ages/states to
> specific actions. For example, the old man walks and then needs to sit down; the middle-aged man, while walking, may put a hand
> on his lower back, or rest a moment; the child can walk more lively. Each age group needs a truly meaningful walking pack with
> matching interaction experience; otherwise it's wasted work.

**The criterion used below:** an action stays only if it shows the body's state (age, energy, what the body just did) and a signal
the app really has can start it. An action with no signal, or one that shows a mood, a social gesture or the view, is a pose for
its own sake and is cut.

## The answer

**Built as revised in [section 10](#10-review-and-the-plan-to-build-14-november-2026)**, after an independent review: the cut
stands; the build is smaller and the new cues read states.

- **Cut most of it.** Of the lab's 33 clips, 12 stay as they are, 3 are reworked and 18 are retired from every table. Of the 29
  picks and cues in the app's four trigger tables, 9 stay, 2 are reworked and 18 go (two of them, the long-seated head scratches,
  never play at all: section 2.2). Of the 9 option D clips, 2 stay (the half-closed blink and the yawn, as behaviour, with her art),
  1 is reworked (the head scratch) and 6 go, as Roger said.
- **What stays shows the body:** the breath, the blink, the weight shift, the deep breath, the yawn, the stretch after sitting
  still, catching breath with the hands on the knees, the brow wipe after a workout, sitting down on the ground and getting up.
- **Per-age walking packs** (section 4): the child day walks livelier; the grown-up puts a hand on his lower back and, when tired,
  stops for a moment; the older man walks and then sits down on the hillside, more often the lower his energy. Energy (the app's
  four spirit bands) picks the cell: yawns and heavy blinks when it is low or drained, rest stops that come sooner.
- **Three new clips** (section 5): `hand_on_back` (the grown-up), `seat_yawn` and `seat_doze` (tired on the ground seat). Plus
  three tunings that are not clips: a livelier walk for the child day, blinks that get heavy with low energy, and (Roger's call)
  a drained walk that reads tired rather than sad.
- **Interaction** (section 6): tapping the figure does nothing on the open Home today (the picture has no gesture, A1/A4); in the
  widgets it shows the age line for 3 s. Recommended: one response with a real signal, the check-in: when the person reports their
  energy, the figure shows it once (a yawn when tired). A tap response is optional and needs Roger to reverse A1.
- **Aliveness is kept** (section 3): the breath, the breeze, the blinks and the layered idle stay on every hold, and the standing
  figure still picks within 1–3 s of Home showing and then every 3–9 s, now from state actions.

## 1. The signals the app really has

What a trigger can read, and where it comes from. The pose source (SceneRendering's `RigPoseSource`) sees a `FigurePoseRequest`
each frame: `parameters` (`SceneParameters`), the slope, the time and `focusEnd`.

| Signal | Code path | Reaches the figure today? |
| --- | --- | --- |
| **Posture** (standing, walking, reading, running, resting) | `PostureMapper.posture` (SceneEngine): the watch's recognised activity (`ActivityRecognizer`: unknown → standing, walking → walking, exercising → running; sedentary under 10 min → standing, then reading); a focus session's kind overrides it (`SessionOverride`: reading, walking, exercising); seated 10 min or more becomes **resting** when E(t) > 0.1 after a workout, this morning's tier is Recover, or habitual bedtime − 30 min has passed (`isResting`) | yes: `parameters.posture` picks the manifest's plan and the trigger table |
| **Energy band** (high, steady, low, drained; unknown draws Steady) | `SpiritReading.band` (LP4 Step C, SceneEngine 3.11.0): a valid check-in (1 drained, 2 low, 3 steady, 4–5 high) or the two-process forecast's prediction (`CurrentEnergyPolicy`), capped at steady on a strain day (`strainCeiling`); its render vector `Spirit` (head pitch, foot lift, cadence: `SceneConstants.Scene.SpiritByTier`) | the vector drives the walk, the run and the stand's head (`RigPoseSource.parameters(for:)`, `WalkSolver.step`); **no table reads the band** |
| **Daily age** (child, middle, old) | `SettlementFacts.figureAge` → `SceneParameters.figureAge` → `SceneFigureBody.resolved(family:level:)` → a painted body (`FigureBodyCatalog.resolve`): child days draw the reference (painted `young`), middle the grown-up, old the older man with the cane | yes, as the body: one `RigPoseSource` per body; `FigurePostureTriggers.forAge` gives `old` its own standing table. Tables are chosen per body, so the reference plays the same on a child day and with no level (the request carries the level; nothing reads it) |
| **Slope** (flat 0°, gentle 5°, uphill 11°, steep 18°) | this morning's status tier (`SlopeTier`) | yes (the walk leans with it); it is the day's resistance, not terrain |
| **Weather** (clear, cloudy, rain) | `WeatherForecaster` from the two-process R(t): the energy forecast for the next hours, not the sky | in `parameters.weather`, unused by the figure. **No real weather or heat signal exists** (no weather service; the device's thermal state only slows the frames) |
| **A focus session ends** | `SceneRenderContext.focusEnd` → `FigurePoseRequest.focusEnd` | yes: the walk's stretch, or the standing table's `focusEnded` cue (within 10 s of the end) |
| **A walking segment moves the figure along the road** | `SceneFocusTimer.Travel` in `WatercolorFigureLayer` | not in the pose request |
| **Long seated** | `FigureCueDetector` counts a seated hold's time | wired, but **dead**: only the standing table names `longSeated`, and the stage accepts it on a seated hold only (`FigureActionStage.accepts`) |
| **A workout ended** | the posture leaves running (activity exercising → sedentary or unknown); E(t) then keeps the seated figure resting | only as a posture change; no cue. `lastWorkoutIntensity` stays in the forecast inputs |
| **Bedtime, wake time** | only through resting (bedtime − 30 min) and the predicted band, which falls towards bedtime | indirectly |
| **Recover morning** | the status tier: resting when seated, the steep slope, and often an old day | indirectly |
| **Time of day** | `SceneDaylight` lights Home's picture | not in the pose request |
| **What the person does** | a check-in (the band changes at once, `source == .reported`); starting or ending a focus session (the posture); a tap on the figure: widgets only (`ShowAgeLineIntent`, 3 s age line); on the locked Home a tap on the picture opens the paywall; on the open Home **the picture has no gesture** (`HomePicture`: "画上没有手势（A1）"; the in-app tap for age was removed on 9 October 2026, A4) | the check-in and the session, through the band and the posture |

## 2. Inventory

Verdicts: **keep** (as it is), **rework** (kept with another trigger or a tuning), **cut** (out of every product table and cue;
the file stays in `clips/`, marked retired: section 8).

### 2.1 The lab's clips (33, `examples/character-parts-lab/clips/`)

| Clip | What it shows | Signal that could start it (code path) | Verdict | Reason |
| --- | --- | --- | --- | --- |
| `idle_breathe` | the standing breath (hold) | standing posture | keep | the breath is the body itself; every hold's base |
| `shift_weight` | the weight moving from foot to foot | standing posture; more often at low energy | keep | standing tires the legs; a figure that never shifts looks stuck |
| `deep_breath` | a long breath in and out | focus end (old), low energy, after a run | keep | breathing shows effort and recovery |
| `yawn` | a yawn, a hand over the mouth | low or drained band (it falls towards bedtime) | keep | Roger: necessary, it shows tiredness. In no product table today: over the seat its hand jumps (reason for `seat_yawn`) |
| `stretch` | arms up, a stretch | focus end; standing up after a long seat | keep | stretching follows sitting still (Provine 1987) |
| `hands_on_knees` | bent over, hands on knees, catching breath | the run ending; the grown-up's drained walk | keep | plain exertion; in no product table today |
| `sit_ground_down`, `sit_ground_idle`, `sit_ground_up` | sitting on the hillside, resting, getting up | resting and reading; the older man's rest stop | keep | the seat Release already has on all three bodies |
| `read_ground_idle` | reading on the ground with the book | reading posture | keep | the posture itself |
| `seat_deep_breath` | the deep breath, seated | resting, reading | keep | as `deep_breath` |
| `read_glance_up` | the reader looks up from the page and back | reading | keep | part of reading, like the page turns; no pose put on |
| `wipe_sweat` | the far hand wipes the brow | a workout just ended (running → standing); "a hot day" has no signal | rework | keep only as the after-the-run cue; in no table today |
| `kick_stone` | a kick at a pebble | a child day with high or steady energy | rework | energy to spare is a child's body state; out of every other table |
| `scratch_head` | a hand scratches the crown (puzzled) | none ("odd data" is not a body state) | rework | out of the tables; Roger: it could become a simple interaction, but the hand is not natural yet (her `hand_far.scratch` is interim); see section 6 |
| `nod` | a nod (acknowledging) | none | cut | a social gesture; its seated use becomes `seat_doze` (a tired head drop, section 5) |
| `shrug` | "who knows" | the sketch states (`SketchFlags`) | cut | it shows the data, not the body |
| `wave` | a hello | Home appearing | cut | Roger: completely unnecessary |
| `look_up_sky` | looking at the sky | weather changes (the energy forecast) | cut | the view, not the body; the seat loop already lifts its gaze |
| `shade_eyes` | the hand shading the eyes (the app icon's pose) | the projection ahead (`projectedPosition`) | cut | a pose for the view. The icon is the illustrator's painting and is unaffected |
| `look_around` | up on the toes, scanning, a look back | none | cut | Roger: completely unnecessary (option D's turn to the viewer); the side view cannot turn the head |
| `cheer` | fists up, a bounce | a goal: the app has none but a session's end | cut | Roger: out of nowhere |
| `crouch_tie_shoe` | tying a shoe | setting off (standing → walking) | cut | a pose for its own sake |
| `pick_up` | picking something up | none | cut | no signal; the find is not drawn |
| `step_forward`, `step_back` | one step forward or back | none | cut | no state |
| `sit_down`, `sit_idle`, `stand_up` | sitting on a stone, resting, getting up | none: the picture has no stone (the grey stone is a lab placeholder) | cut | retired, not deleted: a painted rock would bring them back (decision 3) |
| `sit_look_around`, `sit_stretch_legs` | looking around, stretching the legs, on the stone | none | cut | the stone chain, and poses |
| `seat_look_up`, `seat_look_around` | the seated looks | resting | cut | the seat's own loop (`sit_ground_idle`) already drifts its gaze up and out; a pose for its own sake |

### 2.2 The app's trigger tables and cues (`Sources/FigureRig/FigureActionTriggers.swift`)

| Table (posture) | Pick or cue (weight) | Verdict |
| --- | --- | --- |
| `recommended` (standing; reading shared it before 10 Nov.) | `look_around` 2, `look_up_sky` 1, `nod` 1, `shrug` 0.75, `shade_eyes` 0.75 | cut |
| | `shift_weight` 2, `deep_breath` 1 | keep |
| | `scratch_head` 0.75 | cut (the clip is reworked, section 6) |
| | `kick_stone` 0.5 | rework: the child day only |
| | `stretch` 0.25 | rework: a cue only (focus end, standing up after a long seat) |
| | cue `focusEnded` → `stretch` | keep |
| | cue `longSeated` → `scratch_head` | cut: dead (named on a standing table, accepted only on a seated hold); replaced by `roseAfterLongSeat` |
| `resting` (on the ground) | `seat_deep_breath` 2 | keep |
| | `seat_look_up` 1, `seat_look_around` 1, `nod` 0.5 | cut (low and drained get `seat_yawn`, `seat_doze`) |
| `reading` (on the ground, the book) | `read_glance_up` 2, `seat_deep_breath` 1 | keep |
| | `nod` 1 | cut |
| `older` (the older man standing) | `shift_weight` 2, `deep_breath` 1.5 | keep |
| | `look_around` 2, `look_up_sky` 1, `nod` 1, `scratch_head` 0.75, `shade_eyes` 0.75, `shrug` 0.5 | cut |
| | cue `focusEnded` → `deep_breath` | keep |
| | cue `longSeated` → `scratch_head` | cut (dead, as above) |

The postures themselves (Resources/postures.json) all **keep**: walking plays the walk, running the run, standing holds
`idle_breathe`, resting and reading sit on the ground; the walk's stretch at a focus session's end (`FigureActionClips.stretch`,
the frozen version 1) keeps; stills (widgets, Reduce Motion) are unchanged.

### 2.3 Walks and the run (`walk-variants.json`, `WalkGait`)

| Set | What | Signal | Verdict | Reason |
| --- | --- | --- | --- | --- |
| `C` | the reference's walk, Roger's "most natural" | no level (the young reference) | keep | |
| `middle` | steadier, a little more lean | middle days (the grown-up) | keep | add `hand_on_back` and rest stops (section 4) |
| `older` | short, slow, knees bent, leaning, the cane stepping | old days | keep | add the sit-down rest |
| `child` | C's stride on a 0.84 s beat, livelier arms | only the TEST-ONLY child body | rework | on the reference's adult legs a 0.84 s beat scurries; the child day gets a tuning between C and it (`childDay`, section 5) |
| `run` | the jog | running | keep | |
| `A`, `B` | earlier walks | none | cut | history (Roger chose C on 28 October 2026) |

### 2.4 The option D prototype clips (lab only: generated pixels never ship, D-UI-2)

| Clip | Verdict | Reason |
| --- | --- | --- |
| Half-closed blink | keep | as behaviour: the player's heavy blink at low energy, with her `eye.half` (section 4.2) |
| Yawn with the yawning head | keep | the library's `yawn` and the new `seat_yawn`; the generated head is not used |
| Sad walk (the Recover walk with the sad head) | cut | Roger: negative energy. The walk under it is the product's drained walk: decision 2 |
| Happy cheer | cut | Roger: out of nowhere |
| Look-around that turns to the viewer | cut | Roger: unnecessary and stiff |
| Wave hello | cut | Roger: unnecessary |
| Head scratch with the generated hand | rework | Roger: a possible interaction; the hand waits for her paint |
| Point at the sky | cut | Roger: out of nowhere |
| Sweater filled under the swinging arm | cut | Roger: no difference |

### 2.5 Also in the lab

- Compose examples (`docs/specs/ui-mocks/actions/compose-examples/`, never canonical): `tired_catch_breath` keep as the softer
  alternative to `hands_on_knees`; `old_sit_pound_legs` rework only if Roger wants the older man to rub his knees on the ground
  seat (an age tuning of `sit_ground_idle`'s hand slide, not a new clip); `point_at_bird` and `happy_wave_hello` cut.
- The director's table (`clips/states.json`, the app's DEBUG tour): rework to the new vocabulary when lane B touches it (DEBUG only).

**Counts.** Lab clips: 12 keep, 3 rework, 18 cut. App table slots: 9 keep, 2 rework, 18 cut. Walks: 4 keep, 1 rework, 2 cut.
Option D: 2 keep, 1 rework, 6 cut. In all 27 keep, 7 rework, 44 cut.

## 3. Where the aliveness comes from after the cut

Roger on 9 November 2026: the figure was "not active enough on the phone; it feels like it sometimes gets stuck". The cut removes
looks and poses, not motion. What keeps the figure moving:

1. **The hold**, unchanged: the breath at depth 2 (`FigureActionStage.standingBreath`, `seatedBreath`: the shoulders and hands rise
   and fall about 1.5 pt each 4 s breath), the breeze in the scarf (`standingBreeze`, `seatedBreeze`), the layered idle on a
   standing hold (head, chest, hip and neck on unrelated periods). `HomeLivelyTests` keeps its rule: in every second of a hold some
   joint moves at least 1.5 pt.
2. **The blinks**, every 3–6 s as now, heavier and slower when energy is low (section 4.2): the face changes with the state.
3. **The picks**, as often as now: the standing figure picks within 1–3 s of Home showing, then every 3–9 s, never the same clip twice
   in a row; the clips left are longer (5–6 s against 3–4 s), so the figure is in a pick about half the time instead of a third.
   Fewer clips means more repetition: a young figure at steady energy alternates weight shifts and deep breaths, which is what a
   standing person does. If the review media look too even, raise the layered idle's head amplitude (0.6° to about 1.2°, a slow
   gaze drift) before adding any clip back.
4. **State-driven actions** that come and go with the data: yawns, a hand on the back, the after-run catch of breath, the stretch on
   standing up after a long seat, the check-in's tell.
5. **The walk's character**: the four walks by age, each times the band's spirit, and the walking packs' gestures and rest stops.
6. **The seats' own loops**: `sit_ground_idle` (10 s, every channel mid-move at the seam) and `read_ground_idle` (page turns, head
   tilts) never stop; their picks are extra.

## 4. Per-age packs

### 4.1 Evidence (read through search summaries: the paper pages did not open from this session, see section 9)

- **Gait and age.** Comfortable walking speed is homogeneous by decade, from about 1.43 m/s (men 40–49) down to about 0.94 m/s
  (women 80–99) (Bohannon and Williams Andrews 2011, 41 studies, 23,111 people). Older adults also take shorter, slower steps; the lab's
  `older` walk already does (the [sketch-to-animation note](2026-11-14-sketch-to-animation.md) has the gait-by-age and cane-gait
  sources, AAFP 2011 for the cane's two-point gait). Children's cadence falls and their step length grows with age (Dusing and Thorpe
  2007, ages 1–10); after about 4 years the pattern is mature and scales with leg length (Sutherland, in the sketch note). So
  "livelier" for a child is a quicker beat, a higher swing and freer arms.
- **Needing to sit.** Japanese government guidance puts an older person's continuous walking distance at about 500–700 m, shorter
  with age (cited in the AIJ study of rest places around Tokyo station); age-friendly guidance places benches about 150 m apart;
  older adults describe benches as what lets them walk at all ("benches become like porches", Ottoni et al. 2016). At 0.95 m/s,
  150 m is about 2.5 minutes. Home is seen in glances of seconds to a minute, so the packs compress that rhythm: the first rest within
  15–30 s of the walk showing, then every 35–120 s by energy (judgement).
- **Tired versus sad.** Gait with dysphoric mood is slower, with less arm swing, less vertical head movement and a slumped posture
  (Michalak et al. 2009; Roether et al. 2009 found the emotional gaits' features mostly in the arms' and the upper body's joint
  amplitudes). The product's drained vector (head −8°, the feet at 0.4 of their lift, cadence 0.8) is that list. Roger's "negative
  energy" reaction to the sad walk is the expected reading; tiredness reads better from what the body does (yawns, heavy blinks,
  stopping, sitting) than from a sadder walk (decision 2).
- **Yawns and stretches.** Yawning peaks in the hour before bed and after waking; stretching comes mostly after waking, and stretches
  often come with a yawn (Provine, Hamernik and Curchack 1987). A yawn lasts about 6 s on average (the lab's 4.7 s yawn is in range).
- **Blinks.** Blink duration, the delay before the lid reopens, the blink interval and lid-closing speed were the best markers of
  sleepiness in 129 drivers (Schleicher et al. 2008): a tired figure's blinks are longer and its lid comes up slowly.
- **The lower back.** Low back pain affected 619 million people in 2020; its prevalence rises with age, to a peak around 85 (GBD 2021
  low back pain collaborators 2023). So a hand on the lower back is not a middle-age peak; it is the recognisable gesture of a
  working-age back, which is what Roger asked for (his requirement; the grown-up's pack). The older man gets the sitting instead: his
  near hand holds the cane.

### 4.2 Rules shared by every age

- **Ages.** The pack follows the body drawn, so what is seen matches: the reference on a **child** day plays the child pack; the
  reference with no level (no record, a sketch, illustrations) plays **young** (today's behaviour, pruned); the grown-up plays
  **middle**; the older man plays **old**. A family drawn at a nearer age (no painting for the day's level) plays that body's pack.
- **Energy.** `SpiritReading.band` (high, steady, low, drained), and Steady when unknown, as the picture already draws it.
- **Blinks by band** (a player option, no clip): high and steady as now (0.10–0.15 s, every 3–6 s, 15 % doubles); low: the lid closes
  fast and opens slowly (the existing `BlinkShape.asymmetric`), and every third or fourth blink holds the half lid 0.5–0.9 s; drained:
  every blink asymmetric, every second or third a half-lid hold of 0.8–1.5 s. Only a body with painted half and closed eyes shows it:
  the reference today; the grown-up's and the older man's are stand-ins of the open eye (the illustrator's P1 brief).
- **Walk.** The body's walk times the band's spirit vector, as now. Decision 2 softens the drained and low walk on the rig's side.
- **No rest stop while a focus session's walking segment carries the figure along the road** (gestures still play over the walk), so
  the figure never slides while it stands or sits.
- **Running** is the run on each body, its cadence following the band (`cadenceGain` 0.6), with no picks; leaving it cues
  `exerciseEnded` on the stand that follows.
- **Cues** (standing): `focusEnded` (unchanged), `exerciseEnded` (new: the posture leaves running, within 10 s of the change as seen),
  `roseAfterLongSeat` (new, replaces the dead `longSeated`: a seated hold of 25 min or more ends in a stand or a walk), `energyReported`
  (new, section 6: a check-in changes the band).

### 4.3 The matrix

Weights after each clip; waits as first / idle wait, seconds. "Stop + X": the walk stops on a foot plant, X plays, the walk goes on.
"Every N s": N seconds of walking between two actions, drawn uniformly.

**Walking** (the watch reports walking, or a walking segment)

| Age (body, walk) | high | steady | low | drained |
| --- | --- | --- | --- | --- |
| child (reference, `childDay`) | the walk alone | the walk alone | `yawn` over the walk, every 30–60 s | `yawn` over the walk 30–50 s; stop + `deep_breath` every 60–90 s |
| young (reference, C) | the walk alone | the walk alone | `yawn` over the walk, 40–70 s | `yawn` 30–60 s; stop + `deep_breath` 60–90 s |
| middle (grown-up, `middle`) | the walk alone | `hand_on_back` over the walk, every 60–120 s | `hand_on_back` over the walk 40–80 s; stop + `hand_on_back` (a rest of 4–6 s) every 70–110 s | stop + `hands_on_knees` (two breaths) every 45–75 s; `hand_on_back` over the walk between |
| old (older man, `older`, cane) | stop + `deep_breath` on the cane every 90–150 s | sit on the ground (`sit_ground_down`, `sit_ground_idle` 8–12 s, `sit_ground_up`) every 75–120 s | sit 12–16 s every 50–90 s | sit 15–20 s every 35–60 s |

First action of a walking pack within 15–30 s of Home showing the walk.

**Standing** (activity unknown, or seated under 10 min; also the minutes after a run). Waits: high 1–3 / 3–7, steady 1–3 / 3–8, low
1–3 / 4–9, drained 2–4 / 5–10; old one second longer on the idle wait.

| Age | high | steady | low | drained |
| --- | --- | --- | --- | --- |
| child | `shift_weight` 2, `kick_stone` 1, `deep_breath` 0.5 | `shift_weight` 2, `deep_breath` 1, `kick_stone` 0.5 | `shift_weight` 2, `deep_breath` 1, `yawn` 1 | `yawn` 1.5, `deep_breath` 1, `shift_weight` 1 |
| young | `shift_weight` 2, `deep_breath` 1 | `shift_weight` 2, `deep_breath` 1 | `shift_weight` 2, `deep_breath` 1, `yawn` 1 | `yawn` 1.5, `deep_breath` 1, `shift_weight` 1 |
| middle | `shift_weight` 2, `deep_breath` 1 | `shift_weight` 2, `deep_breath` 1, `hand_on_back` 0.5 | `shift_weight` 2, `hand_on_back` 1, `deep_breath` 1, `yawn` 0.75 | `hand_on_back` 1, `yawn` 1, `deep_breath` 1, `shift_weight` 1 |
| old | `shift_weight` 2, `deep_breath` 1.5 | `shift_weight` 2, `deep_breath` 1.5 | `shift_weight` 1.5, `deep_breath` 1.5, `yawn` 0.75 * | `deep_breath` 1.5, `yawn` 1 *, `shift_weight` 1 |

\* The yawn on the cane body only if lane B measures it clean (the near arm stays on the cane, `RigSkeleton.holdArm`; the far hand
goes to the mouth); otherwise `deep_breath` takes its weight.

| Cue | child, young | middle | old |
| --- | --- | --- | --- |
| `focusEnded` | `stretch` | `stretch` | `deep_breath` |
| `exerciseEnded` | `wipe_sweat` | `hands_on_knees` | `deep_breath` (his near hand holds the cane) |
| `roseAfterLongSeat` | `stretch` | `hand_on_back` | `deep_breath` |
| `energyReported` | the band's tell: high and steady `deep_breath` (the child, high: `kick_stone`), low and drained `yawn` | high, steady `deep_breath`; low, drained `hand_on_back` | `deep_breath`; drained `yawn` * |

**Resting** (seated on the ground: after a workout, a Recover morning, bedtime − 30 min). The same for every age: only seat-keeping
gestures play over the seat, and the older man has put his cane down.

| high | steady | low | drained |
| --- | --- | --- | --- |
| `seat_deep_breath` 1, waits 2–5 / 8–15 | the same | `seat_deep_breath` 1.5, `seat_yawn` 1, waits 2–5 / 6–12 | `seat_yawn` 1, `seat_doze` 1, `seat_deep_breath` 1, waits 2–5 / 6–12 |

**Reading** (seated on the ground with the book; the book stays in the far hand)

| high | steady | low | drained |
| --- | --- | --- | --- |
| `read_glance_up` 1, `seat_deep_breath` 1, waits 2–5 / 5–12 | the same | `read_glance_up` 1, `seat_deep_breath` 1, `seat_yawn` 1 | `seat_doze` 1.5, `seat_yawn` 1, `seat_deep_breath` 0.5 |

**Running**: the run on every body and band; no picks.

### 4.4 Roger's examples, met

- **The older man walks, then needs to sit down.** On the hillside (the picture has no rock or bench; `sit_ground_*` already sits
  all three bodies in Release since 11 November 2026, the older man putting his cane down on the ground: `GroundSitTests`), more
  often and for longer the lower his energy, and on high energy only a pause on the cane. On what: the ground now; a painted rock later would let him sit on the stone
  chain (`sit_down`, `sit_idle`, `stand_up`, retired, not deleted), which suits an older man better (getting up off the ground is
  harder in life; judgement), and the pose library's `elder_rise` (pushing up with both hands on the knees).
- **The grown-up puts a hand on his lower back while walking, or rests a moment.** `hand_on_back` over the walk from steady down;
  at low energy he stops for a moment with the hand on his back; drained, he stops bent over with his hands on his knees.
- **The child walks livelier.** The child day's walk (`childDay`) and, with high energy, the Go vector on top; standing, a kick at a
  pebble now and then.

## 5. New clips, and what is a tuning instead

Kept to what a cell needs. Each is made with the figure-motion skill (beat sheets, `tools/motion.js make`), checked with
`node tools/clip_check.js` and `node tools/test_player.js`, and judged on contact sheets; hand speeds stay under the calm-hands limit
(no joint's step changing by more than 20 PSD px from one 30 fps frame to the next).

1. **`hand_on_back` (扶腰)**, about 3.6 s. A gesture (`track: gesture`, override, `entry.locomotion: any`): mask the near arm
   (shoulder, upper arm, forearm, hand), chest 0.5, neck and head 0.4; no hip, so it plays over the walk and over the stand. Beats:
   0–0.4 the near arm's swing damps; 0.4–0.9 the hand travels back on an arc to the lower back (a target in the pelvis's space at the
   lumbar, the palm in; the pose library's `elder_hand_back` arm, without its stoop); 0.9–2.4 a press and a small arch: the chest
   back 4–6° at 1.2–1.8 s and returning, the shoulders let down on a slow breath out, the eyes half at 1.3–1.9; 2.4–3.0 the hand
   comes off and swings down past rest; 3.0–3.6 it settles into the swing or the hang. Timing is judgement (no measured reference
   read); the arc and the hold follow the lab's `stretch_back` and `elder_hand_back` poses. Starts and ends wherever the body is.
   Slots: `hand_near.open` (flat palm; an interim derived from her hand, on every body) or `relaxed`; over the grown-up's coat the
   hand draws over the `skirt` at his back. For the grown-up only (the older man's near hand holds the cane; the reference does not
   need it). The near arm is the one painted on every body.
2. **`seat_yawn` (坐着打哈欠)**, about 5.0 s. A gesture over the ground seat that keeps it: mask chest 0.8, neck, head and the near
   arm, the near hand by targets. Beats from `yawn` (its head and chest channels copied, as `seat_look_up` was made from
   `look_up_sky`): 0–0.8 a slow breath in, the head tipping back about 8°, the eyes half; 0.8–1.4 the near hand leaves its knee (its
   target in the thigh's space at weight 1, handing over to one in the chest's space) and covers the mouth; 1.4–2.8 the peak: the
   eyes closed, a small tremble in the shoulders; 2.8–3.6 the hand goes back to its knee and the head sinks a little past level;
   3.6–4.2 a slow drowsy blink; 4.2–5.0 settle. A yawn lasts about 6 s on average (Provine). The near hand, drawn in front of the
   face, hides the mouth, so no mouth art is needed; on the reading seat the far hand keeps the book. Starts and ends seated, over
   `sit_ground_idle` or `read_ground_idle`. Slots: `hand_near.relaxed`, `eye.half`, `eye.closed` (painted on the reference;
   stand-ins of the open eye on the grown-up and the older man). Checks: `GroundSitTests.seatedPicks` on all four slope tiers and
   three bodies (the hips and the feet stay; no joint's step changing by more than about 2 pt in a frame) and the override chain
   rules in LIBRARY.md (a hand held by a target at its end held at weight 1 from the start of the next).
3. **`seat_doze` (坐着打盹)**, about 6.5 s. An additive gesture of the chest, the neck and the head (`reference: stand`), so the seat
   and the book stay. Beats: 0–0.6 the eyes go half; 0.6–3.2 the head sinks slowly forward (neck about 10°, head 14°, chest 3°: the
   pose library's `nap_seated` head), the eyes closed from 1.8; 3.2–3.45 the catch: the head comes up in a quarter of a second, the
   eyes open; 3.45–4.5 a blink or two; 4.5–6.5 the head eases back to the seat's own. The drop and the catch are judgement (the
   nodding-off of a reader in the afternoon dip or before bed; no measured reference read); the catch is the one fast move and stays
   under the limit above. Slots: `eye.half`, `eye.closed`. Over `sit_ground_idle` and `read_ground_idle`.

**Tunings, not clips:**

- **`childDay` walk** (walk-variants.json and `WalkGait`): C with about half the way to the lab's `child` set in each key: cycle about
  1.00 s (C 1.08, child 0.84), lift 0.28, `armAmp` 28, `elbow` 13, `lean` 1.5, `bobAmp` 0.052. The reference walks it on child days
  only. Show Roger C, `childDay` and `child` side by side on the reference (decision 5).
- **Heavy blinks by band** (the player's blink schedule, section 4.2).
- **The drained walk's mapping** (decision 2): in `RigPoseSource.parameters(for:)`, the head pitch no lower than −4° and the foot lift
  no lower than 0.55, on the walk and the stand; SceneEngine's vectors (spec 10.2, axis two) unchanged.

**Reused rather than made:** the older man's rest stop is the ground seat as it is (his body plays clips at 1.15 times their time);
the grown-up's drained stop is `hands_on_knees` (or `tired_catch_breath`, the compose example with softer knees, if Roger prefers);
the child's fidget is `kick_stone`; an older man's knee rub on the seat, if Roger wants one, is a tuning of `sit_ground_idle`'s hand
slide (5–7.4 s) into two slow rubs.

## 6. Interaction

**What exists.** On the open Home the picture has no gesture (`HomePicture`; A1, and the in-app tap for the age line removed on
9 October 2026, A4). On the locked Home a tap on the picture opens the paywall. In the widgets a tap on the figure shows the age
line for 3 s (`ShowAgeLineIntent`; the figure itself does not move). Indirectly the figure already answers the person: a check-in
changes the band (the walk's head, lift and cadence blend over), and a focus session's start and end change the posture (the stretch
at its end). Nothing else the user does makes the figure respond.

**Proposed, at most two, both showing state:**

1. **The check-in's tell (recommended).** When a check-in changes the band (`spiritReading.source == .reported`, a new band), the
   figure plays the new band's tell once, within a few seconds (`energyReported`: a yawn when tired, a deep breath when well, the
   grown-up's hand on his back when low; the matrix above). It is a real signal, needs no new UI, and shows the person that the
   picture heard them. Seated, the seat's versions (`seat_yawn`, `seat_deep_breath`).
2. **Tap the figure, "how are you?" (optional, Roger's call).** A tap on Home's figure plays the same tell now, at most once every
   10 s. It reverses A1/A4 (the picture would get a gesture), needs a VoiceOver action, and must not touch the locked Home's
   paywall tap. The head scratch is not proposed: puzzlement is not a body state, and its hand waits for her paint. If Roger wants
   a tap response that is not a state, the head scratch is the one, after her `hand_far.scratch`.

## 7. Decisions for Roger

Each with a recommendation; anything unanswered follows it.

1. **The cut** (section 2): 18 clips leave the app's tables, including the app icon's hand shading the eyes (the icon itself is
   unaffected). Recommended: yes.
2. **The drained walk reads tired, not sad**: the rig draws the drained and low walk with the head no lower than −4° and the feet no
   lower than 0.55 of their lift, and shows tiredness by stops, yawns and heavy blinks instead. Recommended: yes.
3. **The older man sits on the ground** now; a painted rock (one prop for the illustrator) later. Recommended: yes.
4. **The older man sits while the person walks** (counting the sit down and the getting up: about 12–21 % of the walk at steady,
   18–32 % at low, 28–44 % at drained), never during a focus session's walk. Recommended: yes (Roger's own example).
5. **The child day's walk**: C, `childDay` or the lab's `child`, shown side by side. Recommended: `childDay`.
6. **Interaction**: the check-in's tell now; the tap later, if at all. Recommended: the check-in's tell only.
7. **`kick_stone` stays for the child day.** Recommended: yes.

## 8. Implementation plan

Three lanes; A and B can run at once (B starts with stand-in clip names that exist, e.g. `deep_breath` for `hand_on_back`, and
swaps them when A delivers). Lane C waits for Roger's answers to 2 and 6.

### Lane A: clips, the walk and the blinks (the lab and FigureRig's player)

- The three clips of section 5 in `examples/character-parts-lab/clips/` (figure-motion skill), their beat sheets, LIBRARY.md rows, and
  `tools/figure-rig/sync_clips.py` to bundle them; `clip_check.js` and `test_player.js` green; `GroundSitTests.seatedPicks` extended
  to `seat_yawn` and `seat_doze` on every body and slope tier.
- `childDay` in `walk-variants.json` (`byAge` unchanged: the reference still walks C with no level) and `WalkGait.childDay` in
  `WalkParameters.swift` (`named("childDay")`), with the Swift-lab parity tests (`WalkParametersTests`).
- The player's blink profile: an option `FigureActionPlayer.Options.blinks` (`.normal`, `.heavy`, `.drowsy`; default `.normal`, so
  every golden stays bit-identical) in `ActionPlayerAutomatic.swift` and `lab/rig.js`, with one new golden sequence in
  `tools/figure-rig/export_clip_poses.js` for each of the two new profiles.
- LIBRARY.md: the Status column says "retired (14 November 2026 audit)" for the 18 cut clips, with this note's reason; the "Proposed
  state-table additions" section is replaced by a pointer here. The files stay in `clips/` and in the bundle: the FigureRig goldens
  and tests play many of them (`nod`, `step_forward`, `look_around`, `wave`, …), and the DEBUG previews list them. Moving them to a
  test-only library is a later cleanup.
- Review media for Roger (side panel, light and dark): each new clip as a GIF and a ten-frame sheet on the reference, the grown-up and
  the older man (`tools/actions_review_media.js`); the three walks on the reference (`walk_review_media.js`); the heavy blink in
  close-up.

### Lane B: the packs, the cues and the wiring (FigureRig's stage and tables, SceneRendering)

FigureRig:

- `FigureEnergy` (high, steady, low, drained), Foundation only.
- `FigurePacks` replaces `FigureActionTriggers.recommended`, `.resting`, `.reading`, `.older` and `FigurePostureTriggers.recommended`,
  `.older`, `forAge(_:)`: `FigurePacks.product.triggers(age:energy:) -> FigurePostureTriggers` (the standing, resting and reading
  cells of section 4.3) and `walk(age:energy:) -> FigureWalkTable?` (nil: the walk alone). `FigurePackAge` (child, young, middle,
  old) with `init(bodyAge:level:)`: the reference on a child day is `child`, with no level `young`; another body its own age.
- `FigureActionTriggers.Cue`: `exerciseEnded`, `roseAfterLongSeat` (replaces `longSeated`; `longSeatedSeconds` stays its threshold),
  `energyReported`. `FigureCueDetector` finds them in the requests: running → another posture; a seated stretch of the threshold or
  more ending in a stand or a walk; a reported band that changed; each within the 10 s window `focusEnded` has.
- `FigureWalkTable`: gestures over the walk (picks with waits, gesture clips only) and breaks (a stop with a body or gesture clip, or
  the ground seat held for a drawn time), with `firstWait`, seeded as `FigureIdleSchedule` is. `FigureActionStage.Program.walk(_:)`:
  the player walks (`startWalking()`), plays a gesture over the walk, or stops on a foot plant for a break and walks on; a sit break
  plays `sit_ground_down`, holds `sit_ground_idle`, then `sit_ground_up`. Pure and on the stage's tick grid, so frames do not depend on
  how often they are asked for.
- `FigureActionStage.change(to:triggers:)` accepts a new table on the same clips (today only a reseat), so a band change on a seat
  never stands the figure up, and the stage sets the player's blink profile from the energy.
- A test-visible `FigurePacks.retired` set (the 18 clips): no cell may name one.

SceneRendering:

- `FigurePoseSources.triggers` becomes `packs: FigurePacks? = .product`; `source(for body:)` no longer calls `forAge`.
- `RigPoseSource.source(for:)` reads the cell from the body, `parameters.figureAge` and the band (`parameters.spiritReading?.band`,
  else the band nearest `parameters.spirit`, as `SceneVocabulary` finds it). A change of cell with the same clips is a table change on
  the stage drawn, not a posture change (extend `Caches.reseats`).
- Walking: a cell with a walk table draws walking from a `.walk` stage; one without draws the rig as today. Prototype first, in the app
  probe, walking always on the stage (one path, and the focus-end stretch then becomes the stage's `focusEnded` cue without today's
  cut): compare its joints with the rig's over 60 s per body and its frame time; keep two paths only if parity or cost fails. A
  switch between rig and stage blends as a posture change does, the stage's player started at the rig's gait phase.
- `walkParameters(for:)`: the reference walks `childDay` when `parameters.figureAge == .child`.
- `FigurePoseRequest.travels` (set by `WatercolorFigureLayer` and `FigureMetalLayer` from `travel.moves(after:)`): no break while true.
- `SceneRendering.version` 3.21.0 → 3.22.0 with its paragraph, and `SceneRenderingPackageTests`'s pin.

No SceneEngine change, so no engine version and no fingerprint moves (decision 2 is done on the rig's side). No storage change. The
postures manifest keeps format 1 (the tables are in Swift); its note and the lab's `postures.json` note are updated.

Tests that change: `ActionStageTests` (the recommended, resting, reading and older lists, `forAge`), `HomeLivelyTests` (the picks over
the hold), `GroundSitTests` (the seated picks, which expect `nod`; line 333's `longSeated` check becomes the dead-cue fix), `RigPoseSourcePostureTests`
and `FigureBodyRenderingTests` (the tables per body), `WalkParametersTests`, the app probe's release poses (`run.sh check`: the moving
standing, resting, reading and home cases change and are re-recorded in progress). New tests: every cell's clips are bundled and none
is retired; every seated cell's picks keep the seat on every body and slope tier; a band change on a seat keeps the seat; the older
man's first sit comes within the walk table's first wait and never while travelling; the same seed and times give the same breaks;
`roseAfterLongSeat` fires once after a 25 min seat; `exerciseEnded` once after a run; the blink profiles' goldens.

### Lane C: Roger's decisions (after his answers)

- Decision 2: the floor in `RigPoseSource.parameters(for:)` and its test; the spec's section 10.2 gets a note that the rig draws the
  drained and low vectors softened.
- Decision 6 (if the tap is wanted): a tap on `HomePicture` (open Home only) sends a moment through the environment into the request
  (`touchedAt`), cued as `energyReported`; A1/A4 updated in the UI decisions; a VoiceOver action; a UI test.
- The DEBUG director's table (`clips/states.json`) in the new vocabulary.

### Lab review media for Roger (after lanes A and B)

Home's figure at Home's size, light and dark (`tools/figure-rig/app-probe/run.sh export-alive` and `export-sit`, then
`python3 -I tools/watercolor-art/render_figure_alive.py`): per age, 60 s walking at steady and at drained (the child livelier; the
grown-up's hand on his back and his stop; the older man sitting down and getting up), 60 s standing at steady and at low (yawns,
heavy blinks), 30 s resting at drained (`seat_yawn`, `seat_doze`); before and after side by side, with a recommendation.

### Linux validation (every lane, before any Mac round)

```sh
tools/linux-check/run.sh                                   # FigureRig and SceneRendering's pure logic, among the rest
tools/linux-check/app-typecheck/run-all.sh                 # the Mac-only code and tests against stub SDKs (slow type-checks fail)
tools/figure-rig/ci-tests.sh --small-stack                 # FigureRig's tests on a small stack (the focus-end stack guard)
tools/figure-rig/app-probe/run.sh check                    # Release's pose source: release poses, home alive, the stretch
node examples/character-parts-lab/tools/clip_check.js      # the clips' lints (feet, ground, reach, joints, seams)
node examples/character-parts-lab/tools/test_player.js     # the lab player against its expectations
python3 -I tools/figure-rig/sync_clips.py --check          # the bundle matches the lab
```

Then one Mac round on the integrated branch (CLAUDE.md's command), which confirms `SceneRenderingTests`, the FigureRig goldens and
the UI tests' screenshots.

## 9. Not verified

- **The sources' own pages did not open**: `jov.arvojournals.org` and `pmc.ncbi.nlm.nih.gov` do not resolve from this cloud session,
  so section 4.1 rests on search summaries (marked † below). Numbers quoted are the summaries' (Bohannon's from the abstract and a
  University of Toronto table citing it).
- **The option D showcase's media** (generated, in a scratchpad) were not looked at by this lane; the verdicts follow Roger's words and
  the prototype note.
- **The cane body**: whether `yawn`, `hands_on_knees` and `stretch` play clean with the cane was not measured (the older table left out
  `stretch` because the cane swings off the ground).
- **The walking stage's parity and cost** against the rig's walk, and the player's blink profiles, are designs; nothing was run.
- **The grown-up's and the older man's half and closed eyes** are stand-ins of the open eye, so heavy blinks show on the reference only
  until her paint arrives.
- **Timing** of `hand_on_back` and `seat_doze`, and the compressed rest rhythm, are judgement, not measured references.
- No test or build was run: no code changed.

## 10. Review and the plan to build (14 November 2026)

An independent review of sections 1–9 confirmed the cut and every code fact in section 1 (file:line in the review), and changed
what is built after the cut. **This section supersedes sections 3–8 where they disagree;** the lanes build from it.

**What the review changed, and why**

- **"Just exercised" is a state, not a moment.** The cue detector sees only the frames Home draws and keeps a cue for 10 s
  (`RigPoseSource`), while a workout's end arrives in 5-minute buckets; people open Home after the workout, so an `exerciseEnded`
  cue would almost never fire, like `longSeated`. SceneEngine already knows it (`ActivityRecognizer`'s `lastExerciseEnd`, the
  recovery value E(t) that `PostureMapper.isResting` reads): one additive field, `recovering`, carries it into `SceneParameters`
  (true while E(t) is above the threshold `isResting` uses). This is an engine output change: SceneEngine's version and fingerprints
  move (CLAUDE.md). `roseAfterLongSeat` is dropped; the dead `longSeated` cue is removed with its detector code.
- **Breaks are posture changes, not a new walking stage.** A break is a temporary effective posture chosen in
  `RigPoseSource.source(for:)`: walking → standing (with a forced pick) or walking → the ground seat, through the existing posture
  change and its enter and exit clips. No `Program.walk`; no gestures over the walk in this version (the walking yawns go).
- **The older man's sit must be seen.** The break schedule starts at a seeded random phase, so a glance at Home sometimes finds him
  already seated or lowering himself; otherwise the first break comes 3–8 s after Home shows the walk. No break while a focus
  session's walk moves the figure (its position is linear in time, `SceneFocusTimer+Travel.swift`; a stop would slide): Roger's
  decision 4 below.
- **Three ages, two energy columns.** `FigureAgeLevel` is child, middle, old; with no level the reference figure plays the child
  pack on walk C, without the child-only picks. Energy is **fine** (high, steady) or **tired** (low, drained); drained only makes
  breaks sooner and longer than low.
- **At least three body-state picks in every standing cell** (with "never the same clip twice in a row" two picks would strictly
  alternate, the 9 November "stuck" complaint again). Three small new gestures give each age its own: `shoulder_roll` (middle:
  stiffness), `cane_rest` (old: both hands on the cane, a short lean onto it), `bounce_toes` (child: energy, replacing `kick_stone`,
  whose stone is never drawn). A slow gaze drift joins the layered idle as a feature of the hold, not a clip.
- **Nothing that reads unwell or judges the person.** `hands_on_knees` plays only while recovering, never on a tired walk;
  `seat_doze` only while resting, never over the person's own reading session.
- **Heavy blinks:** one `heavy` profile for the tired column (not two), under a name other than the player's existing
  `Options.blinks` (a `Bool`), with a setter (options are fixed when a stage is made). Only the reference figure has painted lids,
  so it alone shows them until her paint for the other bodies arrives; check it at Home size first.
- **`energyReported`** reads `spiritReading.observedAt` within the cue window (as `focusEnded` reads `focusEnd`), not a band change
  seen across frames: tired → `yawn` (seated: `seat_yawn`), high → `stretch` (old: `cane_rest`), steady → nothing.
- **Evidence corrections:** the 6 s yawn is Provine 1986, not 1987; Provine 1987 ties stretching to waking, not to sitting still;
  the 150 m bench spacing has no source and is judgement.

**The packs** (every clip a body state; weights are starting values to tune on contact sheets)

| Age (body, walk) | Fine (high, steady) | Tired (low, drained) |
| --- | --- | --- |
| **Child** (reference, `childDay`; no level: walk C) — walking | the livelier walk alone | now and then a stop for `deep_breath` |
| Child — standing | `shift_weight` 2, `deep_breath`, `stretch` 0.5, `bounce_toes` (not with no level) | `yawn`, `shift_weight`, `deep_breath` |
| **Middle** (grown-up, `middle`) — walking | now and then a stop with `hand_on_back` | the same stop, sooner and longer |
| Middle — standing | `shift_weight` 2, `deep_breath`, `shoulder_roll` | `hand_on_back`, `yawn`, `deep_breath`, `shift_weight` |
| **Old** (older man, `older`) — walking | a pause on the cane (`cane_rest`); now and then sits on the ground (`sit_ground_*`) | sits sooner and longer |
| Old — standing | `shift_weight` 2, `deep_breath`, `cane_rest` | `deep_breath`, `cane_rest`, `shift_weight`, `yawn` if it plays clean with the cane (measure) |
| **All — resting** (ground seat) | `seat_deep_breath` (the seat's own loop drifts the gaze, leans, slides a hand) | + `seat_yawn`, `seat_doze` |
| **All — reading** | `read_glance_up` 2, `seat_deep_breath` | + `seat_yawn` (no doze) |
| **All — recovering**, standing | `wipe_sweat`, `hands_on_knees`, `deep_breath` (old: `deep_breath`, `cane_rest`) | the same |
| **All — running** | unchanged | unchanged |

Cues: `focusEnded` as now (`stretch`; old `deep_breath`); `energyReported` as above. The walking breaks' intervals are the lane's to
set and show; fine and tired must differ at a glance (about twice as often and as long when tired).

**New clips (six):** `hand_on_back`, `shoulder_roll`, `cane_rest`, `bounce_toes`, `seat_yawn`, `seat_doze`. Retired clips stay in
`clips/` and in the app bundle (FigureRig's goldens and tests play them), marked retired in `LIBRARY.md`.

**Lanes**

- **Lane A, the lab and the player:** the six clips (figure-motion skill; calm-hands limit; `clip_check.js`, `test_player.js`);
  the `childDay` walk; the `heavy` blink profile and its setter in `FigureActionPlayer`; measure `yawn`, `deep_breath` and the new
  clips on the older man with the cane, and every seated clip on all four slope tiers; bring the clips into the app bundle through
  the intake pipeline with their goldens; mark the retired clips in `LIBRARY.md`.
- **Lane B, the engine, the stage and SceneRendering:** `recovering` in SceneEngine (version, fingerprints); the tables keyed by
  age, energy column and recovering, replacing `forAge`; the breaks as temporary effective postures with the seeded phase and the
  focus-walk guard; `energyReported`; the removal of `longSeated`; the heavy blinks wired to the tired column once lane A's setter
  lands; SceneRendering 3.22.0. Tests: every standing cell has at least three picks; every table's clips are in the bundle; the
  break schedule is seeded and never runs while travelling; `recovering` follows E(t).
- **After both:** review media for Roger (each age, fine and tired, 30 s at Home size; the older man sitting down; the drained walk
  with and without the floor), the Linux validation list (section 8), one Mac round.

**Decisions for Roger** (the build follows the recommendation until he answers)

1. The cut as in section 2. Recommended: yes.
2. The drained walk keeps the floor (head no lower than −4°, feet no lower than 0.55 of their lift): tired, not sad. Shown side by
   side. Recommended: yes.
3. The older man sits on the ground now; a painted rock later. Recommended: yes.
4. During a focus session's walk he never stops or sits (the walk carries the session's progress). Recommended: yes.
5. The child day's walk `childDay`, shown beside C and the lab's `child`. Recommended: `childDay`.
6. No tap response; the check-in's tell instead. Recommended: yes.

**Lane B as built (14 November 2026; SceneEngine 3.13.0, SceneRendering 3.22.0)**

The code: `SceneParameters.recovering` and `SceneSnapshot.recoveringUntil` (SceneEngine); `FigurePacks`, `FigurePackCell`,
`FigureEnergy`, `FigureWalkBreaks`, `FigureBreakSchedule`, the `energyReported` cue and the table change in place (FigureRig);
`RigPoseSource.cell(_:body:)`, the stops as temporary postures (`Caches.stopping`) and `FigurePoseRequest.travels`
(SceneRendering). The matrix above is built as written, with these exceptions and choices:

- **The walking stops** (seconds of walking between stops, drawn uniformly; the rest on the stand after the gesture, or the seat
  after sitting down; the first stop 3–8 s after Home shows the walk in every cell that stops):

  | Age | High, steady | Low | Drained |
  | --- | --- | --- | --- |
  | child, young | none | every 20–30 s a `deep_breath` stop, rest 0.5–1 | every 10–16 s, rest 2–3 |
  | middle | every 36–54 s a `hand_on_back` stop, rest 0.5–1 | every 18–27 s, rest 1.5–2.5 | every 10–15 s, rest 3–4 |
  | old | every 30–45 s: a `cane_rest` pause (weight 2) or a sit (1), rest 0.5–1, seated 6–9 | every 15–22 s, pause 1 : sit 1, rest 1–2, seated 10–14 | every 10–15 s, pause 1 : sit 2, rest 1.5–2.5, seated 12–16 |

  Why: Home is seen in glances of seconds to a minute, so fine must read as walking with a rare pause and tired as stopping
  often. Tired walks about twice as often and twice as long as fine (the mean walk between stops halves; the rest doubles or more),
  so the share of the time the figure is stopped about doubles (the grown-up's from about 11 % to 23 % at low and 40 % drained; the
  older man's from about 17 % to 38 % and 54 %, with the nominal 4 s for lane A's new gestures; `PacksTests.fineAndTiredDiffer`).
  A stop's length is its gesture (or the sit-down) at the body's tempo plus the drawn rest or seat, so a gesture is never cut;
  the posture change's blend and the getting up come on top. The seat over a walk's sit plays a deep breath, and a seated yawn
  when tired; no doze on a walk's stop. A glance joins the schedule at a random phase (the chance of finding him stopped is the
  stopped share; about one glance in two finds the drained older man in a stop, `PacksTests.joiningAtARandomPhase`).
- **The older man's recovering cell** gets `wipe_sweat` as its third pick: the matrix gives him two (`deep_breath`, `cane_rest`),
  which with "never twice in a row" would strictly alternate. The brow wipe reaches with the far hand only.
- **The cane, measured** (`PacksTests.caneBodyClips`, the older man standing on each slope tier): no IK target on the near hand,
  the cane's plant keeps its tip on the ground (0–0.9 px, as for `deep_breath`), and the hand on the cane moves at most 2.2 PSD px
  in a frame in `yawn` (`deep_breath` 2.1, `wipe_sweat` 0.4, `shift_weight` 0.4), so `yawn` stays in his tired cell; lane A
  measured `cane_rest` and `yawn` clean on him too, `stretch` as a one-armed reach (out of his cells), `bounce_toes` crossing the
  cane over his near leg (the child's only) and `shoulder_roll` lifting the cane's tip 2 px (the grown-up's only), as the cells
  have them.
- **The seated yawn waited over the resting seat** (`FigurePacks.waiting`, until 15 November 2026): with lane A's clips bundled, the probe's seam check
  found `seat_yawn` over the resting seat on the steepest tier (18°) tearing the near arm's fold open, up to 135 px on the forearm
  and 153 px on the upper arm as the hand goes to the mouth (on the flat, gentle and uphill tiers and over the reading seat it
  leaves the seat's own 2 px). A Recover morning (the steep slope) with a drained band is the commonest tired seat, so it is out
  of the resting tables, the resting seat's check-in tell and the older man's walking seat until the clip is fixed there; the
  reading seat keeps it. `seat_doze` is clean on every tier (at most the seat's 2 px). **Fixed on 15 November 2026 (lane E2):** the
  tear was the reference's near arm (the hand's way back to the knee, not to the mouth), folded about 134° and bowing with the
  follow-through; a folded arm no longer bows (`ClipKinematics.bowRoom`), the seam check finds the seat's own 2 px, and
  `seat_yawn` is back in the resting seat's tired picks, its check-in's tell and the older man's seat on a walking stop.
- **`hands_on_knees` waited** (`FigurePacks.waiting`, until 15 November 2026): the bundled clip holds a loop (0.9–3.1 s), so as a
  pick it would keep the figure bent over for good, and its hands move up to 31 PSD px in a frame, over the calm-hands limit of
  about 21 (`HomeLivelyTests.picksOverTheHold`). `shift_weight` stood in for it in the recovering cells. **Back since lane E3
  (15 November 2026)** as `hands_on_knees_once`, a one-shot (two heavy breaths, then the push off the knees; the looped clip stays
  bundled for the goldens): the loop's near-hand knee target came in over four frames (0.6–0.73 s) from where the arm's keys had
  swung the hand, about 100 PSD px from the knee (its weight ramp, not the keys, which alone peak at 10 px, nor a swap: only the
  eye swaps); in the one-shot each palm slides down its thigh as the weight comes in, the arms keyed where the targets hold them,
  at most 12 PSD px change of step on the reference and the grown-up on every tier (`StateClipsTests.handsOnKnees`). The
  recovering stands (child, young, middle) play `hands_on_knees_once`, `wipe_sweat` and `deep_breath` as the matrix has them,
  drawn by weight (Roger, 15 November 2026: "随机", no first pick) (`shift_weight` out again); the older man keeps `deep_breath`, `cane_rest`, `wipe_sweat`: his near hand holds the cane
  (`RigSkeleton.holdArm`), so only his far hand could reach a knee, the bend on his stoop folds him over the cane, and on 18° the
  cane crosses the line of his spine for 1.2 s.
- **Lane A's blinks and walk, wired** (after lane A's merge, 14 November 2026): the tired column sets the stage's heavy blink
  profile and the fine column the normal one, on the stage drawn when the band crosses (`RigPoseSource.blinkProfile(_:)`,
  `Staged.setBlinkProfile`), visible on the reference only (the other bodies' lids are stand-ins); the reference walks `childDay` on
  a child day and C with no level, as this section's table has it.
- **The check-in's tell** reads `spiritReading.observedAt` within 30 s (a session's end has 10 s): the check-in's refresh has to
  store the new snapshot before Home draws the reading. While the figure walks, the tell waits for a stop within the cue's 10 s
  lifetime (no gestures over the walk in this version).
- **VoiceOver** says "stopping for a rest now and then" ("走一阵歇一会儿") after the spirit and the age on a moving walk that
  stops (not during a focus session's walk, not in widgets), so the label does not change while he stops.
- **The gaze drift** is not built: it needs a new option of `FigureActionPlayer.Options` (the struct lane A extended for the heavy
  blinks) and its counterpart in the lab's player and goldens; a small follow-up of its own, judged on Home-size media.

## Sources

† Read through search-engine summaries only (the pages did not open from this session).

| Source | Used for |
| --- | --- |
| Michalak J., Troje N. F., Fischer J., et al. 2009. Embodiment of sadness and depression: gait patterns associated with dysphoric mood. *Psychosomatic Medicine* † | the sad gait's features: slower, less arm swing, less vertical head movement, slumped |
| Roether C. L., Omlor L., Christensen A., Giese M. A. 2009. Critical features for the perception of emotion from gait. *Journal of Vision* † | emotion read mainly from the arms' and upper body's joint amplitudes, not speed alone |
| Bohannon R. W., Williams Andrews A. 2011. Normal walking speed: a descriptive meta-analysis. *Physiotherapy*, doi 10.1016/j.physio.2010.12.004 † | walking speed by decade |
| Dusing S. C., Thorpe D. E. 2007. A normative sample of temporal and spatial gait parameters in children using the GAITRite electronic walkway. *Gait & Posture* † | children's cadence falls and step length grows with age |
| Ottoni C. A., Sims-Gould J., Winters M., Heijnen M., McKay H. A. 2016. "Benches become like porches". *Social Science & Medicine* 169:33–41 † | benches and older adults' walking |
| AIJ (Architectural Institute of Japan) journal 84(762):1779, study of resting places around Tokyo station † | continuous walking distance 500–700 m, shorter with age (government guidance as cited) |
| Provine R. R., Hamernik H. B., Curchack B. C. 1987. Yawning: relation to sleeping and stretching in humans. *Ethology* 76:152–160 † | yawning before bed and after waking; stretching after waking |
| Schleicher R., Galley N., Briest S., Galley L. 2008. Blinks and saccades as indicators of fatigue in sleepiness warnings: looking tired? *Ergonomics* 51(7):982–1010, doi 10.1080/00140130701817062 † | blink duration and slow lid reopening mark sleepiness |
| GBD 2021 Low Back Pain Collaborators (Ferreira M. L., et al.) 2023. *The Lancet Rheumatology* 5(6):e316–e329, doi 10.1016/S2665-9913(23)00098-X † | low back pain's prevalence by age |
| [The sketch-to-animation note](2026-11-14-sketch-to-animation.md), section on gait by age (Sutherland; Fukuchi 2018; AAFP 2011) | gait maturity, the cane gait |
| The code and the lab as cited in each section (`FigureActionTriggers.swift`, `FigureActionStage.swift`, `RigPoseSource.swift`, `PostureMapper.swift`, `SpiritReading.swift`, `SceneFigureBody+Age.swift`, `clips/LIBRARY.md`, `walk-variants.json`, the option D prototype note) | the inventory and the signals |
