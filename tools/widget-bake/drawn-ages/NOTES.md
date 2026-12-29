# The drawn ages: packs of one action drawn for one age (27-28 November 2026, Seattle)

Roger, 27 November 2026, on why these go to the main line: "我主要是想把整一套动画都推到主线上，然后合一下看看效果怎么样".

Roger, 28 November 2026 (about 00:12), on how they must be shaped:
"然后记得把动画和动作就是能分成一种组件技能包，因为之后根据不同的运动状态，可能就是需要把动作和这种年龄按小组件一样打出不同的组合，就是确保能灵活调用，然后就是不要说做了一套动作就定型了，以后都是要灵活穿插的。"

So each clip here is a **pack**: one action drawn for one age. Today's set is not final; packs are added, swapped and mixed
later. Nothing in the bake knows the actions by name.

## Three Ages v4: what is here since 16 December 2026

Roger approved the grown-up's and the older man's v4 animation on 15 December 2026, about 16:00 Seattle ("可以，放进去吧"),
after the round-2 videos (`docs/specs/ui-mocks/v4-motion-2026-12-15/` on `claude/v4-motion`; the hand-over:
[docs/handoffs/v4-integration.md](../../../docs/handoffs/v4-integration.md)). It replaces their seven November packs; the
sections below this one describe those and the child's run, which stays.

| Key | Folder | What | From `claude/v4-motion` |
| --- | --- | --- | --- |
| `ages` child.run | `child-run4-2s` | unchanged (2 s, 60 frames) | (`claude/drawn-frames-r9`, `33711174`) |
| `ages` middle.walk | `middle-walk-v4` | 30 frames, 1 s; road 13.0 px a frame (`roadPxPerFrameList`) | `27c42e6` |
| `ages` middle.run | `middle-run-v4` | 60 frames, one cycle twice in 2 s | `ffd1420` |
| `ages` old.walk | `old-walk-v4b` | 90 frames, one cycle twice in 3 s; the head step mended (round 2) | `3722692` |
| `rests` middle.stand | `rest-middle-stand` | `rest.png` and `blink/` (9 frames at 30 fps) | `3722692` |
| `rests` middle.seat | `rest-middle-seat` | `rest.png` and `blink/` (8 frames); the flat belly (平) and the feet on the ground since 17 December 2026 (`round2/ground/middle/`) | `31d082b` (`3722692` before) |
| `rests` old.stand | `rest-old-stand` | `rest.png` and `blink/` (7 frames) | `3722692` |
| `rests` old.seat | `rest-old-seat` | seat A redone on 17 December 2026 (`round2/old-seat2/`): his body on the line, his own cane flat on it in front of his feet; `rest.png` and `blink/` (7 frames; its `eyeBox` predates the 49 px move, `blink_mend.py` applies `seat2.bodyShiftPx`) | `085b8c5` (`3722692` before) |
| `transitions` middle.stop … old.rise | `trans-<age>-<action>` (8) | stop, start, sit, rise; the played frames only (`keptFrames`); app only. The grown-up's sit and rise since 17 December 2026 from `round2/ground/middle/` (the flat belly, the feet on the ground) | `3722692`, `a98e45f`, `4cac953`; `31d082b` for middle.sit and middle.rise; `085b8c5` for old.sit and old.rise (the redone seat, the quicker rhythm: 161 and 160 frames, 5.4 s and 5.3 s) |

- **`rests`** (new in `ages.json`): a still pose is one picture held, and its blink starts and ends on that picture exactly
  (Roger, 15 December 2026: no breathing loop, "这种小细节根本就不需要"). A rest is never baked as a relay loop. The app packs
  the rest as a one-frame clip and the blink as the clip its entry names (`middle.standBlink`, …), lossless, and the moves
  table plays the blink every 3 to 6 s (`tools/drawn-moves/moves.json`). The widget plays both only inside the cycles named
  `middle.stand`, `middle.seat`, `old.stand` and `old.seat` (`../drawn-cycles/cycles.json`): the rest on hold lanes, the
  blink on relay lanes. `tools/drawn-moves/moves.py`'s `rest_clips` is the one reader of `rests`.
- **The grown-up's blinks are mended** (`blink_mend.py` here, 16 December 2026): as copied, each blink frame carried another
  colour under about 5,600 semi-transparent pixels round the whole outline (up to 60 levels once premultiplied), so the
  outline would flicker at every blink. Alpha and every opaque pixel outside the eye were already the rest's, so each frame is
  now the rest with the blink's pixels only where the rest is opaque in the eye's box. `python3 -I blink_mend.py check
  rest-*` proves it for all four; the older man's painted blinks needed nothing.
