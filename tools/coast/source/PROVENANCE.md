# Where the coast's art comes from

Four strips of watercolor scenery, copied byte for byte from `examples/coastal-walk/Journey/` on the branch `codex/recommended-coastal-walk` at `a07aa0f2` (the owner's commits `422abec0` and `a07aa0f2`, 14 December 2026). The owner chose the
look on 25 December 2026 from a sample page made with them (`docs/specs/ui-mocks/coast/`).

| file | what it shows | pixels | bytes | SHA-256 |
| --- | --- | --- | --- | --- |
| `bay.jpg` | the sky, the far hills, the lighthouse and the water | 2172 x 724 | 348,279 | `7298e7fed77b2ef42ab7e94ddf7d706861793273477a2f4f369ecee4e29520a0` |
| `dunes.png` | the low dunes behind the path, transparent over their edge | 1934 x 296 | 302,615 | `365ed05f8ec5507887ecc686c2b117e25dda755710522f6f00c77cb2c4f58252` |
| `path.png` | the path, grass on its far side | 2760 x 264 | 908,485 | `16bac501a4879b2aec82000a9453b44ec62c8d90f766a019672286cab65fd5f2` |
| `bank.png` | the grass in front of his feet | 3094 x 600 | 2,199,461 | `80116a50bc44b7ad87a6bde69b3c8f5e587f77ac45912023290d587f877be1b9` |

**How they were made.** The example's README calls the scenery "concept art for review, including an AI-generated distant watercolor plate": the bay is an AI-made picture. Neither the README nor the commits name the image tool or its
terms, and they do not say how the dunes, the path and the grass were made.

**The owner's yes.** AI-made imagery was allowed for the figure's animation only (D-UI-13, D-UI-21). On 25 December 2026, at about 19:12 Seattle, the owner was asked whether the moving coast, its AI-made distance included, may go into the
app, and answered "海边和新页面放进 app" (the coast and the new pages go into the app): decision D-UI-27 in `docs/specs/ui-design-decisions.md`. The yes covers this coast as he saw it. A second place, another season or a repainted plate is a
new decision.

**Still not recorded.** Which image tool made the bay and under what terms, and how the dunes, the path and the grass were made. Whoever knows writes it here. Until 28 December 2026 the coast was therefore kept out of Release.
Since that day every build carries `App/Coast/` and `Widget/Coast/`: the owner decided that the App Store build is the Beta with the purchase (D-UI-34). So this has to be written here before the first submission (`docs/release/app-store-submission.md`).

The four files stay as they are. `tools/coast/bake.py` makes everything in `App/Coast/` and `Widget/Coast/` from them, and its `check` compares their SHA-256 with this table.
