---
name: figure-motion
description: Make, change or restyle the Longroad figure's actions and poses from one sentence of words, Chinese or English, and show the result. Use when Roger asks to adjust, retime, exaggerate, soften or naturalise an action ("坐下再慢一点，手扶一下膝盖", "伸懒腰幅度大一点", "挠头太机械了，自然一点", "头低一点", "停久一点", "像骨折一样，修改"); asks for a new action or gesture ("做一个喝水的动作", "抬头看到一只鸟飞过，用手指着它", "累了，弯腰扶膝喘两口气", "开心地挥挥手打招呼", "make him wave hello"); asks for an age, energy or mood version ("老人慢慢坐到石头上，捶捶腿", "老人版", "中年", "累一点", "开心一点", "难过", "害羞"); asks for a new pose from words or from a drawing he sends ("摆一个叉腰的姿势", "照这张图的姿势"); brings a new figure or age from the illustrator's PSD ("这是中年版的人物"); or names a clip, pose or the motion platform in examples/character-parts-lab/ (sit_down, stretch, wave, poses.json, motion.js, beat sheets).
---

# Figure motion from words

Roger says one sentence in Chinese; you make the action with the motion platform, look at it, measure it, iterate until it reads
natural, show him variants side by side, and record it. He never drags keys himself. His taste: `docs/working-with-roger.md` ("要自然传神":
natural before striking; no hunched or furtive look; joints bend rather than swing; at most 30 fps).

Read first: `docs/handoffs/prompt-to-motion.md` (the flows in full, the beat-sheet format, the styles and their sources, the vocabulary,
the checks); for the clip format `examples/character-parts-lab/clips/FORMAT.md`; for the actions and poses there are
`examples/character-parts-lab/clips/LIBRARY.md`. All commands run in `examples/character-parts-lab/`; Python with Pillow is
`/usr/bin/python3`. Every image you look at, open with the Read tool; every image for Roger goes in the side panel, never as a download.

## Pick the flow

| The sentence | Flow |
| --- | --- |
| changes an action that exists (慢一点, 幅度大一点, 自然一点, 手再高一点) | (a) tune |
| asks for an action the library lacks (做一个…, 看到…指着它, 扶膝喘气) | (b) new action from a sentence |
| names an age, energy or mood (老人, 中年, 累, 开心, 难过, 害羞) | (c) style, often with (a) or (b) |
| asks for a still pose (摆一个…的姿势) | (d) pose from words |
| comes with a drawing of a pose | (e) pose from a drawing |
| comes with the illustrator's PSD of a new figure or age | (f) new figure |

## (a) Tune an existing action

1. `node tools/motion.js stats <clip>`: its moves, ranges, checks. Map the words with the vocabulary table.
2. Edit a copy, never `clips/` itself: `node tools/motion.js tune <clip> <op> --arg v [+ <op> …] --out build/motion/x.json
   --save-edits build/motion/x.edits.json --prompt "<his words>"`; rebuild with `node tools/motion.js apply <edits> --out <variant>.json`.
3. `node tools/motion.js make <variant.json> --against <clip> --gif none`: the report and the contact sheet beside the original. Read
   the sheet; where an arm goes overhead or behind the body, look at the raised frames large (`preview <variant> --gif plain`, ffmpeg).
4. Iterate until the verdict is "ready to show" **and** it reads natural.
5. Show Roger: `node tools/motion.js compare <clip> <a.json> <b.json> --labels 原来,A（…）,B（…） --name <slug> --out <dir>`.

## (b) A new action from one sentence

1. Break the sentence into beats (the key poses and their order). Poses: `node tools/motion.js poses` (or `clip@t`, inline channels,
   `adjust`). Hands on the body, the gaze, repeats, swaps: the beat fields in prompt-to-motion.md, "Beat sheets".
2. Write `<name>.beats.json` (`format: longroad-motion-beats`, with `prompt`, `name`, `title`, `start`/`end`, `beats`; `style` if the
   sentence names an age or mood). Seated actions: `"start": "seated"` (a copy of `sit_down` is chained before them).
