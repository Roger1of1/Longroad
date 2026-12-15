# Character parts lab

24 October 2026, branch `claude/character-parts-lab`; brought onto `claude/walk-lab` on 28 October 2026 for the normal walk ([Walk variants](#walk-variants-28-october-2026)), and onto `claude/action-editor` the same day for keyframed actions ([Actions](#actions-28-october-2026)). Research prototype: nothing here is linked into the app or the widget, and production rendering (`Sources/SceneRendering`) is unchanged. The walk's numbers live in `walk-variants.json`, whose keys are the rig's own names, for the Swift port (`claude/figure-rig`) to use as they are.

The illustrator's first PSD (layered parts cut at the joints) driven by the code skeleton of the motion lab (`tools/motion-lab/`), with mesh bending, tuned over five rounds of Roger's feedback, plus an exporter that bakes one-second, 30-frame loops for the timer-font widget technique in [`../widget-animation-mvp/`](../widget-animation-mvp/) (after [WidgetAnimation](https://github.com/brycebostwick/WidgetAnimation)). The owner decisions from that session were written on `claude/character-parts-lab` and are not merged; `main`'s D-UI-13 is a different decision (the picture follows the illustrator's painting).

## Layout

| Path | What |
| --- | --- |
| `art/original/*.png`, `art/parts.json` | 20 parts cut from the PSD (bounding boxes in PSD pixels), exactly as she painted them. The PSD itself is not committed: it also holds third-party reference images. |
| `art/*.png`, `art/joint-poses.json` | The 20 parts every page, tool and the app draw: her parts with the lines where they join softened (9 November 2026, `tools/joint_lines.py`: a part's own outline across the limb at a joint end faded into her paint where the moving figure lays it over the part it joins, measured on 22 of the app's poses in `joint-poses.json`; silhouettes, cuffs, hems and shoe tops kept; alpha untouched). |
| `art/landmarks.json` | Joint positions measured by hand on the PSD (PSD pixels). `evidence/landmarks.png` shows them on the art. |
| `art/standins/` | Rig v2 stand-ins for the step 2 parts, cut from her own pixels by `tools/make_standins.py` (`parts.json` there lists them; `evidence/standins.png` shows them), some derived by `tools/art_fill.py` (marked `interim`, with their sources, method, rating and the step 2 layer that replaces them; `fills`: the limbs with their joint ends filled). Real art in `art/` named `<slot>.<attachment>.png` wins over them. Never final art. |
| `walk-variants.json` | The walk parameter sets A, B and C ([Walk variants](#walk-variants-28-october-2026)); the lab, the review page and the Swift port read the same keys. |
| `lab/rig.js` | The rig: skeleton from the landmarks, gait, springs, bones and skinning; and the action player (clip format, kinematics, transitions, IK, breathing, blinks, follow-through). Pure JavaScript without the DOM: the pages inline it and the Node tools `require` it. |
| `lab/figure-gl.js` | Draws the posed parts with WebGL (one textured mesh per part), with part swaps, draw-order arrangements and onion-skin ghosts; makes the eye stand-ins. |
| `clips/` | The action clips (`*.json`), the format ([`FORMAT.md`](clips/FORMAT.md)) and its JSON Schema (`clip.schema.json`); the motion library's index, [`LIBRARY.md`](clips/LIBRARY.md) (every clip with its use, timing and key poses), and its pose library `poses.json`. |
| `lab/editor.html`, `lab/scene.js` | The action editor ([Actions](#actions-28-october-2026)); `build.py` writes `build/action-editor.html`. `scene.js`: actions in context (walk in, stop, act, walk on), shared by the editor's preview and the actions review page. |
| `lab/actions-review.html` | The actions review page for Roger; `build.py --actions` writes it, and a copy of the editor, to [`docs/specs/ui-mocks/actions/`](../../docs/specs/ui-mocks/actions/). |
| `lab/template.html`, `lab/build.py` | The lab page. `build.py` inlines the art, `walk-variants.json`, `rig.js` and `figure-gl.js` and writes `build/parts-lab.html` (ignored by git), one self-contained file that runs in Safari. |
| `lab/review.html` | The walk review page for Roger; `build.py --review` writes it, self-contained, to [`docs/specs/ui-mocks/walk/walk-review.html`](../../docs/specs/ui-mocks/walk/). |
| `lab/backdrop/` | The two wash masks the pages and the motion tools set a wide picture (386 x 204 pt) into the pad with (`build.py` and `tools/motion/render.js`, `BACKDROP`). They were the onboarding tour's example's in the app's asset catalog (`tour-wash-edge`, `tour-wash-rim`, @2x); the app has drawn no wash edge there since 23 November 2026, so they moved here, byte for byte, on 14 December 2026. Home's masks, the sky, the hill and the sun are still read from the app. |
| `tools/extract_psd.py`, `tools/psd_read.py` | Layered art → parts, by layer name as the delivery contract says (`slot`, `slot.attachment`, groups, the `pivots` dots → landmarks; validation; [parts-v2-spec.md](../../docs/ui-artist/parts-v2-spec.md) sections 7 and 8); `--v1` picks the first PSD's unnamed layers by index. `psd_read.py` reads PSDs with the standard library and NumPy (no psd-tools). |
| `characters/`, `tools/character.py` | Other bodies (ages, builds) for the same rig, clips and poses ([Characters](#characters-30-october-2026)): `add` imports a PSD or a folder of PNGs in one command, `check` validates, measures, lints every clip and pose on the body and draws `characters/<id>/check.jpg`, `list`. The registry is `characters/index.json`; the reference figure (`young`) keeps its art in `art/`. |
| `tools/make_test_bodies.py`, `tools/character_check.js`, `tools/character_page.js` | TEST-ONLY bodies made by transforms of her parts (never shipped); a body's measures, lints and images (contact images, the review sheets in [`docs/specs/ui-mocks/characters/`](../../docs/specs/ui-mocks/characters/)). |
| `tools/test_psd_read.py`, `tools/test_character.py`, `tools/test_characters.js` | The PSD reader on PSDs the tests write; the importer on a test body as PNGs and as PSDs; retargeting, contacts, the test bodies' lints and the walks by age. |
| `tools/bake_loop.js`, `tools/banks.json` | Exports 30-frame, one-second loops (510 px, opaque) per bank, in the layout `../widget-animation-mvp/Tools/bake_runner_fonts.py --banks` reads. A bank may name a `walk` (default A). |
| `tools/check_motion.js` | Velocity-kink ratios per joint and the soft-reach foot miss, per walk variant, in the browser; then the rig v2 waist in a render (the chest's overlap on the pelvis stays closed when bending). |
| `tools/walk_metrics.js` | The motion spec of each variant (cycle, stride, speed, bob, joint ranges, contact pose against the drawing, phase checks, foot slip, kinks), in Node; `--matrix` runs every body, spirit and slope. |
| `tools/scarf_metrics.js`, `tools/test_scarf.js` | The scarf's and the hair's motion (9 November 2026) over every path that draws the figure (the walk, the run and the change between them, stops and starts, the ground seat resting and reading, the stool seat, every library clip from the stand, the stills; four slopes, two bodies): each tail segment's trail angle, angular speed and acceleration against the chest's own, settling after a stop, clearance behind the chest's axis, kinks, the hair's turn; and their tests. |
| `tools/run_metrics.js`, `tools/test_run.js` | The run's motion spec and checks (cadence, duty factor, flight, stride, speed, bob, joints, lean, arms; contacts, ground, flight clearance, joint limits, the loop's seam, the foot miss), `--matrix` over every body, spirit and slope, `--change` for the walk changing into the run and back; and their tests. |
| `tools/walk_review_media.js` | The review GIFs, from the built review page. |
| `tools/actions_review_media.js` | The actions review GIFs, from the built actions review page. |
| `tools/clip_check.js`, `tools/test_player.js`, `tools/editor_check.js` | Clips against the schema and the parser, played to the end and linted (planted feet, ground and seat, reach, joint limits, kinks, seams, attachments); tests of the player and rig v2; the editor driven in Chromium. |
| `tools/extract_pose.swift`, `tools/pose_map.js`, `tools/test_pose_map.js`, `tools/typecheck_extract_pose.sh` | Reference video → draft clip on a Mac (Vision); the mapping in JavaScript, its tests, and a Linux type-check of the Swift script against stand-ins. |
| `tools/make_standins.py` | Makes `art/standins/` from the first PSD's parts (Pillow, NumPy); `--check` compares with the committed ones. |
| `tools/joint_lines.py` | Makes `art/*.png` from `art/original/`: the joint lines softened (`--check`, `measure`, `weights`, `poses`); run it, then `make_standins.py`, then `tools/watercolor-art/build_figure_parts.py`. |
| `tools/art_fill.py`, `tools/art_fill_review.js` | Interim art derived from her paint (round 6): rig v2's limbs with their covered joint ends filled to the spec's lengths (the stand-ins' `fills`; the version 1 parts and the pose maker's masks keep her drawing), hand shapes and eye and mouth states by warps of her hands and strokes; `measure` checks the ends against the spec. The review page with before and after: [`docs/specs/ui-mocks/art-fill/`](../../docs/specs/ui-mocks/art-fill/index.html). |
| `tools/load_art.js`, `tools/rig_page.js` | The art as the pages embed it (v1 parts, v2 images and slots) for the Node tools; a Chromium page with the rig and renderer for render checks and stills. `loadArt({ override: dir })` (or `LONGROAD_ART_OVERRIDE`) lays a lab-only override in the stand-ins' format over the art; without it the art loads as before. |
| `tools/optd/` | Option D, generated parts (lab only, never `art/`; [the prototype](../../docs/research/2026-11-14-option-d-prototype.md)): `reference.py` rebuilds the reference boy Roger edits; `cut.py` registers an edit to her parts and cuts eye and mouth attachments or a whole head, refusing images that are not edits of her figure; `hands.py` places a sheet of generated hands on her wrists; `hidden.py` fills the areas her arms cover from an edit without them; `assemble.py` lays the cuts out as an override; `preview.js` renders clips with her art and with the override side by side; `test_optd.py`. |
| `tools/rig_hash.js`, `tools/fixtures/clips-v1/` | Fingerprints of the walk, its meshes, its metrics and the player on the frozen version 1 clips; `test_player.js` holds the goldens. |
| `lab/motion-tune.js`, `tools/motion.js`, `tools/motion/`, `tools/test_motion_tune.js` | Clip edits by intent for agents tuning an action from a prompt in words ([`docs/handoffs/prompt-to-motion.md`](../../docs/handoffs/prompt-to-motion.md), the repo skill `.claude/skills/figure-motion`): retime, amplitude, offset, hold, ease, anticipate, overshoot, delay, pose, touch, look, mirror, micro-motion, vary, as pure operations and edit lists; `stats` (moves, ranges, speeds and the animation-principle checks in plain words), and `preview` / `compare` (the review scene as a GIF, a contact sheet, motion paths; variants side by side). Prompts and outcomes: [`clips/TUNING-LOG.md`](clips/TUNING-LOG.md). |
| `lab/pose-maker.js`, `tools/pose.js`, `tools/pose/`, `tools/test_pose_maker.js`, `lab/pose-fit.html` | The pose maker ([`clips/POSES.md`](clips/POSES.md)): a pose from a recipe in words (a base posture and part settings, solved on the character's own rig with balance, contact and limit checks) or from points marked on a drawing (a fitter, and the annotation page `build/pose-fit.html`); the catalogue of 133 poses in `clips/pose-recipes/`, compiled into `clips/poses.json`; contact sheets in [`docs/specs/ui-mocks/poses/`](../../docs/specs/ui-mocks/poses/). |
| `tools/keypose.js`, `tools/keypose/`, `tools/test_keypose_fit.js` | A key pose from the illustrator's sketch ([research](../../docs/research/2026-11-02-keypose-from-sketch.md)): the photographed sketch levelled and its ink found, the skeleton fitted (or the clip's own pose placed on it), then small corrective deformations of her parts, keyed into a clip as format version 5 `deform` ([`clips/FORMAT.md`](clips/FORMAT.md#deform-v5)); test sketches traced from her figure; media in [`docs/specs/ui-mocks/actions/keypose/`](../../docs/specs/ui-mocks/actions/keypose/). |
| `tools/pose_extremes.js` | Poses the rig joint by joint in the extreme poses of the first actions (seated, seat-off, arms overhead, a hand on the head, bending forward and back) and renders them with the lab's renderer; `--tex` swaps in other part images. |
| `tools/parts_audit.py` | Measures the parts (sizes, overlaps past each joint, contours on covered ends, the range each joint closes rigidly, areas hidden in the drawn pose) and draws the evidence images of the step 2 parts brief ([`docs/ui-artist/parts-v2-spec.md`](../../docs/ui-artist/parts-v2-spec.md)). |
| `tools/parts_visual.py` | Picture guides for the illustrator's step 2 parts brief, one idea per image with every part name beside a picture: writes the 12 PNGs in [`docs/ui-artist/parts-v2/visual/`](../../docs/ui-artist/parts-v2/visual/) (`[out_dir] [--only 03,07]`), with the numbers of `parts_audit.py`; Pillow and NumPy. |
| `tools/choreo.js` | Compiles a choreography sheet (format `longroad-choreo`: beats and each channel's `[time, value]` pairs) into a clip (format version 3), for the clips the beat sheets of `motion.js` cannot make, such as `sit_ground_down` and `sit_ground_up` from [`clips/choreo/`](clips/choreo/); times snap to 30 fps, nothing is added or smoothed (`<sheet.json> [--out clip.json] [--check]`). |
| `tools/picks_phase3.js` | The picks keyed afresh from beats (14 November 2026): each pick a sheet of beats for the side view, expanded into keys, so `clips/<name>.json` is rebuilt byte for byte (`look_around`, `nod`, `read_glance_up`, `seat_deep_breath`, `shift_weight`; `node tools/picks_phase3.js [name]`). |
| `tools/picks_phase2.js` | The phase 2 picks (14 November 2026): `read_glance_up`, `seat_deep_breath`, `look_around` and `shift_weight` rebuilt from their frozen predecessors by lead-and-follow, amount and counter edits. `picks_phase3.js` rewrote the same four clips from beats the same day; this script is kept as the record of how phase 2 was made (review item F-31, [`docs/reviews/2026-11-20-fixes-figure.md`](../../docs/reviews/2026-11-20-fixes-figure.md)). Running it would overwrite today's clips. |
| `tools/test_smoothness.js` | Tests of the smoothness measure (`tools/motion/smoothness.js`, `motion.js smooth`) on synthetic signals, then on the player's stand; pure Node. |
| `evidence/` | Version 5: rigid vs mesh, one walk cycle, the 30 frames of the 5° loop, landmarks. `walk-variants.png`: A, B and C at eight phases of the cycle (young, Steady, 5°; joints in blue). |

## Run

```sh
python3 examples/character-parts-lab/lab/build.py --review     # the lab and the action editor, and the walk review page in docs/specs/ui-mocks/walk/
open examples/character-parts-lab/build/parts-lab.html          # or AirDrop it to the phone
open examples/character-parts-lab/build/action-editor.html      # the action editor
python3 examples/character-parts-lab/lab/build.py --actions    # the actions review page and a copy of the editor in docs/specs/ui-mocks/actions/
node examples/character-parts-lab/tools/clip_check.js && node examples/character-parts-lab/tools/test_player.js && node examples/character-parts-lab/tools/test_pose_map.js
node examples/character-parts-lab/tools/test_motion_tune.js      # the clip edits by intent and the tuning examples' edit lists
node examples/character-parts-lab/tools/motion.js stats sit_down  # a clip measured and checked (ops, tune, apply, check, preview, compare: see its head)
node examples/character-parts-lab/tools/pose.js make --inline '{"name":"p","from":"sit_chin_hand","head":10}'   # a pose from words (clips/POSES.md)
node examples/character-parts-lab/tools/test_pose_maker.js       # the pose maker, the catalogue and the fitter (--page, --editor: in Chromium)
node examples/character-parts-lab/tools/test_keypose_fit.js      # key poses from a sketch: the fit on test sketches, the keyed clip (format version 5)
node examples/character-parts-lab/tools/rig_hash.js              # the walk's and the player's fingerprints (test_player.js checks them)
python3 examples/character-parts-lab/tools/joint_lines.py        # her parts with the joint lines softened (--check to compare)
python3 examples/character-parts-lab/tools/make_standins.py      # the rig v2 stand-ins (--check to compare)
node examples/character-parts-lab/tools/editor_check.js examples/character-parts-lab/build/action-editor.html
/usr/bin/python3 examples/character-parts-lab/tools/character.py list                      # the bodies (characters/index.json)
/usr/bin/python3 examples/character-parts-lab/tools/character.py add new.psd --name old --title 老人 --age old   # a new body
/usr/bin/python3 examples/character-parts-lab/tools/character.py check old                 # its report and characters/old/check.jpg
node examples/character-parts-lab/tools/test_characters.js && /usr/bin/python3 examples/character-parts-lab/tools/test_character.py
node examples/character-parts-lab/tools/character_check.js sheets docs/specs/ui-mocks/characters   # the review sheets and GIFs
node examples/character-parts-lab/tools/actions_review_media.js docs/specs/ui-mocks/actions/actions-review.html docs/specs/ui-mocks/actions
node examples/character-parts-lab/tools/walk_metrics.js         # motion spec, young, Steady, 5° (--slope 0, --matrix, --json)
node examples/character-parts-lab/tools/run_metrics.js          # the run's spec and checks (--matrix, --change); test_run.js asserts them
node examples/character-parts-lab/tools/scarf_metrics.js        # the scarf and the hair on every path (--quick, --json); test_scarf.js asserts them
node examples/character-parts-lab/tools/check_motion.js examples/character-parts-lab/build/parts-lab.html
node examples/character-parts-lab/tools/walk_review_media.js docs/specs/ui-mocks/walk/walk-review.html docs/specs/ui-mocks/walk
node examples/character-parts-lab/tools/bake_loop.js examples/character-parts-lab/build/parts-lab.html \
     examples/character-parts-lab/tools/banks.json examples/character-parts-lab/build/banks
cd examples/widget-animation-mvp && python3 Tools/bake_runner_fonts.py --banks ../character-parts-lab/tools/banks.json \
     --frames ../character-parts-lab/build/banks --out ../character-parts-lab/build/fonts
```

`walk_metrics.js`, `clip_check.js`, `test_player.js`, `test_pose_map.js`, `test_motion_tune.js`, `test_characters.js` and `motion.js` (except `preview` and `compare`) need only Node. The other Node scripts need Playwright with Chromium, and `walk_review_media.js` and `character_check.js sheets` also ffmpeg; Python needs Pillow for the evidence images (and fontTools for the fonts, NumPy for extraction and the characters; `build.py` needs only the standard library). In the cloud sessions run Python as `/usr/bin/python3`. All are build-time tools, never shipped. The pages use WebGL and no libraries.

Which tests a routine runs (as of 14 December 2026): `tools/figure-rig/intake.py --check` (in `tools/check.sh` and
`.github/workflows/figure-linux.yml`) runs `clip_check.js`, `test_player.js`, `test_characters.js` and `test_motion_tune.js`.
`test_pose_map.js`, `test_pose_maker.js`, `test_keypose_fit.js`, `test_run.js`, `test_scarf.js`, `test_smoothness.js`,
`test_character.py`, `test_psd_read.py` and `tools/optd/test_optd.py` are not run by a routine: run them by hand after a change
they cover (about a minute and a half in all, and five more for `test_optd.py`). Run by hand on 14 December 2026, eight pass;
`test_pose_maker.js` fails its third test, because `clips/poses.json` is stale for three poses (`cover_mouth`, `wipe_brow`,
`gasp`: the far arm compiles up to 7 degrees away from what the file holds). `node tools/pose.js compile` rewrites the file;
that changes poses, so it waits for a look at the three (docs/progress.md, Owner to-dos, item 17).

## How the figure moves

- **Skeleton** (`lab/rig.js`): the motion lab's gait (heel strike, flat foot, heel rise, swing), two-bone leg IK, κ split over hip / mid-spine / neck, spirit (head pitch, foot lift, cadence) and springs, with bone lengths taken from the art (unit = 240 PSD px ≈ the thigh). The walk's numbers come from one parameter set in `walk-variants.json`.
- **Parts**: each part follows the bone it was drawn on. A part's rest bone comes from the landmarks, so the art keeps its drawn shape and only the pose changes. The far leg is drawn about 13 % shorter than the near leg; the lab stretches it along the bone to match (visible in slow motion; a redrawn far leg would remove it).
- **Bending, three levels** (lab control "变形方式" and "柔软度"):
  1. *Rigid*: every part rotates about its joint. Knees bulge and sleeves meet like two sausages (`evidence/rigid-vs-mesh.png`).
  2. *Mesh*: each part is a grid; points near a joint blend the two bones (linear blend skinning), so knees, elbows, the waist and the shoe at the ball bend without seams.
  3. *Curve* (flex 0.8 by default): root, middle and end joints define one smooth curve through them, and every point maps onto it by distance along the limb and offset from its centre line, so a whole arm or leg bends as one piece. Swinging arms also bow back (drag) and spring back at the ends of the swing.
- **Secondary motion**: head and arm springs, forearm and wrist follow-through, shoulder following the arm, scarf tail on three segments: since 9 November 2026 it hangs from the knot (gravity, the relative airflow of the walk and the run, a share of the knot's acceleration, never in front of the back, a slow light drift; critically damped springs), drawn behind the near arm; the hair moves rigidly with the head (`scarf` in `lab/rig.js`, `clips/FORMAT.md` "Springs", [the notes](../../docs/research/2026-11-09-scarf-hair.md); before, the tail kept the painted streaming direction with a spring on the chest's acceleration and a fixed 4° flutter).

## Changes from Roger's feedback (24 October 2026)

Code comments name the lab version that introduced a change ("Round 2" = version 2; version 1 was the first build). Version 5 is walk variant A.

| Version | Roger's feedback on the previous version | Change |
| --- | --- | --- |
| 2 | "弯腰驼背走的太猥琐" (the hunched walk looks furtive) | No extra art lean; lean split hip / mid / neck 35 / 45 / 20 % instead of the plan's 20 / 45 / 35 %; the head cancels most of the lean (gaze level); straighter stance legs. |
| 3 | Still furtive and unnatural | Diagnosis from one cycle, frame by frame: steps were about 15 % of body height (people walk about 40 %), so the figure shuffled. Stride ×1.9 (the art itself draws that stride); both shoulders on one point (the far arm seemed to reach forward); the arms swing further back than forward. |
| 4 | The first two changes are good, drop the third; now smoothness and joint flexibility | Arm swing back to version 2 (version 3 kept as the lab option "手臂摆法"). Smoothness: hard clamps replaced by continuous curves: a smooth minimum plus a fast spring for hip height, a Hermite swing that starts with the toe-off velocity (a sign error there caused a hitch once per step) and lands at rest, a quintic heel-strike roll, soft IK reach. The largest knee velocity jump per 1/240 s fell from 1.17 to 0.20 units/s (median 0.05). Flexibility: wrist follow-through, shoulder follow, toe bend. |
| 5 | "上限是30帧率": joints should bend naturally, not swing mechanically | Curve bending with arm drag (above). Review videos from here on at 30 fps. |
| Loops | Reference: WidgetAnimation | One-second loop mode and the exporter below. |

## Walk variants (28 October 2026)

Roger: "现在进入动画阶段组织一个团队，目前动画的正常走路姿势怎么优化，基于原作人物的腿设计应该是稍微大幅度地走路，现在把正常走路这一步做好" (get the normal walk right; from the original figure's leg design it should be a somewhat larger-amplitude walk). Review page and GIFs: [`docs/specs/ui-mocks/walk/`](../../docs/specs/ui-mocks/walk/).

**The normal walk**: young body (`body` 0, σ 1.15, κ 0), Steady spirit (`spirit` 1), a 5° slope, also checked on level ground and at 11°. Three parameter sets in `walk-variants.json`:

- **A**, the lab as it is (version 5).
- **B**, somewhat larger: stride +15 %, a little more lift in swing, arm swing 20° → 23°, the same 1.18 s beat. **Recommended.**
- **C**, larger: stride +30 %, lift and arm swing scaled to match (26°), a 1.08 s beat.

### What A does, measured

`tools/walk_metrics.js` on A (young, Steady, 5°) shows a crouch: the stance knee stays bent 37° through mid-stance and 34° at heel strike (people: about 5–10° and 5°), and the thigh never swings behind the hip (+9° to +50°; people: about +25° to −15°). The hip sits behind its feet: at heel strike the front leg reaches 30° ahead of the hip and the back leg only 11° behind (the drawing: 33.5° and 31.6°). That bent-legged, sitting-back walk is what reads as small and furtive, more than the stride length. On level ground its bob is 4.45 % of body height (outside the natural 2–3 %), and the hip spring trails the falling hip, leaving a foot up to 6.6–7.9 px short of its target (14 of 80 body, spirit and slope cases flagged by `--matrix`).

Scaling A's stride alone makes it worse (bob 4.1–8.1 %, thigh 50–56° at heel strike, feet up to 16 px short). So B and C change how the stance carries the body, not only the stride:

- The hip vaults over a nearly straight stance leg: each foot may be 0.996 of the leg's length from the hip (`footReach`, A 0.955), and the knee IK eases only past 0.997 (`ikSoft`, A 0.965).
- The feet land under the hip, not ahead of it (`bias` −0.29 / −0.32, A +0.06); on an upslope the lower trailing foot would hold the hip down, so the feet land further forward per unit of slope (`biasSlope` 1.95).
- The trailing foot rolls onto its ball to −60° before toe-off (`push`, A −32; the drawn far foot: −56°), and the heel strikes toe-up 18° / 20° (`strike`, A 14; the drawn near foot: 18°).
- The hip's smoothing spring follows its target without lag (`hipTrack`), so no foot is left short.
- B lets the legs alone set the hip height; C, whose stride would otherwise lift the bob past 3 %, caps the mid-stance peak with the wanted height (`hipReach` 0.99, `bobAmp` 0.048).

The values of B and C come from a fit of these posture keys to standard human sagittal gait (Perry and Burnfield; Winter) on 0°, 5° and 11°, with the kink and foot-miss limits as constraints, then checked by eye frame by frame. B and C share `footReach`, `hipSoft`, `hipTrack`, `ikSoft`, `push` and `biasSlope`.

### The "large" reference from the drawn legs

The PSD's legs are the classic contact key pose: the near leg at heel strike (thigh +34.8°, knee 3°, foot +18.3°), the far leg pushing off (thigh −10.7°, knee 38.9°, foot −55.8°), ankles 0.411 body heights apart, legs +33.5° and −31.6° from the hip (`walk_metrics.js` prints it as `drawn pose`). That is the art's own "large" stride, and the reference here.

- **Bone lengths**: thigh 1.00 unit, shin 0.93, leg 1.93; the hip stands about 2.1 units over the ground (43 % of body height; the head is large).
- **The drawn spread cannot be walked**: with both ankles a full drawn half-spread from the hip and the legs straight, the hip would sit about 0.25 units (5 % of body height) below its mid-stance height at every contact, twice the natural 2–3 % bob. It is a key pose, not a cycle.
- **The natural ceiling**: with the bob held to 3 % and the knees nearly straight, the widest contact the legs allow is about 0.33 body heights, 80 % of the drawn spread. C reaches 0.324 (79 %) with a 2.8–2.9 % bob. Fits at ×1.4 and ×1.5 of A's stride kept the bob under 3 % only by bending the landing knee 39–45°, the crouch again.
- **So**: A = 63 % of the drawn spread, B = 68 % (halfway to the ceiling), C = 79 % (at it). B also lands with the drawn front thigh (35.4° against 34.8°), foot (18° against 18.3°) and trailing knee (40.9° against 38.9°).

**Cadence**: people keep step length over cadence nearly constant across speeds (the walk ratio, about 0.0065 m per step/min, Sekiya and Nagasaki), about 0.0073 hip heights per step/min. A's ratio is 0.0066: its steps are about 10 % short for its beat. B keeps the 1.18 s beat at 0.0072; C's longer step goes with a slightly quicker 1.08 s beat (0.0075). For a person with a 0.85 m leg that is 0.96, 1.05 and 1.32 m/s (Froude number 0.11, 0.13, 0.21; people prefer about 1.3–1.4 m/s).

### Parameters

`walk-variants.json` holds one set per variant; `normalWalk` records the conditions above, `recommended` the proposed set and `chosen` Roger's pick (C, below). Units: lengths in rig units (240 PSD px, about the thigh), angles in degrees, `LEG` = thigh + shin = 1.93 units, σ = the body's stride scale, a share of stance or cycle as a fraction. The keys are the rig's (`solve`, `stance` and `legFoot` in `lab/rig.js`):

```text
label, caption   the variant's letter and its Chinese caption for Roger (A：现在的步子, B：大一点（建议）, C：再大一点)
cycle       s     one walk cycle (two steps) at Steady: T = cycle / spirit cadence (a one-second widget loop overrides it)
stepLen     unit  base step length (the motion lab's 0.62): step = stepLen × stride × σ
stride      ×     step multiplier (A 1.9 = version 3's "stride ×1.9"; B ×1.15, C ×1.3 of it); hip travel per cycle D = 2 × step × cos(slope)
beta        share stance share of the cycle (0.6: each foot is down 60 % of the time)
bias        unit  where the heel lands: 0.5 × D × beta + bias ahead of the hip; the heel then travels D × beta back under it
biasSlope   unit  added to bias per unit tangent of the slope (on an upslope the feet land further forward)
lift        unit  swing foot lift: lift × spirit lift + liftBase, a smooth bump at mid-swing on top of the swing curve
liftBase    unit  the part of the lift every spirit has
rollIn      share share of stance from heel strike to flat foot (the toe-up angle eases out over it)
heelRise    share share of stance where the heel starts to rise; the foot then pivots on its ball
strike      deg   toe-up angle of the foot at heel strike, against the ground
push        deg   foot pitch at toe-off, against the ground (negative = heel up); swing starts with that turn's speed
bobAmp      unit  amplitude of the wanted hip bob (twice per cycle), added to the wanted hip height
bobPhase    share where in the cycle the wanted bob is lowest (and half a cycle later)
hipReach    × LEG wanted hip height: ankle height + hipReach × LEG + bob (a ceiling; above footReach the legs alone decide)
footReach   × LEG the hip stays within this distance of both ankle targets (the stance leg's straightness)
hipSoft     unit  softness of the smooth minimum of those limits (larger: rounder hip path, more knee bend where they meet)
hipTrack    bool  the hip's 0.035 s smoothing spring follows its target's velocity, so it does not trail a falling hip (A: false)
ikSoft      × LEG share of full leg length past which the knee IK eases, so the knee never snaps straight
lean        deg   forward lean added when walking (split hip / mid-spine / neck 35 / 45 / 20 %; slope adds 0.3° per degree)
leanSway    deg   lean wobble, twice per cycle
armAmp      deg   upper-arm swing either side of hanging, × (0.75 + 0.25 σ) × (0.8 + 0.2 spirit lift); opposite to the same side's leg
elbow       deg   elbow bend with the arm at the back of its swing
elbowSwing  deg   the bend grows by 2 × elbowSwing towards the front of the swing
```

| Key | A | B | C |
| --- | --- | --- | --- |
| `cycle` | 1.18 | 1.18 | 1.08 |
| `stride` | 1.9 | 2.185 | 2.47 |
| `bias` / `biasSlope` | 0.06 / 0 | −0.294 / 1.95 | −0.321 / 1.95 |
| `lift` | 0.16 | 0.22 | 0.26 |
| `heelRise` / `strike` / `push` | 0.6 / 14 / −32 | 0.45 / 18 / −60 | 0.545 / 20 / −60 |
| `bobAmp` / `bobPhase` / `hipReach` | 0.035 / 0.1 / 0.99 | 0.05 / 0.085 / 1.033 | 0.048 / 0.132 / 0.99 |
| `footReach` / `hipSoft` / `hipTrack` / `ikSoft` | 0.955 / 0.045 / false / 0.965 | 0.996 / 0.038 / true / 0.997 | same as B |
| `armAmp` | 20 | 23 | 26 |
| Same in all three | `stepLen` 0.62, `beta` 0.6, `liftBase` 0.03, `rollIn` 0.14, `lean` 2, `leanSway` 0.8, `elbow` 14, `elbowSwing` 8 | | |

### Motion spec

`node tools/walk_metrics.js` (young, Steady, 5°; level ground in brackets where it differs). Body height H = 1,168 PSD px, sole to crown. Hip = the thigh from vertical, + forward. Knee = flexion, 0 = straight. Ankle = the sole against the line square to the shin, + toes up (the drawn near foot reads −13.5°). Human references are for normal adult walking.

| | A | B | C | People |
| --- | --- | --- | --- | --- |
| Cycle / cadence | 1.18 s / 102 steps/min | 1.18 s / 102 | 1.08 s / 111 | 100–120 |
| Stride (hip travel per cycle) / H | 0.555 | 0.638 | 0.721 | about 0.8 (longer legs) |
| Stride / hip height | 1.34 | 1.46 | 1.67 | 1.4–1.7 |
| Ankle spread at contact / drawn spread | 0.258 H, 63 % | 0.278 H, 68 % | 0.324 H, 79 % | |
| Pelvis bob, peak to peak, two lows per cycle | 2.8 % H (4.45 %) | 2.5 % (2.5 %) | 2.8 % (2.9 %) | 2.5–3 % |
| Hip range; at heel strike | +9 … +50°; 46.5° | −7 … +45° (−11 … +40°); 35.4° | −14 … +50° (−19 … +45°); 39.3° | about −15 … +25° |
| Knee at heel strike / loading / mid-stance / toe-off / swing peak | 34 / 43 / 37 / 56 / 75° | 19 / 20 / 10 / 30 / 67° | 20 / 31 / 14 / 22 / 73° | 5 / 15–20 / 5–10 / 35–40 / 60–65° |
| Ankle range; at heel strike / toe-off | −3 … +34°; +7 / +19° | −30 … +17°; +6 / −19° | −29 … +24°; +6 / −20° | −20 … +10°; 0 / −15 … −20° |
| Swing: knee height / foot clearance | 27.2 / 5.8 % H | 27.8 / 6.3 % H | 28.3 / 7.0 % H | |
| Arm (upper arm from vertical), total swing; elbow | −18 … +19°, 38°; 12–32° | −21 … +22°, 43°; 11–33° | −23 … +25°, 48°; 10–34° | 30–40° at 1.0–1.3 m/s |
| Head against the drawing; trunk lean | −1.6 … −0.4°; 1.3–2.8° | −1.5 … −0.6°; 1.3–2.8° | −1.6 … −0.6°; 1.3–2.8° | level |
| Far leg and arm | half a cycle after the near ones (all three); each arm swings against its own side's leg | | | |
| Foot short of target / stance slip | 1.4 px (6.6 px) / 0 | 0.1 px (0.2) / 0 | 0 / 0 | |
| `--matrix` (5 bodies × 4 spirits × 4 slopes): worst miss, slip, kink; bob | 7.9 px, 0, 17.9; 0.5–4.7 % | 0.5 px, 0, 13.4; 0.9–2.6 % | 0.2 px, 0, 12.1; 0.9–3.0 % | |

### Motion check

`node tools/check_motion.js build/parts-lab.html` (largest velocity jump over the median one, two cycles at 240 Hz; foot miss in PSD px):

| Case | A: hip y / knee x / ankle y, miss | B | C |
| --- | --- | --- | --- |
| Young, Steady, 5° (the normal walk) | 9.5 / 4.7 / 10.5, 1.4 | 8.8 / 7.1 / 7.8, 0.1 | 8.5 / 5.8 / 5.9, 0 |
| Young, Steady, 0° | 10.2 / 5.7 / 18.0, 6.6 | 9.7 / 9.0 / 8.2, 0.2 | 8.5 / 6.6 / 5.7, 0 |
| Level body, Steady, 5° | 8.4 / 4.4 / 6.7, 0.2 | 11.5 / 5.1 / 7.5, 0 | 9.7 / 4.9 / 5.7, 0 |
| Young, Go, 0° | 9.6 / 4.9 / 16.1, 7.9 | 11.5 / 11.9 / 7.5, 0.5 | 9.2 / 11.4 / 8.2, 0.2 |
| Old, Recover, 18° | 1.4 / 8.7 / 4.4, 0 | 2.8 / 2.8 / 5.0, 0 | 1.5 / 3.9 / 5.3, 0 |

No variant has a kink, a jump in velocity. Sampled at 960 Hz instead of 240 Hz, a velocity jump would raise its ratio fourfold; the ratios stay put, so they are short acceleration peaks (the hip turning up after heel strike; in B and C the swing knee straightening just before heel strike, which people do too). The ones that grow a little are A's ankle at heel strike (16 → 20) and that knee peak in the faster Go spirit (B 12 → 17, C 11 → 15); they stay continuous. B and C stay at or below A's largest ratios.

### Recommendation: B

Roger asked for "稍微大幅度" (somewhat larger). B is that: 15 % longer steps at the same beat, standing up on the stance leg as the drawing does, every measure in the middle of the natural range (bob 2.5 %, knee 10° at mid-stance and 19–20° on landing), a calm 1.05 m/s. C is the ceiling of a natural walk for these legs: bob near 3 %, a deeper 30° landing knee and a quicker beat, more brisk than calm. Most of B's gain over A comes from standing tall, not from the extra length: the thigh's swing grows from 41° to 52°.

### Roger's choice: C (28 October 2026)

After the review page, Roger chose C: "C 版本走路最自然" (C walks the most naturally). `walk-variants.json` records it as `chosen`; the lab page opens on C. The review page and its GIFs stay as they were reviewed. The widget banks (`tools/banks.json`) still name no walk, so they keep A until the loops are baked again.

## The run (9 November 2026)

The scene's running posture (the watch reports exercise) plays a run: `walk-variants.json` `runs.run` (`chosenRun`), a walk
parameter set the walk's generator plays, with a flight phase and eight keys only a run has (each absent from the walk sets, whose
arithmetic stays bit for bit as it was; `tools/test_player.js`'s walk fingerprints): `liftPeak` (the swing's lift peaks at 40 %: the
heel kicks up behind the body early in the swing), `cadenceGain` (0.6 of the spirit's cadence change: 151–182 steps a minute from
Recover to Go), `leanSlope` (0.5° of lean a degree uphill), `strideSlope` (the step shortens by 0.6 × tan of the slope), `armOffset`
(the swing's centre 19.3° back: the arm swings mostly behind the body), `airReach` (a foot in the air holds the hip down less for most
of its swing, so the hip is lowest at mid-stance and rises through the flight), `followThrough` (a fifth of the arm's swing speed
reaches the forearm's and wrist's follow-through and the arm's bow: a relaxed hand, no whip) and `armLead` (the arm's and the elbow's
springs are led by their own lag, so the arms swing on the legs' phase). The lab's version-5 run it replaces was never reviewed.

**The arms** (9 November 2026, Roger: "跑步姿势的手臂摆动很不自然"; [run-arms](../../docs/research/2026-11-09-run-arms.md)): the first
run's arm followed its target through the walk's springs (half-lives 0.07 s and 0.09 s), which trail a swing at the run's cadence by
49° and 60° of the cycle: the arms swung a quarter cycle off the legs, the elbow bent most as the arm was already coming back, and the
hand paddled a loop up to shoulder height in front of the body. Now each arm is furthest back as its own foot lands and furthest
forward as the other lands, swinging 60° from the shoulder (from 48° behind straight down to 12° ahead of it), the elbow 79–93° (a little more bent at
the front), the hand from beside the hip to the lower chest, the forearm about level at the front. Through a change of gait to or
from the run the arms read the change 0.2 s ahead (`armGait`), so the elbows bend and the new swing comes in a little before the
legs' (as a runner's arms lead the break into a run) rather than late, when the run's quicker swing would add to the fold: no arm
moves more than a fifth past the steady gaits' fastest point in a 30 fps frame (`run_metrics.js --frames`).

| Young body, Steady, 5° | Run | Reference (a jog, about 3 m/s) |
| --- | --- | --- |
| Cycle, cadence | 0.70 s, 171 steps/min | 160–180 |
| Duty factor (a foot on the ground), flight a step | 0.36, 0.10 s | 0.30–0.40, 0.08–0.12 s |
| Stride (2 steps) over leg; speed at a 0.85 m leg | 2.35; 2.9 m/s (Froude 1.0) | 2.3–2.8; 2.5–3.5 m/s |
| Hip bob | 8 % of the leg, lowest at mid-stance | 7–10 %, lowest at mid-stance |
| Knee at strike, mid-stance peak, swing peak | 37°, 54°, 113° | 15–30°, 40–50°, 90–120° |
| Trunk lean | 5–7° (0°: 4–6°, 18°: 9–11°) | 5–10°, more uphill |
| Upper arm swing; elbow | 60° (48° behind straight down to 12° ahead), furthest back as its own foot lands; 79–93° | 50–80°, mostly behind; 80–100° |
| The hand | from the hip (0.10 of the way up to the shoulder) to the chest (0.68), the forearm 15° above level at the front | hip to chest |

`node tools/run_metrics.js --matrix` (every body, spirit and slope): planted heels and balls slide under 0.8 px, no sole more than
3 px in the ground, both feet at least 4.7 px clear at mid-flight, knees 12–122° and elbows 79–93° (never bent backwards), the
loop's seam 0 px, the foot miss under 3 px. `node tools/run_metrics.js --arms` measures the arms (against the legs, the hand's
heights, the elbow, the forearm, the hand's loop and speed). `tools/test_run.js` asserts them.

**A change of gait** (walking to running and back, or one walk set to another) eases the old set into the new one key by key over
0.7 s (`GAIT_CHANGE`, smoother): the speed, the cadence, the stance's share, the lift, the lean and the arms change together and the
phase runs on, so no stride stutters. Meanwhile, and until each foot has landed once after it, a foot on the ground stands where it
landed and lifts where the gait in force would lift it, a foot leaving the ground swings from where it is at the speed it has, and
the swing lands at the gait's landing point at rest in the world (`anchored`; with a constant gait these are the constant gait's own
positions, so the solver then goes back to `legFoot`). Through the change: planted feet slide under 0.7 px, no joint's velocity
jumps more than the gaits' own in one 1/240 s step (`run_metrics.js --change`). The Swift port (`Sources/FigureRig/WalkSolver+GaitChange.swift`)
matches within 0.01 px (`tools/figure-rig/export_lab_run.js`, `RunGoldenTests`). The lab page's posture buttons (走路, 跑) change it
live.

### Candidates after Roger's look (18 November 2026; none adopted)

Roger, after watching TestFlight 1826.2 on his phone: "目前跑步姿势完全不自然要改" (the run looks completely unnatural; change it). The
child (the reference figure on a child day, Steady, level ground and slopes), drawn by the app's own pose source at 30 fps
(`tools/figure-rig/app-probe` built in a scratch folder, `render_figure_walk.py`, `render_figure_home.py`) and read frame by frame:

1. **No lean.** The trunk leans 5–7° (hip to neck), but she painted the coat leaning 13°, so the coat is turned 6–8° back from her
   drawing: it stands as upright as the walk's (10° back). A larger `lean` alone does not cure it: the walk's split (pelvis 35 %,
   chest 45 %, neck 20 %) tips the chest and leaves the hem, so the coat bends at the waist, the hunch Roger rejects.
2. **The legs work in front of a low hip.** Thigh −12° to +62° (people at a jog about −20° to +45°); knee 37° at strike, 54° at
   mid-stance, 30° at toe-off, never straighter than 24° (people about 15–25°, 40–45°, 15–20°); the ankle lands 115 px ahead of the
   hip. Under the upright coat that reads as a high-kneed prance, not a run.
3. **A small bounce.** The hip rises and falls 3.2 % of the height (a jog about 4–6 %, a child more), so the flight hardly shows.
4. **A pushing hand.** Her open hand continues the forearm, so at the front of the swing it points ahead and up, like a hand held
   out to stop something, not a runner's relaxed one.

Not at fault: the arms swing against the legs (the 9 November fix), planted feet slide 0.25 px, no knee or elbow bends backwards,
the far leg stays drawn, the loop's seam is 0 px.

**Two run-only keys** (lab/rig.js; no set has them yet, and a set without them takes the arithmetic exactly as before:
`test_player.js`'s walk and run fingerprints are unchanged): `leanHip`, the pelvis's share of the lean (0.35, the walk's; the chest
takes the rest of the pelvis's and chest's 0.8, the neck its 0.2), so with 0.8 the trunk tilts from the hip as one piece; and
`wristDrop`, degrees the hand hangs below the forearm's line (0, the walk's).

**The candidates** (whole run sets in [`run-variants.json`](../../docs/specs/ui-mocks/run/run-variants.json), the films and sheets
beside it). The legs come from a grid search against human jogging at Steady 5°, with the bounce's shape held (one low a step, at
mid-stance; no hop after toe-off; the hip's fastest rise within 1.4 times a sine's) and then the matrix's corners (bodies 0, 2 and 4
× Go and Recover × 0°, 11° and 18°: no contact, flight, sole, knee or reach check of `test_run.js` failing); the trunk, arms and hands
by eye on the app's drawing, the child first, then the grown-up and the older man. The run's lean adds to his painted stoop, so the
tilt comes from `leanHip`: A leans him 3° more than now, where `lean` 16 alone would add 7°.

| Young body, Steady, 5° | Now | A 自然慢跑 | B 更有劲 | C 孩子气一点 | A jog |
| --- | --- | --- | --- | --- | --- |
| Cadence; duty; flight a step | 171; 0.36; 0.10 s | 171; 0.33; 0.12 s | 182; 0.32; 0.12 s | 194; 0.34; 0.10 s | 160–180 (a child more); 0.30–0.40; 0.08–0.12 s |
| Speed at a 0.85 m leg | 2.9 m/s | 2.9 | 3.2 | 2.9 | 2.5–3.5 |
| Hip bob, % of height | 3.2 | 4.7 | 4.6 | 5.2 | about 4–6 |
| Thigh; at strike | −12…+62°; 34° | −16…+52°; 25° | −17…+53°; 26° | −12…+52°; 23° | about −20…+45°; 20–25° |
| Knee: strike, mid-stance, toe-off, swing | 37, 54, 30, 113° | 27, 50, 22, 99° | 25, 50, 21, 98° | 25, 52, 28, 99° | 15–25, 40–45, 15–20, 90–110° |
| Ankle ahead of the hip at strike | 115 px | 91 | 100 | 78 | |
| Trunk (hip to neck); the coat against her drawing | 5–7°; 6–8° back | 10–12°; 1–3° back | 12–15°; 1° back to 2° on | 7–10°; 4–6° back | 5–10° more than walking |
| Upper arm; elbow; forearm at the front | −48…+13°; 79–93°; 15° up | −44…+16°; 77–92°; 17° | −45…+18°; 77–92°; 19° | −47…+18°; 74–90°; 17° | 50–80° of swing; 80–100° |
| The hand below the forearm's line | 0° (ahead) | 20° | 20° | 25° | relaxed |
| Planted foot slide; sole in the ground; both feet clear mid-flight | 0.25; 1.4; 9.2 px | 0.25; 0.9; 12.6 px | 0.09; 0.5; 12.7 px | 0.07; 1.6; 11.9 px | |
| Largest velocity jump; pops (the run / walk → run → walk, `motion.js smooth`'s scenes) | 288 px/s; 12 (549) / 11 (557) | 354; 25 (623) / 12 (620) | 416; 35 (698) / 16 (783) | 380; 44 (781) / 18 (786) | |

The pops are the toe tips just after toe-off, as now, and a knee once a step at 354–573 px/s (under the 600 px/s at which
`transitions.js` reads a pop); none an arm's, no C1 break. In a 30 fps frame through walk ↔ run no arm moves more than 1.2 times the
steady gaits' fastest point (A 82 against 71 px). Over the whole matrix (`test_run.js`'s checks as if adopted), A passes all but the
young body's trunk-lean bound (the redesign), a duty of 0.327 in one case (Steady, 11°) and the arms' opposition on the lab's oldest
body row (κ 0.5: −0.59 against −0.6); B also its faster run's longer flight (duty to 0.317) and the forearm's 20° bound by 0.4°; C
its cadence (205 at Go against 190).

**Adopting a candidate** (only when Roger picks; until then `chosenRun` and the Swift port stay as they are):

1. `walk-variants.json`: `runs.run` becomes the chosen set; `runComment` names the ten run keys.
2. FigureRig: `WalkGait` gains `leanHip` (default 0.35) and `wristDrop` (0) (stored, coded, mixed in `mixed`); `WalkSolver` carries
   the gait in force's values in `Lower`, splits the lean by `leanHip` only when it differs from `RigSkeleton.leanSplit.hip` and
   subtracts `wristDrop` from the hand's angle only when it is not 0 (the lab's rule, so every walk set and the stand stay bit for
   bit); `WalkGait.run` takes the chosen values. A scratch port written that way matched the lab's run fixture for A within
   0.00001 px on `export_lab_run.js`'s six cases (the run on four slopes, bodies and spirits; two walk ↔ run changes).
3. Goldens and tests: `node tools/figure-rig/export_lab_run.js`; `test_player.js`'s `run` and `runMeshes` fingerprints (the walk's
   stay); `test_run.js`'s bounds above, as the choice moves them, and the Swift `RunMotionTests` alike; the app probe's
   `release-poses` (the two running cases); SceneRendering's version (the drawn run changes); then a Mac round.

## Actions (28 October 2026)

Roger asked for human actions next: smooth, natural and expressive gestures ("要自然传神啊"), starting with sitting down and
standing up, scratching the head and stretching, and later looking around, yawning, drinking, waving and reading. The plan he
accepted: walking stays procedural; one-off actions are keyframed clips, layered over it with 0.2–0.4 s crossfades, transitions
on foot plants, IK targets (feet pinned to the ground or a seat, a hand reaching the head), automatic secondary motion (scarf and
hair follow-through, breathing, blinks) and part swaps for hands and faces. Review media: [`docs/specs/ui-mocks/actions/`](../../docs/specs/ui-mocks/actions/).

**The clip format** ([`clips/FORMAT.md`](clips/FORMAT.md), version 1, with [`clips/clip.schema.json`](clips/clip.schema.json)) is
the contract the Swift player in `FigureRig` (`FigureActionPlayer`, 30 October 2026) implements. In short: per-bone channels in the rig's bone names, each absolute in
its parent's frame, so the walk and the stand decompose exactly into the same channels; keys with smooth (monotone Hermite),
linear, hold or Bézier easing; IK targets for the hands, feet and hip in head, chest, root, ground or seat space, with weights,
and pins that capture where an effector is; part swaps and draw-order arrangements as step keys; events (`footPlant`,
`loopStart`, `canInterrupt`, `contact`); tracks (`body`, `gesture`), masks, override or additive layering, fades, loops held until
released, and chaining (`exit.next`).

**Format version 2** (30 October 2026, `claude/rig-v2`): additive; a clip that uses a new key says version 2 and one that uses
none stays version 1. It adds per-key tangent slopes, additive clips over a reference pose, postures on entry and exit, weighted
exits, a head look-at, hand targets in bone spaces (a hand on the head or a knee, landing its end, with its angle and elbow side),
swaps on the step 2 slots, draw-order arrangements as data, foot locks and per-bone springs ([`FORMAT.md`](clips/FORMAT.md),
"Version 2: what it adds").

**Rig v2** (the same day): the rig is ready for the illustrator's step 2 parts ([`parts-v2-spec.md`](../../docs/ui-artist/parts-v2-spec.md)).
`createRig(ART, WALKS, { parts: 'v2' })` (and the player's `parts` option) draws the spec's slots, each showing one attachment
(`hand_near.scratch`, `eye.closed`); real art in `art/` wins, else the stand-ins in `art/standins/`; slots without art (the toe split,
the props, the hair tufts) are not drawn. The torso is a chest over a pelvis, turning at the waist with a short blend instead of
bending as one sweater; a shoulder cap turns with half the upper arm; the toes bend at the ball once they are parts. Version 1 (the
first PSD's 20 parts) stays the default while that art is in, so the walk, its meshes and its metrics are unchanged bit for bit
(`tools/rig_hash.js`). The stand-ins are cut from her own pixels, not painted: the torso split at the waist with a feathered band and
a seat from the near thigh's paint, a soft shoulder cap from the sleeve and the sweater, copies of the hands, and the eyes and mouth
split from her features with the closed and half-closed eyes made from her upper-lid stroke. When the step 2 PSD arrives, only the
images change.

**The player** (`createActionPlayer` in `lab/rig.js`) steps at 240 Hz and is deterministic with a seed. It stops the walk on the
next foot plant (the planted foot pinned and rolling flat, the other stepping up beside it, the hip braking at a constant rate)
and starts it with one step that hands over to the walk at a heel strike; composites the clips by mask; solves the hip, feet and
hands after forward kinematics; and adds breathing (about 0.25 Hz), blinks every 3–6 s for 100–150 ms (a part swap), forearm, hand
and head follow-through where clips move them, and hair and scarf motion on the final pose (rig v2: from a table of per-bone springs,
set globally or per clip). The walk itself is unchanged, bit for bit. Standing feet are pinned exactly where the stand means them
(30 October 2026, found by the Swift port): they no longer drift up to 0.5 px with the stand's sway or jump 0.8–1.9 px when a stop or
a start hands over.

**The action editor** (`lab/editor.html` → `build/action-editor.html`, and a copy in `docs/specs/ui-mocks/actions/`): one
self-contained page for Safari on a Mac and on an iPad, labels in Chinese. Open the file in Safari; on an iPad, AirDrop it, save it
to Files and open it in Safari.

- Timeline with a row per channel (bones, IK targets, part swaps, draw order, events) in folding groups; double-tap to key, tap to
  select (shift or ⌘ to add), drag to move on the 30 fps grid, Delete; copy and paste a pose (⌘C, ⌘V).
- Posing on the figure: 「转关节」 drags a joint to turn its bone (FK); 「拉手脚」 drags a wrist or an ankle to solve the limb (IK);
  an active IK target can be dragged in its space. Posed bones join the clip's mask.
- 「曲线」: easing presets (平滑, 匀速, 定格, 缓入, 缓出, 缓入缓出, 回弹) and a Bézier with two handles; the channel's value over the clip.
- Playback at 30 fps at 1×, ½× and ¼×, in a loop range set with the flags on the ruler; 「洋葱皮」 shows the previous and next key.
- 「场景」: the ground's slope, and a seat (stone or bench) of adjustable height, front edge and depth.
- 「参考视频」: a local video of a person acting the motion, under the figure, with opacity, size, offset, mirror and a time
  offset, scrubbed with the timeline.
- Files: 打开 and 导出 clip JSON (one key per line), 复制 JSON, 撤销 and 重做 (200 steps), autosave to the browser's localStorage.
- 「场景预览」: the clip in context in the app's watercolor picture, with its chain, the transitions and the automatic motion.

Editing plays the keys alone; breathing, blinks and the scarf's and hair's follow-through are added in 「场景预览」.

**Editor v2** (30 October 2026, branch `claude/editor-v2`; concepts from Spine, Blender, Theatre.js, DragonBones, Rive and Godot,
no code from any of them). The page is `lab/editor.html` plus `lab/editor-*.js` (common names and groups, touch gestures and
menus, the graph, ghosts and motion paths, poses, the checker, the state machine), inlined by `build.py`. It adds:

- 「曲线图」 (G): several channels' curves at once with the keys' Bézier handles (kept within format v1: the outgoing key's `ease`;
  with 「把手连着」 the key's other handle turns with it), ease presets for every selected key, box select across channels, scaling
  keys in time and value (grips on the selection or numbers), 「全部显示」 (F), and 「看速度」, with jumps in speed ringed in red.
- 「轨迹」 (P): the path of the selected joint (and of hands, feet, head or hip) over the loop range, one dot per frame, so the
  spacing shows; keys are rings with their frame numbers, sharp turns are ringed; tapping a dot jumps to its frame.
- 「姿势库」: starter poses from the clips (站着, 坐着, 手扶头, 双手举起), saving the current frame, applying a pose to the whole body,
  a body part or the selected bones, mirroring near ↔ far, blending two poses with a slider, and a breakdown slider (a key part-way
  between the neighbouring keys).
- 「自动打帧」 (N) and key filters (转 / 移 / IK): with auto-key off, or a channel kind filtered out, posing waits in orange until K.
- The timeline groups channels by body part (身体 / 头 / 手臂 / 腿 / 围巾 / 层次 · 事件) under a 「全部」 summary row; filters,
  box select, copy and paste of key ranges, 「拉长」「压短」 and a retime box with grips, nudging (`,` `.`), ripple insert and delete
  (「＋帧」「－帧」), 「错开」 (stagger down a chain), time zoom, and changing the duration with the keys stretched.
- 「洋葱皮」 (O): by keys or every k-th frame, up to six before and after, tinted and fading, filled or as lines; at a chain's seams
  the previous clip's last pose and the next clip's first pose; optionally the stand.
- 「检查」: live problems with a count on the stage and marks under the ruler: keys past the end (with fixes), feet sliding or below
  the ground, pins out of reach, joint angles past their limits, loop and chain seams, missing art, keys off the grid; and notes on
  cut edges likely to show, speed kinks, long fades. Export waits until the errors are fixed.
- 「状态机」: the director of `clips/states.json` (FORMAT.md, appendix "State machine") previewed on the watercolor backdrop:
  trigger buttons, a graph of states and transitions to edit (crossfade, wait for a foot plant, canInterrupt, weights, after N
  seconds), double-tap a state to travel there, export `states.json`.
- Touch: 44 px targets, pinch to zoom the stage, the timeline and the graph, two-finger scrub on the timeline, long-press menus on
  joints, keys and states (right-click with a mouse), and a resizable timeline. 「?」 opens the help in Chinese, with a five-step
  「怎么做一个新动作」.

**Editor and clip format version 3** (31 October 2026, branch `claude/editor-v3`): the editor authors what it reads and exports.

- Feet by side (近侧 · 远侧) or by stance (前脚 · 后脚) in the 姿势 panel's IK box; an existing target switches to another foot.
  A clip names its feet one way (FORMAT.md): asking for the other way explains the rule in Chinese and offers to convert every
  target and lock, for the stand being previewed (the near foot in front: `foot0` ↔ `footFront`).
- 相对当前位置 (`relative: true`): the keys move by the captured contact, so the motion stays as it is. The stage draws the start
  (a diamond, the contact when the weight rose, as the player captures it), the offset (a line) and the target (a ring); dragging the
  ring keys the offset. The values at the playhead can be typed (前后, 上下, 脚掌).
- 前脚：近侧 / 远侧 (the stage's pill, the IK box, 场景与显示) previews the clip over either stand; the checker checks the stand shown.
- Foot locks (`pins`, by side or by stance): rows on the timeline, 锁住 / 放开 at the playhead.
- The version follows the keys on every edit (`clipMinVersion`); a file opened with a lower version than its keys need opens anyway,
  and 检查 says in Chinese which keys need which version, with a one-tap fix (export waits for it); a higher one is a warning.
- Fixed on the way: every clip that names its feet by stance threw while drawing (the handles read `footBack` as a side) and showed no
  IK rows; hand `rot` keys and version 2 draw orders were missed by the timeline tools and the ghosts; the checker counted a foot
  within 2.9 px of the ground as standing on it, so landing steps read as slides (now within 1 px).
- **Other bodies: edited on her, shown beside her.** Picking a body in 人物 stands it to her right, on the same ground and scale,
  doing the same frame as its own player retargets the clip. The clip is one for every body and in her units, so it is edited on her:
  handles on the other body would have to be mapped back through the retargeting, and the legs a clip moves are re-solved there to
  keep their contacts (`keepContacts`), so a dragged knee would not follow the pointer. Side by side, one fix shows on both.
- The pose library (`clips/poses.json`, 133 poses): grouped by the catalogue's nine families (folding), a search box (Chinese title,
  name, tags), stick-figure thumbnails drawn once, and 等画 on the poses that wait for art, with what they wait for.

`node tools/editor_check.js build/action-editor.html [shots/]` drives all of it on a desktop viewport and with iPad touch emulation
(landscape and portrait), and checks the director and the checker in Node: every clip in `clips/` opens, draws from either stand and
exports byte for byte, and a clip authored in the editor with feet by stance, a relative target and a lock plays through rig.js's
player exactly as the editor shows it, from either stand. `node tools/editor_tour.js build/action-editor.html
docs/specs/ui-mocks/actions/editor-v3-tour.gif --only v3` records the version 3 tour (`--only v2` the earlier one) with Chinese
captions.

**Reference video → draft clip** (on a Mac, macOS 14 or later):

```sh
swift examples/character-parts-lab/tools/extract_pose.swift ~/Movies/sit.mov --name sit_down_draft
```

It tracks the body with Vision (`VNDetectHumanBodyPoseRequest`; `--3d` also asks `VNDetectHumanBodyPose3DRequest` which side faces
the camera), maps the joints onto the rig's bones and writes `sit_down_draft.json` to open in the editor. Film from the side, the
whole body in frame, standing still for half a second first. The mapping is `tools/pose_map.js`, run inside JavaScriptCore so it
exists once; `tools/test_pose_map.js` checks it on Linux by filming the rig acting the prototype clips. Hands, feet and toes are not
tracked; planted feet become foot pins, and a heel rising about the ball is read from the ankle's height. The Swift script was
type-checked on Linux against stand-ins for the frameworks (`tools/typecheck_extract_pose.sh`) but has not run on a Mac yet.

**The clips** (`clips/`), made with the existing parts only, following anticipation, slow in and slow out, arcs, overlap and
follow-through, and timing contrast. They were keyed by frame number, tuned by rendering them in the editor and in context, and
written in the editor's own format (each file is exactly what 导出 writes):

| Clip | Length | What reads | What the missing parts limit |
| --- | --- | --- | --- |
| `sit_down` → `sit_idle` → `stand_up` | 1.4 s, 3.2 s loop, 1.4 s | The glance and the knees giving before the sit, the hips going back on an arc with the chest leaning forward over the pelvis at the waist (rig v2: the pelvis keeps 0.8 of the old lean, the chest takes the rest with the neck where it was), the contact and the late settle; a stone of another height still works (seat-space hip target). Postures: stand → seated → seated → stand. | The seat is the near thigh's paint, a stand-in; the stone is a placeholder. |
| `scratch_head` (gesture track) | 2.3 s | The arc up, four scratches at about 4 Hz with the scratching hand (`hand_near: scratch`) and a squint (`eye: half`), the head leaning in, the overswing; the face stays clear (the elbow kept back with `fold: back`, only the hand in front of the hair). The drop no longer stalls at 2.03 s. | The scratching hand is a copy of the relaxed one; the squint is a stand-in. |
| `stretch` | 3.0 s | The sink, the far arm a beat behind, the chest arching back over the pelvis, the hold with a tremble and closed eyes (`eye: closed`), open hands, the fall of the arms past rest and the sigh. | The open hands are copies of the relaxed ones; the shoulder cap is a stand-in; the closed eyes are a stand-in. |

The clips use the step 2 names; on the first PSD's parts the player shows them through aliases (`eye: closed` as `features:
eyesClosed`). The illustrator's step 2 parts replace the stand-ins with no change to the clips. Their GIFs, regenerated with the
rig v2 stand-ins, are in [`docs/specs/ui-mocks/actions/`](../../docs/specs/ui-mocks/actions/).

## Widget loops (timer-font technique, ≤ 30 fps)

- The technique shows 30 opaque frames per second in a loop of exactly one second (see the [feasibility report](../../docs/research/2026-10-22-widget-animation-feasibility.md)). So in loop mode (`state.loopT = 1`) the walk cycle is 1.0 s (cadence no longer varies; spirit still shows through head pitch and foot lift), breathing is off while walking, the scarf flutter runs at 1 Hz, the camera is locked to the hip, and the ground ticks are spaced at a whole fraction of the distance walked per loop, so the scrolling ground wraps.
- `bake_loop.js` warms up ten loops so the springs settle into their periodic state, then captures 31 frames; frame 30 must equal frame 0. Measured on Linux Chromium (SwiftShader) with variant A: largest channel difference between frame 30 and frame 0 is 0, 6, 0 and 10 of 255 for 5°, 0°, 11° and 18°.
- Fonts baked with the existing `bake_runner_fonts.py --banks`: 595,448–616,220 bytes per 30-frame bank (four banks plus the shared shutter font: 2,431,496 bytes), in line with the 0.55–0.68 MB per loop in the feasibility report. Its memory, energy and Home Screen frame-rate open items apply unchanged.
- Placeholder backdrop: sky and grass are flat colours. No device test has been run.

## Characters (30 October 2026)

Roger: "把平台搭建好确保以后我给你不同年龄，姿态的画你都能套入到骨架并生成相应的姿势，姿势准备齐全，我一句话你就能操作那个平台生成" (build
the platform so that any drawing of the figure at another age or build fits the skeleton and plays every pose and action, from one
sentence). Branch `claude/character-rig`. The handoff for agents is [`docs/handoffs/characters.md`](../../docs/handoffs/characters.md);
the retargeting rules are in [`clips/FORMAT.md`](clips/FORMAT.md), "Characters and retargeting".

- **One command per step.** `tools/character.py add <PSD(s) or folder of PNGs> --name <id> --title <中文> --age child|young|middle|old`
  reads the layers by name (the delivery contract, [parts-v2-spec.md](../../docs/ui-artist/parts-v2-spec.md) sections 3–8; PSDs read
  by `tools/psd_read.py` without psd-tools), composites groups, turns the `pivots` dots into landmarks (matched by least total
  distance to where the first PSD has them, scaled to the new figure's box; touching dots, such as the shared shoulder, are split),
  carries the points that are not dots over from the first PSD by each part's centroid, axis and size (heel, toe, scarf tip,
  crown, eye, hair pivot), cuts the parts, validates (section 7), makes stand-ins for the step 2 images it lacks
  (`make_standins.py --dir`), measures the body with the rig, and writes `characters/<id>/` and the registry. `check <id>` repeats
  the validation, plays every clip and pose on the body with the lints, and draws `characters/<id>/check.jpg`; `list` lists.
- **The rig measures every body from its art** (`createRig` with `ART.character`): its thigh against the reference's, its legs'
  ratio `KB` (the stand's feet, the walk's lengths, the hand, the small offsets in units), its drawn lean against the reference's
  (a body drawn stooped stands and walks stooped), its waist, crown, eye and hair pivot. The reference figure's numbers are as they
  were: the walk, the player and the Swift goldens are bit for bit unchanged.
- **The clips are retargeted** to each body when the player adds them (positions by the legs' ratio, the hip's height by the
  stands', rotations against the stand, IK targets by their space's scale), and the feet and the hands near the ground follow where
  the reference's would be, scaled, so contacts hold on other proportions (FORMAT.md). Characters' clips can also play at their own
  tempo (`style.tempo`).
- **Pickers.** The lab page has a 人物 row (the body and its walk); the action editor's header has 人物 for 「场景预览」 and 「状态机」,
  and while editing it stands the picked body beside her (editing stays on the reference body, the clips' units; "Editor and clip
  format version 3" above). `tools/motion/context.js` takes `lab({ character })` for the motion tools.
- **TEST-ONLY bodies.** No second illustration exists yet, so `tools/make_test_bodies.py` makes two from her own parts by
  deterministic transforms (never shipped, not art, no AI imagery), writes each as a layered delivery with a `pivots` layer, and
  imports it with `character.py add`: `test_elder` (legs 0.95, torso 1.05, arms 0.97, the chest turned 14° forward at the waist,
  knees a little bent when standing; the `older` walk, clips at tempo 1.15) and `test_child` (legs 0.64, torso 0.70, arms 0.66,
  head 0.88, about 4.5 heads tall against her 5.6; the `child` walk). Every clip and every pose plays on both with no lint error of
  their own; their sheets and GIFs are in [`docs/specs/ui-mocks/characters/`](../../docs/specs/ui-mocks/characters/).

### Walks by age

`walk-variants.json` adds three walks (A, B and C, Roger's chosen walk, and their fingerprints are untouched): `middle`, `older` and
`child`, with `byAge` naming the default walk of each age (`young` → C). Their lengths are in the reference figure's units, and the
rig scales them to each body's legs, so a set describes the gait's shape against the leg; cadence is as written.

| Key | C (young, chosen) | `middle` | `older` | `child` |
| --- | --- | --- | --- | --- |
| `cycle` (s) / cadence | 1.08 / 111 steps/min | 1.12 / 107 | 1.16 / 103 | 0.84 / 143 |
| `stride` | 2.47 | 2.40 | 2.17 | 2.47 |
| `beta` (stance share; double support 2 × (β − 0.5)) | 0.6 (20 %) | 0.61 (22 %) | 0.63 (26 %) | 0.59 |
| `strike` / `push` (heel strike toe-up, push-off) | 20 / −60° | 18 / −54° | 12 / −42° | 18 / −55° |
| `hipReach` / `footReach` / `ikSoft` (stance knee) | 0.99 / 0.996 / 0.997 | 0.985 / 0.993 / 0.994 | 0.965 / 0.984 / 0.984 | as C |
| `lift`, `bobAmp` | 0.26, 0.048 | 0.24, 0.045 | 0.18, 0.034 | 0.28, 0.05 |
| `lean` (walking, °) | 2 | 3 | 6 | 1 |
| `armAmp` / `elbow` | 26 / 14° | 23 / 16° | 15 / 22° | 28 / 12° |
| Measured (`walk_metrics.js`, young body, Steady, 5°): stride / hip height; speed at a 0.85 m leg; knee at mid-stance; arm swing | 1.67; 1.32 m/s; 14°; 48° | 1.63; 1.24 m/s; 17°; 43° | 1.50; 1.10 m/s; 24°; 28° | 1.67 (on the child's legs, about 1.1 m/s); 14°; 49° |

**`childDay`** (14 November 2026, the action pruning; [the note](../../docs/research/2026-11-14-action-pruning.md), section 5): the
reference figure's walk on a child day, C with about half the way to `child` in each key, since `child`'s 0.84 s beat scurries on
the reference's adult legs: `cycle` 1.00 s (120 steps/min), `beta` 0.595, `lift` 0.28, `strike` / `push` 19 / −57.5°, `bobAmp` 0.052,
`lean` 1.5°, `leanSway` 0.9, `armAmp` / `elbow` 28 / 13°, the rest as C. Measured as above: stride over hip height 1.67, 1.42 m/s at a
0.85 m leg, the knee 14° at mid-stance, an arm swing of 51°, no foot miss, kink ratios between C's and `child`'s. `byAge` keeps C for
the reference without a level; the scene picks `childDay` by the day's age (Swift `WalkGait.childDay`).

No variant has a foot miss over 0.6 px or a velocity kink over the existing ones in `walk_metrics.js --matrix` (5 bodies × 4
spirits × 4 slopes). What the numbers follow:

- **Speed.** Comfortable walking speed holds through middle age and falls after 60: means from about 1.43 m/s (men in their 40s) to
  0.94 m/s (women aged 80–99), 23,111 adults in 41 studies (Bohannon RW, Andrews AW, "Normal walking speed: a descriptive
  meta-analysis", *Physiotherapy* 97(3):182–189, 2011). The decade means as tabulated there, about 1.36/1.34 m/s (men/women) in the
  20s, 1.43/1.31–1.39 in the 40s and 50s, 1.34/1.24 in the 60s, 1.26/1.13 in the 70s, are from that table as summarised secondarily;
  only the two extremes were checked against the paper's abstract in this session. `middle` is 6 % slower than C (a calmer
  walk, not an older one); `older`, 17 %, a walker in their mid-70s.
- **Shorter steps, the cadence kept, longer double support, a flatter landing and less push-off** with age: Winter DA, Patla AE,
  Frank JS, Walt SE, "Biomechanical walking pattern changes in the fit and healthy elderly", *Physical Therapy* 70(6):340–347, 1990;
  in the Baltimore Longitudinal Study of Aging, older age went with slower speed, shorter strides and more flat-footed landing
  (Ko and colleagues, 2009; PubMed Central PMC2725196). `older` shortens the stride by 12 %, keeps most of the
  cadence (−7 %), stands 63 % of the cycle, lands with the toes up 12° instead of 20° and pushes off to −42° instead of −60°.
- **Less hip extension and ankle push-off, more forward tilt, independent of speed**: Kerrigan DC et al., "Biomechanical gait
  alterations independent of speed in the healthy elderly: evidence for specific limiting impairments", *Archives of Physical
  Medicine and Rehabilitation* 79(3):317–322, 1998. `older` leans 6° and keeps the stance knee bent (24° at mid-stance against
  14°), the "more knee flex" Roger's brief asks for; a stooped body adds its own drawn lean on top (`test_elder`).
- **Less arm swing and a more bent elbow** in older men: Murray MP, Kory RC, Clarkson BH, "Walking patterns in healthy old men",
  *Journal of Gerontology* 24(2):169–178, 1969. `older` swings 28° in all against C's 48°, the elbow at 22° against 14°.
- **Thoracic kyphosis grows with age** (Fon GT, Pitt MJ, Thies AC, "Thoracic kyphosis: range in normal subjects", *American Journal
  of Roentgenology* 134(5):979–983, 1980): the stoop belongs to the body's drawing (its `REST_LEAN`), not to the walk.
- **Children**: cadence falls as they grow, to about 140–145 steps a minute at 7, with mature step lengths for their legs (Sutherland
  DH, Olshen R, Cooper L, Woo SL, "The development of mature gait", *Journal of Bone and Joint Surgery* 62-A(3):336–353, 1980).
  `child` is C at 143 steps a minute; on `test_child`'s legs (0.64) that is about 1.1 m/s.

The full texts were not reachable from this session (the network allows search only), so the numbers are from the papers'
abstracts and summaries; check them against the papers before tuning further. Roger has not reviewed any of these walks.

## Known gaps

The step 2 parts brief for the illustrator ([`docs/ui-artist/step2-parts-v2.html`](../../docs/ui-artist/step2-parts-v2.html),
with its technical counterpart [`parts-v2-spec.md`](../../docs/ui-artist/parts-v2-spec.md)) asks for the art that closes the gaps
below and adds the hands, faces and pieces the first actions need.

- Characters (another age or build): the limits are in [`docs/handoffs/characters.md`](../../docs/handoffs/characters.md), "Known
  limits"; the two bodies registered besides hers are TEST-ONLY transforms of her parts.
- The art has a face and no hat or backpack (the illustrator's painting is the figure), so the backpack weight ρ of the body axis is not visible; the cane is a line; reading and resting have no art; the run (9 November 2026) waits for Roger's look.
- With the first PSD's parts (the default), the torso is one part and bends by mesh only. Rig v2 splits it into chest and pelvis,
  but only as stand-ins cut from that torso at an estimated waist (0.47 of hip to neck); the real split, the waist dot and the hem
  wait for step 2. Shoes are one part each, with a mesh crease at the ball, until the optional toe split arrives.
- Rig v2 stand-ins: the shoulder cap hides most of the sleeve's U-shaped top when an arm is overhead but leaves a faint arc, and
  hides the sleeve's own outline within about 55 px of the shoulder; the seat is the near thigh's paint with a soft lower edge; the
  hands and the extra eyes and mouths are copies. No stand-ins for the toes, the cup, the book, the hair tufts or the hanging scarf:
  their slots draw nothing until the art arrives (the tufts' springs and the scarf's gravity already run). A hanging scarf drawn on
  the blown scarf's bones needs its own tip dot.
- A hand target without `fold` takes the elbow solution nearer the FK elbow, as in version 1; with an arm overhead that choice can
  flip in one step (it did in the scratch). Clips with an arm overhead should set `fold`.
- The lints warn that the hands pressing on the knees in `sit_idle` and `stand_up` are at full reach; that is by design.
- The far leg is stretched (above); the far shoulder point is moved (above).
- B and C land with the knee bent 19–20° (the drawing: 3°; people: about 5°): straighter would need the knee IK to ease closer to full extension, where it starts to snap.
- Just after toe-off the swinging foot of B and C points down to −71° … −74° (ankle −30°; people about −20°), a quick flick of the toe that follows from the −60° push.
- A figure that steps in place on a still picture slides its feet backwards; the review page walks it across the picture, and the app will need either that or a moving ground.
- Linux Chromium renders through SwiftShader; colours and edges can differ slightly from Safari on the phone.
