# Tuning log

Prompts in words for the figure's actions: what an agent read in them, what it changed, how it came out and what Roger chose. Newest
first. The procedure is the repo skill [`.claude/skills/figure-motion`](../../../.claude/skills/figure-motion/SKILL.md); the vocabulary
and the checks are [`docs/handoffs/prompt-to-motion.md`](../../../docs/handoffs/prompt-to-motion.md). Edit lists
(`*.edits.json`, format `longroad-motion-edits`) rebuild every variant with `node tools/motion.js apply <edits> --out <clip>.json`.

Each entry:

```markdown
## <date> · <clip> · "<the prompt, as Roger wrote it>"

- Status: example | shown to Roger | chosen: <variant> | dropped
- Read as: what the words were taken to mean, and which parts and moves they touch
- Before: what `node tools/motion.js stats <clip>` said that matters here
- Variants: `<name>` (`<edit list>`): what it changes, in a line each
- Checks: `stats` and `check` on the variants
- Judgement: an honest comparison and the recommendation
- Roger: his answer, quoted, or "not yet"
- Media: the compare GIF and the contact sheet
```

## 2026-11-18 · the run (`walk-variants.json` `runs.run`, a gait, not a clip) · "目前跑步姿势完全不自然要改"

- Status: three candidates made, none adopted (`chosenRun` and the Swift port unchanged). Roger said it after watching TestFlight
  1826.2 on his phone, without saying what was wrong.
- Read as: the whole running posture, on the child first (the reference figure on a child day), then the grown-up and the older man
  must not get worse. Diagnosed from the app's own drawing (the app probe built in a scratch folder with the run read from a file,
  byte-identical to the stock probe for the current run; `render_figure_walk.py --zoom`, `render_figure_home.py`), 30 fps, frame by
  frame, against how a person and a child jog.
- Before (young body, Steady, 5°; `run_metrics.js`): no visible lean (trunk 5–7°, the coat 6–8° behind her drawing, as upright as
  the walk's); the legs working in front of a low hip (thigh −12…+62°, knee 37° at strike, 54° at mid-stance, 30° at toe-off, never
  under 24°; the ankle lands 115 px ahead of the hip): a high-kneed prance; a 3.2 % bounce, so the flight hardly shows; her open
  hand pointing ahead along a level forearm at the front of the swing. No technical fault: foot slide 0.25 px, no joint bent
  backwards, the far leg drawn, the seam 0 px, the arms against the legs. `lean` alone cannot tilt the coat (the walk's split bends
  it at the waist) and no key turns the hand, so lab/rig.js gained two run-only keys, `leanHip` and `wristDrop` (README, "The
  run", "Candidates after Roger's look"), inert for every set that lacks them (`test_player.js`: the walk's and the run's
  fingerprints unchanged).
- Variants (`docs/specs/ui-mocks/run/run-variants.json`, whole run sets): the legs from a grid search against human jogging with the
  bounce's shape held, then the matrix's corners; the trunk, arms and hands by eye.
  - `A` 自然慢跑 (natural jog): the same 171 steps a minute; the trunk tilted from the hip (`lean` 12, `leanHip` 0.8), the foot landing
    closer under the hip and the push-off leg extending behind (thigh −16…+52°, knee 27/50/22/99°), a 4.7 % bounce, the hand hanging
    20° below the forearm.
  - `B` 更有劲 (more drive): A quicker and longer (182 steps a minute, 3.2 m/s), leaning more (`lean` 15), a little more arm.
  - `C` 孩子气一点 (more childlike): A in quick short steps (194 steps a minute), bouncier (5.2 %), more upright (`lean` 9), a looser
    hand (25°).
- Checks: `run_metrics.js` (the table in README "The run"), `test_run.js`'s checks as if each were adopted (A: all but the trunk-lean
  bound the redesign moves, a duty of 0.327 against 0.33 in one case and the arms' opposition on the lab's oldest body row, −0.59
  against −0.6), `motion.js smooth`'s run scenes (toe tips as now and sub-visible knee pops at 354 px/s; no arm, no C1 break), the
  30 fps frame steps through walk ↔ run (A's arms 82 against the steady gaits' 71 px, within 1.2 times). A scratch Swift port of the
  two keys matched the lab's run fixture for A within 0.00001 px, so the films show what the measures describe.
- Judgement: A fixes what reads wrong without changing the beat Roger has seen: it leans into the run, lands under itself, pushes
  off behind and bounces; the grown-up looks more like a runner, and the older man leans 3° more than now (B 6°, more stooped,
  which Roger rejects; C less). B reads as hurrying; C as a small child scampering, more than the reference figure's proportions
  suggest. Recommendation: A. Still not right in all three: the knee bends 50° at mid-stance (people 40–45°), the swinging foot
  reaches 64 px past where it lands before it comes back (the swing curve's own, not a key), and the open hand is still her open
  hand (a loose fist needs her art).
- Roger: not yet.
- Media (`docs/specs/ui-mocks/run/`): `run-compare-flat.gif` (the steady run, the child, level ground, 2 × 2: 原来, A, B, C);
  `run-compare-flat.mp4` and `run-compare-uphill.mp4` (a child day on Home: walking 1.5 s, running 4.2 s, walking 2 s, so both changes
  of gait show; level ground and 11°); `run-bodies.mp4` (the grown-up and the older man, now against A, 5°); `run-sheet-flat.png`,
  `run-sheet-uphill.png` (one cycle per row, every 1/15 s) and `run-sheet-bodies.png` (both bodies, all four runs).

## 2026-11-17 · the merge of `claude/product-v3` into the work branch · no clip re-keyed; the pruning's picks over product v3's body

- Status: on the work branch (Roger, 17 November 2026: one line for a TestFlight build with everything). No clip file changed in
  the merge: each side's clips are as that side left them (product v3's `look_around`, `shift_weight`, `read_glance_up`, `nod`,
  `seat_deep_breath`, `read_ground_idle`, `sit_ground_down`, `sit_ground_up`; the pruning's six clips, `hands_on_knees_once`, the
  re-keyed `yawn` and `wipe_sweat`). `look_around` and `nod` are in no table (the pruning retired them); the packs play
  `shift_weight`, `read_glance_up` and `seat_deep_breath` with product v3's keys.
