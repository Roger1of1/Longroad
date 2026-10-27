# Yellow pad mock-ups, v2 (27 October 2026)

Roger's sketch of 27 October (`roger-sketch/`, drawn over screenshots of the app as built) worked out as mock-ups. Open
`index.html`: it is self-contained and has four tabs (Home, Detail page, Comparisons, Rules and build). Phone-sized PNGs
at 2x are in `png/`; the first round is kept in `png/v1/`. All data is example data from the UI-test fixture.

## What Roger asked for

- **The sketch:** "To emphasise the information, change the other parts to a yellow notebook background paper; the
  Start focus button at the bottom left is a bit abrupt — refine it away."
- **After v1, first answer:** no highlighter, only "the box effect" (white pieces on the pad).
- **After v1, second answer:** "The yellow I marked was only an example — it should look like a real yellow notebook.
  The current contrast is too abrupt and not natural at all. I want pale yellow paper as the main background, the white
  pieces as the visual centre of gravity. The picture should sit sunk into the yellow paper, with a shadow. The small
  paper pieces can also get a little shadow, for a sense of depth. The UI is still too fragmented and unnatural."

## What v2 changes

| | v1 | v2 |
|---|---|---|
| Pad | saturated yellow `#F5E8B2` | pale cream-yellow `#FAF3D7`, grid kept |
| Pieces | white scraps, torn edges, flat | off-white `#FFFDF8`, gently deckled, lifted by a two-layer soft shadow |
| Separation | colour contrast | depth: shadows, and the recess |
| Picture | on its own white scrap | sunk into the pad, in a shallow well |
| Home | 4 scraps (picture, verdict, two actions) | the well, plus 2 pieces (verdict; the two actions on one strip) |
| Notes open | 4 more scraps | the entries unfold on the verdict's piece, with printed rules |
| Detail page | 6 scraps | 3 pieces; the data source sits on the sheet |

Unchanged: no highlighter (the date, "Today", the slope title and "High confidence" stay plain), Start focus as the
pen-outlined button (S1), and every D-UI-14 mark (the ring on today's tier, the double underline under the value, the
pencil chart, the margin notes).

## Recommendations

1. **Pad: the pale cream-yellow, with the faint grid rather than ruled lines.** Ruled lines say "legal pad" more loudly.
   But Home's text doesn't sit on a 24-pt rhythm (the verdict is 36 pt tall, the summary 23 pt), so the lines would
   cross the words (`compare-pad-grid-ruled.png`). Keep ruling for pages whose text sits on the lines, as the index
   cards already do.
2. **Pieces: fewer, larger, and separated by depth.**
   - Off-white, only slightly whiter than the pad, with gently deckled edges.
   - A tight contact shadow plus a wide, warm ambient shadow.
   - On Home: one piece for the verdict, which Notes unfolds onto, and one small strip holding both actions. One strip
     reads as a single place to act; v1's two separate scraps looked scattered.
   - On the detail page: three pieces.
3. **The picture: recessed into the pad.**
   - It sits in a shallow well. The well's floor is a shade below the pad, the walls cast a shadow along the top and
     left, and the lower-right lip catches the light.
   - The painting keeps its own ragged wash edge (the P1 masks, unchanged). It blends normally, not multiplied, so its
     colours stay exact.
   - I kept the wash edge rather than simplifying it, for two reasons: Roger accepted it on 26 October, and the strip
     of floor it leaves is where the wall shadow shows best.

## Frames (`png/`)

