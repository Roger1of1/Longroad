# Prompt to motion: making and changing the figure's actions from words

For agents. Roger (the owner) does not drag keys in the action editor: he says one sentence in Chinese and an agent makes the action,
looks at it, measures it, shows him variants and records the result. Two requests set this up:

- 30 October 2026, round 3: "继续做播放器，我需要那个调试根据我的prompt而非我自己来。储存一些通用动作与相对应的骨架动作" (tune actions from
  his words; store common actions and their skeleton motion). Kit on `claude/motion-prompt`.
- 30 October 2026, round 4: "把平台搭建好确保以后我给你不同年龄，姿态的画你都能套入到骨架并生成相应的姿势，姿势准备齐全，我一句话你就能操作那个平台
  生成" (build the platform so that any drawing of a new age or pose fits the skeleton, the poses are complete, and one sentence makes
  the action). This lane (`claude/motion-compose`) added new actions from a sentence (beat sheets → `compose`), ages and moods
  (`style`), the one command `make`, and side-view checks; the pose and character lanes of round 4 added the tools flows (d) to (f) use (merged 30 October).

The step-by-step skill is [`.claude/skills/figure-motion/SKILL.md`](../../.claude/skills/figure-motion/SKILL.md); this file is the
reference behind it: the flows, the formats, the vocabulary, the checks. The clip format is
[`clips/FORMAT.md`](../../examples/character-parts-lab/clips/FORMAT.md); the library of actions and poses is
[`clips/LIBRARY.md`](../../examples/character-parts-lab/clips/LIBRARY.md); the animation work as a whole is
[figure-animation.md](figure-animation.md); Roger's taste is in [working-with-roger.md](../working-with-roger.md) ("要自然传神": natural
before striking; no hunched or furtive look; joints bend rather than swing; variants side by side with a recommendation).

## The flows

All commands run in `examples/character-parts-lab/`. Node 22 with Playwright, Chromium and ffmpeg are in the cloud sessions; for Python
with Pillow use `/usr/bin/python3`. "Show Roger" always means: the GIF in the side panel (not a download), one plain Chinese line per
variant, a recommendation, one question.

| Roger says, for example | Flow | The main command |
| --- | --- | --- |
| 坐下再慢一点，手扶一下膝盖 · 挠头太机械了 · 伸懒腰幅度大一点 | (a) tune an existing action | `node tools/motion.js tune` / `apply` |
| 抬头看到一只鸟飞过，用手指着它 · 做一个喝水的动作 | (b) a new action from one sentence | `node tools/motion.js make <beats.json>` |
| 老人版的伸懒腰 · 累一点地坐下 · 开心地挥手 | (c) an age, energy or mood variant | `node tools/motion.js make <clip> --style old` |
| 摆一个双手抱胸的姿势 · 加一个叉腰的姿势 | (d) a new pose from words | `node tools/pose.js make` ([POSES.md](../../examples/character-parts-lab/clips/POSES.md)) |
| (a drawing) 照这张图的姿势 | (e) a pose from a drawing | `node tools/pose.js grid`, `fit` ([POSES.md](../../examples/character-parts-lab/clips/POSES.md)) |
| (a PSD) 这是中年版的人物 | (f) a new figure or age from the illustrator's PSD | `/usr/bin/python3 tools/character.py add` ([characters.md](characters.md)) |

A sentence often needs two flows: "老人慢慢坐下捶腿" is (b) with the style of (c); "像这张图一样坐着，然后站起来" is (e), then (b).

### (a) Tune an existing action from words

1. **Find the clip** in `clips/` (`node tools/motion.js stats <name>` lists its moves). Work on a copy: an edit list
   (`format: longroad-motion-edits`) whose `source` is the canonical name, written outside `clips/` (scratch: `build/motion/`).
