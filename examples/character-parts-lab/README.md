# Character parts lab

24 October 2026, branch `claude/character-parts-lab`. Research prototype: nothing here is linked into the app or the widget, and production rendering (`Sources/SceneRendering`) is unchanged.

The illustrator's first PSD (layered parts cut at the joints) driven by the code skeleton of the motion lab (`tools/motion-lab/`), with mesh bending, tuned over five rounds of Roger's feedback, plus an exporter that bakes one-second, 30-frame loops for the timer-font widget technique in [`../widget-animation-mvp/`](../widget-animation-mvp/) (after [WidgetAnimation](https://github.com/brycebostwick/WidgetAnimation)). Owner decisions from this session: [D-UI-13](../../docs/specs/ui-design-decisions.md).

## Layout

| Path | What |
| --- | --- |
| `art/*.png`, `art/parts.json` | 20 parts cut from the PSD (bounding boxes in PSD pixels). The PSD itself is not committed: it also holds third-party reference images. |
| `art/landmarks.json` | Joint positions measured by hand on the PSD (PSD pixels). `evidence/landmarks.png` shows them on the art. |
| `lab/template.html`, `lab/build.py` | The lab page. `build.py` inlines the art and writes `build/parts-lab.html` (ignored by git), one self-contained file that runs in Safari. |
| `tools/extract_psd.py` | PSD → `art/`. Layers are unnamed, so parts are picked by layer index; re-check for a new PSD. |
| `tools/bake_loop.js`, `tools/banks.json` | Exports 30-frame, one-second loops (510 px, opaque) per bank, in the layout `../widget-animation-mvp/Tools/bake_runner_fonts.py --banks` reads. |
| `tools/check_motion.js` | Velocity-kink ratios per joint and the soft-reach foot miss. |
| `evidence/` | Rigid vs mesh, one walk cycle, the 30 frames of the 5° loop, landmarks. |

## Run

```sh
python3 examples/character-parts-lab/lab/build.py
open examples/character-parts-lab/build/parts-lab.html          # or AirDrop it to the phone
node examples/character-parts-lab/tools/check_motion.js examples/character-parts-lab/build/parts-lab.html
node examples/character-parts-lab/tools/bake_loop.js examples/character-parts-lab/build/parts-lab.html \
     examples/character-parts-lab/tools/banks.json examples/character-parts-lab/build/banks
cd examples/widget-animation-mvp && python3 Tools/bake_runner_fonts.py --banks ../character-parts-lab/tools/banks.json \
     --frames ../character-parts-lab/build/banks --out ../character-parts-lab/build/fonts
```

Node scripts need Playwright with Chromium; Python needs Pillow (and fontTools for the fonts, psd-tools and NumPy for extraction). All are build-time tools, never shipped. The page uses WebGL and no libraries.

## How the figure moves

- **Skeleton**: the motion lab's gait (heel strike, flat foot, heel rise, swing), two-bone leg IK, κ split over hip / mid-spine / neck, spirit (head pitch, foot lift, cadence) and springs, with bone lengths taken from the art (unit = 240 PSD px ≈ the thigh).
- **Parts**: each part follows the bone it was drawn on. A part's rest bone comes from the landmarks, so the art keeps its drawn shape and only the pose changes. The far leg is drawn about 13 % shorter than the near leg; the lab stretches it along the bone to match (visible in slow motion; a redrawn far leg would remove it).
- **Bending, three levels** (lab control "变形方式" and "柔软度"):
  1. *Rigid*: every part rotates about its joint. Knees bulge and sleeves meet like two sausages (`evidence/rigid-vs-mesh.png`).
  2. *Mesh*: each part is a grid; points near a joint blend the two bones (linear blend skinning), so knees, elbows, the waist and the shoe at the ball bend without seams.
  3. *Curve* (flex 0.8 by default): root, middle and end joints define one smooth curve through them, and every point maps onto it by distance along the limb and offset from its centre line, so a whole arm or leg bends as one piece. Swinging arms also bow back (drag) and spring back at the ends of the swing.
- **Secondary motion**: head and arm springs, forearm and wrist follow-through, shoulder following the arm, scarf tail on three segments (chest acceleration plus a periodic flutter).

## Changes from Roger's feedback (24 October 2026)

Code comments name the lab version that introduced a change ("Round 2" = version 2; version 1 was the first build).

| Version | Roger's feedback on the previous version | Change |
| --- | --- | --- |
| 2 | "弯腰驼背走的太猥琐" (the hunched walk looks furtive) | No extra art lean; lean split hip / mid / neck 35 / 45 / 20 % instead of the plan's 20 / 45 / 35 %; the head cancels most of the lean (gaze level); straighter stance legs. |
| 3 | Still furtive and unnatural | Diagnosis from one cycle, frame by frame: steps were about 15 % of body height (people walk about 40 %), so the figure shuffled. Stride ×1.9 (the art itself draws that stride); both shoulders on one point (the far arm seemed to reach forward); the arms swing further back than forward. |
| 4 | The first two changes are good, drop the third; now smoothness and joint flexibility | Arm swing back to version 2 (version 3 kept as the lab option "手臂摆法"). Smoothness: hard clamps replaced by continuous curves: a smooth minimum plus a fast spring for hip height, a Hermite swing that starts with the toe-off velocity (a sign error there caused a hitch once per step) and lands at rest, a quintic heel-strike roll, soft IK reach. The largest knee velocity jump per 1/240 s fell from 1.17 to 0.20 units/s (median 0.05). Flexibility: wrist follow-through, shoulder follow, toe bend. |
| 5 | "上限是30帧率": joints should bend naturally, not swing mechanically | Curve bending with arm drag (above). Review videos from here on at 30 fps. |
| Loops | Reference: WidgetAnimation | One-second loop mode and the exporter below. |

`tools/check_motion.js` on the current head (largest velocity jump over the median one, two cycles at 240 Hz; foot miss = how far the soft IK leaves the ankle short of its target, PSD px):

| Case | hip y | knee x | ankle y | foot miss |
| --- | --- | --- | --- | --- |
| Level body, Steady, 5° | 8.4 | 4.4 | 6.7 | 0.2 |
| Young, Go, 0° | 9.6 | 4.9 | 16.1 | 7.9 |
| Old, Recover, 18° | 1.4 | 8.7 | 4.4 | 0 |

The remaining ratios are short acceleration peaks (heel strike, toe-off), not kinks. The 7.9 px miss (under 1 % of the figure) is the long young stride on level ground.

## Widget loops (timer-font technique, ≤ 30 fps)

- The technique shows 30 opaque frames per second in a loop of exactly one second (see the [feasibility report](../../docs/research/2026-10-22-widget-animation-feasibility.md)). So in loop mode (`state.loopT = 1`) the walk cycle is 1.0 s (cadence no longer varies; spirit still shows through head pitch and foot lift), breathing is off while walking, the scarf flutter runs at 1 Hz, the camera is locked to the hip, and the ground ticks are spaced at a whole fraction of the distance walked per loop, so the scrolling ground wraps.
- `bake_loop.js` warms up ten loops so the springs settle into their periodic state, then captures 31 frames; frame 30 must equal frame 0. Measured on Linux Chromium (SwiftShader): largest channel difference between frame 30 and frame 0 is 0, 6, 0 and 10 of 255 for 5°, 0°, 11° and 18°.
- Fonts baked with the existing `bake_runner_fonts.py --banks`: 595,448–616,220 bytes per 30-frame bank (four banks plus the shared shutter font: 2,431,496 bytes), in line with the 0.55–0.68 MB per loop in the feasibility report. Its memory, energy and Home Screen frame-rate open items apply unchanged.
- Placeholder backdrop: sky and grass are flat colours. No device test has been run.

## Known gaps

- The art has a face and no hat or backpack (D-UI-13 makes this art canonical), so the backpack weight ρ of the body axis is not visible; the cane is a line; reading and resting have no art; running works but was not reviewed.
- The torso is one part: the waist bends by mesh only; no pelvis or chest rotation. Shoes are one part each, with a mesh crease at the ball.
- The far leg is stretched (above); the far shoulder point is moved (above).
- Linux Chromium renders through SwiftShader; colours and edges can differ slightly from Safari on the phone.
