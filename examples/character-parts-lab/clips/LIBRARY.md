# Motion library

The figure's common actions and the key poses they pass through, so that an agent can pick, combine and tune them from Roger's
words. Roger's request of 30 October 2026: "储存一些通用动作与相对应的骨架动作" (store a set of common actions with their skeleton
motion). His taste for motion: natural before striking ("要自然传神"; [working-with-roger.md](../../../docs/working-with-roger.md),
"Product taste").

Status: **draft** (round 3, branch `claude/motion-library`, 30 October 2026; the five clips that move a foot from where it stands,
format version 3, round 4, branch `claude/feet-relative`). Everything here is in the parts lab; nothing plays in the
app yet. **When an action plays is Roger's open decision** ([handoff](../../../docs/handoffs/figure-animation.md), open question 2):
the uses below are suggestions.

| File | What |
| --- | --- |
| `clips/<name>.json` | The clips ([FORMAT.md](FORMAT.md); versions 1 to 3). |
| [`clips/poses.json`](poses.json) | The compiled pose library, format `longroad-poses` ([POSES.md](POSES.md)): every channel but `root`, solved as the action editor stores a pose. The editor's 「姿势库」 starts from it (import and export use the same format). |
| [`docs/specs/ui-mocks/actions/library.html`](../../../docs/specs/ui-mocks/actions/library.html) | Review page for Roger: each action in the app's picture, the list by kind, the poses drawn with her parts (Chinese). |
| `docs/specs/ui-mocks/actions/library/<name>.gif`, `<name>-sheet.png` | Per clip: a GIF from just before to just after the clip, and a contact sheet of ten frames over it. |

## Using it

- **Pick** by the 中文 column or by the suggested use. A clip's `title` is its Chinese name; its `note` lists the beats.
- **Combine.** Body clips (`track: body`) start from the stand: the player stops the walk on a foot plant first. Gesture clips
  (`track: gesture`, `entry.locomotion: any`: nod, shrug, wave, wipe_sweat, yawn, and the older scratch_head after a stop) play
  over whatever the body does: the walk, the stand, a body clip, or the seated loop `sit_idle`. Seated clips
  (`entry.posture: seated`) play over `sit_idle` and chain back to it (`exit.next`); `sit_down` and `stand_up` get in and out.
  Loops (`idle_breathe` whole, `hands_on_knees` inside) are held until the app calls `release()`.
- **Tune** in the action editor (`build/action-editor.html`, or the copy in `docs/specs/ui-mocks/actions/`): open the clip, move or
  retime keys, apply a pose from 「姿势库」 to a body part; export writes the same file. Timings below come from real-world
  references (a nod 0.3-0.5 s a dip, a wave about 2 Hz, a yawn 3-6 s, a breath 4-6 s) and were judged on contact sheets.
- **Check**: `node tools/clip_check.js && node tools/test_player.js` (the lints: planted feet, ground, reach, joint limits, kinks,
  seams); `python3 lab/build.py --actions` and `node tools/actions_review_media.js --library docs/specs/ui-mocks/actions/library.html
  docs/specs/ui-mocks/actions/library` for the page and the media.

## Clips

