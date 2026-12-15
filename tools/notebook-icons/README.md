# notebook-icons

The single source of the Field Notebook's (D-UI-9) icons, rating figures, frame marks and **color tokens**: one pen-pressure
model, one token table and one generator, which write the asset catalog the app and the widget share,
`Shared/Notebook.xcassets/` (the marks in `Notebook/`, the colors in `NotebookColor/`; D-UI-10 items 1 and 20). The plan is
[2026-10-10-ui-notebook-implementation.md](../../docs/plans/2026-10-10-ui-notebook-implementation.md), section 5, steps 1a and
1b; the research is [map-assets-fonts.md](../../docs/research/2026-10-09-notebook-ui-maps/map-assets-fonts.md), section 1, and
[map-mock-dark-states.md](../../docs/research/2026-10-09-notebook-ui-maps/map-mock-dark-states.md), sections 3 and 4.

## Commands

```sh
python3 tools/notebook-icons/build.py                    # writes every imageset, registry.json and the colorsets; deletes what the catalog no longer registers
python3 tools/notebook-icons/build.py --check            # marks and colors compared with the repository byte for byte; a non-zero exit on a difference (tools/linux-check/run.sh runs it first)
python3 tools/notebook-icons/build.py --verify-mocks     # the paths compared with the mock-ups' JSON character for character; only the ruled differences are allowed
python3 tools/notebook-icons/build.py --preview <scratch>/marks.html   # a comparison sheet at 96 and 24 pixels (with a grid over it), not committed
```

Python's standard library only, compatible with 3.9 (the `/usr/bin/python3` of macOS's Command Line Tools); no Pillow, cairosvg or fontTools.

## Rules

- **The exported files are never edited by hand.** `Shared/Notebook.xcassets/` belongs to the generator as a whole (write mode
  deletes anything that is not in the registry), and `registry.json` is generated too. `build.py --check` (the Linux self-check
  in the cloud) and the Swift tests `NotebookMarkCatalogTests` and `NotebookColorTests` guard them. To change a mark, change
  `marks_*.py`; to change a color, change `tokens.json`; run `build.py` and commit the generated files in the same commit.