| PNG | What it shows |
|---|---|
| `home-en-light.png` | **Home, v2.** The pale pad, the well, the verdict piece (it covers the margin rule, so "Today" stays in the margin on the pad), and the action strip with Start focus (S1) and How do you feel? |
| `home-zh-light.png` | The same in Chinese: PingFang SC for the words (Noto Sans SC stands in), Alegreya's lining figures for the digits. |
| `home-en-dark.png` | The night pad. The pieces are a step lighter and the well a step darker. Shadows are darker and softer, and a faint lighter lip replaces the highlight. |
| `home-notes-open-en-light.png` | Home scrolled with Notes open. The four entries are on the verdict's piece, with printed rules between them; their icons stay in the margin on the pad. |
| `slope-detail-en-light.png`, `slope-detail-en-dark.png`, `slope-detail-zh-light.png` | The slope detail sheet at full length (the apricot tick on the frame in `index.html` marks the first screen). Three pieces: the headline (title, tiers, value, confidence), the facts (usual range, sleeping heart rate) and the chart (last 28 nights, how it's figured). The data source is on the sheet. |
| `compare-v1-v2.png` | v1 Home next to v2 Home. |
| `compare-pad-grid-ruled.png` | The grid pad next to a ruled (legal-pad) pad. |
| `v1/` | The first round, kept for reference: saturated pad, torn scraps, P-A/P-B and S1/S2 comparisons. |

## Rules

### Tokens

The values go into the existing colour sets, except the new ones marked "new". Source of truth:
`tools/notebook-icons/tokens.json` → `Shared/Notebook.xcassets/NotebookColor`.

| Token | Light | Dark | Role |
|---|---|---|---|
| `paper` | `#FAF3D7` | `#28251D` | The pad, on every page. Today's values are `#F4F5F1` / `#1D222D`. |
| `sheet` | `#FBF5DE` | `#2E2B22` | Detail sheets and other sheets: the pad one step lighter. |
| `piece` (new) | `#FFFDF8` | `#36332A` | The white pieces. In dark, a step lighter than the pad. |
| `piece-fringe` (new) | 0.6 | 0.5 | Opacity of the deckle's fibre band. |
| `piece-contact-1`, `-2` (new) | `rgba(110,82,30,0.13)`, `rgba(110,82,30,0.06)` | `rgba(0,0,0,0.34)`, `rgba(0,0,0,0.16)` | The contact shadow: the piece's outline drawn 0.6 pt and 1.4 pt lower, without blur. |
| `piece-ambient` (new) | `rgba(125,95,40,0.17)` | `rgba(0,0,0,0.5)` | Tint of the ambient shadow image. |
| `piece-lip` (new) | none | `rgba(255,240,210,0.08)` | Dark only: the outline drawn 0.6 pt higher, under the piece, as a faint lighter top edge. |
| `well-floor` (new) | `#F3EFE4` | `#211E17` | The well's floor, a shade below the pad, because a recess catches less light. |
| `well-shadow` (new) | `rgba(96,70,28,0.5)` | `rgba(0,0,0,0.72)` | Tint of the walls' shadow mask. Peak about 0.39 in light and 0.55 in dark. |
| `well-lip` (new) | `rgba(255,255,255,0.9)` | `rgba(255,238,205,0.11)` | Tint of the lit lower-right lip. |
| `grid` | unchanged, `rgba(111,127,166,0.085)` | `rgba(240,222,160,0.05)` | The 15-pt grid, on the pad only. |
| `ruled` (variant only) | `rgba(105,130,178,0.2)` | `rgba(240,222,160,0.08)` | 24-pt ruling, if the ruled pad is ever chosen. |
| `margin`, `margin-sheet` | `rgba(220,112,100,0.45)`, `0.32` | `rgba(190,100,86,0.6)`, `0.45` | The double margin rule: two 1-pt lines in a thin, soft red. The scarf stays the only strong red. |
| `ink-2`, `ink-3` | unchanged | `#B2B0A6`, `#9A978C` | Night greys, warmed for the olive pad (they were `#A9AEB8`, `#9097A4`). |
| `rule` | `#E6E0CF` | `#4A463B` | Printed rules inside a piece. |
| `wash-band` | unchanged | `#4A4738` | The usual-range band, warmed so it reads on the night piece. |

`ink`, `pen`, the data washes and the painting are unchanged.

### The pieces

**Grouping:**

- **Home:**
  - One piece holds the verdict, the summary and Notes ›. When Notes opens, the four entries unfold on that same piece,
    with a printed rule (`rule`, 1 pt, on the 72-pt text column) above each entry.
  - One small strip holds both actions.
- **Detail page:**
  - Three pieces: the headline (title, tiers, value, confidence), the facts (usual range, then a rule, then sleeping
    heart rate) and the chart (last 28 nights, then a rule, then how it's figured).
  - The header and the data source stay on the sheet.

**Box:**

- From x = 56 pt, just covering the double margin rule, to the well's right edge (x = 394 pt).
- Text stays on the 72-pt column.
- There are 14–18 pt of pad between pieces, so the shadows have room.

**Edge, deckled** (seeded, from `src/deckle.py`):

- The edge combines three movements:
  - a slow wander of 0.55 pt, with a 90-pt wavelength;
  - lumps of 0.35 pt, at 16 pt;
  - fibre steps of 0.3 pt every 0.9–2.2 pt.
- 90% of the edge lies within ±0.6 pt of the box, and none of it beyond ±1.1 pt. (v1's torn edge reached ±2.85 pt.)
- Each corner has its own radius, between 3 and 6 pt.
- A fringe 0.3–1.0 pt wide runs outside the edge, at `piece-fringe` opacity.

**Shadow, in two layers:**

| | Contact | Ambient |
|---|---|---|
| Light | the outline 0.6 pt down in `piece-contact-1` and 1.4 pt down in `piece-contact-2`; no blur | a rounded rectangle blurred at σ 7 pt, 4 pt down, spread −2 pt, in `piece-ambient` (warm) |
| Dark | same offsets, black | σ 10 pt, 6 pt down, spread −2 pt, black at 0.5; plus `piece-lip` on the top edge |

### The well

- **Frame:** the app's picture frame, unchanged: 386 × 428 pt at x = 8, with its top at 100 pt. On other iPhones it is
  (screen width − 16) wide at the same aspect.
- **Shape:** corners round to 7 pt. The well's edge is a clean cut, not deckled.
- **Layers, bottom to top:**
  1. `well-floor`;
  2. the painting, with the P1 masks and the rim unchanged, blended normally in both appearances;
  3. `well-shadow`;
  4. `well-lip`.
- **Light comes from the top left:**
  - Only the top and left walls cast shadow: a cast shadow 2 pt right and 3.2 pt down at σ 5 pt, and a crisp edge
    shadow 0.4 pt right and 0.7 pt down at σ 0.7 pt. (A plain inset shadow would also darken the lit walls, so the
    shadow mask leaves them out.)
  - The lower and right walls are lit: a lip 1.3 pt wide just outside them.
  - Dark: σ 6.5 pt, a lip 1.1 pt wide.
- **What shows:** 1–16 pt of floor between the wash edge and the wall, which is where the shadow reads best.
- **Below:** the verdict piece starts 14 pt under the well, at 542 pt.

### Start focus and How do you feel?

- **Start focus (S1):**
  - Uses the outlined style of the primary button, in both appearances.
  - 50 pt tall, corner radius 5, padding 14 / 19.
  - The `focus` icon at 24 pt, and the label in Alegreya Sans Medium 17.
  - Icon, label and the 1.5-pt outline are all in `pen`. Pressed, it fills with `pen-wash`.
  - End focus takes the same place.
- **The strip:**
  - One piece, 66 pt tall, from x = 8 to 394 pt.
  - Start focus sits 8 pt in from the left.
  - How do you feel? sits at the right: pen, Medium 16, with a 22-pt icon.
- **Sizes:**
  - Every tap target is at least 44 pt.
  - When the row no longer fits, the two actions stack on the same strip (`RowOrColumnLayout`), and the strip grows.

## Contrast, measured

WCAG 2.x ratios, computed from the tokens by `src/build.py` (the build prints them, and the Rules tab shows them).

| Pair | Light | Dark |
|---|---|---|
| Date, "Today", stamps (ink-2) on the pad | 6.1:1 | 7.0:1 |
| ink-2 where a grid line crosses | 5.6:1 | 6.2:1 |
| ink-2 in a piece's shadow on the pad | 5.5:1 | 7.9:1 |
| Headings (ink) on the pad | 12.6:1 | 12.2:1 |
| Pen blue on the pad | 7.7:1 | 7.1:1 |
| ink-2 on the sheet | 6.3:1 | 6.5:1 |
| Verdict, titles, values (ink) on a piece | 13.8:1 | 10.1:1 |
| Summary, captions, labels (ink-2) on a piece | 6.7:1 | 5.8:1 |
| Notes ›, Start focus, links (pen) on a piece | 8.4:1 | 5.9:1 |
| ink-3 on a piece (drawn marks only; non-text, needs 3:1) | 5.2:1 | 4.3:1 |
| Start focus outline (non-text, needs 3:1) | 8.4:1 | 5.9:1 |
| A piece against the pad, colour alone | 1.09:1 | 1.21:1 |

Every text pair passes 4.5:1. The last row is low on purpose, as Roger asked: depth separates the pieces from the pad,
not colour. The pieces group content and are not controls. The one control on a piece, Start focus, has its own 8.4:1
outline.

## How the app builds it (static layers only)

Every layer is a static shape or an image made once, and no blur runs in the app.

- **Pad:** new values in the existing colour sets. `NotebookPaper`, `GridLines` and `MarginRule` are unchanged. The
  ruled variant, if ever wanted, is today's `RuledLines`.
- **Piece outline:**
  - A `DeckledPaper(seed:)` `Shape` walks the rounded rectangle's perimeter and offsets each point along the normal by
    the tables in `assets/deckle-profiles.json`.
  - `src/deckle.py` makes the tables once: 12 seeded profiles of 2,048 samples at 1 pt, stored as base64 int8 in
    0.05-pt steps (65 KB).
  - `path(in:)` runs only when the size changes. The mock draws the same outlines from the same file.
- **Piece, one modifier:** `.notebookPiece(seed:)` draws behind the content, bottom to top:
  1. the ambient shadow: `Image("piece-ambient").resizable(capInsets:)`, a pre-blurred 9-slice tinted with
     `piece-ambient` and placed with the offset and spread above;
  2. the two contact copies of the outline;
  3. in dark, the lip copy;
  4. the fringe;
  5. the body.

  The 9-slice keeps its corners and stretches its edges and middle, so one small image fits any piece. The deckle
  doesn't need to show in a shadow blurred this much. Seeds are fixed per place: verdict 1, actions 4, detail pieces 3,
  6 and 8.
- **Well:**
  - Today's `HomePicture`, with a `well-floor` rounded rectangle under it. Its blend becomes `.normal` in both
    appearances (today: `.multiply` in light).
  - On top, two template images drawn once: `well-shadow` and `well-lip`. Each is 4 pt larger than the frame on every
    side and tinted by its token.
  - The frame's aspect is fixed, so one pair per appearance stretches to every iPhone, as the wash masks do.
  - The animated picture composites under a static image. That is a plain alpha blend, with no per-frame filter.
- **Assets** (`assets/`, @2x alpha masks, made by `src/depth.py`):

  | File | Size | Notes |
  |---|---|---|
  | `piece-ambient-light@2x.png`, `-dark@2x.png` | 92 × 92 pt / 110 × 110 pt | 9-slice caps 45 / 54 pt |
  | `well-shadow-light@2x.png`, `-dark@2x.png` | 394 × 436 pt | |
  | `well-lip-light@2x.png`, `-dark@2x.png` | 394 × 436 pt | |

  The app would generate them in `tools/watercolor-art` with a port of `src/depth.py` (numpy and Pillow, like
  `build_wash_masks.py`). They would ship as image sets with Any and Dark appearances, and `deckle-profiles.json` as a
  bundle resource.
- **Detail pages:**
  - `DetailSheetFrame` keeps its header on the sheet.
  - Sections are grouped into three `.notebookPiece` blocks, with a `NotebookRule` between the parts inside a block.
  - The `DetailRuleLine`s between the old sections go.
  - The data source block stays on the sheet.
- **Reduce Transparency:** the fringe draws at full opacity, and the shadows stay (they are not transparency effects).

## Limitations

- **Stand-in fonts.** SF Pro (only in the status bar here) and PingFang SC cannot be embedded, so Inter and Noto Sans
  SC stand in for them.
- **The picture is not a device screenshot.** `src/picture.py` composes it from the app's own watercolor pieces. In the
  mock, the masks are CSS `mask-image`, and the ambient shadow is CSS `border-image` with the same 9-slice.
- **Layout follows the app as built** (26 October screenshots), re-created in HTML, so spacing can differ by a point or
  two.
- **Not covered:**
  - Notes open in Chinese and in dark.
  - The other detail pages (weather, today's road, body age). They follow the same grouping idea.
  - Dynamic Type sizes, and the stacked action strip.
  - Widgets, the Live Activity and onboarding on the pad.
- **New tokens need checking.** The dark `ink-2`/`ink-3`, the warmed `rule`/`wash-band` and the new piece and well
  tokens need the checks `NotebookColorTests` runs, including increased-contrast values, before they ship. The
  well-floor and shadow strengths were tuned by eye on a laptop screen and are worth one look on a phone.
- **Two PNGs are slightly reduced.** `compare-v1-v2.png` drops two bits per channel to stay under 1 MB
  (`src/shrink.py`), invisible at this size. Its v1 half is that PNG from `png/v1/`, re-encoded as a JPEG inside
  `index.html`.

## Rebuild

```sh
python3 src/build.py --cache /some/tmp/dir             # Pillow, numpy, fontTools + brotli; network for the stand-in fonts
                                                       # (also runs deckle.py and depth.py, writing assets/)
NODE_PATH=$(npm root -g) node src/render.js [home ...] # Playwright + Chromium; writes png/*.png (optional name prefixes)
python3 src/shrink.py                                  # keeps every PNG under 1 MB
```

`src/` started as a copy of `../home-clarity/src/`. `picture.py`, `edges.py` and `marks.py` are unchanged;
`build.py`, `template.html` and `render.js` are adapted. `deckle.py` (v1's torn-edge generator with gentler numbers),
`depth.py` and `shrink.py` are new. The recommendation on the Home tab comes from `src/recommendation.txt`.
