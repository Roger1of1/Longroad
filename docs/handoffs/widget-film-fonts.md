# The widget's film as fonts and a table

The font lane of [the plan of 1 January 2027](../plans/2027-01-01-widget-film.md): a tool that turns the film lane's score and ground ([widget-film.md](widget-film.md)) into fonts whose letters are pictures and into the table `drawn-film.json`,
as section 5 of the plan has it, and the proof that what a phone reads out of them is the film. Branch `claude/widget-film-fonts`, folder `tools/widget-film/`. Dates are Seattle time.

## What this lane builds

| file (`tools/widget-film/`) | what it does |
| --- | --- |
| `fonts.py` | bakes: all fonts and the table into a folder; the table of section 5 |
| `channels.py` | what the fonts have to show: each channel's pictures and the ground under them, tenth by tenth; the hours; the single pictures (`frames`) |
| `pictures.py` | his drawings painted and in the age's colours; the tile; which channels share a font |
| `pieces.py` | the strip in pieces, in each of its degrees of softness, and the two strips that stand still |
| `letters.py` | a font that reads a whole timer, "412:07:38", and shows one picture |
| `phone.py` | the proof: reads the fonts back as a phone does and holds them against the score, the drawings and the film lane's pictures |

To come: the script that puts a bake into the app, and the test.

## State

**1 January 2027, 19:05. The whole way stands: score to fonts and table, and back to pictures. Tried on one light and three channels of the child; the bake of everything is next.**

Done: the weighing (below), the bake, the proof, both on a part: 222,012 texts, none wrong; 16 moments against the film lane's pictures, looked at. Next: all ages and lights, the widget's own reader over the whole table, the install script, the test.
Nothing goes into the app before the owner's yes: the branch holds the tool, its tests and this page, no fonts.

## The weighing

Painted and quantized as today, every picture once, for the pages there were and a guess for those that were missing:

| | child | grown-up | older man |
| --- | --- | --- | --- |
| different pictures | 462 | 451 | 523 |
| in a font (PNG, base64), 255 colours | 5.5 MB | 7.2 MB | 8.9 MB |
| the ground in one light (four strips by softness, two still ones) | 245 to 315 KB | 250 to 324 KB | 227 to 290 KB |

- One font a channel would be 56 MB, because the channels share most pictures. Two fonts an age are 30 MB, but the older man's largest is 8 MB, over the 5 MiB a file may have. Three an age hold.
- 127 colours in place of 255, chosen from all the pictures of the age, take 18 to 22 % off; the error grows from 3.9 to 4.2 levels for the child, 4.0 to 4.4 for the grown-up, 3.3 to 3.8 for the older man. 63 colours take 40 % off and show it.
- So the whole is about 41 MB in about 32 files with 127 colours (47 MB with 255), of 45 MB and 45 files.

## Decisions

- **127 colours** an age, one constant, from all the pictures of the age (the lead, 1 January 2027).
- **The cut of an age into fonts is found by the tool**: the lightest one in which every font is under 5 MiB; of two that weigh about the same, the one with the smaller largest font (the lead, 1 January 2027).
- **The digits are read one by one**, and what reads the same from some digit on is one glyph. So the rules of a film weigh about half of what a rule for every second weighs, by ligatures alone.

## New to the phone

What the Mac's check has to look at first. Shown to work on the phone so far: `liga` ligatures on a timer's last two digits, glyphs that are an SVG document with a PNG in it, a binary alpha, a palette, fonts up to 0.58 MB.

1. Fonts of nearly 5 MB.
2. Ligatures that read the hours and the minutes too, one after the other, and hours of three digits.
3. For the ground: several pictures side by side at the end of a line, put there by one multiple substitution as the last rule.
4. Substitution rules behind extension lookups (32-bit offsets).