- What moved under the clips (rig rules, not keys): over product v3's seat, look-at and stick, four of the pruning's picks went
  wrong and were fixed in the rig: the seated yawn over the book (the reading hold's look held the head down and the grown-up's
  arm folded shut: the body track's look now gives way to an override gesture that turns the head), the older man's seated yawn
  (his hand stayed on the stick: `SeatCane.release` counts the head's space too), the older man's doze (his hand jumped 31 px off
  the shaft: the come-off is gradual, `SEAT_HAND_OFF`) and the recovering stand's hands on the knees (product v3's hand-on-leg
  rule carried the palms round the knees: it applies as the hips come down only). Measured in the lab after the fixes: the seated
  yawn over the book on the grown-up the near hand 14 PSD px a frame, a kick 3, the elbow at most 151° (as before the merge); the
  doze on the older man on 18° 5.5 px; `hands_on_knees_once` on the grown-up 12, 20 and 9 px (as before the merge).
- Judgement: the picks read as they did on the work branch; product v3's lowering and rise are what Roger last saw on its
  branch (its films in `docs/specs/ui-mocks/figure-natural/`).
- Roger: not yet.
- Media: none new (the Mac round's screenshots and the next review films).

## 2026-11-15 · `yawn`, `wipe_sweat` · the hands to the face (lane E2 of the action pruning; lane D's review media)

- Status: adopted as a fault fix (the main session's lane brief); not yet seen by Roger. The previous files are
  `docs/specs/ui-mocks/actions/tuning-examples/sources/yawn.before-2026-11-15.json` and `wipe_sweat.before-2026-11-15.json`.
- Read as: lane D's notes on the review media at Home's size: the grown-up's yawning arm "先向前平伸出去、像在够东西，手捂的是眼睛一带
  而不是嘴"; in the brow wipe every body swings the arm forward first, and the grown-up's goes straight up over his head "像在挥手".
- Before: both clips led the far arm with the shoulder: the yawn's hand swung out at the far arm's length at shoulder height (0.95
  of the arm on the reference, 0.93 on the grown-up, the elbow open to 65-77°), and the wipe raised a nearly straight arm over the
  head and turned the elbow over to fold it back down onto the brow (the fingertips 60 px over the reference's head, 209 over the
  grown-up's, 101 over the older man's). On the reference's far arm, drawn foreshortened (155 + 152 px), the arcs stayed small; the
  grown-up's far arm is his full near arm (220 + 273 px).
- Variants: about a dozen key sets for each (lane E2's scratchpad), judged by the suite now in `FaceGestureTests` (where the hand
  lands, never over the head, never straight out at shoulder height, no elbow turning over) and the calm hands on each body; the
  kept ones: the forearm comes up first close to the chest and the upper arm follows (and on the way down the upper arm lowers
  with the elbow still bent before the forearm drops, 0.2-0.3 s slower); the yawn's palm 0.04 units lower with the fingers tilted
  15° forward, so the grown-up's larger hand stops below his eye; the wipe with the elbow folded forward under the brow, the back
  of the wrist sliding back along the brow, the hand turned back over the forehead. The elbow's curl keys stay at or under 110° so
  that the older man's far arm (drawn bent behind his back, so his clips' elbow keys come 31° tighter) folds no further than 150°.
- Checks: `clip_check.js` clean; the hand 20-22 px from the mouth and 13-16 px from the brow on the three bodies, never above the
  head, at most 0.77 of the far arm in front of the shoulder at its height with the elbow bent past 90°; the largest change of a
  joint's step on its own 14.3 (yawn) and 11.6 (wipe) px a frame on the reference (19.4 and 18.8 before), 23.8 and 19.1 on the
  grown-up (42.4 and 28.2).
- Judgement: the arcs read as a hand brought to the face on every body; on the grown-up the forearm still passes a forearm's
  length in front of the elbow at waist height for a few frames as it comes up (his long forearm), which no curl can avoid.
- Roger: not yet
- Media: the lane's before/after MP4s and contact sheets at Home's size (Release's pose source), in its scratchpad.

## 2026-11-15 · `hands_on_knees_once` (new, from `hands_on_knees`) · the recovering stand's hands on the knees

- Status: bundled (lane E3 of the action pruning, docs/research/2026-11-14-action-pruning.md section 10, "Lane B as built"); a
  pick of the child's, the young figure's and the grown-up's recovering stands (drawn by weight, Roger: "随机"); not yet seen by Roger.
- Read as: section 10's "after a workout: the hands on the knees", Roger's "动作要体现身体状态" (14 November 2026), held back by lane B
  for two faults: as a pick the clip's inner loop (0.9-3.1 s) never ends, and its hands broke the calm-hands rule.
- Before: `hands_on_knees`' near elbow changed its step by 30.6 PSD px in one frame at 0.63 s (the hand 24.4 at 0.70; on the grown-up
  48.1), alone from the stand. The cause is the near hand's knee target (thigh0 (0.16, 0.5)): its weight ramps 0 → 1 over four
  frames (0.6-0.73 s) while the arm's keys (`uarm0` 42°, `farm0` 2° at contact) carry the hand straight out in front, about 100 PSD
  px from where the target holds it (the target's solution is about 6° and 45°). The keys alone peak at 9.9 px; the only swap is the
  eye's.
- Variants: v1, the loop removed, a slower ramp (0.2-0.8 s) and the near arm's contact keys moved towards the target's solution
  (20.3 px at the elbow as the blend turned); v2, each palm a target that slides down its thigh's front to (0.12, 0.85) with
  `reach: hand`, the far hand too, the arms baked from the targets at full weight on the reference (8.0 px); v3-v6, the small rise
  before the bend halved and the fade in 0.3 s (the head's turn at 0.17 s on 18°: 17 → 12 px), the rise's overshoot lowered (an
  ankle moved 2.25 px on 18° as the back leg straightened: 0.66), the forearms kept at 8° or more (they passed 3-5° back at the end
  of the push), the ramps moved onto the frame grid and after the elbows start to bend (the near hand's "full reach" lint).
  Built from `hands_on_knees.json` by `docs/specs/ui-mocks/actions/state-clips/hands_on_knees_once.build.js` (deterministic: it
  writes the clip byte for byte); the clip's `note` lists the result.
- Checks: `clip_check.js` 0 errors, one warning (hand 1's target at full reach: the reference's far arm, drawn foreshortened, cannot
  reach its knee bent over); alone from the stand, at most 9.8-12.2 PSD px change of step on the reference and the grown-up on
  0/5/11/18°, the feet still, no elbow back; in Swift over Home's hold, `StateClipsTests.handsOnKnees`.
- Judgement: the hands go down the thighs as he bends instead of swinging out and snapping back; reads as catching his breath at
  Home's size and stands up by itself. Not for the older man: his near hand is the cane's, and the bend on his stoop folds him over
  it (on 18° the cane crosses his spine's line for 1.2 s); `cane_rest` is his.
- Roger: not yet.
- Media: the lane's report (Home-size MP4s and sheets through Release's pose source; the lab's sheets).

## 2026-11-14 · `hand_on_back`, `shoulder_roll`, `cane_rest`, `bounce_toes`, `seat_yawn`, `seat_doze` (new) · the action pruning's clips

- Status: bundled (lane A of the action pruning, docs/research/2026-11-14-action-pruning.md sections 5 and 10); the packs that play
  them are lane B's; not yet seen by Roger.
- Read as: Roger's "老头走着要坐下来，然后中年人走着走着可能要扶一下腰，或者是休息一下，然后小孩走的话可以活泼一点" and the review's
  three standing picks per cell: the grown-up's hand on his lower back and a loosening of a stiff neck and shoulders; the older man
  leaning on his cane with both hands; a child's bounce on the toes; and a tired yawn and a doze that keep the ground seat.
- Before: nothing in the library for a back, stiffness, a cane or a seated yawn (`yawn` over the seat takes the far hand off the knee
  in a few frames; `nod` was the seat's only head drop, a social gesture, cut).
- Variants: one each, from beat sheets in `docs/specs/ui-mocks/actions/state-clips/` (`bounce_toes`'s foot rolls added by
  `bounce_toes.feet.js`), iterated on contact sheets at the size of Home's picture and on these measures: `hand_on_back` (the lumbar
  target first put the grown-up's long arm 74° back at the shoulder, past the joint's limit: the palm moved down to just above the
  hip); `seat_yawn` (the first draft's mouth target faded in over 0.23 s while the seat's knee target held the hand, so the hand jumped
  73 PSD px in a frame: its weight now rises over the whole 1.2 s reach; its near arm keyed as the stand's let the older man's
  contacts step in as it faded, a 23 px pop: it is now keyed as the ground seat keys it; its elbow side fixed forward, which the
  grown-up's long forearm otherwise turned over); `bounce_toes` (up on the toes with the weight over the hip the figure tipped back
  by 16-39 px: the weight shifts forward over the balls first and stays there between the bounces); `seat_doze` (a sharper catch
  made a velocity break of 203 px/s per step: now smooth, the head leading).
- Checks: `make`'s verdict "ready to show" on each but `cane_rest` (on the reference its far arm cannot reach the cane: written for the
  older man); `clip_check.js` 0 errors; over the ground seat (resting and reading, 0/5/11/18°, the reference, the grown-up and the older
  man) the hips and the feet still, the near hand at most 15 PSD px a frame, the largest kick 7.2 px, the elbows folded forward, except
  the grown-up's resting seat on 5°, 11° and 18°, whose own loop turned his elbows over without any pick (fixed the same day: a
  hand on a leg its arm cannot fold to rests further down the shin, `restOnLeg`; both clips then pass there too); the older man's cane tip
  planted (at most 0.9 px off the ground and 0.3 px slid, `deep_breath` on the flat tier; 0 px in the rest) through `cane_rest`,
  `yawn`, `deep_breath` and `stretch` on all four tiers.
- Judgement: `bounce_toes`, `seat_yawn` and `cane_rest` (on the older man) read at a glance; `seat_doze` reads, quietly at Home's
  size; `hand_on_back` reads as a hand on the lower back but the side view puts the elbow out behind the shoulder blades;
  `shoulder_roll` reads as a neck stretch, the roll itself barely shows from the side.
- Roger: not yet.
- Media: lane A's review media (contact sheets and MP4s at Home's size on each body).

## 2026-11-14 (round 3) · `look_around`, `shift_weight`, `read_glance_up`, `nod`, `seat_deep_breath`, `read_ground_idle` · the picks keyed afresh, the reader's gaze on her book

- Status: shown to the lead on `claude/v3-figure-picks` (child, grown-up and older man; films in the lead's scratchpad). Roger, 14 November
  2026, after seeing round 2: "现在这些动作还远远不够，过于僵硬，你要当作自己的动画一样去做", "目前这个还是像木偶一样". The phase 2 clips
  (scaled and shifted old keys) are frozen as `*.before-2026-11-14b.json` beside the lab's tuning examples; the new ones are written by
  `tools/picks_phase3.js`, whose tables are the beat sheets (one row per beat per channel, kept with the clips; byte-for-byte rebuildable).
- Read as: few gestures, each motivated and alive: the eyes lead, the head follows two or three frames later, the chest after the head and
  less, the hands and arms hang and trail, nothing moves as one board, nothing is frozen. Side view: the head only pitches and a weight shift
  shows in the legs.
- `look_around` (3.2 s, track `body`, override, defined from the stand as its predecessor was: hip, pelvis and both planted feet keyed at the stand and not moving, so over a seat it would stand the figure up, `GroundSitTests.standingClipsStayOffTheSeat`; only the eyes, head, neck, chest, shoulders and arms carry the motion): a look up and away. The eyes lift at 0.03 s (`eye: up`),
  the head follows at 0.10 s (9 degrees), the neck 0.07 s later (3.5), the chest 0.3 s in (3.3, about 16 degrees of chin in all), the shoulders
  settle back 0.008; the arms hang from the chest and trail it by 0.13 s (`drag`, a couple of degrees, no swing); a moving hold of 1.2 s with a
  blink at 1.5 s; back eyes first (1.9 s), then the head, the neck and the chest last.
- `shift_weight` (5.0 s, additive): the hip goes back 0.13 units over the back foot and drops 0.05 (with both feet planted the front knee unlocks and
  eases forward), the front heel lifts with the toe planted (`footFront` roll -12, relative), the pelvis tips 2.6 degrees and the chest counters 3.4,
  the head keeps the gaze level a frame or two late, the arms hang behind the hips; a small overshoot, a moving hold of 2 s, the weight comes back.
- `read_ground_idle`: the hold's look-at target moves from a fixed point in the chest's space to the far hand's space (0.5 along the hand's up axis, 0.7
  along it: over the upper half of the page the hand holds), and the book hangs 0.12 lower in the chest's space (both hands), so every body's eyes are on its own book on every slope. Head from the vertical at
  rest (the gesture-free hold, gentle slope): child 35 degrees (36 before), grown-up 25 (14), older man 15 (-29: he looked at the sky past his book); his chin, which his bowed back brings down onto the book, now clears the book's top edge on all four slopes.
- `read_glance_up` (3.4 s): the hold's look-at cancels any keyed head rotation (it re-aims the head at the page every substep), so the glance is a
  second look-at in the gesture, in chest space, far ahead of the page, weighed in and out (0.28): the eyes lift at 0.03 s, the head follows at 0.15 s and
  is up by 0.75 s (about 21 degrees on the child and the grown-up, about 16 on the older man, whose hold is the least bowed),
  the chest opens 1.5 degrees 0.3 s later; a moving hold of 1.2 s with a blink; back head first, the eyes stay up and on the view until the head is nearly
  on the page, then lower; the chest last.
- `nod`: the same cancellation: over the reading hold a keyed head cannot nod (the old clip's down-nods were cancelled and its up-moves passed, so it
  read as chin lifts, a twitch). Now a look-at of its own in the hold's space whose target dips twice (child 9 degrees, grown-up 8, older man 16;
  the second smaller; 1.3 s: a longer nod moved a pick across the first-wait test's 30 s boundary, `ActionStageTests.firstWait`) with a small lift before the first dip and between them, and the chest following.
- `seat_deep_breath` (6.0 s): the chest opens 4.5 degrees and both shoulders rise 0.04 (3 to 4 px at the phone's scale; it was 12 degrees with a
  shrug of 0.016, which carried the book into the face), the neck and the head follow the chest at 0.3 and 0.25 and later; over the book both hands get a
  second target of their own, pinned in the world at 0.65 of the weight, so they take about a third of the chest's travel and never reach the face; the
  eyes half close on the breath out.
- Found on the way: the picks' `layer.reference: stand` measured the keys from the still stand, whose chest leans with the slope: over a seated hold on
  a slope each pick pulled the chest by the stand's lean (0.7 degrees on the gentle slope, 2.4 on the steep one) as it faded in and out. All the new
  picks use `reference: start`.
- Checks: `clip_check` 0 errors on all six; `test_player` (the walk and the run bit for bit) 47 passed; the Swift tests: see the progress note.
- Judgement: see the lead's films; honest limits: the older man's nod dips 16 degrees (the look-at is nearer his eyes), the glance lifts him only 13, the
  heel lift of the weight shift is hard to see at 1x (the knee and the hip carry it), the child's hold bows as before; the release of the reading hold into `sit_ground_up` still pops the head (82 px in 1/240 s on the child, 51 on the older man): the hold's look-at stays at weight 1 through the crossfade and is dropped in one step. Cure, tested in the lab and not applied (it needs `sit_ground_up.json`): give that clip `ik.look = { space: hand1, x: 0.5, y: 0.7, weight: 1 at 0 and 0.35 s, 0 at 0.95 s }`: the pop goes (child 2.9 px per step, the rise's own speed; older man 14). A tail on the hold after its loop does not work: an inner loop plays on to its end after the release, which would delay the rise by up to 12 s.
- Roger: not yet

## 2026-11-14 (round 2) · `read_ground_idle`, `read_glance_up`, `seat_deep_breath`, `look_around`, `shift_weight` · the reading seat and the picks

- Status: shown to the lead on `claude/v3-figure-motion` (the reading seat and its book accepted on the child; the grown-up's and the
  older man's reading, and the four picks, not yet reviewed). The old clips are frozen as `*.before-2026-11-14.json` beside the lab's
  tuning examples. The four picks are rebuilt from their frozen predecessors by `tools/picks_phase2.js` (timing and amount edits of the
  channels they already key); `read_ground_idle` by editing its hand targets and adding a look-at.
- Read as: Roger, "像木偶一样": the reading figure held a book that drew as a 6 px white tick, bowed its head into the collar (the
  older man's face under the scarf), and held the far forearm out in front (the grown-up); the picks moved the head only or all of
  head, chest and pelvis as one board.
- `read_ground_idle`: both hand targets (chest space) move closer to the chest and lower (far -0.13, -0.03; near -0.15, +0.11: 0.07 higher than first, the knees come up to the book on 18 degrees); the head
  and neck are driven by an `ik.look` in chest space at (0.6, 1.21) from 1.33 s (the gaze on the book, with a slow drift of +-0.03 in y at
  uneven times), so every body's head pitches to its own geometry: the child's is bowed to the book with the face readable, the grown-up's
  eyes are on the pages and the older man's face is clear of the collar. (Targets lower than y 1.15 on the child hit the look's 45 degree
  limit and bury the face in the hair; higher than 1.3 looks past the book.)
- `read_glance_up`: a blink, then the eyes (up) before the head, the chest lifts 1.8x and 0.15 s behind, on the way back the head
  returns 0.1 s early and the chest 0.12 s late. The book does not sink (it hangs on the far hand's chest target; a gesture cannot move it).
- `seat_deep_breath`: the chest's rise doubled, the neck 1.5x, the neck and head 0.07 and 0.13 s behind the chest, both shoulders rise 0.032
  with the breath in and drop on the breath out (the far one 3 frames behind).
- `look_around`: the first 1.4 s drawn in to 0.9 s; the chest follows the head 0.12 s later at 0.7x, the pelvis counter-moves (-1.2x, 0.2 s
  later), hands and forearms a frame or two behind their arms.
- `shift_weight`: the hip's swing 1.8x and its drop 3x, the pelvis 1.6x, the chest against it 2.6x, the head and neck 2x and later, the arms 1.6x
  and 0.07 s behind.
- Checks: `clip_check` 0 errors on all five; `test_motion_tune`, `test_player` (walk and run bit for bit), `test_scarf`, `test_smoothness` pass.
- Judgement: the book and the reading gaze are a clear step; the picks are a first pass and read modestly at the phone's size (look at
  `docs/specs/ui-mocks/figure-natural/`, "The reading seat and the picks"); the body's rig has no separate rib cage, so a breath is the chest's
  rotation and the shoulders' rise only.
- Roger: not yet

## 2026-11-14 · `sit_ground_down` and `sit_ground_up` (re-choreographed) · "这个姿势还是穿透模型了，你要深度理解每个部位的作用 … 现在这些动作还远远不够，过于僵硬，你要当作自己的动画一样去做"

- Status: shown to the lead on `claude/v3-figure-motion`; Roger has not seen it. Written to `clips/` with the old files frozen
  (`docs/specs/ui-mocks/actions/tuning-examples/sources/sit_ground_down.before-2026-11-14.json`, `sit_ground_up.before-2026-11-14.json`)
  so old can be shown against new; he can still refuse.
- Read as: the figure's stop, sitting down on the ground, settling, and later rising and walking on were stiff: nine frames of the same
  standing pose before the lowering, a squat on the toes with the torso a 45-degree plank and both arms hanging, the hand reaching the
  ground as the hips were already falling, a landing with no weight, a face that never changed, even timing. The sheets are
  `clips/choreo/*.choreo.json` (format `longroad-choreo`, compiled by `tools/choreo.js`): beats with times and every channel's keys,
  because the beat sheets of `motion.js` start standing or seated gestures and cannot start from the stand and end on the ground with
  hip, foot and hand targets in ground space.
- Before: `stats sit_ground_down`: 3.33 s, two moves, the head moving in a straight line, the weight 68 px behind the feet at 2.4 s.
  The stage stood a dead beat of 0.8 s first; the lowering leaned 46 degrees (pelvis 30 + chest 16).
- Variants: one reading, by the animator's own direction: the beat is part of the clip (the weight arrives, the head and eyes go down,
  the back foot steps up); the knees give and the hips go back and down together with the chest leaning at most 33 degrees and the
  spine curved (pelvis 20, chest 13, the head held back up); the near hand leads the hips by 0.3 s (the arm only reaches the ground
  once the hips are within 0.4 of it, so that is the earliest it can); the landing gives (chest +3.5, the head nods 0.25 s later); the
  near hand leaves for its knee 0.3 s before the far hand reaches its own; one sigh with the eyes half closing. The rise: look ahead,
  feet draw back, the near hand goes down and takes weight, hips rise first, the chest 0.1 s later, the head last, a balance.
- Checks: `clip_check` 0 errors, 0 warnings on both; `test_player` (the walk, meshes, metrics and run fingerprints as they were; the
  player's changed); the transitions audit (see the calm-figure entry of `docs/progress.md`).
- Judgement: much better than the old; see the filmstrips in `docs/specs/ui-mocks/figure-natural/`. What still looks wrong is listed
  there and in the hand-back.
- Roger: not yet
- Media: `docs/specs/ui-mocks/figure-natural/sit-motion-*.{mp4,jpg}`

## 2026-11-10 · `seat_look_up`, `seat_look_around`, `seat_deep_breath`, `read_glance_up` (new) · the seated picks

- Status: in Release (the trigger tables of resting and reading, `FigureActionTriggers.resting` and `.reading`), not yet seen by
  Roger. Made for the reconcile of the two figure branches (`claude/aesthetic-figure`): the lead's policy of 10 November keeps the
  ground seat and gives it the main line's resting pace (a pick within 2–5 s, then after every 5–12 s, never the same twice in a
  row), with only picks that are right for a seated figure.
- Read as: the main line's resting picks are a deep breath, a shift of the weight, a look up, a look around, a yawn, wiping the
  brow and a nod. Over the ground seat the three looks and breaths are standing clips of the whole body (they stand the figure
  up: the hips 425 px, the feet 125 px), the shift of the weight is a standing sway, and the yawn and the brow wipe take a hand
  the seat holds on its knee (`yawn` over the seat: the far hand 76 PSD px in a frame, a joint's step changing by 33 px between
  frames, against 19 px on its own). So: the look up, the look around and the deep breath again as gestures of the chest, the
  neck and the head alone, which leave the seat's targets alone; and for the reader, a glance up from the page.
- Before: only `nod` kept the seat (9 PSD px between frames over it).
- Variants: one each, composed from beat sheets (`docs/specs/ui-mocks/actions/seated-picks/<name>.beats.json`; a standing sheet
  whose beats pose only `chest.rot`, `neck.rot` and `head.rot`, so the compiler infers the gesture track, additive over
  `reference: stand`): `seat_look_up` (3.7 s; `look_up_sky`'s three bones at about 0.6), `seat_look_around` (4.43 s;
  `look_around`'s at about 0.8, without the rise onto the toes), `seat_deep_breath` (6.07 s; `deep_breath`'s at about 0.8, without
  the arms), `read_glance_up` (3.3 s; the head 22° up from the page, the neck 7°, the chest 2.5°).
- Checks: `motion.js make` on each: schema and parser ok, 0 lint errors and warnings, no stats warning (the first drafts' still
  holds became slow drifts, and `seat_look_up`'s even beats were made uneven). Over the seats in the lab's player with the breath
  at 2 and the breeze at 1, on all four slope tiers: the hips and the ankles move 0.0 px, the hands only as the seat's own loop
  moves them, and the largest change of a joint's step between two 30 fps frames is 0.8 px (`seat_look_up`), 3.0 px
  (`seat_look_around`), 0.6 px (`seat_deep_breath`) and 1.0 px (`read_glance_up`); over the book 1.3 px, the reading loop's own.
  In the app's player: `HomeLivelyTests.picksOverTheSeat` and `GroundSitTests.seatedPicks`.
- Judgement: calm and readable at Home's size; the looks are smaller than the standing ones on purpose (a seated figure tipping
  the head 32° back on top of the seat's own gaze would fold the neck). A yawn and a brow wipe from the seat need hand targets
  that start from the knee: left for a later round, with Roger's eyes on the four first.
- Roger: not yet
- Media: the tour (`docs/specs/ui-mocks/actions/tour/`)

## 2026-11-10 · shade_eyes, wipe_sweat, yawn, stretch, scratch_head (calm hands) · "可以"

- Status: chosen: the five `*_calm_hands` variants are now the canonical clips (Roger chose before they were made: his "可以" of
  10 November 2026 to the recommendation to slow the fast hands of these Home picks; the figure-animation handoff, "Calm hands")
- Read as: the lively figure's lane measured, for every pick Home plays, the largest change of a joint's step from one 30 fps frame
  to the next (`HomeLivelyTests.largestKick`, the clip alone from the stand): 1 to 21 PSD px for the other picks, but 51.6 in
  `shade_eyes`, 74.5 in `wipe_sweat`, 42.6 in `yawn`, 32.0 in `stretch` and 22.1 in `scratch_head`, all at the far or near hand
  (a hand flicked up or dropped). The 1 November rule (no point steps more than 95 px between two 30 fps frames) is too loose for
  these: `stretch` (82 px) and `scratch_head` (77 px) already pass it, and the three that do not would need one or two frames each.
  The rule taken instead, in the same form: lengthen only the key-to-key stretches where a joint's step changes by more than
  20 PSD px from one frame to the next (about 2 pt on Home, the top of the other picks' range), a whole frame at a time, until
  none does; no new poses or keys.
- Before: `stats`: `shade_eyes` a weight warning at 2.92 s; `yawn` an even head sway; `stretch` its tremble notes and a weight
  warning at 1.50 s; `scratch_head` the full-reach lint. `audit --transitions`: `shade_eyes` 2.4 (the shading hand over the brow
  with its forearm behind the head), `wipe_sweat` 0.6, `scratch_head` 0.6, the others 0.0.
- Variants (`docs/specs/ui-mocks/actions/tuning-examples/calm-hands/`, each with its `.edits.json`; found by a scratch search
  that tried, at the worst frame, one or two more frames on each nearby stretch or a pair of them and kept the one that removed
  most of the excess per frame):
  - `shade_eyes_calm_hands`: the swing up to the brow 0.43 → 0.77 s, the way down 0.53 → 0.73 s; the hand goes back behind the head
    one frame later (3.43 s), outside the head's outline (otherwise at its edge: the transition audit's draw-order check). +0.53 s.
  - `wipe_sweat_calm_hands`: the rise to the brow 0.67 → 0.83 s, the drop after the wipe 0.43 → 0.77 s; behind the head one frame
    later (2.0 s), as above. +0.5 s.
  - `yawn_calm_hands`: the far hand's last move to the mouth (its target's ramp) 0.23 → 0.37 s, its release a frame longer, the
    arm's drop two. +0.23 s.
  - `stretch_calm_hands`: the arms' first drop after the tremble 0.1 → 0.17 s, their settle a frame longer; the tremble left as it
    was (a first search slowed its last swing, which then read as an uneven tremble). +0.1 s.
  - `scratch_head_calm_hands`: the drop from the head 0.33 → 0.4 s, the settle a frame longer. +0.1 s.
  A hand target's weight ramp is lengthened as one stretch: a first search that split it moved the draw-order switches, so the
  hand jumped in front of the head while 17 px inside its outline.
- Checks: largest change of a joint's step 51.6 → 19.8, 74.5 → 19.4, 42.6 → 19.2, 32.0 → 19.7, 22.1 → 19.1 px; largest step
  127 → 74, 112 → 75, 103 → 68, 82 → 82, 77 → 73 px. `smooth` (more points, every scene): jerk 1,289k → 317k, 2,099k → 603k,
  2,005k → 733k, 652k → 584k, 794k → 619k; largest 30 fps step 139 → 82, 133 → 88, 138 → 89, 94 → 89, 90 → 90; pops 0; breaks
  `shade_eyes` 1 → 0, `wipe_sweat` 1 → 0, `stretch` 0 → 1 (65 px/s at the far fingertips, just over the 60 px/s floor, where the
  far arm starts down at 1.87 s), the others as before. `clip_check`: 0 errors, the same warnings. `stats`: the same warnings
  (shifted in time) but one: `scratch_head`'s last settle (3.07–3.23 s) now counts as a move of its own, whose bones all end
  at the clip's last key, as they did before; the drop's peak speed fell below the check's 15 % threshold for it (1,027 → 809°/s),
  so it reads "4 bones stop within 0 frame". `audit`: all clean. `audit --transitions`: `shade_eyes` 2.4 → 2.1 (the same brow
  finding, 72 frames instead of 70), `wipe_sweat` 0.6 → 0.6, `yawn` 0.0, `stretch` 0.0, `scratch_head` 0.6 → 0.6.
- Judgement: the same actions, beats and poses; only the hands' fastest frames are spread over more frames. `shade_eyes` and
  `wipe_sweat` lose a little snap on the way up (the brow is reached 0.33 and 0.17 s later); the others differ by a few frames.
- Roger: "可以" (10 November 2026), before the variants were made; the before/after renders on Home's figure are for his look.
- Media: `docs/specs/ui-mocks/figure-calm-hands/` (each clip before and after on Home's figure, at the app's 30 fps).

## 2026-11-09 · `sit_ground_down`, `sit_ground_idle`, `read_ground_idle`, `sit_ground_up` (new) · "全面开干" / "继续优化"

- Status: in Release (the postures manifest: resting and reading), not yet seen by Roger
- Read as: make resting and reading real on Home, where there is nothing to sit on but the hillside: sit down on the ground on the
  slope, rest with the knees up and the forearms over them, read a book (SceneRendering's, at the far hand), stand up again;
  natural, never illogical (no floating hips, no feet through the ground, no reversed joints), on every slope tier (0°, 5°, 11°, 18°).
- Before: no clip sat on the ground; the pose maker's `sit_ground_knees_up` (席地而坐) and `sit_ground_legs_out` gave the seat's
  geometry (the hip 0.31 above the ground, the feet about 0.9 ahead of it, the hands over the knees at thigh space (0.10, 0.93)).
- Made: hand-keyed from those poses (no beat sheet: the hips, feet and the support hand are targets in ground space, which `compose`
  does not write), written with the lab's own writer (`motion-tune.js` `clipJSON`); the book's place worked out from the far hand's
  part space (`WatercolorArt.bookHand`, the PSD's far hand at 45.4°). Rounds: (1) the back foot's push-off out of reach (lowered the
  hip during the step); (2) the support hand behind the hips out of reach while the chest leaned forward (it reaches only as the back
  comes upright, 2.2-2.5 s); (3) the stand-up's hand on the ground and the reading's book hand jumped when the seat's clip left the
  track (an override chain keeps the old clip's targets at full weight until the new one is in): the stand-up's hands start where
  the seat holds them, the reading fades in over 1.2 s and keeps the book's angle in the hand's channel; (4) the book drawn inside
  the coat and under the near arm: moved to the chest's front, over the knees; (5) quieter holds and seams (every channel mid-move
  at the loops' seams); (6) the near hand dipped about 80 px while the rest faded in after the sit-down (the rest's arms were
  unkeyed, so the stand's hanging arms mixed in under its knee targets at part weight): the rest keys its arms where its targets
  hold them; (7) the app's frames on 18°, looked at close up: with the hands on top of the knees, the knees rising with the slope
  folded the arms with the elbows up behind the back (the sleeves' hidden tops showing over the coat, `uarm` to −55° and −67° in
  the rest, −94° in the stand-up), and the page turn in the near thigh's space missed the book: the hands now rest over the knees,
  hanging in front of them (thigh space (−0.10, 1.15) and (−0.15, 1.16)), the reading's near hand is a chest-space target (at rest
  under the book, which it covered when it held its edge, and up to the page corner for a turn), the stand-up's far hand lets go
  as the back leans and its near hand pushes on the ground beside the thigh (a ground target, lifted off before it lets go), and the
  sit-down's near hand comes from the ground to its knee by its target, before the rest fades in, its angle in its channel (a `rot`
  on the target jumped the fingers 5 px when the rest took over). The far upper arm now goes at most 34° behind the chest on any
  tier (was 55°); the near one 46° in the rest on 18° (was 67°; 18° on flat ground) and 56° for a moment as the sit-down's hand
  leaves the ground behind the hips.
- Checks: `clip_check` 0 errors; 0 warnings for `sit_ground_down`, `sit_ground_idle` and `sit_ground_up`, 5 chain-seam warnings
  for `read_ground_idle` (its loop's end, the head down and the book arm up, against `sit_ground_up`'s first keys: the 0.3 s
  crossfade carries them, and the transitions audit finds nothing there); `motion.js stats`: `sit_ground_up` clean,
  `sit_ground_down` one weight warning (the centre of mass 68 px behind the feet for about two frames just before the hand and the
  hips land: the drop onto the ground), the holds' "moving holds" warnings as `idle_breathe`'s (the player's breath moves them);
  side-view `audit` clean; `audit --transitions`: score 0.0 for all four; `smooth`: 0 pops, one C1 break of 166 px/s (the near
  elbow at 2.27 s in `sit_ground_down`, as the support hand reaches the ground), no 30 fps step over 60 px (largest 47 px);
  the app probe on all four slope tiers: the hips 74.40 px above the ground at their own x, the feet slip 0.00 px, the torso's
  largest step 16.8-18.6 px a frame, the book 34-77 px over the knees and tilted 19-27° towards the face.
- Judgement: reads as sitting down on a hillside and reading; the steeper the slope, the higher the knees (the legs turn with the
  ground, the body stays upright). Open for Roger: the book is small (it is the drawn reading pose's book, 88 × 60 PSD px) and
  appears in the hand when reading starts and goes when it ends; facing uphill on 18° the knees come up close to the book. Left
  as the renderer draws it: the strips fray at the deepest knee fold (a dark spike at the knee for about 0.3 s while sitting down
  and standing up, knees at 31-41°; the mesh notes of 2 November 2026 describe it, and the Metal mesh path draws it clean) and a
  few yellow specks at the coat's back while reading.
- Roger: not yet
- Media: `docs/specs/ui-mocks/actions/sit-ground/` (Home as the app draws it, 5° and 18°), notes
  [docs/research/2026-11-09-sit-ground.md](../../../docs/research/2026-11-09-sit-ground.md)

## 2026-11-01 · ten variants of nine clips (smoothness round) · "去github研究优化动作播放器因为最终要做成业内顶级流畅丝滑的动画"

- Status: chosen: `wipe_sweat_slow_reach`, `pick_up_slow_reach`, `kick_stone_soft_keys`, `shrug_soft_keys`, `sit_stretch_legs_eye_half`,
  `cheer_calm`, `wave_calm` (with `overlap: 1`), `scratch_head_calm` and `stretch_calm` are now the canonical clips; `pick_up_eye_half`
  is not taken (the app's eyes have no smile)
- Read as: the smooth player round's measurements ([smoothness baseline](../../../docs/research/2026-11-01-smoothness-baseline.md),
  [player changes](../../../docs/research/2026-11-01-smooth-core-changes.md)) left roughness that lives in the clips: two reaches whose
  IK target takes over in 0.10-0.13 s while the arm's own pose is far from it, four fast gestures that step over 100 PSD px between two
  30 fps frames, acceleration snaps at short fast key segments, and eye swaps with no in-between. Variants only, made by retiming and
  keying (no new poses), so the player and the canonical clips stay as they are.
- Before (`node tools/motion.js smooth <clip>`): `wipe_sweat` pop 816 px/s at the IK switch; `pick_up` pops 377 and 331; largest
  30 fps step `cheer` 244 px, `stretch` 165, `scratch_head` 152, `wave` 142; worst break at a key `scratch_head` 242 px/s, `kick_stone`
  223, `shrug` 112; `sit_stretch_legs` eyes open → closed and `pick_up` open → smile in one frame.
- Variants (`docs/specs/ui-mocks/actions/tuning-examples/smooth/`, each with its `.edits.json`):
  - `wipe_sweat_slow_reach`: the arm's rise ×1.4 (contact at 1.0 s instead of 0.8 s), the target's ramp 0.33 s from where the rising
    hand passes the brow.
  - `pick_up_slow_reach`: the target's ramp 0.27 s from 0.67 s instead of 0.10 s from 0.83 s, the arm's own pose at the contact keyed
    to the one the target solves to, the elbow a little bent on the way down; same timing.
  - `pick_up_eye_half`: two half-closed frames before and after the smile. Lab art only: the app's first-PSD eyes have no smile.
  - `cheer_calm`, `stretch_calm`, `wave_calm`: only the key-to-key segments where a point stepped over 95 px per 30 fps frame
    lengthened, a frame at a time (cheer's fling up 0.27 → 0.77 s, and its fade in 0.15 → 0.25 s).
  - `scratch_head_calm`: the same for the rise and the drop, plus the two shortest scratching strokes one frame longer.
  - `kick_stone_soft_keys`: the swing into the stone 0.10 → 0.17 s. `shrug_soft_keys`: the start of the drop two frames longer.
  - `sit_stretch_legs_eye_half`: two half-closed frames before the eyes close.
- Checks: `smooth`: no pops in any variant; largest 30 fps step `cheer` 244 → 93 px, `stretch` 165 → 94, `scratch_head` 152 → 90, `wave`
  142 → 89 (frames over 60 px go up for three of them, the moves now spread over more frames); worst break `wipe_sweat` 628 → 98,
  `pick_up` 355 → 249, `scratch_head` 242 → 103, `kick_stone` 223 → 94, `shrug` 112 → none. `clip_check`: 0 errors, no new warnings.
  `audit`: every variant clean. `audit --transitions`: worst 0.6 (`wipe_sweat` 1.4 → 0.6, `scratch_head` 1.7 → 0.6, `cheer` 1.1 → 0.0
  after its longer fade in). A first `cheer_calm` stretched the two sides of a key with its own slopes differently and broke its
  tangent (a 361 px/s kink); such keys now stay inside one stretched segment.
- Judgement: the reach and snap variants are plain improvements at almost no cost to the timing (0 to 0.2 s); recommend adopting
  them. The calm gestures do what was asked but trade snap for smoothness, `cheer` most (its fling up is three times as long); they
  are the "slow them down" answer to the 30 fps question, against 60 fps during fast gestures. `sit_stretch_legs_eye_half` is safe in
  both art sets; `pick_up_eye_half` should wait until the app draws the step 2 slots.
- Roger (4 November 2026): "全面开干", to the proposal that adopted the smooth player review's recommendations (with standing and
  resting animated and the trigger table on). Adopted on `claude/figure-alive`: the replaced clips are frozen as
  `tuning-examples/sources/<clip>.before-2026-11-04.json` and the edit lists that named them point there; `wave` also takes the
  per-bone overlap at 1 (the new `overlap` operation; audit: side view clean, transitions 0.0), `scratch_head` keeps none (its
  elbow flips). The library's `stretch` is the calm one; Release's stretch after a focus session stays the frozen version 1.
- Media: `docs/specs/ui-mocks/actions/smooth/clips/<variant>.gif` (原来 | variant, her parts on plain paper at 30 fps; the eye ones are
  close-ups at 1/3 speed); the numbers per variant in
  [`docs/research/2026-11-01-smooth-clip-variants.md`](../../../docs/research/2026-11-01-smooth-clip-variants.md)

## 2026-10-31 · scratch_head (round 6) · "这个还是有点怪异"

- Status: chosen: `scratch_head_far_close` (B), now the canonical `clips/scratch_head.json`
- Read as: the far-hand scratch (`scratch_head_far_hand`, the entry below) still reads odd. Looking at it frame by frame: the far arm
  sweeps up in front of the face, then from 0.67 s the far hand is drawn over the hair (`farHandFront`) while its arm is hidden behind
  the head, so a hand with no arm sits pasted on the near side of the head, and it jumps in front of the head in one frame.
- Before: the transition audit (below) gives `scratch_head_far_hand` 1.7 (the hand jumping behind the head at 2.18 s while 24 px inside
  its outline; a snap in the fade out); `check` refuses its `hand_far: scratch` (the far hand has no scratch attachment).
- Tried and dropped (scratch files): the near hand with the elbow forward behind the ear (the sleeve covers the whole face, 2 placements);
  the near arm straight up beside the ear with the forearm over the crown (it covers the face's back half, and with this rig's short
  upper arm the elbow only reaches eye height, so the forearm cannot fold onto the head); a far arm rising along the back of the head
  (the far arm is drawn 26 % short: its elbow cannot rise above the jaw, so it stays hidden behind the head whatever the path).
- Variants (`docs/specs/ui-mocks/actions/tuning-examples/transitions/`):
  - A `scratch_head_far_behind` (`.edits.json`, from the far-hand variant): the far hand stays in the rig's draw order, behind the
    head, as a far hand is: the head hides most of it, the fingers hook over the crown and a piece of the far sleeve shows behind the
    back of the head, so the hand has an arm; no draw-order flip; the open far hand instead of the missing scratch art.
  - B `scratch_head_far_close`: A with the far arm kept close (it rises bent, beside the face rather than swinging out in front of it),
    the rise 20 % slower, and the head and chest tipping back a little into the hand.
  - C `scratch_head_near_nape`: the near hand low at the back of the head behind the ear, the elbow folding forward (no reversed joint)
    and kept below the chin (the target 0.83 lower, the shoulder 0.15 back, the shrug taken out, the chin up 6 degrees), drawn in front.
- Checks: all three `check` 0 errors (A and B keep the far-hand variant's warning: the far hand's target at full reach); `stats`: no
  side-view warning for any (C passes the face check); transition audit A 1.3, B 1.7 (a snap in the fade out, 57 px against 38 inside),
  C 0.0. The first C had a forearm swinging the long way round in two frames (115,000 px/s): the `pose` operation wrapped 144 degrees
  to -216; fixed in the operation (angles now take the turn the joint can make, as compose does).
- Judgement: A and B read better than the far-hand version: no pop, and the hand is where a far hand would show, over the crown with
  a sleeve behind the head. Honestly, it is still a far-side gesture: at the Home picture's size the scratch is small. B is the more
  natural of the two (the arm comes up close, the head meets the hand); recommend B. C is the best near-hand reading found and reads as a
  sheepish rub of the back of the head, but the thick sleeve hides the mouth and nose: with this rig the near shoulder sits at the front
  of the neck and the bones do not foreshorten, so the near forearm crosses the face whenever the hand is on the head. Art that would
  solve it: a raised near arm seen end-on (a short upper-arm part with a round sleeve opening, the elbow pointing at the viewer), and a
  far-hand scratch shape (fingers in the hair) for A and B.
- Roger (31 October 2026): "先换上" (after the summary that offered all the fixes together). Adopted on `claude/animation`; the replaced clips are frozen as `tuning-examples/sources/<clip>.before-2026-10-31.json`.
- Media: [`transitions/scratch_head_far.gif`](../../../docs/specs/ui-mocks/actions/transitions/scratch_head_far.gif) (上一轮 | A | B),
  [`transitions/scratch_head_near.gif`](../../../docs/specs/ui-mocks/actions/transitions/scratch_head_near.gif) (现在 | C), their
  sheets, and the review page [`transitions/index.html`](../../../docs/specs/ui-mocks/actions/transitions/index.html)

## 2026-10-31 · the action library's transitions · "动作库里有很多衔接都不自然"

- Status: chosen: `wipe_sweat_far_soft`, `shrug_soft_entry`, `wave_soft_entry`, `yawn_soft_entry`, `stand_up_release`, `sit_look_around_elbow` and `shade_eyes_order` are now the canonical clips; the stop/start hop fix (backlog 11, `claude/stop-start-hop`) is merged
- Read as: how actions start out of the walk or the stand, hand over to the next, chain while seated and return to the stand or the walk:
  limbs that pop, slide, cut through the head or appear from behind it. Not one clip's moves but the seams between them.
- Before: a new transition audit, `node tools/motion.js audit --transitions` (`tools/motion/transitions.js`), plays every clip in its
  context as the app would (walk in, stop on a foot plant, act, walk on; a gesture also over the walk; a seated clip after `sit_down` and
  a rest on `sit_idle`, then back and `stand_up`), and measures every boundary: velocity jumps per 1/240 s step and 30 fps snaps,
  the pose gap a crossfade covers and how fast, feet sliding, sinking or jumping, side-view seams (the near arm cutting through the head,
  a draw-order flip while a hand is on the head, a hand drawn over the head with its arm hidden, the far hand drawn over the face), dead
  holds and a missing weight shift. Ranked by visibility (1: about where it starts to show in the Home picture). Saved as
  [`transitions/audit-library.txt`](../../../docs/specs/ui-mocks/actions/transitions/audit-library.txt). Worst first: `sit_look_around`
  71 (the far elbow flips 147 px in one step at the hand-over from `sit_idle`), `wipe_sweat` 5.8 (the near arm behind the face for 25
  frames: the reversed elbow already fixed by the far-hand variant), `shrug` 3.9 (over the walk, the swinging arms flicked into the
  shrug in 0.12 s, about 3.4 m/s), `shade_eyes` 2.8 (the far hand jumps in front of the head while its wrist is 22 px in the hair),
  `scratch_head` 1.9 (the entry above), `wave` 1.6 and `yawn` 0.8 (the same flick as the shrug), `stand_up` 0.8 (the far hand held on
  the knee until the arm locks straight). Every other clip's own seams are under 1: the stand-based clips start and end in the stand's
  pose (gaps of 7 px or less). `idle_breathe` (1.8) and `sit_idle` (1.1) are flagged for stillness at their end, which is their slow
  breathing (subtle by design); not changed.
- The player: under every clip that stops the walk or walks on, the whole figure hops in one 1/240 s step: up 4.1 px as the stop
  ends, down 2.2 px as it begins, down 3.9 px as the start begins, and down 2.6 then up 4.5 px as the walk takes over (hip.y; no clip
  needed: a player walking, `stop()`, `walk()`). Cause in `lab/rig.js` `locoPose()`: the hip-height soft minimum (KS 0.03) over the
  planted feet's reach applies only in `toStand`/`toWalk`, and a soft minimum always sits below its smallest candidate (up to KS ln 3, 8
  px), so the hip runs about 4 px lower through the transition and steps at both ends; in the start's last substep the landing foot
  joins the minimum. Not a clip edit; reported to the rig lane (the stop and start would change, not the walk). Fixed on
  `claude/stop-start-hop` (the clamp eases in and out, feet join it as they land), waiting for Roger's OK: backlog 11.
- Variants (`docs/specs/ui-mocks/actions/tuning-examples/transitions/`, each with its edit list; canonical clips untouched):
  - `sit_look_around_elbow`: the far-hand target's elbow fixed forward (`ik` fold). Out of `sit_idle`, whose far arm is straight, the
    solve nearer the FK elbow took the backward bend during the crossfade and flipped when `sit_idle` left the track. 71 -> 0.7.
  - `shrug_soft_entry`, `wave_soft_entry`, `yawn_soft_entry`: fades 0.35-0.4 s in and 0.4-0.45 s out (from 0.12-0.25 / 0.2-0.35) and a
    0.1-0.2 s moving hold on the first pose, so the swinging arm comes round before the gesture. 3.9, 1.6, 0.8 -> 0.
  - `wipe_sweat_far_soft` (from `wipe_sweat_far_hand`): the far hand moves in front of the head at 0.43 s, still ahead of the forehead,
    instead of 0.57 s with its wrist 37 px in the hair; the same softer entry. 5.8 (near hand) -> 2.5 (far hand) -> 1.4.
  - `shade_eyes_order`: the far hand in front one frame earlier and back one frame later, outside the outline. 2.8 -> 2.4; what stays
    is the hand on the brow with its forearm hidden by the head (the icon's pose from the side), not a transition.
  - `stand_up_release`: the far hand lets go of the knee from 0.27 s to 0.5 s, before the rising body pulls the arm straight. 0.8 -> 0.
- Operations added to `lab/motion-tune.js` (they were missing): `fade`, `ik` (fold, reach), `order` and `swap` (draw order and
  attachments over a range), `key` (an exact breakdown on any channel, a limb target's too); `pose` fixed as above. The scene GIFs now
  play a seated clip after `sit_down` and a rest (it crossfaded in from the stand before), and end 1.2 s after a gesture over the walk.
- Checks: `check` 0 errors on every variant (the two seated ones keep `sit_idle`'s far-hand warning); `node tools/test_motion_tune.js`
  reproduces every edit list.
- Judgement: the scores rank instant jumps high whether or not much of the limb shows: `sit_look_around`'s 71 is a far sleeve flicking
  from the chest to behind it in one frame, mostly hidden by the body, so on screen it is a small flicker rather than the worst seam.
  The clear wins are `sit_look_around_elbow` (a real pop gone) and the three soft entries (the arm no longer snaps out of the
  walk's swing); `wipe_sweat_far_soft` and `stand_up_release` are small but clean; `shade_eyes_order` is a one-frame change that only
  shows when you look for it. The biggest seam left is the player's hop at every stop and start, which needs the rig.
- Roger (31 October 2026): "先换上" (after the summary that offered all the fixes together). Adopted on `claude/animation`; the replaced clips are frozen as `tuning-examples/sources/<clip>.before-2026-10-31.json`.
- Media: the review page [`transitions/index.html`](../../../docs/specs/ui-mocks/actions/transitions/index.html) (each clip in its
  context, original and fixed side by side), the GIFs and sheets beside it, the audit before and after in `audit-fixes.txt`

## 2026-10-31 · scratch_head · "这个挠头还是反关节不合理"

- Status: superseded by round 6's `scratch_head_far_close` (the entry above), which Roger took
- Read as: the near arm reads reverse-jointed. Measured as played (the chosen B): through the scratch the upper arm stands 42 degrees
  past vertical and the elbow is bent about 80 degrees backwards (`farm0` −75 to −81; the hand target had `fold: back`, and the FK
  keys were built that way), so the forearm folds against the joint onto the crown.
- Before: the side-view audit stayed quiet: its backward-elbow window was −30 to −8 degrees, and anything past −30 counted as "an
  elbow pointing back by design". New check (`tools/motion/stats.js`, `SIDE.raisedReversed`): a near upper arm raised above
  horizontal with its elbow folded back past −30 degrees is a warning. It flags `scratch_head`, its two tuning variants and
  `wipe_sweat` (and its two variants).
- Tried and dropped (scratch files, not kept):
  - the near hand with the elbow forward and up, the arm drawn over the head: the arm covers the whole face (63–73 px, the
    face check), because the rig's shoulder sits at the front of the neck and the bones do not foreshorten;
  - the elbow up beside the ear with the hand bent behind the head: drawn behind, the upper arm disappears and the arm seems to
    come out of the back of the head; drawn in front, it wraps the head and the hand lands at the nape;
  - the hand above the ear with the elbow forward and down (as 侧耳听 holds it), three placements: the arm still covers the face.
- Variant: `scratch_head_far_hand` (`scratch_head_far_hand.edits.json`: `mirror` on the arms): the far hand scratches. Its arm is
  drawn behind the head, so the elbow never shows; the hand rests tilted on the crown, drawn over the hair (`farHandFront`); the near
  arm hangs; the face stays clear. It rises in front of the body and comes down in front, never past the face.
- Checks: `check` 0 errors, one warning (the far hand's target at full reach from 0.61 s: the far arm is drawn 26 % shorter; the hand
  still sits on the crown in the frames); `stats`: no side-view warning.
- Judgement: the only reading here that is both anatomically right and leaves the face visible. Recommend it; the far-hand
  `scratch` attachment has no art yet (the stand-in falls back to the drawn hand).
- Roger (31 October 2026): "先换上" (after the summary that offered all the fixes together). Adopted on `claude/animation`; the replaced clips are frozen as `tuning-examples/sources/<clip>.before-2026-10-31.json`. (taken: round 6's `scratch_head_far_close`)
- Media: [`scratch_head_far_hand.gif`](../../../docs/specs/ui-mocks/actions/tuning-examples/scratch_head_far_hand.gif),
  [`scratch_head_far_hand-sheet.png`](../../../docs/specs/ui-mocks/actions/tuning-examples/scratch_head_far_hand-sheet.png)

## 2026-10-31 · wipe_sweat · (the same reversed joint, found by the new check)

- Status: superseded by round 6's `wipe_sweat_far_soft`, which Roger took
- Read as: as in the head scratch: the near arm 20 degrees past vertical with the elbow bent about 110 degrees backwards.
- Tried and dropped: the elbow forward with the near forearm across the forehead (two placements): the arm covers the face.
- Variant: `wipe_sweat_far_hand` (`mirror` on the arms): the far hand sweeps across the forehead, drawn over the head, its arm hidden.
- Checks: `check` 0 errors, 0 warnings; `stats`: no side-view warning.
- Judgement: recommend it over `wipe_sweat_face_a/b`, which keep the reversed elbow.
- Roger (31 October 2026): "先换上" (after the summary that offered all the fixes together). Adopted on `claude/animation`; the replaced clips are frozen as `tuning-examples/sources/<clip>.before-2026-10-31.json`. (taken: round 6's `wipe_sweat_far_soft`)
- Media: [`wipe_sweat_far_hand.gif`](../../../docs/specs/ui-mocks/actions/tuning-examples/wipe_sweat_far_hand.gif),
  [`wipe_sweat_far_hand-sheet.png`](../../../docs/specs/ui-mocks/actions/tuning-examples/wipe_sweat_far_hand-sheet.png)

## 2026-10-31 · wipe_sweat · (no prompt: `node tools/motion.js audit` flagged it)

- Status: shown to Roger; superseded by `wipe_sweat_far_hand` (below): both variants keep the near elbow folded back about 107 degrees with the arm raised, the reversed joint Roger named in the head scratch
- Read as: the audit's side-view check, not Roger's words: while the wrist wipes the brow (0.64–1.0 s) the near forearm runs behind
  the front of the face by 48 px (eye, nose, mouth) for 11 frames, so in the side view the face cuts through the arm and the hand
  sits over the eyes. The audit's fixes: the arm beside the head, or the hand in front of the forehead only. Flow (a) of the skill.
- Before: `stats`: the side-view warning above; a `slow in and out` warning (the near hand's speed jumps by 754 px/s in one 1/240 s
  step at 0.51 s, where the hand target takes over); a `timing` note (the hand at about 7.3 m/s at life size on the raise, 0.27 s).
- Variants:
  - `wipe_sweat_face_a` (`wipe_sweat_face_a.edits.json`): the wrist's target in the head's space 0.1 units higher while it wipes
    (0.63–1.17 s): the hand wipes the upper forehead and the forearm passes above the eyes, over the hair. 2.2 s, as the original.
  - `wipe_sweat_face_b` (`wipe_sweat_face_b.edits.json`): A, plus what `stats` also found: the raise 30 % slower, the arm's start
    softer (`ease` −0.6), and the drop after the flick 25 % slower. 2.5 s.
- Checks: both clean in the audit ("the face clear"); `check` 0 errors, 0 warnings for both. A keeps the original's jerk warning
  (verdict "look closely"); B has only a `timing` note (the drop at about 5.6 m/s; the library's `wave` is 5.4) and the verdict
  "ready to show". A first try with the target 0.08 higher already cleared the check; 0.1 leaves a margin.
- Judgement: both fix what the audit found: the hand rests on the upper forehead with the eye visible under it instead of over the
  eyes, and nothing crosses the face. Honestly, the difference in the wipe itself is small (about a finger's width higher); what Roger
  will notice in B is the calmer arm. Recommend B (natural before striking; the original's raise was very fast). Both still show the
  raised sleeve's rounded top behind the head (LIBRARY.md's "fair"), which waits for the step 2 shoulder cap and sleeve art.
- Roger (31 October 2026): "先换上" (after the summary that offered all the fixes together). Adopted on `claude/animation`; the replaced clips are frozen as `tuning-examples/sources/<clip>.before-2026-10-31.json`. (taken: round 6's `wipe_sweat_far_soft`)
- Media: [`wipe_sweat_face.gif`](../../../docs/specs/ui-mocks/actions/tuning-examples/wipe_sweat_face.gif),
  [`wipe_sweat_face-sheet.png`](../../../docs/specs/ui-mocks/actions/tuning-examples/wipe_sweat_face-sheet.png)

## 2026-10-30 · stretch · "第三个伸懒腰好像把手臂反关节折叠了像骨折一样。修改。"

- Status: shown to Roger
- Read as: in `stretch_big_b` (the stretch prompt below) the raised arms look broken. Measured as played, the arms stood about 30
  degrees past vertical, behind the head, with the wrists bent back about 33 degrees; together they read as an arm folding against
  its joints. (The original stands 13 degrees past vertical with the wrists back 26 degrees, which reads as a reach.)
- Before: `stats` gave no joint-limit warning: each joint alone is within its limits; the fault is the combination, seen from the side.
- Variants: `stretch_big_b2` (`stretch_big_b2.edits.json`): B's edits plus, over the reach, the upper arms 15 degrees lower (about 15
  degrees past vertical), the shoulders lifted and drawn back 0.03 units (a first try at 7 degrees put the near arm across the face),
  the wrists 30 degrees straighter, and the hands kept from flopping back as the arms settle.
- Checks: `check` 0 errors, 0 warnings; `stats` as B (the weight note on tiptoe, 44 px behind the feet, against 69 in the original).
- Judgement: the arms now go straight up beside the head and the face stays visible; it reads as a big, relaxed stretch.
- Roger: not yet
- Media: [`stretch_fix.gif`](../../../docs/specs/ui-mocks/actions/tuning-examples/stretch_fix.gif),
  [`stretch_fix-sheet.png`](../../../docs/specs/ui-mocks/actions/tuning-examples/stretch_fix-sheet.png)

## 2026-10-30 · scratch_head · "挠头自然一点，不要那么机械"

- Status: chosen: B (now the canonical `clips/scratch_head.json`; the variants' edit lists start from the frozen `tuning-examples/sources/scratch_head.before-2026-10-30.json`)
- Read as: the scratching reads mechanical. Natural here: irregular scratches, a pause, the head answering the hand, the body not
  frozen, and moves at a human speed.
- Before: four `asymmetry` warnings: head.rot, the hand's angle and the hand target's x and y go back and forth every 4 frames (the y
  the same size each time); a `timing` note: the near hand reaches about 6,100 PSD px/s (9 m/s at life size) on the way up and down.
- Variants:
  - `scratch_head_natural_a` (`scratch_head_natural_a.edits.json`): `vary` on the near arm, its hand target and the head between 0.7 and
    1.7 s: each scratch up to a frame earlier or later and up to 30 % bigger or smaller (seed 1).
  - `scratch_head_natural_b` (`scratch_head_natural_b.edits.json`): the same with seed 2, plus `micro` on the chest and neck while the
    hand is on the head, a 0.13 s moving hold after the second scratch, the head 2 frames behind the hand, and the rise and the drop
    25 % and 30 % slower. 2.67 s instead of 2.3 s.
- Checks: both variants: no warnings; `check` 0 errors, 0 warnings. B keeps one `timing` note (the rise at about 7 m/s).
- Judgement: A answers the checks but hardly shows: a frame of jitter on 4 Hz scratches of about 24 px is below what one sees at
  30 fps; in stills it looks like the original. B is visibly calmer and less machine-like (the pause and the slower arm do most of it),
  but part of that is simply "slower". Recommend B; if Roger finds it too slow, keep its pause and head lag and drop the two retimes.
  Lesson for the vocabulary: for 机械, irregularity alone is not enough on small, fast motions; a pause and human speeds matter more.
- Roger (30 October 2026): "bb，第三个伸懒腰好像把手臂反关节折叠了像骨折一样。修改。" Read as: B for the first two comparisons as his app listed them (scratch_head, sit_down) and a fix for the third, stretch.
- Media: [`scratch_head_natural.gif`](../../../docs/specs/ui-mocks/actions/tuning-examples/scratch_head_natural.gif),
  [`scratch_head_natural-sheet.png`](../../../docs/specs/ui-mocks/actions/tuning-examples/scratch_head_natural-sheet.png),
  [`scratch_head_natural-paths.png`](../../../docs/specs/ui-mocks/actions/tuning-examples/scratch_head_natural-paths.png)

## 2026-10-30 · stretch · "伸懒腰幅度大一点，结尾放松一点"

- Status: shown to Roger; B flagged (arms folded the wrong way), fixed as `stretch_big_b2` in the entry above
- Read as: a bigger stretch (deeper sink, more arch and shrug, higher on the toes, arms fully up) and a looser, slower release.
- Before: moves 1 (sink, 0–0.27 s), 2 (rise, 0.27–1.07 s), 3 (release, 1.6–2.53 s); a `weight` warning at 1.33 s: on tiptoe the
  centre of mass is 69 PSD px behind the balls of the feet; `timing` notes: the hands drop at about 6 m/s; the hold's tremble is
  regular (a note).
- Variants:
  - `stretch_big_a` (`stretch_big_a.edits.json`): `amplitude` ×1.25 about the stand on the whole body (the raised arms stop at
    straight up and a little back, 195°), the release 30 % slower with softer eases. 3.27 s.
  - `stretch_big_b` (`stretch_big_b.edits.json`): as A, plus the hips 0.15 units forward while on the toes, the release 45 % slower and
    softer, the forearms and hands trailing 2 frames, and the head settling 4° lower at the end. 3.43 s.
- Checks: no new warnings; the weight warning grows from 69 to 79 px in A (the bigger arch) and falls to 47 px in B; `check` 0 errors.
- Judgement: A is the clean answer to "幅度大一点": a bigger, more open stretch that still reads as the same action, and a gentler
  fall. B's ending is the more relaxed one (the trailing hands and the lowered head read as 放松), but its forward weight shift, though
  physically right, makes the figure lean visibly on tiptoe, which Roger did not ask for. Recommend A, with B's ending as an option
  (A's body + B's release and head) if he wants it looser still.
- Roger (30 October 2026): "bb，第三个伸懒腰好像把手臂反关节折叠了像骨折一样。修改。" Read as: B for the first two comparisons as his app listed them (scratch_head, sit_down) and a fix for the third, stretch.
- Media: [`stretch_big.gif`](../../../docs/specs/ui-mocks/actions/tuning-examples/stretch_big.gif),
  [`stretch_big-sheet.png`](../../../docs/specs/ui-mocks/actions/tuning-examples/stretch_big-sheet.png)

## 2026-10-30 · sit_down · "坐下再慢一点，坐稳前手扶一下膝盖"

- Status: chosen: B (now the canonical `clips/sit_down.json`; the variants' edit lists start from the frozen `tuning-examples/sources/sit_down.before-2026-10-30.json`)
- Read as: the descent (move 2, 0.17–0.93 s) slower; before the hips settle, a hand braces on a knee. The near hand, since it is in
  front; the far hand lands after contact as before, which keeps the two hands apart in time.
- Before: no warnings; moves 1 (glance and knees give), 2 (the descent), 3 (contact and settle); the hands land on the knees only after
  contact (0.93–1.2 s, a root-space target).
- Variants:
  - `sit_down_knee_a` (`sit_down_knee_a.edits.json`): the descent 30 % slower (contact at 1.17 s instead of 0.93 s); `touch` the near
    hand on the near knee (a target in the thigh's space, so it rides the thigh down), arriving at 1.0 s and staying. 1.63 s.
  - `sit_down_knee_b` (`sit_down_knee_b.edits.json`): the descent 45 % slower with softer eases, the hand on the knee from 0.97 s, a
    0.1 s moving hold at contact before the settle. 1.83 s.
- Checks: the first try of A had a pop: the paths image's speed plot showed the near hand jumping 4,500 px/s around 1.1 s, and `stats`
  and `clip_check` flagged a velocity jump of 36,000 px/s per step: the arm's IK flipped the elbow while the hand reached past the
  body. Fixed in the tool (knee and thigh touches now fix the elbow's side, `fold: forward`); both variants: no warnings, 0 errors.
- Judgement: A reads as asked: a slower sit with the hand guiding the weight down onto the stone, then the far hand joins. B is more
  careful and reads older; for this young figure A is the better answer. Recommend A.
- Roger (30 October 2026): "bb，第三个伸懒腰好像把手臂反关节折叠了像骨折一样。修改。" Read as: B for the first two comparisons as his app listed them (scratch_head, sit_down) and a fix for the third, stretch.
- Media: [`sit_down_knee.gif`](../../../docs/specs/ui-mocks/actions/tuning-examples/sit_down_knee.gif),
  [`sit_down_knee-sheet.png`](../../../docs/specs/ui-mocks/actions/tuning-examples/sit_down_knee-sheet.png)

## Compose examples: new actions from one sentence (round 4, 30 October 2026)

Worked examples of flows (b) and (c) (`docs/handoffs/prompt-to-motion.md`): each sentence was read as a beat sheet and made with
`node tools/motion.js make`. Appended below the round 3 entries because this lane's rule for the log was append only; an integrator may
move them to the top to keep the log newest first. Sheets, clips and media:
[`compose-examples/`](../../../docs/specs/ui-mocks/actions/compose-examples/README.md). None is canonical; Roger has not seen them.

## 2026-10-30 · new action · "累了，弯腰扶膝喘两口气，再直起身继续走"

- Status: example
- Read as: five beats: a tired sag (`stand_tired`), the bend with the near hand on the near knee (`hands_on_knees`, a thigh-space
  contact; half-closed eyes), two heavy breaths (a `repeat` of the chest and shoulders lifting and sagging), straightening up
  (`stand_relaxed`), back to the stand. "继续走" is the walk resuming after the clip, which the scene shows.
- Before: no clip; the closest library clip is `hands_on_knees` (hand-keyed, with an inner loop of breaths).
- Variants: `tired_catch_breath` (`tired_catch_breath.beats.json`), compiled as written: 4.97 s, body track on the upper body.
- Checks: `make`: schema and parser ok, lints 0 errors and 0 warnings, stats no warnings and no notes, side view clean; verdict "ready
  to show". The first draft also put the far hand on the far knee: its target was out of reach (the far arm is drawn short), so only
  the near hand touches.
- Judgement: good. It reads at a glance as "out of breath, hands on knees"; beside the library's hand-keyed clip it bends with softer
  knees and rises a little sooner. Its breaths are smaller than the library's: a third breath or a larger chest lift would sell "喘" more.
- Roger: not yet
- Media: [`tired_catch_breath-compare.gif`](../../../docs/specs/ui-mocks/actions/compose-examples/tired_catch_breath-compare.gif),
  [`tired_catch_breath-compare-sheet.png`](../../../docs/specs/ui-mocks/actions/compose-examples/tired_catch_breath-compare-sheet.png)

## 2026-10-30 · new action · "抬头看到一只鸟飞过，用手指着它"

- Status: example
- Read as: the gaze lifts first (a look-at target ahead and up, the chest opening a little), the near arm comes up pointing
  (`point_ahead` raised 38°), arm and gaze follow the bird over (the target moves at each beat), the arm drops while the eyes still
  watch it go, then rest.
- Before: no clip (`look_up_sky` is the nearest library action, without the arm).
- Variants: `point_at_bird_a` (as written), `point_at_bird_b` (livelier: anticipation and follow-through ×1.75, one more frame of
  overlap), `point_at_bird_c` (calmer: half the anticipation and follow-through, a longer drift), all from `point_at_bird.beats.json`
  with `make --variants 3`; 4.93–4.97 s.
- Checks: all three "ready to show" (notes only: arcs, the hand at about 6.4 m/s at life size as the arm comes up). The first sheet let
  the bird fly on behind the figure: the head tipped back so far that, from the side, the face disappeared behind the hair; the gaze now
  stays below about 65° of elevation, the bird passing high in front. The arm's drop was slowed to 0.85 s after the speed note found
  the hand at 6.8 m/s.
- Judgement: good: clear and readable, the head leading the arm. Honestly, variants made by amounts alone differ very little (B's arm
  settles with a small bounce, C is smoother); for Roger, two sheets with two readings (a quick point, a long follow) would be the more
  useful choice. The hand is the relaxed stand-in, so the pointing finger does not show until her step 2 hands arrive.
- Roger: not yet
- Media: [`point_at_bird-compare.gif`](../../../docs/specs/ui-mocks/actions/compose-examples/point_at_bird-compare.gif),
  [`point_at_bird-compare-sheet.png`](../../../docs/specs/ui-mocks/actions/compose-examples/point_at_bird-compare-sheet.png)

## 2026-10-30 · new action, style old · "老人慢慢坐到石头上，捶捶腿"

- Status: example
- Read as: a seated action chained after a sit: `sit_down` copied as `old_sit_pound_legs_in` (its `exit.next` is the action); the head
  bows to the near leg, a loose fist lifts off the knee and pounds the thigh three times (a hand target in the thigh's space sliding
  between a point above the thigh and the thigh, each strike a little different by `vary`), a sigh with the hand resting on the thigh,
  the hand back on the knee, then `sit_idle`. Style `old` on both clips: 1.4 times slower, ranges ×0.85, a moderate stoop, a short
  moving pause after each big move.
- Before: no clip; the library's young `sit_down` is shown beside it.
- Variants: `old_sit_pound_legs` and `old_sit_pound_legs_in` (`old_sit_pound_legs.beats.json`); the action is 6.87 s after the 2.83 s sit (the young sit is 1.83 s).
- Checks: lints 0 errors and 1 warning, `sit_idle`'s own (its far-hand target is at full reach; LIBRARY.md, "Notes for the next
  agent"); stats notes only (arcs); verdict "look closely" because of that warning. Three drafts on the way: a fist raised by keying the
  arm went forward like a reach rather than up; the look-down on the spine plus the stoop was too hunched for Roger's taste (the look is
  on the head only now); a hard `in` ease made each strike a velocity jump, so the strikes are soft pats, which suits an older person.
- Judgement: fair. The slow sit, the bowed head and the stoop read as older without looking furtive. The pounding reads when you watch
  for it, but at the picture's size it is small (about 17 cm of lift at life size) and can look like fidgeting; her step 2 fist will help
  most, a bigger lift a little.
- Roger: not yet
- Media: [`old_sit_pound_legs-compare.gif`](../../../docs/specs/ui-mocks/actions/compose-examples/old_sit_pound_legs-compare.gif),
  [`old_sit_pound_legs-compare-sheet.png`](../../../docs/specs/ui-mocks/actions/compose-examples/old_sit_pound_legs-compare-sheet.png)

## 2026-10-30 · new action, style happy · "开心地挥挥手打招呼"

- Status: example
- Read as: a gesture: the chin lifts and the chest opens as the near arm swings up to `wave_high` (open hand, drawn in front of the
  head), three waves of the forearm (a `repeat`, each flicking out in 0.17 s and coming back in 0.27 s, each a little different), the
  arm drops past rest and settles. Style `happy`: a little quicker and bigger, chin up, `eye: smile` (a copy of the open eye until her
  art arrives).
- Before: the library's hand-keyed `wave` (2.5 s).
- Variants: `happy_wave_hello` (`happy_wave_hello.beats.json`): 2.67 s, gesture track on the near arm with the chest at 0.5 and the head
  at 0.6, so it plays over the walk too.
- Checks: "ready to show" (notes only: arcs; the hand at about 6.7 m/s at life size on the raise, the library's wave 5.4). The checks
  found four problems on the way: with `wave_high` as it is plus the happy chin-up, the raised forearm covered the face for 42 frames
  (side view), so the wave is 16° lower; the happy style's snappier easing started each move at speed after a smooth stop (a velocity
  jump in `stats` and the lints), so `happy` and `lively` no longer use positive easing; the raise was 9.9 m/s, so it takes 0.6 s; and
  equal halves of each wave stayed even on the 30 fps grid whatever the jitter (asymmetry), so the flick out is quicker than the return
  and the compiler no longer winds up before each swing (anticipation only from a pause).
- Judgement: good, and close to the library's `wave`, which is the honest test of the compiler: one sentence lands near the hand-keyed
  clip (whose own `stats` has three asymmetry warnings for its even waves; this one has none). The library's hand is a little livelier;
  this one's chin-up reads happier.
- Roger: not yet
- Media: [`happy_wave_hello-compare.gif`](../../../docs/specs/ui-mocks/actions/compose-examples/happy_wave_hello-compare.gif),
  [`happy_wave_hello-compare-sheet.png`](../../../docs/specs/ui-mocks/actions/compose-examples/happy_wave_hello-compare-sheet.png)
