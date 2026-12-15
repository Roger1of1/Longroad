# Actions: review media

Roger's request of 28 October 2026: after the walk, human actions that are smooth, natural and expressive ("要自然传神啊"),
starting with sitting down and standing up, scratching the head and stretching. Each action plays in context: the figure walks
into the app's watercolor picture (walk variant C, Roger's pick, on a 5° slope), stops on a foot plant, acts, and walks on. The
clips, their format and the editor they were made in are described in
[`examples/character-parts-lab/README.md`](../../../../examples/character-parts-lab/README.md#actions-28-october-2026).

| Clip | Caption | What it shows |
| --- | --- | --- |
| `sit_down` → `sit_idle` → `stand_up` | 坐下、歇一会儿、站起来 | A glance down, the knees give, the hips go back onto a stone (a placeholder) while the chest leans forward for balance; a rest with a look up at the sky and a pat on the knee; a lean forward and a push up off the knees. 1.4 s, a 3.2 s loop held for 2.4 s here, 1.4 s. |
| `scratch_head` | 挠头 | The hand rises on an arc onto the top of the head, four quick scratches (about 4 Hz) with a squint, the arm drops and swings past rest. 2.3 s. |
| `stretch` | 伸懒腰 | A small sink, both arms up overhead (the far arm a beat behind), up on the toes, head back, eyes closed, a half-second hold with a tremble, then a sigh as the arms fall. 3.0 s. |

Always on, from the player: breathing (about 0.25 Hz), blinks every 3–6 s, the scarf and the hair following the motion.

Regenerated on 30 October 2026 with rig v2 (`claude/rig-v2`): the figure is drawn from the step 2 slots, with stand-ins cut from the
illustrator's own painting until her new parts arrive: the torso as a chest over a pelvis that turns at the waist (the sit leans
the chest over the pelvis), a round shoulder cap over the raised sleeve, the closed and half-closed eyes made from her upper-lid
stroke (the squint, the stretch's closed eyes, the blinks), and the open and scratching hands as copies of her relaxed hand. The
scratch no longer stalls as the arm drops and its elbow no longer flips for a step; standing feet stay exactly in place.

## Files

| File | What | Size |
| --- | --- | --- |
| `actions-review.html` | Self-contained page: the three actions in context, one under another or one at a time; watercolor or plain background; normal, half or quarter speed. Captions in Chinese. Rebuilt on 12 November 2026 from the current lab (it inlines today's clips and rig; the GIFs below are the 30 October renders). | 2.7 MB |
| `action-sit_down.gif`, `action-scratch_head.gif`, `action-stretch.gif` | One full run each (walk in, the action, walk on), 30 fps, 1002 × 624 px; 11.9 s, 9.1 s, 9.8 s. | 2.0–2.4 MB each |
| `action-editor.html` | A copy of the action editor (labels in Chinese), to open in Safari on a Mac or AirDrop to an iPad: posing by dragging joints with auto-key, a timeline grouped by body part, a graph editor with handles and a velocity view, motion paths, ghosts, a pose library by family with search, a checker, a reference video, "场景预览", and the "状态机" preview of `clips/states.json`; since 31 October 2026 also clip format version 3 (feet by stance, targets relative to where the foot stands, either stand) and another body beside her. Press 「?」 for help. Rebuilt on 12 November 2026 with `build.py --actions`. | 6.7 MB |
| `keypose/` | Key poses from the illustrator's sketch (2 November 2026, `claude/keypose-fit`; [the research note](../../../research/2026-11-02-keypose-from-sketch.md)): four test sketches traced from her figure (`*.jpg`, their clicks and truth), the fits (`*-fit.jpg`: the sketch, the rig alone, the rig with the fitted deformation), `scratch_head_keyed.json` (clip format version 5: one deformation keyed at the scratch's peak) and its GIFs beside `scratch_head` (`scratch_head_keyed.gif`, the close-up `scratch_head_keyed-closeup.gif`). | 5.3 MB |
| `editor-v2-tour.gif` | A 54-second tour of the editor v2 with Chinese captions: posing, the pose library, ghosts, motion paths, the graph, the timeline tools, the checker, the state machine, touch, help. 1024 × 720 px, 8 fps. | 1.6 MB |
| `editor-v3-tour.gif` | A 35-second tour of what came on 31 October 2026, with Chinese captions: kicking a stone from either stand, a relative target made and dragged, one naming per clip, an old file's version explained and fixed, the pose library's search, another body beside her. 1024 × 720 px, 8 fps. | 1.5 MB |
| `editor-v3/` | Screenshots of the same, as `tools/editor_check.js` takes them: `v3-feet.png` and `v3-feet-far.png` (kick_stone from either stand), `v3-feet-convert.png`, `v3-version.png`, `v3-poses.png`, `v3-companion.png` (desktop, 1280 × 860) and `touch-ipad-landscape-feet.png` (a relative target made by touch). | 0.2 MB each |

What is stand-in for now, and the art that would fix it (also listed on the page, in Chinese):

1. **Closed and half-closed eyes** (`eye.closed`, `eye.half`): blinks, the squint while scratching, the closed eyes of the
   stretch. Now stand-ins made from her own upper-lid stroke (`art/standins/eye.*.png`).
2. **An open hand with spread fingers** (`hand_near.open`, `hand_far.open`): the stretch's raised hands; now a copy of the relaxed hand.
3. **A scratching hand, fingers curled on the head** (`hand_near.scratch`): now a copy of the relaxed hand, which reads more as a pat.
4. **A shoulder cap** (`shoulder_near`) for raised arms: now a soft disc cut from her sleeve and sweater, which hides most of the
   sleeve's rounded top but leaves a faint arc.
5. **The torso as chest and pelvis** (`chest`, `pelvis`), with the trousers' seat: now her torso cut at an estimated waist, the
   seat from the near thigh's paint.
6. **A stone or bench** to sit on, in her style; the grey stone is a placeholder.

## Motion library (30 October 2026)

Roger's request "储存一些通用动作与相对应的骨架动作": fifteen more clips and a library of 35 key poses, indexed for people and
agents in [`examples/character-parts-lab/clips/LIBRARY.md`](../../../../examples/character-parts-lab/clips/LIBRARY.md) (use, timing,
layering, the key poses each clip passes through, the art it waits for). Drafts; when they play is Roger's decision.

| File | What | Size |
| --- | --- | --- |
| `library.html` | Self-contained page (Chinese): the chosen action in the app's picture (stopped, or over the walk for the small gestures; seated ones on the stone), the actions by kind with a suggested use, the 35 poses drawn with her parts, the art it waits for and what was left out. Rebuilt on 12 November 2026 with `build.py --actions`. | 2.8 MB |
| `library/<clip>.gif` | Per new clip: from just before it to just after it, standing (or seated) at both ends, so it loops on the same pose (`idle_breathe`: one full pass of its loop); the Home picture, 30 fps, 450 × 498 px. | 0.3–1.2 MB each |
| `library/<clip>-sheet.png` | Per new clip: ten frames evenly over it in a row, 320 px high, the contact sheet it was judged by. | 0.25–0.3 MB each |

## From the app's Swift code (30 October to 11 November 2026)

The app's own frames (`RigPoseSource`, the figure strip by strip as `WatercolorFigure` draws it), composed off the Mac in Python.
The first renders here (30 October 2026: `swift-sit_down.gif`, `swift-scratch_head.gif`, `swift-stretch.gif` and
`app-focus-end-stretch.gif`, the lab's scenes and the focus-end stretch played by `main`'s first Swift player, format version 1)
were removed on 12 November 2026: that player is retired (the app has had one player since `claude/animation-main`, 31 October
2026) and the folders below show the figure as Release draws it now. They are in git history (`git show 32cb7966:<path>`), and
`tools/watercolor-art/render_figure_action.py` renders them again from the current code:

```sh
tools/figure-rig/app-probe/run.sh export-clips /tmp/clips.json
for clip in sit_down scratch_head stretch; do
    python3 -I tools/watercolor-art/render_figure_action.py --clips /tmp/clips.json --clip $clip
done
tools/figure-rig/app-probe/run.sh export-focus-end /tmp/focus-end.json
python3 -I tools/watercolor-art/render_figure_action.py --focus-end /tmp/focus-end.json
```

Needs the Swift toolchain (Linux or a Mac) and a Python with Pillow.

| File | What | Size |
| --- | --- | --- |
| `alive/` | The figure alive in Release (4 November 2026, `claude/figure-alive`; [the notes](../../../research/2026-11-04-figure-alive.md)), the app's own frames (`app-probe/run.sh export-alive`, `tools/watercolor-art/render_figure_alive.py`), captioned in Chinese: `alive-home.gif` (Home at 1 px a point: walk → stand and breathe → a nod → a shift of weight cut by resting → the resting breath → walk, the quiet stretches left out), `alive-closeup.gif` (the nod and the change to resting, close up) and their sheets; `wave-adopted.gif` and its sheet (the wave before and after Roger took the calm one with overlap, in the lab). | 3.7 MB, 3.8 MB, 1.0 MB |
| `run/` | The run in Release (9 November 2026, `claude/run-cycle`; [the notes](../../../research/2026-11-09-run-cycle.md)), the app's own frames (`app-probe/run.sh export-run`, `tools/watercolor-art/render_figure_walk.py`), captioned in Chinese, each GIF with an MP4 beside it: `run-0deg`, `run-5deg`, `run-11deg`, `run-18deg` (the young body at the four slope tiers), `run-oldest-5deg` (the oldest body), `walk-run-walk` (the change of gait each way); close-ups (`*-closeup`) of the 5° run, the oldest body and the change; `run-stand-run.mp4` (the slow-down to the walk and the blends). | 0.6–2.1 MB a Home GIF, 1.6–4.3 MB a close-up, 0.07–0.3 MB an MP4 |
| `sit-ground/` | Resting and reading on the ground in Release (9 November 2026, `claude/sit-ground`; [the notes](../../../research/2026-11-09-sit-ground.md)), the app's own frames (`app-probe/run.sh export-sit`, `tools/watercolor-art/render_figure_alive.py`), captioned in Chinese, at 5° and 18°: walking → resting (sitting down, the rest) → reading (the book up) → walking (standing up). `sit-ground-<deg>-closeup.gif` (15 fps) and `.mp4` (30 fps) close up, with a sheet; `sit-ground-<deg>-home.mp4` the whole Home picture. | 2.3 MB, 2.1 MB GIFs; 0.3–0.5 MB each MP4; 0.6 MB sheets |
| `bodies-run-seat.jpg`, `bodies-sit-stand.mp4` | The three bodies Release draws (11 November 2026, the third merge of the main line into `claude/aesthetic-figure`; docs/history/progress-2026-11-06-to-2026-11-20.md, "Figure branches reconciled"): the child, the grown-up and the older man each walking, running, resting and reading on the gentle slope (the contact sheet), and a close-up of sitting down and standing up (the grown-up's coat on the seat, the older man's cane put down behind him). | 0.3 MB each |

## Rebuild

```sh
python3 examples/character-parts-lab/lab/build.py --actions
node examples/character-parts-lab/tools/actions_review_media.js docs/specs/ui-mocks/actions/actions-review.html docs/specs/ui-mocks/actions
node examples/character-parts-lab/tools/actions_review_media.js --library docs/specs/ui-mocks/actions/library.html docs/specs/ui-mocks/actions/library
node examples/character-parts-lab/tools/editor_tour.js examples/character-parts-lab/build/action-editor.html docs/specs/ui-mocks/actions/editor-v2-tour.gif --only v2
node examples/character-parts-lab/tools/editor_tour.js examples/character-parts-lab/build/action-editor.html docs/specs/ui-mocks/actions/editor-v3-tour.gif --only v3
node examples/character-parts-lab/tools/editor_check.js examples/character-parts-lab/build/action-editor.html shots/   # then copy shots/v3-*.png and touch-ipad-landscape-feet.png to editor-v3/
```

Build-time tools only (Playwright with Chromium, ffmpeg). Frames are rendered on Linux Chromium (SwiftShader); Safari draws the
same page at the screen's own resolution.
