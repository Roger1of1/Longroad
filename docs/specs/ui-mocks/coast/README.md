# The coast, the pages and the living widget, as Roger was shown them (25 and 26 December 2026, Seattle)

The code of the sample page he can tap (private), for whoever builds or checks the app's version, and three sheets of pictures. The specifications are the plans of
[25 December](../../../plans/2026-12-25-coast-and-pages.md) and [26 December](../../../plans/2026-12-26-picture-alone-and-living-widget.md); where the page and a plan differ, the plan wins, and the app after it.

The code, as of 26 December, about 04:50:

- `index.html`, `style.css`, `app.js`: the page, the phone, Home without words, the quick note, Details.
- `scene.js`: the painter (layout copied from `SceneLayoutMetrics`, then `COAST`, `LIGHT`, `strip()`, `paintBay()`, `trip()`).
- `pages.js`: the pages' words (`GO`), close-ups (`VIEWS`), the road that steepens (`SCALE`, `bend()`, `paintTiles()`), bars and little people.
- `words.js`: the words of Home, Details, the sample days and what VoiceOver says of the widget. They are the app's.
- `life.js`, `life.json`: the widget that lives and answers a touch. `life.json` is `tools/widget-bake/drawn-minutes/life.json` with every new action in it, those that wait for his yes too.

The pictures it draws from are not here (12 MB): the clips' drawings come from `tools/widget-bake/clip_bake.py pictures --out DIR` with the packs of `claude/living-actions`, the coast from `App/Coast`, the four older strips from
`examples/coastal-walk/Journey/` on the branch `codex/recommended-coastal-walk` (`a07aa0f2`). The bay is an AI-made picture (D-UI-27).

The sheets:

- [Eight screens of 26 December](../../../reviews/media/2026-12-26-picture-alone/screens.jpg): Home without words by day, at dusk and at night, a steep road, the quick note, Details and two pages, drawn at the app's own sizes.
- `home.jpg` (25 December): the first screen, Home before Health was asked for, and Home on three days, with the sentence and the two buttons he took away the next night.
- `pages.jpg`, `numbers.jpg` (25 December): Recovery, Energy, You today, Steps and Details in plain words, and the same pages with "See the numbers" open.
