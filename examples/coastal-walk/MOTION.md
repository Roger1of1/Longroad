# One visible response per glance

Recommended for prototyping on 14 December 2026. Use an action to explain a change. The viewer is a timing study with synthetic cues. Keep current health logic, age selection and release behavior intact.

## What is already there

At 8f60e44a the [Home table](../../App/DrawnHome/drawn-home.json) contains 16 clips. The [reusable move table](../../tools/drawn-moves/moves.json) has three available gestures and 24 planned. All three available gestures belong to the child. The 18 planned for adult and older bodies have no independent drawn move yet. A walk, seat or run is a useful state clip even when there is no reusable accent for that age.

The [idle scheduler](../../Sources/SceneRendering/SceneIdleTimeline.swift) already uses weighted choices, cooldowns and a new opening move when possible. Keep it. In the [walking selection](../../Sources/SceneRendering/SceneFrameReels.swift) a well child's first choice is the entire walk-stop-stretch sequence. A frequently repeated stretch stops conveying a moment of relief. Use the walk for travel and reserve the stop for a cue. The study plays only the stride section again.

## What to look for

| Age | Demonstrated here | Next drawn material to commission |
| --- | --- | --- |
| Child | Reuse the approach and exit around child.stretch. Hold frame 58 for 0.3 s extra, within the existing range. Lock the road while both feet are down. | A short rise onto the toes with a visible heel lift and soft return. Reuse for an energetic standing child. |
| Adult | A simulated activity change opens the coat into a run for two cycles. Return to a normal stride. Keep a walk if the activity stays the same. | A single weight shift with a shoulder release. Draw the entry and exit from the same planted stance. Save hand-on-back for a tired state. |
| Older man | Slow the final steps, go through old.stand with his cane, then resume. This uses the existing stand as a proxy. | Draw old.caneRest with the second hand settling on the handle, one quiet breath, then a push off. Keep the cane tip anchored. |

The adult walk-to-run and the cane pause currently cut between separate drawings. Review foot, hand and cane alignment before commissioning more variations. A few transition drawings will help more than extra poses in the middle. At widget size, judge the change in silhouette with the labels covered.

## How to ship incrementally

1. Keep [the existing matrix](../../docs/plans/2026-11-24-action-packs-matrix.md) and the one move table. Handle a check-in first, then a focus end, then a newly changed sky. Consume one event once. A sky change can prompt one glance once that art exists. Keep walking during an active focus walk and skip weather cues in recovery. A loop boundary never creates a new event.
2. Start with the planted pose. Let the child rise quickly, the adult settle weight, and the older man finish planting his cane. Return to that pose after the gesture. Hold only the strongest readable pose. Let the cloth settle when the body stops. Keep the view facing right. Freeze scrolling for a planted rest. On a real slope pass travel through the existing ground contact and lean rules.
3. Add a slice and a hold in the shared table using [the existing pack workflow](../../tools/drawn-moves/README.md). Store the age, valid state, existing clip range, hold and cooldown there. Keep travel and foot or cane contact events alongside the clip if the format is later extended. Use the same state signals for all ages. A missing accent falls back to the same person's resting pose.
4. Keep the widget economical. Reuse the most legible silhouette and the existing hold lanes. A widget cannot know when a person looks at it. Avoid triggering a gesture on each four-second scroll loop. Skip a gesture if the required frame or budget is unavailable.

## Cost and scope

The three-age study reads five existing clips and adds no new character art. Its viewer keeps up to 24 decoded actor frames in its own cache. The native coastal example is isolated and carries its original adult study assets.

At this base revision the existing 487 drawn fonts occupy 24,580,376 bytes against the project's 25,000,000-byte bake limit. The independent coastal fonts went from 2,366,392 to 1,528,992 bytes by reducing the palette of the baked overlays. Output retains all 40 frames. The motion test is in [test.cjs](MotionLab/test.cjs).

A possible replacement of the 20 adult walking fonts (1,305,784 bytes) with the complete new set, retaining the shared two-second pulse for other clips, would total 24,803,584 bytes. That leaves 196,416 bytes on paper. This estimate assumes removal of the previous adult walk fonts. Replacing the old walk also affects other scenes and their geometry, so measure and review those first. File bytes do not predict decoded memory or battery cost. No production font was removed, replaced or registered by this experiment.