2. **Measure**: `node tools/motion.js stats <clip>`; map the words onto operations with the [vocabulary](#vocabulary).
3. **Edit**: `node tools/motion.js tune <clip> retime --from 0.17 --to 0.93 --factor 1.3 + touch --on knee0 --at 1.0 --hold end
   --out build/motion/x.json --save-edits build/motion/x.edits.json --prompt "…"`; rebuild a kept variant with
   `node tools/motion.js apply <edits.json> --out <variant>.json`.
4. **Look**: `node tools/motion.js make <variant.json> --against <clip> --gif none` gives the contact sheet beside the original and
   the report; read the sheet yourself (the Read tool shows PNGs). Whenever an arm goes overhead or behind the body, look at the
   raised frames large (`node tools/motion.js preview <variant> --gif plain`, then ffmpeg).
5. **Iterate** until the report's verdict is "ready to show" and it reads natural, not only until the checks are quiet.
6. **Show Roger** two or three variants: `node tools/motion.js compare <clip> <a.json> <b.json> --labels 原来,A（…）,B（…） --name <slug>
   --out <dir>`.
7. **Record** in `clips/TUNING-LOG.md`; **adopt** when Roger picks one (the skill's last steps and hard rules).

### (b) A new action from one sentence

1. **Read the sentence as beats**: the key poses the body passes through, in order, with rough timings. "累了，弯腰扶膝喘两口气，再直起身
   继续走" is: sag tired → bend, hands on knees → two heavy breaths → straighten → back to the stand (the walk resumes by itself).
   Pick poses from `node tools/motion.js poses` (the library, `clips/poses.json`; `clip@t` takes any clip's pose), and shape them
   with `adjust`. A new pose the library lacks: flow (d) first.
2. **Write the beat sheet** (`<name>.beats.json`, [format below](#beat-sheets-longroad-motion-beats)). Seated actions say
   `"start": "seated"`; the compiler chains a copy of `sit_down` before them.
3. **Make**: `node tools/motion.js make <name>.beats.json [--against <closest library clip>]`. It compiles the sheet (adding
   anticipation, overlap, follow-through, settles, moving holds, the track and mask, the hand targets and the gaze), applies the
   sheet's `edits` and `style`, checks it (schema, parser, `clip_check` lints), measures it (`stats`, with the side-view checks), draws
   the contact sheet and the scene GIF, and prints one paragraph with a verdict.
4. **Look** at the contact sheet yourself, and at single frames where something moves fast (a strike, a hand reaching the head):
   `node tools/motion.js preview <clip.json> --gif plain`, then `ffmpeg -i x.gif -vf "select=between(n\,90\,150)*not(mod(n\,3)),scale=210:-1,tile=7x3" -frames:v 1 hits.png`.
5. **Iterate on the sheet**, not on the clip: change a pose, an `adjust`, a timing, a contact; make again. Warnings name what to fix
   (an arm across the face: lower the arm or draw the shoulder back; a mechanical repeat: a larger `vary`).
6. **Variants**: `make <sheet> --variants 3` gives A (as written), B (livelier: more anticipation and follow-through, one more frame
   of overlap) and C (calmer); or write two sheets for two readings of the sentence. Show Roger with the closest library clip first
   when there is one (`--against`).
7. **Record** an entry in `clips/TUNING-LOG.md` with the sheet, the clips, the verdict and Roger's answer.
8. **Adopt** when Roger chooses: write the clip to `clips/<name>.json` (a new canonical clip, so nothing is overwritten; for a seated
   one also its `<name>_in.json`, or chain it from `sit_idle` by hand), add it to `clips/LIBRARY.md`, then the checks and the Swift
   sync of the hard rules. Keep the sheet beside it (`docs/specs/ui-mocks/actions/compose-examples/` or a new folder) so it can be
   compiled again.

### (c) An age, energy or mood variant

1. **Which style**: an age (`young`, `middle`, `old`), an energy (`tired`, `lively`) or a mood (`happy`, `sad`, `shy`), or several
   (`old,tired`). `node tools/motion.js styles` lists the amounts; [Styles](#styles) has the reasoning and sources.
2. **Make**: `node tools/motion.js make <clip | beats.json> --style old [--variants 3]`. With a clip, the variants are the style's
   strength (A ×1, B ×1.4, C ×0.6); a beat sheet takes the style after compiling (and gives it to its chained sit too). The clip is
   named `<clip>_<style>` (`stretch_old`).
3. **Look** as in (b). Styles can expose problems the young clip did not have (an older figure's lower arm crosses the face; a slower
   tremble becomes a visible wobble): the report says so; fix them with tune operations on the styled clip.
4. **Show Roger** the original beside the variant (`--against <clip>`), record, and adopt as a new clip (`stretch_old`) unless he asks
   to replace the original.
5. A whole older figure (its walk, stand and art) is flow (f) plus this style on each clip: `make <clip> --style old --character <id>`.

### (d) A new pose from words

1. Find the closest catalogue pose (`node tools/pose.js list`; families and sheets in
   [POSES.md](../../examples/character-parts-lab/clips/POSES.md), its vocabulary maps Roger's words to recipe keys).
2. Write a recipe that changes only what the sentence changes (`from` inherits the rest) and make it:
   `node tools/pose.js make --inline '{ "name": "sit_think_low", "title": "低头托腮", "from": "sit_chin_hand", "head": { "look": -14 } }'`.
   The report's errors must go (unreachable hand, joint past its limit, out of balance, under the ground, an arm over the face, an
   overhead arm that reads as broken); then look at `build/poses/<name>.png`. Two or three readings side by side:
   `node tools/pose.js sheet --names a,b,c`.
3. `node tools/pose.js save build/poses/<name>.pose.json --family <family> --title 中文 --tags a,b` adds the recipe to
   `clips/pose-recipes/<family>.json` and recompiles `clips/poses.json`; compose and `motion.js poses` then know it. Rebuild the pages
   that embed the catalogue (`/usr/bin/python3 lab/build.py --actions`).
4. Show Roger the pose drawn with her parts, and an action that uses it if he asked for one.

### (e) A pose from a drawing Roger sends

1. `node tools/pose.js grid drawing.png` writes the drawing with a labelled pixel grid; read the joint centres off it (not the clothes'
   outline) and write `drawing.landmarks.json` (format `longroad-pose-landmarks`; names and an example in POSES.md, "From a drawing").
   Or open `build/pose-fit.html`, click the joints and export the file.
2. `node tools/pose.js fit drawing.png drawing.landmarks.json --name <n>` fits the skeleton and writes `<n>.pose.json` and
   `<n>-overlay.png` (the drawing beside the fitted figure over it). Read the report and the overlay; move a point that is off and fit
   again.
3. `node tools/pose.js save build/poses/<n>.pose.json --family <family> --title 中文`, then use it in a beat sheet as in (b).
4. Show Roger the drawing and the fitted pose side by side. Never trace or generate the art itself: only the skeleton is fitted.

### (f) A new figure or age from the illustrator's PSD

1. `/usr/bin/python3 tools/character.py add <file.psd ...| folder of PNGs> --name <id> --title 中文 --age young|middle|old` reads the
   layers by name (no psd-tools needed), the `pivots` dots, makes stand-ins for missing pieces, and registers the body in
   `characters/index.json`; `/usr/bin/python3 tools/character.py check <id>` reports what is missing or misplaced and draws
   `characters/<id>/check.jpg`. Details and the delivery contract: [characters.md](characters.md).
2. Every motion and pose command takes `--character <id>`: `node tools/motion.js make <clip> --character <id>` replays a clip on the
   new body (retargeted, FORMAT.md "Characters and retargeting"); `--style middle` or `old` also moves like that age; its walk comes
   from `character.json` (`walk-variants.json` `byAge`).
3. Show Roger the walk and two or three actions on the new figure, beside the young one.

## The kit

| Piece | What it does |
| --- | --- |
| `lab/motion-tune.js` | Clip edits by intent (16 operations, `style` among them), `compose` (beat sheets → clips) and the style table. Pure and deterministic; Node and pages (`createMotionTune()` after `lab/rig.js`). |
| `tools/motion.js tune` / `apply` | Run operations on a clip, chained with `+`, or an edit list (`*.edits.json`). |
| `tools/motion.js compose` | A beat sheet → a clip (and its chained sit), `--out`. |
| `tools/motion.js style` / `styles` | An age, energy or mood over a whole clip; the table of styles. |
| `tools/motion.js make` | Compose or take a clip, style, check, stats, pictures; a one-paragraph report with a verdict (`ready to show`, `look closely`, `fix first`). `--variants 2..3`, `--against <clip>`, `--character <id>`. |
| `tools/motion.js stats` | Moves, channel ranges, speeds, the principle checks and the side-view checks, plus `clip_check`'s lints. |
| `tools/motion.js audit` | The side-view checks over many clips (default: `clips/` and the worked examples). |
| `tools/motion.js preview` / `compare` | The scene GIF, the contact sheet, the motion paths; side by side. |
| `tools/motion.js check` | Schema, parser and lints for a clip kept outside `clips/`. |
| `clips/TUNING-LOG.md` | Every prompt, its sheet or edit list, the outcome. |
| `docs/specs/ui-mocks/actions/tuning-examples/` | Worked examples of flow (a). |
| `docs/specs/ui-mocks/actions/compose-examples/` | Worked examples of flow (b) and (c): four sentences, their sheets, clips and GIFs. |

`node tools/motion.js ops` lists the operations and their arguments; `node tools/motion.js poses` the poses. A clip in a folder with
the clips that chain into it (a composed seated clip's `<name>_in.json`) is played with them by `stats`, `check`, `preview` and `audit`.

## Beat sheets (`longroad-motion-beats`)

A beat sheet names the key poses an action passes through and when; `compose` compiles it into a version 2 clip. Example (the third
worked sentence, shortened):

```json
{
  "format": "longroad-motion-beats", "version": 1,
  "prompt": "老人慢慢坐到石头上，捶捶腿", "name": "old_sit_pound_legs", "title": "老人坐下捶腿",
  "start": "seated", "end": "seated", "before": "sit_down", "next": "sit_idle", "style": ["old"],
  "beats": [
    { "pose": "sit_look_down", "on": "head", "blend": 0.6, "after": 0.5, "hold": 0.25 },
    { "adjust": { "uarm0.rot": 12, "farm0.rot": 40 }, "after": 0.45, "swaps": { "hand_near": "fist" },
      "contacts": [{ "hand": 0, "on": "thigh0", "x": 0.8, "y": 0.82, "touch": false }] },
    { "repeat": 3, "beats": [
      { "after": 0.17, "contacts": [{ "hand": 0, "on": "thigh0", "x": 0.13, "y": 0.8 }] },
      { "after": 0.27, "contacts": [{ "hand": 0, "on": "thigh0", "x": 0.7, "y": 0.82, "touch": false }] } ] },
    { "pose": "rest", "after": 0.7 }
  ]
}
```

### The sheet

Unknown keys are errors.

| Key | Default | Meaning |
| --- | --- | --- |
| `format`, `version` | required | `"longroad-motion-beats"`, `1`. |
| `name` | required | `lower_snake_case`: the clip's name. |
| `title`, `note`, `prompt` | | Chinese title; a note for the next animator (the compiler appends the beat list); Roger's sentence. |
| `start`, `end` | `stand`, `start` | `stand` or `seated`. A seated sheet starts on `sit_idle`'s stone (its keys at 0 s), the hands resting on the knees. |
| `before` | `sit_down` when seated | A canonical clip the action follows, or `{ clip, edits }`: copied as `<name>_in` with `exit.next` = the action (styled with it). `null`: a seated gesture with no sit of its own. |
| `next` | `sit_idle` (seated → seated), `stand_up` (seated → stand), else `null` | The clip that follows (`exit.next`). |
| `track`, `mode` | inferred | Override the inference below. |
| `options` | below | The compiler's amounts. |
| `beats` | required | The beats, in order. |
| `edits` | | Tune operations applied after compiling, as in an edit list. |
| `style` | | Styles applied last, e.g. `["old"]`. |
| `reference`, `labels` | | For people and `make`: the closest library clip and the compare labels (compose ignores them). |

### A beat

| Key | Default | Meaning |
| --- | --- | --- |
| `at` | | The arrival time, seconds from the clip's start. |
| `after` | by the move's size (0.3–1 s) | Seconds from the end of the previous beat (its hold) to this beat's arrival. |
| `pose` | | A library pose (`motion.js poses`), `"clip@t"`, `"rest"` (the start posture), inline channels (`{ "head.rot": 10 }`), or a list of layers `[{ pose, on, blend }]`. A beat without `pose` keeps the previous one (and its `adjust` adds to it). |
| `on` | `body` | The body part the pose goes on (the operations' names: `head`, `spine`, `arm0`, `upper`, …). Legs only when named (`legs`, `leg0`, a leg bone, or an inline leg channel); otherwise the stand's planted feet carry them. |
| `blend` | 1 | How far towards the pose. |
| `adjust` | | Channel offsets added after the pose (`{ "uarm0.rot": 20, "hip.y": -0.05 }`). |
| `hold` | 0 | Seconds held after arriving: a moving hold, creeping `drift` of the way towards the next beat. |
| `ease` | `smooth` | The move into this beat: `smooth`, `soft`, `snappy`, `linear`, `in`, `out`, `inOut`, `backIn`, `backOut`, `backInOut`, or `[x1, y1, x2, y2]`; it also shapes a hand target's slide. |
| `contacts` | | Hands: `{ hand: 0 \| 1, on: knee0 \| knee1 \| thigh0 \| thigh1 \| head \| chest \| hip, x?, y?, fold?, blend?, touch? }` or `{ hand, space, x, y }` (a target in any hand space); `touch: false` is a target in the air (no `contact` event). Feet: `{ foot: 0 \| 1, planted: false }` lifts a foot whose leg the beats key. |
| `look` | | Where the gaze goes: `sky`, `up`, `ahead`, `down`, `feet`, `{ x, y }` (root space, units), or `null` to stop; it stays until changed. |
| `swaps`, `eye` | | Attachments from this beat on (`{ "eye": "half", "hand_near": "open" }`; `null` resets); `eye` is a shorthand. A library pose brings its own swaps and draw order unless `poseSwaps: false`. |
| `order` | | Draw order from this beat on: `nearArmFront`, `nearHandFront`, `farHandFront`, an arrangement, or `null`. |
| `event` | | `"xName"` or `{ name, data }` at the arrival. |
| `repeat`, `beats`, `vary` | `vary` 0.25 | A group of beats played `repeat` times. Every beat but the very first differs a little: its time by ±(`vary` × `after`) in whole frames (at least one), its size by ±`vary`, a contact's `x` by ±`vary` and `y` by ±`vary`/5. |

### Options

| Option | Default | Meaning |
| --- | --- | --- |
| `anticipation` | 0.1 | Before a big move that starts from a pause (the clip's start, or after a hold of 0.1 s or more), every moving channel first goes this share of the move the other way, within the first 30 % of the move (at most 0.3 s). Swings in the middle of a motion get none. |
| `overlap` | 3 | Frames per link down a chain: the chest 2, the neck 3, the head 5 behind the hips; the shoulder and the upper arm 1, the forearm 3, the hand 4 (`LAG` × `overlap`, rounded). The first key stays, so trailing parts also start late. |
| `followThrough` | 0.08 | After a big move that holds at least `settle` (and at the end), a part passes its pose by this share of the move (the head and forearms ×1.5, the hands ×1.75, the hips ×0.6) and settles back over `settle`. Raised arms above 150° do not overshoot. |
| `settle` | 0.25 | Seconds. |
| `drift` | 0.06 | The share of the way to the next pose a hold creeps. |
| `micro` | 1 | Parts that would hold still for 0.6 s or more drift slowly (about a degree on the chest, at uneven times and sizes). |
| `seed` | 1 | The repeats' differences and the drift. |
| `bigMove` | 30 | A move this large (degrees summed over channels; a position counts 60 degrees per unit) gets anticipation and follow-through. |
| `returnTime` | by size | Seconds for the return to rest the compiler adds after the last beat (unless the last beat is `"pose": "rest"`). |

### What the compiler infers

- **The timeline**: each beat's move starts when the previous beat's hold ends; the final return to rest is added.
- **Track, mask, mode**: a standing sheet where only the chest, neck, head and arms move is a `gesture` (entry `any`, so it plays over
  the walk, the stand or a seat): the moving arm at 1, the chest 0.5, the neck and head 0.6 (1 when they look or turn more than
  12°); `additive` with `reference: stand` when only the chest, neck and head move (a nod). Otherwise `body`, on the upper body (hip,
  pelvis, chest, neck, head, shoulders, arms), as the library's clips; the legs only when a beat names them, and then `pins` hold both
  feet unless a foot contact lifts one.
- **Fades** (gesture 0.15 / 0.3 s, additive 0.12 / 0.2, seated 0.2 / 0.3, body 0.25 / 0.35), `entry` and `exit` with their postures,
  `canInterrupt` where the return starts (body clips, and gestures longer than 2.5 s).
- **Hands**: contacts become hand targets in the place's bone space (`reach: hand`, the elbow side fixed by the place), fading in over
  the move and out after; back-to-back contacts in one space slide from point to point without letting go. Seated, a hand rests on its
  knee (a thigh-space target where `sit_idle`'s hand is) wherever its arm is at rest. One space per hand per clip.
- **The gaze**: `look` runs become one `ik.look` in root space; the target moves with each beat.
- **Swaps and draw order** from the beats and the library poses, reset as the return starts.
- **The chain**: a seated sheet's `<name>_in` clip (a copy of `before`), with `exit.next` to the action.
- Then the sheet's `edits`, then its `style`; the clip is version 2.

## Styles

`node tools/motion.js styles` prints the table; the numbers live in `STYLES` in `lab/motion-tune.js`. A style scales and offsets the
whole clip in a fixed order: range (about the stand, or about the start for a seated clip), arm gestures, posture offsets (ramped in
and out at the clip's ends, only on channels the clip keys, so a gesture over the walk changes only its own parts), a soft cap on
raised arms, softer easing, a late head, short moving holds after big moves (the chest and head sag a little in each, a breath out;
the trailing parts arrive a few frames late), and last the speed. `amount` scales every number.

| Style | Speed (time ×) | Range × | Posture | Other |
| --- | --- | --- | --- | --- |
| `young` | 1 | 1 | none | The reference: the figure and its clips are young. |
| `middle` | 1.15 | 0.95 | chest +2°, neck +1.5°, head −1.5°, hips 0.01 lower | raised arms under 173°; 0.08 s holds after moves of 60+ |
| `old` | 1.4 | 0.85 | pelvis +2°, chest +7°, neck +5°, head −7° (gaze kept level), shoulders 0.012 forward, hips 0.02 back and 0.035 lower (knees soft) | raised arms under 165°; ease −0.3; 0.2 s holds after moves of 40+ |
| `tired` | 1.25 | 0.85 | pelvis +1°, chest +3°, neck +3°, head +3°, shoulders 0.012 down | ease −0.3; 0.15 s holds |
| `lively` | 0.85 | 1.1 | chest −2°, neck −1°, head −2°, shoulders 0.006 up | |
| `happy` | 0.92 | 1.1 | chest −3°, neck −1°, head −3° (chin up), shoulders 0.005 up | `eye: smile` while it plays (a copy of the open eye until her art arrives) |
| `sad` | 1.3 | 0.8 | pelvis +1°, chest +5°, neck +4°, head +7°, shoulders 0.012 forward and 0.015 down | ease −0.4; 0.15 s holds |
| `shy` | 1.1 | 0.9, arm gestures 0.75 | chest +2°, neck +3°, head +6°, hips 0.02 back, shoulders 0.012 up | the head 3 frames late |

Where the age figures come from (checked through the papers' abstracts and search summaries in October 2026; the full texts were not
reachable from the session):

- **Speed.** Older adults are slower to react and to move: 30–60 % slower in choice-reaction tasks, with longer movement times and
  longer deceleration in pointing (Ketcham and Stelmach, "Movement control in the older adult", in *Technology for Adaptive Aging*,
  National Academies Press, 2004); a 2025 preprint pooling large reaching datasets estimates about 170 ms more movement time between
  ages 18 and 90 (bioRxiv 10.1101/2025.05.01.651757, not peer reviewed). Usual walking speed falls from about 1.43 m/s (men in their
  forties) to about 0.94 m/s (women over 80), about 1.5× (Bohannon and Andrews, "Normal walking speed: a descriptive meta-analysis",
  *Physiotherapy* 97(3):182–189, 2011). `old` takes ×1.4, `middle` ×1.15; the rig's own walk ages its body by the same order
  (`BODY` in `lab/rig.js`: speed 1.15 for the youngest, 0.70 for the oldest).
- **Range.** Active shoulder flexion is about 15° less over 60 than under 20 (Fleisig et al., "Active range of motion of the
  shoulder: a cross-sectional study of 6635 subjects", *JSES International*, 2023); a community cohort measured with inclinometers
  found about 40° less across the adult age range (Gill et al., *BMC Musculoskeletal Disorders*, 2020, doi 10.1186/s12891-020-03665-9); normal joint ranges by
  age group: the CDC Joint Range of Motion study (Soucie et al., *Haemophilia* 17(3):500–507, 2011). `old` caps raised arms at
  165° (the figure's arms reach about 180°) and scales ranges ×0.85. The cap stays at the smaller loss on purpose: from the side, an
  arm raised to 140–165° crosses the face (the side-view check found it on `stretch --style old` with a 150° cap).
- **Posture.** Thoracic kyphosis grows with age, faster in women (Fon, Pitt and Thies, "Thoracic kyphosis: range in normal
  subjects", *AJR* 134(5):979–983, 1980); a review of 7,633 healthy adults found a moderate correlation with age (0.52) against a
  usual range of 20–40° (Zappalá, Lightbourne and Heneghan, *Journal of Orthopaedic Surgery and Research*, 2021, doi 10.1186/s13018-021-02592-2). The rig has
  one chest bone, so a rounded back is the chest +7° and the neck +5°, with the head −7° so the gaze stays level, rather than the 15–20°
  of extra curve those papers suggest: Roger rejects a hunched look even for effect.
- **Holds.** Slower, more corrected movements (Ketcham and Stelmach) read as pauses after each big move: 0.2 s, never dead still.
- **Energy and mood** have no clinical figures here: their amounts come from animation practice and the vocabulary below (tired:
  slower, smaller, slumped; lively: quicker, bigger, upright; happy: chin up, chest open, quicker; sad: head and chest down,
  shoulders forward and down, slower, smaller; shy: head down, shoulders up, small gestures, weight back, a hesitant head). Judge them
  by eye.

## Operations

| Operation | Use it for | Main arguments (defaults) |
| --- | --- | --- |
| `retime` | slower, faster, a move's duration | `factor` (1.3 = 30 % slower) or `length`; `from`, `to` (a move from `stats`) |
| `amplitude` | bigger, smaller motion of a part | `bones`, `scale`, `about` (`stand`, `start`, `end`, `mean`); joint limits hold, a raised arm stops at 195° |
| `offset` | a part held higher, lower, further forward | `bones` (+ `channel`) or `channels` (`ik.hand0.y`), `by` (degrees or units), `from`, `to`, `ramp` (0.2 s) |
| `hold` | stay longer at a pose | `at`, `duration`, `drift` (0.06: a moving hold) |
| `ease` | snappier (+) or softer (−) | `amount` −1..1, `bones`, `from`, `to`; snappier starts a move at speed after a smooth stop, a velocity jump the checks flag |
| `anticipate` | a wind-up before a big move | `move` or `at`, `bones`, `amount` (0.12 of the move), `lead` (0.3), `extend` |
| `overshoot` | going past and settling after a big move | `move` or `at`, `bones`, `amount` (0.08), `settle` (0.25 s) |
| `delay` | overlap and follow-through: a part later (or earlier) | `bones`, `frames` (2; negative = earlier), `extend` |
| `pose` | a named pose at a time | `pose` (name or `clip@t`), `at`, `bones`, `blend`, `hold` |
| `touch` | a hand on the knee, thigh, head, chest or hip | `hand` (0 near, 1 far), `on`, `at`, `hold` (or `"end"`), `blend` |
| `look` | the gaze somewhere for a while | `where` (`sky`, `up`, `ahead`, `down`, `feet`) or `x`, `y`; `at`, `hold` |
| `mirror` | the other hand or side | `bones` (default every sided bone) |
| `micro` | a held pose that stays alive | `bones` (upper), `amount` (1), `minHold` (0.4 s), `seed` |
| `vary` | repeats that differ (less mechanical) | `bones`, `amount` (0.15 of the swing), `frames` (1), `seed`, `from`, `to` |
| `style` | an age, energy or mood over the whole clip | `style` (`old`, `tired,sad`, …), `amount` (1) |
| `rename` | the variant's name, title, note | `name`, `title`, `note` |
| `fade` | how softly a clip blends in from what plays before it and out to what follows (a gesture over the walk wants about 0.35 s in) | `in`, `out` (seconds) |
| `ik` | a limb target's options: the elbow's side, so the IK cannot flip; what lands on the target | `target` (`hand0`, `hand1`, …), `fold` (`forward`, `back`), `reach` (`hand`, `wrist`) |
| `order` | the draw order from a time (until a time): a hand to the other side of the head where the change is hidden | `v` (`nearArmFront`, `nearHandFront`, `farHandFront`, or null), `at`, `until` |
| `swap` | a part's attachment from a time (until a time): the hand's shape, the eyes | `part` (`hand_near`, `hand_far`, `eye`, …), `v` (`open`, `fist`, `scratch`, `half`, … or null), `at`, `until` |
| `key` | a breakdown key: an exact value on one channel at a time, so a limb travels on an arc (around the head, not through it) | `channel` (`uarm1.rot`, `ik.hand1.x`, …), `at`, `v` |
| `overlap` | parts that follow the ones they hang from (format version 4): the neck, head, forearms and hands a little later down each chain; not on a clip whose elbow flips from back to front (`scratch_head`) | `amount` (0 to 4; 1 as on `wave`) |

Body parts (`bones`, and a beat's `on`): `head` (neck, head), `spine` (pelvis, chest), `torso` (hip, pelvis, chest), `arm0` /
`near_arm`, `arm1` / `far_arm`, `arms`, `leg0` / `near_leg`, `leg1` / `far_leg`, `legs`, `upper` (spine, head, arms), `body` (all but the
root), any bone (`uarm0`, `farm1`, …), or several joined by commas.

Units: angles in degrees, positions in rig units (1 unit = 240 PSD px, about a thigh; the figure is 4.87 units tall). Times in seconds;
keys land on the 30 fps grid. Directions: `rot` + is forward (a head turning forward drops the chin; a spine bending forward leans in);
`hip.x` + is forward; `uarm` 0 hangs down, 90 points forward, 180 straight up; `farm` + folds the forearm forward; `hand` − bends the
wrist back. Hand targets in a thigh's space: `y` along the thigh from the hip (1 at the knee), `x` towards its front (up on a seated
thigh).

## Vocabulary

Roger writes short Chinese. Read the whole sentence first: what changes, which part, how much, and when in the clip. "一点 / 一点点 /
稍微" is the small amount, "再…一点" the same again on top of the last round, "很 / 明显 / 大一点" the large one, "太…了" takes back about
half of the last change.

### New actions, ages and moods

| Roger says | Means | Do |
| --- | --- | --- |
| 做一个 … 的动作, 加一个动作, 他 … 一下 (an action the library lacks) | a new action | flow (b): a beat sheet, `make` |
| 老人, 老一点, 年纪大 / 中年 / 年轻 | an age | `--style old` / `middle` / `young` (the clip as it is) |
| 累, 没精神, 疲惫 / 有精神, 活泼 | an energy | `--style tired` / `lively` |
| 开心, 高兴 / 难过, 伤心 / 害羞, 不好意思 | a mood | `--style happy` / `sad` / `shy` |
| 慢慢地 (in a new action) | the whole action slow | longer `after`s; or `old` / `tired` when it is about the person |
| 捶, 拍, 挥, 点头 (repeated) | a repeat | a `repeat` group with two beats; `vary` 0.25–0.35 |
| 指着, 看着 (something moving) | a gaze that follows | `look` with a new `{ x, y }` at each beat |
| 扶, 撑, 摸 (a hand on the body) | a contact | `contacts: [{ hand, on }]` |

### How much and how fast

| Roger says | Means | Do (small → large) |
| --- | --- | --- |
| 慢一点, 再慢一点, 慢慢地 | the named move (or the clip) takes longer | `retime` that move ×1.2 → ×1.5 |
| 快一点, 别拖, 磨蹭, 拖沓 | shorter | `retime` ×0.85 → ×0.7; `ease` +0.2 |
| 利落, 干脆 | quick out of a pose, a clean settle | `ease` +0.5; `retime` the moves ×0.85; shorter holds |
| 太急, 突然, 太快了 | the move starts or ends too abruptly | `retime` that move ×1.25 and `ease` −0.4 |
| 停久一点, 多停一会儿 | a longer hold at the pose | `hold` +0.3 s → +0.6 s at the pose's key (a moving hold) |
| 别停, 连贯, 流畅 | no stop between moves | `retime` the hold's range ×0.5; `ease` −0.3 on its ends |
| 幅度大一点, 夸张一点, 用力, 舒展 | more motion | `amplitude` ×1.2 → ×1.4 about `stand` on the part (the body by default) |
| 幅度小一点, 收着, 含蓄, 别那么夸张 | less motion | `amplitude` ×0.85 → ×0.7 |
| 柔和, 软一点, 轻柔 | gentler starts and stops | `ease` −0.5; `retime` ×1.1; `overshoot` 0.05 at the end |
| 有弹性, 活泼 | spring in it | `anticipate` 0.1, `overshoot` 0.1, `ease` +0.3 (or a sheet's variant B) |
| 有预备, 先蓄力 | a wind-up | `anticipate` 0.12 → 0.2 (`extend` when the move must keep its speed) |
| 有重量感, 沉, 重 | weight | a sink before (`anticipate` 0.15 on `torso`), a give on landing (`overshoot` 0.1 on `hip`), a beat at the contact (`hold` 0.1) |
| 轻, 轻快 | lightness | `retime` ×0.85, `ease` +0.4, smaller `anticipate` |
| 结尾放松, 收尾慢一点 | a looser ending | `retime` the last move ×1.3, `ease` −0.5 on it, `delay` forearms and hands 2 frames, `offset` the head +4 at the end |

### Natural and alive

Run `stats` first: it names what reads mechanical. Fix what it finds before guessing.

| Roger says | Means | Do |
| --- | --- | --- |
| 自然一点, 像真人, 别那么机械, 太机械 | too regular, too synchronised, too still | per `stats`: `vary` (regular repeats), `delay` the head or one arm 2–3 frames (parts starting and stopping together), `micro` (dead holds), `ease` −0.3 (jerks), a slower move where a hand is very fast. On small fast motions a pause and human speeds matter more than irregularity (the scratch example). |
| 僵硬, 死板, 像机器人 | parts move as one block | `delay` forearms, hands and head 2 frames; `overshoot` 0.06 on the arms; `amplitude` the spine ×1.15; `micro` |
| 有精神, 精神一点, 开心 | upright and brisk | `--style lively` or `happy`; or `offset` spine −3, head −3; `retime` ×0.9 |
| 累, 没精神, 懒洋洋, 疲惫 | tired | `--style tired`; or `offset` spine +4, head +6, shoulders y −0.01; `retime` ×1.25; `amplitude` ×0.85 |
| 稳一点, 别晃 | less wobble | `amplitude` ×0.7 on the tremble or drift; check `weight` in `stats` |
| 像骨折, 反关节, 手臂怪 | an arm reads broken from the side | the side-view checks name it: raised arms within about 17° of vertical, wrists nearly straight, no elbow bent backwards |

### Pose and place

| Roger says | Means | Do |
| --- | --- | --- |
| 头低一点 / 头抬高一点 | chin down / up | `offset` head +5 / −5 (the turn is shared by the neck and head) |
| 手再高一点 / 低一点 | a hand higher / lower | an FK arm: `offset` the arm's `uarm` +10..15 / −10; a hand on a target: `offset` `ik.hand0.y` +0.1 |
| 身体前倾, 弯腰 / 挺直, 站直 | lean in / straighten | `offset` spine +5..10 / −4 |
| 重心往前 / 往后, 重心不稳 | the weight over the feet | `offset` `hip.x` ±0.05..0.15; `stats` warns when the weight leaves the feet |
| 蹲低一点, 坐深一点 | lower hips | `offset` `hip.y` −0.05 (a seated hip is on a seat target: `ik.hip.y`) |
| 看一眼, 低头看, 抬头看天 | a glance | `look` `down`, `feet`, `sky`, hold 0.3–0.6 s |
| 手扶膝盖, 摸头, 手放胸口, 手叉腰 | a hand on the body | `touch` `knee0`, `head`, `chest`, `hip` |
| 换只手, 用另一只手 | the other side | `mirror` with `bones: arms`; then check the part swaps (the scratching hand exists only as the near hand) |
| 像 … 一样的姿势, 摆个 … | a pose | `pose` from `motion.js poses`, or `clip@t`; a new one: flow (d) |

Sides: the figure faces right, so the **near** side (0, drawn in front) is the figure's right. Roger may say 左手 / 右手 from his own
view or the figure's; when it matters, answer with 前面那只手 (near) / 后面那只手 (far) and show it.

Body words: 头 head; 脖子 neck; 上身, 身子 upper or spine; 腰 spine; 胸 chest; 屁股, 胯 hip; 肩膀 shoulder0/1; 手, 胳膊 the arm (the one
that acts, else both); 腿 legs; 膝盖 the knee (thigh and shin); 脚 the foot; 眼睛 the eye swaps.

## Animation principles as checks

`stats` (and `make`'s report) prints its findings as `warning (check)` or `note (check)`; notes are judgements to look at.

| Principle | Check | Fix |
| --- | --- | --- |
| Anticipation | The `moves` list; the contact sheet before each big move. | `anticipate`; a sheet's `anticipation` |
| Follow-through and overlap | `overlap`: three or more bones start a move within a frame; `follow-through`: they stop together. | `delay`, `overshoot`; a sheet's `overlap`, `followThrough` |
| Arcs | `arcs`: a point moves in a straight line over a move. | a breakdown off the line (`pose` with `blend`), FK instead of a linearly keyed target |
| Slow in and slow out | `slow in and out`: a point's speed jumps within a 1/240 s step. | `ease` (softer), a key between, `retime` |
| Timing | `timing`: a hand faster than about 4 m/s at life size. | `retime` the move |
| Calm hands (Home's picks) | A joint's step changing by more than 20 PSD px (about 2 pt on Home) from one 30 fps frame to the next, the clip alone from the stand (`HomeLivelyTests.picksOverTheHold` holds every pick Home plays to it; 10 November 2026, the figure-animation handoff, "Calm hands"). | `retime` only the key-to-key stretch there, a whole frame at a time, a hand target's weight ramp as one stretch; then `audit --transitions` for a draw-order switch that now falls inside the head's outline (`order`) |
| Weight shift | `weight`: the centre of mass outside the feet while standing; feet sliding or under the ground. | `offset` `hip.x` over the feet; foot pins |
| Asymmetry | `asymmetry`: back-and-forth keys at even timing or the same size, or both arms in unison. | `vary`; `delay` one arm; a repeat's `vary` |
| Moving holds | `moving holds`: nothing the clip keys moves for 0.3 s or more. | `micro`; `hold` with `drift` |
| Secondary motion | Automatic in the player (breathing, blinks, hair, scarf, springs). | a clip's `springs` (by hand) |
| Joint limits | `joint limits`: an angle past `rig.JOINT_LIMITS` as played. | `amplitude` with its clamp; `fold` |
| Staging and silhouette | `side view` (below) and the contact sheet. | below |

### Side-view checks

Each joint can be within its limits while the pose still reads broken from the side (30 October 2026: the stretch whose arms stood 30°
past vertical with the wrists bent back looked to Roger like a broken arm; fixed as `stretch_big_b2`). `stats` checks the played frames
at 30 fps (`SIDE` in `tools/motion/stats.js`), two frames in a row unless said otherwise:

| Check | Flags | Fix |
| --- | --- | --- |
| Broken-looking arm | an arm (shoulder → wrist) more than 17° past vertical overhead **and** the wrist bent back more than 15° (warning); more than 25° past vertical alone (note) | lower the arm to within about 15° of vertical, draw the shoulders back and up a little, straighten the wrist |
| Elbow bent backwards | a forearm angle between −30° and −8° for 4 frames (a hyperextended elbow) | straighten it, or bend it forward; an elbow pointing back by design goes past −30° with `fold: back` |
| Arm across the face | the near upper arm or forearm covering the face's front (nose to brow) by more than 19 px for 10 frames (an arm sweeping past on its way up is fine) | the arm beside the head (shoulder back, upper arm lower), or a hand in front of the forehead only |
| Hand lost in the head | a hand within 0.3 units (72 px) of the head's middle while drawn behind the head | draw it in front (`nearHandFront`, `farHandFront`), or keep it outside |

Not checked: a hand passing through the torso. In a side view without depth a hand over the torso is in front of it or behind it by
the draw order, never visibly "through" it. `node tools/motion.js audit` runs the side-view checks over every clip; in October 2026 it
flagged `wipe_sweat` (the forearm behind the face for 11 frames while the hand wipes the brow; LIBRARY.md already rates it fair for the
sleeve behind the head) and the tuning examples `stretch_big_a` and `stretch_big_b` (both arms 31–32° past vertical with the wrists
bent back 30–33°); `stretch_big_b2` and every other clip are clean.

Then look. Numbers do not judge "自然": read the contact sheet and the motion paths yourself, and play the GIF frame by frame where a
frame looks wrong. Habits from the worked examples: the speed plots found an elbow flipping in one frame that the contact sheet hid;
the life-size speed note found a hand at 9 m/s that looked merely "brisk"; a fist raised in FK went forward, not up, until the hand
became a target in the thigh's space.

## When a prompt is vague: variants

Make two or three variants rather than one guess, and show the original (or the closest library clip) beside them:

- **Amounts**: A the default, B about twice the change; for a beat sheet, `make --variants 3`.
- **Readings**: when the words allow two meanings, A one, B the other (two beat sheets for a new action).
- **Problems found**: fix what `stats` found in B, not silently in A, so Roger sees what it changes.

Name variants `<clip>_<slug>_a`, `_b`, each with its edit list or sheet and a `note`. Labels in the GIF are short Chinese: `原来`,
`A（慢一点，先扶膝）`, `B（更慢，扶膝停一下）`.

## Showing Roger

- The side-by-side GIF in the side panel (an artifact page when several images belong together), not as a download; the contact sheet
  when the difference is in a few frames.
- Plain, short Chinese: one line per variant in his words, a recommendation, one question. For example:

  > 做了两个版本，左边是原来的：
  > A：坐下慢了三成，屁股碰到石头前，前面那只手先扶住膝盖。
  > B：更慢一点，扶膝盖后停一下再坐稳，看起来更小心。
  > 我推荐 A，B 有点像老人坐下。要哪个？还是再改？

- Say honestly when a variant is worse or only different. A quiet report is not a reason to call it better.

## Limits (October 2026)

- **Side view only**: a turn of the head about the vertical (shaking the head), a three-quarter look back and depth are not possible.
- **Art**: open, pointing, fist and holding hands, closed and smiling eyes are stand-ins (copies of her relaxed hand and open eye)
  until her step 2 parts arrive; a pointing finger in particular does not show. There are no props (a cup, a bird).
- **Compose**: one space per hand per clip (a hand cannot touch the knee and then the head in one clip); a foot cannot leave where
  the stand put it except by keying the leg (`on: "leg0"`), which the format's absolute foot targets make hard (LIBRARY.md, "kick_stone");
  no inner loops (a held breathing loop, as `hands_on_knees` has) — key the repeats out or add `loop` by hand; a seated sheet starts
  from `sit_idle` only; contacts on world objects (a table) need a hand target in `root` or `ground` space by number.
- **Styles** move a clip, not the figure: an older body's proportions and its walk come from the character lane and the rig's `BODY`.
  A style on a gesture changes only the parts the gesture owns.
- **Operations**: no "make this arc rounder"; `retime` range edges inside a segment stretch the whole segment; `anticipate` replaces
  keys inside the wind-up; `delay` refuses a clip with an inner loop; facial expression, draw order and per-clip springs by hand.
- **Images** are Linux Chromium (SwiftShader) renders; colours and edges can differ slightly from Safari and the app.
