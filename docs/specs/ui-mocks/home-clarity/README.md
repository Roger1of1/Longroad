# Home clarity mock-ups (D-UI-14)

Open `index.html`. It is self-contained and has four tabs: Home (type variants), Picture, Notes and detail, and Rules. Phone-sized PNGs at 2x are in `png/`. All data is example data from the UI-test fixture.

## Decisions so far (Roger, 26 October 2026)

- **Type:** Home uses A2, upright Alegreya Sans. The summary is 17 pt and the date 18 pt, one point up from the comparison frames.
- **Notes:** the "Notes" section opens in place on Home (frame D).
- **Detail pages:** "How it's figured" uses the hand-drawn treatment (frames E and F).
- **Picture:** the tape goes. The painting joins the page as **P1, painted on the page**.

The A1/A2/C1/C2/B frames record the type comparison, so they still show the tape and the 16/17-pt sizes. The P1 frames show the accepted Home.

## Frames

| PNG | What it shows |
|---|---|
| `P1-painted-en-light.png` | **Accepted Home.** A2 type, no tape. The watercolor ends in an uneven wash edge with a darker pooled rim and a faint bleed. The paper's grid and the margin rule show through it. |
| `P1-painted-en-dark.png` | P1 in the dark: the same masks with normal blending. Start focus is an outline. |
| `P1-painted-zh-light.png` | P1 in Chinese: PingFang SC for the words, Alegreya's lining figures for the digits. |
| `P2-fullbleed-en-light.png` | Not chosen. The sky runs up under the status bar, and the hill dissolves into the paper. |
| `P3-inset-en-light.png` | Not chosen. A clean inset in the text column, with 14-pt continuous corners. |
| `A1-…`, `A2-…`, `C1-…`, `C2-…`, `B-…` | The type comparison: system font against Alegreya Sans, in English, Chinese and dark. |
| `D-notes-open-en-light.png` | "Notes" opened in place, with Home scrolled. Each of the four readouts keeps its number and gets a hand-drawn sketch. There are pencil rules between rows and two margin notes. The footer stays pinned. |
| `E-slope-detail-en-light.png`, `F-slope-detail-zh-light.png` | The slope detail ("How it's figured") as a notebook page, in English and Chinese. Chinese has no handwriting face: its notes are printed in PingFang SC. |

## Building P1 in the app

**Frame**
- The picture's frame is 386 × 428 pt, at x = 8 pt and top = 94 pt on a 402-pt screen.
- On other iPhones it is (screen width − 16) wide and keeps the 386 : 428 aspect, so one pair of masks fits every device.
- The sky wash, the hill wash and the pencil ground line fill the whole frame, so the mask only ever cuts washes and the end of the line.
- The scene's layout (`PlaceholderLayout`: the slope, the sun, the figure) uses the frame inset by 16 pt at the sides and the bottom and 22 pt at the top: a 354 × 390 pt rect at (16, 22). Nothing else in the renderer changes.
- The verdict block starts 24 pt below the frame (546 pt).

**Where the edge falls**
- The visible wash edge lies 1–16 pt inside the frame: 8 pt on average, and between 3 and 14.5 pt for 90% of its length.
- With the inset layout, the sun's rays begin about 19 pt below the frame's top and end about 28 pt short of its right side, and the figure stands mid-frame, so nothing but wash reaches the edge.

**Two static mask assets**
- `wash-edge` and `wash-rim` are white PNGs whose alpha channel is the mask.
- Sizes are 772 × 856 px (@2x) and 1158 × 1284 px (@3x).
- Generate them once with a script in `tools/watercolor-art`. It should be a port of `src/edges.py` (numpy + Pillow, like `build_scene_art.py`) with the fixed seed 3. Ship them with the other `watercolor-*` resources.
- Reference @2x copies are in `assets/` (`p1-wash-edge@2x.png`, `p1-wash-rim@2x.png`).

**How the masks are made** (in points; the script works in pixels)
- **Base shape:** distance to the nearest side of the frame, with the corners rounded by a smooth minimum (radius 8 pt).
- **Edge line:** 9 pt inside the frame on average, pushed in and out by value noise:
  - 8 pt amplitude at a wavelength of about 75 pt;
  - 2 pt at about 20 pt;
  - 0.2 pt grain at 1.5 pt.
