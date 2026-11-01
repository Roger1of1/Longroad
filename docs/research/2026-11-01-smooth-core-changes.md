# Smooth player, core changes

1 November 2026, branch `claude/smooth-core` (from `claude/player-smooth` at `720b0f4e`, with `claude/smooth-baseline` at
`16e6b2f3` merged for its measuring tool). Roger asked for the figure's animation to become "业内顶级流畅丝滑". This branch carries
out the player items of the [research](2026-11-01-smooth-player-research.md) (section (d), items 2, 5, 6, 7 and 9) and two items the
[smoothness baseline](2026-11-01-smoothness-baseline.md) added, in the lab player (`examples/character-parts-lab/lab/rig.js`, the
reference) and the Swift port (`Sources/FigureRig/`), which keeps matching the lab within 0.001 px on the goldens. Nothing is merged;
Roger decides.

How the numbers were taken:

- `node tools/motion.js smooth --compare ../../docs/research/smoothness-baseline.json` (from `examples/character-parts-lab`): the
  baseline lane's tool, 31 scenes at 240 Hz, every score that moved by more than 10 % and its floor.
- `node tools/motion.js audit --transitions`: the round 6 transition audit, before and after.
- For the loop seams, the research appendix's method made concrete: each looping clip held for four wraps in the lab player (level
  ground, seed 7, breathing and blinks off so only the clip moves), the speed of the fastest of head, hands, elbows and hip at each
  wrap (PSD px/s) and its lowest within 0.5 s of the wrap.

Units: PSD px (the figure is 1,168 px tall; 1 px is 0.1 pt on Home).

| # | Item | State | Default |
| --- | --- | --- | --- |
| 1 | Cyclic loop seams (research item 2) | done | on for the three loops that use it (format version 4, `loop.cyclic`) |

## 1. Cyclic loop seams

**What changed.** A loop may say `loop.cyclic: true` (clip format version 4). Its two seam keys (at `loop.start` and `loop.end`)
are then one key across the wrap: their automatic tangent is taken from the last key before the end, through the seam, to the first
key after the start, with the usual turning-point and 3 × limit rules ([FORMAT.md, "Cyclic loops"](../../examples/character-parts-lab/clips/FORMAT.md#cyclic-loops-v4)).
So the entry into the loop, the wrap and the exit after `release()` pass the seam at one speed. A cyclic loop that ends with the clip
keeps wrapping while it fades out after `release()` (it used to run into the clip's end, where a seam with speed would stop at
once). Clips without the flag sample bit for bit as before (the `player`, `walk`, `meshes` and `metrics` fingerprints in
`test_player.js` are unchanged).

- Where: `clipSeam`, `seamTangent`, `keyTangent`, `sampleKeys`, `sampleClip`, the wrap in `stepActions` (`lab/rig.js`);
  `FigureClip.Loop.cyclic`, `cyclicSeam`, `seamTangent`, `tangent`, `value(of:at:seam:)` (`FigureClip.swift`), `PlayableClip.seam`
  and the wrap in `stepActions` (`ActionPlayerActions.swift`), the still (`FigureActionStill.swift`); the schema, the parsers'
  version rules (version 4), the editor's graph and checker (curves and lints sampled as played), `motion-tune.js` (a retime keeps
  the flag).
- Clips moved to it: `idle_breathe`, `sit_idle`, `hands_on_knees` (version 2 → 4). `idle_breathe` had shared slopes set by hand at
  its seam (`tin`/`tout`); they were one-sided (each equal to the slope on one side), and the cyclic rule replaces them.
- New lint (`clip_check.js`): "loop seam stops", when every channel that moves inside a loop comes to rest at its seam. Before the
  change it fired on `sit_idle` (7 channels) and `hands_on_knees` (8); after, on none.

**Numbers.**

| Loop | Fastest point at the wrap (px/s), before → after | Its lowest within 0.5 s | Head at the wrap (°/s) | Chest at the wrap (°/s) |
| --- | --- | --- | --- | --- |
| `sit_idle` (0–3.2 s) | 0.8 → 36.2 | 0.8 → 7.1 | 0.56 → 10.3 | 0.04 → 4.0 |
| `hands_on_knees` (0.9–3.1 s) | 7.5 → 53.8 | 7.5 → 14.0 | 1.84 → 12.3 | 0.09 → 6.3 |
| `idle_breathe` (0–6.4 s) | 9.6 → 10.0 | 9.6 → 10.0 | 1.63 → 2.45 | 0.29 → 0.29 |

- Smoothness tool against the baseline: 0 worse, 7 better, all at `hands_on_knees`' seam: its velocity break at each wrap
  172 → 0 px/s (the eye: it arrived at the seam at rest and left it at 145 px/s), the seam's 30 fps jerk 128k → 19k px/s³, the clip's
  worst break 172 → 65 px/s.
- Transition audit: `sit_idle` 1.1 → 0.0 ("nothing moves for 0.63 s at the end before the clip lets go" is gone). `idle_breathe`
  keeps its 1.8 ("nothing moves for 1.07 s"): it is not its seam (that already carried speed), but the clip as a whole, whose fastest
  point moves at 17 px/s against the audit's 15 px/s line for "still". The research's "14 of 14 channels flat at the wrap" for
  `idle_breathe` missed its hand-set slopes; its finding for `sit_idle` and `hands_on_knees` holds.
- Goldens: the Swift player matches the lab within 0.0007 px on all 14 sequences (one new, `v4_cyclic_loops`: `hands_on_knees`
  wrapping twice and released, then `idle_breathe` released 0.05 s before its next wrap) and 144 stills. Changed: the four sequences
  that play `sit_idle`, from its first wrap on (up to 5.2 px), and three stills (`sit_idle` at 0.8 s, 0.96 px; `idle_breathe` at
  1.6 s, 0.23 px).

**Media.** [`1-loop-seams-speed.png`](../specs/ui-mocks/actions/smooth/core/1-loop-seams-speed.png): the fastest point's speed
over two and a half turns of each loop, before (orange) and after (blue), the wraps dashed: `sit_idle` no longer drops to zero
at the seam, `hands_on_knees` no longer drops and jumps. [`1-sit_idle-seam.gif`](../specs/ui-mocks/actions/smooth/core/1-sit_idle-seam.gif):
`sit_idle` in the Home picture, before (原来) and after (循环接缝不停), as the scene plays it (one turn held, then the stand-up).

**For Roger.** The three idles now keep moving through their seams; the look of the loops is otherwise unchanged. One look at the
GIF is enough. `idle_breathe` reads as almost still between its sways by design (its amplitude); item 3 below is the opt-in that adds
a little life to a standing figure.
