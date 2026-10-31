# Figure animation: handoff

Updated 29 October 2026. **Branch: `claude/sleepy-meitner-fcf9up`** (`claude/animation` plus the takeover fixes of 29 October; see the top of [progress](../progress.md)). It holds all of this work and is not merged into `main`. Start here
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
| Actions: clip format and player | Done in JS (`createActionPlayer` in `rig.js`): crossfades, foot-plant stop and start, IK targets, part swaps, breathing, blinks; **ported to Swift** on 30 October (`FigureClip`, `FigureActionPlayer`, stills), matching the JS player within 0.01 px on golden frames; Linux-tested | `examples/character-parts-lab/clips/FORMAT.md`, `clip.schema.json`; `Sources/FigureRig/`, `tools/figure-rig/README.md` ("Actions") |
| Action editor | Done; driven in Chromium only, not yet tried in Safari or on an iPad | `lab/editor.html` → `build/action-editor.html`; copy in `docs/specs/ui-mocks/actions/` |
| Reference video → draft clip (Apple Vision) | Written; **never run on a Mac** | `tools/extract_pose.swift` + `tools/pose_map.js` |
| First clips | Prototypes with the existing parts: `sit_down` → `sit_idle` → `stand_up`, `scratch_head`, `stretch` | `examples/character-parts-lab/clips/`, GIFs in `docs/specs/ui-mocks/actions/` |
| Illustrator's step 2 parts brief | Written and published privately for Roger; **waits on three answers from Roger** (below), then he forwards it | `docs/ui-artist/step2-parts-v2.html` (Chinese), `parts-v2-spec.md` (English), `parts-v2/` |
| Actions in the app | **The stretch at a focus session's end** (Roger, 30 October), wired into `RigPoseSource` and tested on Linux; Home still has to pass the session's end (one line in `HomePicture`, App/). Sitting to read and the head scratch wait for art | `Sources/SceneRendering/RigPoseSource.swift`, `FigureActionClips.swift`; `tools/figure-rig/README.md` ("In the app") |

## How it fits together

```
PSD (Procreate) ──extract_psd.py──▶ lab art (PSD px) ──build_figure_parts.py──▶ app images (×0.375) + FigurePartArt.swift
                                        │
                                        └──gen_art.py──▶ FigureRigArt.swift (boxes, landmarks)

walk-variants.json ─▶ rig.js (lab, JS)  ══ same maths ══  FigureRig (Swift) ─▶ FigurePose ─▶ RigPoseSource ─▶ Canvas
clips/*.json ─▶ createActionPlayer (JS)  ══ same rules ══  FigureActionPlayer (Swift) ─▶ FigurePose ─▶ RigPoseSource (the stretch)
```

- **Coordinates.** Everything is in PSD pixels. Figure space has its origin at the ground point under the hip, for the walk and
  the drawn pose alike (`FigureOrigin`); x points the walking direction; y points down. `FigurePose` → `PartPose` (a part, back
  to front) → `StripPose` (a slice of the part image and its affine map into figure space).
- **Strips.** Bending parts are tiled adaptively per frame: a tile splits while its best affine misses the lab's curve bending
  by more than the tolerance. A part with several strips is drawn into its own layer, each strip with `.copy` under an aliased
  clip, so the translucent outline is not drawn twice at the seams (verified in simulation only).
- **State.** One `FigureRig` per walk (body, spirit, slope) behind a `Mutex`, advanced to the timeline's time (seconds since the
  reference date); stills come from `settledPose` and are cached. Postures other than walking still draw the PSD's own pose.
- **Determinism.** No clock or randomness inside the rig; the JS player's randomness (blinks) is seeded.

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
cd ~/Longroad && git stash -u; git fetch origin && git checkout claude/sleepy-meitner-fcf9up && git pull --rebase && caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow

