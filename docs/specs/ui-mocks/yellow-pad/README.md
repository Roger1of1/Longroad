# Yellow pad mock-ups (27 October 2026)

Roger's sketch of 27 October (`roger-sketch/`, drawn over screenshots of the app as built) worked out as mock-ups. Open
`index.html`: it is self-contained and has four tabs (Home, Detail page, Comparisons, Rules and build). Phone-sized PNGs
at 2x are in `png/`. All data is example data from the UI-test fixture.

Roger's words: "To emphasise the information, change the other parts to a yellow notebook background paper; the Start
focus button at the bottom left is a bit abrupt — refine it away."

## Decisions (Roger, 27 October 2026)

- **The box effect only, no highlighter.** The page is a yellow legal pad; the information sits on white scraps with torn
  edges. The coral highlighter marks in the sketch are dropped. The date, "Today", the slope title and "High confidence"
  stay plain. The D-UI-14 marks are unchanged: the pen ring on today's tier and the pencil double underline under the
  value.
- **The pad everywhere the notebook paper is used.** For now, only Home and the detail pages carry scraps.
- **The picture is painted on its own white scrap (P-B).**
- **Start focus is S1:** a pen-blue outline on a small scrap. S2 is shown small for comparison.
- **Dark mode** gets a matching night pad.

## Recommendations, one sentence each

1. **Highlighter:** none, as Roger decided. Had it stayed, the peach would have beaten the sketch's coral, for two
   reasons: coral is the scarf's red, and pen-blue text under coral measured 4.4:1, below 4.5.
2. **Picture: P-B, on its own white scrap.** Multiplying the painting onto yellow (P-A) turns the blue-grey sky green-grey
   and sinks the sun and the yellow coat into the paper. On the white scrap the colours stay true, and those colours carry
   the weather.
3. **Start focus: S1, a pen-blue outline on a scrap.** It is the only boxed thing on the page, so it is clearly the main
   button. It uses the app's tap colour, and it is the outline the dark mode already draws, so light and dark become one
   design. The stamp (S2) is still a filled block, which is what Roger found abrupt.

## Frames

| PNG | What it shows |
|---|---|
| `home-en-light.png` | **Home, as decided.** Yellow pad, the painting on its scrap, the verdict block on a scrap that covers the margin rule ("Today" stays in the margin on the pad), S1 and "How do you feel?" on small scraps. |
| `home-zh-light.png` | The same in Chinese: PingFang SC for the words (Noto Sans SC stands in), Alegreya's lining figures for the digits. |
| `home-en-dark.png` | The night pad (warm olive-brown) with scraps one step lighter. The dark painting is on its scrap with normal blending. S1 is drawn in the night pen colour. |
| `home-notes-open-en-light.png` | Home scrolled with Notes open. Each readout entry is its own scrap, with its icon on the pad in the margin: one scrap, one thing to tap. |
| `slope-detail-en-light.png`, `slope-detail-zh-light.png`, `slope-detail-en-dark.png` | The slope detail sheet at full length (the apricot tick on the frame in `index.html` marks the first screen). The header stays on the pad, and each section sits on its own scrap: title with tiers and value; usual range; sleeping heart rate; last 28 nights; how it's figured; data source. The printed rules between sections are gone. |
| `compare-P-picture.png` | P-A (multiplied onto the pad, kept as a reference) against P-B (on its own scrap, chosen). |
| `compare-S-start-focus.png` | S1 (outline, chosen) against S2 (rubber stamp), light and dark. |

## Rules

### The pad (colour tokens)

The new values go into existing tokens, apart from `patch` and `patch-shadow`, which are new. Source of truth:
`tools/notebook-icons/tokens.json` → `Shared/Notebook.xcassets/NotebookColor`.

| Token | Light | Dark | Was (light / dark) | Role |
|---|---|---|---|---|
| `paper` | `#F5E8B2` | `#27241B` | `#F4F5F1` / `#1D222D` | The pad: Home, settings, onboarding, every page. The light value is Roger's sketch (`#F5E8B1`); dark is a warm olive-brown. |
| `sheet` | `#F7ECBB` | `#2E2B21` | `#FAFAF7` / `#252B38` | Detail sheets and other sheets: the pad one step lighter, as today. |
| `patch` (new) | `#FAF9F4` | `#38352C` | – | The scrap: a warm white in light; in dark, one step lighter than the pad, not white. |
| `patch-shadow` (new) | `rgba(120,95,40,0.16)` | `rgba(0,0,0,0.38)` | – | The scrap's lift (see below). |
| `grid` | unchanged `rgba(111,127,166,0.085)` | `rgba(240,222,160,0.05)` | – / `rgba(159,176,226,0.04)` | The 15-pt grid, on the pad only. |
| `margin` | `rgba(208,118,100,0.55)` | `rgba(176,98,82,0.7)` | apricot / brown | The legal pad's double margin rule, now a faded brick rose. It is thin and translucent, so the scarf stays the only strong red. |
| `margin-sheet` | `rgba(208,118,100,0.4)` | `rgba(176,98,82,0.5)` | – | The same rule on sheets. |
| `ink-2`, `ink-3` | unchanged | `#B2B0A6`, `#9A978C` | – / `#A9AEB8`, `#9097A4` | The night greys, warmed so they don't read blue on the olive pad. |
| `rule`, `wash-band` | `#DCD9CC`, unchanged | `#4A463A`, `#4A4738` | `#CDD3DD` / `#3A4252`, `#2D3445` | Printed rules (few remain) and the usual-range band, warmed for the pad and the night scrap. |

