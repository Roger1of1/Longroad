# Characters: review sheets

30 October 2026, branch `claude/character-rig`. Other bodies on the figure's rig, playing every clip in
`examples/character-parts-lab/clips/` and every pose in `clips/poses.json`, retargeted to their proportions
([handoff](../../../handoffs/characters.md); the rules in `clips/FORMAT.md`, "Characters and retargeting").

**The bodies here are TEST-ONLY**: `test_elder` and `test_child` are made by `tools/make_test_bodies.py` from the illustrator's
first PSD parts by deterministic transforms (scaled about the joints; the elder's chest turned 14° forward at the waist). They prove
the platform; they are not art, never shipped, and no AI imagery is involved. A real older or younger figure comes from the
illustrator.

| File | Shows |
| --- | --- |
| `test_elder-clips.jpg`, `test_child-clips.jpg` | Every clip, six frames across it, on the body; the reference figure (young) as the light silhouette behind, at the same scale. |
| `test_elder-poses.jpg`, `test_child-poses.jpg` | Every pose of `clips/poses.json` (held as a clip), the same way. Seated poses have no seat: the pose library has none. |
| `walks.jpg` | Each body's walk at eight phases of one cycle: young (C), child (`child`), elder (`older`), Steady, level ground. |
| `walks.gif`, `sit_down.gif` | The three side by side at 30 fps: walking two cycles; sitting down on a stone sized to each body (the elder's clips play 15 % slower). |

Each body's own contact image (the parts at rest with the pivots and the skeleton, and eight key poses) is
`examples/character-parts-lab/characters/<id>/check.jpg`.

Regenerate (Node with Playwright and Chromium, ffmpeg):

```sh
cd examples/character-parts-lab
node tools/character_check.js sheets ../../docs/specs/ui-mocks/characters
/usr/bin/python3 tools/character.py check test_elder      # and test_child, young: characters/<id>/check.jpg
```

Rendered on Linux Chromium (SwiftShader); colours and edges can differ slightly from Safari and the app.
