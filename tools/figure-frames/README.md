# The figure as drawn frames: tools (D-UI-21)

Tools for the prototype of D-UI-21 (`docs/specs/ui-design-decisions.md`): the rig directs and blocks an action, an image and
video model repaints the figure as whole drawings in the illustrator's style, a frame player shows them. The kit and the
ingest are not used by the app; the packer (`pack/`, below) writes the bank the app draws behind its beta switch.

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

## Ingest, rulers and the comparison page (`ingest/`)

What happens after a generated video or image exists: it is cut out, placed on the blocking's framing, measured against
the blocking, and shown beside the rig's own version at the phone's scale. Python with Pillow and NumPy only (run with
`python3 -I`), ffmpeg by subprocess, plain HTML/CSS/JS; no network; every output is deterministic (run twice, same bytes).

| File | What |
|---|---|
| `ingest.py` | A video (sampled by time at 12 fps) or a folder of stills of one clip (`down`, `rest`, `up`) becomes `frames/NNNN.png` (RGBA, one fixed cell), `atlas-0.png` and `clip.json`. Mattes, registers (one scale and one move for the whole clip), crops. Never repaints a pixel. |
| `matte.py` | The matte: white (border-connected background, soft shadow under the feet, ground line, enclosed holes) or a blue or green key (the key colour sampled from the frame's border; the region by chromaticity distance, alpha by colour difference; edge pixels keep their brightness and take the hue of the nearest opaque pixels; a painted cast on the rim taken out; despill); soft edges, colours unmixed from the background, stray pieces (a watermark) dropped. |
| `rulers.py` | Per frame against the blocking at the same time: pose (silhouette IoU, the largest disagreement and where), palette (garment colours, CIEDE2000), drift (face), size wobble, ground contact, edges; `rulers.json` and a contact sheet with the worst frames marked. |
| `rig.py` | The rig's side, drawn by the repository's own renderer from an app-probe export: the page's backdrop, rig frames and shadow (`page`); a stand-in blocking kit in the kit's contract (`kit`). |
| `build_page.py` | Writes the page's data and images into `docs/specs/ui-mocks/figure-frames/` (the page itself, `index.html`, is hand-written). |
| `make_video.py` | The page's comparison as an mp4 (30 fps; 骨架版 / 逐帧版). |
| `standin.py` | STAND-IN material, labelled "占位：还不是 AI 画的": a "generated" video made from the rig's own figure (paper grain, soft shadow, watermark, 6 % larger, shifted, 1 px jitter), a faulty one for the rulers, and the matte's hard cases with their truth. |
| `matte_cases.py` | The matte measured on the hard cases. |
| `look.py` | A matte close up: crops at 4x over a dark and a light background. |
| `keys_clip.py` | Key drawings played pose to pose: each generated key still ingested and measured on its own at its time in the export (kit `keys.json`), held until the next key's time (nothing blended or drawn in between; a key without a usable drawing is skipped), with the jumps in head size and foot position between neighbours, and each drawing beside its mannequin pose for looking at large. |
| `selftest.py` | Stand-in kit, stand-in video, ingest and rulers twice; asserts sanity and identical outputs. |

### Commands

```sh
S=/path/to/work                                   # anything outside the repository
# the rig's export (the first build of the probe takes minutes)
tools/figure-rig/app-probe/run.sh export-home $S/sit.json walking:3,resting:12,walking:8 --slope flat --fps 30
KIT=$FRAMES_KIT_DIR                               # the kit: tools/figure-frames/kit/make_kit.py --out $KIT

# one generated clip in (repeat per clip: down, rest, up; --background blue for the operator's blue, green for a green
# screen, white for paper; --stills DIR for stills)
python3 -I tools/figure-frames/ingest/ingest.py --kit $KIT --clip down --video GEN-down.mp4 --background blue --out $S/clips/down
python3 -I tools/figure-frames/ingest/rulers.py $S/clips/down --kit $KIT --sheet

# the page and the video
python3 -I tools/figure-frames/ingest/rig.py page $S/sit.json $S/page-rig
python3 -I tools/figure-frames/ingest/build_page.py --rig $S/page-rig \
    --clip $S/clips/down --clip $S/clips/rest --clip $S/clips/up [--turnaround G1.png]
python3 -I tools/figure-frames/ingest/make_video.py $S/compare.mp4 [--close]

# key stills only (no video): KEYS holds KNN-<name>.jpeg; the page then plays them pose to pose
python3 -I tools/figure-frames/ingest/keys_clip.py --kit $KIT --keys KEYS --out $S/keys
python3 -I tools/figure-frames/ingest/build_page.py --rig $S/page-rig --keys $S/keys

python3 -I tools/figure-frames/ingest/selftest.py [--poses $S/sit.json]     # about 5 minutes
```

`ingest.py` options worth knowing: `--start S` skips the first S seconds of the source; `--source-start S` names the
export second the source's frame 0 shows (default: the kit's start of the clip, i.e. a generation that follows the
blocking video from its start); `--offset S` shifts the comparison when the rulers report a better offset;
`--scale-from OTHER/clip.json` reuses another clip's scale (same framing in the source); `--feather`, `--grow` (px) tune the
matte's edge; `--key R,G,B` fixes a blue or green key instead of sampling it from each frame's border. The list
"看得出是生成的地方" on the page is `docs/specs/ui-mocks/figure-frames/notes.json` (`items`, plain strings); edit it and run
`build_page.py` again.

