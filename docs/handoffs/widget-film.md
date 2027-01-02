# The widget's film: score, preview, checks

The film lane of [the plan of 1 January 2027](../plans/2027-01-01-widget-film.md): what the person on the Home Screen does, tenth by tenth, with the ground under the
feet, and the film that shows it before anything is built. Branch `claude/widget-film`, folder `tools/widget-film/`. Dates are Seattle time.

## State

**1 January 2027, 16:30. Chapter 1 of the film for Roger exists; the score of twenty minutes comes next.**

Done:

- **Where the shoes stand** (`footing.py`, `footing.json`). Every walk, stop and setting-off was followed shoe by shoe through all the drawings there are of it (30 a second, not only the 10 that are shown). Out of that come the ground's speed in whole
  pixels and the pixels by which each picture lies beside his place. On a level road the planted shoe slides 0.2 to 0.6 px a picture on average and 1.7 px at the most (three pixels are a point).
- **The score's words and its rules** (`score.py`): a page of text a channel, `start, walk 3, lookUpWalk, walk 5, stop, 12, lookFar, 10`; out of it the picture, the offset, the ground's place and the parts of every tenth.
- **The ground** (`strip.py`): one strip for each age and light that joins itself. All three show the same first 1,160 px.
- **The preview** (`film.py`, `chapters.py`, `sheets.py`): one picture a tenth straight out of the score. `chapters.py --pools <file> --only 1 OUT` makes chapter 1.
- The child's stop and setting-off in `life.json` named pictures of the sequence as it is played, and the bake took them from the sequence as it was drawn. On the phone the stop ended in the middle of a step and the setting-off began with
  both arms in the air. Found here, mended in the engine in use by the lead.

Numbers the score stands on:

| | child | grown-up | older man |
| --- | --- | --- | --- |
| the ground, px a tenth in the walk | 24 | 21 | 10 |
| a round of the walk | 1.0 s, 240 px | 1.0 s, 210 px | 1.5 s, 150 px |
| the strip | 1,440 px, 6 rounds | 1,470 px, 7 rounds | 1,350 px, 9 rounds |
| setting off | 3.2 s | 1.5 s | 2.8 s |
| stopping | 2.3 s | 1.5 s | 4.9 s |
| both together | 4 rounds | 2 rounds | 4 rounds |
| rounds of plain walk between them | 2, 8, 14, 20 | 5, 12, 19 | 5, 14 |
| a stretch of walk | 7.5, 13.5, 19.5, 25.5 s | 8, 15, 22 s | 15.2, 28.7 s |

**The grown-up's stop** leaves out the drawings of a slow round (7 to 19 of `middle-stop`), because with them a stop and a setting-off make no whole number of rounds. It goes from step 7 over to step 20 through two drawings of the thirty a second, and the ground runs out in 21, 20, 19, 18, 16, 14, 11, 8, 5, 3, 2, 1, 0.

**The ground sharpens as it slows.** Evenly soft until the stand, it snapped into focus in the first picture in which nothing moves any more: blades of grass came out of nothing. Now it is half as soft below 11 px a tenth and sharp at 3 px and less, so the
change lies inside the last step. For the fonts that is one more strip a light.

Open: the shoe on the steepest road (there the bend stretches the road before and behind him), the channel `walk` of all three ages, the other channels, the two changes of the person, the whole film, the checks, then the fonts when the lead says so.