`ink`, `pen`, the washes and the painting are unchanged.

### Patches (the white scraps)

- **Where:** only on Home and the detail pages, for now:
  - Home: the picture, the verdict block, each Notes entry, Start focus, How do you feel?
  - Detail pages: one scrap per section.
- **Box:**
  - Horizontally, from x = 56 pt, just covering the double margin rule (59–63), to 6 pt from the right edge.
  - Text stays on the 72-pt column, with at least 14 pt inside the scrap on the right.
  - Spacing: 12 pt of pad between scraps; 10 pt between Notes entries.
  - Inside, the scrap is plain: no grid, no rule.
- **Torn edge** (seeded, `src/tears.py`):
  - The edge is pushed in and out from the box by three noises:
    - a slow wander of 1.8 pt at a 70-pt wavelength;
    - lumps of 0.9 pt at 14 pt;
    - fibre steps of 0.55 pt every 1.6–4.2 pt, as straight segments.
  - 90% of the edge lies within ±1.75 pt of the box, and none of it beyond ±2.85 pt.
  - Each corner is rounded with its own radius, 2.5–7 pt.
- **Fibre fringe:** a band 0.55–1.9 pt wide (mean 1.0) outside the edge, filled with `patch` at 0.55 opacity (dark: 0.5).
- **Lift:** the fringe outline drawn again under the scrap, offset 0.4 pt right and 1.1 pt down, in `patch-shadow`. No
  blur and no rotation.
- **No highlighter.**

### Start focus (S1) and How do you feel?

- **S1:**
  - The primary button's outlined style, in both appearances: 50 pt tall, corner radius 5, padding 14 / 19.
  - The `focus` icon at 24 pt and the label in Alegreya Sans Medium 17, both in `pen`, with a 1.5-pt `pen` outline.
  - Pressed: a `pen-wash` fill.
  - End focus takes the same place and the same style.
- **S1's scrap:** 8 pt beyond the button on every side (66 pt tall). The whole scrap is the tap target.
- **How do you feel?:** the secondary button as built (pen, Medium 16, 22-pt icon, 50 pt tall). Its scrap is inset 5 pt at
  the top and bottom, so 40 pt of it shows and the 50-pt tap target reaches past it.
- **Tap targets** are all at least 44 pt. With Dynamic Type, each scrap grows with its button. When the row no longer fits,
  the two actions stack (`RowOrColumnLayout`, as today), each on its own scrap.
- **S2, not chosen:** a pen-blue rubber stamp, turned −1.2°, with the words knocked out in the scrap colour. The stamp
  grain is a static alpha mask.

### The picture (P-B)

- **Scrap:** 6 pt from the screen's sides and its top at 102 pt: 390 × 431 pt on a 402-pt screen.
- **Frame:** 6 pt inside the scrap, so 378 × 419 pt, keeping the app's 386 : 428 aspect ratio. The scene keeps its inset
  layout: 22 pt at the top and 16 pt elsewhere, scaled.
- **Paint:** the same `wash-edge` and `wash-rim` masks as today.
  - Light: the masked group multiplies onto the white scrap, so the colours stay true.
  - Dark: normal blending onto the night scrap.
- **Result:** 6–22 pt of white between the wash and the torn edge, then the pad.
- **Below:** the verdict scrap starts 12 pt under the picture's scrap, at 545 pt (today the verdict is at 546).

## Contrast, measured

WCAG 2.x ratios, computed from the token values above by `src/build.py`. The build prints them, and the Rules tab shows
them as a table.

| Pair | Light | Dark |
|---|---|---|
| Date, summary, "Today", stamps (ink-2) on the pad | 5.6:1 | 7.1:1 |
| ink-2 where a grid line crosses the pad | 5.1:1 | 6.3:1 |
| Headings and values (ink) on the pad | 11.4:1 | 12.4:1 |
| Pen blue on the pad | 6.9:1 | 7.2:1 |
| ink-2 on the sheet | 5.8:1 | 6.5:1 |
| Verdict and titles (ink) on a scrap | 13.3:1 | 9.8:1 |
| Summary and captions (ink-2) on a scrap | 6.5:1 | 5.6:1 |
| Notes ›, S1, links (pen) on a scrap | 8.1:1 | 5.7:1 |
| ink-3 on a scrap (drawn marks only; non-text, needs 3:1) | 5.0:1 | 4.2:1 |
| S2 label on the stamp (not chosen) | 8.1:1 | 5.7:1 |
| S2 label on the stamp's lightest inking, 88% (not chosen) | 5.9:1 | 4.8:1 |
| Scrap against the pad (decorative edge) | 1.17:1 | 1.27:1 |

