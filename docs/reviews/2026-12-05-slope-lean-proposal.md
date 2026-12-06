# The drawn figure leans into the slope: a proposal (5 December 2026)

**Status: Roger chose A** (6 December 2026, shortly before 01:00, Seattle: "a看着可以", "A looks fine", after the 18° sheet
and the child's walk on 18°): 0.3° of lean a degree of slope, forward uphill and the same share back downhill. **Adopted the
same day on the work branch** as SceneRendering 3.35.0 (3.34.0 had gone to the drawn widget's weather and slope; read 3.35.0
wherever this note says 3.34.0), as the last section says: the table names the lean for the walks and runs, and the child's
walk-stop-stretch takes it frame by frame, plumb over frames 43 to 76 (his last step to his first, the stretch's 44 to 74
among them), eased over 37 to 43 and 76 to 81 (`Lean.weights`; pack.py's `PLUMB` says how they were measured). The widget
stays upright. Still owed: the Mac round's render and Roger's look on the phone. Until 6 December the option was in the ground
code on `claude/slope-lean`, off: the app's frames table named no lean,
so every frame Home drew was byte for byte as before (`SceneFrameGroundTests`, "the lean off …"; and all 1,840 frame-and-slope
outputs of the 16 clips compared with the main line's code, none different).

## Why

In the 3 December Mac round's scene screenshots the child walks up Recover's 18° road bolt upright. The frames are drawn on
level ground, and `SceneFrameGround` (SceneRendering 3.32.0) shears the low body so the feet meet the line while everything from
the hip up stays upright. A person leans into a hill.

What people do, from the gait literature:

- Walking up a treadmill at 0, 5 and 10 % grades, eight healthy adults tilted the pelvis and trunk progressively forward, with
  the hip, knee and ankle more flexed at foot contact; walking down, a progressive backward tilt; **standing, the trunk and
  pelvis stayed aligned with the vertical on every incline** (Leroux, Fung and Barbeau, "Postural adaptation to walking on
  inclined surfaces: I. Normal strategies", *Gait & Posture* 15 (2002) 64–74). So walks and runs lean; stands, seats and
  crouches stand plumb.
- Stepping onto ramps of 3° to 12°, the trunk pitched forward on every ramp (Prentice, Hasler, Groves and Frank, *Gait &
  Posture* 20 (2004) 255–265).
- Neither abstract gives a per-degree figure, and the studies stop near 10°; Recover's 18° is beyond them. A 2026 preprint
  ("Integrating Virtual Pivot Point and Trunk Dynamics to Understand Human Walking on Slopes", bioRxiv) is summarised as
  finding the upper body about 7° further forward on a 10° ramp than on the level (about 0.7° a degree) and no change on a
  10° descent; only that summary could be read here, so it is a pointer, not a number to build on. It suggests B is nearer
  to what people do and A a gentler, drawn version of it.

## A and B

Degrees of lean per degree of slope, forward uphill and back downhill. A is the rig's own walk value (`WalkGait.leanSlope`,
0.3), B the rig's run value (0.5).

| | Go, −6° | Steady, 0° | Care, 11° | Recover, 18° |
|---|---|---|---|---|
| A (a little) | 1.8° back | none | 3.3° forward | 5.4° forward |
| B (more) | 3.0° back | none | 5.5° forward | 9.0° forward |

Recommendation: **A** for the walks and runs of all three ages: it reads as climbing on both uphill roads and keeps the older
man "only a little laboured" (Roger, 27 November 2026: "我不想让他头看地面，就是呈现一个正常走路，只是略显吃力的一个状态").
B, if the steep road should read as a harder push. Downhill, the same share back (Leroux; and as the rig leans): barely
visible on Go's 6°; `Lean(uphill:downhill:)` takes a downhill share of 0 to keep the figure upright going down.

## How it leans: from the ground point, not from the hip

Two ways were tried on the real frames, on 18° at B's 9°:

- **(a) The trunk from the hip:** everything over the hip sheared forward, eased in over 80 px round the hip. It reads as a bow
  at the waist, and on the older man it deepens his stoop. What hangs below the hip is left behind: the top of his stick, in
  his hand, bends forward by up to 2.0 px (A) and 3.4 px (B) against its lower part, and an arm swinging below the hip bends at
  the hip line.
- **(b) The whole figure from its ground point (chosen):** a horizontal shear by each pixel's height over the drawn ground's
  row, before the low body is sheared onto the line. A shear moves no ink up or down, so the feet and the stick's tip stay
  where the drawing puts them and the existing drop and snap find them as before; and it is affine, so it bends nothing: the
  stick stays one stick in his hand, and the arms, the scarf and the coat lean with the body. The eye line stays level, so
  nobody looks at the ground. It also matches the gait studies: the ankle flexes forward with the trunk.

## The hard cases, under (b)

- **The older man's stick:** one straight stick in his hand through the whole 45-frame walk. Its line in each frame, painted
  alone and stood on 18°, bows by at most 1.45 px today (median 0.45 px: today's low-body bend curves a slanting stick a
  little); leaned, at most 1.25 px with A and 1.89 px with B (medians 0.47 and 0.58 px), the most where it trails behind him,
  its top ahead; with (a), 1.94 and 2.28 px (medians 1.08 and 1.48), at the hip band in his hand.
- **Arms below the hip, the scarf:** they lean with the body; nothing bends at the hip.
- **The far foot drawn higher for depth:** keeps its height; its sole moves under 2 px forward.
- **A run in flight** (the child's frame 27, 35 px up; the grown-up's 22, 52 px up): every flight frame of both runs keeps its
  height over the line within half a pixel, on 11° and 18°.
- **The soles:** on the line as before; a sole's front edge slants with the lean (2 to 3 columns of a block at 9°).
- **Not leaning:** stands, seats, crouches, yawns. A lean on a seat's `turn` is refused.
- **The reach:** leaned, the furthest frame ahead of the ground point is 0.49 of the child's drawn height (the grown-up's run,
  B on 18°), behind 0.43; the layout keeps 0.62 and 0.47 (`SceneLayoutMetrics.FullScreen`). The head rises no higher.

## In the code

`SceneFrameGround.Lean` (`uphill`, `downhill`, each 0 to 1; `.upright` the default) on `SceneFrameGround.lean`; the frames
table's ground may name `"lean": {"uphill": 0.3, "downhill": 0.3}` (absent: upright). `SceneFrameGround.stand` takes the leaned
path only when the lean is not 0 on that slope; otherwise the frame goes through the same code as before. A leaned frame is
sampled in both directions over a picture widened by the lean's reach, so it takes about half as long again to stand (the
grown-up's walk frame on 18°: about 28 ms against 18 ms on the Linux check's machine); `SceneFigureFrames` stands a frame once
per slope as it decodes it and keeps it. Trimmed to their ink, the leaned frames are about as large as before (the three
walks' loops on 18° at B: 10.2, 13.9 and 28.8 MB decoded, against 9.5, 13.4 and 26.0), so the decoded frames' budget keeps
what it kept.

## What adopting it would change

- **The pack:** `grounds()` in `tools/drawn-home/pack.py` writes the chosen lean for `walk` and `run`, and the table is
  rewritten (`pack.py check` compares grounds). `child.walkStopStretch`, which the child's walking plays, walks, stops,
  stretches and walks on: its stop and stretch must stand plumb (the `child.stretch` idle move plays its frames 44–74 while
  standing), so it needs the lean per frame, eased over a few frames at each end, for example a per-frame weight in its ground.
- **SceneRendering's version** (3.34.0: a note in `SceneRendering.swift`, the pin in `SceneRenderingPackageTests`, CHANGELOG,
  the table in `docs/architecture.md`) and its tests: `SceneFrameGroundTests`' repository test expects every clip upright
  today. Release draws no drawn frame, so `release-poses` stays as it is.
- **The widget** stands its figure on a level landing (`SceneDrawnLanding`) and bakes level frames, so the lean needs nothing
  there. Only if Roger wants the widget's walker to lean on uphill days would its bake gain leaned frames per slope (more font
  bytes). Untouched until he picks.
- `docs/handoffs/drawn-home.md` ("The ground") and D-UI-24 would gain the lean.

The pictures (sheets on 18°, 11° and −6°, a run on 11°, walk cycles on 18° as GIFs, and (a) against (b)) were made from the
real frames through this branch's Swift code by a scratch driver, outside the repository, and sent to Roger by the session
that asked for them.
