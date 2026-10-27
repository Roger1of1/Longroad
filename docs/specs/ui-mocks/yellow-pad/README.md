# Yellow pad mock-ups, v3 (27 October 2026)

Roger's sketch of 27 October, worked out as mock-ups. The sketch is in `roger-sketch/`, drawn over screenshots of the
app as built. The decision record is D-UI-15 in [ui-design-decisions.md](../../ui-design-decisions.md).

- **`index.html`** is self-contained, with four tabs: Home, Detail page, Comparisons, and Rules and build.
- **`png/`** holds the v3 phone-sized PNGs at 2x.
- **`png/v2/`** and **`png/v1/`** keep the earlier rounds.

All data is example data from the UI-test fixture.

## What Roger asked for

1. **The sketch:** "To emphasise the information, change the other parts to a yellow notebook background paper; the
   Start focus button at the bottom left is a bit abrupt — refine it away."
2. **After v1:**
   - No highlighter, only "the box effect".
   - "It should look like a real yellow notebook. The contrast is too abrupt; the UI is too fragmented."
3. **After v2** (this round): "The yellow still feels fluorescent; make it vintage. Don't put a square box around the
   dug-out picture, keep only the dug-out trace, or the two overlap. The white islands needn't be square; when Notes
   opens they shouldn't be joined, and the icons on the left should be white too; make unity and separation neat."
4. **On v3** (27 October 2026): "a，卡片里面，可以". Pad A, the icons inside the cards, and the rest approved.

## What v3 changes

