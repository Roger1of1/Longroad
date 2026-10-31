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

## Files

| File | What | Size |
| --- | --- | --- |
| `actions-review.html` | Self-contained page: the three actions in context, one under another or one at a time; watercolor or plain background; normal, half or quarter speed. Captions in Chinese. | 1.8 MB |
| `action-sit_down.gif`, `action-scratch_head.gif`, `action-stretch.gif` | One full run each (walk in, the action, walk on), 30 fps, 1002 × 624 px; 11.9 s, 9.1 s, 9.8 s. | 2.0–2.4 MB each |
| `action-editor.html` | A copy of the action editor (labels in Chinese), to open on a Mac or AirDrop to an iPad: posing by dragging joints, a timeline, curves, a reference video, and a "场景预览" that plays the clip in this same scene. | 1.9 MB |

What is stand-in for now, and the art that would fix it (also listed on the page, in Chinese):

1. **Closed and half-closed eyes** (`features` and `eye_hi` swaps `eyesClosed`, `eyesHalf`): blinks, the squint while scratching,
   the closed eyes of the stretch. Now made in the page by moving her own upper-lid stroke down over the eye.
2. **An open hand with spread fingers** (`hand_near@open`, `hand_far@open`): the stretch's raised hands.
3. **A scratching hand, fingers curled on the head** (`hand_near@scratch`): now the relaxed hand, which reads more as a pat.
4. **Sleeves and the torso's side for raised arms**: with an arm overhead, the rounded top of the upper arm shows at the shoulder
   and the torso's side is empty.
5. **Thighs seen from the side while sitting** (or a jacket hem that sits on them): with the thighs level, their tops sit under
   the jacket and a little shows behind it.
6. **A stone or bench** to sit on, in her style; the grey stone is a placeholder.

## From the app's Swift code (30 October 2026)

The same clips played by the Swift port (`FigureActionPlayer`), and the one action the app plays so far: Roger's decision of
30 October 2026, a stretch when a focus session ends, then the figure walks on (D-UI-16). Drawn as the app draws Home
(render_figure_still.py's picture, the figure strip by strip as `WatercolorFigure` draws it) by
`tools/watercolor-art/render_figure_action.py`. The figure stays at its place on the hill, as on Home.

| File | What | Size |
| --- | --- | --- |
| `swift-sit_down.gif`, `swift-scratch_head.gif`, `swift-stretch.gif` | The lab's scenes (`lab/scene.js`: walk, a stop on a foot plant, the clip and its chain, a 0.45 s pause, walk on; `sit_idle` held 2.4 s; seed 7, 5°) with the Swift player, at Home's scale (1 px a point, 386 × 428). Compare them with the lab's `action-*.gif` above (the port matches the lab's player within 0.01 px on its golden frames; here it walks in for 1.2 s, not across the picture). The world slides past the figure, so the placeholder stone comes in from the right. 9.1 s, 6.3 s, 7.0 s. | 1.0–1.5 MB each |
| `app-focus-end-stretch.gif` | The wired moment, the app's own frames (`RigPoseSource`): half a second of the reading posture (the drawn pose with its book), the session ends, the figure stands and stretches (3 s), steps into the walk, the walk blends in (0.5 s) and walks on. 1.5× Home's scale (579 × 642), 6.2 s. | 1.6 MB |

Stand-in for now, as in the lab: closed eyes and open hands have no art (the parts' own art is drawn). At the session's end the
figure changes at once from the reading pose to the stretch's stand (the change every posture change has today).

```sh
tools/figure-rig/app-probe/run.sh export-clips /tmp/clips.json
for clip in sit_down scratch_head stretch; do
    python3 -I tools/watercolor-art/render_figure_action.py --clips /tmp/clips.json --clip $clip
done
tools/figure-rig/app-probe/run.sh export-focus-end /tmp/focus-end.json
python3 -I tools/watercolor-art/render_figure_action.py --focus-end /tmp/focus-end.json
```

Needs the Swift toolchain (Linux or a Mac) and a Python with Pillow.

## Rebuild

```sh
python3 examples/character-parts-lab/lab/build.py --actions
node examples/character-parts-lab/tools/actions_review_media.js docs/specs/ui-mocks/actions/actions-review.html docs/specs/ui-mocks/actions
```

Build-time tools only (Playwright with Chromium, ffmpeg). Frames are rendered on Linux Chromium (SwiftShader); Safari draws the
same page at the screen's own resolution.
