# Home clarity mock-ups (D-UI-14)

Open `index.html` (self-contained, three tabs). Phone-sized PNGs at 2x are in `png/`. All data is example data from the UI-test fixture.

## Frames

| PNG | What it proposes |
|---|---|
| `A1-home-en-light-system.png` | Home, public layer, in the system font (SF Pro). Picture, date, one verdict, one summary line in words, a "Notes ›" toggle, and the pinned footer. |
| `A2-home-en-light-alegreya.png` | The same layout and sizes in Alegreya Sans, upright Medium/Regular, lining figures, no italics, no small caps. |
| `C1-home-zh-light-system.png` | A1 in Chinese: PingFang SC, with Latin letters and digits in SF Pro. |
| `C2-home-zh-light-alegreya.png` | A2 in Chinese: PingFang SC for the words, Alegreya for digits ("25", "62%", "10月24日"). |
| `B-home-en-dark-alegreya.png` | The recommended A2 in the dark. Start focus is an outline, as D-UI-10 says. |
| `D-notes-open-en-light.png` | "Notes" opened in place under the summary line, with Home scrolled. The four readouts keep their numbers in the notebook style: a small sketch beside each value (a range bracket, a sky strip, a road), pencil rules between them, and two margin notes. Body age is still hidden behind "Tap to show". The footer stays pinned. |
| `E-slope-detail-en-light.png` | The slope detail sheet ("How it's figured") drawn as a page of a field notebook. A pen ring marks today's tier, a pencil double underline sits under 46, and a brace spans the usual range on a number line. The chart is drawn in pencil over a watercolor wash and carries a margin note. A small drawing shows the last 7 nights as the newest week of the past 4 weeks. Full scroll length is shown; a tick on the frame marks where the first screen ends. |
| `F-slope-detail-zh-light.png` | E in Chinese, using catalog strings where they exist. Chinese has no handwriting face, so the notes are printed in PingFang SC in pen blue. The hand-made feel comes from the marks and drawings. |

## Recommendation

**A2, Alegreya Sans.** At these sizes it reads as clearly as the system font. What blurred the old Home was the italic sentence and the spaced small caps, not the typeface. Alegreya is also the same hand as the painting, the paper and the notebook layer, so Home reads as one page rather than system UI laid over a sketchbook. A1 is a little crisper at 16 pt, so if A2 is chosen, the summary and the date should go up one point (to 17 and 18 pt) to make up for Alegreya's smaller x-height. In Chinese the two variants look almost the same, because PingFang carries the words either way.

## Open choices for Roger

1. **A1 or A2.** Choosing A2 would amend D-UI-14 item 2, which currently says "system font on Home". The type would still scale with Dynamic Type through `relativeTo:` text styles, as the notebook faces do today.
2. **Chinese under A2.** Alegreya's digits come out slightly small beside PingFang. One alternative is to let Chinese Home use the system face throughout.
3. **Toggle label.** The toggle reads "Notes" (Chinese: "笔记"), with a chevron that turns from › to ⌄ when the section is open. Both strings are new; "More" / "更多" would also work.
4. **Footer width.** In SF Pro at 17 pt, "Start focus" and "How do you feel?" don't fit side by side in the 314-pt text column. The footer therefore spans the picture's width (16–386 pt), with the button on the left and the link on the right. The alternative is the plan's `RowOrColumnLayout`, which stacks them.
5. **Picture size.** The picture grows from 370×280 to 370×416 pt, and the figure grows with it (the layout scales from the short side). This fills the space the readouts used to take.
6. **Margin notes.** The mock allows up to three per screen; D-UI-9 allows two. The notes are English only and never the only place a fact appears.
7. **New copy** to add through `tools/strings.py` if approved:
   - "Notes" / "笔记".
   - The sketch notes ("Your usual", "The newest week" / "最新的一周").
   - The diagram labels.
   - The conclusion line "46 sits inside 41–55: no clear shift, so the slope stays gentle." This is a plain-words summary of the model and needs checking against the engine before it ships.

   "Then cloudy" and "Within your usual" already exist in the catalog.

## Limitations

- **Stand-in fonts.** SF Pro and PingFang SC cannot be embedded, so Inter and Noto Sans SC stand in for them (Google Fonts subsets, inlined). Inter gets iOS text-style tracking to come closer to SF Pro Text. The bundled faces are subset from `Shared/Fonts`.
- **The picture is not a device screenshot.** `src/picture.py` composes it from the app's own watercolor pieces, re-creating the geometry of `WatercolorRenderer` and `PlaceholderLayout` in Python.
- **Washes and pencil grain are SVG filters.** In the app they would be painted textures or a `Canvas` with noise. The hand marks come from the existing notebook pen (`src/home/strokes.py`), and the plan moves them to `tools/notebook-icons`.
- **Not covered:** dark versions of D–F, the Chinese version of D, and Dynamic Type sizes.

## Rebuild

```sh
python3 src/build.py --cache /some/tmp/dir   # needs Pillow, fontTools + brotli, and network for the two stand-in fonts
NODE_PATH=$(npm root -g) node src/render.js  # Playwright + Chromium; writes png/*.png
```

The recommendation text on the page comes from `src/recommendation.txt`.