3. `node tools/motion.js make <name>.beats.json --against <closest library clip>`: compiles (anticipation, overlap, follow-through,
   settles, moving holds, track and mask, hand targets, gaze), checks, measures, draws the contact sheet and the scene GIF, and prints
   one paragraph ending in a verdict. Files go to `build/motion/<name>/` unless `--out`.
4. Read the contact sheet; for fast moments (a strike, a hand to the head) tile single frames of a `--gif plain` preview with ffmpeg.
5. Fix the **sheet** (a pose, an `adjust`, a timing, a contact, `vary`) and make again. A warning names what to change.
6. Variants: `make <sheet> --variants 3` (A as written, B livelier, C calmer), or two sheets for two readings.
7. Record (below). Keep the sheet with the clip so it can be compiled again.

## (c) An age, energy or mood

1. `node tools/motion.js styles` lists them: `young` (the reference: no change), `middle`, `old`, `tired`, `lively`, `happy`, `sad`,
   `shy`; combine with commas.
2. `node tools/motion.js make <clip | sheet> --style old [--variants 3]` (a clip's variants are the style's strength ×1, ×1.4, ×0.6),
   `--against <clip>` for the original beside it.
3. Look as in (b): a style can expose a problem the original did not have; fix it with tune operations on the styled clip.

## (d) to (f): poses and figures

The full procedures are in `clips/POSES.md` ("From one sentence", "From a drawing") and `docs/handoffs/characters.md`.

- (d) **Pose from words**: start from the closest catalogue pose (`node tools/pose.js list`); write a recipe that changes only what the
  sentence changes and make it: `node tools/pose.js make --inline '{ "name": "…", "title": "中文", "from": "<pose>", … }'` (report plus
  `build/poses/<name>.png`). Errors must go; then look at the picture. Keep it with
  `node tools/pose.js save build/poses/<name>.pose.json --family <family> --title 中文`, which recompiles `clips/poses.json` from
  `clips/pose-recipes/`; redraw the family sheet (`node tools/pose.js sheet --family <family>`) and show Roger.
- (e) **Pose from a drawing**: `node tools/pose.js grid <drawing.png>`, read the joint centres off the grid (the Read tool shows it),
  write `<drawing>.landmarks.json`, then `node tools/pose.js fit <drawing.png> <drawing>.landmarks.json --name <n>` and read
  `<n>-overlay.png`; move a point that is off and fit again; `save`. Only the skeleton is fitted; never trace or generate the art.
  **A key pose of an action from her sketch** (she draws its strongest moment; a sleeve bunched or a hand bent that the bones cannot
  make): click the joints, the ground line's two ends and a few outline points on what she changed in `build/pose-fit.html`, then
  `node tools/keypose.js fit <photo> <points.json> --clip <clip> --at <t> --picture` (skeleton advice, `--adopt` a channel, and a
  small deformation of her parts), `node tools/keypose.js key <clip> <name>.keypose.json --at <t> …` (a clip format version 5
  variant, outside `clips/`: the app does not read version 5 yet), then `motion.js compare`. Method, limits and the spec for her
  sketch: `docs/research/2026-11-02-keypose-from-sketch.md`.
- (f) **New figure or age**: `/usr/bin/python3 tools/character.py add <file.psd | PNG folder> --name <id> --title 中文 --age old`, then
  `/usr/bin/python3 tools/character.py check <id>` (report plus `characters/<id>/check.jpg`). Every motion and pose command then takes
  `--character <id>` (`node tools/motion.js make <clip> --character <id> --style old`, `node tools/pose.js sheet --character <id>`).
  A flat, unlayered drawing cannot become a figure; it is a pose reference for (e).

## Show Roger

- The GIF (or the compare GIF) in the side panel; the contact sheet when the difference is in a few frames.
- Plain, short Chinese: one line per variant in his words, a recommendation, one question. Say honestly when a variant is only
  different or worse; a quiet report is not a reason to call it better.

## Record and adopt

1. Append to `examples/character-parts-lab/clips/TUNING-LOG.md` (its header has the entry format): the prompt, the sheet or edit list,
   the variants, what the report said, your judgement, Roger's answer, the media.
