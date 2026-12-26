# The coast that moves with his steps, on the scene Home (handoff, 25 December 2026)

The specification is [the plan](../plans/2026-12-25-coast-and-pages.md), section 3; this note says what was built, what was decided
where the plan is silent, and what is left. The work around it is [coast-and-pages.md](coast-and-pages.md).

## What this lane builds

On the scene Home (the Internal, Beta and Debug builds) he walks along the coast the owner liked: a bay with a lighthouse far off,
dunes, a sandy path and grass in front of his feet. The path moves back under him by exactly what his planted shoe covers, and the
rest moves with it, slower the farther off it is. Release, the classic Home, the onboarding example and the widgets draw as before.

1. `tools/coast/`: the source art and where it comes from, and the bake that writes `App/Coast/`.
2. The pack (`tools/drawn-home/pack.py`): walks and runs at 30 drawings a second, and for every clip how much ground each drawing
   covers.
3. The pure layout of the four layers and the road's distance (`Sources/SceneRendering`), the views, the light of the day, the
   evening and the night, the road and the sky that are not known, the answer to a touch, the foot card's road mark and the
   Recovery page's four road tiles.
4. The probe that composes the real art with the Swift layout's numbers, and its pictures.

## State

- Done: nothing yet.
- Next: 1.
- Open: nothing yet.

## Decisions

## Checks

## For the Mac round and the phone
