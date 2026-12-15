# Figure animation: handoff

**Status, 14 December 2026: what this rig draws today.** The rig described here draws the figure on Release's classic Home,
in the onboarding example and in the painted widget (`SceneWidget`). The scene Home (Internal and Beta builds) and the
drawn-figure widget play the illustrator's figure as drawn frames instead, with no bone of the rig
([D-UI-21 and D-UI-23](../specs/ui-design-decisions.md)). For those, read [drawn-home.md](drawn-home.md) (the scene Home),
[drawn-ages.md](drawn-ages.md) (the drawn packs by age) and [widget-animation.md](widget-animation.md) (the drawn widget).

Status words, the open questions and the backlog checked against the code on 12 November 2026 (done items marked done). Updated
14 November 2026 (the action pruning, lane B: the trigger tables are FigureRig's `FigurePacks`, by the age drawn, the energy column
and SceneEngine 3.13.0's `recovering`; the walk stops now and then by age and energy; the check-in's tell replaces the dead long-seat
cue; SceneRendering 3.22.0; "Triggers" below and [the action pruning](../research/2026-11-14-action-pruning.md), section 10).
Updated 11 November 2026 (the figure branches reconciled on `claude/aesthetic-figure`: the main line's lively, never-stuck,
calm-handed figure of any body and `claude/run-cycle`'s run, ground seat, scarf, hair, joint lines and run arms in one line,
SceneRendering 3.19.0, on all three bodies Release draws (the child, the grown-up in his coat, the older man with his stepping cane); "Figure branches reconciled"; the calm hands: five of Home's picks slowed where a hand was fast; "Calm
hands"; before it, Home's figure lively and never stuck: a deeper breath and a breeze between picks, picks every few seconds from
more clips, the additive rule that popped `shift_weight`, a clock set back; "Home's figure lively and never stuck");
9 November 2026 (the figure visibly alive: every posture Home shows moves, picks within
seconds; the scarf hangs and the hair stays with the head, `claude/scarf-hair`: see
[the scarf-and-hair notes](../research/2026-11-09-scarf-hair.md) and "The scarf and the hair" below; sitting on the ground: resting
and reading sit on the hillside, `claude/sit-ground`; see
[the sit-on-the-ground notes](../research/2026-11-09-sit-ground.md); the run: running runs,
`claude/run-cycle`, [the run-cycle notes](../research/2026-11-09-run-cycle.md)); 8 November 2026 (the
integration and optimization pass: one moving-frame dispatch and one hold rule for both paths, the Metal player's decisions pure,
each picture its own posture state, no whole-player copies; "Efficiency, measurement and CI");
4 November 2026 (the figure alive: standing and resting breathe, the trigger table on, nine clips adopted; see
[the figure-alive notes](../research/2026-11-04-figure-alive.md)); 3 November 2026 ("Dropping in new animation", "Efficiency,
measurement and CI"; the other sections 31 October 2026). **Branch:** the work branch `claude/sleepy-meitner-fcf9up`, which has
held `claude/aesthetic` (the two figure lines reconciled, picture 2) since 11 November 2026; `main` has the one player since pull
request #5 (`7f087506`, 9 November 2026) and `claude/aesthetic` since pull request #6 (`515231d2`, 13 November 2026). The latest
Mac round is in [progress](../progress.md) ("Current state"). `claude/animation-main`
(31 October 2026: `claude/animation` with `main` merged in) is where the one player began; it is history now. Start here
when you pick up the figure's motion: the walk, the actions (sit, scratch, stretch, …), the illustrator's parts, and the
tools. Roger (the owner) said on 29 October 2026: "这个还需要很多改进": this is a working base, not a finished feature.

## The scarf and the hair (9 November 2026)

Roger, after a one-take video of every posture: "现在围巾动的很不自然，头发没必要动". The scarf's tail used to keep the PSD's painted
streaming direction (turned with the chest), with a spring on the chest's acceleration and a fixed 4° flutter; it whipped on sitting
down and standing up and flapped standing still. Now (lab `scarf` in `lab/rig.js`, Swift `ScarfModel`, matched within 0.01 px by the
goldens) it hangs from the knot under gravity, rests on the back standing, seated and reading, trails a little walking and about 40°
running (relative airflow), lags and settles on critically damped springs, never comes in front of the back's line, and drifts very
slightly; it is drawn behind the near arm. The hair and the tufts move rigidly with the head (`mix` 0; a clip may set `springs.hair.mix`
to ask for the follow-through). Checks: `tools/test_scarf.js` (lab) and `ScarfHairTests` (Swift); numbers and media in the notes.
The painted tail still reads when bent to hang; the illustrator's own `scarf_tail.hang` (rig v2's P2 list) would read better.

## For any agent: use this player for anything animated

Roger, 31 October 2026: "播放器你能调用就行，推到一个分支并告诉其他agent以后涉及动画可以调用". When a task touches the figure's
motion (an action, a pose, a trigger in the app, a new figure or age), **call what is on this branch; do not build another player**.
`main` had a second, older Swift player (`FigureActionPlayer` for clip format version 1, wired for the stretch after a focus session,
takeover branch `claude/sleepy-meitner-fcf9up`). `claude/animation-main` (31 October 2026) brought `main` in: it keeps this branch's
player (versions 1 to 3) with `main`'s API ported into it (`update(by:)`, `still(of:at:)` for widgets, `pose(handingOverTo:weight:)`,
the input checks) and `main`'s stretch after a focus session kept as Roger approved it. **Since pull request #5 (9 November 2026)
`main` has one player: this one.** Animation lanes now branch from the work branch `claude/sleepy-meitner-fcf9up` and merge back
into it; `claude/animation` and `claude/animation-main` stopped taking work (the first merge commit of `claude/animation-main`
lists how each of its 23 conflicts was resolved). `claude/animation` was kept for a while (a cleanup removed it once, on
31 October 2026, and it was pushed back); status, 14 December 2026: it was merged and has been deleted with the other merged
branches (review item D-18, [the review response](../reviews/2026-11-19-review-response.md)).

