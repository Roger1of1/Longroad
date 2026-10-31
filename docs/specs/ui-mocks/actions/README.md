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
| `actions-review.html` | Self-contained page: the three actions in context, one under another or one at a time; watercolor or plain background; normal, half or quarter speed. Captions in Chinese. | 2.2 MB |
| `action-sit_down.gif`, `action-scratch_head.gif`, `action-stretch.gif` | One full run each (walk in, the action, walk on), 30 fps, 1002 × 624 px; 11.9 s, 9.1 s, 9.8 s. | 2.0–2.4 MB each |
| `action-editor.html` | A copy of the action editor (labels in Chinese), to open in Safari on a Mac or AirDrop to an iPad: posing by dragging joints with auto-key, a timeline grouped by body part, a graph editor with handles and a velocity view, motion paths, ghosts, a pose library by family with search, a checker, a reference video, "场景预览", and the "状态机" preview of `clips/states.json`; since 31 October 2026 also clip format version 3 (feet by stance, targets relative to where the foot stands, either stand) and another body beside her. Press 「?」 for help. | 3.7 MB |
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
| `library.html` | Self-contained page (Chinese): the chosen action in the app's picture (stopped, or over the walk for the small gestures; seated ones on the stone), the actions by kind with a suggested use, the 35 poses drawn with her parts, the art it waits for and what was left out. | 2.2 MB |
| `library/<clip>.gif` | Per new clip: from just before it to just after it, standing (or seated) at both ends, so it loops on the same pose (`idle_breathe`: one full pass of its loop); the Home picture, 30 fps, 450 × 498 px. | 0.3–1.2 MB each |
| `library/<clip>-sheet.png` | Per new clip: ten frames evenly over it in a row, 320 px high, the contact sheet it was judged by. | 0.25–0.3 MB each |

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
