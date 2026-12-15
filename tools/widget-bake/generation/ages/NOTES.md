# Ages lane: the grown-up's and the older man's drawn loops, and the run (26-27 November 2026, Seattle)

> Today (14 December 2026): the lane's output, `tools/widget-bake/drawn-ages/` (its `NOTES.md` lists the clips chosen), is in
> the work branch and ships in the Internal and Beta builds (the widget's fonts in `Widget/DrawnFigure/`, the scene Home's frames
> through `tools/drawn-home/pack.py`). The notes below are the record of the lane's work from 26 November 2026 on, kept as written,
> including the next paragraph about what was then not for the work branch.

> **Not for the work branch as it stands.** `out/` (about 120 MB of clips, inputs, mattes and frame sequences) is the durable
> copy of everything paid for, kept on `claude/drawn-frames-gen` only. Nothing of `out/clips/`, `out/prep/` or of a rejected
> loop goes to the work branch; what goes there later is the chosen loops' frames, after the lead's review and Roger's yes.
> Batch 1 and round 2 were made on the night of 26 November 2026 (Seattle; 27 November in UTC, the ledger's dates); round 3
> early on 27 November.

Roger's go, in the operator session on the evening of 26 November 2026 (Seattle): "我现在账户里还有40多块钱，你可以花", quality
first, save where possible; and the same evening: the older bodies' walks and the run need the details of real movement.
Spent: **$8.18 of the $40 cap** in round 1, $11.65 with round 2 (below) (`out/ledger.md`, estimates from the model pages; 13 generations, all succeeded).

Method: the November child's (`../loops/NOTES.md`, `../loops2/NOTES.md`), with new first frames, since the illustrator painted
these two bodies as parts only:

1. **First frames** (`tools/keyposes.js`): the parts lab's rig and renderer draw the body from her parts in a key pose (the
   walk at phase 0, the still stand, the older man's `cane_rest` at 2 s, the ground seat `sit_ground_idle` at 0.5 s) at 1.5 px
   a figure unit. `tools/prep.py` puts each on the blue key, 0.62 px a unit (grown-up) or 0.70 (older man), 720 x 1280 with
   the ground at 86 % (16:9 1280 x 720 for the seats), and records figure space's origin from the rig's hip.
2. **Seats only:** the rig's seated poses had a flat-cut coat hem (grown-up) and the stick through the body (older man), so
   Seedream 5 Pro repainted each (`*-seatstill-v1`: the rig render first, her body's painting second); the result was matted
   (`matte.py`, `keep_near=0.2` for the older man so the stick lying apart from him stays) and placed as above.
3. **Clips** (`tools/gen.py`): Veo 3.1 (new version `2a3e73bb…`, accepted, `lib/models.json`), image-to-video, 720p, 4 s, no
   audio. Walks and runs from the first frame only; stands and seats with the still as first and last frame. The prompts
   spell out each age's mechanics (heel strike and roll, arms in opposition once per stride, the coat's swing; the older
   man's short careful steps with the stick lifted, set forward and leaned on while the back arm stays still; an upright
   jog with bent arms and a flight phase).
4. **Loops**: `../lib/extract.py --lane ages`, `../loops/tools/build_walk.py --lane ages` (one gait cycle resampled to 30
   frames, each frame the nearest source frame warped by its smoothed flow; stands and seats: the clip's first quarter
   second out and back on cosine timing, blended in-betweens), `../lib/preview.py --lane ages`. Cut points chosen by the seam
   step against the median step.

## Result (`out/loops/<loop>/frame-NN.png`, 30 frames, 0.48 px a unit; previews `out/preview/<loop>.mp4`)

| Loop | Clip, source frames | Seam / median step | Natural cycle | Look at |
| --- | --- | --- | --- | --- |
| middle-walk | middle-walk-v1, 56-87 (31) | 1.00 | 1.29 s (played in 1 s) | Veo gave the coat a back slit that opens over the stepping leg (not in her painting); the near hand is behind the hip for half the cycle and ahead for the other (arms in opposition, measured) |
| old-walk | old-walk-v1, 53-87 (34) | 0.87 | 1.42 s (played in 1 s: he looks quicker than he walks) | the stick: lifted, set forward, planted, leaned on, trailing back before the next lift; frames 26-1 his torso seems to turn a little as he pushes on the stick |
| middle-stand | middle-stand-v1, 0-6 out and back | 0.12 | — | only the scarf sways; whole clip rejected for a gusty scarf, as in November |
| old-stand | old-stand-v2, 26-60 out and back | 0.59 | — | almost still: head lowered, eye open, both hands on the stick. v1 rejected: he dozed off twice; v2's first second: his face is redrawn |
| middle-seat | middle-seat-v1, 0-7 out and back | — | — | the scarf drifts out; later in the clip it flies up and he shuts his eyes |
| old-seat | none: the matted Seedream still (`out/stills/old-seat-matte.png`) | — | — | old-seat-v1 rejected: head drops, wind streaks off the hair, and the matte dropped the stick |
| child-run | child-run-v1 (from the November walk input, sha256 c304aef0…), 5-26 (21) | 0.68 | 0.875 s | upright, flight phase, arms bent and pumping, heel kick; frames 2-3 the passing leg is Veo's motion blur |
| middle-run | middle-run-v1, 53-73 (20) | 0.66 | 0.83 s | the near arm reaches out almost straight in frames 10-16, and he blinks in frames 22-24 (every second when looped). v2 (seed 7, "elbows bent") came out a walk and blinking too: rejected |

Placement: build_walk aligns each loop's face front with its still's; `build.json` beside each loop has the numbers. The seats'
and the child-run's origins are approximate (the seats: the paint box's centre; the child-run: `drawn-walking.png` matched
onto the key, correlation 0.999).

## Round 2 (Roger's look, 26 November 2026, night, Seattle): $3.47 more, $11.65 in all

Roger: "中年走路的围巾有点卡顿，老人走路手可以一只一直放在背面不动，衣服有点穿模。大人坐的姿势很喜欢衣服和腰带围巾很有质感我希望跑步时
也有这些细节，去打磨".

- **The texture he liked** is Seedream's repaint (the seat). So the walk and run first frames were repainted the same way
  (`*-walkstill-v1`, `middle-runstill-v1`: the rig pose, the seat still as the texture reference, her painting of the body),
  matted, placed, and animated. The run's pose is the rig's own run (`keyposes.js` `run:0.4`).
- **The scarf's stutter** had a root cause: in middle-walk-v1 the body repeats every 31 frames but the scarf does not (no
  cut of the clip repeats both; the scarf's step at the seam was 23 against 4-9 elsewhere), so it jumped once a second. v2's
  scarf does not repeat either, so `tools/scarf_seam.py` spreads the scarf's jump over the second (optical flow from frame 0
  to the frame after 29, applied k/30 at frame k inside a feathered mask of the scarf's red; the body is untouched): the
  scarf's step at the seam went from 19.9 to 10.7 against a median of 12.3.
- **The older man's back hand:** in old-walk-v2 it is in all 30 frames and moves 12 px sideways (v1: 26 px; up and down 36
  px against 92, mostly the body's bob). What read as clothes clipping is his front arm passing across the waistcoat as the
  stick trails behind; v3 (seed 7, "the stick always stays in front of him") does the same at the same phase, rejected.

| Loop | Clip, source frames | Seam / median | Replaces |
| --- | --- | --- | --- |
| middle-walk2 | middle-walk-v2, 42-73 (31), scarf seam fixed | 0.81 | middle-walk |
| old-walk2 | old-walk-v2, 54-88 (34) | 0.81 | old-walk |
| middle-run2 | middle-run-v3, 62-83 (21) | 0.52 | middle-run |

The run's and the walks' origins are the paint box's centre (no rig hip for a repainted still).

## Round 3: the lead's review (27 November 2026, 02:00 to 05:00 Seattle): $2.58 more, $14.23 in all

The lead looked at every frame and listed nine findings; Roger's go and "去打磨" cover the fixes, the paid ones approved up to
$5 more. Every fix has a contact sheet of all its frames in `out/review/`; `out/review/checks-30fps-10fps.json` has each
loop's seam, median and largest step at 30 fps (Home) and at 10 fps (the widget: frames 0, 3, 6, ...), and its sharpness.

1. **One character, one paint.** The round-1 stands were flatter and more saturated than the repainted walks (the grown-up's
   coat saturation 0.52 against the walk's 0.46; the older man's waistcoat flat against mottled). Both stands were repainted
   by Seedream with each body's own walk repaint as the texture reference (`*-standstill-v1`) and animated again
   (`middle-stand-v2`; `old-stand-v3`, with a breath and a small shift of weight). Seedream drew the standing grown-up 7 %
   taller than his walk (967 against 888 px at 0.62): placed at 0.5789 so his height keeps the rig's stand/walk ratio
   (2192/2156), recorded at 0.62 (`prep.json`, "drawnAt", "note").
