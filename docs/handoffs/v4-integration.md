# Three Ages v4 in the app and the widget (hand-over, 16 December 2026)

> Written on 16 December 2026 (Seattle) on `claude/v4-integration`, cut from the work branch `claude/sleepy-meitner-fcf9up` at
> `8f60e44a`. A hand-over branch like `claude/drawn-frames-handover` of 28 November 2026 ([drawn-ages.md](drawn-ages.md)):
> everything installed and checked as far as Linux allows, for one Mac round and a merge that belong to the session that
> owns the drawn Home, the widget and the test builds.

**Why.** Roger set Three Ages v4 as the character baseline on 14 December 2026 ("v4是对的，final那个已经过时了"). On 15
December 2026, about 16:00 Seattle, after the round-2 videos (`docs/specs/ui-mocks/v4-motion-2026-12-15/` on
`claude/v4-motion`), he was asked "这一版能交给主线放进 App 吗？" and answered "可以，放进去吧" (yes, put it in). His standing
rules for this animation are in [working-with-roger.md](../working-with-roger.md) (10 to 15 December 2026): videos approved
before code; v4, the older man at 96 %, seat A; still rests with a blink, no breathing loop; transitions with intention,
never a cut or a fade.

## Phase 1: the drawings, through the existing pipelines (no Swift change outside the tests)

### What changed