- **Linux's output in the cloud is the authority.** Coordinates are rounded to 0.1 after `math.sin` / `cos`; macOS's math
  library and glibc can differ only in the last place, which flips a digit only when it falls exactly on a rounding boundary
  (the repository's roughly 16 bitwise fingerprint tests are differences of this kind, blocker B3). So `--check` runs only on
  Linux; if regenerating on a Mac gives a difference, Linux's output wins.
- **The mock-ups are frozen.** `docs/specs/ui-mocks/src/` is the design record of the approved mock-ups and is no longer
  changed; from now on the app's marks come only from here. `--verify-mocks` proves that not one stroke changed in the move: 56
  marks are identical to the five mock-ups' JSON character for character, and only the four places in the table below are
  ruled differences.
- Every mark is a **template image** (`template-rendering-intent: template`, `preserves-vector-representation: true`); its
  color comes from the tokens (ink, fountain-pen blue, and the rust red only on "Delete all data", A5). Swift takes the images
  only through `MarkImage` in `Shared/Notebook/NotebookMark.swift` (`Image(decorative:)`: VoiceOver does not read the asset
  name; the label belongs to the whole row or button).
- The figures are only used as assets and never drawn in code (A3: once the illustrator's character design arrives, only the
  assets change, the names stay).

## Ruled conflicts (D-UI-10 item 19)

| Mark | The versions in the mock-ups | Taken | Reason |
|---|---|---|---|
| `check` | onboarding / settings seed 331, focus seed 551, dark seed 181 | **seed 331** | the store mock-up's "re-ink shared marks, one icon per concept"; two mock-ups already use it (map C1, critique C12) |
| `walk` / `run` | onboarding's stick figure (a dot for a head), focus's protagonist (hat, backpack; `run` swaps in a headband) | **focus's protagonist** | the same person as in the picture (map C2) |
| `arrow-hill` | only edited by hand in `first-launch.html`; no script produced it | **not made** | A1 removed tapping the picture to start a focus session |

In the mock-ups but not exported: the scene placeholders (`hill`, `walker`, `rock`, `sitter`, `runner`, `hill-dash`,
`hill-steep`, `hill-ground`, `head-ring`; the picture belongs to the illustrator); the pencil arrows at absolute coordinates on
the chart and tour pages (`arrow`, `arrow-low`, `arrow-slope`, `arrow-sky`; if they stay, they are redrawn as normalized marks);
`arrow-tap` (void since A1). The "printed" data marks, such as charts, hatched shading, confidence ticks and tape, do not go
through here: they are drawn in SwiftUI from the port's data (map, section 1.10).

## Files

| File | Contents |
|---|---|
| `pen.py` | The pen-pressure model: lines 10–135 of the core the mock-ups' five `strokes.py` share, moved verbatim, plus the store mock-up's `poly()` and `stadium()`; the global `SCALE[0]` replaced by a `drawing(scale)` context (the same order of operations); the `Mark` registry type |
| `marks_home.py` | Home's 12 icons + `grabber`, `tier-*`, `ring` (mock-up home) |
| `marks_figures.py` | The protagonist's skeleton and poses: `figure-rate-*` (5), `figure-pose-*` (4), `walk`, `run`, `ring-tall` (mock-up focus) |
| `marks_session.py` | `bell`, `end`, `check` (seed 331), `pending` |
| `marks_setup.py` | Onboarding and settings: `back`, `heart`, `moon`, `person`, `watch`, `band`, `phone`, `globe`, `calendar`, `pulse`, `tag`, `pause`, `card` |
| `marks_settings.py` | Paywall, lock and settings: `lock`, `link`, `archive`, `export`, `import`, `trash`, `page`, `minus`, `plus` |
| `marks_notes.py` | Hand-drawn note marks of the notebook layer (D-UI-14, Home clarity mock-ups E/F, origin `notes`): `underline`, `underline-double`, `brace`, `bracket`, `arrow-curved`. That mock-up keeps no paths JSON, so `--verify-mocks` skips origin `notes` |
| `tokens.json` | The color token table (written by hand, the single source): each token's light and dark values (optionally the "Increase Contrast" `lightHigh` / `darkHigh`), its source in the mock-ups and its use; a derived dark value is explained in `why` |
| `colors.py` | The token table → colorsets (Xcode's format) |
| `cardedge.py` | The cards' edge tables (D-UI-15 v3): checks the yellow-pad mock's `assets/card-edge-profiles.json` (12 seeded profiles, written once by its `src/cardedge.py` with numpy) against the mock's edge rules and writes them as `App/Notebook/CardEdgeProfiles.swift`; `--check` compares that file byte for byte. To change the edge, change the mock's generator, run it, then `build.py` |
| `build.py` | Gathers the registry; export, `--check`, `--verify-mocks`, `--preview` |
| `registry.json` | The generated manifest (name, grid, pen-pressure scale, group, target, source, seed, stroke count); the Swift tests read it |

## Export format

One `<name>.imageset` per mark: `<name>.svg` + `Contents.json` (Xcode's format: sorted keys, two-space indent). The folder
`Notebook/`'s `Contents.json` carries `provides-namespace`, so the asset name is `Notebook/<name>`. The SVG outline:

```xml
<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32"><g fill="#000000"><path d="M…Q…Z"/>…</g></svg>
```

One `<g fill>`, one `<path>` per stroke, and only the commands `M Q C Z` (a solid dot's two relative arcs become four cubic
Béziers, k = 0.5523·r, starting at the left end and going down first); no `<use>`, `<style>`, `transform`, `fill-rule` or
bitmaps. A stroke's outline can cross itself (the pen tip passes its starting point when it draws a circle) and is filled with
SVG's default nonzero rule; it must not be changed to even-odd.

Grids: 32×32 icons (scale 0.8; their sizes in the mock-ups: margin 26, title and primary button 24, secondary button and close
22, link arrow 14); 36×46 figures (scale 1.0); `grabber` 40×6, `tier-*` 40×24, `ring` 96×60 (stretched horizontally in the
mock-ups, `MarkImage(.ring, stretches: true)`), `ring-tall` 60×92.

**Fallback**: if actool warns about the SVGs (the zero-warning gate), a `--format pdf` can be added: each `Q(P0, Q, P2)`
becomes the cubic `C(P0 + ⅔(Q − P0), P2 + ⅔(Q − P2), P2)`, and about 60 lines of standard library write a PDF of
`m / c / h / f`. Not done now; it waits for actool's result in the first Mac round.

## Adding a mark

1. Write its drawing function in the right `marks_*.py` (only `pen`'s functions; a `seed` no existing mark uses) and register it
   in that file's `MARKS`.
2. `python3 tools/notebook-icons/build.py`, then `--check`; `--preview` into a scratch folder for a look.
3. Add the case of the same name to `Shared/Notebook/NotebookMark.swift` (rawValue = the asset name; the case's name is its
   lowerCamelCase).
4. In the cloud, `tools/linux-check/run.sh --filter VitalsCoreTests` (`NotebookMarkCatalogTests` checks that the enum, the
   imagesets and the registry agree).

## Color tokens

Each token in `tokens.json` generates a `Shared/Notebook.xcassets/NotebookColor/<name>.colorset` (the folder carries
`provides-namespace`, so the asset name is `NotebookColor/<name>`): one entry for any appearance (light) and one for dark; a token
with `lightHigh` / `darkHigh` adds light and dark "Increase Contrast" entries (today only `ink-3`, raised to `ink-2`, and `edge`,
raised to an opaque `ink-3`). The token `accent` points to (fountain-pen blue) is also copied to `AccentColor.colorset` at the
catalog's root, the app's global accent color (`project.yml`'s `ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME`, set on the app
target only).

- Colors are written as in the mock-ups' CSS: `#RRGGBB` (uppercase) or `rgba(r,g,b,a)`; a translucent token (grid squares,
  tape, margin line, pressed background…) carries its opacity in the token, and views do not multiply it again. So the margin
  line's opacity is already in `margin` (page .85 / night .8) and `margin-sheet` (.5).
- Light values come from `field-notebook.html`'s `:root` and the inline values the night page names, dark values from
  `night-and-home-states.html`'s `.night`; where the mock-ups have no dark value (rust red, `edge`, the index card's rules…),
  the derivation is written in the token's own `why` and recorded in D-UI-10 item 20 too.
- Swift reads them only through `Shared/Notebook/NotebookColor.swift` (`NotebookColor.ink.color`); the enum, the colorsets and
  the token table correspond one to one, and `NotebookColorTests` checks in the cloud the values against the documented contrast
  (text ≥ 4.5:1, control outlines and bar fills ≥ 3:1, in all four appearances).
- To add a token: add a line to `tokens.json`, run `build.py`, add the case of the same name (lowerCamelCase) to
  `NotebookColor`, and, if needed, its contrast requirement to `NotebookColorTests.pairs`.
