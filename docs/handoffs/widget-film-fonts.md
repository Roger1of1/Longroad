# The widget's film as fonts and a table

The font lane of [the plan of 1 January 2027](../plans/2027-01-01-widget-film.md): a tool that turns the film lane's score and ground ([widget-film.md](widget-film.md)) into fonts whose letters are pictures and into the table `drawn-film.json`,
as section 5 of the plan has it, and the proof that what a phone reads out of them is the film. Branch `claude/widget-film-fonts`, folder `tools/widget-film/`. Dates are Seattle time.

## What this lane builds

| file (`tools/widget-film/`) | what it does |
| --- | --- |
| `fonts.py` | `bake`: all fonts and the table of section 5 into a folder. `install`: a bake into the app |
| `channels.py` | what the fonts have to show: each channel's pictures and the ground under them, tenth by tenth; the hours; the single pictures (`frames`) |
| `pictures.py` | his drawings painted and in the age's colours; the tile; which channels share a font |
| `pieces.py` | the strip in pieces, in each of its degrees of softness, and the two strips that stand still |
| `letters.py` | a font that reads a whole timer, "412:07:38", and shows one picture |
| `phone.py` | the proof: reads the fonts back as a phone does and holds them against the score, the drawings and the film lane's pictures |
| `tests/test_fonts.py` | each of these on something small, a bake of two films in one light with its proof, faults that have to be found, and `install` on a copy |

```sh
P=/tmp/longroad-widget-bake-venv/bin/python          # the environment of tools/widget-bake/bake.sh
$P -I -B tools/widget-film/fonts.py bake OUT         # every age and light there is a page for; it says which pages are missing
$P -I -B tools/widget-film/phone.py OUT --pictures DIR
```

## State

**1 January 2027, 23:34. The whole film is baked and read back without a fault, with the film lane's last pages (`4673c91b`): 33 fonts, 32.8 MB. Nothing of it is in the repository: that waits for the owner's yes.**

Done: the weighing, the bake, the proof, the tests, the change of the person by the contract's fourth round, and the step into the app. That step is tried in a local branch that is not pushed (`trial/film-in-the-app`, in the worktree `widget-film-fonts`; "Into the app"): the table and the fonts lie there, installed and
uncommitted. Open: how a phone takes it ("New to the phone").

## What it weighs

With 127 colours an age:

| | his fonts | the ground's, six lights | in all |
| --- | --- | --- | --- |
| child | 4.40 MB (walk, seat, both tired, run, both their answers, moments), 0.18 (sleep and its answers), 0.28 (`arrive`), 0.59 (`frames`) | 0.54 to 0.62 MB each, 3.43 | 8.9 MB |
| grown-up | 3.76 MB (walk, seat, both tired, run, the answers out of sleep, moments), 3.87 (sleep, the other answers), 0.36, 1.02 | 0.56 to 0.64, 3.56 | 12.6 MB |
| older man | 4.45 MB (walk, seat, both tired, the seat's answers, moments), 3.17 (sleep, the other answers), 1.22 (`frames`) | 0.40 to 0.46, 2.54 | 11.4 MB |

Four shutters weigh 7 KB, the table 427 KB. One entry plays from fonts of 5.02 MB at the most, on the small widget and on the medium one (the child's large one, a ground and the shutters). Its layers: 23.8 MB at the most on the small widget, 33.7 on the medium one.

While one person goes and another one comes, on the medium widget by the count of the plan's section 6 (at the most 260 timers and 40 MB; the widest widget has most, 260 by the engine lane's count):

| | timers | layers | from fonts of |
| --- | --- | --- | --- |
| the child comes up from behind the grown-up | 243 | 32.8 MB | 2.5 MB |
| the child, behind the older man | 243 | 32.0 | 2.7 |
| the grown-up, behind the older man | 252 | 33.6 | 3.2 |
| the child goes ahead, the grown-up comes | 202 | 18.3 | 2.3 |
| the child goes ahead, the older man comes | 250 | 21.6 | 2.3 |
| the grown-up goes ahead, the older man comes | 247 | 23.6 | 2.7 |

A single picture's tile is 175 by 266 px (child), 185 by 312 (grown-up) and 168 by 302 (older man).

A smaller largest font costs about a megabyte an age: for the child of 20:20 2.9 MB in place of 4.2 came to 6.9 MB in place of 5.6. Nothing under 2.5 MB is possible without cutting a film in two. The constant is `pictures.MOST`.

The first weighing, before the pages were written: one font a channel would be 56 MB, because the channels share most pictures. 127 colours in place of 255, chosen from all the pictures of the age, take 18 to 22 % off; the error grows from 3.9 to 4.2 levels for the child, 4.0 to 4.4 for the
grown-up, 3.3 to 3.8 for the older man. 63 colours take 40 % off and show it.

## Decisions

- **127 colours** an age, one constant, from all the pictures of the age (the lead, 1 January 2027).
- **The cut of an age into fonts is found by the tool**: the lightest one in which every font is under 5 MiB; of two that weigh about the same, the one with the smaller largest font (the lead, 1 January 2027).
- **Who comes, goes and stays behind has fonts for that alone** (`arrive`, `frames`), though they share their pictures with the others: in that one entry two ages and the most timers are on the screen. It costs about a megabyte an age.
- **The digits are read one by one**, and what reads the same from some digit on is one glyph. So the rules of a film weigh about half of what a rule for every second weighs, by ligatures alone.
- **`frames` has the still picture of the stand**, so that who waits for the next one is drawn from the font of that one's own single pictures, not from a large one.
- **`round` of a run is the whole run.** The table asks that an act that walks ends with a whole round. The child's run has rounds of 7 pictures, not of 10, between 14 that lead in and 2 that lead out (72 and 429 in all), and comes back to the walk's first picture only at its end.

## Checks

| what | command | result |
| --- | --- | --- |
| every second of every lane, the pictures, the table, shutters, budgets | `phone.py OUT --pictures DIR`, 1.5 to 2.5 minutes | 3,766,946 texts, none wrong; 4,204 pictures and places of the ground; his colours 5.4 levels of 255 off at the most |
| the widget put together out of the fonts, against the film lane's own picture of the same tenth, at some 300 moments | the same | at each moment both open lanes show the score's picture over its ground. In the worst moment a square of 6 px is 44 levels off, in the middle one 26: his outline, a binary alpha against a smooth one. Looked at |
| all six changes of the person, tenth by tenth against `passage.py`, and six tenths of each among those moments | the same; `DIR` has a sheet of each (`old-child.png`: who goes, who comes) | everybody has the right picture at the right place, and the ground lies right, in every tenth. Looked at |
| room for him, over every picture of every channel, on all four roads and the 14 sizes the two widgets have | the same | whole in the picture everywhere, and at least 13.9 points (of a widget 170 high) from the sky's piece: the child's stretch on the small widget, on the road down. The grown-up 17.8, the older man 16.1. His soles come down to sand, not to the tips of the grass. Until the film `SceneLivingLayoutTests` and `test_clip_bake.py` asked this of the clips' table; the film's `tops` say only where a finger finds him |
| the widget's own reader (`DrawnFilm` of `dd8f38b2`) over this table, on Linux, in a scratch package, also with 15 s of calm behind every answer asked for and not 3 | not in the repository | no problem found; the dates of 1,240 lanes and the place of the ground and of him on every road and both sizes are those of `phone.py` |
| the change of the person as the widget itself puts it together (`DrawnFilmChange` and `DrawnFilm.shown` of `dd8f38b2`), read out of the fonts tenth by tenth and held against `passage.py`: all six, on the smallest and the largest of both widgets, on the four roads | not in the repository | 96 changes of 11,499 tenths: everybody has the right picture at the right place, nobody is missing or too many, and the ground lies right |
| the tests | `$P -I -B tools/widget-film/tests/test_fonts.py`, less than a minute | 15, none fails; the one for the table in the app waits for it |
| a whole bake | `fonts.py bake OUT`, 3 to 5 minutes with two ages at once | a second one of the same pages gave the same bytes for all fonts |

`phone.py` reads each lane's texts in the first of its hours at every second, in the others at every 61st. In half of the seconds a lane is open; in the others it already shows the picture before its next one, because its shutters open a tenth early: both are read.

## New to the phone

What the Mac's check has to look at first, in this order. Shown to work on the phone so far: `liga` ligatures on a timer's last two digits, glyphs that are an SVG document with a PNG in it, a binary alpha, a palette, fonts up to 0.58 MB.

1. **Fonts of more than 4 MB.** The largest a phone has shown is 0.58 MB.
2. **Ligatures that read hours and minutes too**, five steps one after the other, and timers with three digits of hours ("412:07:38").
3. **Several pictures side by side at the end of a line**, put there by one multiple substitution as the last rule. Only the ground has it.
4. **Substitution rules behind extension lookups** (32-bit offsets), because they are more than 64 KB.
5. **Shutters eight times as wide as they are high** (the ground's, 1160 by 144), and one that is empty or full for hundreds of hours (`once`).
6. **Letters without names** (`post` 3.0): with them the fonts would be about 4 % heavier.

## Into the app

Not done, and not before the owner's yes: the fonts are 33 MB (the clips' 30), and each build carries them twice, in the widget and in the app. Tried on 1 January in the local branch `trial/film-in-the-app`: there steps 3 and 4 are commits, and the table and the fonts lie uncommitted. The steps:

1. `fonts.py bake OUT`, then `phone.py OUT`: "all is as it should be", and no page missing.
2. `fonts.py install OUT`. It refuses a bake that lacks an age, a light or a channel. It takes `drawn-clips.json` and all `LRDrawn*.ttf` (and a former bake) out of `Widget/DrawnFigure/`, puts `drawn-film.json`, `LRFilm*.ttf` and `LRGround*.ttf` there, and registers these last in `UIAppFonts` of `App/Info.plist` and
   `Widget/Info.plist`, in one order. `project.yml` takes them in by pattern already.
   In a worktree that leaves `Widget/DrawnFigure/LRDrawn*.ttf` out, git still has the clips' fonts afterwards: `git rm --cached --sparse 'Widget/DrawnFigure/LRDrawn*.ttf'` takes them out of the commit too.
3. By hand, the readers of the old table (`tools/watercolor-art/render_living_widget.py` is none any more: it has `TALL` itself, because the bake draws with it, and `tests/test_fonts.py` holds it against the drawings and the table):
   - `Tests/SceneRenderingTests/HomeScreenWidgets.swift`: `Clips` and `ink` read a clip's `tops`, `widthPx`, `heightPx`, `originPx`. A channel has the same four.
   - `Tests/VitalsCoreTests/BuildVariantGuardTests.swift`: the fixed list of the folder's files names `drawn-clips.json`. Its union with that table's fonts can go too.
   - `tools/widget-bake/tests/test_clip_bake.py`: `test_both_plists_name_the_tables_fonts` opens the old table. Its class `Installed` skips itself.
   - `Widget/DrawnFigure/PROVENANCE.md`: what is installed now, and by which tool.
4. The old tool puts the clips back where the film is: `tools/widget-bake/bake.sh --life` and the commands `install`, `renew` and `life` of its `clip_bake.py` go then. The modules stay (`clip_bake.py`, `drawn_bake.py`, `ground_bake.py`): this tool paints, packs and checks with them.
5. `tests/test_fonts.py`: from then on it holds the table in the app against the score, and says when a bake was forgotten.

## For the papers

- `tools/linux-check/python-tests.sh` runs the three suites of `tools/widget-film/tests` since 1 January 2027: three to four minutes more where the bake's Python is there (`test_film.py` 31 s, `test_small_acts.py` 148 s, `test_fonts.py` 53 s, on a busy machine), and a line that says so where it is not. `.github/workflows/tools-linux.yml` runs them
  with the others, but does not start by itself when only `tools/widget-film/` changes: that folder is not in its `paths`, because each start costs minutes.