Every text pair passes 4.5:1. The scrap's edge against the pad is low contrast by design: the scraps group content and are
not controls. The one scrap that is a control, S1, is marked by its 1.5-pt pen outline (8.1:1 light, 5.7:1 dark).

## How the app builds each element

Everything here is a static shape or a static mask; there are no image filters and no per-frame work.

- **Pad:** new values in the existing colour sets (above). `NotebookPaper`, `GridLines` and `MarginRule` are unchanged.
  The widgets and the Live Activity follow the tokens unless Roger wants them kept as they are; that is a separate
  question.
- **Scraps are shapes, not masks.** Their sizes change with the screen, the language and Dynamic Type, and one stretched
  image would stretch the tear with them.
  - A `TornPaper(seed:)` `Shape` walks the rounded rectangle's perimeter one point at a time and pushes each point out
    along the normal by `edge[(phase + s) % 2048]`. The fringe outline adds `fringe[...]`.
  - The tables are `assets/tear-profiles.json`, written once by `src/tears.py` (65 KB): 12 seeded profiles of 2,048
    samples at 1 pt, stored as base64 int8 in 0.05-pt steps, with a start phase and four corner radii per profile.
  - In the app, a script in `tools/` would write the same file, as `build_wash_masks.py` does for the wash masks, and the
    file would ship as a bundle resource.
  - `path(in:)` runs only when the size changes. The mock draws the same outlines from the same tables (the script at
    the end of `index.html`).
- **One modifier:** `.notebookScrap(seed:)` puts three fills of that shape behind the content, bottom to top:
  1. the fringe outline offset (0.4, 1.1) in `patch-shadow`;
  2. the fringe outline in `patch` at the fringe opacity;
  3. the edge outline in `patch`.

  Seeds are fixed per place, so a scrap never changes between launches: the picture uses 0, the verdict 1, the two
  actions 4–5, the Notes entries 7–10, and the detail sections 3 and 6–10.
- **Picture:** today's `HomePicture` with 6 pt of padding and `.notebookScrap(seed: 0)` behind it. The masks and the rim
  are unchanged. The blend stays `.multiply` in light (now onto the white scrap) and `.normal` in dark. As today, the
  masked group is composited offscreen while the figure walks.
- **Start focus:** `NotebookPrimaryButtonStyle`'s outlined branch used in both appearances, coloured `pen` instead of
  `ink`, with `.notebookScrap(seed: 4)` and 8 pt of padding. How do you feel? keeps `NotebookSecondaryButtonStyle` with
  `.notebookScrap(seed: 5)`.
- **Detail pages:** `DetailSheetFrame` keeps its header on the sheet. Each section gets `.notebookScrap`, and the
  `DetailRuleLine` between sections goes.
- **Rules for the code:** a seed is a constant at each call site; the scraps never animate; with Reduce Transparency the
  fringe draws at full opacity.

## Limitations

- **Stand-in fonts.** SF Pro (only in the status bar here) and PingFang SC cannot be embedded, so Inter and Noto Sans SC
  stand in for them. The bundled faces are subset from `Shared/Fonts`.
- **The picture is not a device screenshot.** `src/picture.py` composes it from the app's own watercolor pieces. In the
  mock, the masks are CSS `mask-image` and the blend is `mix-blend-mode`.
- **The layout follows the app as built** (26 October screenshots) where it differs from the D-UI-14 mock. The confidence
  line sits under the caption, sleeping heart rate is stacked, and the chart band is flat. It is re-created in HTML, so
  spacing can differ from the app by a point or two.
- **Not covered:**
  - Notes open in Chinese and in dark, and the other detail pages (weather, today's road, body age). They follow the
    same rules.
  - Dynamic Type sizes, and the stacked footer.
  - The widgets, the Live Activity and the onboarding pages on the pad.
- **Token check.** The new dark `ink-2`/`ink-3` and the warmed `rule`/`wash-band` are proposals, made to sit on the olive
  pad. They need the same check `NotebookColorTests` runs (including increased-contrast values) before they ship.
- **The compare-P PNG has one bit per channel dropped**, to stay under 1 MB (`src/shrink.py`). The change is invisible.

## Rebuild

```sh
python3 src/tears.py                                   # numpy; writes assets/tear-profiles.json (also done by build.py)
python3 src/build.py --cache /some/tmp/dir             # Pillow, numpy, fontTools + brotli; network for the stand-in fonts
NODE_PATH=$(npm root -g) node src/render.js [home ...] # Playwright + Chromium; writes png/*.png (optional name prefixes)
python3 src/shrink.py                                  # keeps every PNG under 1 MB
```

`src/` started as a copy of `../home-clarity/src/`. `picture.py`, `edges.py` and `marks.py` are unchanged; `build.py`,
`template.html` and `render.js` are adapted. `tears.py` and `shrink.py` are new. The "Decided" text on the Home tab
comes from `src/recommendation.txt`.
