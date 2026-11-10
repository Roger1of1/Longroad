# Calm hands: five of Home's picks before and after (10 November 2026)

Review media for Roger (captions in Chinese). Roger said "可以" on 10 November 2026 to slowing the fast hand moves of five clips
Home's figure plays as idle picks; these show each one before ("之前", SceneRendering 3.13.0) and after ("现在", 3.14.0) on Home's
figure. Every frame is the app's own pose source (`RigPoseSource`, run by `tools/figure-rig/app-probe` on Linux) at Home's 30 fps,
playing the clip as the DEBUG preview does (`-DVFigureClip`: once from the stand, then standing), drawn with the illustrator's
parts on Home's picture by `tools/watercolor-art/render_figure_home.py`, as a close-up of the figure's canvas at 3 px a point.
Context: the figure-animation handoff, "Calm hands"; the numbers are in `examples/character-parts-lab/clips/TUNING-LOG.md`
(2026-11-10).

| File | Clip | What changed (the largest change of a joint's step in one frame, PSD px; the length) |
| --- | --- | --- |
| `shade_eyes-before-after.mp4` | 手搭凉棚 | the swing up to the brow 0.43 → 0.77 s and the way down 0.53 → 0.73 s (51.6 → 19.8; 3.8 → 4.33 s) |
| `wipe_sweat-before-after.mp4` | 擦汗 | the rise to the brow 0.67 → 0.83 s and the drop after the wipe 0.43 → 0.77 s (74.5 → 19.4; 2.57 → 3.07 s) |
| `yawn-before-after.mp4` | 打哈欠 | the hand's last move to the mouth 0.23 → 0.37 s, its way down a few frames longer (42.6 → 19.2; 4.5 → 4.73 s) |
| `stretch-before-after.mp4` | 伸懒腰 | the arms' first drop after the tremble 0.1 → 0.17 s, their settle a frame longer (32.0 → 19.7; 3.5 → 3.6 s) |
| `scratch_head-before-after.mp4` | 挠头 | the drop from the head 0.33 → 0.4 s, the settle a frame longer (22.1 → 19.1; 3.13 → 3.23 s) |

Made with (from the repository root; the exports are 1.3–2 MB each, kept out of the repository). The "before" exports were made on
`6823efe7` before the change, the "after" ones after it; the seconds cover the slower clip and a little of the breath after it:

```sh
P="tools/figure-rig/app-probe/run.sh"
for spec in shade_eyes:5.2 wipe_sweat:4 yawn:5.6 stretch:4.5 scratch_head:4.2; do
    clip=${spec%%:*}; seconds=${spec##*:}
    $P export-home /tmp/before-$clip.json standing:$seconds --clip $clip    # on 6823efe7; /tmp/after-$clip.json after it
done
for clip in shade_eyes wipe_sweat yawn stretch scratch_head; do
    python3 -I tools/watercolor-art/render_figure_home.py --poses /tmp/before-$clip.json /tmp/after-$clip.json --labels 之前,现在 \
        --zoom --scale 3 --crf 28 --out docs/specs/ui-mocks/figure-calm-hands/$clip-before-after.mp4
done
```
