# The widget's film: score, preview, checks

The film lane of [the plan of 1 January 2027](../plans/2027-01-01-widget-film.md): what the person on the Home Screen does, tenth by tenth, with the ground under the
feet, and the film that shows it before anything is built. Branch `claude/widget-film`, folder `tools/widget-film/`. Dates are Seattle time.

## State

**1 January 2027, 17:15. Chapter 1 of the film for Roger exists; the score of twenty minutes comes next.**

Done:

- **Where the shoes stand** (`footing.py`, `footing.json`). Every walk, stop and setting-off was followed shoe by shoe through all the drawings there are of it (30 a second, not only the 10 that are shown). Out of that come the ground's speed in whole
  pixels and the pixels by which each picture lies beside his place, the best ones for all four roads at once (on a hill the bend draws the road before him shorter and the road behind him longer). The planted shoe slides 0.2 to 0.9 px a picture on
  average (three pixels are a point), at the most 1.8 on the level and 2.1 on a hill: three pictures of the child's on the steepest road and one of the older man's are above 1.8.
- **The score's words and its rules** (`score.py`): a page of text a channel, `start, walk 3, lookUpWalk, walk 5, stop, 12, lookFar, 10`; out of it the picture, the offset, the ground's place and the parts of every tenth.
- **The ground** (`strip.py`): one strip for each age and light that joins itself. All three show the same first 1,160 px.
- **The preview** (`film.py`, `chapters.py`, `sheets.py`): one picture a tenth straight out of the score. `chapters.py --pools <file> --only 1 OUT` makes chapter 1.
- The child's stop and setting-off in `life.json` named pictures of the sequence as it is played, and the bake took them from the sequence as it was drawn. On the phone the stop ended in the middle of a step and the setting-off began with
  both arms in the air. Found here, mended in the engine in use by the lead.

Numbers the score stands on:

| | child | grown-up | older man |
| --- | --- | --- | --- |
| a round of the walk | 1.0 s, 240 px | 1.0 s, 214 px | 1.5 s, 142 px |
| the strip | 1,440 px, 6 rounds | 1,498 px, 7 rounds | 1,278 px, 9 rounds |
| setting off | 3.2 s | 1.5 s | 2.8 s |
| stopping | 2.3 s | 1.5 s | 2.8 s |
| both together | 4 rounds | 2 rounds | 3 rounds |
| rounds of plain walk between them | 2, 8, 14, 20 | 5, 12, 19 | 6, 15 |
| a stretch of walk | 7.5, 13.5, 19.5, 25.5 s | 8, 15, 22 s | 14.6, 28.1 s |

A round is no whole number of pixels a tenth for the grown-up and the older man: the ground goes back 21 and 22, 9 and 10 in turn, by the rounding of section 5 of the plan. So his round is as long as it is drawn (217 and 146 px) and a stop with a setting-off comes to whole rounds.

**The grown-up's stop** leaves out the drawings of a slow round (7 to 19 of `middle-stop`), because with them a stop and a setting-off make no whole number of rounds. It goes from step 7 over to step 20 through two drawings of the thirty a second, and the ground runs out over the last two steps.

**The older man's stop** goes from the walk straight into the last two steps of its clip (`trans-old-stop` from drawing 66 on). The step before them had a cut in it (drawings 35 and 36, source pictures 17 and 28): the cane fell back from before him to his side and the far hand came out of nothing. Nobody saw it in the sum of the
picture, because the legs move so much; by parts (head, arms, hands and cane, feet) it is seven times the next largest step. He joins the walk half a round earlier after setting off (drawing 109, then the walk's 21), so that both together come to three rounds.

**The ground sharpens as it slows.** Evenly soft until the stand, it snapped into focus in the first picture in which nothing moves any more: blades of grass came out of nothing. Now it is half as soft below 11 px a tenth and sharp at 3 px and less, so the
change lies inside the last step. For the fonts that is one more strip a light.

Open: the channel `walk` of all three ages, the other channels, the two changes of the person, the whole film, the checks, then the fonts when the lead says so.
