---
name: figure-motion
description: Change or create the Longroad figure's actions, poses and animation clips from a description in words, Chinese or English, and show the result. Use when Roger asks to adjust, retime, exaggerate, soften, naturalise or add a figure action, gesture or pose, e.g. "坐下再慢一点，手扶一下膝盖", "伸懒腰幅度大一点", "挠头太机械了，自然一点", "头低一点", "停久一点", "make the wave snappier", or names a clip in examples/character-parts-lab/clips/ (sit_down, sit_idle, stand_up, scratch_head, stretch).
---

# Figure motion from a prompt

Roger describes a change to the figure's motion in plain Chinese; you make it with the motion tools, look at it, measure it, iterate
until it reads natural, show him variants side by side, and record it. He does not want to drag keys in the editor himself.

Read first: `docs/handoffs/prompt-to-motion.md` (the vocabulary table, the principle checks, variants, how to show Roger) and, for the
clip format, `examples/character-parts-lab/clips/FORMAT.md`. Roger's taste: `docs/working-with-roger.md` ("要自然传神": natural before
striking; no hunched or furtive look; joints bend rather than swing).

All commands run in `examples/character-parts-lab/`. Node 22 with Playwright and Chromium and ffmpeg are in the cloud sessions; for
Python with Pillow use `/usr/bin/python3`.

## The loop

1. **Find the clip.** The canonical clips are `clips/*.json` (`sit_down` → `sit_idle` → `stand_up`, `scratch_head`, `stretch`; the
   library lane may add more and `clips/poses.json`). Work on a copy: an edit list whose `source` is the canonical name, written to a
   variant file outside `clips/` (scratch: `build/motion/`; examples kept for review: `docs/specs/ui-mocks/actions/tuning-examples/`).
   A new action: start from the closest clip or compose one by hand from `pose` keys (`node tools/motion.js poses`), then tune it.
2. **Measure before changing.** `node tools/motion.js stats <clip>`: its moves (numbered; the operations take `move` or the times), the
   channel ranges and speeds, and the checks. Map the prompt onto operations with the vocabulary table; let the findings decide what
   "自然 / 机械 / 僵硬" needs.
3. **Edit.** Quick tries: `node tools/motion.js tune <clip> retime --from 0.17 --to 0.93 --factor 1.3 + touch --on knee0 --at 1.0 --hold end
   --out build/motion/x.json --save-edits build/motion/x.edits.json`. Keep each variant as an edit list (`format: longroad-motion-edits`,
   with `prompt`, `source`, `name`, `title`, `note`, `edits`) and build it with `node tools/motion.js apply <edits> --out <variant>.json`.
   Later operations see the times earlier ones produced; put a retime that shifts everything last when other edits name times.
   Edit the JSON by hand for what no operation covers (swaps, draw order, events, springs, new IK targets); keep the editor's file
   format (`MT.clipJSON`) and the fps grid.
4. **Look.** `node tools/motion.js compare <original> <a.json> [<b.json>] --labels 原来,A（…）,B（…） --gif none --out build/motion` for
   quick rounds, then **read the contact sheet and the paths image yourself** (the Read tool shows PNGs): poses, silhouettes, a hand
   where it should be, arcs, dot spacing (slow in and out), speed spikes. A spike in a speed plot is often an elbow flipping in one
   frame (give the hand target a `fold`). Pull single frames from a GIF with ffmpeg when needed.
5. **Check.** `node tools/motion.js stats <variant>` (no new warnings; the prompt's problem gone) and
   `node tools/motion.js check <variant>` (schema, parser, `clip_check` lints with the canonical chain). Iterate from step 3 until it
   reads natural, not only until the checks are quiet.
6. **Show Roger** two or three variants beside the original: `node tools/motion.js compare … --name <slug> --out <dir>` (scene GIF in the
   Home picture's shape plus the contact sheet). Put the GIF in the side panel (the SendUserFile tool, or an artifact page for several
   images), never as a download. Plain, short Chinese: one line per variant in his words, a recommendation, one question; say honestly
   when a variant is only different or worse.
7. **Record.** Add an entry to `clips/TUNING-LOG.md` (its header has the format): the prompt, the variants with their edit lists, what
   `stats` said, your judgement, Roger's answer.
8. **When Roger picks one**, make it the canonical clip: apply its edit list with `rename` back to the canonical name (keep the title)
   and write `clips/<name>.json`. Then:
   - `node tools/test_motion_tune.js && node tools/test_player.js && node tools/clip_check.js` (all must pass; the walk's fingerprints
     in `test_player.js` must not change);
   - rebuild the pages: `/usr/bin/python3 lab/build.py --review --actions` (the editor copy and the actions review page in
     `docs/specs/ui-mocks/actions/`); revert the walk review page if only its embedded art changed;
   - regenerate the review GIF of a changed clip when Roger will look at it:
     `node tools/actions_review_media.js ../../docs/specs/ui-mocks/actions/actions-review.html ../../docs/specs/ui-mocks/actions <clip>`;
   - the Swift side: see the hard rules;
   - commit on the animation work branch with the log entry (`feat(examples): …` for clips and tools, `docs(…)` for docs; English).

## Hard rules

- **The walk stays bit-identical** unless Roger asks for a walk change: never edit `lab/rig.js`'s walk or `walk-variants.json` from
  this loop; `node tools/test_player.js` checks the walk's fingerprints.
- **Never overwrite a canonical clip in `clips/` before Roger has chosen**; variants live outside `clips/` until then.
- **Swift goldens when a bundled clip changes.** FigureRig bundles every clip in the lab's `clips/`
  (`/usr/bin/python3 -I tools/figure-rig/sync_clips.py`) and its tests replay goldens from
  `node tools/figure-rig/export_clip_poses.js`. When a canonical clip changes, run both from the repo root, then the FigureRig tests
  (`export PATH=/opt/swift-root/usr/bin:$PATH; tools/linux-check/run.sh --filter FigureRigTests`), and commit the resources and
  fixtures with the clip. A test that pins a clip's old timing may need the clip's name added to its list of retuned clips.
- **Keep the examples reproducible.** Before overwriting a canonical clip, copy the old file to
  `docs/specs/ui-mocks/actions/tuning-examples/sources/<name>.before-<date>.json` and point the earlier examples' edit lists at it
  (`"source": "sources/…"`), or `test_motion_tune.js` stops reproducing them.
- **Joint by joint is not enough.** Each joint can be within its limits while the arm still reads broken from the side: arms more than
  about 15 degrees past vertical overhead together with wrists bent back. Look at the raised frames large (`preview --gif plain`,
  then ffmpeg) whenever an arm goes overhead or behind the body.
- **No AI imagery.** The figure is the illustrator's art; the tools only move it. Do not generate images of the figure.
- **English in the repository** (code, comments, clip notes, logs, commits); **Chinese to Roger**, plain and short. Clip `title`s and
  GIF labels are Chinese (they are for Roger).
- Publish only as CLAUDE.md allows: work branches `claude/...` may be pushed; never `main` without Roger's explicit approval.
- Keep `motion.js` deterministic: the same edit list gives the same clip byte for byte (`test_motion_tune.js` checks the examples).
