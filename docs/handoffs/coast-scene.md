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
   evening and the night, the road and the sky that are not known, the Recovery page's four road tiles, and the ink for words and
   the grabber on the grass.
4. The probe that composes the real art with the Swift layout's numbers, and its pictures.

## State

- Done: 1, the art. `tools/coast/bake.py bake|check` writes and checks `App/Coast/` (34 pictures and `coast.json`, 3.30 MB of the
  5 MB allowed); the folder is a resource of Debug, Internal and Beta, left out of Release by name and by the release harness.
- Next: 2, the pack.
- Open: nothing yet.

## Decisions

- **The owner's yes to the moving coast and its AI-made bay** came at about 19:12 Seattle on 25 December 2026: D-UI-27, and
  `tools/coast/source/PROVENANCE.md`. Still not recorded: the image tool and its terms, and how the dunes, the path and the grass
  were made.
- **Not built, by the owner's decision of the same evening** (Home stays as clear as it was before the clarity pass; the lane
  `claude/coast-home` does that): the foot card's road mark and the path that brightens at a touch (plan 3.4, first and last
  points). `SceneKeyRow`, `SceneHighlight` and the highlight in `WatercolorBackdrop` are left as they are for that lane to remove; the
  coast does not know them.
- **Night is painted, not filtered.** Each row of the bay by night takes the colour today's night sky has at that height on Home
  (`watercolor-sky-*-dark.png`, one for each weather), the water a deep blue of its own, and the painting's relief lies over it; the
  strips darken by the ratio of today's night hill to its day. The lighthouse stays pale; no lamp is lit in it, as nothing says so.
- **Pale** (an unknown road or sky) is the same art thinned on the page's paper: 30% of its pigment by day, half by night.
- **The bay's soft gradients are encoded finer** (WebP 98 by night and pale, 93 for the rest): at 90 a night sky stood in blocks.
- **The Recovery page's four tiles have a night version** each, for the page's dark appearance.

## Checks

| check | result |
| --- | --- |
| `tools/coast/bake.py check` (Pillow 13.0.0, libwebp 1.6.0) | clean: 34 pictures, 3.30 MB, as their sources |
| `tools/coast/tests/test_bake.py` | 15 tests, OK |
| `tools/linux-check/run.sh --filter BuildVariantGuardTests` | 20 tests passed |

## For the Mac round and the phone