- **Frames copied unchanged otherwise**: `frame-NN.png`, `rest.png` and `build.json` as on `claude/v4-motion`; only the
  pictures and per-frame records the bake and the packer read (no contact sheets, GIFs or videos: those stay on the design
  branch). The walks' `build.json` carry `roadPxPerFrameList`, which the scene Home's transitions will use.
- **Bytes (16 December 2026):** the widget's fonts are 415, **20,131,664 bytes** under the 25,000,000-byte budget (487 fonts,
  24,580,376 bytes before): the four packs 5.25 MB (the child's run 1.02, the grown-up's walk 1.09 and run 1.38, the older
  man's walk 1.75), the four cycles 0.27 MB. The app's drawn Home: 20 clips, 13.13 MB (14.2 MB before).

## What this folder holds

- `ages.json`: the manifest. One entry per pack, keyed `<age>.<action>`:
  - the age is one of `FigureAgeLevel`'s raw values (`child`, `middle` the grown-up, `old` the older man;
    `Sources/VitalsCore/FigureAgeLevel.swift`); an entry with another age is left out with a note;
  - the action is an open name: letters and digits, starting with a lower-case letter (`drawn_bake.py`'s `ACTION_FORM`), so
    the font family `LRDrawn<Age><Action>` stays alphanumeric; any other form is refused;
  - `loop`: the folder here that holds the frames. **This is the only place a loop's name is written**;
  - `fps` (30) and `seconds` (the drawn length: 1, 2 or 3 today; any length the relay plan allows, a divisor of 60 with at most
    100 lanes at 10 fps);
  - `commit`: the commit of `from` that last changed the loop there (`from` is `claude/drawn-frames-r9` since the older man's
    walk; it holds `claude/drawn-frames-gen`'s history, where the first seven were made);
  - `originPx` (optional): replaces `build.json`'s origin (see "The seats" below).
- `<loop>/frame-NN.png` and `<loop>/build.json`: the final frames, copied unchanged (never scaled or repainted) from
  `tools/widget-bake/generation/ages/out/loops/<loop>/` on `from`. 30 fps, 0.48 px a figure unit (one
  figure unit is one pixel of the illustrator's PSD, as for the child's loops in `../drawn-frames/`). `build.json` gives the
  canvas, `pxPerUnit` and `originPx` (figure space's origin, the ground point under the standing hip, in canvas pixels).
- `old-stand3b` and `old-seat3b` are the reviewed `old-stand3` and `old-seat3` with one thing mended on the generation
  branch (28 November 2026, evening): a small hole in the matte beside the ear lobe (the keyed-out earring of round 5),
  which the dithered alpha showed as a see-through dot, filled with the skin round it (`ear_dot.py`). Every changed pixel
  lies within about 11 px of the lobe; `build.json` records the fill per frame (`earDot`) and keeps the source loop's name
  (`../generation/ages/NOTES.md`, "Roger takes old-walk11-3s").
- `middle-seat-b` and `middle-stand2b` are `middle-seat` and `middle-stand2` with their scarf held still (2 December 2026;
  Roger: sitting or standing still, the scarf would not move): a zone round the scarf holds frame 0's pixels in every frame
  (the neck never moves in these loops), every other pixel byte-identical; `build.json` keeps the source loop's name and adds
  a `scarfStill` record (`../generation/ages/NOTES.md`, "The scarf held still in the still poses").
- How each loop was made, what it cost and what was reviewed: `../generation/ages/NOTES.md` and `../generation/ages/ledger.md`.

| Pack | Loop | Drawn | Commit (`from`) |
| --- | --- | --- | --- |
| child.run | child-run4-2s | 60 frames, 2 s | 33711174 |
| middle.run | middle-run2-2s | 60 frames, 2 s | 91b62f85 |
| middle.seat | middle-seat-b | 30 frames, 1 s | 2486fc9c (`middle-seat` of 4c78d5d7, the scarf held still) |
| middle.stand | middle-stand2b | 30 frames, 1 s | 2486fc9c (`middle-stand2` of 297fe26c, the scarf held still) |
| middle.walk | middle-walk2 | 30 frames, 1 s | 297fe26c |
| old.seat | old-seat3b | 60 frames, 2 s | 61205cb6 (`old-seat3` of 91b62f85, the ear's hole filled) |
| old.stand | old-stand3b | 60 frames, 2 s | 61205cb6 (`old-stand3` of 91b62f85, the ear's hole filled) |
| old.walk | old-walk11-3s | 90 frames, 3 s | 3ecfcb91 |

The child's other clips (walk, stand, standYawn, seated, seatedYawn, knees, the two sequences and the probe) stay where they
were (`../drawn-frames/`, `../drawn-sequences/`), under the table's `loops`, `sequences` and `probes`; his stand, standYawn,
seated, seatedYawn and knees have their scarf held still in place since 2 December 2026 (`../drawn-frames/NOTES-loops2.md`).

## How they are baked

`../drawn_bake.py bake ... --ages tools/widget-bake/drawn-ages`, which `bake.sh` passes with `--ages`. The prototype's whole
bake (about 4 minutes; twice, byte-identical; installed and checked):

```sh
tools/widget-bake/bake.sh --drawn tools/widget-bake/drawn-frames --sequences tools/widget-bake/drawn-sequences \
  --sequences assembled --ages tools/widget-bake/drawn-ages --install
```

- A one-second loop is baked as the child's loops are: its drawn second twice over 2 s at 10 fps, 20 relay lanes, the shared
  shutter `LRDrawnPulse2-Regular`.
- A two- or three-second clip is baked as a sequence of that period: 20 or 30 lanes at 10 fps, the shutter `LRDrawnPulse2` or
  `LRDrawnPulse3` (made by the bake when a three-second pack exists; none is installed yet).
- Every check of a loop or sequence applies: frames on one canvas with alpha and nothing cut off at the edge, the ground line
  (no frame sinks below it; frames standing higher, such as a run's flight phase, are reported), the seam, the tile's border,
  the transparency against a light and a dark sky, the dithered binary alpha, the fonts re-opened, the lanes played at 1 ms on
  time and with every timer up to a frame late, the per-clip font cap, decoded memory, and all the fonts together against
  `TOTAL_FONT_BYTES_CAP`. The drawn bake has no slip check for a planted foot (the rig bake's); the ground check is what applies.
- Fonts: `LRDrawn<Age><Action><lane>-Regular.ttf`, e.g. `LRDrawnMiddleWalk0-Regular.ttf` ... `LRDrawnMiddleWalk19-Regular.ttf`.
- The table `Widget/DrawnFigure/drawn-loops.json` (format and version 2) gains `ages[<age>][<action>]`, each entry with
  exactly the fields of a clip under `loops` or `sequences`; `seconds` is the period as it plays (2 for a one-second loop).
  Without `--ages` the table is byte for byte what it was before.
- Font order in the table's file list and both Info.plists (the `Info-Prototype.plist`s until 28 December 2026): the loops, the sequences, the probe, then the packs
  (ages in `child`, `middle`, `old` order, each age's actions sorted), then each pulse shutter once.

Baked on 28 November 2026 (Linux) with the pinned tools in bake.sh's scratch environment: Python 3.11.18, Pillow 13.0.0, numpy
2.4.6, fontTools 4.67.0, `SOURCE_DATE_EPOCH` 1793750400. (The machine's own python3 had numpy 2.5.3 and no fontTools; it did
not bake.) A second bake gave every font and the table byte-identical; the existing 313 fonts and the table's `loops`,
`sequences` and `probes` came out byte-identical to the ones installed before.

Baked again on 28 November 2026, about 22:30 Seattle, for the older man's walk and the mended stand and seat, with the same
pinned tools: every check of every clip passing; the second bake byte-identical (`compare: 484 fonts and the table, 0
differ`); installed (`0 differ`). Only the older man's fonts, the table's `ages` and the plists' font lists changed.

## Bytes (measured 28 November 2026; the grown-up's seat and stand again on 2 December 2026)

| Pack | Plays | Tile (3x) | Fonts | Per-clip cap |
| --- | --- | --- | --- | --- |
| child.run | 2 s, 20 lanes | 121 x 204 px | 1,022,624 B | 2,000,000 B |
| middle.run | 2 s, 20 lanes | 160 x 254 px | 1,468,224 B | 2,000,000 B |
| middle.seat | 2 s (1 s twice), 20 lanes | 142 x 147 px | 1,184,512 B | 2,000,000 B |
| middle.stand | 2 s (1 s twice), 20 lanes | 78 x 236 px | 1,160,608 B | 2,000,000 B |
| middle.walk | 2 s (1 s twice), 20 lanes | 128 x 238 px | 1,305,784 B | 2,000,000 B |
| old.seat | 2 s, 20 lanes | 156 x 156 px (made as high as wide) | 1,067,464 B | 2,000,000 B |
| old.stand | 2 s, 20 lanes | 83 x 196 px | 1,056,248 B | 2,000,000 B |
| old.walk | 3 s, 30 lanes | 104 x 201 px | 1,709,640 B | 3,000,000 B |

All the fonts together: **24,580,396 bytes in 487 fonts** since the idle minute's test cycle joined (2 December 2026,
`claude/idle-cycles`); 24,368,612 bytes in 484 fonts once the scarves were held still (24,432,260 before:
the child's 313 fonts, 14,447,312 bytes, plus 171 for the eight packs and the 3 s shutter `LRDrawnPulse3`, 9,984,948 bytes).
Before the older man's walk: 22,721,760 bytes in 453 fonts.

### The caps

- **Per clip** (`FONT_BYTES_CAP`, unchanged): 1.5 MB per 30 pictures stored, the rule the sequences have had since 19
  November 2026 (`check_sequence_budget`: `FONT_BYTES_CAP * picturesStored // 30`). A relay lane holds two pictures (its frame
  and the one before), so a 20-lane clip may have 2.0 MB and a 30-lane clip 3.0 MB. The "1.5 MB loop cap" the plan quoted is
  this rule at 30 pictures; the 3 s walk's 1.71 MB is under its 3.0 MB. Nothing was loosened: the age packs go
  through the same `check_sequence_budget` as the loops and sequences.
- **All the fonts together** (`TOTAL_FONT_BYTES_CAP`): raised on purpose from 16,000,000 to **25,000,000** bytes on 27
  November 2026, for Roger's request above (the whole set on the main line for a test build). Internal and Beta carry every
  font twice (the widget and the app), so about 49 MB in the bundle with the older man's walk (about 45 MB before it).
- **The fallback**, if that is too much: keep only `middle.walk` in `ages.json` (delete the other entries) and bake again:
  15,753,096 bytes in 333 fonts, under the old 16 MB.

## The seats: one ground line, and where they sit

Every pack and every child's clip comes out of the bake at one scale (`pxPerUnit` 0.157192 tile px a unit at 3x) with its
origin on the tile where its drawn origin was, and the ground check holds each clip's feet on the line through it.

The ages lane set the seats' origin x at the paint box's centre (`../generation/ages/NOTES.md`, "Placement"). Against the
child's `seated` loop, measured on frame 0 in figure units (canvas px at 0.48 a unit), relative to the origin:

| | where the seat meets the ground (by eye) | front of the boots (foremost paint near the ground) |
| --- | --- | --- |
| child, `seated` (origin x 302.87) | about -55 | +180 |
| grown-up, `middle-seat` (now `middle-seat-b`; origin x 219, build.json) | about -50 (under the coat) | +199 |
| older man, `old-seat3` (now `old-seat3b`; origin x 233, build.json) | about -130 | +119 (the stick on the ground reaches +228) |
| older man, origin x moved to 158 | about -55 | +194 |

The grown-up already sits where the child sits (his longer shins put his boots a little further forward), so his origin is
build.json's. The older man sat about 75 canvas px (about 8 pt in the widget) behind her: `ages.json` gives `old.seat` the
origin `[158.0, 386.0]` (build.json's y). The art is not touched. Line-up pictures made from the baked tiles (the fonts'
own pictures, laid with each tile's `originPx` on one ground line, on the paper `#F2EBDA` and the light sky `#DCE6EE`) were
looked at for the walks, the seats, the stands and the runs.

## To add a pack

1. Copy the final frames (`frame-NN.png`, 30 fps) and their `build.json` from the generation branch (`from`:
   `claude/drawn-frames-r9` today) into `tools/widget-bake/drawn-ages/<loop>/` (by path: `git archive
   origin/claude/drawn-frames-r9
   tools/widget-bake/generation/ages/out/loops/<loop> | tar -x --strip-components=7 -C tools/widget-bake/drawn-ages/<loop>`).
   Never merge that branch.
2. Add one line to `ages.json`: `"<age>.<action>": {"loop": "<loop>", "fps": 30, "seconds": <1, 2 or 3>, "commit":
   "<commit>"}` (an `originPx` only if the drawn one does not put the body where the child's matching clip has it).
3. Bake and install (the command above). It must end with every check passing, `compare: ... 0 differ` and `installed: ... 0
   differ`.
4. Watch the bytes: the bake prints each pack's fonts against its own cap and the total against `TOTAL_FONT_BYTES_CAP` (25 MB);
   a 2 s pack costs about 1.0-1.5 MB, a 3 s one about 1.65 MB. Raise the total cap only on purpose, with the date, the measured
   total and the reason beside it.
5. Run `tools/linux-check/python-tests.sh` (with the scratch environment's python as `PYTHON`) and
   `tools/linux-check/run.sh --filter BuildVariantGuardTests`; record the new pack in this file (the tables above and "State")
   and in `Widget/DrawnFigure/PROVENANCE.md`.
6. The Swift side: lane B documents its half in `docs/handoffs/drawn-ages.md` (one line in its plays table, or nothing if the
   action name is already in a fallback chain).

Nothing else lists the packs. The bake, its tests and the Swift guard (`Tests/VitalsCoreTests/BuildVariantGuardTests.swift`,
`drawnFigureFonts`) read the packs from the manifest and the table; the guard lists only the three ages
(`FigureAgeLevel`), so only a new age (not a new action) means updating that list there and `AGES` in `drawn_bake.py`.

To swap one loop (the older man's walk, say): copy the new loop's folder, change that entry's `loop` and `commit` in
`ages.json`, delete the old folder if nothing else names it, and bake.

## The older man's walk (added 28 November 2026, evening, Seattle)

Roger took `old-walk11-3s` at about 22:22 ("可以的看着", on the loop playing beside his stand on his review page): his head up,
looking ahead, the illustrator's own head of the older man resting on the scarf, the band under the waistcoat mended. How it
was made and reviewed: `../generation/ages/NOTES.md`, rounds 6 to 10e; `docs/progress.md` has each of Roger's verdicts.

- Copied by path from `claude/drawn-frames-r9` at `3ecfcb91` (`git archive`, as in "To add a pack"): 90 frames and
  `build.json`; one entry in `ages.json`.
- Baked: 30 lanes `LRDrawnOldWalk0` ... `LRDrawnOldWalk29` at 10 fps over 3 s, and the first 3 s shutter,
  `LRDrawnPulse3-Regular.ttf` (the em square every 3 s, 1,252 bytes); tile 104 x 201 px at 3x; 1,709,640 bytes of lane fonts
  against its 3,000,000. Every check passes. Four of the 30 baked frames stand about 1 pt above the ground line (5, 6, 20 and
  21: the far foot in its swing); the bake notes it, as it notes the runs' flight.
- The same bake took the stand and the seat from `old-stand3b` and `old-seat3b` (the ear's hole filled; "What this folder
  holds").

To swap the walk later: copy the new loop's folder, change the entry's `loop` and `commit`, delete `old-walk11-3s` if nothing
else names it, and bake (the command above).

## State

- Done (28 November 2026): the generation lane's tools, notes and ledger brought by path; the seven packs' frames copied;
  `ages.json`; `bake --ages` with every check; the table's `ages`; the total cap raised to 25 MB; `old.seat`'s origin set
  where the child sits; the fonts, table and both plists installed (453 fonts, 22.72 MB); the bake's tests (74, OK); the
  Swift font guard reads the packs from the table (`run.sh --filter BuildVariantGuardTests`: 14 tests passed on this lane's
  branch; 15 on the hand-over branch, where the Swift lane added its own guard).
- Merged (28 November 2026): this lane and the Swift lane are together on `claude/drawn-frames-handover`; the Swift side
  reads and plays `ages` (`docs/handoffs/drawn-ages.md`).
- Done (28 November 2026, evening): the older man's walk (`old-walk11-3s`, "The older man's walk" above) and the stand and
  seat with the ear's hole filled; 484 fonts, 24,432,260 bytes; the bake's tests and the Swift guard run again
  (docs/progress.md).
- Done (2 December 2026): the grown-up's seat and stand with their scarf held still (`middle-seat-b`, `middle-stand2b`, from
  `2486fc9c`), and the child's stand, standYawn, seated, seatedYawn and knees in place (`../drawn-frames/NOTES-loops2.md`);
  rebaked and installed (484 fonts, 24,368,612 bytes); the bake's seam check lets a loop that barely moves close on its own
  largest step (`drawn_bake.py`'s `STILL_MEDIAN`), since the child's stand no longer moves enough for the ratio to its median.
- In progress: nothing.
- Next: the Mac round and Roger's phone (`docs/handoffs/drawn-ages.md`).