Key stills are separate generations, each drawn at its own size in its frame: ingest each on its own (a folder holding just
that file) with `--source-start` set to the key's time in the export (`keys.json` of the kit), so each gets its own scale.

### Registration: what is assumed

- **Scale, one factor per clip.** From frames that stand (within 3 % of the clip's tallest): their median height against
  the blocking's standing height, measured the same way (top of the hair to the lowest point). A clip with fewer
  than 3 standing frames (the rest, or a single still: "matched heights") is scaled so that its median height matches the
  blocking's at the same times; a pose that is lower or taller than the blocking's is then partly scaled away, so its pose
  overlap is optimistic and its height ratio says nothing. Never per
  frame: the figure would breathe in size.
- **Ground:** the lowest point of those frames onto the blocking's.
- **x:** the middle of the lowest band (6 % of the standing height): the planted feet while standing, seat and feet while
  seated. The hips cannot be seen in a silhouette; a seated figure's feet move, so the rest uses its whole contact band.
- **One move per clip.** A model's camera wobble is not removed; the rulers show it (contact, pose).
- **The cell** is the same for every clip: the hips' x ± 0.5 standing heights, 1.15 above the ground line to 0.1 below,
  at 2 px per point where the standing child is 196 pt tall (Home's size). Its anchor (the ground point under the hips)
  goes on Home's ground point.
- **Time:** frame k of a clip shows the export second `source start + k / 12`; the rulers compare it with the kit's
  12 fps frame of that second and report whether another offset fits clearly better.

### The rulers' thresholds (PROVISIONAL)

Set on 16 November 2026 from the stand-in and deliberate faults (`standin.py --bad`); to be set again on real generated
frames. Measured on the kit lane's kit (`kit-child-sit`):

| Ruler | Stand-in down / rest / up | Faulty frames | Threshold |
|---|---|---|---|
| Pose IoU | median 0.98 / 0.98 / 0.98, worst 0.89 / 0.97 / 0.97 (24 fps against 12 fps sampling of fast motion) | shifted 4 %: 0.56 | below 0.85 |
| Colour (CIEDE2000 vs blocking) | median about 1.0, worst 2.5 | coat greener and paler: 15.3 (the coat's pixels also leave the coat's colour) | above 6, or a garment's share under 40 % of the blocking's |
| Drift (face deviation jump, 0-255) | median 0.5-1.3, worst 5.6 | shifted: 47; blurred: 15 | above 6 |
| Size wobble (frame to frame) | 0.03-0.09 % | blurred: 6.5 % | above 3 % |
| Contact (pt, vs the blocking's) | median 0, worst 1.0 | shifted: 8 pt | above 2 pt |
| Edge width (px) | about 1.5 (blue stand-in video: 2.3) | blurred: 2.7 | above 2.0; on a blue or green key above 2.4 |

### The matte's known limits

Measured by `matte_cases.py` on `standin.py hard` (1080 px frames, the figure about 740 px tall):

| Case | IoU with the truth | What happens |
|---|---|---|
| Seated, 30 % shadow under seat and feet | 0.993 | Shadow cut; a faint grey rim of 1-2 px can stay where the shadow meets the shoe. |
| Dark (42 %) shadow running under grey shoes | 0.989 | Shoes kept whole; about 1 % of the figure's area of shadow stays as a rim round the shoes (the shadow's own edge next to ink is not smooth enough to be recognised). |
| Green (#00B140), green shadow, 25 % spill on the edge | 0.991 | Clean; the rim within CIEDE2000 1.8 (median) of the drawing. Enclosed key between the limbs is background. |
| Skin 60 % paler, the outline kept | 0.971 | Skin enclosed by a closed outline stays; where the painted outline has gaps (the hands), the white flood runs in and a pale hand is lost (88 % of the skin kept). Closing outline gaps was tried and made the shadow cases worse; not adopted. |
| Skin 85 % paler, the outline paled too | 0.768 | Fails: the face and hands go with the background. A model that drops the outline on pale skin needs a blue or green background. |
| Blue (#1040FF, faint texture), blue shadow, 25 % spill on the edge | 0.993 | Clean: the outer 2 px within CIEDE2000 1.5 (median) of the drawing, no shift toward blue (Lab b +0.7). |
| Blue, and a 30 % blue cast painted on the opaque outer 2 px | 0.992 | Mostly taken out: the coat's rim CIEDE2000 2.9 from the drawing (4.3 with the cast left in), still a little bluer (Lab b -4.7). |
| Blue, skin 60 % paler | 0.993 | Fine on blue: 99 % of the skin kept (88 % on white). |
| Blue, a dark blue shadow under the grey shoes | 0.993 | Shadow keyed with the background (it is the key's colour, darker); 96 % of the shoes kept. |

Also: an enclosed white region counts as a hole (background) only when it is at least 0.2 % of the figure's area and its
mean colour is the paper's (CIEDE2000 under 2); a large pure-white highlight inside the figure could be cut, a small paper
gap between the limbs stays white. A ground line touching the soles leaves a sliver under the shoe.

**On the first real generations (16 November 2026; Seedream key stills, 2048 x 2048 JPEG on blue, the figure about
780 px tall):** the first blue key (chromaticity distance with a projected alpha, as for white) left a dark teal rim of
3-4 px round the outline (the model's soft edge and the JPEG's ringing are dark mixes of ink and blue, too far from the key
in chromaticity and wider than the 2 px band) and kept a pocket of blue between the hair and the scarf. Since then a key's
alpha is the colour difference (blue above red and green, against the background's own), which is right for dark mixes and
enclosed pockets, and an edge pixel keeps the brightness it unmixes to with the hue of the nearest opaque pixel (never
brighter than it), which takes out the teal and lilac tints. Seen at 4x on dark and light (`look.py`): the face, the hands,
the scarf's tail, the coat's back and the shoes are clean; a few single pinkish pixels can stay where skin or scarf meets the
key.

## The app's bank (`pack/`)

`pack/pack_bank.py` packs ingested drawings into the bank SceneRendering draws on Home behind the beta switch "Drawn figure
(beta)" (SceneRendering 3.23.0; [the app handoff](../../docs/plans/2026-11-16-figure-drawn-frames-app-handoff.md)):
`Sources/SceneRendering/Resources/DrawnFrames/reference/drawn-reference.json` (format `longroad-drawn-frames`, version 1; FigureRig's
`FigureFrameBank` reads it and holds its rules) and one lossless WebP with alpha per distinct drawing, each cropped to its box in
the ingest's cell. Python with Pillow and NumPy only, deterministic.

```sh
KIT=$FRAMES_KIT_DIR
python3 -I tools/figure-frames/pack/pack_bank.py --kit $KIT --keys $S/keys            # the key drawings, pose to pose
python3 -I tools/figure-frames/pack/pack_bank.py --kit $KIT --keys $S/keys \
    --clip down=$S/clips/down --clip rest=$S/clips/rest --clip up=$S/clips/up            # in-betweens replace the keys' clips
python3 -I tools/figure-frames/pack/pack_bank.py --kit $KIT --keys $S/keys --check    # rebuild elsewhere, compare bytes
python3 -I tools/figure-frames/pack/pack_bank.py --kit $KIT --keys $S/keys --measure  # PNG and WebP sizes, nothing written
```

- A bank clip stands for one of the ground seat's rig clips (`down` for `sit_ground_down`, `rest` for the held `sit_ground_idle`,
  `up` for `sit_ground_up`) over its own time; the kit's `moments` turn the export's seconds into each clip's own. The app shows
  a drawing while its rig clip is on top of the stage's body track (FigureRig's `FigureFrameSchedule`, `FigureFramePlayhead`).
- Keys play pose to pose: each from its time until the next; a clip opens with the key held as it starts; the rest is the keys
  timed inside it. A key after its clip's end, or without a drawing, is left out and listed under `source.skipped`.
- Ingested clips play at their own rate, which must divide 30 (ingest the lowering and the rise with `--fps 15`, the rest with
  `--fps 10`; the ingest's default 12 is refused). The lowering and the rise are laid on their rig clip from its first frame;
  the rest is one loop.
- Resolution: the cell's pixels per figure unit (0.3356 at the ingest's 2 px a point), brought down to 450 px for the child
  (sharp at @3x for a 150 pt figure) when an ingest is finer; never up. `--format png` or `--quality Q` (lossy WebP) change the
  encoding; on the nine keys of 16 November 2026 lossless WebP is 387 KB, PNG 544 KB, WebP q95 156 KB.