| To | Call | Where |
| --- | --- | --- |
| Play a clip in Swift | `var p = FigureActionPlayer()` (bundled clips: `FigureClipLibrary.bundled`), `p.play(clip: "wave")`, `p.advance(to: t)` (or `p.update(by: dt)`, the lab's steps), `p.pose()` (drawable parts) or `p.joints()` | `Sources/FigureRig/FigureActionPlayer.swift`; clip format versions 1–5 (version 5, `deform`, since 3 November 2026) |
| Pose a clip without a clock (widgets, Reduce Motion) | `FigureActionPlayer.still(of: clip, at: t)` (the lab's `evalStatic`) | `Sources/FigureRig/FigureActionStill.swift` |
| Hand a walk over after an action | `p.pose(handingOverTo: rig, weight: w)`; the focus-end stretch does it | `Sources/SceneRendering/RigPoseSource.swift` (`Stretch`, `Handover`) |
| Drive it on a screen clock | `FigureActionStage(program: .clip("sit_down") / .director / .triggers(table), states:, time:)`, `advance(to:)`, `cue(.focusEnded)` or `cue(.energyReported)`, `pose()` | `Sources/FigureRig/FigureActionStage.swift`, `FigureActionTriggers.swift` |
| Sequence actions by rules | `FigureDirector(states:, player:)`, `start()`, `fire("idle")`, `travel(to:)`; the table is `clips/states.json` (bundled) | `Sources/FigureRig/FigureDirector.swift` |
| See actions in the app | DEBUG launch arguments `-DVFigureClip <clip>`, `-DVFigureDirector YES`, `-DVFigureTriggers YES`, `-DVFigureAt <s>` (alone: a posture's clips stop that long after they start; the UI tests pass `-DVFigureAt 0`); Release plays the stretch after a focus session, the standing breath with its trigger table, resting and reading seated on the ground with theirs, and the run for running (4 November 2026, then SceneRendering 3.19.0) | `Sources/SceneRendering/RigPoseSource.swift`, backlog item 4 |
| Product triggers | on since 4 November 2026, per posture since 9 November 2026, per cell since 14 November 2026: `FigurePoseSources.packs` is `FigurePacks.product` (a table per posture for each `FigurePackCell`: the age drawn, `child`, `young` with no level, `middle`, `old`; the energy band; `recovering`; and the walk's stops, `FigureWalkBreaks`), each table played over its posture's hold (`FigureActionStage.Program.posture(_:triggers:)`), a new cell's taken in place; `nil` turns them off | `Sources/SceneRendering/FigurePoseSource.swift`, `RigPoseSource.swift`, `Sources/FigureRig/FigurePacks.swift`, `FigureActionStage.swift` |
| Make or change an action or pose from Roger's words | the repo skill `.claude/skills/figure-motion/` (on this branch); `node tools/motion.js make|tune|compare|audit`, `node tools/pose.js make|fit|save` | [prompt-to-motion.md](prompt-to-motion.md), `examples/character-parts-lab/clips/` |
| Bring in a new figure or age | `/usr/bin/python3 tools/character.py add <psd> --name <id> --age <age>`; every tool then takes `--character <id>`; then `gen_art.py` and `build_figure_parts.py`; a body that ships is drawn on its age's days (11 November 2026, the daily age), any body in DEBUG with `-DVFigureBody <id>` | [characters.md](characters.md), "Adding a figure to the app" |
| Bundle changed clips for Swift | `/usr/bin/python3 -I tools/figure-rig/sync_clips.py`, `node tools/figure-rig/export_clip_poses.js`, then the FigureRig tests; or all of it at once, `tools/figure-rig/intake.py` | `tools/figure-rig/` |
| Say what a posture plays (walk, drawn pose, clips) | one entry in `examples/character-parts-lab/postures.json` (`FigurePostures`), then `intake.py` | "Dropping in new animation" below |
| Take in a delivery (clips, art, postures) | `python3 -I tools/figure-rig/intake.py DELIVERY`; CI: `intake.py --check` | "Dropping in new animation" below |
| Draw the moving figure with Metal (DEBUG, the GPU mesh plan's P2) | launch argument `-DVFigureRenderer metal`; a frame as a mesh: `RigPoseSource.meshPose(for:)`; what the GPU draws: `FigureMeshArt.drawList`; when: `FigurePlaybackLoop` (the clock, the gate and the redraw check, call by call). Both paths go through one dispatch, `RigPoseSource.movingFrame(for:at:)` (a new branch goes there, once), and stop by one rule, `FigureHold` | `Sources/SceneRendering/FigureMetal*.swift`, `RigPoseSource+Mesh.swift`; `Sources/FigureRig/FigureMeshDrawList.swift`, `FigurePlayback.swift`; [mesh-p2](../research/2026-11-03-mesh-p2.md) |

The library: 25 actions (`clips/LIBRARY.md`) and 133 poses (`clips/POSES.md`). Every clip passes `node tools/motion.js audit`'s
side-view checks except those waiting on Roger (`clips/TUNING-LOG.md`).

Decisions are in [D-UI-16](../specs/ui-design-decisions.md) (and D-UI-13 for the art). Roger's taste for motion is in
[working-with-roger.md](../working-with-roger.md) ("Product taste"). The older timer-font widget work is a separate handoff,
[widget-animation.md](widget-animation.md).

## Where things stand

| Piece | State | Where |
|---|---|---|
| The illustrator's first PSD, cut into 20 parts at the joints | Done (24 October); the canonical figure | `examples/character-parts-lab/art/` (`parts.json`, `landmarks.json`) |
| Parts lab (JS skeleton, WebGL) | Done; the reference for all motion | `examples/character-parts-lab/lab/rig.js`, `figure-gl.js`, `template.html` |
| Normal walk | Roger chose **variant C** (+30 % stride, a quicker beat, a straighter stance leg) on 28 October | `examples/character-parts-lab/walk-variants.json` (`chosen: "C"`); README "Walk variants" |
| Run | **Built 9 November** (`claude/run-cycle`; Roger's look pending), in the app since SceneRendering 3.19.0 (11 November) on all three bodies: a jog of 171 steps a minute with a flight every step, played for the running posture in Release; a change of gait from and to the walk eases over 0.7 s with the feet planted; lab and Swift equal within 0.01 px. Draws 2.4 times the walk's strips (bent arms and knees): measure on a phone in the Mac round. The arms reworked the same day (Roger: "跑步姿势的手臂摆动很不自然"; `claude/run-arms`, numbered 3.12.0 on that line, shipped in 3.19.0): they swing against the legs from the shoulder, the hand from the hip to the chest (`armLead`) | `walk-variants.json` `runs.run`; README "The run"; `Sources/FigureRig/WalkSolver+GaitChange.swift`; [run-cycle notes](../research/2026-11-09-run-cycle.md), [run-arms notes](../research/2026-11-09-run-arms.md); GIFs and MP4s in `docs/specs/ui-mocks/actions/run/` and `run-arms/` |
| Swift rig `FigureRig` | Done: a pure port of the lab's walk, matching it within 0.01 px; Linux-tested | `Sources/FigureRig/`, `Tests/FigureRigTests/`, `tools/figure-rig/` |
| App renderer | Done: SceneRendering draws the 20 parts as adaptive strips (3 px tolerance, ~184 a frame) at 30 fps; widgets and Reduce Motion get a still. **GPU path (3 November 2026, phase P2 of the [GPU mesh plan](../research/2026-11-01-gpu-mesh-and-pacing-plan.md)):** behind the DEBUG switch `-DVFigureRenderer metal`, the moving figure as fixed meshes drawn by Metal on a `CADisplayLink` at 30 fps, posed at each frame's target time; Release unchanged; checked on Linux only, P3 ([checklist](../plans/2026-11-03-gpu-mesh-p3-checklist.md)) compares it on the Mac and a phone. **Since 3 November, both paths:** no frames while nothing moves, 15 fps under Low Power Mode or heat, signposts, a phone measurement script and a Linux CI job ("Efficiency, measurement and CI") | `Sources/SceneRendering/RigPoseSource.swift`, `WatercolorFigure*.swift`, `SceneAnimationClock.swift`, `SceneAnimationHold.swift`, `SceneEnergy.swift`, `FigurePartArt.swift`, `Resources/figure-part-*.png`; `FigureMetal*.swift` |
| **Mac validation** | The walk passed on `claude/walk` (29 October: 0 warnings in four configurations, 63/63 UI tests). The one player and the figure alive passed the merge-gate round on `61eb5240` (green: 4,881 tests, 98 UI tests, 0 warnings) and went into `main` as #5; the rounds on `59bff0a3` and `7ece488e` (9 and 10 November) were green. The run, the ground seat, the three bodies, the calm hands and picture 2 wait for the round on `32cb7966`. Frame rate and battery still need a device | command below |
| Actions: clip format and player | JS: format **version 2** (rig v2, below: `tin`/`tout`, look-at, more IK spaces, the step 2 slots, springs, pins), with motion lints; stand feet no longer drift or jump. **Version 3** (30 October, `claude/feet-relative`): feet by stance and relative foot targets, in both players. Swift: **versions 1 to 5** (3 on 30 October; 4, cyclic loops and `overlap`; 5, `deform`, 3 November) and rig v2, matching the lab within 0.001 px on 13 sequences and 144 stills; the frozen version 1 copies in `tools/fixtures/clips-v1/` stay as a back-compat test. Since `claude/animation-main` it is the app's **only** Swift player: `main`'s first port (version 1, 30 October) is retired, its API (`update(by:)`, `still(of:at:)`, `pose(handingOverTo:weight:)`) and input checks ported | `examples/character-parts-lab/clips/FORMAT.md`, `clip.schema.json`; `tools/figure-rig/README.md` ("Action clips") |
| Action editor | **v2** (30 October): graph editor, motion paths, pose library with mirror, auto-key, dopesheet tools, ghosts, a state-machine preview (`clips/states.json`), a checker, iPad touch, Chinese help. Driven in Chromium (desktop and iPad emulation), not yet in Safari or on an iPad | `lab/editor.html` + `lab/editor-*.js` → `build/action-editor.html`; copy and tour GIF in `docs/specs/ui-mocks/actions/` |
| Reference video → draft clip (Apple Vision) | Written; **never run on a Mac** | `tools/extract_pose.swift` + `tools/pose_map.js` |
| First clips | Prototypes on rig v2 with stand-ins cut from her parts (chest over pelvis at the waist, a scratching hand, closed eyes): `sit_down` → `sit_idle` → `stand_up`, `scratch_head`, `stretch` | `examples/character-parts-lab/clips/`, GIFs in `docs/specs/ui-mocks/actions/` |
| Motion library | **Drafts** (30 October): 133 key poses compiled from recipes (`clips/pose-recipes/` → `clips/poses.json`; the editor's pose panel loads them) and 20 common actions (breathe, nod, wave, yawn, look up, shade the eyes, cheer, pick up, tie a shoe, step forward and back, kick a stone, …), each with its use, key poses and the art it waits for; Roger has seen the first 15 | [`clips/LIBRARY.md`](../../examples/character-parts-lab/clips/LIBRARY.md), [`clips/POSES.md`](../../examples/character-parts-lab/clips/POSES.md), pages and GIFs in `docs/specs/ui-mocks/actions/library*`, `docs/specs/ui-mocks/poses/` |
| Illustrator's step 2 parts brief | Written and published privately for Roger; **waits on three answers from Roger** (below), then he forwards it | `docs/ui-artist/step2-parts-v2.html` (Chinese), `parts-v2-spec.md` (English), `parts-v2/` |
| Actions in the app | **Release: the stretch at a focus session's end** (Roger, 30 October, D-UI-16; `main`'s `RigPoseSource` path, from Home's `focusEnd`): the version 1 stretch Roger approved, played by the merged player, every part its own art as on `main`. **Since 4 November (Roger: "全面开干"; SceneRendering 3.8.0):** standing breathes (`idle_breathe` held, the layered idle at 1) with the trigger table over it (idle picks every 20–40 s, the stretch at a session's end while standing); resting breathed without picks and running and reading kept the drawn pose until 9 November ([figure-alive notes](../research/2026-11-04-figure-alive.md)). **Since 9 November (SceneRendering 3.10.0, the main line):** reading played the standing hold and its table, running the walk. The same day `claude/run-cycle` sat resting and reading on the ground (`claude/sit-ground`, [sit-on-the-ground notes](../research/2026-11-09-sit-ground.md)) and made running run: the procedural run (`WalkGait.run`), a change of gait from and to the walk with the feet planted ([run-cycle notes](../research/2026-11-09-run-cycle.md)); folding limbs keep their paint whole (the fold's turned-over strips first); that line reached the app in 3.19.0 (below). **Since 10 November (SceneRendering 3.12.0, "Home's figure lively and never stuck"):** a deeper breath and a breeze on the hold, the standing figure's first pick within 1–3 s, then one after every 3–8 s of the hold from ten clips, never one twice in a row, `shift_weight` back; each stage seeded by the second it starts. **The calm hands (SceneRendering 3.14.0, "Calm hands"):** the fast hands of `shade_eyes`, `wipe_sweat`, `yawn`, `stretch` and `scratch_head` slowed. **The two lines reconciled (SceneRendering 3.19.0, "Figure branches reconciled"):** each posture of clips plays its own trigger table: standing the lively table as it is; resting and reading, seated on the ground, at the pace 3.12.0 gave resting (2–5 s, then after every 5–12 s of the seat alone) with gestures that are right for a seated figure and keep the seat, the same deeper breath and breeze; no standing clip plays over a seat; the breeze moves the scarf through its hanging model and leaves the hair alone. **DEBUG preview** of any clip, the director or the standing figure's table on Home (`-DVFigureClip`, `-DVFigureDirector`, `-DVFigureTriggers`; 31 October, `claude/app-actions`) with the eye attachments and a strip budget | `Sources/FigureRig/FigureActionStage.swift`, `Sources/SceneRendering/RigPoseSource.swift`, `FigureActionClips.swift`; `tools/figure-rig/README.md` ("In the app") |
| Changing an action from Roger's words | **Platform done** (30 October, round 4): tune by words (`tools/motion.js` tune, apply, stats, audit with side-view checks), new actions from one sentence (beat sheets, `make`), age and mood styles, poses from words and from drawings (`tools/pose.js`), new figures from the illustrator's PSD (`tools/character.py`, retargeting, walks by age); the repo skill `.claude/skills/figure-motion/` runs every flow. Roger chose B for `sit_down` and `scratch_head`; `stretch_big_b2` waits on him | [prompt-to-motion.md](prompt-to-motion.md), [characters.md](characters.md), `examples/character-parts-lab/clips/TUNING-LOG.md` |

## How it fits together

```
PSD (Procreate) ──extract_psd.py──▶ art/original (her parts) ──joint_lines.py──▶ lab art (PSD px, joint lines softened)
                                        lab art ──build_figure_parts.py──▶ app images (×0.375) + FigurePartArt.swift
                                        │
                                        └──gen_art.py──▶ FigureRigArt.swift (boxes, landmarks)

walk-variants.json ─▶ rig.js (lab, JS)  ══ same maths ══  FigureRig (Swift) ─▶ FigurePose ─▶ RigPoseSource ─▶ Canvas
clips/*.json ─▶ createActionPlayer (JS)  ══ same rules ══  FigureActionPlayer (Swift) ─▶ FigurePose (+ attachments, order) ─▶ RigPoseSource
```

- **Coordinates.** Everything is in PSD pixels. Figure space has its origin at the ground point under the hip, for the walk and
  the drawn pose alike (`FigureOrigin`); x points the walking direction; y points down. `FigurePose` → `PartPose` (a part, back
  to front) → `StripPose` (a slice of the part image and its affine map into figure space).
- **Strips.** Bending parts are tiled adaptively per frame: a tile splits while its best affine misses the lab's curve bending
  by more than the tolerance. A part with several strips is drawn into its own layer, each strip with `.copy` under an aliased
  clip, so the translucent outline is not drawn twice at the seams (verified in simulation only).
- **State.** One `FigureRig` per walk (body, spirit, slope) behind a `Mutex`, advanced to the timeline's time (seconds since the
  reference date); stills come from `settledPose` and are cached. Every posture plays the rig (the postures manifest: the walk, the
  run, the standing breath, the ground seat); the PSD's own drawn pose is drawn only where a manifest entry says `drawn` (none
  bundled) or a posture's clips are missing.
- **Determinism.** No clock or randomness inside the rig; the JS player's randomness (blinks) is seeded.

## Clip player in Swift

`FigureActionPlayer` (branch `claude/player-v2`, from `claude/animation`, 30 October 2026; format version 3 on
`claude/feet-relative`, the same day) ports `createActionPlayer` with rig v2 rule for rule and reads clip format **versions 1 to
3**: stop on a foot plant, the one-step start, crossfades, IK after FK,
breathing, seeded blinks, follow-through, hair and scarf, and version 2's key slopes, additive references, weighted exits
(the same mulberry32 draws), the look-at, the hands' bone spaces with `rot`, `reach` and `fold`, the step 2 slots' swaps,
draw-order moves, foot locks (`pins`), per-bone springs (clips and `Options.springs`), the hair tufts' springs, `cut`,
`play(cut:)` and `reset`; and version 3's feet by stance (`footFront`, `footBack` in `ik` and `pins`, named by side when a clip
starts) and `relative` foot targets (offsets from the captured contact), so a kick, a step or a seated leg stretch moves a foot
from wherever the stand put it. Standing feet are pinned exactly at the stand's own foot points (version 1 clips too): no drift, no
jump at the hand-overs. A file that uses a key of a later version than it says is refused, as the lab refuses it.

- **Hand-over to the stand** (both players, 30 October 2026, `claude/feet-relative`): a clip that moves a foot the version 3 way
  leaves the stand with the foot further forward as its front, so after `step_forward` or `step_back` the stand stands under the
  feet; the stand moves before its next step (a root hand-over used to leave its hip behind for one step); and an additive clip
  hands nothing over. The last fixes backlog item 3's root jump: an additive clip with `layer.reference` that keyed `root.x` moved
  the stand and its pinned feet by its last root offset in one step (12 px in `t_nod`); now the offset fades out over the planted
  feet.

- **Matches the lab** within 0.01 px (in fact within the fixture's 0.001 px rounding: the worst joint differs by 0.0007 px) on
  thirteen sequences replayed step for step: the lab's five clips (sit → idle → stand up on 0° and 5°, scratch standing and
  seated, stretch), the frozen version 1 copies (`tools/fixtures/clips-v1/`, the back-compatibility check), four sequences over
  test clips in `export_clip_poses.js` that use every version 2 key, and three for version 3 (a test step, then `kick_stone`,
  `step_back`, `step_forward` and `shift_weight` on 5° from either stand; `sit_stretch_legs` over `sit_idle`; a relative target by
  side in root space and a stance lift cut short); with the same events, attachments in both art sets' names, draw order,
  look-at and locomotion at every step. Regenerating the fixture for version 3 left the nine other version 1 and 2 sequences and
  the director's runs bit-identical; only `v2_look_sway_nod` changed, after `t_nod`'s exit (the 12 px jump above).
- **Two art sets**: `pose()` draws the first PSD's 20 parts (what the app has; a clip's slot swaps show through the lab's
  aliases, `eye: half` as `features: eyesHalf`), and `slotPose()` the step 2 slots (`FigureSlot`) from the stand-ins until the
  illustrator's step 2 parts arrive: the pelvis and the chest rigid with a blend across the waist, the shoulder cap, the eyes
  and the mouth, each attachment's own image. `FigurePart` keeps its 20 cases: adding the slots to it would break SceneRendering's
  generated `FigurePartArt` switch and the renderer's resource check, so the slots are a type of their own until the art
  and `build_figure_parts.py` carry them. The slots' meshes match the lab's within 0.001 px.
- **Director**: `FigureStates` reads `clips/states.json` and `FigureDirector` runs it on a player as `createDirector` does
  (triggers, routes, automatic transitions, waits, seeded weighted picks); five runs match the lab's step for step. The
  triggers stay unwired; since 31 October `sync_clips.py` bundles the table beside the clips (`FigureStates.bundled`, for the
  app's DEBUG preview, backlog item 4).
- **Bundle**: `sync_clips.py` copies the lab's `clips/` again (both versions, and since 31 October `states.json`; other
  formats such as `poses.json` skipped), checked in the Linux check. `gen_art.py` also writes the step 2 images (boxes, painted cells) into `FigureRigArt`.
- **Engine output**: the player's output changed for version 1 clips too (the standing feet, up to 1.9 px at the ankles and
  6.4 px at the knees, as in the lab). In the app it draws only `main`'s stretch after a focus session in Release, where that
  shows as the far knee moving up to 5.5 PSD px against `main`'s first player (backlog item 4); no engine's output changes (the
  figure is drawn, not computed by an engine), so no version or fingerprint moves. The walk (`FigureRig`) is bit-identical:
  its scarf and bones keep their own paths.
- **From `main`'s first port** (merged on `claude/animation-main`, 31 October 2026): `update(by:)`; `still(of:at:)`, ported anew
  from the lab's rig v2 `evalStatic` and matched against it (144 stills); `pose(handingOverTo:weight:)` with
  `LabJoints.aboutOrigin`; and its input checks (a slope, gait, position, phase, fade, seat or time it cannot use; a clip value
  that is not finite or above 10⁶, a stage slope of 90° or more, an event the schema does not name). `main`'s goldens
  (`lab-clip-frames.json`, from the lab before rig v2) and its own sampling, targeting and stand solvers are retired.

Details, numbers and the lab's quirks: `tools/figure-rig/README.md`, "Action clips". The renderer and the triggers: backlog item
4, below.

## Commands

```sh
# Linux (cloud sessions): the rig's tests, the source guards, the art checks
export PATH=/opt/swift-root/usr/bin:$PATH
tools/linux-check/run.sh --filter "FigureRigTests|VitalsCoreTests"   # also runs gen_art.py --check
python3 tools/watercolor-art/build_figure_parts.py --check            # needs numpy and Pillow
tools/linux-check/app-typecheck/run-all.sh                            # App, Widget, SceneRendering on stub SDKs
tools/figure-rig/app-probe/run.sh check                               # RigPoseSource's pure files in a scratch package
tools/figure-rig/app-probe/run.sh clips --adaptive                    # each clip's strips and frame time as the app plays it

# The lab (Node with Playwright and Chromium; Python with Pillow)
python3 examples/character-parts-lab/lab/build.py --review --actions  # lab and editor → build/; review pages → docs/specs/ui-mocks/
python3 examples/character-parts-lab/tools/joint_lines.py --check     # her parts with the joint lines softened (docs/research/2026-11-09-joint-lines.md)
python3 examples/character-parts-lab/tools/make_standins.py --check   # the rig v2 stand-ins are up to date
cd examples/character-parts-lab
node tools/check_motion.js build/parts-lab.html                       # velocity kinks per variant
node tools/test_player.js && node tools/clip_check.js                 # the player, rig v2 and the walk's fingerprints; the clips, linted
node tools/test_motion_tune.js && node tools/test_pose_maker.js --editor && node tools/test_characters.js
node tools/editor_check.js build/action-editor.html                   # the editor, driven in Chromium (after build.py --actions)

# Roger's Mac: the validation round for this branch (about 50 minutes; CLAUDE.md's command)
cd ~/Longroad && git fetch origin && git checkout claude/animation-main && git pull --rebase && caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow

# Roger's Mac: a reference video → a draft clip
swift examples/character-parts-lab/tools/extract_pose.swift ~/Movies/sit.mov --name sit_down_draft
```

## Dropping in new animation

Roger, 3 November 2026: "动画出来马上能无缝接上". New clips, a posture's animation and the illustrator's painted attachments go in with
one command and no code; Release changes only where the postures manifest says so.

**What a delivery holds** (a folder; any of these):

| Path | What | Rules |
| --- | --- | --- |
| `clips/<name>.json` | clips from the lab (the editor, `motion.js make`, `keypose.js key`) | format `longroad-clip`, version 1 to 5 ([FORMAT.md](../../examples/character-parts-lab/clips/FORMAT.md)); `name` lower_snake_case and the file's name; a seated clip says `entry.posture` and `exit.posture`; a posture's hold loops (`loop`, best `cyclic`) |
| `postures.json` | what postures play: `{"figure": "young", "postures": {"reading": {"plays": "clips", "enter": "sit_down", "hold": "sit_idle", "exit": "stand_up", "still": {"clip": "sit_idle", "t": 1}}}}` | postures `walking`, `standing`, `running`, `reading`, `resting`; `plays` is `walk` (walking only), `drawn` or `clips`; merged into `examples/character-parts-lab/postures.json` |
| `attachments/<part>@<name>.png` | her painted attachments of the first PSD's parts (`hand_near@open.png`, `features@eyesClosed.png`) | in the part's box on the 2571 × 1668 canvas (or a box of its own under `attachments` in `art/parts.json`); they replace the stand-ins of the same name |
| `*.psd` or `art/` (layer PNGs) | layered art | layers named as [parts-v2-spec.md](../ui-artist/parts-v2-spec.md), sections 3–8 (`hand_near.open`, a `pivots` layer); checked with `extract_psd.py --check`; with `--figure <id>`, registered as a new figure (`character.py add`) |

**The command:**

```sh
python3 -I tools/figure-rig/intake.py ~/Downloads/delivery [--figure old --title 老人] [--replace] [--no-tests]
python3 -I tools/figure-rig/intake.py --check     # CI: changes nothing; exits 1 when anything would regenerate differently
```

- It validates before it writes anything: the clips through the lab's `clip_check.js` together with the lab's clips, the versions the
  app reads (a clip that would replace another of its name needs `--replace`); the art through `extract_psd.py --check`; the
  attachments' names.
- It copies the clips into the lab's `clips/` and the attachments into `art/attachments/`, and merges the postures.
- It regenerates, deterministically: `sync_clips.py` (the bundled clips and `Resources/postures.json`, checked against the clips:
  every name exists, a hold loops), `gen_art.py` (`FigureRigArt.swift`), `build_figure_parts.py` (`FigurePartArt.swift`,
  `figure-parts.json`, the part images; needs numpy and Pillow) and `export_clip_poses.js` (the lab goldens: every clip's stills, so
  the Swift player is held to the lab's on the new clips).
- It runs `test_player.js` and `run.sh --filter FigureRigTests`, and prints the changed files.

**In the app:** `RigPoseSource` asks the manifest what the request's posture plays (the bundled manifest: standing holds
`idle_breathe` since 4 November 2026; resting and reading sit on the ground since 9 November 2026, `sit_ground_down`, then
`sit_ground_idle` or `read_ground_idle`, then `sit_ground_up`; since 9 November running plays `run`, the procedural run, on the
walk's rigs: walking and running change gait on the rig shown, and leaving the run slows it to the walk before a blend; no bundled
posture draws the drawn pose). A `clips` posture runs on a stage
(`FigureActionStage`'s `posture` program): `enter`, then `hold`, held while the posture lasts (an enter whose chain settles in
another seated loop has the hold played over it after `sitBeforeClip`, 1.5 s: reading rests a moment before the book comes up); on
leaving, the hold is released and `exit` plays (unless the hold's own `exit.next` is it) until the figure stands, and then the next
posture blends in over 0.5 s; a loop the enter's chain reaches after the posture was left is released too. Two postures with the
same `enter` and `exit` (resting and reading) change over on the same stage without standing up (`FigureActionStage.change`), which
takes the new posture's table and cuts a pick of the old one. Each posture of clips plays its own trigger table
(`posture(_:triggers:)`, `FigurePostureTriggers`): picks over the hold while the figure idles (over a seated hold only clips that
keep the seat, `FigureActionStage.keepsSeat(_:over:)`), the cues the hold accepts, nothing during a change's blend
(`quiet(until:)`) or once it is left (a pick still playing is cut). A hold that stands plays with the layered idle at 1
(`FigureActionStage.standingIdle`).
Widgets and Reduce Motion draw `still`. Every posture change blends (the drawn pose as a skeleton, `FigureRigFrame.drawn`), except one
into or out of the stretch after a focus session, which still cuts. An entry whose clips the bundle lacks plays the drawn pose.

**Afterwards, look at:** the printed changes (only the paths you expect); the fixtures' diff (new stills only, no changed sequence);
`node tools/motion.js compare <clip>` GIFs for Roger; after a postures change, `tools/figure-rig/app-probe/run.sh check`, whose
`release-poses` digests then report that posture's cases as changed (expected; regenerate `tools/figure-rig/fixtures/release-poses.txt`
with `run.sh release-poses` once Roger approves).

**Still needs Roger's eyes and the Mac:** any manifest change (it changes what Release draws); new clips in the lab before they are
wired; the Mac round (`SceneRenderingTests`, the UI tests' screenshots) and a look on a phone.

**Data alone since 10 November 2026:** a figure with art of its own (an age version) is registered in the lab, and
`gen_art.py` and `build_figure_parts.py` give the app its tables and images; FigureRig measures it, walks it, retargets every clip
onto it and draws it in its own slots, and a DEBUG build draws it on Home (`-DVFigureBody <id>`; [characters.md](characters.md),
"Adding a figure to the app"). Release draws the first PSD until the choice of body is wired (`FigureBodyCatalog`). The reference's step 2 slots
(`slotPose()`) are not drawn in the app. (The GPU mesh applies `deform` since the GPU lane's merge: `MeshDeformTests`.)

## The figure visibly alive (9 November 2026)

> **History (marked 20 November 2026, the outside review's F-22).** This section and the next two record what Home played on
> 9–11 November 2026. Their tables (`FigureActionTriggers.recommended`, `resting`, `FigurePostureTriggers.older`), picks
> (`look_around`, `look_up_sky`, `nod`, `shrug`, `kick_stone`, ...) and the cane put down behind the seat were replaced by the
> action pruning (14 November 2026: `FigurePacks`, the cells by age, energy and recovery; `docs/research/2026-11-14-action-pruning.md`
> section 10) and product v3's seated stick on the shoulder (`SeatedCane.swift`). What plays now is `FigurePacks`' type doc and
> "Where things stand" above.

Roger, on TestFlight 1.0.0 (1567.2, a Release `Longroad Beta` build of `main` at `7f087506`, iPhone 17 Pro, Reduce Motion off):
"现在首页还是没在动，你尝试让它动起来我看看", the figure "灰色完全不动", and "笔记展开的时候，它也可以继续动". His Home at 8:58 that
morning: the figure gray (the sketch style), at u = 0, in the PSD's still stride with a small book in the far hand, which is the
reading posture. SceneRendering 3.10.0, on `claude/sleepy-meitner-fcf9up` (not pushed; it needs Roger's eyes, the Mac round and a
phone).

**Why it looked still (Release, before this change):**

| State | Moves in Release? | Why |
|---|---|---|
| reading (sedentary 10 min or more, before bedtime − 30 min; most of a seated day) | still | the manifest drew the PSD's stride with its book, and the clock held the frame |
| running (exercising) | still | the drawn stride, held |
| standing (unknown, the watch's heart rate older than 15 min; or seated under 10 min) | barely | the breath moves the head about 2 pt and the hands 3 pt in 10 s (a 110-pt figure); picks every 20–40 s, a quarter of them the breath itself; a fresh stage (every cold launch, seed 1) showed its first visible pick at 63 s, and a return from the background waited a whole 20–40 s |
| resting (bedtime − 30 min, after exercise, a Recover morning) | barely | the breath alone, no picks |
| walking | moves | the walk |
| the sketch states (first run, a calibrating body age, low watch wear, locked) | as the posture | the same clock and pose source; the sketch is gray (saturation 0), its lower half faded to 0.45, the whole at 0.55, which hides the breath |
| Reduce Motion, a widget, critically hot | still, by design | `SceneRenderContext.resolved(reduceMotion:energy:)` |
| Low Power Mode, seriously hot | moves at 15 fps | `SceneEnergy` |
| the app not active, a full-height sheet, the figure's canvas scrolled out of view (Notes open) | paused, by design | `SceneAnimationClock`, `HomePictureCover`, `SceneViewport`; it resumes from the clock's time |
| DEBUG only (`-DVFigureAt`, the previews) | n/a | Release compiles none of it |

Roger's own case was reading, gray because his body age was still calibrating (`SceneComposer`: `.figureSketch` with
`.lockedBody`). Neither of these is a data fault.

**What Home plays now:**

- **Standing and reading** (one stage: a change between them is no change): the breath, and within 2–5 s of the stage starting
  or the figure coming back into sight, then every 6–15 s, a seeded pick of `look_around` (weight 2), `look_up_sky`, `deep_breath`
  or `nod` (`FigureActionTriggers.recommended`, `firstWait`, `FigureIdleSchedule.isFresh`, the stage's catch-up re-arming from the
  return). Each moves the head or the hands 5–17 pt on Home. The cues are unchanged: a stretch when a session ends while the figure
  stands, and the long-seated head scratch on a seated hold only. Reading draws no book (`WatercolorFigureStyle`: the book belongs to the drawn
  pose; the stand hides the far hand behind the near arm, and the picks would swing it).
- **Resting:** its own table, `FigureActionTriggers.resting`: within 3–6 s, then every 8–18 s, `deep_breath` (weight 2),
  `look_up_sky`, `look_around`, `yawn`.
- **Running:** the walk (walk set C, in place, as walking on Home), until a run cycle exists. `FigurePostures.walkingPostures`
  allows it; the walk's stretch after a session applies to it too.
- **Walking**, the stretch after a session, the widgets and Reduce Motion: as before (reading's still is the stand, running's the
  walk's contact pose).
- **Not picked any more:** the breath itself (it showed nothing), and `shift_weight`: started over the breath it pops the whole
  upper body about 57 PSD px (5 pt on Home) in one frame, 0.27 s in, on the code before this change too (an additive clip, layer
  reference `stand`, over the held override `idle_breathe`). Fixing that layering is the player's work (done on 10 November
  2026, the next section); until then the clip stays out of the tables (`ActionStageTests.picksOverTheBreath` holds every
  product pick under 20 PSD px a frame).
- **Cost:** no posture of the bundled manifest holds its frame any more, so Home draws at 30 fps (15 under Low Power Mode or heat)
  whenever the figure is in sight, as a walking Home always did (0.3–0.4 ms a pose on Linux; measure on a phone with
  `tools/figure-rig/measure-device.sh`).

**Notes open:** opening Notes scrolls the verdict's card to the top (`HomePage`, mock D); in the Mac round's `home-more`
screenshot (`docs/ui-screenshots/`) only the hill's lower part shows under the status bar and the figure is above the screen, its
canvas (`WatercolorArt.figureCanvas`) out of the scroll view's viewport, so the clock pauses, as for any figure scrolled out of sight. Scrolled
back with Notes still open, the figure moves again at once and, since this change, picks within 2–5 s. Nothing in the pause rule
stops a figure that can be seen. Keeping the figure in view while Notes is open is a layout choice (where the opening scroll
stops), the Notes layout's, for Roger.

**Still to come:** a seat in the art, then a seated rest and a seated reading hold with the book (a reading clip the figure-motion
skill can make for Roger to choose); a run cycle (a clip) and the spec's headband (art); `shift_weight` over a held breath (done on
10 November, the next section).

**Media** ([`alive-2/`](../specs/ui-mocks/actions/alive-2/index.html), each at the app's 30 fps): the gray sketch figure as Home draws it
with no data yet, in the picture of Roger's screenshot (dark, flat, u = 0, reading), before and after; standing before and after; a close-up of standing and resting; resting in
the dark appearance; running before and after. Made with `tools/figure-rig/app-probe/run.sh export-home OUT.json SCRIPT
[--slope TIER] [--before]` and `python3 -I tools/watercolor-art/render_figure_home.py` (commands in its README).

## Home's figure lively and never stuck (10 November 2026)

Roger, on TestFlight 1.0.0 (1594.2, iPhone 17 Pro, Reduce Motion off), the evening after "The figure visibly alive": "不够在手机里
活动度，感觉有时候卡住了也不确定" (not active enough on the phone; it sometimes feels stuck). SceneRendering 3.12.0; a lane's worktree off
`claude/sleepy-meitner-fcf9up` at `e02e92d8`, not pushed; it needs Roger's eyes, the Mac round and a look on the phone.

**What made it look stuck** (measured on Linux through Release's pose source, `app-probe run.sh export-home`, 30 fps, Home's scale
of about 0.095 pt per PSD px):

| Cause | Evidence | Fix |
|---|---|---|
| Between picks the figure barely moved | standing for 60 s: picks at 4.0, 19.3, 35.3 and 51.5 s, the breath alone 73 % of the time; then the hands drifted 3–4 pt over 10 s (about 1 pt/s, 0.15 mm/s on the phone) and the scarf fluttered about 1.4 pt at 1.4 Hz: below what reads as motion at a glance | a deeper breath and a breeze on the hold; picks every few seconds from more clips (below) |
| `shift_weight` popped | the player dropped the clips under an instance that had fully faded in, additive or not, so the held `idle_breathe` vanished in one step as the additive shift finished its fade in: a 31 PSD px kick at the player (the 9 November note measured 57 px at the face) | an additive instance covers nothing, in both players (`stepActions`, `rig.js`); `HomeLivelyTests.additiveOverTheHold` |
| A clock set back froze the figure | a stage ignores a time before its own (its clock never runs backwards), so a device clock moved back by hand or by the network drew the stage's last pose until the clock caught up: a minute back, a minute still | `RigPoseSource.Staged.offset`: further back than 0.25 s, the stage goes on from where it was; app-probe `check` ("home alive") and `RigPoseSourcePostureTests.stageClockAndSeed` |
| The same order every launch | every stage had seed 1, so every cold start of Home did the same picks at the same seconds | a posture's stage is seeded by the second it starts (`Staged.seed(startingAt:)`); a frozen stage (the UI tests' `-DVFigureAt`) keeps seed 1 |

**Audited, no defect:** the no-redraw rule (`Caches.settles` is false for a posture's moving clips, so the breath is never held; the
clock's hold replays unchanged); a frame's cost (Release's pose source at most 1.3 ms a frame at 30 fps on Linux, optimized, with the
first stills of a pick; no main-thread hitch); the return from the background (the stage simulates the last 2 s of the gap and picks
within a first wait); sheets, scrolling, Notes and the app going inactive (the clock's pause rules: any part of the figure's canvas in
the scroll view's viewport keeps it running); posture changes (a pick is cut on leaving, the figure stands within about 0.5 s, then the
0.5 s blend; `ActionStageTests.leavingCutsThePick`); a data refresh (the posture's stage is kept through a new body, spirit or slope, no
reset); the 15 fps path (the same function of time, sampled half as often); every pick over the hold kicks no more than the clip on its
own (`HomeLivelyTests.picksOverTheHold`).

**Not fixed, for Roger:** some approved clips move a hand fast by design, and over the hold no faster than alone: the far hand's
largest change of step in one frame is 52 PSD px in `shade_eyes` (at its start), 73 in `wipe_sweat`, 43 in `yawn` (the hand turning
about 100° in 0.1 s as the arm goes up), 32 in `stretch`, 22 in `scratch_head`, against 1–21 for the other picks. Calming them is a
clip tune Roger chooses (the figure-motion skill; done the same day, "Calm hands" below). Also, a posture's stage keeps the slope it started with until the posture changes, so
on a day whose data changes the slope tier while Home is open the feet can stand a little off the new ground line (not a freeze; not
measured on a device).

**What Home plays now** (FigureRig's `FigureActionTriggers`, `FigureActionStage`; the player's opt-in options, also in the lab):

- **The hold** (standing, reading and resting): `idle_breathe` with the layered idle at 1 (as before), the breath at depth 2
  (`FigureActionStage.standingBreath`: the shoulders and the hanging arms rise and fall about 1.5 pt each breath, about 4 s) and a light
  breeze at 1 (`standingBreeze`): a gust from three slow sines (7.3, 4.1, 13.9 s) leans the scarf's tail back towards level by up to 9°
  and waves it slowly (5°, 0.55 Hz, more in a gust) over its own fast flutter, and lifts the hair's tips back (2.5°, with a 0.9 Hz
  flutter, through the hair's spring). In every second of the hold some joint moves at least 1.5 pt (the scarf's tip; about 3.3 pt
  on average); calm: no joint's step changes by more than 3 PSD px from one frame to the next. Blinks were already drawn (the stand-in
  closed eyes, every 3–6 s).
- **Standing and reading** (`FigureActionTriggers.recommended`): the first pick within 1–3 s of a stage starting or of the figure
  coming back into sight, then one after every 3–8 s of the hold alone, never the same clip twice in a row (`FigureIdleSchedule`):
  `look_around` and `shift_weight` (2 each; the shift back as a slow weight sway), `look_up_sky`, `deep_breath`, `nod` (1 each),
  `shrug`, `scratch_head`, `shade_eyes` (0.75), `kick_stone` (0.5; its foot comes back where it stood) and now and then `stretch`
  (0.25). About one pick every 9–10 s, the figure in a pick about a third of the time. The cues as before.
- **Resting** (`FigureActionTriggers.resting`): within 2–5 s, then after every 5–12 s: `deep_breath` (2), `shift_weight` (1.5),
  `look_up_sky`, `look_around`, `yawn` (1), `wipe_sweat` (0.75), `nod` (0.5).
- **Unchanged:** walking, running, the stretch after a session, every still (widgets, Reduce Motion, critical heat: the breath's first
  frame, which has no breeze), the stages frozen for the UI tests, and the player's defaults (breath 1, no breeze: every lab golden but
  the one below is bit-identical).

**Cost and power:** Home's policy is as before: 30 fps while any of the figure's canvas is in sight (15 under Low Power Mode or serious
heat, the still at critical heat), nothing while the app is not active, under a full-height sheet or with the figure scrolled out of
sight. No posture of the bundled manifest held its frame before either, so the redraw rate is unchanged; the breeze adds two sines
and a few multiplies a step. On the phone, measure with `tools/figure-rig/measure-device.sh --phase home` (and `--phase lowpower`):
CPU per second, the `pose` and `draw` signposts, hitches and energy impact on a standing Home, against the November rounds.

**Lab and goldens:** `lab/rig.js` gains `breath` and `breeze` and the additive rule (FORMAT.md, "Player" and the layering
paragraph); `export_clip_poses.js` a sequence `opt_home_breath_breeze` (the hold with both options, `shift_weight` over it, a nod,
walking on), matched by the Swift player within 0.0007 px; the one existing sequence that layered an additive clip over a clip on
its own track still fading, `v2_look_sway_nod` (`t_nod` over a fading `t_sway`), moved by up to 0.46 px from step 1176.
`release-poses`: the moving standing, reading and resting cases and the two "home" cases changed; every other case as before.

**Media** ([`figure-lively/`](../specs/ui-mocks/figure-lively/README.md)): Home's figure before (TestFlight 1594.2) and now, 60 s
standing and 30 s resting at Home's size by day, and a close-up on the night picture.

## Figure branches reconciled (10–11 November 2026)

`claude/aesthetic-figure` holds both lines: the main line's lively, never-stuck, calm-handed figure of any body and the older man
with his cane, and `claude/run-cycle`'s run, ground seat, hanging scarf, still hair, softened joint lines and run arms. Progress
has the entry ("Figure branches reconciled") with the numbers; the merge commit messages (`54aa7619`, `905b24db`, and the merge of
`cc7e8e46`, `4243a8a4`) record each decision.

- Standing keeps the main line's table, breath and breeze; running plays the run on any body; resting and reading sit on the ground
  with seat-safe picks at resting's pace; the breeze drives the hanging scarf, never the hair; everything per body (`FigureBody`,
  `RigSkeleton`, `ClipRetarget`).
- **The cane with the run and the seat.** `RigSkeleton.holdArm` (and the lab's) is the last word on the near arm. Running, the
  hold is the walk's pose (the run is the walk solver with another gait). Seated, he puts the cane down: it stands on the ground behind his hips and his hand is free (open question 5; `GroundSitTests`). The older
  body plays `FigurePostureTriggers.older`: his own standing table, and the seats' tables as they are (a standing pick over a seat
  is refused by the stage). The near hand never pushes off the ground when he sits down or stands up; the cane is his support.
- **Three bodies in Release** (main line 3.16.0 to 3.18.0: the morning's age picks the body). Everything above runs on each, on its
  own skeleton. The older man's stepping cane keeps version 1's pose in the run (`WalkGait.isRun`; planted at a run's stride it would
  vault him), his far arm, still in the walk, swings in the run, and on the seat the cane stands behind him. The
  grown-up's coat (`skirt`) follows both legs by the main line's binding in the run and on the ground seat. A hand that an IK target
  leaves under the ground (the grown-up's far hand at 0.7 s of `sit_ground_up`: his arm is longer against his body) is rested on the
  ground after the hands are reached (`ClipRetarget.restHands`; lab: the pass after `hands`).
- Open questions (see below, 5 and 6).

## Calm hands (10 November 2026)

Roger, 10 November 2026: "可以", to the recommendation of "Home's figure lively and never stuck" to slow the fast hand moves of
five clips Home plays as idle picks ("slow them, it looks calmer"); he chose them as the canonical clips before they were made.
SceneRendering 3.14.0; a lane's worktree off `claude/sleepy-meitner-fcf9up` at `6823efe7`, not pushed; it needs Roger's eyes, the
Mac round and a look on the phone.

**The rule.** The 1 November smoothness round slowed clips until no point stepped more than 95 PSD px between two 30 fps frames
(about 100). That is too loose here: what showed was a hand flicking (its step changing a lot in one frame), and `stretch` (82 px)
and `scratch_head` (77 px) already passed it. The same rule in form, on the measure the lively lane used
(`HomeLivelyTests.largestKick`: a joint's change of step from one frame to the next, the clip alone from the stand): only the
key-to-key stretches where it is over **20 PSD px** (about 2 pt on Home; the other picks give 1 to 21) are lengthened, a whole
frame at a time, until none is; no pose, key or beat changes. A hand target's weight ramp is lengthened as one stretch: split, it
moved the far hand's draw-order switch into the head's outline. `HomeLivelyTests.picksOverTheHold` now holds every product pick to
21 PSD px on its own.

| Clip | Largest change of step (PSD px) | Largest step (px) | Length | What is slower |
| --- | --- | --- | --- | --- |
| `shade_eyes` | 51.6 → 19.8 | 127 → 74 | 3.8 → 4.33 s | the swing up to the brow 0.43 → 0.77 s, the way down 0.53 → 0.73 s; behind the head again one frame later (outside its outline) |
| `wipe_sweat` | 74.5 → 19.4 | 112 → 75 | 2.57 → 3.07 s | the rise to the brow 0.67 → 0.83 s, the drop after the wipe 0.43 → 0.77 s; behind the head one frame later |
| `yawn` | 42.6 → 19.2 | 103 → 68 | 4.5 → 4.73 s | the hand's last move to the mouth (it turned about 100° in 0.1 s) 0.23 → 0.37 s; its release one frame and the drop two longer |
| `stretch` | 32.0 → 19.7 | 82 → 82 | 3.5 → 3.6 s | the arms' first drop after the tremble 0.1 → 0.17 s, their settle a frame longer; the tremble as it was |
| `scratch_head` | 22.1 → 19.1 | 77 → 73 | 3.13 → 3.23 s | the drop from the head 0.33 → 0.4 s, the settle a frame longer |

Over Home's hold (the Swift player, `HOMELIVELY`): 20.0, 19.3, 19.7, 19.7 and 19.0 px. The lab's checks, the variants and the
edit lists: `examples/character-parts-lab/clips/TUNING-LOG.md` (2026-11-10) and `docs/specs/ui-mocks/actions/tuning-examples/calm-hands/`;
the clips before: `tuning-examples/sources/<clip>.before-2026-11-10.json`. Left as reported there: `stretch` gains one velocity
break of 65 px/s (just over the smoothness tool's 60 px/s floor) where the far arm starts down, and `scratch_head`'s `stats` flags
its last settle as four bones stopping together (the same settle as before, now counted as a move of its own because the drop's
peak is lower).

**Release's focus-end stretch is not this clip.** A walking or running figure at a focus session's end plays the frozen version 1
stretch (`Sources/SceneRendering/Resources/figure-clip-stretch.json`, the lab's `tools/fixtures/clips-v1/stretch.json`), which is
unchanged. It has the same fast hands, more so: 64.0 PSD px change of step and a 141 px step as the arms come down at about
2.1 s (the library's `stretch` before 4 November measured the same). Calming it, or playing the library's calm stretch there, is
a change to Release's focus end (the `focus end, stretch and walk` digest, `RigPoseSourceStretchTests`): Roger's call.

**What moved** (everything else bit-identical): FigureRig's bundled `shade_eyes`, `wipe_sweat`, `yawn`, `stretch` and
`scratch_head`; the lab goldens (`lab-clip-poses.json`: the sequences `scratch_standing`, `scratch_seated`, `stretch` and
`opt_c2_weights`, which play these clips, from the frame each starts, and the three stills of each of the five clips, at fixed
shares of its length; `lab-director.json`: `stretch_go`, `idle_picks`, `walk_scratch_stop`; the test bodies' goldens: their
`scratch_standing` and `stretch` and the same stills); the mesh golden `stretch, hands highest` (its frame, picked by the hands'
height, 57 → 58; `mesh-probe/MeshProbe.swift` also builds again against the per-body skeleton); `release-poses`: the two "home"
cases, whose first 20 s pick some of these clips; the moving standing, reading and resting cases, every still, walking, running,
the focus-end stretch and the walk's change of body as before. The lab's review pages and the review GIFs of the five clips are
redrawn.

**Media** ([`figure-calm-hands/`](../specs/ui-mocks/figure-calm-hands/README.md)): each clip before and after on Home's figure, a
close-up at the app's 30 fps.

## Efficiency, measurement and CI

3 November 2026. Built on the `Canvas` path and carried into the GPU lane's Metal path (its P2 note) when the two merged.
SceneRendering is now 3.7.0 (3.6.0 was the Metal path).

- **No redraw when nothing moves** (`SceneAnimationHold`, `Sources/SceneRendering/SceneAnimationHold.swift`). After a frame whose pose
  the source says is settled (`FigurePoseSource.isSettled(_:)`; `RigPoseSource`: the drawn pose, no posture change under way, no
  actions, the trigger table not counting a seated figure), while the figure does not travel (`Travel.moves(after:)`),
  `SceneAnimationClock` shows that frame as a plain view with no timeline under it. It draws again when the figure layer's request
  changes. The first frame after the hold carries `FigurePoseRequest.resumesHold`, so the pose source counts the held pose as shown
  until then, and a posture change blends from it as before. Out of sight the hold ends and the clock pauses as it always did. A
  new pose source that can stand still implements `isSettled`; the default is false (every frame). The proof is a replay of a
  scripted Home with every frame and with the hold (`SceneAnimationHoldTests`, `app-probe check`): every drawn frame identical,
  every frame left out the frame on screen. A posture of clips (the manifest's `clips`), the walk, a stretch, a blend and
  actions never hold, so since 4 November 2026 a standing or resting Home draws every frame as a walking one does (about 0.33 ms a
  frame on Linux, 133 strips: the figure-alive notes); a drawn reading figure holds, with the trigger table on too. The Metal path's
  display link stops by the same rule: since 8 November 2026 one rule, `FigureHold` (the pose settles, read with the frame under
  its lock by `RigPoseSource.movingFrame(for:at:)`, and the figure does not travel), asked by `WatercolorFigureLayer` and
  `FigureMetalScene` alike. Its first frame after a hold in sight carries `resumesHold` (`FigurePlaybackGate.resumesHold`). A DEBUG
  preview past its freeze holds on both paths (past the freeze neither the stage nor its strip budget changes).
- **Low Power Mode and heat** (`SceneEnergy`): 30 fps; 15 fps under Low Power Mode or at `.serious`; the still at `.critical`,
  applied by `SceneRenderContext.resolved(reduceMotion:energy:)` as Reduce Motion is. The app reads `ProcessInfo` when it appears,
  on its notifications and each time it becomes active (`App/Root/SceneEnergyObserver.swift`, through the pure
  `SceneEnergy(lowPowerMode:systemThermalState:)`) and sets the environment's `sceneEnergy` at the root. The Metal path's display
  link asks for the same rate (`FigureMetalPlayer.rate(for:)`, `FigurePlayback.FrameRate.every`: exactly 30 or 15), and the gate's
  `isAnimating` pauses it at the still.
- **Signposts** (`FigureSignposts` on `SceneRenderingSignposts.figure`; subsystem `com.longroad.app`, category `figure`): `pose`,
  `draw`, `hand-over`, `held`, `paused` and the `rate` event, in every build. The Metal path adds `encode`.
- **On a phone:** one checklist in two parts. P0, today's `Canvas` path from an optimized build:
  `tools/figure-rig/measure-device.sh` (`tools/figure-rig/README.md`, "Measuring on a phone"). P3, `Canvas` against Metal:
  [the GPU mesh P3 checklist](../plans/2026-11-03-gpu-mesh-p3-checklist.md), whose traces the same summariser reads. Roger connects
  the iPhone to the Mac mini; the cloud session runs the commands through Remote Control.
- **CI:** `.github/workflows/figure-linux.yml` (Ubuntu): `tools/figure-rig/ci-tests.sh` (FigureRig and SceneEngine tests),
  `test_player.js`, `intake.py --check` and `app-probe check`, on a push to the work branch or `main` that touches the figure,
  and by hand on any other branch; `app-probe check` only on a push to `main` and by hand (5 December 2026, to stay within
  the free Actions minutes: a lane, and the work branch's session before a figure push, runs the steps itself). The probe
  takes about 23 minutes in a cloud session since its seam check was made faster on 5 December 2026 (more than an hour before).
- **The integration pass** (8 November 2026; the review of `5b056efd`; docs/history/progress-2026-11-06-to-2026-11-20.md, "The player's integration and
  optimization pass"). What a new animation lane can rely on:
  - **Small values on small stacks.** Unoptimized test builds run on 512 KB worker threads on Apple platforms, and they copy a
    struct's whole `self` into a stack temporary at every call of a non-mutating method or computed property from a mutating
    one, and the whole of a value read through a property wrapper. The player's and the walking rig's largest members are boxed
    (`CopyOnWriteBox`) and read and written in place through addressor properties (12 November 2026: the player 256 bytes
    inline, the rig 136); what never changes after `init` is shared (`FigureActionPlayer.Fixed`); a clip prepared for playing
    (`PlayableClip`) and a still's evaluation (`StillEvaluation`, which reads the player through `TargetSpaces` and its own
    small values, and poses in stages) are final classes; the pose source's `Source` is an indirect enum. The stage's `engine`
    is a borrow; its poses at the latest time copy the player once at most (`withEngineNow`); the pose source uses its cached
    stages, walks and stretches in place. `SmallStackTests` measures the focus-end stretch's stack on every body (101,776 bytes
    on Linux, budget 128 KB; 369,264 before) and runs it on a 512 KB thread; `ci-tests.sh --small-stack` runs every figure test
    under `ulimit -s 512`. A new field on the player or the rig goes in a box when it is large; a new hot mutating function
    reads computed properties once.
  - **One dispatch, one rule.** `pose(for:)` and `meshPose(for:)` both call `RigPoseSource.movingFrame(for:at:)`, generic over the
    rendition (`FigurePose` or `FigureMeshFrame`), which also says whether the frame settles; `FigureHold` is when either path
    stops drawing.
  - **The Metal player is a shell.** `FigurePlaybackLoop` (FigureRig, `PlaybackTests` on Linux) makes its decisions; the frame log's
    `dropped` counts frames posed but not drawn and command buffers that failed; the presented handler is not used (it does not
    compile for the iOS 26 Simulator SDK), so P3 judges pacing by Animation Hitches alone. A free vertex buffer is checked before
    `nextDrawable()`; a renderer that cannot be made falls back to `Canvas` (`FigureMetalRenderer.isUnavailable`).
  - **Each picture its own state** (`FigurePicture`, the environment's `sceneFigurePicture`; Home sets one in
    `SceneScreenContent`): its moving frames use their own caches, so two moving pictures do not blend into each other. Stills
    and pictures without one share the caches as before. A new screen with a moving figure sets its own picture above any `.id`
    that changes with its data.
  - **Hand-overs**: a hand-over kept is no longer marked as being found, so one evicted from the cache is found in the background
    again, never on the main thread.
- **Still open:** the frame pacing (gap 3). `TimelineView`'s exact 1/30 s interval may alias to a 2:3 cadence; measure first,
  then the hedge is one constant (1/32 s). A device must also show that a held frame costs nothing and that `held` covers
  nearly all of a reading Home.

## Rig v2 (30 October 2026, `claude/rig-v2`)

The lab rig is ready for the illustrator's step 2 parts before they arrive; only the images will change.

- **Slots and attachments**: `createRig(ART, WALKS, { parts: 'v2' })` and the player's `parts` option draw the spec's slots (chest,
  pelvis, shoulder cap, six near hands, three far hands, five eyes, three mouths; later the toes, cup, book, hair tufts and the
  hanging scarf). Real art in `art/<slot>.<attachment>.png` wins over the stand-ins in `art/standins/`, which
  `tools/make_standins.py` cuts from her own pixels (never final art). Version 1 stays the default while the first PSD is in.
- **Joints**: the waist (chest rigid over pelvis, a ±0.06-unit blend), the shoulder cap (the chest's turn plus half the upper arm's),
  toes at the ball once they are parts, a head look-at (pitch, `eye: up` past its range), hands landing on other bones (a hand on
  the head or a knee) with their angle and elbow side, foot locks per clip, per-bone springs per clip or global.
- **Format version 2** ([`FORMAT.md`](../../examples/character-parts-lab/clips/FORMAT.md)): additive; untouched files stay version 1.
  The three clips now use it (the chest leaning over the pelvis in the sit, `eye: half` and `hand_near: scratch` in the scratch,
  `eye: closed` and open hands in the stretch); the version 1 originals are frozen in `tools/fixtures/clips-v1/`.
- **Checks**: the walk, its meshes and its metrics are bit for bit as before (`tools/rig_hash.js`, golden in `test_player.js`);
  `check_motion.js` renders the waist bent ±45° and finds no gap; `clip_check.js` lints the clips' motion.
- **For the Swift port** (done on `claude/player-v2`, 30 October): standing feet are pinned at the stand's own foot points
  (`rig.consts.STAND_FEET`, hip + 0.08 / − 0.22, flat) for version 1 clips too, which removes the 0.5 px drift and the 0.8–1.9 px
  hand-over jumps; the rest of version 2 is ported as well ("Clip player in Swift").

## Open questions for Roger

1. **Parts brief: answered** (30 October 2026, the recommendations stand): the near hand scratches the head (the far one later,
   if a clip wants it); a shoulder cap first, raised sleeves only if needed; the far limbs keep their drawn angles and only change
   length. `docs/ui-artist/step2-parts-v2.html` is ready for Roger to forward.
2. **When actions play:** decided on 30 October 2026 (the recommendation Roger let stand, D-UI-16): a stretch when a focus
   session ends, then the figure walks on (`RigPoseSource`, from `SceneRenderContext.focusEnd`). On 4 November 2026 Roger
   turned the recommended trigger table on and had standing and resting animate ("全面开干"; D-UI-16, the figure-alive notes). Sitting
   down to read is built without new art (3.19.0: reading sits on the ground and holds the book). The head scratch after
   25 minutes seated (`longSeated`) never played and went with the action pruning (14 November 2026: removed with its
   detector); a seated head scratch would need its own clip and a body-state reason. The stretch plays only when the scene
   draws walking after the session (after a reading session at a desk the recognizer usually gives sitting, so it does not show
   then).
3. **How the figure travels in the picture:** left for later ("画里走的形式不要管先"). The options were:
   - a. walk across and re-enter;
   - b. walk, stop to look, walk on (natural once the actions exist);
   - c. a moving ground.
4. **The focus-end stretch's fast hands** (10 November 2026, "Calm hands"): the frozen version 1 stretch a walking figure plays at
   a focus session's end flicks its hands as the arms come down (64 PSD px change of step in a frame, against 20 for Home's picks
   now). Recommended: play the library's calm `stretch` there too (one stretch everywhere); it changes Release's focus end, so it
   waits for Roger.
5. **The older man's cane when he sits** (11 November 2026; reworked on `claude/product-v3` on 14 November 2026, on the work
   branch since its merge, 17 November 2026; built): he keeps it. In the lowering the tip is set down just beyond the toes of his
   foremost foot in the beat before the hips go back and stays pinned until he stands; the top turns round the tip from his hand
   to the line over his near shoulder by the time his hips are half way down, never across his face; his hand slides down the
   shaft as he sinks (never above the middle of his chest) and up again as he rises. Seated, the shaft rests on the shoulder and
   runs on behind the neck, under the collar and the head; the near arm is the clips' only where they bring that hand to the chest
   (the book) or to the face (the seated yawn), the stick staying on the shoulder (`SeatedCane.swift`: `RigSkeleton.plantSeated`,
   `seatTipX`, `SeatCane`, `LabJoints.cane`; the lab's `plantSeated`, `seatTipX`, `seatOf`; `GroundSitTests.olderManKeepsHisCane`).
   Before: from 11 November he put it down behind his hips as they sank (`caneDownShare`), and lane E1 of the action pruning (15
   November) made that a hand-over by the hips' height (`propShares`, `carryPlan`, `releaseProp`, `LabJoints.caneAt`); both are
   gone with the merge. `FigureBodyFit.measured["old"].reach` is 0.966 (the probe's measure at the merge, as on product v3). Open: a rigid prop, not a hand that grips it.
6. **The grown-up's coat as cloth** (11 November 2026, reworked 14 November 2026; built): a rule in the rig driven by the pose, in the
   lab's `bones` and `FigureSkin` alike, not keys in a clip. The hung coat (the rest pose carried with the hip) is squeezed
   vertically about a point under the belt until its hem lies on the ground line, the hem's slope following the ground's, and its
   back drawn in to a tail of at most 0.25 lab units behind the hip (`skirtTail`: the coat lying on the ground, blunt); the top
   bone `skirtTop` is the pelvis's map squeezed the same way, so the cloth under the belt keeps its order. Going down and up (the
   hips under 1.25 to 1.33 times the coat's length, or both thighs up past 60 to 80 degrees; a walk and a run, whose hips stay
   above 1.35 and whose smaller thigh flexion stays under 52 degrees, never get there: bit for bit as before) the back hangs
   with its hem as soon as its thigh comes up, and the front edge follows the thigh only until it has turned `skirtFlare` (12
   degrees, on top of the 34 the coat is cut with) from the back; past it the front joins the hanging coat over `skirtFollow`, and the
   thigh and the knee come out through the front of the coat (the legs are drawn before the skirt). The hem is sampled across its
   width and never goes under the ground: the coat hangs from the hip as far as that takes (`skirtDip`), and what is left lifts the
   coat (a few hundredths). Checks: `CoatTests` (the lowering, seat and rise on four slopes; a sweep of hip heights, leans and
   thighs with the feet on the ground) and, in the lab, a sweep and a scan of every clip on every slope. Open and small: under
   the belt, in the squeezed seat, up to some 100 px squared of cloth is turned over where the pelvis leans against the hung coat
   (hidden by the hip part); the coat's top front corner on 18 degrees sits below the slope's line (under the thigh). Recommended:
   the coat's front and back panels as two layers (`skirt_front`, `skirt_back`) from the illustrator, which would let the pooled hem
   be painted. Open: the older man's far arm and cane switch pose at the walk-run change, not blended.

## Pitfall: a part that switches what it follows faster than a frame (26 November 2026)

Roger, on TestFlight (most likely 2062.2): the grown-up "shakes and stutters" as he walks (走路的时候会抖动卡顿); the older man does
not. The rule was the same in every build since the grown-up shipped (11 November 2026).

- **Cause.** The coat's front follows the thigh in front, its back the thigh behind. The two traded places over a knee separation
  of 0.08 lab units (`FigureSkin.skirtCross`, the lab's `SKIRT_CROSS`). His knees pass at about 10 units a second, so the trade
  took less than one 240 Hz step. At that moment the two thighs swing opposite ways. So each edge of the coat reversed in one step.
  The coat is long, so the hem showed it most: its back corner came forward 100 PSD px in a 30 fps frame, then went back 32 px.
  Twice a stride, at a different phase of the 30 fps clock each time.
- **Why nothing caught it.** The walk's kink check (`WalkMotionTests.noKinks`) reads the reference's joints only. The coat's
  goldens hold the Swift to the lab, and the lab had the same rule. The poses were right one by one; only their sequence was wrong.
- **Fix.** The trade now spans 0.8 of the thigh's length of separation (1.0 units on him): a smooth function of the stride. The
  hem corner now turns over three frames (+107, +71, +1, -48 px a frame). A full stride still opens the coat to the thighs
  (`CoatTests.strideOpensFully`). SceneRendering 3.28.0. A side effect: where his knees are close (standing, the kick, the
  step forward) the coat is now a blend of both thighs, so standing it hangs nearer her drawing (the hem up to 35 PSD px from
  before). Seated it is unchanged. Before and after: `docs/ui-screenshots/figure-walk-middle/`.
- **Measure.** The lab's kink measure (the largest change of velocity between 240 Hz steps over the median one) on every vertex
  of every slot: the coat 31 to 73 before, 7 to 8 after; the legs' own meshes 8 to 14. `BodyMotionTests` holds every body's
  slots, walk and run, four slopes, to the legs' measure plus a quarter (the shoes, the toes and a held cane excepted: they stop
  on the ground by design).
- **For a new body or part.** Any weight that picks between two drivers (`ramp`, `mixed` by a side, which leg leads, which hand
  is nearer) must change over at least the distance the drivers cover in a few frames, not a rounding margin. Check it with
  `BodyMotionTests` (add the body to the catalog and it is checked) and look at a sheet frame by frame at 30 fps
  (`app-probe/run.sh export-home … --body ID`, then `render_figure_home.py --sheet-every 0.0333`). A pose that looks right as a
  still can still shake in motion.

## Improvement backlog (known issues first)

1. **The Mac round and a device.** The rounds so far are green ("Where things stand"); the round on `32cb7966` checks the run, the
   seat, the three bodies and picture 2. Still to check on a device: a steady 30 fps, and the CPU and battery cost of ~184 draws
   and ~12 layers a frame. If it is too costly, in this order (`main`'s list): `.medium` interpolation
   for the strips, a smaller `WatercolorArt.figureCanvas` (about 2.5 × the figure's area), `Canvas(rendersAsynchronously:)`, the
   head's four parts pre-composited, a 4 px strip tolerance (~150 strips); then per-part layer caches or a Metal mesh. Home's
   `WashFrame` also re-composites the whole masked picture every frame while the figure walks (a figure that does not move is no
   longer redrawn since 3 November: "Efficiency, measurement and CI"; measure on a phone with `tools/figure-rig/measure-device.sh`). (`main`, 30 October: the walk
   holds, on its last frame, while the figure's canvas is scrolled out of sight or a full-height sheet covers Home, as it already
   did while the app is not active, and walks on from the clock's time after: `SceneAnimationClock`, `SceneViewport`,
   `HomeSheetCover`. The session-end sheet at 72 % keeps it walking, since the figure's head can show above it. The actions'
   stage is advanced from the same clock, so it holds too. Check on a device that a held walk costs nothing.)
2. **A jump between walking and the other postures: done.** The drawn pose stood lower and leaned more than the walk (16–48 PSD
   px at the hip, 13° of spine; measured on `claude/rig-fixes`, 31 October 2026), so a change of posture jumped. Every posture now
   plays the rig instead (standing since 4 November 2026; running, resting and reading since 3.19.0), a posture change blends over
   0.5 s (3.5.0), and the seat is entered and left through its own clips (`sit_ground_down`, `sit_ground_up`); no bundled posture
   draws the drawn pose. The measurement is in git history (this file at `32cb7966`).
3. **The shoe folds inside out** for a few tiles at C's −60° push-off, and a fully bent knee squeezes the back of the thigh. Both
   come from the lab's skinning; fix them in `rig.js` and port to Swift. (Fixed in the renderer on `main`, 29 October: the slot
   `.copy` used to cut through the folded shoe; a folding part is now two layers, `FigureDrawing.joinedLayers`, checked by
   `tools/watercolor-art/check_figure_seams.py`. Also from `main`: the eye white draws under the features, as in the PSD, in
   `rig.js` and Swift; a gait that divides by zero is refused when decoded and read in range when built in code
   (`WalkParameters.walkable`, the player too); a new body, spirit or slope keeps the walk's step; a clock set back no longer
   freezes it. The fold itself is still there. The additive clip's root jump at its exit, also listed here, is fixed in both
   players with a golden: `claude/feet-relative`, "Clip player in Swift".) The strips draw the folds whole since 4 November
   (the shoes, `claude/shoe-specks`) and 9 November 2026 (the limbs, `claude/run-cycle`: a thigh, shin, upper arm or forearm
   whose tile turns over, as the run's knee and the ground seat's knees and elbows do, is cut finer and drawn without the seam's
   reach; the run's holes are gone, the seat's spike at the knee too; [run-cycle notes](../research/2026-11-09-run-cycle.md),
   "Folds"; `app-probe/run.sh check` counts them).
4. **Actions in the app.** Release plays **the stretch at a focus session's end** (Roger's decision of 30 October 2026,
   D-UI-16, built on `main`: `584ac13`, Home's `focusEnd` in `e5a29ef`) and, since 4 November 2026, each posture's trigger table
   ("Triggers" below). `RigPoseSource` plays it on its own path, not on a
   stage: a walking request at or after `SceneRenderContext.focusEnd` shows the clip player standing with the stretch queued and
   the walk asked for after it; where its one step lands (3.571 s after the end for the normal walk, at phase 0.501) a rig starts
   at the player's phase and blends in over 0.5 s (`pose(handingOverTo:weight:)`). Its frames are a function of the walk and
   the time since the end; only the walking posture stretches; stills never do. Since `claude/animation-main` the merged player
   plays it, the clip is the version 1 stretch Roger approved (`FigureActionClips`, the frozen `clips-v1/stretch.json`), and every
   part draws its own art (`RigPoseSource.stretchAttachments`, false): against `main`'s frames only the far leg moves (the knee
   up to 5.5 PSD px, the stand's feet pinned). The library's current stretch (version 2) and the eyes it closes wait on Roger.
   Left from `main`'s list: a look at it on a device, and a start that stops on a foot plant when the session ends mid-walk (the
   scene would have to say which segment it ended in). A DEBUG preview plays any action on Home's picture (31 October 2026,
   `claude/app-actions`, round 5); which play in the product is the trigger tables' ("Triggers" below).
   - **Drive the player** (done): `RigPoseSource` keeps a `FigureActionStage` (FigureRig, pure, Linux-tested) per figure that
     plays actions: the action player, or a `FigureDirector` over it, advanced to the screen's clock and drawn with `pose()`.
     Its decisions (play, release, fire) fall on a 1/30 s grid from its start and a frame's pose comes from a copy advanced
     to the frame's time, so the pose at a time does not depend on how often frames were asked for (a test); `-DVFigureAt`
     stills are the same on every run. Without actions, the walk, the drawn stand and every still take the old code paths,
     bit for bit; widgets and Reduce Motion keep their stills whatever is asked. So the engine's output and SceneRendering's
     are unchanged in every build that does not ask for actions: no version or fingerprint changes.
   - **Place the figure at `distance`** (done): the stage follows the root at each tick (`groundDistance`) and moves the pose
     there along the slope (`FigureGround.point`, `FigurePose.moved`), so planted feet stay put: during `step_forward`, which
     moves the root 120 px, the foot it stands on moves under 1 px in the scene while the other swings through (a test). While
     the figure walks, stops on a foot plant or starts with a step, it walks in place, as Home's walk does (open question 3):
     counted as travel, the brake from the walk's speed alone would carry it about 215 PSD px. Meanwhile the offset eases back
     to the picture's position at 60 PSD px a second; over 90 s of the director's tour it stays within 1 px. The clip preview
     restarts each turn from a fresh player (`reset`), so a step does not walk the figure out of its picture.
   - **Draw attachments** (done): `FigureDrawing` skips hidden parts and draws a named attachment's image in its own rect
     (`FigurePartArt.imageRect(_:attachment:)`, measured from the part's box; a one-strip part's clip also holds it), else
     the part's own image. `build_figure_parts.py` writes `Resources/figure-part-<part>@<attachment>.png` and the boxes
     (`FigurePartArt.attachment`, `attachmentKeys`): the illustrator's `art/attachments/<part>@<name>.png` when they exist,
     else stand-ins. Today nine, 19,956 bytes: the three eye states cut from her eye stroke (`make_standins.py`'s `lid_eye`)
     and, since round 6 (`claude/art-fill`, 31 October 2026), six interim hands derived from her painted hands (near open,
     fist, scratch, hold; far fist, scratch). Every derived piece is marked `interim` in `art/standins/parts.json` with its
     source, method, rating and the step 2 layer that replaces it; her painted hands will be bundled by the same script with no
     code change. Review: `docs/specs/ui-mocks/art-fill/index.html`.
   - **The DEBUG switch** (`DebugLaunchScreen.figurePreview` → `.environment(\.sceneFigurePreview, …)` on `HomePicture` →
     `FigurePoseRequest.actions`; the App's lines that read the arguments and set the environment are `#if DEBUG`, so Release
     builds compile none of it; SceneRendering's `SceneFigurePreview` is inert data in every build, so the App's DEBUG code
     does not depend on how Xcode configures the package):

     ```sh
     xcrun simctl launch booted com.longroad.app -DVUITest homeCalibrated -DVFigureClip sit_look_around
     -DVFigureClip <clip>     # one bundled clip again and again through its chain: a seated clip sits down first, a held
                              # loop is held one turn, the figure stands up, rests 1.5 s and starts over
     -DVFigureDirector YES    # clips/states.json (now bundled: Resources/states.json) touring stop, idle, idle, sit, rise,
                              # idle, go after seeded 4–8 s waits; its idle trigger draws scratch (2) or stretch (1), seeded
     -DVFigureTriggers YES    # the young cell's standing table below (steady), as Home would play it on a standing figure
     -DVFigureAt 3.4          # with any of them: the figure stops 3.4 s after it starts (screenshots)
     ```

     It applies to any posture and any Home state. `UITests/FigureActionsTests` launches it three times (`sit_down` at 3.4 s,
     seated; `scratch_head` at 1.3 s; `step_forward` at 0.6 s, mid-step) and keeps `figure_<clip>` and
     `figure_<clip>_picture` screenshots, about 40 seconds. Rendered off the Mac from the pose source's own frames
     (`app-probe/run.sh export-actions`, then `tools/watercolor-art/render_figure_walk.py`, which now draws attachments and
     skips hidden parts as the app does): [`actions/app/app-actions-preview.png`](../specs/ui-mocks/actions/app/app-actions-preview.png).
     The seat is not drawn: the figure sits where the lab draws its placeholder stone, with no stone, until the art has one
     (item 6).
   - **Cost** (`tools/figure-rig/app-probe/run.sh clips [--adaptive]`, Linux x86-64, optimized, Home's normal state at
     30 fps; strips mean / max per pose):

     | | 3 px | 6 px | the app (budget) |
     |---|---|---|---|
     | the walk (`FigureRig`) | 183 / 219 | 121 / 142 | 183 / 219 (unchanged) |
     | standing gestures (wave, nod, look_around, scratch_head) | 134–182 / 143–228 | 88–120 / 91–150 | as at 3 px |
     | seated (sit_down, sit_idle, sit_look_around, sit_stretch_legs, stand_up) | 356–418 / 619–633 | 210–244 / 348–358 | 228–254 / 348–358 |
     | crouch_tie_shoe, pick_up | 260–360 / 515–554 | 157–243 / 322–383 | 179–260 / 322–383 |

     The extra strips sit in the far thigh (114 of 463 at 3 px in a seated frame) and the folded shins and forearms. So the
     actions are cut within `RigPoseSource.stripBudget` (`FigureStripBudget`): 3 px, or 6 px for a pose that needs more than
     260 strips at 3 px, back to 3 px when a pose at 6 px needs fewer than 150 (hysteresis: no flicker at the threshold). A
     6 px strip strays at most 0.6 pt on Home from the lab's bend, only at the folded joints. A frame (the stage's ticks and
     its pose) takes 0.2–0.32 ms on Linux, about the walk's. Device frame rate, CPU and battery: the Mac round, on a device.
   - **Triggers** (on since 4 November 2026; per posture, `FigurePostureTriggers`; per cell since 14 November 2026, the action
     pruning's packs, `FigurePacks`, SceneRendering 3.22.0): small actions that show the body's state and keep the feet (and a
     seat's hips) where they are, one at a time, never the same clip twice in a row, none in widgets or with Reduce Motion. The
     cell is the age drawn (the reference: `child` on a child day, `young` with no level, the child's picks without
     `bounce_toes`; the grown-up `middle`; the older man `old`), the energy column (fine: high, steady; tired: low, drained; an
     unknown reading draws steady) and whether the body is recovering from a workout (SceneEngine 3.13.0, E(t) above 0.1):

     | Cell | Standing (first pick 1–3 s, then after every 3–8 s; tired 4–9 s; the older man a second calmer) |
     |---|---|
     | child, fine | `shift_weight` 2, `deep_breath`, `stretch` 0.5, `bounce_toes` (young: without it) |
     | child or young, tired | `yawn`, `shift_weight`, `deep_breath` |
     | middle, fine / tired | `shift_weight` 2, `deep_breath`, `shoulder_roll` / `hand_on_back`, `yawn`, `deep_breath`, `shift_weight` |
     | old, fine / tired | `shift_weight` 2, `deep_breath`, `cane_rest` / `deep_breath`, `cane_rest`, `shift_weight`, `yawn` |
     | recovering (any column) | `wipe_sweat`, `hands_on_knees`, `deep_breath`; the older man `deep_breath`, `cane_rest`, `wipe_sweat` |
     | seated, every age | resting `seat_deep_breath` (tired: with `seat_doze`; `seat_yawn` waits, it tears the near arm's fold on 18°: `FigurePacks.waiting`); reading `read_glance_up` 2, `seat_deep_breath` (tired: with `seat_yawn`); 2–5 s, then every 5–12 s (tired 6–12 s) |

     Cues: `focusEnded` on a standing hold, `stretch` (the older man `deep_breath`); `energyReported`, the check-in's tell, once
     for each new report the picture draws (`SpiritReading.observedAt`, seen within 30 s): tired `yawn` (reading `seat_yawn`), high
     `stretch` (the older man `cane_rest`; seated nothing), steady nothing. The tired column blinks heavily (the stage's
     `setBlinkProfile(.heavy)`, set when the band crosses; the reference's painted lids only) and the reference walks `childDay` on a
     child day (C with no level).

     **Walking stops** (`FigureWalkBreaks`, `FigureBreakSchedule`): the walk stops now and then, drawn as a temporary posture
     through the posture changes (a stand with the gesture first, or the ground seat with its sit-down and its getting up); no
     walking program of its own. The child walks on when fine and stops for a `deep_breath` when tired; the grown-up stops with
     `hand_on_back`; the older man pauses on `cane_rest` and sits on the ground. Seconds of walking between stops, and the rest or
     the seat after the gesture or the sit-down: child low 20–30 (rest 0.5–1), drained 10–16 (2–3); middle fine 36–54 (0.5–1),
     low 18–27 (1.5–2.5), drained 10–15 (3–4); old fine 30–45 (a cane pause twice as often as a sit; 0.5–1, seated 6–9), low 15–22
     (as often; 1–2, seated 10–14), drained 10–15 (a sit twice as often; 1.5–2.5, seated 12–16). The first stop 3–8 s after Home
     shows the walk; seeded by the second the walk began showing; Home starting on the walk (or coming back after 2 s away) joins
     at a random phase, so a glance sometimes finds him already seated; never while a focus session's walk moves the figure
     (`FigurePoseRequest.travels`), during the stretch after a session, in a run, a still or a DEBUG freeze.

     **On**: `FigurePoseSources.packs` in `Sources/SceneRendering/FigurePoseSource.swift` is `.product` (`nil` turns them off).
     `RigPoseSource` picks the request's cell (`cell(_:body:)`), plays its table over each posture's hold
     (`FigureActionStage.Program.posture(_:triggers:)`; a pick of `idle_breathe` only keeps breathing), takes a new cell's table on
     the same stand or seat in place (`Caches.reseats`, `FigureActionStage.change(to:triggers:)`), and finds the cues in the
     requests it gets (`FigureCueDetector`: a session's end, `FigurePoseRequest.focusEnd`, seen within 10 s of it, the same
     moment the walk's stretch starts from; a report's `observedAt`, within 30 s). A cue goes to a stage that accepts it
     (`FigureActionStage.accepts`): `focusEnded` to a standing hold, `energyReported` to any hold whose table names it. The
     table's `focusEnded` defers to the walk's stretch: a session that ends while the figure walks is that stretch, never a cue
     too, so a session stretches the figure once. No pick or cue while a posture change blends the stage, none once it is left (a
     pick still playing is cut), and after a gap with no frames the next pick waits a whole wait. `-DVFigureTriggers YES`
     previews the young cell's standing table on any posture.
   - **What only the Mac can check**: the app, widget and UI-test builds with zero warnings (the stubs type-check them);
     `FigureActionsTests`' screenshots; `RigPoseSourceStretchTests`, `HomeSheetCoverTests` and `SceneViewportTests` (from `main`); that `@` in the attachment resources' names survives SwiftPM's resource processing
     (`Bundle.module.url(forResource: "figure-part-features@eyesHalf", withExtension: "png")`); SceneRenderingTests' new
     cases (`FigureActionsRenderingTests`); and on a device, 30 fps while seated and the cost of the copy-blended part layers.
   - **Left**: the step 2 art (the slots get images in the app with `build_figure_parts.py` and `FigurePart` or the renderer
     learns them; then draw `slotPose()`, whose geometry is ready); how the figure travels (open question 3).
5. **The far limbs are stretched** (the far thigh ×1.21) and the far shoulder is moved: these go away when the illustrator's
   step 2 parts arrive. Re-extract with `tools/extract_psd.py` by layer name (spec section 8), regenerate both tables, and
   re-check the goldens.
6. **Clips limited by missing art:** open and scratching hands, closed and half-closed eyes, the shoulder cap, the chest and
   pelvis are stand-ins (rig v2); a seated hem and a stone or bench are missing. The step 2 art goes in `art/` by layer name
   (`hand_near.open.png`, `eye.closed.png`); the clips need no change.
7. **Try the editor in Safari on a Mac and on an iPad**, and the Vision tool on a real video, then fix what breaks.
8. **A foot can't move from where it stands: done** (30 October 2026, `claude/feet-relative`). Format version 3 (FORMAT.md, "Feet
   by stance and relative foot targets") names the feet by stance (`footFront`, `footBack`) and makes foot targets `relative` to
   the captured contact, in both players with goldens; `kick_stone`, `sit_stretch_legs`, `step_forward`, `step_back` and
   `shift_weight` use it (LIBRARY.md). Left: the editor reads and exports version 3 clips but does not author them (its IK handles
   show a relative target's offsets as positions); hand and hip targets stay absolute. `docs/specs/ui-mocks/walk/walk-review.html`
   and the actions pages were rebuilt from the current lab on 12 November 2026 (`build.py --review --actions`).
9. **The review GIFs' loop** shows a small jump, because the secondary motion does not repeat exactly; bake loops after a
   warm-up, as `bake_loop.js` does.
10. **Round 4 loose ends** (round 5's rig lane, `claude/rig-fixes`, 31 October 2026, settled the ones marked done):
   - `rig.js` (POSES.md "Notes on rig.js"):
     - **Done:** `JOINT_LIMITS` measures a thigh as the hip, against the pelvis (−40..160, `rigJointAngle`), and the pelvis only past
       lying (−100..100); the clip lint and `motion/stats.js` read them so. Held as clips, 13 of the 133 poses tripped the old table,
       none trip the new one; no clip's output changed. Left: `lab/editor-check.js` keeps its own world-frame table (the editor lane),
       and `lab/motion-tune.js` clamps a thigh channel against the hip's range (harmless today: no clip keys a thigh).
     - **Done:** `createRig` still starts on its 5° slope (the lab page opens there; every fingerprint sets its slope), but
       `tools/rig_page.js` and the player's retarget map now stand on level ground.
     - **Decided:** `armReach`'s `hand` option lands the palm (0.2 past the wrist), the right contact on a knee or the head; the drawn
       fingertips reach `rig.consts.HAND_TIP` (0.47 near, 0.44 far), and the lints now warn when they go into the ground or a seat.
       That finds `pick_up` (the fingers about 30 px into the ground at the grasp) and `crouch_tie_shoe` (about 50 px while tying);
       their targets want to be about 0.12 and 0.22 units higher, from the painted depth (the clips' owner, with Roger, since they
       change what plays).
     - Open: the far arm is drawn 26 % shorter, so the far hand misses the knees when seated upright (step 2 art).
   - The editor reads and exports version 3 clips but cannot author stance names or relative foot targets yet; it edits on her body
     only (other bodies preview in 场景预览 and 状态机).
   - **Done:** `stand_up`'s near-hand target has `fold: forward`, which removes the elder's 6 px wrist kink (1,440 px/s in one 1/240 s
     step) and leaves her body's output bit-identical. On the test child, hands on the ground or the knees reach full stretch. The test
     bodies are made from her parts and are not art.
   - **Done:** on another body, `keepContacts` no longer bends a limb the reference holds straight (its IK softening starts at the
     reference limb's own extension), so a body that is the reference scaled is again exact on every pose. Still failing in
     `tools/test_characters.js` since the 133-pose merge: the uphill and downhill walk poses are evaluated on level ground (test 6 and
     `character_check.js lint`), and `walk_down`'s pushing-off far toe is 3.4 px under the ground on the reference while a rebuilt
     rolled foot keeps its toe flat on another body (test 7). Both belong to the character tools.
   - **Done (10 November 2026):** Swift plays every body: per-character art tables (`gen_art.py`), the rig's per-body measures
     and the clips' retargeting in `FigureRig` (`FigureBody`, `ClipRetarget`), the walks by age, and the DEBUG drawing on Home;
     before that: a new figure needed per-character art tables (`gen_art.py`) and retargeting in `FigureRig`
     ([characters.md](characters.md)).
   - `wipe_sweat`: the audit's face crossing is tuned in two variants shown to Roger (`clips/TUNING-LOG.md`, 31 October); the age
     figures behind the styles and walks come from abstracts only.
11. **The stop and start hop (round 6, transitions audit): fixed.** The whole figure hops in one 1/240 s step at every stop and start
    (hip −2.2, +4.1, −3.9, then −2.6/+4.5 px): `locoPose()` applies the hip-height soft minimum over the planted feet's reach only in
    `toStand`/`toWalk`, and a soft minimum sits below its smallest candidate. Fix: blend the clamp in and out at the transition's
    ends (or clamp only where the legs bind), in `rig.js` and the Swift port together. It changes the stop/start fingerprints (not
    the steady walk), and Roger took it with the other fixes on 31 October 2026 ("先换上"; merged from `claude/stop-start-hop`). Also from
    round 6: deep knee and elbow bends fold the mesh on the inside of the bend (backlog 3's skinning); the wrists' cuffs are too
    short to extend (the illustrator).
    - **Fixed on `claude/stop-start-hop` (31 October 2026); Roger took it the same day and it is merged.** Cause confirmed: the walk's own
      hip at the plant sat 4.9 px under the planted foot's reach, yet the soft minimum took it 3.2 px lower in the first substep;
      the step foot joining and leaving the minimum (from 1e-3 above the ground) gave 1.3 to 2.5 px steps inside the stop.
      - Change (`locoPose()` in `lab/rig.js` and `locomotionPose()` in `ActionPlayerLocomotion.swift`, the same lines): the clamped
        height is mixed in by `smoother(u / 0.25) · smoother((1 − u) / 0.25)`, so the transition starts and ends exactly on the
        walk's or the stand's hip; a foot counts from 0.02 above the ground, weighted `1 − smoother(sqrt(lift / 0.02))`. The middle
        keeps its clamp (it binds as the start's hip passes over the planted foot). `clips/FORMAT.md` says the same.
      - Repro (slope 5, seed 7; hip px where the mode changes): stop begins 619.20 → 616.96 (−2.24) before, → 620.19 after (+0.99,
        the walk's own rise going on: +0.69, +0.99, +1.22); stop ends +4.12 → 0.00; start begins −3.92 → −0.01; walk takes over −2.62
        then +4.48 → +0.60 then +0.90 (the walk's next step: +1.16).
      - The hip's velocity change in one 1/240 s step (the audit's measure, px/s): stop 990 and start 1,700 before; after, about
        the steady walk's own (C on 5°: walk 73, stop 71, start 72; level, body 2: 51, 54, 50); `test_player.js` now tests it
        (within 25 % of the walk's). Over walks A–C, slopes 0/5/11 and bodies 0/2 the transitions' largest is 71 (the walk's
        74); walk A, whose speed hardly changes (7 to 11 px/s), settles at the stop's end at up to 33. Where a step moves the hip
        further than the walk ever does (A level: 2.21 against 2.13 px), it is the start's own descent, the same as before.
      - Audit (`node tools/motion.js audit --transitions`): the eight player hop findings (stop 990, 860, 603, 323 px/s; start
        1,703, 1,007, 969, 918) are gone; every clip's score is unchanged. Left, unchanged, for later: at the start a planted
        foot moves 1.0 px in one step and the near ankle's speed jumps 344 px/s (the feet, not the hip).
      - Unchanged: the walk, meshes and metrics fingerprints, the static evaluation, every frame before the first stop, and the
        skeleton of the walk after a start and of the stand after a stop. What springs carry no longer gets the hop's kick, so
        it differs for a second or so after a transition: the scarf's tip up to 3.6 px, the hair 2.9°, and a clip's
        follow-through in the stand (the head 0.26 px; `t_look`'s arm in `v2_cut` 2 px); about 0.01 px after 1.5 s.
      - Changed: the `player` fingerprint (`2e559152…` to `a6aadc1d…`); the Swift fixture: 368 of 1,294 samples, all from the
        first stop or start on, the skeleton in `toStand`/`toWalk` (up to 10 px at a knee) and otherwise only the springs
        above; the six sequences with no stop or start are bit-identical; the director fixture's hip in 10 samples. Swift
        matches the lab within 0.0007 px (13 sequences, 5 director runs). No version change: only DEBUG previews play the
        player, and the walk the app draws (SceneRendering 3.3.0) is bit-identical, as with the stand-foot fix.
      - The committed pages that inline `rig.js` were rebuilt on 12 November 2026 (`lab/build.py --actions --review`).
      - Before and after: `docs/specs/ui-mocks/actions/transitions/stop-start/stop-start.gif` (the Home picture's size, and the
        hip and feet ten times larger), on the transitions review page's section 3.
12. **Later:**
   - (done on 10–11 November 2026: the grown-up and the older man with his stepping cane, drawn by the day's age; characters.md)
   - Roger's look at the run (its speed, lean and arm swing) and at the ground seat (both since 9 November 2026: the run-cycle and
     sit-on-the-ground notes);
   - the timer-font widget loops (D-UI-13 item 4 on the old branch; [widget-animation.md](widget-animation.md));
   - the Live Activity.

## Branch history

`claude/character-parts-lab` (24 October, the lab) → `claude/walk-base` (FigureRig types) → `claude/walk-lab` (variants A–C),
`claude/figure-rig` (Swift port), `claude/figure-render` (assets, renderer) → `claude/walk` (integration) → plus
`claude/action-editor` and `claude/parts-spec` → `claude/animation` (rounds 2–5, 30–31 October, each round's lanes merged in) →
`claude/sleepy-meitner-fcf9up` (29–31 October: the takeover, started from `claude/animation` at `e16a630`; its figure fixes, `main`'s
first clip player and the stretch after a focus session; merged into `main` by Roger) → **`claude/animation-main`** (31 October:
`main` merged into `claude/animation`, one player) → merged into the work branch `claude/sleepy-meitner-fcf9up` (early November,
with `claude/player-smooth`) → `main` as pull request #5 (`7f087506`, 9 November 2026) → the 9–11 November lines on the work branch
(`claude/run-cycle` and its lanes, the lively figure, the calm hands, the bodies, reconciled on `claude/aesthetic-figure`, then
`claude/aesthetic`, which the work branch took on 11 November). Animation lanes now branch from the work branch ("For any
agent"). The intermediate branches are all contained in it; deleting them from GitHub was listed in progress (section 5, now in
`docs/history/progress-before-2026-11-06.md`), except `claude/animation`, which stayed then; status, 14 December 2026: it has
since been deleted with the other merged branches (D-18).
