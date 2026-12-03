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

## Adding a pack

1. Draw it so that it starts and ends at its age's rest (the rest clip's first frame, to a pixel or two: overlay the two at
   their ground points), and pack its frames as a clip (docs/handoffs/drawn-home.md, "Adding a clip"). A pack can also be part
   of a clip that is already packed: name its first and last frame.
2. Add it under `moves`, and take its name out of `planned` (or add the name to the compositions that should play it).
3. `python3 tools/drawn-home/pack.py moves` writes the table into the app's frames' table (no frame is encoded again);
   `python3 tools/drawn-home/pack.py check` and `python3 -I tools/drawn-home/tests/test_pack.py` check it.
4. Commit `moves.json` and `App/DrawnHome/drawn-home.json` together. `SceneMovesTests.repositoryMoves` fails when the two differ.

The app plays it in every composition that names it (`SceneFrameTable.idleCell(_:age:)`, `SceneIdleTimeline`); nothing in Swift
changes. A composition plays its moves once its rest and at least one move are drawn; with three or four drawn moves a cell
moves every few seconds. The numbers (weights, waits, cooldowns) are a first guess to tune on the phone: change them here, run
step 3, and look.

## Rules the table keeps

- Only moves the body's state explains (Roger's action pruning of 14 November 2026): a yawn says tired, so a fine composition
  has none; a stretch says rested.
- When the body is still, so is the scarf: a pack whose scarf swings while the body stands still is not one.
- Never the same move twice in a row while another is ready; a glance never opens with the move the glance before opened with.