- **The sources** (`tools/widget-bake/drawn-ages/`, its [NOTES.md](../../tools/widget-bake/drawn-ages/NOTES.md), "Three Ages
  v4"): the grown-up's walk and run and the older man's walk (`old-walk-v4b`, the head step mended) replace their November
  packs; the stand and seat of both are now **rests**, one still picture each with its blink (`ages.json`'s new `rests`). The
  child's run is unchanged. The seven November folders are gone from the tree (in git history and on `claude/drawn-frames-r9`).
- **The grown-up's two blinks were mended** (`drawn-ages/blink_mend.py`): as delivered, each blink frame also changed the
  colour of about 5,600 semi-transparent outline pixels (up to 60 levels premultiplied), which would have flickered the whole
  outline at every blink. Now only the eye's opaque pixels differ from the rest. The older man's blinks were already clean.
- **The app's drawn Home** (`App/DrawnHome/`, `tools/drawn-home/pack.py`): 20 clips, 13.13 MB (16 clips, 14.2 MB before).
  - `middle.walk`, `middle.run`, `old.walk` at 15 fps as before (every second drawn frame).
  - `middle.stand`, `middle.seat`, `old.stand`, `old.seat`: one frame each.
  - `middle.standBlink`, `middle.seatBlink`, `old.standBlink`, `old.seatBlink`: every second drawn frame and always the
    last, so each ends on its rest (5, 5, 4 and 4 frames, 0.27 to 0.33 s).
  - The rests and blinks are **lossless WebP**. Lossy, each frame carries its own noise: a blink frame decoded a level or two
    off the rest over the whole body (hundreds of pixels more than 8 levels off), so the still figure would shimmer at every
    blink. Lossless, every pixel but the eye's decodes identically (`test_pack.py`'s `RestTests` check it on the decoded
    files).
  - A blink meets the ground as its rest does: the same size, origin and ground (`seatBlink` turns with the slope as `seat`).
- **The moves** (`tools/drawn-moves/moves.json`): four drawn moves, `middle.blink`, `middle.seatBlink`, `old.blink`,
  `old.seatBlink`. Every idle composition of the grown-up and the older man (standing, standing tired, recovering, seated,
  seated tired) now names its blink, beside the planned moves, which keep their names and stay planned.
  - A blink move first holds the rest 0.4 s (its `hold` on frame 0). A move dissolves in from the rest over 0.3 s
    (`SceneFramePlayhead.dissolve`); without the lead-in the closed lid would be half transparent. With it the dissolve ends
    between two identical pictures, and the blink itself plays at full strength.
  - `every` is 2.2 to 5.2 s in those ten compositions, so a lid falls every 2.9 to 5.9 s, irregularly (Roger's 3 to 6 s);
    `cooldown` 1 to 2 s is below it. Tune `every` again when a second move of theirs is drawn.
  - **Recovering** is included although the brief named standing and seated: recovering on foot rests on the stand, and
    without a drawn move it would play the still stand frozen. A blink fits any state (the table's rule: only moves the
    body's state explains; a blink says nothing about it). The tired forms are included for the same reason.
- **The widget** (`Widget/DrawnFigure/`, `tools/widget-bake/drawn-cycles/cycles.json`): **415 fonts, 20,131,664 bytes**
  against the 25,000,000-byte budget (487 fonts, 24,580,376 bytes before; 4.87 MB now free).
  - Packs `middle.walk` (1.09 MB), `middle.run` (1.38 MB) and `old.walk` (1.75 MB) are the v4 frames; `child.run` unchanged.
  - The stand and seat are **cycles**, no longer 2 s relay loops: `middle.stand` (30 s), `middle.seat` (60 s),
    `old.stand` (20 s), `old.seat` (60 s), each composed from its fine composition. The rest is on hold lanes and the blink
    on relay lanes, 54 to 93 KB each. They are named after the packs they replace, so `DrawnFigurePlays` finds them for every
    state that played those packs (standing, standing tired and recovering on foot; seated and seated tired): it looks for a
    cycle before a pack under one name, and no pack of those names exists any more. No WidgetCore change.
  - At 10 fps a blink is three frames and the closed lid shows for one or two. The lead-in hold is too short for hold lanes
    and is not played, as the bake's rule says.
- **Tests changed** (Swift, tests only): `SceneFrameReelsTests.repositoryTable` (20 clips; the rests one frame, each blink
  with its rest's size, origin and ground), `SceneFrameGroundTests.repositoryGrounds` (20 clips; `seatBlink` turns),
  `SceneMovesTests.repositoryCells` (the grown-up and the older man rest and blink in every idle state; twelve blinks in a
  row each led in by the rest and 2.9 to 6.0 s apart). Python: `test_pack.py` (`RestTests`).
- **Versions:** none moved. Data only, as for the scarf of 2 December 2026: no engine, SceneRendering or stored-data version
  changes; replay numbers do not move. CHANGELOG says "Changed outputs: None".

### Checked on Linux (16 December 2026)

- `python3 tools/drawn-home/pack.py check`: 20 clips, 13.13 MB, clean. `test_pack.py`: 26 tests OK. The moves' tests: 5 OK.
  `blink_mend.py check rest-*`: only the eye changes, all four.
- The widget's bake, with `bake.sh`'s header command (with `--cycles`): every check of every pack and cycle passes, the second
  bake byte-identical (`compare: 415 fonts and the table, 0 differ`), installed and `installed: 0 differ`; the bake's tests
  after the install: 98, 6 skipped, OK.
- `tools/linux-check/run.sh --filter "WidgetCoreTests|SceneRenderingTests|VitalsCoreTests"`: 457 tests in 74 suites passed
  (the bundled packs and cycles, the repository's table, grounds and cells among them), the Python suites and the slow
  type-check guard clean. It needs the pinned Pillow 12.3.0 and numpy 2.5.3 first on PATH (`build_figure_parts --check`
  differs under Pillow 13).
- `tools/linux-check/app-typecheck/run-all.sh`: status 0. The app and the widget in all four configurations, the package's
  tests and the SIL pass 0 errors and 0 warnings; the UI tests only the six known Linux-only errors the script allows
  (`NSPredicate(format:)`, `CVarArg`, `executionTimeAllowance`); no slow type-check.

### What only the Mac and the phone can check

- **The Mac round** (CLAUDE.md, "Build and validation"; the full close-out with UI tests and the slow suite, on this branch):
  the app and widget build with zero warnings, the release harness (Release carries none of `App/DrawnHome` or the fonts;
  Internal and Beta register all 415 fonts), the UI tests' frozen figure (`-DVFigureAt`) on the new frames, and the Mac-only
  suites (`DrawnFigureAgesSceneTests`, `DrawnFigurePrototypeSceneTests`, `BuildVariantGuardTests`).
- **The widget simulator check** (`tools/widget-sim-check.sh`, widget-animation.md, "Checks") on a grown-up's and an older
  man's standing day, if the round can set one; otherwise by eye on the phone.
- **On the phone (Beta)** — what a tester sees:
  - The grown-up and the older man look like the v4 sheet: the lemon trench coat, the yellow vest and the round glasses. The
    older man is a little shorter than the grown-up.
  - Standing or seated, each holds one still picture and blinks every 3 to 6 s, irregularly; nothing else moves. Tired and
    recovering look the same, for now.
  - The older man sits on the ground with the cane lying straight in front of his feet.
  - Walking and running use the new loops. The older man walks when he runs, as before.
  - On a slope, the rests and blinks stand as before (one picture, so the blink cannot shift the feet), and the walks lean
    into the slope.
  - The widget: standing or seated, the figure blinks every few seconds; walking and running as on Home.
  - **Until Phase 2:** a change of posture (walking to standing, standing to seated) still dissolves over 0.3 s.
- **Memory:** a decoded rest is one frame, so the idle grown-up and older man hold less in memory than the loops did. Xcode's
  gauge with the scene Home open is the measure.

### Conflicts to expect

`claude/relaxed-curie-o7ykir` (the cleanup lane from the same `8f60e44a`) rewrites `docs/progress.md` (the two weeks' entries
move to `docs/history/`), edits `CHANGELOG.md`, `docs/working-with-roger.md`, `docs/handoffs/drawn-ages.md`,
`docs/handoffs/widget-animation.md`, `Widget/DrawnFigure/PROVENANCE.md` (one path), `tools/widget-bake/drawn-ages/NOTES.md`
(the bake command, lines 54–66) and the docstring of `tools/drawn-home/pack.py`. Each overlap is in text: keep both sides,
with this branch's entries on top. No code or data file of this branch is touched by that lane.

## Phase 2: transitions on the scene Home

Not started; it follows once Phase 1's checks pass (this file gets its section then).
