# Action packs by age, slope and weather: the page for Roger (23 November 2026)

The pictures behind the discussion recorded in [the matrix plan](../../../plans/2026-11-24-action-packs-matrix.md): what plays
today, the proposal (one channel per variable) and the options of each round, in Chinese for Roger. Published for him as a
private claude.ai artifact from `index.html` (https://claude.ai/artifact/2zidWWxuhYB7DjhFiPfCFR, first published on the
evening of 23 November 2026, Seattle; only Roger's account opens it, and a later session updates it by that address); this
folder is its source, so the page survives a change of account. Nothing here is adopted: the page shows options, and the
plan records his answers.

## Files

| File | What |
| --- | --- |
| `index.html` | The page (Chinese). It is written as the artifact's body (no `<html>` or `<head>` of its own); it also opens in a browser from this folder |
| `clips/*.mp4`, `clips/*.jpg` | One looping scene per option: the figure walks in, stops, plays the clip and walks on, in the lab's Home picture at 30 fps; the JPEG is the clip's poster, a frame in the middle of the action |
| `img/body-child.jpg`, `body-middle.jpg`, `body-old.jpg` | Each body walking, running, resting and reading: the rows of `../actions/bodies-run-seat.jpg` without their captions, smaller |
| `img/slopes.jpg` | The child's walk on the four slope tiers, cut from `../picture-v2/slopes-before-after.jpg` (its "after" rows, the middle column) |
| `img/home-rain.jpg` | The scene Home's Chinese screenshot on a steep, rainy day (`docs/ui-screenshots/home-scene-steepRain_zh-Hans_light_default.png`), smaller |
| `img/widget-*.png` | The widget's six drawn stills of the child (`Widget/DrawnFigure/drawn-*.png`), cropped to their ink and 300 px tall |

## The clips

All are canonical clips of `examples/character-parts-lab/clips/`, unchanged, played by the lab's player on the body and the
slope named; none was made or tuned for this page. From `examples/character-parts-lab/`:

```sh
node tools/motion.js preview <clip> [--character middle|old] --slope <degrees> --name <name> --out <dir> --gif scene --sheet false --paths false --label " "
ffmpeg -nostdin -i <name>.gif -movflags +faststart -pix_fmt yuv420p -vf "scale=trunc(iw/2)*2:trunc(ih/2)*2" -c:v libx264 -crf 24 -preset slow <name>.mp4
```

| Clip file | Body | Slope | Lab clip | On the page |
| --- | --- | --- | --- | --- |
| `old-steep-cane-rest.mp4` | the older man | steep, 18° | `cane_rest` | question 3, option A: both hands on the cane |
| `old-steep-sit.mp4` | the older man | steep | `sit_ground_down` and its chain | question 3, option B: he sits down |
| `old-steep-deep-breath.mp4` | the older man | steep | `deep_breath` | question 3, option C: a deep breath on his feet |
| `middle-steep-hand-on-back.mp4` | the grown-up | steep | `hand_on_back` | shown for reference; a gesture clip, so the lab plays it over the walk, where the app stops him first |
| `middle-steep-deep-breath.mp4` | the grown-up | steep | `deep_breath` | not on the page; kept for round 2 |
| `child-steep-deep-breath.mp4` | the child | steep | `deep_breath` | shown for reference |
| `child-look-up-sky.mp4`, `middle-look-up-sky.mp4`, `old-look-up-sky.mp4` | each body | gentle, 5° | `look_up_sky` (retired from the app's tables on 14 November 2026) | round 2: the glance when the sky has changed |
| `child-shade-eyes.mp4` | the child | gentle | `shade_eyes` (retired likewise) | round 2, optional: shading the eyes under a clear sky |

What the clips do not show: the app's own stops (the stride ending on a planted foot, the beat before a gesture), the
proposed shorter stride on the steeper tiers (not built), and the sky of each weather (the lab's picture always has the sun).
