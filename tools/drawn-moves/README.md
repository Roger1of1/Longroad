# The drawn figure's moves

`moves.json` is the one table of the drawn figure's moves (2 December 2026). Roger asked for the idle figure to change every few
seconds, composed from packs of moves that can be reused rather than forced ("我希望你不是硬把它弄成灵活，而是把那些动作的组件包去把它
组合起来，因为我要可持续发展、可利用复用"). The handoff is [docs/handoffs/drawn-home.md](../../docs/handoffs/drawn-home.md), "The idle
moves".

- **`moves`**: the packs. A pack is one run of one drawn clip's frames, from its age's rest back to it, so it can play between
  any two moments of the rest. Its keys:
  - `clip`: the drawn clip, by its name in the frames' table (`App/DrawnHome/drawn-home.json`, `<age>.<name>`);
  - `frames`: its first and last frame in that clip, both played (none: the whole clip);
  - `times`: how often it plays through (default 1);
  - `hold`: a frame held a little longer on each play (`frame`, a frame of the clip; `seconds`, the range the extra time is
    drawn from per play);
  - `cooldown`: the range the time before it may play again is drawn from, per play, from its end;
  - `what`: what it shows, in words.
- **`idles`**: for each age and idle state (`<age>.<state>`: `seated`, `seatedTired`, `standing`, `standingTired`,
  `recovering`), the clip it rests on (`rest`), the moves it draws by weight (`moves`), the wait from a glance's start to its
  first move (`first`) and from one move's end to the next one's start (`every`), in seconds.
- **`planned`**: names a composition uses that are not drawn yet. They are skipped until they are drawn; a name in `idles` that
  is in neither `moves` nor `planned` is refused (a typo would otherwise never play).

**One reader, two players.** `moves.py` beside the table reads it for every tool: the table's format and version, the child's
drawn loops and sequences under the app's clip names, `check` (every problem with the table against the app's clips: its
format, each move's clip, frames and ranges, each composition's key and names) and the app's seeded draws (`Random`,
mulberry32; `seed`, the FNV-1a hash of a composition's key). Its tests are in `tests/`
(`python3 -I -B -m unittest discover -s tools/drawn-moves/tests`; tools/linux-check/python-tests.sh runs them).
- **The app**: tools/drawn-home/pack.py embeds the table in the app's frames' table, and SceneMoves and SceneIdleTimeline play
  it from each glance.
- **The widget** (3 December 2026): tools/widget-bake/drawn_bake.py composes the widget's idle cycles from it ("The widget"
  below).

## Adding a pack

1. Draw it so that it starts and ends at its age's rest (the rest clip's first frame, to a pixel or two: overlay the two at
   their ground points), and pack its frames as a clip (docs/handoffs/drawn-home.md, "Adding a clip"). A pack can also be part
   of a clip that is already packed: name its first and last frame.
2. Add it under `moves`, and take its name out of `planned` (or add the name to the compositions that should play it).
3. `python3 tools/drawn-home/pack.py moves` writes the table into the app's frames' table (no frame is encoded again);
   `python3 tools/drawn-home/pack.py check` and `python3 -I tools/drawn-home/tests/test_pack.py` check it.
4. Commit `moves.json` and `App/DrawnHome/drawn-home.json` together. `SceneMovesTests.repositoryMoves` fails when the two differ.
5. Bake the widget again (docs/handoffs/widget-animation.md, "Hold lanes: a period that rests and acts", gives the command) and
   commit its fonts, `Widget/DrawnFigure/drawn-loops.json` and the two `Info-Prototype.plist` files with the table. The bake's
   `test_the_installed_cycles` fails when an installed cycle differs from what today's table composes.

The app plays it in every composition that names it (`SceneFrameTable.idleCell(_:age:)`, `SceneIdleTimeline`); nothing in Swift
changes. A composition plays its moves once its rest and at least one move are drawn; with three or four drawn moves a cell
moves every few seconds. The numbers (weights, waits, cooldowns) are a first guess to tune on the phone: change them here, run
step 3, and look.

## Rules the table keeps

- Only moves the body's state explains (Roger's action pruning of 14 November 2026): a yawn says tired, so a fine composition
  has none; a stretch says rested.
- When the body is still, so is the scarf: a pack whose scarf swings while the body stands still is not one.
- Never the same move twice in a row while another is ready; a glance never opens with the move the glance before opened with.

## The widget

The widget cannot know when a glance starts, so it plays a cycle that repeats: 20, 30 or 60 seconds at 10 frames a second,
baked into fonts (docs/handoffs/widget-animation.md, "Hold lanes: a period that rests and acts"). An entry
`{"moves": "<age>.<state>"}` in tools/widget-bake/drawn-cycles/cycles.json composes that state's cycle from this table:

- The bake draws the composition's moves as the app does from a glance at second 0: the same seed, the same draws, the same
  waits (`first`, `every`), weights and cooldowns; frames are counted at 10 fps.
- It keeps the longest run of them, from the first, that the period holds round its end: each move ends inside the period,
  the rest across the end is at least the shortest `every`, each cooldown holds into the next period, the last move is not
  the first while another is drawn, and the lanes are at most 100 (about 9 s of motion a period).
- The period is the one of 20, 30 or 60 s that plays the moves most often a minute (the longest of those, for variety).
- A move's frames come from the drawn frames its app clip is made of: the child's loops and sequences (`moves.py`) or a drawn
  pack of tools/widget-bake/drawn-ages/ages.json. A move whose frames the widget does not have is left out.
- A hold shorter than 1.1 s (with its frame) is not played: it would cost a lane a frame.

Which compositions have a cycle is cycles.json's choice: the tired seated child's (`child.idleTiredSeat`, a seated yawn twice
every 30 s), and since 16 December 2026 (Three Ages v4) the grown-up's and the older man's standing and seated ones, named
`middle.stand`, `middle.seat`, `old.stand` and `old.seat` after the packs they replace: the still rest on hold lanes and the
blink every few seconds. The standing child keeps sequences A and B, which move more than his one-move compositions would.

**A still rest and its blink** (16 December 2026): a rest may be one picture (tools/widget-bake/drawn-ages/ages.json's `rests`).
Its blink is a move like any other, with one rule: it holds its first frame, the rest itself, 0.4 s (`hold` on frame 0), so the
app's 0.3 s dissolve into the move ends before the eye moves. The widget leaves that hold out (too short for hold lanes).