2. When Roger picks one:
   - a tuned clip: apply its edit list with `rename` back to the canonical name and write `clips/<name>.json`, after freezing the old file
     (hard rules);
   - a new action: write it to `clips/<name>.json` under a new name (and a seated one's `<name>_in.json`), add it to
     `clips/LIBRARY.md`;
   - then `node tools/test_motion_tune.js && node tools/test_player.js && node tools/clip_check.js` (all pass; the walk's fingerprints
     in `test_player.js` must not change), `/usr/bin/python3 lab/build.py --review --actions`, the review GIF of a changed clip
     (`node tools/actions_review_media.js ../../docs/specs/ui-mocks/actions/actions-review.html ../../docs/specs/ui-mocks/actions <clip>`),
     the Swift sync below, and a commit on the current work branch (docs/progress.md names it) (`feat(examples): …`, English).

## Hard rules

- **The walk stays bit-identical** unless Roger asks for a walk change: never edit `lab/rig.js`'s walk or `walk-variants.json` from
  these flows; `node tools/test_player.js` checks the walk's fingerprints.
- **Never overwrite a canonical clip in `clips/` before Roger has chosen**; variants and new actions live outside `clips/` until then.
- **Freeze before replacing**: copy the old file to `docs/specs/ui-mocks/actions/tuning-examples/sources/<name>.before-<date>.json` and
  point the earlier examples' edit lists at it (`"source": "sources/…"`), or `test_motion_tune.js` stops reproducing them.
- **Swift goldens when a bundled clip changes or is added**: regenerate everything `tools/figure-rig/intake.py` regenerates (its
  docstring, step 4), not a part of it, or `intake.py --check` stays red. For a delivery folder that is one command from the repo
  root: `python3 -I tools/figure-rig/intake.py DELIVERY` (clips in `DELIVERY/clips/`; `--replace` to replace a lab clip of the
  same name). For a clip already written to the lab's `clips/`, run the same step by hand: `python3 -I
  tools/figure-rig/sync_clips.py`, `python3 -I tools/figure-rig/gen_art.py`, `python3 -I tools/watercolor-art/build_figure_parts.py`
  (needs numpy and Pillow), `node tools/figure-rig/export_clip_poses.js`, and `node tools/figure-rig/export_clip_poses.js
  --character <id>` for each of `test_elder`, `test_child`, `old` and `middle` (`intake.py`'s `GOLDEN_BODIES`; they write
  `tools/figure-rig/fixtures/lab-character-<id>.json`, which `CharacterGoldenTests` reads). Then `python3 -I
  tools/figure-rig/intake.py --check` (changes nothing; exits 1 when anything would regenerate differently) and
  `tools/figure-rig/ci-tests.sh --small-stack` (FigureRig's and SceneEngine's tests with 512 KB stacks, as CI runs them); commit
  the resources and fixtures with the clip.
- **Transitions are part of an action**: `node tools/motion.js audit --transitions [clip]` plays each clip in context (walk in, stop,
  act, walk on; seated clips through `sit_down` … `stand_up`) and ranks speed jumps, snaps, crossfade gaps, feet slipping, hands
  cutting through or popping out of the head; check a changed or new clip with it before showing Roger ("衔接不自然").
- **A raised near arm never folds back at the elbow** (Roger, 31 October 2026: "这个挠头还是反关节不合理"); in this side view a near
  hand at the head covers the face, so head gestures use the far hand (drawn behind the head) or keep the near hand low.
- **Joint by joint is not enough**: `stats` checks the side view (an arm past vertical with the wrist bent back, an elbow bent
  backwards, an arm across the face, a hand lost in the head), but look at raised frames large anyway.
- **Deterministic**: the same sheet or edit list gives the same clip byte for byte (`test_motion_tune.js` checks the worked examples).
- **No AI imagery.** The figure is the illustrator's art; the tools only move it or fit a skeleton to her drawings.
- **English in the repository** (code, comments, clip notes, sheets' notes, logs, commits); **Chinese to Roger**, plain and short. Clip
  `title`s and GIF labels are Chinese (they are for Roger).
- Publish only as CLAUDE.md allows: `claude/...` work branches may be pushed; never `main` without Roger's explicit approval.