- **Edge softness:** a smoothstep of ±0.6 pt, crisp like a dried wash.
- **Thinning:** the wash is up to 12% lighter within about 13 pt of the edge.
- **Bleed:** a faint halo outside the edge, at most 10% alpha, fading over 3 pt and broken by noise.
- **Rim (pooled pigment):** a band 3.5 pt wide, centred 1.75 pt inside the edge. Peak alpha is 0.6, and its strength varies from 35% to 100% along the edge.

**Composition**

```swift
scene                                            // the WatercolorRenderer picture, unchanged
    .overlay {
        Image("wash-rim").resizable()
            .renderingMode(.template)
            .foregroundStyle(Color(red: 0.588, green: 0.541, blue: 0.494))   // #968A7E, a warm grey
            .blendMode(.multiply)                // darkens the picture under the rim
    }
    .compositingGroup()                          // the rim multiplies the picture only
    .mask { Image("wash-edge").resizable() }
    .blendMode(colorScheme == .dark ? .normal : .multiply)
```

Both images are static, and no image filter runs per frame. While the figure walks, the masked group is composited offscreen, as any masked view is. Reduce Motion and widgets keep it still.

**Light mode: `.multiply` over the page**
- The page's 15-pt grid (8.5% blue) and the apricot double margin rule print through the wash at their own strength, as if the painting were laid over them.
- Nothing is cut out or redrawn, and the margin rule runs through the painting unbroken.
- The paper tint (#F4F5F1) darkens the picture by about 4%, which is not noticeable.

**Dark mode: `.normal`**
- Multiply over the night paper (#1D222D) would sink the painting to near black.
- The grid and the margin rule disappear under the wash, as print does under paint. The edge, the rim and the bleed still read.

**Scope**
- The tape view goes.
- Only Home changes. Widgets and the Lock Screen keep their own full-bleed frames.

For comparison, what P2 and P3 would need:
- **P2:** extend only the sky with `.ignoresSafeArea(edges: .top)` and keep the layout in the safe frame. Add a bottom-only mask and rim, plus a contrast check for the date on every sky.
- **P3:** `.clipShape(.rect(cornerRadius: 14, style: .continuous))` and a hairline overlay.

## Still open

1. **Chinese digits.** Alegreya's digits come out slightly small beside PingFang. One alternative is to let Chinese Home use the system face throughout.
2. **Toggle label.** The toggle reads "Notes" (Chinese: "笔记"), with a chevron that turns from › to ⌄ when the section is open. Both strings are new; "More" / "更多" would also work.
3. **Footer width.** "Start focus" and "How do you feel?" don't fit side by side in the 314-pt text column, even in Alegreya at 17 pt. The footer therefore spans 16–386 pt, with the button on the left and the link on the right. The alternative is the plan's `RowOrColumnLayout`, which stacks them.
4. **New copy** to add through `tools/strings.py`:
   - "Notes" / "笔记".
   - The sketch notes ("Your usual", "The newest week" / "最新的一周").
   - The diagram labels.
   - The conclusion line "46 sits inside 41–55: no clear shift, so the slope stays gentle." This is a plain-words summary of the model and needs checking against the engine.

   "Then cloudy" and "Within your usual" already exist in the catalog.

## Limitations

- **Stand-in fonts.** SF Pro and PingFang SC cannot be embedded, so Inter and Noto Sans SC stand in for them (Google Fonts subsets, inlined). The bundled faces are subset from `Shared/Fonts`.
- **The picture is not a device screenshot.** `src/picture.py` composes it from the app's own watercolor pieces, re-creating the geometry of `WatercolorRenderer` and `PlaceholderLayout`. In the mock, the masks are CSS `mask-image`, and the blend is `mix-blend-mode`.
- **Hand marks and washes.** The washes and pencil grain on the detail pages are SVG filters; in the app they would be painted textures. The hand marks come from the notebook pen (`../src/home/strokes.py`).
- **Not covered:** dark versions of D–F, the Chinese version of D, and Dynamic Type sizes.

## Rebuild

```sh
python3 src/build.py --cache /some/tmp/dir            # Pillow, numpy, fontTools + brotli; network for the stand-in fonts
NODE_PATH=$(npm root -g) node src/render.js [P1 ...]  # Playwright + Chromium; writes png/*.png (optional name prefixes)
```

The recommendation texts on the page come from `src/recommendation.txt` and `src/recommendation-picture.txt`. The masks come from `src/edges.py`.
