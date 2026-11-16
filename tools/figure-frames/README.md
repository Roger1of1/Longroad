# The figure as drawn frames: tools (D-UI-21)

Tools for the prototype of D-UI-21 (`docs/specs/ui-design-decisions.md`). Nothing here is used by the app.

## Ingest, rulers and the comparison page (`ingest/`)

What happens after a generated video or image exists: it is cut out, placed on the blocking's framing, measured against
the blocking, and shown beside the rig's own version at the phone's scale. Python with Pillow and NumPy only (run with
`python3 -I`), ffmpeg by subprocess, plain HTML/CSS/JS; no network; every output is deterministic (run twice, same bytes).

| File | What |
|---|---|
| `ingest.py` | A video (sampled by time at 12 fps) or a folder of stills of one clip (`down`, `rest`, `up`) becomes `frames/NNNN.png` (RGBA, one fixed cell), `atlas-0.png` and `clip.json`. Mattes, registers (one scale and one move for the whole clip), crops. Never repaints a pixel. |
| `matte.py` | The matte: white (border-connected background, soft shadow under the feet, ground line, enclosed holes) or a blue or green key (the key colour sampled from the frame's border, chromaticity distance, a painted cast on the rim taken out, despill); soft edges, colours unmixed from the background, stray pieces (a watermark) dropped. |
| `rulers.py` | Per frame against the blocking at the same time: pose (silhouette IoU, the largest disagreement and where), palette (garment colours, CIEDE2000), drift (face), size wobble, ground contact, edges; `rulers.json` and a contact sheet with the worst frames marked. |
| `rig.py` | The rig's side, drawn by the repository's own renderer from an app-probe export: the page's backdrop, rig frames and shadow (`page`); a stand-in blocking kit in the kit's contract (`kit`). |
| `build_page.py` | Writes the page's data and images into `docs/specs/ui-mocks/figure-frames/` (the page itself, `index.html`, is hand-written). |
| `make_video.py` | The page's comparison as an mp4 (30 fps; 骨架版 / 逐帧版). |
| `standin.py` | STAND-IN material, labelled "占位：还不是 AI 画的": a "generated" video made from the rig's own figure (paper grain, soft shadow, watermark, 6 % larger, shifted, 1 px jitter), a faulty one for the rulers, and the matte's hard cases with their truth. |
| `matte_cases.py` | The matte measured on the hard cases. |
| `look.py` | A matte close up: crops at 4x over a dark and a light background. |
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

python3 -I tools/figure-frames/ingest/selftest.py [--poses $S/sit.json]     # about 5 minutes
```

`ingest.py` options worth knowing: `--start S` skips the first S seconds of the source; `--source-start S` names the
export second the source's frame 0 shows (default: the kit's start of the clip, i.e. a generation that follows the
blocking video from its start); `--offset S` shifts the comparison when the rulers report a better offset;
`--scale-from OTHER/clip.json` reuses another clip's scale (same framing in the source); `--feather`, `--grow` (px) tune the
matte's edge; `--key R,G,B` fixes a blue or green key instead of sampling it from each frame's border. The list "看得出是生成的地方" on the page is `docs/specs/ui-mocks/figure-frames/notes.json` (`items`, plain
strings); edit it and run `build_page.py` again.

### Registration: what is assumed

- **Scale, one factor per clip.** From frames that stand (within 3 % of the clip's tallest): their median height against
  the blocking's standing height, measured the same way (top of the hair to the lowest point). A clip with no standing
  frame (the rest) is scaled so that its median seated height matches the blocking's at the same times; a seated pose that
  is lower or taller than the blocking's is then partly scaled away, so the rest's pose overlap is optimistic. Never per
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
| Green (#00B140), green shadow, 25 % spill on the edge | 0.988 | Clean; no green left on the edge. Green holes between the limbs are always background. |
| Skin 60 % paler, the outline kept | 0.971 | Skin enclosed by a closed outline stays; where the painted outline has gaps (the hands), the white flood runs in and a pale hand is lost (88 % of the skin kept). Closing outline gaps was tried and made the shadow cases worse; not adopted. |
| Skin 85 % paler, the outline paled too | 0.768 | Fails: the face and hands go with the background. A model that drops the outline on pale skin needs a blue or green background. |
| Blue (#1040FF, faint texture), blue shadow, 25 % spill on the edge | 0.990 | Clean: no blue on the rim. The rim comes out slightly warmer than drawn (Lab b +8 on average, CIEDE2000 median 5 on the outer 2 px; the coat's rim 1.3): unmixing a dark outline pixel from blue overshoots a little toward yellow. |
| Blue, and a 30 % blue cast painted on the opaque outer 2 px | 0.990 | The cast is taken out of the coat's rim (CIEDE2000 4.3 without the fix, 2.1 with it; Lab b from 11 bluer to 1 warmer). Single outline pixels mixed with the cast can stay as faint lilac dots at 4x. |
| Blue, skin 60 % paler | 0.990 | Fine on blue: 98 % of the skin kept (88 % on white). |
| Blue, a dark blue shadow under the grey shoes | 0.989 | Shadow keyed with the background (it is the key's colour, darker); 97 % of the shoes kept. |

Also: an enclosed white region counts as a hole (background) only when it is at least 0.2 % of the figure's area and its
mean colour is the paper's (CIEDE2000 under 2); a large pure-white highlight inside the figure could be cut, a small paper
gap between the limbs stays white. A ground line touching the soles leaves a sliver under the shoe. The matte has not met
a real generated frame yet.
