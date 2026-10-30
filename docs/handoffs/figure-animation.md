# Figure animation: handoff

Updated 29 October 2026. **Branch: `claude/animation`.** It holds all of this work and is not merged into `main`. Start here
when you pick up the figure's motion: the walk, the actions (sit, scratch, stretch, …), the illustrator's parts, and the
tools. Roger (the owner) said on 29 October 2026: "这个还需要很多改进": this is a working base, not a finished feature.

Decisions are in [D-UI-16](../specs/ui-design-decisions.md) (and D-UI-13 for the art). Roger's taste for motion is in
[working-with-roger.md](../working-with-roger.md) ("Product taste"). The older timer-font widget work is a separate handoff,
[widget-animation.md](widget-animation.md).

## Where things stand

| Piece | State | Where |
|---|---|---|
| The illustrator's first PSD, cut into 20 parts at the joints | Done (24 October); the canonical figure | `examples/character-parts-lab/art/` (`parts.json`, `landmarks.json`) |
| Parts lab (JS skeleton, WebGL) | Done; the reference for all motion | `examples/character-parts-lab/lab/rig.js`, `figure-gl.js`, `template.html` |
| Normal walk | Roger chose **variant C** (+30 % stride, a quicker beat, a straighter stance leg) on 28 October | `examples/character-parts-lab/walk-variants.json` (`chosen: "C"`); README "Walk variants" |
| Swift rig `FigureRig` | Done: a pure port of the lab's walk, matching it within 0.01 px; Linux-tested | `Sources/FigureRig/`, `Tests/FigureRigTests/`, `tools/figure-rig/` |
| App renderer | Done: SceneRendering draws the 20 parts as adaptive strips (3 px tolerance, ~184 a frame) at 30 fps; widgets and Reduce Motion get a still | `Sources/SceneRendering/RigPoseSource.swift`, `WatercolorFigure*.swift`, `FigurePartArt.swift`, `Resources/figure-part-*.png` |
| **Mac validation of the walk** | **Not run yet.** The `.copy` seam fix, zero-warning builds, UI tests and the tour need a Mac round; frame rate and battery need a device | command below |
| Actions: clip format and player | Done in **JS only** (`createActionPlayer` in `rig.js`): crossfades, foot-plant stop and start, IK targets, part swaps, breathing, blinks | `examples/character-parts-lab/clips/FORMAT.md`, `clip.schema.json` |
| Action editor | Done; driven in Chromium only, not yet tried in Safari or on an iPad | `lab/editor.html` → `build/action-editor.html`; copy in `docs/specs/ui-mocks/actions/` |
| Reference video → draft clip (Apple Vision) | Written; **never run on a Mac** | `tools/extract_pose.swift` + `tools/pose_map.js` |
| First clips | Prototypes with the existing parts: `sit_down` → `sit_idle` → `stand_up`, `scratch_head`, `stretch` | `examples/character-parts-lab/clips/`, GIFs in `docs/specs/ui-mocks/actions/` |
| Illustrator's step 2 parts brief | Written and published privately for Roger; **waits on three answers from Roger** (below), then he forwards it | `docs/ui-artist/step2-parts-v2.html` (Chinese), `parts-v2-spec.md` (English), `parts-v2/` |
| Actions in the app | Swift clip player **done** on `claude/clip-player-swift` (below); triggers and the renderer's use of it not started | `Sources/FigureRig/FigureActionPlayer.swift` |

## How it fits together

```
PSD (Procreate) ──extract_psd.py──▶ lab art (PSD px) ──build_figure_parts.py──▶ app images (×0.375) + FigurePartArt.swift
                                        │
                                        └──gen_art.py──▶ FigureRigArt.swift (boxes, landmarks)

walk-variants.json ─▶ rig.js (lab, JS)  ══ same maths ══  FigureRig (Swift) ─▶ FigurePose ─▶ RigPoseSource ─▶ Canvas
clips/*.json ─▶ createActionPlayer (JS)  ══ same rules ══  FigureActionPlayer (Swift) ─▶ FigurePose (+ attachments, order)
```

- **Coordinates.** Everything is in PSD pixels. Figure space has its origin at the ground point under the figure; x points the
  walking direction; y points down. `FigurePose` → `PartPose` (a part, back to front) → `StripPose` (a slice of the part image
  and its affine map into figure space).
- **Strips.** Bending parts are tiled adaptively per frame: a tile splits while its best affine misses the lab's curve bending
  by more than the tolerance. A part with several strips is drawn into its own layer, each strip with `.copy` under an aliased
  clip, so the translucent outline is not drawn twice at the seams (verified in simulation only).
- **State.** One `FigureRig` per walk (body, spirit, slope) behind a `Mutex`, advanced to the timeline's time (seconds since the
  reference date); stills come from `settledPose` and are cached. Postures other than walking still draw the PSD's own pose.
- **Determinism.** No clock or randomness inside the rig; the JS player's randomness (blinks) is seeded.

## Clip player in Swift