**The action pruning (14 November 2026,** [the research note](../../../docs/research/2026-11-14-action-pruning.md), sections 2, 5
and 10): Home's figure plays only actions that show the body's state, in a pack per age and energy (lane B's tables). The clips the
cut leaves out of every table are marked retired below; their files stay in `clips/` and in the app's bundle, since the Swift player's
goldens and tests and the DEBUG previews play them (moving them to a test-only library is a later cleanup). Six clips were added for
the packs, made from beat sheets kept in [`docs/specs/ui-mocks/actions/state-clips/`](../../../docs/specs/ui-mocks/actions/state-clips/)
(`bounce_toes`'s feet are added by `bounce_toes.feet.js` there: the compiler keys no foot roll); their measures are in
`Tests/FigureRigTests/StateClipsTests.swift`.

**Product v3's clips on the same line (17 November 2026,** the merge of `claude/product-v3` into the work branch): the rows below
take its re-keyed `look_around`, `shift_weight`, `read_glance_up`, `nod`, `seat_deep_breath` and the re-choreographed ground seat
(`sit_ground_down`, `sit_ground_up`) as it left them, and keep the pruning's status: `look_around` and `nod` stay retired (bundled,
in no table) and the packs play the other three with the new keys. No clip was re-keyed in the merge (the tuning log, 17 November).

Quality is an honest rating on the contact sheets (good: reads at a glance and moves naturally; fair: reads, but limited by the side
view or by stand-in art). Times are seconds into the clip. Mask "upper body" = hip, pelvis, chest, neck, head, both shoulders and arms.

| Clip | 中文 | Suggested use | Length | Track / mode / mask | Posture in → out | Quality | Status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `idle_breathe` | 站着呼吸 | Idle on Home | 6.4 s loop | body / override / upper body | stand → stand | good (subtle by design) | draft |
| `nod` | 点头 | A pick of Home's reading figure (14 November 2026, keyed afresh: the look-at's target dips twice, since the reading hold's look-at cancels a keyed head) | 1.6 s | gesture / additive (`reference: start`) / chest, and a look-at in the far hand's space | any | good over `read_ground_idle` | retired (14 November 2026, action pruning; keyed afresh the same day on `claude/product-v3`, still bundled for the goldens and the previews); was: draft |
| `shrug` | 耸肩 | Not enough data yet; "who knows" | 1.8 s | gesture / override / upper body (chest 0.6), no hip | any | fair (a side view hides the raised shoulders) | retired (14 November 2026, action pruning); was: Roger's pick (`shrug_soft_keys`, 4 November 2026) |
| `wave` | 挥手 | Greeting when the app opens | 3.0 s | gesture / override / near arm, chest 0.5, neck and head 0.6 | any | good | retired (14 November 2026, action pruning); was: Roger's pick (`wave_calm`, with `overlap: 1`, 4 November 2026) |
| `wipe_sweat` | 擦汗 | After a climb or a workout; a hot day | 3.1 s | gesture / override / far arm, chest 0.6, neck, head | any | good (the back of the far wrist across the brow, the elbow folded forward under it, since 15 November 2026: before, the arm went straight up over the head with the elbow turning over, a wave on the grown-up's long far arm) | Roger's pick (`wipe_sweat_calm_hands`, 10 November 2026; before it `wipe_sweat_slow_reach`, 4 November); its arm's path fixed 15 November 2026, not yet seen by Roger |
| `yawn` | 打哈欠 | Evening, time to sleep | 4.7 s | gesture / override / both arms, chest 0.8, neck, head | any | good (the far hand comes up elbow first and covers the mouth below the eyes, since 15 November 2026: before, it swung out at arm's length at shoulder height and covered the grown-up's eye) | Roger's pick (`yawn_calm_hands`, 10 November 2026); its arm's path fixed 15 November 2026, not yet seen by Roger |
| `look_up_sky` | 抬头看天 | Weather changes; a clear day | 3.8 s | body / override / upper body | stand → stand | good | retired (14 November 2026, action pruning); was: draft |
| `shade_eyes` | 手搭凉棚 | Looking ahead: the road, the week to come (the app icon's pose) | 4.3 s | body / override / upper body | stand → stand | fair (the hand is a stand-in) | retired (14 November 2026, action pruning); was: Roger's pick (`shade_eyes_calm_hands`, 10 November 2026) |
| `look_around` | 抬头远望 | A pick of Home's standing figure (14 November 2026, keyed afresh): a look up and away, the eyes first, then the head, the neck and the chest; hips and feet stay | 3.2 s | body / additive (`reference: start`) / chest, neck, head, shoulders, arms | stand → stand | good (picks_phase3.js) | retired (14 November 2026, action pruning; keyed afresh the same day on `claude/product-v3`, still bundled for the goldens and the previews); was: draft |
| `deep_breath` | 深呼吸 | The end of a focus session; calming down | 6.0 s | body / override / upper body | stand → stand | good | draft |
| `hands_on_knees` | 弯腰扶膝喘气 | After a steep climb or hard exercise | 4.5 s, inner loop 0.9-3.1 s | body / override / upper body | stand → stand | good (the near hand's knee target comes in over four frames: a 31 PSD px change of step, over the calm-hands limit) | draft; held in the goldens' cyclic-loop sequence and the lab; the packs play `hands_on_knees_once` |
| `hands_on_knees_once` | 弯腰扶膝喘两口气 | Home's recovering stand, drawn by weight with the brow wipe and the deep breath (the child, the no-level young figure and the grown-up; not the older man, whose near hand holds the cane) | 4.5 s | body / override / upper body; each palm a target in its thigh's space (`reach: hand`), sliding down to just above the knee and back up | stand → stand | good on the reference and the grown-up on all four slope tiers (the near palm on its knee, the feet planted, no elbow turned over, at most 12 PSD px change of step); the reference's far arm, drawn foreshortened, stops short of its knee, straight, behind the coat (the lint's "hand 1's target is at full reach") | new (15 November 2026, lane E3 of the action pruning), not yet seen by Roger |
| `cheer` | 欢呼 | Reaching the top; a goal met | 3.5 s | body / override / upper body | stand → stand | good | retired (14 November 2026, action pruning); was: Roger's pick (`cheer_calm`, 4 November 2026) |
| `crouch_tie_shoe` | 蹲下系鞋带 | Before setting off; rested enough | 5.6 s | body / override / upper body | stand → stand | fair (the squat's silhouette is heavy) | retired (14 November 2026, action pruning); was: draft |
| `pick_up` | 弯腰捡东西 | A small find: a little achievement of the day | 3.8 s | body / override / upper body | stand → stand | good (the object is not drawn) | retired (14 November 2026, action pruning); was: Roger's pick (`pick_up_slow_reach`, 4 November 2026) |
| `sit_look_around` | 坐着张望 | Now and then while sitting | 4.4 s | body / override / upper body | seated → seated, then `sit_idle` | fair | retired (14 November 2026, action pruning); was: draft |
| `shift_weight` | 换重心 | Idle on Home, in turn with `idle_breathe` | 5.0 s | body / additive (`reference: start`) / hip, pelvis, chest, neck, head, shoulders, arms; the front foot's roll, relative (14 November 2026, keyed afresh: the weight goes over the back leg, the front knee unlocks, the heel lifts) | stand → stand | good (picks_phase3.js) | in Release (the packs' standing tables, 14 November 2026), not yet seen by Roger |
| `kick_stone` | 踢石子 | Stopping on the way; idling | 2.7 s | body / override / upper body; the back foot (`footBack`, relative) | stand → stand | fair (reads as a kick; when the far foot kicks it is half hidden behind the near leg, and the stone is not drawn) | retired (14 November 2026, action pruning); was: Roger's pick (`kick_stone_soft_keys`, 4 November 2026) |
| `step_forward` | 上前一步 | Moving closer to look at something; called back | 2.2 s | body / override / root and upper body; `footBack` steps 0.8, `footFront` follows 0.2 | stand → stand (the stand 0.5 ahead, the other foot in front) | good | retired (14 November 2026, action pruning); was: draft |
| `step_back` | 退一步 | Making room; stepping back to take in the view; a small start | 2.4 s | body / override / root and upper body; `footFront` steps 0.8 back, `footBack` follows 0.2 | stand → stand (the stand 0.5 behind, the other foot in front) | good | retired (14 November 2026, action pruning); was: draft |
| `sit_stretch_legs` | 坐着伸腿 | Now and then while sitting; after a long walk | 4.6 s | body / override / upper body; both feet by stance, relative | seated → seated, then `sit_idle` | fair (the two legs end side by side and read as one; the hands only rest near the thighs) | retired (14 November 2026, action pruning); was: Roger's pick (`sit_stretch_legs_eye_half`, 4 November 2026) |
| `sit_down` → `sit_idle` → `stand_up` | 坐下 · 坐着歇一会儿 · 站起来 | Rest; short sleep | 1.4 s, 3.2 s loop, 1.4 s | body / override / upper body | stand → seated → seated → stand | round 1 prototype | retired (14 November 2026, action pruning); was: prototype |
| `sit_ground_down` → `sit_ground_idle` → `sit_ground_up` | 坐到地上 · 坐在地上歇一会儿 · 从地上站起来 | Home's resting posture (in Release since 9 November 2026: the hillside is the seat) | 3.8 s, 10 s cyclic loop, 2.55 s (re-choreographed 14 November 2026, [choreo sheets](choreo/)) | body / override / upper body; the hips a target on the ground at their own x, both feet by stance in ground space, the hands over the knees in the thighs' spaces (the near hand in ground space while sitting down and standing up: on the ground behind the hips, then beside the thigh to push) | stand → seated → seated → stand | good on all four slope tiers (contacts and transitions measured; [the notes](../../../docs/research/2026-11-09-sit-ground.md)) | in Release (resting) |
| `read_ground_idle` | 坐在地上看书 | Home's reading posture: the book (SceneRendering's) in the far hand | 1.3 s lead-in + 12 s cyclic loop | body / override / upper body; both hands targets in the chest's space | seated → seated, then `sit_ground_up` | good (the book is small: it is the drawn reading pose's) | in Release (reading) |
| `seat_look_up` | 坐着抬头看天 | A pick of Home's resting figure, seated on the ground: `look_up_sky`'s head, neck and chest alone | 3.7 s | gesture / additive (`reference: stand`) / chest, neck, head | any | good over the ground seat on all four slope tiers (the hips, the feet and the hands stay; no joint's step changes by more than 1 PSD px a frame) | retired (14 November 2026, action pruning); was: in Release (resting's table, 10 November 2026), not yet seen by Roger |
| `seat_look_around` | 坐着张望 | A pick of Home's resting figure: `look_around`'s head, neck and chest alone, without its rise onto the toes | 4.4 s | gesture / additive (`reference: stand`) / chest, neck, head | any | good over the ground seat (as above; 3 PSD px a frame at the most); a side view cannot turn the head, the looking is pitch and lean | retired (14 November 2026, action pruning); was: in Release (resting's table, 10 November 2026), not yet seen by Roger |
| `seat_deep_breath` | 坐着深呼吸 | A pick of Home's resting and reading figures: `deep_breath`'s head, neck and chest alone, without its arms | 6.0 s | gesture / additive (`reference: start`) / chest, neck, head, shoulders; both hands pinned in the world at 0.65 over the book (14 November 2026, keyed afresh: a small breath, 4.5 degrees and 0.04 of shoulder) | any | good over the ground seat and over the book | in Release (the packs' seated tables, 14 November 2026; before, resting's and reading's tables, 10 November 2026), not yet seen by Roger |
| `read_glance_up` | 看书时抬头看一眼 | A pick of Home's reading figure: the bowed head comes up to level, looks out over the book and goes back to the page | 3.4 s | gesture / additive (`reference: start`) / chest, and a second look-at in chest space weighed in and out (14 November 2026, keyed afresh: the eyes lift first, the head follows, the chest after) | any | good over `read_ground_idle` (the book stays where the far hand holds it) | in Release (the packs' reading tables, 14 November 2026; before, reading's table, 10 November 2026), not yet seen by Roger |
| `scratch_head` | 挠头 | Puzzled: odd data | 3.2 s | gesture / override / chest, neck, head, far arm | stand | the far hand on the crown, its arm behind the head (31 October 2026: the near arm read as a reversed joint) | retired (14 November 2026, action pruning); was: Roger's pick (`scratch_head_calm_hands`, 10 November 2026; before it `scratch_head_calm`, 4 November) |
| `stretch` | 伸懒腰 | Morning; after sitting long | 3.6 s | body / override / upper body | stand | round 1 prototype | Roger's pick (`stretch_calm_hands`, 10 November 2026; before it `stretch_calm`, 4 November; Release's focus-end stretch is the frozen version 1) |
| `hand_on_back` | 扶腰 | The grown-up's (middle) standing pick and his tired stop: a working-age back that has been on its feet | 3.7 s | gesture / override / near arm, chest 0.5, neck and head 0.6; the palm a target in the pelvis's space | any | fair (reads as a hand on the lower back; a side view cannot foreshorten the arm, so the elbow sticks out behind at the shoulder blades, half under his scarf, and the arch is small) | new (14 November 2026, action pruning), not yet seen by Roger |
| `shoulder_roll` | 活动肩颈 | The grown-up's fine standing pick: stiffness | 6.1 s | gesture / override / both shoulders and arms (held as the stand's), chest 0.5, neck, head | any | fair (the neck stretch, chin to chest and up, reads at a glance; the shoulder roll shows only as the arms rising and swinging back a little: a side view has no depth for a roll) | new (14 November 2026, action pruning), not yet seen by Roger |
| `cane_rest` | 拄拐歇一下 | The older man's (old) standing pick and his pause on the walk: leaning on his cane | 4.8 s (5.6 s at his tempo) | body / override / upper body; the far hand a target in root space on the cane's shaft | stand → stand | good on the older man (the tip planted, the far hand on the shaft on all four slope tiers; the lean is small on a body already stooped); written for him: on the reference the far arm cannot reach | new (14 November 2026, action pruning), not yet seen by Roger |
| `bounce_toes` | 踮脚弹两下 | The child day's fine standing pick: energy to spare (replaces `kick_stone`) | 2.5 s | body / override / upper body; both feet by side, roll only (the toes stay) | stand → stand | good (two light rises onto the balls of the feet, the weight over them, the arms giving forward) | new (14 November 2026, action pruning), not yet seen by Roger |
| `seat_yawn` | 坐着打哈欠 | Resting and reading on the ground seat, tired | 6.3 s | gesture / override / near arm (held as the ground seat's), chest 0.5, neck, head; the near hand a target in the head's space | any (made for the ground seat) | good over the ground seat on all four slope tiers and the three bodies (the hips, the feet and the far hand stay; no elbow turns over; no joint's step changes by more than about 7 PSD px a frame; the grown-up's resting seat on 5°, 11° and 18°, whose own loop turned his elbows over until his hands on the knees learnt to rest further down the shin, 14 November 2026); on every body the hand lands under its own mouth since 15 November 2026 (the head's space follows each face, `FACE_MAP`; on the older man, whose face is painted turned down, it covered more of the face), and the seam check finds no tear on 18° any more (the arm's bow faded as it folds; it tore the reference's near arm 153 px as the hand went back to the knee) | new (14 November 2026, action pruning), not yet seen by Roger |
| `seat_doze` | 坐着打盹 | Resting on the ground seat, drained (never over the person's own reading) | 7.2 s | gesture / additive (`reference: stand`) / chest, neck, head | any | good (as `seat_yawn`'s measures; the head's drop is clear large and modest at Home's size, where the seat's own gaze up can meet it) | new (14 November 2026, action pruning), not yet seen by Roger |

### Skeleton motion

On 4 November 2026 Roger took the smoothness round's variants of nine clips (`wipe_sweat`, `pick_up`, `kick_stone`, `shrug`,
`sit_stretch_legs`, `cheer`, `wave`, `scratch_head`, `stretch`; [TUNING-LOG.md](TUNING-LOG.md), 2026-11-01): their fastest
stretches are a few frames longer, so the times below are the earlier clips' (frozen as
`docs/specs/ui-mocks/actions/tuning-examples/sources/<clip>.before-2026-11-04.json`); each file's `note` gives the new timing.
The key poses and their order are unchanged. On 10 November 2026 Roger took the calm hands of five of Home's picks (`shade_eyes`,
`wipe_sweat`, `yawn`, `stretch`, `scratch_head`; [TUNING-LOG.md](TUNING-LOG.md), 2026-11-10): the stretches where a joint's step
changed by more than 20 PSD px from one 30 fps frame to the next are a few frames longer (0.1 to 0.53 s in all), so their times
below are later by up to that much (the clips before it: `sources/<clip>.before-2026-11-10.json`).

The key poses (names from [`poses.json`](poses.json)) each clip passes through, and when. "Leads" and "behind" are the overlap
between parts; "past" is an overshoot that settles.

- **`idle_breathe`**: 0 `stand` → 2.1 `stand_relaxed` (weight back on the heels, shoulders let down; the pelvis leads, the chest 6
  frames and the head 16 frames behind; the arms trail) → 3.8 centre → 5.0 towards `stand_alert` (weight forward, chin up 3°) → 6.4
  `stand`. The channels share their slope across the seam, so the loop never stops dead. The player adds the breath and the blinks.
- **`nod`**: 0.1 chin up (anticipation) → 0.3 `nod_down` (the neck leads the head by a frame) → 0.5 up a little past level → 0.73 a
  second, smaller nod → 0.93 up → 1.2 rest. Additive, so it nods on top of the walk's own head motion.
- **`shrug`**: 0.13 a small dip → 0.4 `shrug` (shoulders up 0.12, elbows tucked back, forearms out palms up, chin tucked; a touch
  past at 0.5) → 0.9 moving hold → 1.1 everything drops past rest → 1.5 rest. The far side a frame or two behind.
- **`wave`**: 0.13 the arm draws back → 0.45 `wave_high` on an arc (the forearm lagging; open hand) → 0.57-1.73 three waves of the
  forearm (13° ↔ 46°, 0.47 s each), the upper arm giving 5° and the hand trailing two frames → 2.23 the arm drops past rest → 2.5 rest.
- **`wipe_sweat`**: 0.2 the head dips → 0.6 the forearm up in front of the chest, the elbow low → 1.17 `wipe_brow` (contact: the
  back of the wrist on the front of the brow, the elbow forward under it, the hand turned back over the forehead) → 1.53 the wrist
  back along the brow, the head pressing into it → 1.77 flick forward as the chin comes up → 2.0-2.7 the upper arm lowers with the
  elbow still bent, then the forearm drops, the shoulders drop ("phew") → 3.0 rest. (Until 15 November 2026 the elbow went up over
  the head and folded back.)
- **`yawn`**: 0-0.7 a slow breath in, the head tipping back, eyes heavy → 0.83-1.25 the far forearm comes up close to the chest, the
  upper arm following → 1.5 `yawn_peak` (the far palm over the mouth, the fingers tilted forward under the eyes, eyes closed) →
  1.5-2.8 the peak with a small tremble, the near wrist bent back in a stretch → 3.0-3.6 the hand comes down, the elbow still bent
  until the forearm drops, the head sinks past level → 3.5-3.9 a slow drowsy blink → 4.4 rest.
- **`look_up_sky`**: 0.2 a small dip (something caught the eye) → 1.0 `look_up_sky` (the head first, the neck, chest and weight on the
  heels 2-6 frames behind; a little past and back at 1.27) → 1.3-2.7 moving hold, the head drifting as if following a cloud, a squint
  at 1.73-2.13 → 3.1 the head leads the way down → 3.37 a dip just past level → 3.8 `stand`.
- **`shade_eyes`**: 0.2 the chin lifts → 0.37 the far arm swings up past the head → 0.63 `shade_eyes` (contact: the elbow up behind
  the head, the flat hand over the brow, drawn in front; weight forward) → 1.2 up on the balls of the feet → to 2.8 a moving hold,
  the head scanning slowly, a squint at 1.6-2.33 → 3.17 the hand drops on an arc → 3.47 the arm past rest, heels down → 3.8 `stand`.
- **`look_around`**: 0.4 peer ahead with the neck forward → 1.0-1.33 up on the toes, scanning from far to near → 1.87 `look_down`
  (heels down) → 2.27 `look_back` (the near shoulder forward, the far one back, chest and chin lifted), held to 2.93 → 3.47 front
  again → 3.73 a small nod → 4.6 `stand`.
- **`deep_breath`**: 0.33 a little breath out → 2.5 `deep_breath_in` (chest up and open, shoulders up and back, chin up, arms a
  touch open, eyes closed from 1.3) → 2.6-3.27 a moving hold → 5.1 a long breath out that sinks a little past rest (chest forward
  2.6°, head down 3°), eyes open at 4.5 → 6.0 `stand`.
- **`hands_on_knees`**: 0.13 a small rise → 0.73 `hands_on_knees` (contact: hips back and down, the pelvis tipping, the chest two
  frames behind, the head coming up to look ahead) → 0.9-3.1 the loop: two heavy breaths (a 0.2 s lift of the chest and shoulders,
  a 0.5 s sag), held while the app wants → 3.3 push off the knee → 3.93 upright, a little past → 4.5 `stand`.
- **`hands_on_knees_once`** (15 November 2026; the packs' recovering pick; written from `hands_on_knees` by
  [`state-clips/hands_on_knees_once.build.js`](../../../docs/specs/ui-mocks/actions/state-clips/hands_on_knees_once.build.js)):
  `hands_on_knees` played once, with calm hands. 0.13 a
  smaller rise (half the loop clip's) → 0.2-0.8 the bend, while each palm slides down the front of its thigh to just above the knee
  (thigh space (0.12, 0.85), `reach: hand`; the weight rising over the slide, 0.2-0.53 s; the far hand two frames behind) → 0.9-3.1
  two heavy breaths, the eyes half → 3.2-3.9 push off: the hips lead up as the palms slide back up the thighs (to (0.14, 0.38)) and
  let go by 4.0 → 3.93 upright, a hair past → 4.5 `stand`. The arms are keyed where the targets hold them on the reference (solved
  at full weight), so on the grown-up and on a slope the targets only correct a little; the forearms keep 8° of bend. Why not the
  loop clip: its near hand's target came in over four frames (0.6-0.73 s) from where the arm's keys had swung the hand, straight
  out in front, about 100 PSD px from the knee: the near elbow's step changed by 31 PSD px in one frame (48 on the grown-up).
- **`cheer`**: 0.27 the knees dip and both arms swing back → 0.5 `cheer` (onto the toes, fists up; the near arm up and forward, the
  far arm straight up two frames later) → 0.73-1.33 two pumps with a bounce on the toes → 1.77 the arms down past rest, the heels
  land with a small give → 2.9 `stand`.
- **`crouch_tie_shoe`**: 0.2 `look_down` → 1.0 `squat_tie` (contact at 1.03: hips back and down, the chest over the knees, the near
  hand at the front shoe, the far hand holding) → 1.07-2.7 two loops of the lace → 2.87-3.13 a tug, hands apart → 3.4 a pat → 3.6-4.6
  stand up, the hips first, the chest late and a little past upright → 5.07 a glance down at the shoe → 5.6 `stand`.
- **`pick_up`**: 0.2 `look_down` → 0.93 `reach_ground` (contact; `hand_near: hold`) → 1.27 the hand rises with the body → 1.93-2.8
  a look at the find (the hand at the chest, the head bowed over it, a small turn of the hand) → 3.07 into the front pocket → 3.8
  `stand`.
- **`sit_look_around`**: from `sit_idle` → 0.47 peer ahead → 1.0 `sit_look_up` → 1.8 `sit_look_down` → 2.3-2.8 a glance back (the
  shoulders' twist) → 3.3-3.7 front → 4.4 `sit_idle`'s first frame (it chains there).
- **`shift_weight`** (additive over the stand, so the stand's sway and breath go on underneath): 0.2 a small lean back → 1.27 the
  weight over the front foot (hip 0.07 forward, the pelvis leading, the chest and arms a few frames behind), the back heel peeling 11°
  → to 2.6 a moving hold → 3.13 the heel down, 3.67 the weight over the back foot (hip 0.055 back, a slightly softer stance), the front
  toes lifting 4.5° → to 4.6 a moving hold → 5.4 the middle. The head keeps the gaze level throughout.
- **`kick_stone`** (`footBack`, relative): 0.3 the eyes find the stone (`look_down`-like), the weight onto the front foot → 0.47 the
  back heel peels → 0.7 the wind-up: the foot lifts 0.2 behind, the knee bent, the arms drawing back → 0.8 a quick low flick past the
  standing foot (contact at 0.8 s) → 0.9-1.03 the follow-through, the toes up, the pelvis leaning back, the arms balancing → 1.5 the
  foot swings back and is set down where it stood → to 2.6 the head follows the stone away, the body settles.
- **`step_forward`** (`footBack` steps 0.8, `footFront` follows 0.2, the root 0.5): 0.3 the weight leans onto the front foot as the
  back heel peels (roll −22°) → 0.77 the foot swings through low and lands on its heel → 0.93 flat as the body comes over it, the
  knees giving a little, the arms swinging against the step → 1.2 the foot behind follows up a short way into the stand → to 2.2 the
  chest settles a little after the hips. The stand ends 0.5 ahead with the stepped foot in front.
- **`step_back`** (`footFront` steps 0.8 back, `footBack` follows 0.2, the root 0.5 back): 0.3 the chest and chin draw back, the
  weight onto the back foot → 0.83 the front foot lifts, reaches back past the other and lands on its ball → 1.03 the heel lowers as
  the body follows, the arms swinging a little forward → 1.5 the foot now in front shuffles back a short way → to 2.4 a settling sway,
  the head coming up to look ahead. The stand ends 0.5 behind with the other foot in front.
- **`sit_stretch_legs`** (both feet by stance, relative; over and back to `sit_idle`): 0.4 a small gather (the chest forward, the eyes
  on the feet) → 1.1 the feet lift a little and slide out until the legs are nearly straight (the back foot 0.3 further, so they end
  side by side), heels down, while the body leans back and the hands slide along the thighs (`sit_legs_out`-like) → 1.5-2.0 the
  ankles flex, toes pulled back, with a small tremble, the eyes closed and a sigh in the shoulders → 3.4 the feet lift and come back
  to where they were as the body comes forward → 4.6 `sit_idle`'s first frame (it chains there).
- **`sit_ground_down`** (9 November 2026; re-choreographed 14 November 2026 from `choreo/sit_ground_down.choreo.json`, which holds
  the beats and every key: `node tools/choreo.js choreo/sit_ground_down.choreo.json --out sit_ground_down.json`; no seat: the ground
  is the seat, so it sits on any slope; Roger: the pose cuts through the model, the action is far too stiff). The clip starts as
  soon as the stride has stopped on a planted foot, and holds the beat in itself: 0-0.5 the weight arrives (the hips dip 0.05 and
  recover, the near arm swings on a few frames after them, the far arm later still) → 0.3-0.95 the head goes down to the ground
  beside the feet (the anticipation: it says what comes), a breath out drops the shoulders, the back foot steps up beside the front
  one → 0.95-1.15 a small lean, the arms a little back → 1.15-2.0 the knees give and the hips go back and down together while the
  chest leans forward only as far as balance needs (pelvis 20 + chest 13 = 33 degrees over the vertical at the deepest, the old one
  45: the spine curves, the head is held back up so the face reads), the arms forward for balance, the far hand coming to the far
  knee → 2.0-2.6 the near arm swings back and down (the arm only reaches the ground once the hips are within about 0.4 of it, so the
  hand lands here, 0.3 s before the hips do, and takes weight while they sink) and the hips go down onto the ground (the hip 0.31
  units above it at its own x: the hip target is in ground space) → 2.6 the hips land with a give (the chest folds 3 degrees and
  recovers), 2.85 the head nods a beat later, the feet slide out on a small lift into the knees-up seat (front 0.40, back 0.30
  ahead of where the stand's root was) → 3.0-3.7 the back leans to its resting line, the near hand leaves the ground for its knee
  (ground space, so it is there before the rest fades in), the far hand reaches its own 0.3 s later (never together), one deeper
  breath with the eyes half closing and opening: `sit_ground_idle`'s first frame. The far hand never touches the ground (it carries
  the book when the figure sits down to read). The near hand's angle on the ground is in its channel, not a `rot` on its target
  (see the override chain below). Old (frozen as `docs/specs/ui-mocks/actions/tuning-examples/sources/sit_ground_down.before-2026-11-14.json`):
  3.3 s after a dead beat of 0.8 s, the hips landing at 2.6 s.
- **`sit_ground_idle`** (a cyclic 10 s loop; the hips, feet and hands as targets; the wrists over the knees and the hands hanging
  in front of them, thigh space (−0.10, 1.15) and (−0.15, 1.16): on top of the knees the arms folded up behind the back on 18°,
  where the knees rise towards the shoulders): 0-2.5 the gaze drifts out and up to the sky
  (`sit_ground_lean_back`'s head without the lean) while the back eases a little back → 2.5-5 a deeper breath in the shoulders, the
  head tilting → 5-7.4 the near hand slides a little along its knee and back, the head comes down → 6.5-9 the back leans in over the
  knees, the gaze at the ground ahead → 10 the first frame. Every channel is mid-move at the seam, so the loop never stops. Its
  arms' channels are keyed where its hand targets hold them, so a crossfade into or out of it mixes the same arms under the targets.
- **`read_ground_idle`** (over `sit_ground_idle`, which the posture program plays first for 1.5 s; an inner cyclic loop
  1.33-13.33 s): 0-1.33 the far hand brings the book up from the far knee to the front of the chest over the knees (its fade in is
  1.2 s, so the seat's far-hand target hands over smoothly), the back rounds a little and the head bows over it → the loop: the head
  tilts slowly at uneven times, the near hand rises from its rest under the book and turns a page at 2.7 s (to the lower corner, a
  sweep up the page, back) and a lighter one at 11.5 s, the book sinks a little at 7.5 s and is lifted again. Both hands are in the
  chest's space, so the book and the page turn sit the same against the body on every slope (the knees come up towards them on an
  upward slope; in the near thigh's space, the page turn missed the book on 18°). The book's angle comes from the far hand's own
  channel (no `rot` on its target), so `sit_ground_up` takes the far hand over without a jump.
- **`sit_ground_up`** (both hands start where the seat holds them, at weight 1; re-choreographed 14 November 2026 from
  `choreo/sit_ground_up.choreo.json`; Roger: far too stiff, the old rise took 5 to 6 s to the first step): 0-0.4 look ahead (the
  head comes up, the gaze goes to the path, a breath in lifts the shoulders) → 0.18-0.84 the feet draw back under the knees (the
  anticipation), the near hand goes down to the ground beside the hip and takes the weight early (a ground-space target, the palm
  turned forward; on the ground at 0.62 s, 0.5 s before the hips leave), the chest leans and the hips rock forward (32 degrees over
  the vertical at the most; the old rise leaned 45), the far hand lets go of its knee a little after the near one has gone down
  → 0.88-1.1 the load (the hips sink a hair) → 1.1-1.85 the push: the hips rise first, the pelvis comes up and the chest follows
  0.1 s later, the head last; the near hand lifts as the legs straighten (the shoulder is out of the arm's reach by then) and swings
  forward, the far arm hangs forward for balance and settles after it; the back foot steps back to the stand's place (front 0.08,
  back 0.22 behind the hip) as the legs straighten → 1.85-2.55 the balance: the hips pass the stand's height by a hair and settle,
  the head lifts and sways, the arms hang on after the body; the stand (and the first step, after `FigureActionStage.stepOffBeat`
  of 0.25 s) takes over with its feet where they are. 2.55 s (was 3.3 s, then a dead beat of 0.8 s before the step: seat to the
  walk about 4.2 s on the gentle slope for the child, was 5.3 s). (Kept on the knees through the lean, the hands folded the arms
  with the elbows up behind the back, the far sleeve's hidden top showing over the coat; on 18° the near arm folded too.) The old
  rise is frozen as `docs/specs/ui-mocks/actions/tuning-examples/sources/sit_ground_up.before-2026-11-14.json`.
- **`sit_down` / `sit_idle` / `stand_up`, `scratch_head`, `stretch`** (round 1): `sit` is `sit_idle` at 0.4 s, `hand_head` is
  `scratch_head` at 1.0 s, `arms_up` is `stretch` at 1.4 s; their beats are in each file's `note` and in the
  [lab README](../README.md#actions-28-october-2026).
- **The seated picks** (`seat_look_up`, `seat_look_around`, `seat_deep_breath`, `read_glance_up`; 10 November 2026): additive
  gestures of the chest, the neck and the head alone, composed from beat sheets (`docs/specs/ui-mocks/actions/seated-picks/`), so a
  seat that holds the hips, the feet and the hands by targets keeps them. `seat_look_up`: up by 1.07 s (the head 17° back, the
  neck 10°, the chest 4.6°), a drift with a squint, then the eyes up, down from 2.5 s. `seat_look_around`: peer ahead 0.45 → scan
  far with the chin up 1.2 → down at the path 1.95 → up and back 2.65 → settle. `seat_deep_breath`: a little breath out 0.35 →
  a long breath in to 2.5 (the eyes half closed, then closed) → a drift at the top → a long breath out to 5.2, a little past
  rest, the eyes opening → settle. `read_glance_up`: up by 0.77 s (the head 22° up from the page), the gaze shifting twice, back
  down from 2.07 s. A standing clip of the whole body (`look_up_sky`, `look_around`, `deep_breath`) stands a seated figure up, and
  `yawn` over the seat takes the far hand off its knee in a few frames (33 PSD px between frames): none of them is a seated pick.

- **The action pruning's clips** (14 November 2026; the beat sheets in `docs/specs/ui-mocks/actions/state-clips/`; the older man plays
  his clips at 1.15 times their time):
  - **`hand_on_back`**: 0.35 the near arm's swing gives a little → 0.83 the arm swings back on an arc and the open palm lands on the
    lower back (a target in the pelvis's space, (-0.42, -0.06) on the reference: just above the hip at the back; its weight rises over
    the reach) → 0.9-1.65 the chest arches back about 6° on a slow breath in, the head a little up, the eyes half closed at the top,
    held to 1.9 → 2.6 back past upright on the breath out, the shoulders let down → 2.7-3.25 the hand comes off and the arm swings down past rest →
    3.7 settled. Held lower than the beat sheet's first draft (a lumbar target put the grown-up's long arm 74° back at the shoulder).
  - **`shoulder_roll`**: 1.1 the chin drops slowly towards the chest (neck 12°, head 10°), the eyes half → held 0.45 → 2.45 the head
    comes up as both shoulders rise and come forward (0.11 and 0.05 units) → 3.07 back with the chest opening 4.5° → 3.87 down past
    rest on a breath out → 4.55-5.27 a smaller second roll of the shoulders alone → 6.1 rest. The far shoulder three frames behind.
  - **`cane_rest`**: 0.5 the far arm starts forward and the weight eases onto the cane → 1.17 the far hand on the cane's shaft just
    under the handle (a target in root space at the older man's grip over his legs' scale), the hips a little forward and down, the
    back rounding onto the cane on a breath out, the eyes half → 2.1 a slow breath in → 3.05 out, held to 3.25 → 4.0 he straightens and the far hand
    goes back → 4.8 the stand. The cane's tip never moves (his near arm is the cane's whatever the clip does: `RigSkeleton.holdArm`).
  - **`bounce_toes`**: 0.27 the weight shifts forward over the balls of the feet with a small dip → 0.57 up onto the toes (the heels
    peel, roll -18°; the hips 0.09 up; the chin up, the arms forward a little) → held 0.1 → 0.93 down with a small give (the weight kept
    forward) → 1.23 a second, smaller rise (-13°) → 1.47 the heels down → 2.5 the stand. The far foot a frame behind the near.
  - **`seat_yawn`** (over the ground seat; its near arm keyed as the seat keys it, so the seat's knee target and the clip's mouth target
    turn the same arm): 0.85 a slow breath in, the head tipping back, the eyes half → 2.07 the near hand has come up over 1.2 s (its
    target's weight rising over the whole reach, on an arc) to cover the mouth (head space (0.43, -0.12), drawn in front of the face),
    the eyes closed, a small tremble → 3.35 the yawn ends behind the hand → 4.55 the hand back on its knee over 1.2 s, the head sinking
    a little past level → 4.9-5.25 a slow drowsy blink → 6.3 the seat's own.
  - **`seat_doze`** (additive over the ground seat): 0.6 the eyes half → 1.8-3.3 the head sinks forward, slowly and then faster (the
    neck 16°, the head 24°, the chest 5° at the bottom), the eyes closed → 3.63 the catch: the head comes up to a little past level in
    a third of a second, the head first and the chest three frames behind, the eyes open → 4.0-4.3 a blink as it settles back a little
    → 5.0-5.7 a slower second blink → 7.2 the seat's own.

### Art the library is waiting for

The clips use the rig v2 stand-ins ([`art/standins/`](../art/standins/), cut from her own pixels); her step 2 parts replace them
with no change to the clips. Since round 6 (31 October 2026) some are interim pieces derived from her paint by
[`tools/art_fill.py`](../tools/art_fill.py) (warps and masks of her pixels, no generative model; each listed with its method and
rating in `art/standins/parts.json`; before and after: [`docs/specs/ui-mocks/art-fill/`](../../../docs/specs/ui-mocks/art-fill/index.html)).
By clip:

- **Hands**: interim, derived from her hands: `hand_near.open` (wave, stretch), `hand_near.fist` and `hand_far.fist` (cheer),
  `hand_near.hold` (pick_up), `hand_near.scratch` (scratch_head) and `hand_far.scratch` (scratch_head_far_hand). Still copies of the
  relaxed hand, for her: `hand_near.palm_up` (shrug: a mirrored hand did not read as a palm turned up) and `hand_far.open`
  (shade_eyes, stretch, yawn: her drawn far hand is already flat and reads over the brow; opened, it read as a claw). The flat far
  hand over the brow matters most: it is the app icon's pose.
- **Eyes and mouth**: `eye.closed` and `eye.half` (yawn, deep_breath, look_up_sky, shade_eyes, hands_on_knees, look_around, the
  blinks) are lid stand-ins; interim: `eye.smile` (cheer, pick_up; her closed-eye stroke raised and bowed), `eye.up` (look_up_sky;
  the black of her eye raised 5 px, subtle) and `mouth.yawn` (an open O from her mouth stroke, hidden by the hand anyway).
- **Joint ends** (every bend): interim joint fills, her limbs with their covered ends continued to the spec's lengths past the pivot
  and no outline there (thigh tops, shin tops and sock ends, the near upper arm's both ends, the far upper arm's shoulder end and its
  elbow end stretched, the far forearm's elbow end, both ends of the neck). The wrists are not filled: her cuffs cover 9 and 19 px,
  so a longer hand end showed beside the cuff when the wrist bends. Left at deep knee and elbow bends: a small fold on the inside
  of the bend, from the skinning (`lab/rig.js`), not the art.
- **The shoulder cap and the chest over the pelvis** (every raised arm and every bend): stand-ins (the cap's faint inner line lifted
  in round 6); the far sleeve shows as a rounded shape behind the head when the far or near arm is raised with the elbow back
  (shade_eyes, wipe_sweat).
- **Props**: a pebble or a flower for `pick_up` (a `cup`/`book`-like prop slot); a stone or bench for the seated clips (the grey
  stone is a placeholder).
- **A three-quarter head** for `look_around`, `look_back`, `sit_look_around` and a head shake.

## Poses

133 poses in [`poses.json`](poses.json), compiled from the family files in [`pose-recipes/`](pose-recipes/) by
`node tools/pose.js compile`; the families, the recipe format, the coverage table and the sheets are in [POSES.md](POSES.md). The
names the clips above pass through are unchanged (28 captured exactly; `stand`, `arms_up`, `cheer`, `wipe_brow`, `reach_ground`,
`squat_tie` and `crouch` were rebuilt from recipes because they failed the pose checks).

## When the clips play

The app's tables (lane B of the action pruning, `Sources/FigureRig`) decide; the per-age and per-energy packs and their reasons are in
[the action pruning note](../../../docs/research/2026-11-14-action-pruning.md), section 10. The director's table here
([`states.json`](states.json), the app's DEBUG tour) still names retired clips until it is moved to the new vocabulary.

## Not in this round

- **`shake_head` (摇头)**: a side view cannot show a turn of the head about the vertical; it waits for a three-quarter head.
- **`kick_stone` (踢石子), `sit_stretch_legs` (坐着伸腿)**: dropped in round 3 because a clip could not move a foot from where
  the stand put it (either foot can be in front, and foot targets were absolute, so a target ramping in pulled the foot across).
  **Done in round 4** with format version 3 ([FORMAT.md](FORMAT.md#feet-by-stance-and-relative-foot-targets-v3)): feet named by
  stance (`footFront`, `footBack`) and foot targets `relative` to the captured contact; the same change made `step_forward`,
  `step_back` and `shift_weight` possible. (The pose `ground_hug_knees` and the thigh limit: POSES.md, "Notes on rig.js".)

## Notes for the next agent

- Version 3 clips (`kick_stone`, `step_forward`, `step_back`, `shift_weight`, `sit_stretch_legs`) open and export in the editor, but
  the editor does not author stance names or relative targets yet: its IK handles show a relative target's offsets as positions, and
  its effector panel lists `foot0`/`foot1` only. Edit them as JSON (or with `tools/motion.js`), and check them with `clip_check.js`.
- A step must end with the feet where the stand holds them (0.08 ahead of the hip and 0.22 behind, 0.30 apart) and the root moved to
  match ([FORMAT.md](FORMAT.md#feet-by-stance-and-relative-foot-targets-v3)); otherwise the feet glide during the fade out, which
  `clip_check.js` fails ("slides along the ground").

- The editor's writer (`clipJSON` in `lab/editor.html`) does not list the version 2 top-level keys `pins` and `springs`, so a clip
  using them loses them when exported from the editor. No clip uses them now.
- `sit_idle`'s far-hand target is out of reach (its own lint warning), and a seated clip crossfading from it inherits the warning for
  its fade (`sit_look_around`).
- `tools/clip_check.js` plays a seated clip that nothing chains into over the seated loop (`sit_down` → `sit_idle` → the clip), as
  the app would; `tools/actions_review_media.js --library` and the library page do the same.
- Two sit chains (9 November 2026, `SEAT_CHAINS` in `tools/clip_check.js`, `FigureActionStage.seatChain(of:)` in Swift): a seated
  clip whose stage has a seat sits on the stone (`sit_down`, `sit_idle`, `stand_up`); one without sits on the ground
  (`sit_ground_down`, `sit_ground_idle`, `sit_ground_up`). The lints, `motion.js stats`, `preview`, `audit --transitions` and `smooth`
  play a seated clip after its own chain.
- A chain of override clips keeps the old clip's IK targets at full weight until the new clip has faded in, then drops them: every
  hand or foot a clip holds by a target at its end must be held by a target (any space) at weight 1 from the start of the clip that
  follows it, or the limb jumps when the old clip leaves the track. The new clip's target may be elsewhere and in another space:
  at weight 1 it carries the limb over while the clip fades in (`sit_ground_up`'s near hand starts where the seat holds it and goes
  to the ground; `read_ground_idle` fades in over 1.2 s, its hands moving from the knees to the book). A hand target's `rot` also
  counts: it leaves with its clip, and the clip after it reads the hand's angle to the forearm from the pose, so keep a hand's
  angle in its channel when the next clip's target on it has no `rot` (with a `rot` on `sit_ground_down`'s near hand, the fingers
  jumped 5 px as the rest took over). And key the arm's channels under a hand target (where the target holds
  the arm): while a clip fades in, its target pulls at part weight on the mix of both clips' channels, and an unkeyed arm there is
  the stand's hanging one, which drags the hand off its path (the near hand dipped about 80 px as `sit_ground_idle` faded in).