| | v2 | v3 |
|---|---|---|
| Pad | pale lemon `#FAF3D7`, blue-grey grid | aged paper `#F2EBDA` (pad A, Roger's choice), faint static grain, warm grey-brown grid, faded red margin |
| Picture | in a rectangular well with its own floor | dug out along the painting's own wash edge; no box, no floor |
| Pieces | gently deckled, small corners (3–6 pt) | round-cornered cards: one 16-pt radius, smooth hand-cut edges |
| Alignment | pieces 56–394 pt | Home cards all 16–386 pt; detail cards 56–386 pt; 12 pt apart everywhere |
| Notes open | entries joined on one sheet with rules | one card per entry, the icon inside the card on white |
| Action strip | square-ish strip | the same strip with round corners; the Start focus outline concentric (8 pt) |

The rest is unchanged:

- No highlighter.
- Start focus is the pen-outlined button (S1).
- The D-UI-14 marks stay: the ring on today's tier, the double underline, the pencil chart and the margin notes.
- The detail page keeps three cards, with the data source on the sheet.

## Decisions (Roger, 27 October 2026)

1. **Pad A, "aged cream": `#F2EBDA`, with sheets at `#F5EFE1`.** v3 had recommended B, "old notebook" (`#EEE4CC`),
   for its warmer age; Roger chose the paler A.
   - A is still clearly aged paper: low in chroma, with its hue at warm ochre (42°) rather than lemon, and the faint grain.
   - It also gives text the most room. Secondary text keeps 5.1:1 even on a grid line under the darkest grain (B: 4.8,
     C: 4.4).
   - C, "parchment" (`#E8DBBD`), read as brown on a phone and dimmed the sky.
   - See `png/compare-pads.png`.
2. **Notes icons inside the cards.** Each entry's card is wide enough to hold its icon, so icon and words form one white
   object, on the same edges as the verdict card and the action strip. The rejected alternative, a small white chip per
   icon in the margin, stays in `png/compare-notes-icons.png`.
3. **The rest as proposed:**
   - The recess follows the painting's own wash edge, with no box and no floor.
   - Round-cornered cards line up on shared edges, 12 pt apart.
   - Start focus is the pen-outlined button on one rounded strip.
   - No highlighter.
4. **The night pad stays `#2A241C`.** It was derived as a warm deep brown at about 34° hue, not from B's lightness. A
   and B share the same hue (42°), so choosing A implies no change.

## Frames (`png/`)

| PNG | What it shows |
|---|---|
| `home-en-light.png` | **Home, v3.** The aged pad and the recessed painting. The verdict card has "Today" inside it, in its own left column. The action strip holds Start focus and How do you feel?. |
| `home-zh-light.png` | The same in Chinese: PingFang SC for the words (Noto Sans SC stands in), Alegreya's lining figures for the digits. |
| `home-en-dark.png` | Aged night paper, a warm deep brown. The cards are a step lighter, the shadows darker and softer, and a faint lighter lip replaces the highlight. |
| `home-notes-open-en-light.png`, `home-notes-open-en-dark.png` | Notes open: the verdict card, then one card per entry with its icon inside. All share the same edges and sit 12 pt apart. |
| `slope-detail-en-light.png`, `slope-detail-en-dark.png`, `slope-detail-zh-light.png` | The slope detail sheet at full length. Three round cards: the headline (title, tiers, value, confidence), the facts (usual range, sleeping heart rate) and the chart (last 28 nights, how it's figured). The data source is on the sheet. |
| `compare-pads.png` | Three aged-paper candidates, each with the painting and the verdict card. A was chosen; B had been recommended. |
| `compare-notes-icons.png` | Notes open, the icon inside the card (chosen) against the icon on its own chip. |
| `compare-v2-v3.png` | v2 Home next to v3 Home. |

## Rules

### Tokens

The values go into the existing colour sets, plus the new tokens marked "new". The source of truth is
`tools/notebook-icons/tokens.json`, which builds `Shared/Notebook.xcassets/NotebookColor`.

| Token | Light | Dark | Role |
|---|---|---|---|
| `paper` | `#F2EBDA` | `#2A241C` | The aged pad, pad A (Roger's choice), on every page. Before D-UI-15: `#F4F5F1` / `#1D222D`; v2: `#FAF3D7`. |
| `sheet` | `#F5EFE1` | `#30291F` | Detail sheets: the pad one step lighter. |
| `paper-grain` (new image) | 240-pt tile | 240-pt tile | Faint mottling, grain and fibres. Warm brown where darker, warm white where lighter. At most 8% alpha in light and 10% in dark; about 1% on average. |
| `piece` (new) | `#FCF9F1` | `#3A332A` | The cards: a warm white; in dark, a step lighter than the pad. |
| `piece-contact-1`, `-2` (new) | `rgba(96,72,36,0.14)`, `rgba(96,72,36,0.06)` | `rgba(0,0,0,0.34)`, `rgba(0,0,0,0.16)` | Contact shadow: the card's outline 0.6 pt and 1.4 pt down, no blur. |
| `piece-ambient` (new) | `rgba(110,84,44,0.18)` | `rgba(0,0,0,0.5)` | Tint of the ambient 9-slice. |
| `piece-lip` (new) | none | `rgba(255,238,205,0.08)` | Dark only: the outline 0.6 pt up, under the card, as a faint lighter top edge. |
| `recess-shadow` (new) | `rgba(84,62,30,0.42)` | `rgba(0,0,0,0.7)` | Tint of the recess shadow mask. Replaces v2's `well-shadow`. |
| `recess-lip` (new) | `rgba(255,252,240,0.85)` | `rgba(255,236,200,0.12)` | Tint of the lit lip. Replaces v2's `well-lip` (v2's `well-floor` is gone too). |
| `grid` | `rgba(120,96,62,0.09)` | `rgba(235,212,170,0.05)` | The 15-pt grid in a faded warm grey-brown, not blue. Not drawn on cards. |
| `margin`, `margin-sheet` | `rgba(176,86,72,0.38)`, `0.28` | `rgba(168,84,68,0.55)`, `0.42` | The double margin rule: two 1-pt lines, faded red. |
| `ink-2` | `#4D5566` (was `#525B6C`) | `#B5B0A4` (was `#A9AEB8`) | Secondary text. Light is a hair darker, so text on the grainy pad keeps 4.5:1; dark is warmed for the brown paper. |
| `ink-3` | `#5F6677` (not `#646C7E`) | `#9C978B` (was `#9097A4`) | Time stamps (text on the pad and the sheet), chevrons, pending icons and dashes. The earlier light value `#646C7E` is only 4.43:1 on pad A, so the app keeps `#5F6677`: 4.84:1 on the pad and 5.0:1 on the sheet. |
| `rule` | `#E4DCC8` | `#4C4539` | Printed rules inside a card. |
| `wash-band` | unchanged | `#4C4637` | The usual-range band, warmed for the night card. |

`ink`, `pen`, the data washes and the painting are unchanged.

### The cards

- **Shape:**
  - One corner radius everywhere: 16 pt. The Start focus outline inside the strip uses 8 pt, so it stays concentric.
  - The edge is a smooth hand-cut line from `src/cardedge.py`: a 0.3-pt wander at a 110-pt wavelength and a 0.12-pt
    ripple at 24 pt. 90% of the edge is within ±0.25 pt, and none beyond ±0.4 pt.
  - No fibre steps; a 0.15–0.35-pt fringe at 0.5 opacity.
- **Shadow, in two layers:**

  | | Contact | Ambient |
  |---|---|---|
  | Light | outline 0.6 pt and 1.4 pt down, no blur | σ 7 pt, 4 pt down, spread −2, warm tint |
  | Dark | same offsets | σ 10 pt, 6 pt down, plus the lip |

  Small chips (the alternative's 38-pt icon chips) get the contact shadow only.
- **Home:**
  - The verdict card, each Notes entry's card and the action strip all run from 16 to 386 pt, with 16-pt gutters.
  - "Today" and the entry icons sit inside each card, in its left column (16–60 pt, centred at 38).
  - The text stays on the 72-pt column, with 16 pt of card to its right.
- **Detail page:** three cards from 56 to 386 pt, 16 pt either side of the 72–370 text column. The header and the data
  source stay on the sheet.
- **Gaps:** 12 pt between cards everywhere. The verdict card starts 12 pt below the picture's frame.
- **Never joined:** when Notes opens, each entry is its own card, with no printed rules between entries.

### The recess (the picture)

- **No box.** The rectangular well, its floor and the frame are gone. The painting keeps its own ragged wash edge and
  rim (the app's `wash-edge` and `wash-rim`, unchanged) and blends normally onto the paper in both appearances.
- **Dug out along the edge.** Two masks are made from `App/Assets.xcassets/wash-edge.imageset/wash-edge@2x.png`. The
  edge is taken at the mask's middle alpha (0.35–0.65, smoothed), so its faint bleed halo is ignored.
- **Shadow, inside the shape along its top and left** (light from the top left), with two parts:
  - a cast shadow 2 pt right and 3 pt down at σ 4.5 pt, weighted 0.85;
  - a crisp edge shadow 0.5 pt right and 0.8 pt down at σ 0.8 pt, weighted 0.6.
- **Directional.** Each shadow is the blurred outside, shifted toward the light, minus the blurred outside in place.
  Only walls facing away from the light cast it, so the shape's lit lower and right edges stay clear. A plain inset
  shadow would darken them too.
- **Lip:** 1.3 pt wide, just outside the shape's lower and right edges.
- **Dark:** σ 6 pt with a deeper tint, and a 1.1-pt lip in faint warm light.
- **Size:** both masks are the frame's size, 386 × 428 pt (772 × 856 px at 2x). They stretch with the wash masks to
  every iPhone, where the frame is the screen width − 16 at the same aspect.

### Start focus and How do you feel?

- **Start focus** is the pen-outlined button (S1):
  - 50 pt tall, padding 14 / 19, corner radius 8.
  - The `focus` icon at 24 pt; the label in Alegreya Sans Medium 17.
  - Icon, label and the 1.5-pt outline are all in `pen`. Pressed: a `pen-wash` fill.
- **The strip:** one round-cornered card, 66 pt tall, from 16 to 386 pt, holding both actions.
- **How do you feel?** sits at the right of the strip: pen, Medium 16, with a 22-pt icon.
- **Sizes:** every tap target is at least 44 pt. When the row no longer fits, the two actions stack on the same strip,
  and it grows.

## Contrast, measured

WCAG 2.x ratios on pad A, computed from the tokens by `src/build.py`; the build prints them and the Rules tab shows
them. The worst case on the pad puts text on a grid line under the paper grain's darkest fleck, read from the tile itself.

| Pair | Light | Dark |
|---|---|---|
| Date, header label (ink-2) on the pad | 6.3:1 | 7.1:1 |
| ink-2 on a grid line under the darkest grain | 5.1:1 | 6.7:1 |
| ink-2 in a card's shadow on the pad | 5.6:1 | 7.9:1 |
| Headings (ink) on the pad | 11.8:1 | 12.3:1 |
| Pen blue on the pad | 7.2:1 | 7.2:1 |
| ink-2 on the sheet | 6.5:1 | 6.6:1 |
| Time stamps (ink-3) on the pad | 4.8:1 | 5.3:1 |
| Time stamps (ink-3) on the sheet | 5.0:1 | 4.9:1 |
| Verdict, titles, values (ink) on a card | 13.3:1 | 10.0:1 |
| Summary, "Today", labels (ink-2) on a card | 7.1:1 | 5.8:1 |
| Notes ›, Start focus, links (pen) on a card | 8.1:1 | 5.8:1 |
| Icons (ink) on a card (non-text, needs 3:1) | 13.3:1 | 10.0:1 |
| Chevrons, dashes (ink-3) on a card (non-text, needs 3:1) | 5.5:1 | 4.3:1 |
| A card against the pad, colour alone | 1.13:1 | 1.23:1 |

Every text pair passes 4.5:1. The last row is low on purpose: depth separates the cards from the paper, not colour.

`ink-3` is text on the pad and the sheet (time stamps), so it needs 4.5:1 there. On pad A:

| `ink-3` value | On the pad | On the sheet |
|---|---|---|
| `#646C7E`, the earlier value | 4.43:1 (below 4.5) | 4.59:1 |
| `#5F6677`, as the app keeps | 4.84:1 | 5.01:1 |

The three pad candidates in the light worst case for `ink-2`:

| Pad | Ratio |
|---|---|
| A (chosen) | 5.1:1 |
| B | 4.8:1 |
| C | 4.4:1 (below 4.5) |

## How the app builds it (static layers only)

Every layer is a static shape, or an image made once; no blur or filter runs in the app.

- **Pad:** new values in the existing colour sets. `NotebookPaper` gains one layer between the colour and the grid,
  drawn once: `Image("paper-grain").resizable(resizingMode: .tile)`. `GridLines` and `MarginRule` are unchanged apart
  from their colours.
- **Card outline:** a `CardPaper(seed:)` `Shape` walks the 16-pt rounded rectangle's perimeter and offsets each point by
  the tables in `assets/card-edge-profiles.json`.
  - `src/cardedge.py` writes the tables: 12 seeded profiles, 2,048 samples at 1 pt, int8 in 0.05-pt steps (65 KB).
  - `path(in:)` runs only when the size changes.
  - At ±0.4 pt, `RoundedRectangle(cornerRadius: 16, style: .continuous)` is an acceptable fallback if the tables feel
    like too much.
- **One modifier,** `.notebookPiece(seed:)`, draws behind the content, bottom to top:
  1. the ambient shadow, `Image("piece-ambient").resizable(capInsets:)` (a 9-slice), tinted;
  2. the two contact copies of the outline;
  3. in dark, the lip copy;
  4. the fringe;
  5. the body.

  Seeds are fixed per place: verdict 1, actions 4, the Notes entries 7–10, the detail cards 3, 6 and 8.
- **Picture:** today's `HomePicture`, with two changes:
  - Its blend becomes `.normal` in light too.
  - An overlay of two template images goes on top, drawn once: `wash-recess-shadow` and `wash-recess-lip`, stretched to
    the frame like `wash-edge` and tinted by their tokens.

  The animated picture composites under static images, with no per-frame filter.
- **Notes:**
  - `HomeEntries` gives each entry its own `.notebookPiece`, 12 pt apart, with the icon in the card's left column.
  - The `NotebookRule`s between entries go.
- **Detail pages:** three `.notebookPiece` blocks at 56–386 pt, with a `NotebookRule` between the parts inside a block.
- **Assets** (`assets/`, @2x). The app would make @2x and @3x in `tools/watercolor-art` with ports of `src/depth.py`
  and `src/paper.py` (numpy and Pillow, like `build_wash_masks.py`), shipping light and dark as Any and Dark
  appearances:

  | File | Size | What it is |
  |---|---|---|
  | `wash-recess-shadow-light@2x.png`, `-dark@2x.png` | 772 × 856 px | recess shadow alpha mask |
  | `wash-recess-lip-light@2x.png`, `-dark@2x.png` | 772 × 856 px | recess lip alpha mask |
  | `piece-ambient-light@2x.png`, `-dark@2x.png` | 92 / 110 pt square | 9-slice, caps 45 / 54 pt |
  | `paper-grain-light@2x.png`, `-dark@2x.png` | 480 × 480 px | seamless RGBA tile |
  | `card-edge-profiles.json` | 65 KB | a bundle resource |

## Limitations

- **Stand-in fonts.** SF Pro (only in the status bar here) and PingFang SC cannot be embedded, so Inter and Noto Sans
  SC stand in for them.
- **The picture is not a device screenshot.** `src/picture.py` composes it from the app's own watercolor pieces. In the
  mock, the masks are CSS `mask-image`, and the ambient shadow is CSS `border-image` with the same 9-slice.
- **Layout follows the app as built** (26 October screenshots), re-created in HTML, so spacing can differ by a point or
  two.
- **Not covered:**
  - Notes open in Chinese.
  - The other detail pages (weather, today's road, body age). They follow the same rules.
  - Dynamic Type sizes, and the stacked action strip.
  - Widgets, the Live Activity and onboarding on the new pad.
- **Grain on the cards.** The cards carry no grain: they read as clean white card. If they look too digital on a phone,
  the same tile at half strength would be the next step.
- **Needs a test run and a check on a phone.**
  - The darker light `ink-2` affects the whole app. The app's tokens already carry pad A, `ink-2` `#4D5566` and `ink-3`
    `#5F6677`; the mock matches them.
  - The warmed dark tokens and the new card and recess tokens need the `NotebookColorTests` checks, including
    increased-contrast values.
  - I tuned the grain, shadow and lip strengths by eye on a laptop; they deserve a look on a phone.
- **Some PNGs are slightly reduced to stay under 1 MB** (`src/shrink.py`). The change is invisible at this size.
  - `compare-pads.png` drops one bit per channel.
  - `compare-v2-v3.png` drops two bits per channel.
  - The v2 half of `compare-v2-v3.png` is `png/v2/home-en-light.png`, re-encoded as a JPEG inside `index.html`.

## Rebuild

```sh
python3 src/build.py --cache /some/tmp/dir             # Pillow, numpy, fontTools + brotli; network for the stand-in fonts
                                                       # (also runs cardedge.py, depth.py and paper.py, writing assets/)
NODE_PATH=$(npm root -g) node src/render.js [home ...] # Playwright + Chromium; writes png/*.png (optional name prefixes)
python3 src/shrink.py                                  # keeps every PNG under 1 MB
```

`src/` started as a copy of `../home-clarity/src/`:

- **Unchanged:** `picture.py` and `marks.py`.
- **Adapted:** `build.py`, `template.html` and `render.js`.
- **New:** `cardedge.py` (the v1/v2 edge generator with v3's numbers), `depth.py`, `paper.py` and `shrink.py`.
- **Removed:** `edges.py`. The wash masks now come straight from `App/Assets.xcassets`.

The recommendation text on the Home tab comes from `src/recommendation.txt`.