# Roger's Mac: a reference video → a draft clip
swift examples/character-parts-lab/tools/extract_pose.swift ~/Movies/sit.mov --name sit_down_draft
```

## Open questions for Roger

1. **Parts brief: answered** (30 October 2026, the recommendations stand): the near hand scratches the head (the far one later,
   if a clip wants it); a shoulder cap first, raised sleeves only if needed; the far limbs keep their drawn angles and only change
   length. `docs/ui-artist/step2-parts-v2.html` is ready for Roger to forward.
2. **When actions play:** decided on 30 October 2026 (the recommendation Roger let stand, D-UI-16): a stretch when a focus
   session ends, then the figure walks on (`RigPoseSource`, from `SceneRenderContext.focusEnd`). Sitting down to read needs a
   seated drawing with the book from the illustrator, the head scratch during long reading a reading pose on the skeleton; both
   wait for the art. Open: the stretch plays only when the scene draws walking after the session (after a reading session at a
   desk the recognizer usually gives sitting, so it does not show then); playing it into the drawn pose would end in a cut.
3. **How the figure travels in the picture:** left for later ("画里走的形式不要管先"). The options were:
   - a. walk across and re-enter;
   - b. walk, stop to look, walk on (natural once the actions exist);
   - c. a moving ground.

## Improvement backlog (known issues first)

1. **Run the Mac round** on this branch and fix what it finds. Then check on a device: a steady 30 fps, and the CPU and
   battery cost of ~184 draws and ~12 layers a frame. If it is too costly, in this order: `.medium` interpolation for the strips,
   a smaller `WatercolorArt.figureCanvas` (about 2.5 × the figure's area), `Canvas(rendersAsynchronously:)`, the head's four
   parts pre-composited, a 4 px strip tolerance (~150 strips); then per-part layer caches or a Metal mesh. Home's `WashFrame`
   also re-composites the whole masked picture every frame while the figure walks. (30 October: the walk now holds, on its
   last frame, while the figure's canvas is scrolled out of sight or a full-height sheet covers Home, as it already did while the
   app is not active; it walks on from the clock's time after. `SceneAnimationClock`, `HomeSheetCover`. The session-end sheet
   at 72 % keeps it walking, since the figure's head can show above it. Check on a device that a held walk costs nothing.)
2. **A 4 pt jump** between walking and the other postures: the rig's origin is under the hip and the drawn pose's is between the
   soles. (Fixed on 30 October: the drawn pose's origin is now under its hip too, `FigureOrigin`; the hip no longer moves
   along the ground, 43.25 PSD px before. What remains is the pose change itself: the drawn hip stands 16–48 px (1.5–4.5 pt)
   lower than the walk's still and its spine leans 13° where the walk's leans 1–16°. A crossfade or the clip player's
   stop transition, item 4, would smooth that. Needs the Mac round's SceneRenderingTests and a look on a device.)
3. **The shoe folds inside out** for a few tiles at C's −60° push-off, and a fully bent knee squeezes the back of the thigh. Both
   come from the lab's skinning; fix them in `rig.js` and port to Swift. (Fixed on 29 October: the slot `.copy` used to cut through
   the folded shoe — a folding part is now two layers, `FigureDrawing.joinedLayers`, checked by
   `tools/watercolor-art/check_figure_seams.py`; the eye white now draws under the features while walking, as in the PSD; a gait
   that divides by zero is refused; a new body, spirit or slope keeps the walk's step; a clock set back no longer freezes it.
   The fold itself is still there.)
4. **The clip player in Swift** is ported (30 October: `FigureActionPlayer`, its goldens from `export_lab_clips.js`) and plays
   the stretch at a focus session's end (`RigPoseSource`, 30 October; `SceneRenderContext.focusEnd`). Next: Home passing
   `model.session?.end` (App/), a look at it on a device, a start that stops on a foot plant when the session ends mid-walk
   (the scene would have to say so), a renderer that applies `swaps` once attachments exist, and stills of actions for widgets
   (`FigureActionPlayer.still`).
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
`claude/action-editor` and `claude/parts-spec` → `claude/animation` → **`claude/sleepy-meitner-fcf9up`** (29 October: the takeover
audit's fixes, figure ones included). Continue on that branch, or branch from it. The intermediate branches are all contained
in it; deleting them from GitHub is listed in progress (section 5).