2. **The walk's scarf seam** (`tools/scarf_seam.py`, rewritten): the jump is now spread both ways, the first frames back by up
   to half and the last forward by up to half, on premultiplied colour with cubic sampling inside a broad mask, on a canvas
   grown 40 px and trimmed after (the first run cut the scarf's tip off at the canvas edge). Scarf step at the seam 5.7
   against a median 6.8; scarf sharpness frame 29 2773, frame 0 2605 (before: the late frames soft, a pale smear).
3. **Fringes** (`tools/cleanup.py fringe`): the run's scarf carried up to 8 rows of near-black pixels at 5-17 % alpha above
   its edge (Veo's motion blur after the key: a grey band on a light sky) and a dull half-opaque row; the haze is removed, the
   dull edge takes the scarf's colour, the border's alpha is softened 0.8 px and specks dropped. middle-run2 and -2s.
   **The child's run 1-3 is not fixed:** remaking them from frames 0 and 4 along the flow (`cleanup.py replace`) tore the
   passing leg and the coat (a four-frame gap at running speed is too far for the flow); the frames are left as Veo drew
   them. A fix would need a new clip, or choosing the 2 s loop, where those frames weigh less.
4. **Speeds**, built beside the 1 s loops:
   - `old-walk2-3s`: two cycles (source 8 to 73.5) in 3 s, 90 frames: 0.91 of his natural speed (2.73 s of clip). Seam 0.97 x
     median at 30 fps, 0.85 at 10 fps.
   - `middle-run2-2s` (source 17 to 78, 3 cycles in 2 s, 60 frames, 1.27x the clip) and `child-run-2s` (source 5 to 68,
     60 frames, 1.31x): about 160 steps a minute instead of 120.
   - Cost in the widget, from `docs/handoffs/widget-animation.md`: a loop is one drawn second, 10 pictures at 10 fps on 20
     relay lanes and 60 Texts; a 3 s sequence is 30 pictures, 30 lanes and 90 Texts, a 2 s one 20, 20 and 60: about 3x and 2x
     a 1 s loop's font bytes for that clip.
5. **10 fps**: every loop's seam is at or under its median step at both rates (the json).
6. **Added by the generator, for Roger's and the illustrator's yes:** the coat's front vent with an orange lining, in the
   walk (middle-walk2 frames 15-29; `out/review/added-vent-middle-walk2-frame20.jpg`) and the run (middle-run2 frames 00-07
   and 24-29; `out/review/added-vent-middle-run2-frame03.jpg`). Not in her painting nor in the Seedream key frames; kept for
   now, consistent between walk and run.
7. **The older man moves in every posture:** `old-stand2` (old-stand-v3, source 9 to 13 out and back over 2 s: the
   shoulders and head sink a little and rise; from frame 15 Veo shuts his eye, so the window stops at 13; at the lowest point
   he looks down, his eye half-lidded) and `old-seat2` (old-seat-v2, source 6 to 11 over 2 s, matted with `extract.py
   --keep-near 0.2` so the stick on the ground stays; from 12 his mouth opens). Both 60 frames.
8. **The child is flat-washed** (November) and the two older bodies are textured: shown side by side on Roger's page; nothing
   of the child's was regenerated.
9. Minor, not changed: the grown-up's far arm stays in front of his chest through the run; the older man's head is low all
   through (her pose).

| Loop (new) | Clip, source frames | Frames | Replaces |
| --- | --- | --- | --- |
| middle-walk2 | middle-walk-v2, 42-73, scarf seam rewritten | 30 | round 2's middle-walk2 |
| middle-run2 | middle-run-v3, 62-83, fringe cleaned | 30 | round 2's |
| middle-stand2 | middle-stand-v2, 0-6 out and back | 30 | middle-stand |
| old-stand2 | old-stand-v3, 9-13 out and back | 60 | old-stand |
| old-seat2 | old-seat-v2, 6-11 out and back | 60 | the old-seat still |
| old-walk2-3s, middle-run2-2s, child-run-2s | as above | 90, 60, 60 | variants beside the 1 s loops |

## Round 4: the lead's review of round 3 (27 November 2026, 04:50 Seattle): free, $14.23 in all

The lead passed round 3 (middle-walk2's seam, the stands' paint, old-seat2, middle-run2's fringe, the older man's back hand)
and asked for six small free things. Contact sheets of every changed loop are in `out/review/`.

1. **old-stand2-soft** (old-stand-v3, source 9 to 11 out and back over 2 s, 60 frames), beside old-stand2 (9 to 13): at the
   far end 8.7 % of his pixels change and the top of his head moves 4 px (old-stand2: 22.1 %, 12 px; middle-stand2 4.2 %;
   old-seat2 8.3 %; measured at frame 30 against frame 0, a change over 64 levels). For Roger to choose.
2. **child-run from its sharpest cycle.** The passing-leg blur is in every step; the legs' sharpness (variance of the
   Laplacian over the lower 45 % of the figure, per source frame) by cycle, mean of the three blurriest frames: from frame 5
   385, 26 404, 47 419, **68 456**. The 1 s loop is now source 68 to 89.5 (seam 0.96 x the median step): its three blurriest
   frames 592 against the old loop's 528 (+12 %), mean 703 against 670. No flow repair. The blur is less, not gone: Veo draws
   it at each passing step. child-run-2s is unchanged.
3. **Strays round the run's scarf** (`tools/cleanup.py strays`): within 15 px of the scarf, only paint joined to the figure's
   solid body (alpha over 64) and a 2 px border stays. middle-run2 (up to 130 px a frame, frames 19-25) and middle-run2-2s.
   One small bump on the tip's top edge in frame 21 stays: it is solid and joined.
4. **old-walk2-3s frames 64-65:** 64 remade from 63 along the flow (a third of the way to 66): the shard is gone. 65 could not
   be: from 66 the stick broke in two, from 63 the feet tore; the original 65 (with the shard) is kept, as the lead allowed (one
   frame at 30 fps, not sampled at 10 fps). Recorded in its `build.json`.
5. **Colour, numbers only** (`out/review/colour-numbers.json`, means over all frames; HSV):
   - the grown-up's boots: run saturation 0.273, hue 33 against stand 0.155 / 39, walk 0.172 / 39, seat 0.167 / 36: the run's
     are clearly more olive. His hair: run value 0.566 against stand and walk 0.603 and seat 0.659: the run's hair is a little
     darker, not lighter; the seat's is the lightest.
   - the older man's trousers: stand saturation 0.306 against the walk's 0.369: the stand's are greyer.
   - Proposed, not applied: the run's boots' chroma x0.60 and the stand's trousers' x1.21 (`out/review/grade-proposal-*.jpg`,
     frame 00 before and after).
6. **For Roger's page:** the speed pairs (the older man 1 s and 3 s; both runs 1 s and 2 s), the two older-man stands, and the
   grown-up's stand beside his walk's frame 00 on one ground line (`out/review/middle-stand-vs-walk00.jpg`: the stand's coat
   is a straight column, the walk's a wide A-line even with the legs together).

## Round 5: Roger's look at round 4 (27 November 2026, afternoon, Seattle): $4.90 more, $19.13 in all

Roger's words, as the lead relayed them (27 November 2026, afternoon, Seattle):

> 现在老人的话，他的头有点穿模，过了那个围巾，然后他后面衣摆和大腿也有点穿模，然后包括大腿的关节什么太明显了，所以得重新生成图片去做他
> 这个走路的姿势。而且老人走路的话，他后面那只手应该是不要动的，但是现在两张图都在后面的手都在摆，这也不太好。然后老人走路的速度的话，选
> 那个慢的，3秒走4步。然后大人跑步的话，姿势挺好的，我喜欢那个快的，2秒跑6步。然后小孩跑步的话，他的手摆的姿势还是有点奇怪，我更喜欢大
> 人那种手臂弯曲的那种跑步姿势，把小孩做的一样。然后老人的话，头沉的少一点，更加自然一点。然后大衣，我喜欢那个迈开时开叉，我喜欢这个设计。
> 然后小孩那个画成有笔触的，我很喜欢，以后都做有笔触的。先把这些问题改好吧。现在主要是老人最不精致，而且没有笔触，这个是要重点改的。

Decided by him: the grown-up is done (middle-walk2, middle-stand2, middle-seat, middle-run2-2s); the coat's vent stays; the
older man walks slowly (two cycles in 3 s) with the small nod; every frame from now on has the brush texture.

**The grown-up's boots:** the round-4 grade applied (`tools/cleanup.py boots`, chroma x0.60) to middle-run2 and
middle-run2-2s.

**The older man, from a new painting.**
- Root cause of the puppet legs: the Seedream input was the rig's posed parts, contours and all (the thigh a rounded lobe
  with a dark edge, a line at the knee), and Seedream kept them. `tools/clean_pose.py` takes them out of the input: the
  trousers become one flat garment with a smoothed silhouette (the stick and shoes put back on top), and a hand hanging
  behind the hip is painted out. As his likeness only the upper half of her painting (head to waist,
  `prep/old-ref-upper.png`) is given, so the old legs cannot come back through the reference; the grown-up's walk repaint is
  the paint reference.
- Candidates (`out/review/old-walkkey-candidates.jpg`): v1-v3 from the cleaned walk pose: legs right, but the painted-out
  hand came back as a pale fist behind the hip. v4-v5 from a pose with the far arm on the lower back (`keyposes.js
  'walkhob'`: hand_on_back's settled arm, taken from the grown-up, where the action works, scaled to his arm; on his own
  body the stick holds that arm). **v4 chosen**: trousers one garment with soft washes, collar round the neck under the chin,
  the elbow out behind and the hand on his back. Stand (`old-standkey-v1`) and seat (`old-seatkey-v1`) repainted from cleaned
  poses with v4 as the paint reference.
- Clips: old-walk-v4 (first frame only), old-walk-v5 (first and last frame the painting: the lead's suggestion),
  old-stand-v4, old-seat-v3, all first frames these paintings.
- **The back hand, measured** (`out/review/` strips; the back-most point of the silhouette at elbow height, against the
  collar's centre, at the loop's scale): old-walk3-3s **9.0 px** sideways over the 90 frames; old-walk2-3s 31.1. Not the 3 px
  the lead asked: the generator moves the shoulder a little with each step, and neither a second seed nor first = last frame
  (v5: 10.7 px over the clip) did better. The fingertips show at the same place on his back in most frames.
- Loops: **old-walk3-3s** (old-walk-v5, source 10 to 80, two cycles in 3 s, 90 frames, seam 1.03 x the median step);
  **old-stand3** (old-stand-v4, 9 to 10.75 out and back over 2 s: the head dips 4 px, 4 % of his pixels change; from frame 15
  the clip closes his eyes, so the window stops before); **old-seat3** (old-seat-v3, 19 to 22 over 2 s: 3 px, eyes open; the
  stick kept, `extract.py --keep-near 0.2`). Close-up strips of every frame (head with collar; hips and legs with the back
  hem; the back hand), on paper and on sky: `out/review/old-*-{head,hips,backhand}-{paper,sky}.jpg`.

**The child's run, redone.** Candidates (`out/review/child-runkey-candidates.jpg`): a1, a2 from the grown-up's running
painting as the pose: lively, bent arms, but a younger, generic child, because **the likeness image was wrong**:
`prep/child-ref.png` put her child at 3x and showed only a cropped torso, no face (my error; $0.18). **b1 chosen**: from the
child's own rig run pose, cleaned (`clean_pose.py --keep-hands`), with the grown-up's run as the paint reference: her child's
face and proportions, upright, both elbows bent, fists closed, the brush texture. Clip child-run-v2; loop **child-run3-2s**
(source 5 to 67, three cycles in 2 s, 60 frames, seam 0.93). The passing legs' sharpness was checked over the clip; this
window is the one that closes.

## Round 5 follow-up: the lead's review of round 5 (27 November 2026, 16:45 Seattle): free, $19.13 in all

Three repairs on **old-walk3-3s**, in this order, all in place on the loop (`out/loops/old-walk3-3s/build.json` records each);
nothing bought.

1. **The back hand is pinned** (`tools/pin_hand.py`). Before: the fingers behind the waistcoat's back edge came and went with
   the generator's occlusion (77 to 758 px of visible hand by the first count). Now one hand, frame 13's (the frames 12-15
   with four fingers), is laid in every frame **under** the frame (behind the waistcoat and behind the near sleeve when it
   swings back), after the old fingers are taken out. The hand is cut geometrically, not by colour: its finger lines read as
   waistcoat or shirt pixel by pixel, and the colour cuts tried first came out stippled and looked pasted (rejected). It moves
   with the collar's centre (smoothed round the loop), corrected each frame by the waistcoat edge found at the hand's middle
   row. Visible hand: **377 px in 76 of 90 frames**; 111 to 376 px in frames 42-55, where the near sleeve passes in front, as
   it should. Edge found against where the hand was placed: -3.5 to +2.4 px (71 frames where the edge is visible); negative
   means the waistcoat covers the fingertips a little, never a gap. Not quite the 2 px asked; the edge itself wobbles about
   that much in the painting.
2. **The far boot in frames 19-21** (a dark red-brown smear behind the near calf). The flow repair (`cleanup.py replace 18 22`)
   failed: the boot stood still for two frames and then vanished (rejected). Rebuilt from the second cycle instead
   (`tools/boot_from_cycle.py`): the lower legs of frames 61, 62, 63, shifted 2, 5, 4 px to line up the planted boot, laid over
   frames 19, 20, 21 below 68 % of the height (14-row blend), left of the second cycle's stick (so the first cycle's stick
   stays). The grey boot now passes behind the calf.
3. **The ear dot** was a hole in the matte, not paint: alpha down to 2 in a 5 x 7 px spot on the earlobe, the sky showing
   through (most likely an earring the generator drew, keyed out with the blue). Her painting (`prep/old-ref-upper.png`)
   has none. Filled in all 90 frames (`tools/ear_dot.py`: tracked by template, made opaque, colour from the skin round it).

Checks after: seam 1.04 x the median step (7.56 against 7.30), the largest step 9.83; preview, sheet and strips remade
(`out/preview/old-walk3-3s.mp4`, `out/review/old-walk3-3s-*`).

## Round 5, the child again: the lead's review of round 5 (27 November 2026, 19:45 Seattle): $0.98 more, $20.11 in all

The lead: the pose and the paint of child-run3-2s are right, the child is not him. b1 took its paint AND its person from the
grown-up's run: a smaller head, the grown-up's almond eye, brow, nose and chin, his hair cut in a lighter brown, his pale straw
and pinkish scarf. (b1's likeness image was still the bad 3x crop of round 5.) Only the paint may change.

- **Inputs** (`tools/child_compose.py`): b1's running pose with her child's head put back (the November key's head, above
  the scarf, scaled to her head-to-figure ratio 0.170, neck on neck, face front on face front), the clothes moved to her
  hues (`prep/child-run4pose-key.png`); the likeness is the November key itself, her child large and whole, face included
  (`prep/child-likeness.png`); the brushwork reference is the grown-up's run cut below his scarf, so his face is not in it
  (`prep/middle-texture-coat.png`).
- **Measures** (`tools/child_measure.py`; the head is everything above the scarf; colours are mean hue and HSV saturation
  over the jumper's and the scarf's pixels). Sheet and numbers: `out/review/child-runkey-likeness.{jpg,json}` (candidates
  scaled to one figure height, on one ground line beside the November child).

| | head width | head height | jumper hue, sat | scarf hue, sat, val |
| --- | --- | --- | --- | --- |
| November child (child-run-2s 00) | ref | ref | 44.2, 0.602 | 359.5, 0.708, 0.696 |
| b1 (rejected) | -19.4 % | -10.4 % | 41.4, 0.362 | 0.6, 0.640, 0.590 |
| c1 | -8.8 % | -1.2 % | 41.9, 0.393 | 359.5, 0.642, 0.598 |
| c2 | -1.8 % | +4.3 % | 41.8, 0.459 | 359.8, 0.640, 0.626 |
| **c2 graded (chosen)** | -1.8 % | +4.3 % | 41.7, 0.577 | 0.4, 0.669, 0.700 |
| **child-run4-2s frame 00** | -2.0 % | +4.9 % | 43.5, 0.594 | 1.7, 0.701, 0.698 |

  (head width and height as fractions of the figure's height, against hers; the loop's figure is 573 px against her 576.)
- **Candidates** (two stills, $0.18): both kept her child's face: one tall dark oval eye, the round blush, the dot nose, the
  short smile, the dark red-brown hair with its swoop. c1's head is 9 % narrow; c2's is hers. Both jumpers came out pale
  (saturation 0.39, 0.46 against 0.60): the brush reference pulls the colours. Rather than a third still, c2 was graded to
  her hues (`tools/child_grade.py`: gains on the jumper's and the scarf's saturation and value, the trousers 15 % darker;
  never the head; the brushwork stays).
- **Clip** child-run-v3 (Veo, seed 11, $0.80; the prompt names her child's face and grey shoes, never mauve). Her child in
  every frame, elbows bent, the brush texture. It blinks twice (source 60-64, 79-85). The cycle is 23.3 source frames, so
  three cycles need 70: **source 6 to 76** (seam 0.54 of a step), which holds the first blink. Mended with
  `tools/eye_open.py`: frames 60-62 take frame 59's head, 63-64 frame 65's (above the scarf, placed by correlation 0.89 to
  0.97, the bottom 8 rows blended). Tried first and dropped: moving the eye alone (the head bobs 20-30 px; it landed beside
  the closed eye).
- **Loop child-run4-2s** (three cycles, 2 s, 60 frames, seam 0.90 x the median step). Veo dulled the jumper again
  (saturation 0.52): each frame graded to the November frame's hues (jumper above 62 % of the height only: the trousers'
  olive watercolour blooms stay as Veo painted them), then the boots grade (0.60, as the grown-up's). The far shoe's mauve
  (child-run3-2s frames 00 and 10: 247 and 97 purple pixels in the bottom quarter) is at most 27 here: purple-leaning shoe
  pixels keep 35 % of their saturation.
- Spent this round: $0.98 (two stills, one clip); the round's $9 has $3.12 left. No second clip.

### The trousers' colour swing (the lead's review of child-run4-2s, 27 November 2026, 22:45 Seattle): free

Inside each step the shins carried olive-gold patches (frame 15's far shin nearly the jumper's yellow), plain dark brown again
by 16-18: six times in two seconds, read as flicker. `tools/trouser_tone.py child-run4-2s --tail 1.3`: within the trousers
(below the jumper's hem, not the shoes, not the socks) every pixel's hue goes to the loop's median brown (19.7 degrees) and
its saturation is capped at 1.15 x the median (0.404); value is left alone, so the washes stay as light and dark (checked on
paper and on sky: `out/review/child-run4-2s-trousers.jpg`, frames 10-18 before and after; the full pull did not flatten
them, so no lighter treatment was needed). Per frame (`out/review/child-run4-2s-trousers.json`, over the same pixels):

- olive-gold share of the trousers (hue over 28, saturation over 0.3): **4.3-21.2 % before, 0 after**; its largest
  frame-to-frame jump 16.4 points (15 -> 16) before, 0 after;
- mean hue: largest jump 3.9 degrees (15 -> 16) before, 0.1 after;
- mean saturation: largest jump 0.045 (21 -> 22) before, 0.063 after. That swing is how much of the lit shin each pose
  shows (it follows the legs, not a colour), and it grew a little where the cap leaves the darker pixels as they were. Not
  visible on the sheet.

The scarf's tail (left of the back of the head; the collar not touched): saturation x 1.3 + 0.08 (at most 0.80), value x
0.92. Frame 00's tail: saturation 0.48 -> 0.64 (the November child's 0.70), value 0.77 -> 0.71 (hers 0.72). The hem detector
first counted the gold shin as the jumper and the first pass missed it (found on the sheet, fixed: the jumper is looked for
in the top 68 % only).

Seam after 0.90 x the median step. Nothing bought: $20.11 of $40 (the ledger's sum, 42 rows).

## Round 6: the older man walks with his head up (27 November 2026, night, Seattle): $1.07 more, $21.18 in all

Roger, 27 November 2026, about 23:05 and 23:15 Seattle (relayed by the lead, as he wrote them):

> 我看了一下，做的都挺好的。
>
> 更新的整体挺好，但是就是老人走路的时候，我不想让他头看地面，就是呈现一个正常走路，只是略显吃力的一个状态。

The lead: when he walks his head must not hang towards the ground; he looks ahead; a normal walk, only a little laboured.
Everything else of round 5 stays. His stand and seat are not touched (the lead is asking Roger about them); the grown-up and
the child are not touched.

- **The rig could not do it.** `keyposes.js` gained `walkhobup` (the trunk's lean scaled from the hip, the head turned to
  level), but on his body the rig's trunk lean is 5 degrees and its head 3.5: his stoop and his downward look are drawn
  into her parts. Kept for the record; not used.
- **The key paintings start from round 5's painting, bent** (`tools/headup_warp.py`): the head turned up about the neck and
  moved up and back, the trunk bent about the hip with a smooth blend into the legs, the collar laid back on top, the gaps
  filled for the repaint (`prep/old-headup{A,B,C}-key.png`; A: head 22 degrees; B: head 18, trunk 5, head 8 up, 10 back;
  C: head 14, trunk 10, 16 up, 18 back). Then Seedream with the round-5 painting as paint and likeness reference
  (`gen.py old-headupkey-{A,B,C}`, $0.27).
- **Measures** (`out/review/old-walkkey-headup.{jpg,json}`, one ground line, the same leg length): the head lifted against
  round 5 by silhouette matching (`headup_warp.turn_against`; it reads +21.5 on the 22-degree warp, so it is honest within
  about a degree): **A +36.0, B +22.5, C +31.5**. The back's lean, hip (the trousers' top) to the collar's top-front corner,
  degrees forward: round 5 4.9, A 13.1, B 15.2, C 10.1. That line does not catch his stoop, which is a rounded upper back
  and a dropped head rather than a lean; read the sheet.
- **B came out the most rounded of the three**, against the lead's "stoop about halved". The middle reading of "正常走路，只是
  略显吃力" is A's painting: the face level and looking ahead, the shoulders still rounded, a slight forward lean, weight on
  the stick. The clip is from A (`old-walk-v6`, $0.80, first and last frame the painting; the prompt keeps the head up, never
  dropping or nodding). Roger sees all three and may redirect to B or C.
- **Loop old-walk4-3s** (source 0 to 88 = two cycles of 44, played in 3 s, 90 frames, seam 0.96 x the median step).
  - The head through the loop (`tools/head_track.py`, `out/review/old-walk4-3s-head_track.json`): the head's turn against
    frame 0 stays between **-1.0 and +2.0 degrees** (round 5's walk: -5.0 to +0.5); frame 0 against the painting -0.5. The
    eye sits **58.4 to 60.3 px below the top of his head** in every frame. (The eye's height over the collar's top-front
    corner reads 8 to 19 px, but the corner marker jumps about 7 px with the collar's shape, and the head's top jumps with
    it.) The head does not sink in mid-stride.
  - One blink (frames 19-24, opening at 25): mended with `tools/head_patch.py`, the head of frame 18 over 19-21 and of
    frame 26 over 22-25 (placed by correlation 0.88 to 0.91).
  - The back hand: in A's painting the whole hand rests on the small of his back, over the waistcoat, and it is there in
    all 90 frames (`out/review/old-walk4-3s-backhand-*.jpg`). `pin_hand.py` was not run: it mends fingers that come and go
    behind the waistcoat's edge (round 5); here they do not come and go.
  - Matte: the enclosed gaps found are real (between the stick and the legs or the forearm); no holes in the paint. The far
    boot stays grey as it passes.
  - Contact sheet and the three strips (head with collar; hips and legs with the hem; the back hand) on paper and on sky:
    `out/review/old-walk4-3s-*`.

## Round 7: his own head (the lead's review of round 6, 27 November 2026, 23:50 Seattle): $0.89 more, $22.07 in all

The lead: old-walk4-3s passes below the collar (pose A, the seam, legs, hem, stick, the hand on his back, the head level),
but its head is not her older man: the repaint, shown no face it had to keep, invented a smaller, realistic one, and his
waistcoat and trousers came out greyer than in his stand.

- **The key** (`tools/own_head_key.py`; no repaint is kept):
  - Pose A's body was about 6 % small in every part against round 5's painting (figure area 138,213 against 156,353 px;
    the collar, sweater, shoes likewise). Re-prepped at his own size (`prep/old-walk4b`, src-ppu 1.495: figure area 156,407).
  - His head: round 5's painting's head (the one old-stand3 and old-walk3 share), cut with `headup_warp.py`'s head box,
    turned 36 degrees about the neck (the turn that matches round 6's level head within 0.5 degrees) and laid on the
    body's collar corner, rigidly, unscaled. The body's own head is taken out (above the collar, and right of it down to
    48 px under the collar's top-front corner, never the collar or the sweater); round 5's collar shadow under his chin is
    left out (below row 430 only what lies inside his face's outline); his neck (the gap to the collar) is filled from
    the paint round it; the collar lies over the head. `prep/old-walk5c`.
  - `headup_warp.parts` now also finds the collar's darker front (it was missing, so the collar's front was being cut as
    if it were the old chin).
  - A repaint of the join was tried (`old-walkkey-own`, $0.09) and dropped: it moved the head forward and redrew the face,
    and laying his head back over it left a ghost of the other.
  - Clothes graded to old-stand3 (`own_head_key.py grade`; one gain per garment, the head untouched): waistcoat saturation
    0.429 -> 0.515, value 0.432 -> 0.478; trousers saturation 0.343 -> 0.393; collar and sweater within 5 % already.
    `prep/old-walk5-key.png`.
- **Measured before the clip** (`tools/hair_measure.py`: the largest grey region in the frame's upper half, area and
  equivalent-ellipse axes; at the loop's scale; `out/review/old-walk5-key-measures.json`, `old-walk5-heads.jpg`). On this
  ruler old-stand3 frame 00 reads 5,833 px, 116.9 x 68.7 (the lead's: 5,979, 117.8 x 69.4).
  - His head itself, alone: **5,623 px, 115.9 x 67.0**, the same as round 5's painting (5,619, 115.8 x 66.9): his own size.
    Against old-stand3: -3.6 % area, axes -0.9 % and -2.5 % (old-stand3's head, a frame of a video, reads slightly larger
    than the painting it came from).
  - As it shows on the body: **5,215 px, 108.2 x 65.9** (-10.6 % against old-stand3): with the head turned up, the back of
    his hair goes behind the standing collar. Hair laid over the collar instead read 5,558 px but looked speckled and
    wrong; the collar stays on top. **This is short of the lead's 3 %, by occlusion, not by size.**
  - The top of his head over the ground: **578** (old-stand3 575; round 6 542).
- **Clip** old-walk-v7 (Veo, $0.80, first and last frame the key; the prompt names his face). Veo kept his face: the
  round eye, the short brow, the temple strokes, the small mouth, the blush.
- **Loop old-walk5-3s** (source 0-88, two cycles in 3 s, 90 frames, seam 0.76 x the median step):
  - Hair per frame 5,173 to 5,327 px (-11.3 to -8.7 % against old-stand3; steady, the key's 5,215: no drift), axes
    106.4-109.7 x 65.7-66.8; the top of his head 570 to 582 px over the ground (`out/review/old-walk5-3s-head-size.json`).
  - Every fifth frame's head beside old-stand3's at one scale: `out/review/old-walk5-3s-heads-every5.jpg`. His face in all.
  - Head turn against frame 0: -1.5 to +2.5 degrees; frame 0 against the key +1.0 (`old-walk5-3s-head_track.json`).
  - Two blinks (13-15, 59-61) mended with `head_patch.py` (donors 12, 16, 62; correlation 0.91 to 0.93).
  - The back hand rests on his back in all 90 frames (`old-walk5-3s-backhand-*.jpg`); my automatic hand box also caught
    the front hand, so no number is given for it here.
  - Strips (head, hips, back hand) on paper and sky, contact sheet, checks: `out/review/old-walk5-3s-*`.

### Roger on the older man's face (28 November 2026, about 00:05 Seattle; relayed by the lead, as he wrote it)

> 抬头动作是对的，但是感觉表情有点过于沧桑了，可能嘴角的皱纹稍微减少一点，不要让用户看得难受。

The lead: the posture is decided (pose A's head-up walk); the face must not look weathered or pained; a pass or fail check:
no fold, crease or jowl line from the nose to the mouth or beside it, in the key and in every frame; a mild expression;
nothing about the face invented or repainted, only her own drawing chosen and placed. The test from now on: a user should
feel fondness, not discomfort.

- **What read as a fold:** round 5's painting has one tan stroke across his cheek under the eye (key px x 422-465, y
  402-422). Her face is drawn tilted down, so the stroke lies flat; turned level (36 degrees) it slants towards the mouth and
  reads as a fold beside the mouth (`out/review/old-walk5-heads.jpg`, the first version of this round). The video then
  drew it in every frame.
- **Mended** (`tools/head_place.py`): that stroke is painted out from the skin beside it (473 px; nothing added), and his
  head, so softened, is laid rigidly into all 90 frames of old-walk5-3s where the unedited head matches best (correlation
  0.63 to 0.66 against the video's redraw of it; offsets move smoothly, 1 px a frame at most), the collar on top. A
  masked correlation over the whole top half was tried first and put a second head beside the first; it was undone. The
  temple strokes, the eye, the brow, the blush and the small, barely open mouth are hers as drawn; the brow is not drawn
  down.
- **The check, every frame:** no line beside or below the mouth in any of the 18 heads at every fifth frame
  (`out/review/old-walk5-3s-heads-every5.jpg`) or at 2x (`old-walk5-3s-faces-2x.jpg`, frames 0, 15, 30, 45, 60, 75).
  The two blinks are covered by the same head. Head turn against frame 0 now -1.0 to +1.0 degrees; hair 5,222 to 5,298 px
  (-10.5 to -9.2 % against old-stand3, as before: the collar over the back of the turned head); the top of his head 571 to
  582 px over the ground (stand 575). Seam 0.77. Nothing bought.

### Round 7 passes; the clean-up (the lead's review, 28 November 2026, 00:21 Seattle): free

The lead passed old-walk5-3s (her older man; the size difference is the collar over the turned head; the height, the
placed head's motion, the hand, legs, hem, boots, stick, seam and clothes) with one clean-up, matte only, nothing painted:

- **The peg** under the collar's front lower tip (about 8 x 3 px of tan and a pale dot beside it, in every frame; in
  neither round 5's painting nor old-stand3): `tools/collar_peg.py` cuts it from the matte in all 90 frames, in a small
  box round where it was in frame 0 (x 196-206, y 150-156), moved with the collar's centre: the thin parts there that a
  7 px opening of the opaque pixels removes, never the collar (81 to 116 px a frame, its faint rim included). Tried and
  dropped on the way: a corner found from the collar's shape (it landed elsewhere), a 5 px opening (the faint edge made
  the 4-5 px peg read thicker), the body grown by 1 px (it kept a stub and the dot). Checked at 4x on sky and on paper,
  frames 0, 22, 45, 67, 89: `out/review/old-walk5-3s-collar-corner-4x.png` (the collar's and the sweater's edges as before).
- **Specks:** one detached piece of 1 or 2 px over alpha 40 (joined to the figure only at a corner) in frames 10, 22,
  54, 58, 67, 71, as the lead found: alpha 0.
- Nothing else changed (the head, its placement, the clothes' grade). Seam 0.76.

**For the illustrator's look and consent** (with the coat's vent): the cheek stroke painted out of this loop's head is
an edit to her drawing, made because Roger asked for fewer folds at the mouth (28 November, about 00:05); his stand and
seat still carry the stroke as she drew it.

## Round 8 (in progress, paused at Roger's word): the older man's walk, his own head raised

Roger, 28 November 2026, about 00:28 Seattle (relayed by the lead, as he wrote it), on old-walk5-3s:

> 现在又感觉老人改得太年轻了，而且他的脖子卡进围巾里面了，非常的不好。然后他走路的时候，在那个文档里还是低头走路，然后坐下来的姿势是可以的，然后新的裤子可以。再继续修改，

State when paused (about 00:52 Seattle):
- Key (free, `tools/own_head_key.py compose8`): round 7's body; her head as drawn, raised 24 px and moved 21 px forward into
  round 6's carriage; a plain neck in her skin wash; the hair over the collar, its hidden back completed; three versions of
  the cheek stroke (`prep/old-walk6s{1,0.5,0}-*`; sheets `out/review/old-walk6-key-variants.jpg`, `-groundline.jpg`).
- Clip old-walk-v8 ($0.80; $22.87 of $40 in all by the ledger's sum, 49 rows). Loop `out/loops/old-walk6-3s` is the
  **first, unfinished** placement of the stroke-as-drawn head (`head_place.py --layer`): in some frames the video's own face
  shows past the laid head (a second outline by the mouth); it is not for review. Per-frame measures so far
  (`out/review/old-walk6-3s-round8-checks.json`): neck at the front 6-21 px in every frame, no collar over the hair, hair
  5,614-5,655 px, the head's top 585-602 px over the ground; the upper body sways more than round 6's (collar centre
  7.3-25.6 px ahead against 14.6-20.9).
- Still to do: clear the video's head before laying hers (a first try cut into the neck and was reverted); the lead's
  three mends of 00:50 (one clean jaw line; the neck's edges softened, the smudge and pink patch under the ear cleared;
  the pale triangle and peg at the collar's tip cut); build with the half-strength stroke until Roger picks.

## Open

- Loop length: the older man's 1.42 s cycle played in 1 s; the sequence lanes can carry L seconds (a 2 s, two-cycle loop at
  1.42x is the same speed; 3 s would be 0.94x). For the lead and Roger.
- The older man's stand and seat barely move. Options: keep them still; or another generator for a breath only.
- Nothing here is baked into the widget or wired into the app; the illustrator's look and consent (D-UI-21) are owed first.

## Round 9 (the outside session's own lane): his head resting on the scarf (28 November 2026): free, nothing bought

Roger's words that set this round, as he wrote them (relayed by the lead):

> 现在又感觉老人改得太年轻了，而且他的脖子卡进围巾里面了，非常的不好。然后他走路的时候，在那个文档里还是低头走路，然后坐下来的姿势是可以的，然后新的裤子可以。再继续修改，

On round 8's key: "现在脖子就是以一种很诡异的拉长的一个角度，根本就完全不自然"; and of the cheek stroke: "把那个嘴角的皱纹放大一点是一个好的选择"
(so the stroke stays as she drew it). The target is round 6's carriage (old-walk4-3s frame 0, which he approved): the jaw
rests just above the scarf's top edge, a thin shaded strip of neck under it, the chin above the scarf's front.

- **Tool** `tools/round9_neck.py` (numpy and Pillow only; `stills`, `trial`). No generation, nothing bought.
- **The head:** round 8's head layer A (`prep/old-walk6s1-headlayer.png`: her head, the cheek stroke at full strength,
  turned 36 degrees, the hair's hidden back completed). Only its lower edge was redone: round 8's stray yellow triangle and
  grey wisp dropped; below one smooth jaw curve (key px (404, 365) under the ear to the chin (495, 396.5) and up into her
  profile at (500, 389)) nothing is kept (round 5's collar shadow under the ear, round 8's dotted cut edge, its brown rim, a
  spur in front of the chin); between the mouth and the curve, her plain lower-face wash (250, 236, 215); her grey-brown face
  line (150, 126, 110), 1.7 key px, drawn once along the curve, fading out under the ear; the hair's ragged lower-front tuft
  cut clean. The eye, brow, temple strokes, cheek stroke, blush, mouth and hair are not touched.
- **Numbers:** round 6's frame at his size x1.064 (area 138,213 against 156,353), laid on round 7's scarf by mask overlap
  (shift +4, +1 px; IoU 0.906); round 6's and round 7's scarves are nearly the same shape. Her head at the loop's scale
  0.6857; round 7's head place in old-walk5-3s frame 0 is loop = 0.6857 x key + (-109.76, -146.79). All three placements
  move it **7 px forward** (round 6's mouth and chin sit 6-7 px ahead of round 7's) and lift it until the jaw clears the
  scarf: **touching = 0.75 px up**; then +3 (3.75) and +6 (6.75). Jaw-to-scarf clearance (minimum over the jaw's columns, loop
  px): 0, 3, 6.
- **The scarf:** at touching the jaw (about 16-20 degrees) is flatter than the scarf's top edge (about 25 degrees), so the
  front of the scarf was lifted with its own paint: its upper 16 px band stretched upwards column by column until its top edge
  meets the jaw (columns 182-219, at most 4.2 px, at the front). The same scarf is used in all three placements. Nothing new
  was painted on it. The neck is only what shows between the jaw and the scarf: her wash at round 6's neck-strip ratio
  (0.70, 0.60, 0.56; round 6's strip about (175, 140, 118) over its face (250, 233, 210)). The head lies over the scarf's
  back point. Round 7's own head is cleared above the scarf and in front of its tip.
- **Sheets:** `out/review/old-walk7-key-neck.jpg` (round 6 x1.064; touching; +3; +6 at 2x; the outlines with the face
  covered, round 6 in blue; page size), `old-walk7-key-groundline.jpg` (+3 beside old-walk4-3s and old-stand3 frame 0, on
  each originPx; 2x and page size; paper and sky), `old-walk7-key-p{0,3,6}.png`, `old-walk7-key.json`.
- **My verdict, by eye at page size and at 2x:**
  - Touching: the jaw lies on the scarf along its whole length, the chin clear above the front, the face-covered outline
    almost the same as round 6's. No neck shows at all, though, and the ear's lower edge meets the scarf: it can read as sitting a
    little low.
  - **+3: the best.** A thin dark strip of neck under the jaw, the way round 6 has it; the neck-and-scarf outline is round 6's
    with the chin 3 px higher. Looking ahead, level; an old man (grey hair, temple strokes, the cheek stroke as drawn),
    kindly. His head is her size, so it reads bigger than round 6's.
  - +6: the strip becomes a visible band of neck under the jaw. It is heading back towards round 8. Rejected.
- **C, the loop without a new clip:** yes, it looks possible. Tried on old-walk5-3s frames 0, 11, 22, 33 and 44 with +3. Her head
  goes on round 7's own rigid head track (offsets from `headPlace`: (0, 0), (-3, -2), (0, 0), (+2, -1), (0, +2)), with
  the scarf's front lifted per frame (4.0 to 5.6 px) and the neck filled per frame
  (`out/review/old-walk7-frames-trial.jpg`, `-trial.json`, `old-walk7-trial-fNN.png`). Seen: no trace of the old head's
  chin or mouth under the new one in any of the five frames (checked at 4x on sky); the neck strip stays 2-3 px (clearance 2, 3, 3, 3, 2); the scarf's top edge
  follows the video's scarf, so it moves with the body rather than jumping. Frame 22's lift is the largest (5.6), and its
  front looks a little squarer. A dark pixel or two of the scarf's own outline shows at its front tip in frame 22. Not yet
  checked: all 90 frames in motion (the per-frame lift could flicker; it needs smoothing over time before a build).
  Round 8's clip (old-walk-v8) was not tried: its head has no laid track to follow.

### Round 9, the loop old-walk7-3s (the lead's go after the +3 still, 28 November 2026): free, nothing bought

- **Built** with `tools/round9_loop.py` (`build`, `checks`, `sheets`) from old-walk5-3s's 90 frames (clip old-walk-v7).
  Canvas, origin, pxPerUnit and seam are old-walk5-3s's. The head's lift did not need more room: the top two rows are
  empty in every frame. Her head is at the +3 placement (7 px forward of round 7's place, 3.75 px up) on round 7's
  own rigid head track (`headPlace` offsets against frame 0, whole pixels, at most 2 px a step). Round 7's own head is
  cleared. The scarf's top edge under the jaw is moved to lie 3 px under it: its upper 16 px band is stretched, or pressed
  down by at most 2 px. The neck is the gap (round 6's ratio), and the head lies on top.
- **Smoothing:** the move is computed per frame and per column in columns that travel with the head. It is then smoothed
  along the loop (Gaussian, 1.5 frames, wrapped from frame 89 to frame 0) and over 5 columns. Per frame, min / median / max
  of the move over the jaw's columns: raw -2 to 0 / 1.5 to 3 / 3 to 11; smoothed -0.76 to 0.57 / 2.11 to 2.83 / 3.29 to
  6.87 (every frame in `out/review/old-walk7-3s-lift.json`). The largest values are at the scarf's rounded front tip.
  Neck fill as built: 364 to 462 px a frame.
- **The scarf's tip:** thin bits, 1-2 px of its dark rim, removed from the matte in a box round the tip, never the head
  (0-2 px a frame). Frame 22's squarer front from the trial is gone: frame 22 now looks like its neighbours.
- **Checks** (`out/review/old-walk7-3s-checks.json`, every frame):
  - The video's own head outside hers, as skin or grey pixels in a 4 px ring round her head and in the jaw-to-scarf band:
    **0** in all 90 frames.
  - Gap from the jaw to the scarf's top edge, over the jaw's columns except the scarf's last 2 (its rounded tip): min
    1-3, **median 2-4**, max 3-5. It is 1 px at a single column in frames 9, 11, 23, 71, 79, 83, 86 and 89; it is never
    0 and never more than 5. At the tip's last 2 columns the scarf rounds away below the chin, up to 10 px; that is the
    scarf's own front corner.
  - The neck band, the sum of the gap over the jaw's columns: 87 / 127 / 170 px (min / median / max, sd 14). It follows
    the smoothing's leftover jitter of about 1 px.
  - The scarf's top edge in a column that moves with the head, under the jaw's front: its step differs from the head's
    step by at most 1 px, except 2 px at frames 23 and 89.
  - The head's centre: steps at most 2 px in x and in y; at the seam (89 to 0) it steps (+1, -1).
  - Nothing over the hair (0 px); no detached specks (0); the tip's thin bits 0-2 px.
  - Below the scarf the frames are round 7's, with at most 4 px of visible colour changed. The back hand and the legs are
    untouched, so round 7's back-hand result holds.
  - The seam: frame-to-frame steps at frames 86 to 2, divided by the median step: 0.79, 0.80, 0.83, 0.80, 0.86 and 0.89.
    The largest step in the loop is 1.46 at frame 21, in the body (the video), as in round 7.
- **Sheets:** `out/review/old-walk7-3s-sheet.jpg`, `-head.jpg`, `-neck4x.jpg`, `-pagesize.jpg` (beside old-walk4-3s),
  `-steps.jpg` (frames 18-26, 40-48 and 85-3 at 2x); preview `out/preview/old-walk7-vs-round6.webp` (30 fps, about
  200 px tall, round 6 | round 9, on paper).
- **My verdict:** I cannot play the animation, so I stepped through the consecutive strips and read the sheets. The neck
  strip, the scarf's edge under the jaw and the jaw line hold their shape from frame to frame and across the seam; I see
  no flicker. The chin and jaw rest on the scarf with a thin shaded strip under them, as in round 6. Nothing is stuck into
  the scarf, and the neck is neither stretched nor slanted. He looks ahead. He reads as a kindly old man, not pained. What
  moves is round 7's own body and scarf. The head rides round 7's whole-pixel track, so it bobs in 1-2 px steps; round 7
  passed with the same steps. Still owed: someone watching the WebP at phone size, and Roger's word on the +3 still.

## Round 10 (Roger's look at old-walk7-3s): her chin, and the waist (28 November 2026): free, nothing bought; stills only

Roger, 28 November 2026, 12:50 Seattle (relayed by the lead, as he wrote it):

> 现在第9个的那个姿势，他下巴完全是扁掉的，就是头型都不对了。然后包括他那个马甲下面有一个穿模的那一条，穿到了那个黄色的外衣上面。然后这些细节是要改的，但是走路的姿势是可以的，就是手的位置啊，还有什么的都是对的。

The lead: the walk's posture, the hands and the head's carriage on the scarf stay. "The chin is completely flattened":
that was round 9's jaw cut, which took off her chin below the lower lip (the "spur" removed in round 9 was her chin). "A
strip under the waistcoat clips onto the yellow sweater": a grey band along the waistcoat's bottom edge and a Y-shaped
grey-brown wedge in front of it, from round 6's repaint, present in every round since.

- **Tool** `tools/round10.py` (`stills`, `crook`, `jawpart`; numpy and Pillow; its last argument is
  `out/prep/old-walk3-matte.png`, round 5's painting matted from its blue key with the repository's
  `tools/figure-frames/ingest/matte.py --background blue --key 8,60,250`); `round9_neck.head_key2` added.
- **Her head, outline untouched** (`head_key2`):
  - Her painting is turned 36 degrees about (402, 420) and moved (43.75, -24.5) onto round 8's head layer. The fit is on
    the eye and brow, residual 3.9 levels RMS.
  - Her drawn area: the head box of her painting, minus the collar (grown 3 px) and its dark edge, the collar's brown
    shadow under the ear, the paper left white between face and collar, and round 5's earring spot.
  - That area is laid as she painted it: forehead, nose, lips, the chin's point and its bottom line back to where the
    collar cut it, at key px (484, 402.5).
  - Only the jaw the collar hid is completed: her chin line carried on left and level, curving up to the jaw's angle
    under the ear at (408, 368). It is filled with her lower-cheek wash (249, 233, 211), with her chin line's colour
    (104, 94, 83) at 1.8 key px on the new edge only (1,162 px completed).
  - The hair's back (round 8's completion) and the clean lower-front edge of the hair are kept.
  - Check, pixel for pixel, inside her drawn area eroded by 1 px at the loop's scale (8,391 px): **3 px** differ by
    more than 2 levels in frames 0, 22 and 45; the rest is identical. The lead's `headmatch.py` against old-stand3
    frame 0: **cut from her head: 0 px** in all three. It also reports 152 px "added beyond her head" under the chin:
    the completed jaw, which her stand hides behind the collar.
  - Picture check: in `old-walk8-key-chin.jpg`, second row, her drawn area (red) over the figure (blue) at 4x.
- **Her face part** (`examples/character-parts-lab/characters/old/face.png`, the lead's pointer) fitted by the front
  profile: turn 32 degrees, scale 0.82, mean error 0.38 px. Its chin's bottom lies **8 key px (about 5.5 loop px) below**
  the painting's chin, and its jaw runs 8-10 key px below the completed one (`old-walk8-key-jawpart.jpg`: blue her
  part, red her painting's drawn area). That is more than the "pixel or two" in the brief, so I did not choose between
  them; the stills use the painting's chin with the completed jaw.
- **The placement:** keeping her chin makes the jaw 5-7 loop px deeper. With the scarf as round 9 left it, "+3 over
  touching" now needs the head **6.75 px higher** than round 9 (touching 7.5 px against 0.75). Three placements, in
  `old-walk8-key-placements.jpg`:
  - (a) Head raised 6.75 px: the face and head-on-scarf look longer. Gap 2 / 3 / 5 px (min / median / max).
  - (b) Head at round 9's height, the scarf's top pressed down (up to 7 px at its front) to lie 3 px under her jaw.
    Gap 2 / 3 / 4 px.
  - (c) Head at round 9's height, the scarf in front of the jaw's back: round 7's "chin buried", and the scarf's back
    point lies over the hair. Rejected.
  - I chose **(b)**: the carriage Roger approved is unchanged and the neck strip stays 3 px. The stills use it. Frames 0,
    22, 45: gap 2 / 3 / 4 px; neck 408-418 px.
- **The waist** (`waist_fix`, per frame):
  - The hem's back piece (the lowest yellow in the waist box), and its small front piece under the cuff when it shows
    (frames 0, 22, 45; hidden in 30).
  - The hem's lower line: the back piece's bottom, carried straight to the front piece's bottom-back corner, or along
    its own slope.
  - The waistcoat's bottom edge: measured above the back piece, fitted with one quadratic, and carried across the wedge
    with its slope.
  - Between that edge and the hem line everything becomes sweater (the back piece's paint, mirrored across its top
    edge), except the hem's own yellow, the hand and the stick. The wedge is filled by its shape, from the band's front
    end to the front piece's top-back corner, down to the hem line.
  - The waistcoat's edge is drawn once along the curve in its own dark. Below the hem line, the wedge's tail takes the
    trousers' paint from 12 px behind.
  - Checks, frames 0 / 22 / 45: trouser-grey left under the waistcoat 0 / 4 / 0 px; filled as sweater 1,296 / 1,254 /
    1,277 px; tail repainted 204 / 176 / 199 px.
  - Nothing outside the head-and-scarf rows (8-138) and the waist band (rows 325-375) changed in any of the three frames.
    The 98-156 px the check counts "elsewhere" lie inside those two zones, just outside its masks: round 7's own head
    removed beyond the new head, and the waistcoat's new edge line.
  - The hands, forearm, stick and trousers outside the tail are untouched. A few dark crease pixels remain at the
    wedge's foot.
- **The crook** (`old-walk8-key-crook.jpg`, the lead's extra still): her cane's handle (`old/cane.png`, a crossbar with
  both ends curving down), scaled by the shafts' widths (0.33 / 0.35), turned with the shaft (-2.8 / +8.7 degrees in
  frames 0 / 30), centred on the shaft at the fist, behind the hand and the sleeve. Best try only: in the walk the fist
  wraps the shaft's top, so her crossbar can only come out above the knuckles and hook down in front. It reads as a hook
  perched on the fist rather than a handle held in the palm, as in her stand. Not for the loop without changing the
  hand.
- **Not built:** the 90 frames (`old-walk8-3s`) wait for the lead's answer.

### Round 10b (the lead's review of the round 10 stills, 28 November 2026): free; stills only

**Corrected facts, for the next person:**
- The painting's "chin bottom line" is where her collar cut across the face. It is not her chin.
- Her whole head is in her layered parts (`examples/character-parts-lab/characters/old/`: face, mouth.smile, eye.open,
  hair, neck; the collar, `scarf_collar`, is a separate layer on top). The face part has the soft pointed chin as its
  lowest point, and the jaw curves up from it to the ear lobe with her thin outline all the way.
- Her layered head registers at the loops' own scale (0.48 loop px a canvas px; 0.70 key px) by the upper head, turn and
  shift only. The lead's headmatch found the minimum residual at 0.48, against the still and against his stand.
- In his stand the collar hides only a sliver of her jaw, so the level jaw of round 10's first stills was nearly hers.
- A free-scale fit on the short front profile misleads. Mine came out at 0.82 key (about 12 % too large) and put the chin
  5.5 px too low.

**The lead's review tools, now in the branch:**
- `review/headmatch.py`: fits his stand's head onto a new frame's head (turn and shift on the upper head). It prints the
  pixels of her head missing in the new frame ("cut") and those added beyond it, and draws her outline over the new head.
- `review/regions.py`: the whole figure against the reference, region by region (head, neck and shoulders, chest, waist
  with the hands and the stick's top, thighs, shins and shoes), on one ground line at one scale, plus the whole figures
  at page size on paper and on sky.

**The ear dot:** `tools/ear_dot.py` filled the matte hole on the ear lobe (a keyed-out earring) in old-walk3-3s only, all
90 frames. It did not touch the stand, the seat or any other loop.

**Fix A, the jaw** (`round10.py head_key4`):
- Her painting's drawn area, pixel for pixel. Below and behind the collar's cut: her own face part's pixels (her wash and
  her outline as drawn).
- The part is registered by a grey match on the eye, brow, nose and cheek at 0.70 key px: turn 32.75 degrees, shift
  (308.75, 296.5) on round 8's layer frame (the layered head's crop from canvas (880, 380)). The lead's fit gave 30.9
  degrees.
- It is toned to the painting by one gain per channel, matched on the means along the join: R 0.994, G 1.004, B 0.978.
  It is joined with a 3 px fade on the part's side only.
- Taken out of her drawn area as the collar's, not hers: the collar's cut line, its paper rim and its cast shadow under
  the ear lobe (588 px).
- The registered part's jaw against round 10's first stills' level jaw: 0-9 key px, mostly 2-5 (1.4-3.4 loop px), the
  part's higher. The new outline follows the part: largest distance along the chin and jaw **1 key px (0.69 loop px)**.
- Colour step across the join between her drawn area and the part (skin on both sides): **mean 12.4, max 69 levels**
  over 289 join pixels.
- Paper-bright pixels inside the head outside her drawn area: **0**. Inside her drawn area, her own painting keeps 15
  near-white pixels: the ear lobe's rim, a ring round the mouth, the chin's front-bottom. They are left as painted (rule
  A) and asked about.
- headmatch against his stand: **cut 0 px** in P1, P2, P3 f00 and in f22, f45. Added beyond her head 61-78 px: the jaw
  her stand hides, and the neck under the lobe. Fitted turn 35.5-36.1 degrees.
- Under the ear lobe her part stops short of the painting's lobe. That bay is the neck's (her neck layer lies behind
  there): in the frames the neck strip fills it.

**Fix B, the placements** (`old-walk8b-key-placements.jpg`; frames `old-walk8b-key-P1/P2/P3-f00.png`):
- With her true jaw the three placements are within 1 px of each other. Head raise / scarf pressed at most (needed) /
  the scarf's height at its front (13 before) / gap min, median, max:
  - P1: 0 / 3.6 (4.0) / 10 / 2, 3, 5.
  - P2: 0.75 / 3.0 / 11 / 2, 3, 5.
  - P3: 0.375 / 3.2 (4.0) / 11 / 2, 3, 5.
- The neck strip starts at the hair's lowest point; behind that the hair lies on the scarf, with no paper at the nape.
- My choice: **P2**. The scarf keeps 11 of its 13 px at the front and is pressed by 3 px at most; the head rises 0.75 px,
  which cannot be seen.

**Fix C, the waist** (`old-walk8b-key-waist.jpg`, frames 0, 22, 45):
- The waistcoat's edge is the measured one, smoothed (median over 9 columns, then a 7-column mean), carried on with its
  own slope until it runs in under the sleeve or a hand, and drawn there in its own dark.
- The hem's lower line is one straight fit through the back piece's and the front piece's bottoms, outlined in the
  hem's own dark along the fill.
- The wedge's tail and the yellow below the line: the trousers' tone carried in from round them, plus the trousers'
  grain.
- The front piece's old left outline is refilled from the yellow round it.
- Checks: trouser-grey left **0 / 0 / 0** px; filled as sweater 1,288 / 1,302 / 1,275 px; trousers repainted 670 / 618 /
  649 px.
- Every changed pixel lies in the head-and-scarf rows and the waist band. The check counts 128-186 px of them outside its
  allowance masks: round 7's head removed beyond the new head and the new edge lines.
- Left over: a faint hairline where the front piece's old edge was (visible at 3x, not at page size), and a small kink
  in the hem line where the back piece's corner meets the fitted line.
- **Not built:** the 90 frames (`old-walk8-3s`).

### Round 10, the loop old-walk8-3s (the lead's go after the 10b stills, 28 November 2026): free, nothing bought

The lead's decisions: placement P2; the 15 near-white pixels in her painted lower face (the generator's leftovers) toned
to the skin round them; the crook stays out. Three polishes at the waist: the front piece's old edge (a hairline), the
kink in the hem's lower outline, and a near-white dot.

- **Built** with `tools/round10_loop.py` (`build`, `checks`, `sheets`; numpy and Pillow) from old-walk5-3s's 90 frames.
  Canvas 318 x 602, origin (150, 593), as before. `build.json` records "round10".
  - **Head:** `round10.head_key4` (her painting plus her own face part's jaw; the near-white pixels in the lower face
    toned) at round 9's place on round 7's track, +0.75 px (P2).
  - **Scarf:** its top moved to 3 px under the jaw, pressed at most 3 px; per frame and per column, smoothed along the loop
    (1.5 frames, wrapped) and over 5 columns. Raw move -3 to +5 px, smoothed -3 to +1.7. Neck strip 350-437 px.
  - **Waist (two passes):** pass 1 measures each frame's waistcoat edge, where it runs under the sleeve, the hem's
    curve and the front. These are smoothed along the loop (the edge per column, with columns a frame cannot measure
    filled from its neighbours, then 9 columns along it; the hem curve per column, refitted; the front by a 5-frame
    median). Pass 2 fixes each frame with the smoothed geometry. The smoothing moved the edge by at most 2.8 px.
  - **Fixes found on the way (`round10.waist_fix`):**
    - the back hem piece is found by its stable middle and clipped to x <= 160, y >= 326 (it runs into the sleeve in
      frames 5-11 and 52-55, and the stick's shaft was the lowest yellow in frames 17, 18, 63 and 64);
    - a front piece is at most 25 px tall, ends no lower than the back piece's bottom, and starts within 45 px of it
      (the stick had been taken for it);
    - the stick's shaft is found per frame (a line through its light runs below the hem) and protected;
    - the yellow beyond the back piece is kept as it is;
    - an endless loop in the source-column search is fixed (it hung on frame 17).
- **Checks** (`out/review/old-walk8-3s-checks.json`, every frame; worst values are [value, frame]):
  - The lead's headmatch against his stand: **cut 0 in all 90**; fitted turn 36.1 degrees in every frame (change 0).
  - The head's place steps 2 px at most in x and in y (frames 69 and 61). At the seam (89 to 0) it steps (+1, -1).
  - Gap from the jaw to the scarf: min 1 (single columns in frames 5, 11, 23, 44, 62, 71, 76, 79, 83 and 89), median
    2-4, max 5 (frame 88). The median changes by 2 px at most between frames (frame 71).
  - The video's own head showing: 0; over the hair: 0; specks: 0.
  - Paper-bright pixels in the head: **0 in the lower face**. 15 near-white pixels in the upper face in every frame: the
    eye's white and highlights on her forehead and cheek, her painting.
  - Pixels changed outside the head-and-scarf rows and the waist band, against round 9's frames: **0** in all 90.
  - The seam is no worse than the other steps: head (+1, -1) against 2; scarf top -1 against 2; waistcoat edge -0.33
    against 0.86.
  - The waist (the check re-runs the fix without the loop's smoothing; the built areas are in
    `old-walk8-3s-smoothing.json`):
    - trouser-grey left between the waistcoat's edge and the hem: 0 in 54 frames, up to 25 px in frames 17-20 and
      59-65, where the stick and the sleeve meet the hem's front;
    - near-white pixels in the fill: 0;
    - the hem's lower outline steps by 3-5 px between neighbouring columns somewhere in 69 frames, so it fails my
      "2 px" test; I have not seen a gap in it;
    - the built fill's area changes by up to 201 px (sweater) and 598 px (trousers repaint) from one frame to the next
      (frames 17, 59, 44, 88).
- **What I would not want Roger to see yet:** the waist's **front end** at 3-5x in the frames where the front piece
  merges with the sleeve or the stick crosses the hem (about frames 5-11, 17-20, 52-55, 59-66, 77-87). It shows as a
  ragged or hatched end of the fill, a straight hem line crossing the front piece (frame 61: its outline left as a pale
  ghost), a small yellow tick by the stick, and the fill's area popping between frames. None of it shows at page size
  (`old-walk8-3s-sheet.jpg`); over the loop the front end may flicker. The head and the scarf hold in every frame.
- **Sheets:** `out/review/old-walk8-3s-sheet.jpg`, `-head.jpg`, `-waist.jpg`; preview `out/preview/old-walk8-vs-round9.webp`.

## Round 10c: the waist by one master (old-walk9-3s)

What the per-frame approach got wrong. old-walk8-3s measured the strip, the band and the crease again in every frame from
colour, then fitted and repainted each frame on its own. Each frame's measurement differed a little, so the fitted edge
stair-stepped, the repainted band had a different weave in every frame, the front end gained ticks, and the old outlines
came back as dotted lines wherever a measurement missed by a pixel. Ninety small guesses do not agree with each other.

The master is the way: the waist is one drawing that moves rigidly with the torso. `tools/round10c.py` registers the 90
round 9 frames to frame 0 with the lead's track (`review/torsotrack.py`, track-r9), takes the per-pixel median at 3x
(Md), retouches that one image once (Mc: strip to sweater from the band's own pixels, soft uneven waistcoat edge, crease
gone, hem outline carried through to the front piece, trousers under the hem filled from beside, the joined yellow
evened so the band's old pale rim lines and patch seams fade), and brings Mc into each frame by its shift and turn.
Per frame, inside D = Mc - Md's support, out = frame + w * (Mc_k - frame); where the frame agrees with Md_k this is
frame + w * D, and it also removes the frame's own 1 px slips of the old outlines (the literal frame + w * D left them
as a dotted line, so it was replaced). w is 0 on the sleeve, hand and stick: disagreement with Md_k, tolerant of a 1 px
slip, opened; plus any pixel within 2 px of such an occluder that is darker than the fill and darker than v 138 (an
outline, not the old grey strip at v 145-160); softened over about 1 px.

Numbers: support 29523 px at 3x (about 3280 at loop scale), box x 88-448, y 212-355 at 3x. Changed outside the support
and the head rows: 0. Head rows vs old-walk8-3s: 0. Uncovered support vs the master: 0 pixels over 28 (max 1.4).
Grey left: 0. Waist step (loopscan): median 8.51, max 13.43 at 62->63, seam 8.25, none stands out (round 9: 8.87,
13.99, 9.07). The two 1 px specks at (114-118, 241) are above the crop and stay as round 9 had them.

Not clean yet: in frames 20-29, 66-79 and 80-87 the sleeve's own lower outline runs on past the sleeve tip as a dark
stub across the band (an X in 70-73, a stub and dot in 80-87); the rim guard keeps it because it is dark and next to the
sleeve. The evened yellow still shows faint pale arcs from the band's old rim at 4x, and in Mc the yellow's top on the
far left is straight and covers the figure's left outline over a few rows.

## Round 10d: the master's finish and the sleeve as its own layer (old-walk10-3s)

Why the sleeve needs its own layer. In old-walk9-3s the sleeve was found per pixel by colour: wherever a frame
disagreed with the master it counted as an occluder, and a rim guard kept dark pixels next to it. By colour the
sleeve's yellow cannot be told from the band's, nor its dark outline from the old dark crease. So the master's hem was
drawn across the sleeve's tip (an X), the old crease survived next to it as a stub, and the sleeve's corner opened. Like
the torso, the forearm from the elbow's bend to the cuff is one rigid drawing through round 9 (the lead's
torsotrack.py, track-forearm: fit error 6.0, at least 94% of the fit's pixels kept in every frame). Its silhouette
with its outline is read once from the lead's seen.png at 3x: the region seen alike in every frame, holes filled, grown
6 px through pixels seen in at least half the frames so the edge sits on the outline's outer side, then softened over
about one loop pixel. It is carried into each frame by the forearm's track. Inside the matte the frame's bytes stay.
Outside it, inside the master's support, the master shows. Only the hand and the stick are still found by colour:
light warm pixels (skin, wood) that disagree with the master, plus their own dark outlines within 2 px.

The master's finish (`tools/round10d.py`, master_clean2):
- Yellow: the band's wash as one smooth field (blurred over the band's good interior only, normalised by that mask,
  with coarser scales where it is far) plus the band's own high-pass grain. The replaced area runs from the waistcoat's
  edge to 18 px under the band's old top, so the old top outline and its pale rim are inside it. On the right it covers
  the front piece's own pale left outline, feathered into the piece's paint over 12 px.
- Waistcoat edge: one measured line, smoothed, soft over about 1.5 px with a little unevenness, all the way. At the
  back it follows the waistcoat's own edge, and the figure's back outline is kept. In front of the sleeve the master's
  own tops sit low (the sleeve's ghost), so there the edge is drawn 35% of the way toward the line continued from
  behind.
- Hem: the band's own bottom outline, its cross-section measured over x 200-300 (3x) and reused along one Hermite
  curve. The curve leaves the band's hem at x 330 with its slope and enters the front piece's own bottom at x 412
  with its slope, feathered at both ends.
- Trousers where the crease's tail was: a field from the trousers' own pixels beside it plus their grain, shaped to
  the tail (its dark, yellow, pale and saturated-shadow pixels, grown 6 px), soft at the edge.

Numbers:
- D's support: 19311 px at 3x (about 2146 at loop scale).
- Changed outside the support and the head rows: 0. Head rows vs old-walk8-3s: 0.
- Uncovered support vs the master: 0 over 28 (max 1.7). Trouser-grey left: 0.
- Inside the sleeve matte, changed vs round 9: 0 in all 90. Hem-line dark pixels inside it: 0.
- Waist step (loopscan): median 8.55, max 13.49 at 62->63, seam 8.42, none stands out (round 9: 8.87, 13.99, 9.07).

The speck check of 10c is dropped. It only printed the pixels at (114-118, 241), which are plain sweater yellow.

Drivers: the build is run from round10d.py's functions (master_clean2, sleeve_matte, build_frames2) with the two
tracks under frames-review/r10/out/.

## Round 10e: the fist joins the sprite (old-walk11-3s)

The fist is now part of the forearm's sprite. Its matte is seeded from the palm next to the cuff and flooded through
pixels seen in at least 55% of the frames, inside a box round the fist. The sleeve's growth rule is then applied, plus
4 px more through pixels seen in 30% of the frames, because the fingers vary. In the matte's soft edge only, a frame
pixel that disagrees with the forearm's median carried into that frame (by more than 28 levels) is old paint, and the
master shows there. That removed the tick at the sleeve's corner (36, 38, 86), the crumbs in frames 6-10 and 53-55,
and the dot in frame 22, which old-walk10's outline guard had kept. The colour rule now only finds the stick's shaft
(wood colours, opened by 1 px) and its outline. What it does not fix is the old dark wedge under the wrist in frames 0-2,
11-13, 41-52 and 56-59. That wedge lies outside D's support: the master's own pixels are unchanged there, so the
master cannot paint over it. I tried letting the layer reach past the support up to the sprite. It painted the master
over the fist's lower edge wherever the fist's pose differs from its median, so it is switched off (NEAR_SPRITE = 0).
The proper fix is in the master itself: retouch the wedge under the wrist in Mc, which widens D's support there.

## Round 10f: waistcoat under the wrist in the master (old-walk12-3s, not kept)
master_wrist lays 21 px of waistcoat above the edge under the cuff (x 300-412 at 3x). In frames 0-2 and 44 the ragged wedge sits inside the sprite's matte, so it stays; frames 11, 48 and 52 gain a smooth wedge.
But where the sleeve sits low (frames 20-29, 64-75) the new waistcoat shows as a brown sliver between the sleeve and the band, which was clean yellow in old-walk11-3s. old-walk11-3s stays the loop to keep.

## Roger takes old-walk11-3s; the ear's hole filled in the stand and the seat (28 November 2026, 22:22, Seattle)

- **Roger, about 22:22, on `old-walk11-3s` playing at the top of his page beside his stand:** "可以的看着" (it looks right).
  It is the older man's walk (`old.walk` in the hand-over's `tools/widget-bake/drawn-ages/ages.json`). The stick stays the
  straight one; her crook is a separate step only if he asks for it.
- **The ear's hole, in the final stand and seat.** Beside the ear lobe both `old-stand3` and `old-seat3` have a small hole in
  the matte (the keyed-out earring of round 5: alpha down to 46 in the stand and 111 in the seat, about 30 px, in every
  frame), which the widget's dithered binary alpha turns into a see-through blue-grey dot. Roger was told on his page that
  it would be cleaned when the walk is delivered. `old-walk11-3s` has none (its head is her own layers).
- **Filled with `tools/ear_dot.py`, nothing else touched**, into new folders so the final ones stay as reviewed:
  `old-stand3b` (`--ref 0 --x 137 --y 79`: filled in 60 of 60 frames, 52 to 60 px a frame, match 0.92 to 1.0) and
  `old-seat3b` (`--ref 0 --x 134 --y 84`: 60 of 60, 44 to 59 px, match 0.93 to 1.0); `build.json` records it per frame
  (`earDot`). Run in a scratch work folder outside the repository with OpenCV 5.1.0, numpy 2.4.6 and Pillow 13.0.0 in a
  scratch environment, then copied here.
- **Checked:** byte for byte against the final loops, every changed pixel lies within x +14 to +24, y -508 to -498 about the
  origin in the stand and x -102 to -90, y -305 to -297 in the seat; 0 changed anywhere else in all 60 frames of each. A
  hole check (opaque mask, its inside found by a flood from the border, pixels inside it not opaque) finds no hole near the
  ear any more; the others it lists are untouched and as they were (the enclosed gap between the seat's boots and stick,
  alpha 3, is a real gap; a few soft interior pixels at alpha 172 and above at the back hand). Looked at before and after at
  14 times the size on the sky's colour in frames 0, 19, 30 and 45 of the stand and 0, 19, 28 and 45 of the seat: skin
  where the dot was; her lobe's outline below it is unchanged.

## The scarf held still in the still poses (2 December 2026, about 01:00, Seattle): free, nothing bought

Roger, 1 December 2026, about 23:30, on the drawn widget: "你累了坐着或者是静态的时候，你的围巾是不会动的呀" (sitting tired or
standing still, the scarf would not move). Seven loops swung their scarf's tail as in a breeze (the stand prompts asked for one):
the child's `seated`, `seatedYawn`, `stand`, `standYawn` and `knees` (`tools/widget-bake/drawn-frames/`) and the grown-up's
`middle-seat` and `middle-stand2`. The older man's scarf is short and does not swing. A compositing agent of the outside session
fixed them in a scratch folder, no generation: `tools/scarf/` (`rebuild.sh` reproduces every frame byte for byte from the frames
as they were at the work branch's `487c8450`; the paths at the top of `rebuild.sh` and `common.py` are that scratch folder's) and
its report, `review/scarf-2026-12-02.md`.

- **Method:** the master is frame 0 in every loop (the shipped still itself, `Widget/DrawnFigure/drawn-*.png`, where frame 0 is
  one: `seated`, `seatedYawn`, `standYawn`, `knees`; for the grown-up the frame whose tail hangs nearest to straight down). A
  zone round the scarf takes the master's pixels, carried by the torso's tracked motion (`finetrack.py`: in five loops the neck
  never moves, so the carry is the identity; in the two yawns a turn of up to 0.43° and 0.95°, fading into the collar's own
  shift near the tail's root). Every pixel outside the zone is byte-identical to the source (loopdiff: 0 changed outside in
  every frame); frame 0 is unchanged; no new see-through holes; the breathing outside the zone is untouched; the seam from the
  last frame to the first stays smooth.
- **Out:** `out/loops/middle-seat-b/` and `out/loops/middle-stand2b/` (their `build.json` as before plus a `scarfStill` record).
  The child's five loops are replaced in place on the hand-over branch (`claude/drawn-frames-handover`), where the widget's
  table and the code name them.
- **Doubts** (the report's): `stand`'s frame 0 is the first loops lane's redrawing of `drawn-standing.png`, not its pixels; the
  yawns keep a misfit of under 1 px where the zone crosses the coat's back and the collar; holes.py now counts the enclosed gap
  between the tail's tip and the back in every frame (background in the drawing, not a hole in the paint).

## For the next drawings: the contacts the program cannot fix (2 December 2026, about 10:00, Seattle): nothing bought

The app now stands each drawn frame on the four slopes (docs/handoffs/drawn-home.md, "The ground"): it bends the legs for the
slope and brings what is drawn within 6 px of the line onto it. An outside review measured every contact of every frame; Roger
decided to keep what the drawings put further off the line and redraw it later ("先保留，以后重画"). With the next batch (stand up,
scratch the back of the head, sit down), draw:

- **the far foot on the line**, not higher for depth: the stands and seats draw it 4 to 11 px higher (the grown-up's stand
  11 px, the seated child 10 to 11 px, the child's and the older man's stands 4 to 6 px);
- **the seats on the ground**: the seated child's seat is drawn 13 px over his line; the older man sits 17 px over it, his feet
  resting on his stick lying on the ground (17 px is the stick's thickness);
- **the walks' far foot on the line while it bears the weight**: the child's walk lifts both feet 8 to 16 px in 8 of its 15
  frames, the walk-stop-stretch up to 20 px (frame 5 is a hop), the older man's walk his far foot up to 10 px.

A program pull of 10 to 17 px stretches a leg or a coat by a quarter or more, and dropping a walk frame by frame onto its lowest
foot bobs the head (21 px where the drawing bobs it 8): a limp.
