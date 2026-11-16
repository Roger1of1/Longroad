# The figure as drawn frames: tools (D-UI-21)

Tools for the prototype of D-UI-21 (`docs/specs/ui-design-decisions.md`): the rig directs and blocks an action, an image and
video model repaints the figure as whole drawings in the illustrator's style, a frame player shows them. Nothing here is
used by the app.

## The generation kit (`kit/`)

`kit/make_kit.py` builds everything the model is given for the prototype's one action (the child sits down on the ground,
rests and rises; flat ground, side view facing right), from the illustrator's originals and Release's own poses. Python with
Pillow and NumPy, ffmpeg by subprocess, no network. One command, deterministic:

```sh
python3 -I tools/figure-frames/kit/make_kit.py --out KIT_DIR            # build (runs the app probe's export-home itself)
python3 -I tools/figure-frames/kit/make_kit.py --out KIT_DIR --check    # rebuild in a temporary directory, compare hashes
```

`--export FILE` builds from an existing `export-home` JSON instead of running the probe (the probe's first build takes
minutes; `--probe-dir` sets its FIGURE_PROBE_DIR, default `KIT_DIR/../probe`). `--jobs N` draws frames in N processes; the
output does not depend on it. The kit is not committed; it is rebuilt by the tool. Its default place is `$FRAMES_KIT_DIR`, else
`$TMPDIR/longroad-frames-kit/kit-child-sit`.

**What is in it**

| File | What |
|---|---|
| `character-sheet.png`, `character-sheet-info.json` | The child exactly as she painted it: her 20 parts from `examples/character-parts-lab/art/original/` at their boxes in `art/parts.json`, in her layer order, untouched, over white; 2048 x 2048, the figure 1402 px tall (her PSD x 1.2), centred. Her drawn pose is mid-stride, side view facing right. Nothing of ours (no repairs, no ground line). The info gives the canvas, the figure's box and height, and the ground line (her lowest ink). |
| `colour/key-NN-NAME.png`, `mannequin/key-NN-NAME.png`, `keys.json` | Ten key poses of the action (stand, look down, hips back, crouch, land, seat, press, hips up, nearly up, standing), found in the export by rules (`moments()`), never mid-blink; `keys.json` gives each one's time in the export, its frame and one line on what the body does. Colour: the figure as Home draws it (`figure_parts.draw_pose`, the app's own part images, no scene light). Mannequin: the same pose as flat shapes from each part's alpha: body and head mid grey, far arm and leg dark grey, near arm and leg light grey, the scarf a pinkish grey, a black dot for the eye. |
| `videos/blocking-{down,up,rest}-{colour,mannequin}.mp4` | H.264, yuv420p, 24 fps, sampled from the 30 fps export by nearest time. Down: from the stand to one second into the settled seat (5 s at most, as the plan's V1 asks); up: one second before the rise to standing balanced; rest: 4 s of the settled seat before the seat's deep breath. |
| `videos/blocking-all.mp4` | The whole export (walk, stop, sit, rest, rise, walk) with both variants side by side and the time and clip written on it: for people, not for the model. |
| `frames-12/{down,up,rest}/NNNN.png`, `frames-12/{down,up,rest}-mannequin/NNNN.png`, `frames-12/timing.json` | The same spans at 12 fps as PNGs, for the rulers that compare generated frames with the blocking; `timing.json` gives each frame's time, its export frame, the posture and the clips playing. |
| `run-sheet.md`, `run-sheet.zh.md` | The lead's generations (G0, G1, stage 1 per key, V1 to V4, the background test) as steps for someone new to the project: mode, references in order by file name, the prompt in full, settings, the output's file name, fields for model, credits, seed and verdict. The Chinese sheet keeps the prompts in English. |
| `contact.jpg` | One sheet: the character sheet, the keys in both variants, six frames of each video. |
| `kit.json` | The framing, the export's command, script and slope, the moments found, the git commit, every file's SHA-256 (what `--check` compares). |
| `source/export-home.json` | The export the kit was built from (`tools/figure-rig/app-probe/run.sh export-home OUT walking:3,resting:12,walking:8 --slope flat --fps 30`). |

**The framing** (the same for every key, video frame and 12 fps frame; `kit.json` → `framing`): a 1536 x 1536 canvas, pure
white; 0.72 px per figure unit (one pixel of her PSD), so the standing child is about 900 px tall; figure space's origin (the
ground point under the standing hip) at x = 784, y = 1210; the ground a 3 px line #969696 centred on y = 1210. A figure-space
point (x, y) lands at (784 + 0.72 x, 1210 + 0.72 y). There is no travel to remove: the export's poses are in figure space,
which travels with the hip, and Home scrolls the world instead; pinned, the figure stays put and its feet slide under it while
it walks (the walk only appears in `blocking-all.mp4`). The colour variant is drawn from the app's part images, which are
0.375 of the PSD's resolution, so it is softer than the character sheet at this size.

**Determinism:** every file is a function of the export, the repository's art and the tool; PNGs are written by Pillow and
the videos by libx264 with one thread and bit-exact flags, so a different Pillow or ffmpeg version can change the hashes.
`--check` re-runs the export too, so it also tests that the probe's export is reproducible.