`FigureActionPlayer` (branch `claude/clip-player-swift`, from `claude/animation`) ports `createActionPlayer` rule for rule:
stop on a foot plant, the one-step start, crossfades, IK after FK, breathing, seeded blinks, follow-through, hair and scarf.
It matches the lab within 0.01 px on five replayed sequences (in fact within the fixture's 0.001 px rounding), with the same
events, attachments and locomotion at every step. The five clips ship as FigureRig resources, kept equal to the lab's by
`tools/figure-rig/sync_clips.py --check` in the Linux check. `PartPose` gained an additive `attachment` (nil, `"none"` or a
name); the walk is bit-identical. Details, costs and the lab behaviours it reproduces (the stand's feet drift up to 0.5 px;
the feet jump 1–2 px at the stop's and start's hand-overs): `tools/figure-rig/README.md`, "Action clips". Next: the
renderer draws attachments, hidden parts, the new draw order and ~400 strips when seated, and places the figure at
`distance`; triggers call `play`, `release`, `stopWalking` and `startWalking`. Version 2 clips are refused until the rig v2
format is brought in.

## Commands

```sh
# Linux (cloud sessions): the rig's tests, the source guards, the art checks
export PATH=/opt/swift-root/usr/bin:$PATH
tools/linux-check/run.sh --filter "FigureRigTests|VitalsCoreTests"   # also runs gen_art.py --check
python3 tools/watercolor-art/build_figure_parts.py --check            # needs numpy and Pillow
tools/linux-check/app-typecheck/run-all.sh                            # App, Widget, SceneRendering on stub SDKs
tools/figure-rig/app-probe/run.sh check                               # RigPoseSource's pure files in a scratch package

# The lab (Node with Playwright and Chromium; Python with Pillow)
python3 examples/character-parts-lab/lab/build.py --review --actions  # lab and editor → build/; review pages → docs/specs/ui-mocks/
cd examples/character-parts-lab
node tools/check_motion.js build/parts-lab.html                       # velocity kinks per variant
node tools/test_player.js && node tools/clip_check.js                 # the clip player and the clips
node tools/editor_check.js                                            # the editor, driven in Chromium

# Roger's Mac: the validation round for this branch (about 50 minutes)
cd ~/Longroad && git stash -u; LONGROAD_BRANCH=claude/animation caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow

# Roger's Mac: a reference video → a draft clip
swift examples/character-parts-lab/tools/extract_pose.swift ~/Movies/sit.mov --name sit_down_draft
```

## Open questions for Roger

1. **Parts brief** (three answers before it goes to the illustrator; recommendations in brackets):
   - which hand scratches the head (the near one);
   - a shoulder cap first, raised sleeves only if needed (yes);
   - the far limbs keep their drawn angles and only change length (yes).
2. **When actions play:** for example a stretch when a focus session ends and a head scratch on a long sitting stretch. Propose
   options; this is Roger's call.
3. **How the figure travels in the picture:** left for later ("画里走的形式不要管先"). The options were:
   - a. walk across and re-enter;
   - b. walk, stop to look, walk on (natural once the actions exist);
   - c. a moving ground.

## Improvement backlog (known issues first)

1. **Run the Mac round** on this branch and fix what it finds. Then check on a device: a steady 30 fps, and the CPU and
   battery cost of ~184 draws and ~11 layers a frame. If it is too costly, raise the strip tolerance (4 px gives ~150 strips), cache
   per-part layers, or move to a Metal mesh.
2. **A 4 pt jump** between walking and the other postures: the rig's origin is under the hip and the drawn pose's is between the
   soles. Give the drawn pose the rig's origin, or crossfade.
3. **The shoe folds inside out** for a few tiles at C's −60° push-off, and a fully bent knee squeezes the back of the thigh. Both
   come from the lab's skinning; fix them in `rig.js` and port to Swift.
4. **Port the clip player to Swift** (`FORMAT.md` is the contract; the JS tests and clips are the goldens, as the walk's
   were). Then add triggers, the stop-and-start transitions from the walk, and stills of actions for widgets.
5. **The far limbs are stretched** (the far thigh ×1.21) and the far shoulder is moved: these go away when the illustrator's
   step 2 parts arrive. Re-extract with `tools/extract_psd.py` by layer name (spec section 8), regenerate both tables, and
   re-check the goldens.
6. **Clips limited by missing art:** open and scratching hands, closed and half-closed eyes, raised sleeves, a seated thigh
   and hem, a stone or bench. Attachments go in `art/attachments/<part>@<name>.png`; the clips need no change.
7. **Try the editor in Safari on a Mac and on an iPad**, and the Vision tool on a real video, then fix what breaks.
8. **The review GIFs' loop** shows a small jump, because the secondary motion does not repeat exactly; bake loops after a
   warm-up, as `bake_loop.js` does.
9. **Later:**
   - middle-aged and older bodies and the cane (P3 in the brief);
   - running, reading and resting;
   - the timer-font widget loops (D-UI-13 item 4 on the old branch; [widget-animation.md](widget-animation.md));
   - the Live Activity.

## Branch history

`claude/character-parts-lab` (24 October, the lab) → `claude/walk-base` (FigureRig types) → `claude/walk-lab` (variants A–C),
`claude/figure-rig` (Swift port), `claude/figure-render` (assets, renderer) → `claude/walk` (integration) → plus
`claude/action-editor` and `claude/parts-spec` → **`claude/animation`**. Continue on `claude/animation`, or branch from it.
The intermediate branches are kept on GitHub for reference only.
