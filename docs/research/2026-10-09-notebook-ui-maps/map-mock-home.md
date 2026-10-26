# Map: Field Notebook mock, Home and the four detail pages

Read-only survey for the Field Notebook replacement plan (D-UI-8, D-UI-9). Sources:

- `docs/specs/ui-mocks/field-notebook.html` (139,085 bytes, generated)
- `docs/specs/ui-mocks/src/home/template.html`, `build.py`, `strokes.py`, `nb-paths.json`
- Cross-checked against `docs/specs/ui-scene-elements.md`, the owner's answers in `scratchpad/notebook/decisions.md`, and the current code: `Sources/AppPresentation/Ports/*`, `Sources/Insights/*`, `Sources/SceneEngine/SceneSnapshot.swift`, `Sources/AgeEngine/*`, `App/Screens/*`, `App/Chrome/*`, `Shared/Localizable.xcstrings`, `tools/strings.py`, `Tests/VitalsCoreTests/UIStringCatalogTests.swift`, `UITests/*`.

Pipeline check (Linux, Python 3.11.15, `python3 -I`):
- `python3 strokes.py out.json` regenerates `nb-paths.json` **byte-identically**: deterministic, no randomness.
- `python3 build.py out.html` regenerates `field-notebook.html` **byte-identically**. The committed HTML is exactly template + sprite + icon grid + rules.
- The first 140 lines of `strokes.py` (the pen model: `catmull`, `arc`, `line`, `chaikin`, `resample`, `stroke`, `poly_to_path`, `dot`, `rrect`) are identical in `src/home`, `src/dark`, `src/focus` and `src/onboarding`. The other copies only add icons. One pen model can therefore feed `tools/notebook-icons/`.

What the mock leaves out: `field-notebook.html` has **no "How this extends the system" section**. The other four mocks have one. Its equivalents here are the "Icon set" lede and the "Design rules" list (section 7). The night mock's section (section 7.3) names the inline values from this mock as tokens. Read the two together.

---

## 1. Design tokens

### 1.1 `:root`, verbatim (template.html lines 13–41)

```css
:root{
  --desk:#E3E6E1;        /* the table the notebook lies on */
  --paper:#F4F5F1;       /* cool notebook paper, not cream */
  --sheet:#FAFAF7;       /* a fresh page (detail sheets) */
  --ink:#262C38;         /* graphite ink: all body text, 12.8:1 on paper */
  --ink-2:#525B6C;       /* secondary text, 6.2:1 on paper */
  --ink-3:#646C7E;       /* stamps and meta on paper only, 4.8:1 */
  --pen:#34498A;         /* fountain-pen blue: tappable, or marked by the app */
  --rule:#CDD3DD;        /* printed ruling */
  --grid:rgba(111,127,166,.085);
  --margin:#E2B396;      /* apricot margin rule */
  --fog:#E7EAEE;         /* placeholder panel */
  --tape:rgba(212,183,136,.62);
  --wash-clear:#F2D6BE;  /* apricot: clear */
  --wash-cloud:#C9CFE6;  /* lavender: cloudy */
  --wash-rain:#8C9AC0;   /* slate: rain */
  --wash-band:#E2E7F0;   /* usual-range band */
  --hatch:rgba(111,127,166,.42);
  --coral:#E8735C;       /* the person in the painting; never in the chrome */
  --bezel:#1B1F27;

  --f-text:"Alegreya Sans","Seravek","Gill Sans","Trebuchet MS",sans-serif;
  --f-sc:"Alegreya Sans SC","Alegreya Sans","Seravek","Gill Sans",sans-serif;
  --f-num:"Reddit Mono","SF Mono",ui-monospace,Menlo,Consolas,monospace;
  --f-hand:"Reenie Beanie","Bradley Hand","Segoe Print",cursive;

  --gridbg:linear-gradient(var(--grid) 1px,transparent 1px),linear-gradient(90deg,var(--grid) 1px,transparent 1px);
  color-scheme:light;
}
```

Fonts loaded from Google Fonts. These are the exact weights to bundle:
`Alegreya Sans` 400, 500, 700, italic 400 · `Alegreya Sans SC` 500, 700 · `Reddit Mono` 300, 400, 500 · `Reenie Beanie` 400.
The app needs only the weights that the screens actually use (see 1.3): Alegreya Sans 400, 400 italic, 500 and 700 (700 appears only in presentation-page headings), Alegreya Sans SC 500 (700 only in page headings), Reddit Mono 300, 400 and 500, and Reenie Beanie 400.

App-only tokens: `--desk` (presentation background) and `--bezel` (phone frame) are mock-only. `--fog` and `--coral` are scene-placeholder colors, and the real scene is drawn by `SceneView`. Coral must never appear in chrome.

### 1.2 Inline values that need tokens

The night mock (`night-and-home-states.html`, "How this extends the system") names these, so `App/Notebook` should define them as tokens with light and dark values. Light values come from this mock:

| Where in template.html | Light value | Night-mock token name |
|---|---|---|
| `.m-band` (entry micro-mark band) | `#C3CADA` | `--mark-band` (night `#4D576E`) |
| `.iconbtn:hover` | `rgba(38,44,56,.05)` | `--hover` |
| `.entry:has(.hit:hover)` / `:active`, `.reveal:hover`, `.secondary:hover`, `.pill:hover` | `rgba(52,73,138,.035)` / `.07` / `.06` | `--pen-wash`, `-1`, `-2` |
| `.scene .dash`, `.veil`, `.chart-veil` dashed borders | `rgba(82,91,108,.32)`, `.55`, `.45` | `--dashline`, `--dashline-2` |
| `.scrim` | `rgba(27,31,39,.30)` | `--scrim` |
| `.sheet` shadow | `0 -1px 0 rgba(38,44,56,.06), 0 -16px 36px -22px rgba(27,31,39,.45)` | `--sheet-lift` |
| `.scene` box-shadow | `0 0 0 1px rgba(38,44,56,.06), 0 1px 2px rgba(38,44,56,.07)` | `--scene-edge` |
| `.primary:hover` | `#1D222C` | `--primary-hover` |
| `.primary` inner ring | `inset 0 0 0 3px var(--ink), inset 0 0 0 4px rgba(244,245,241,.26)` | `--primary-ring` |
| `.tape` blend and grain | `mix-blend-mode:multiply`, `rgba(255,255,255,.10)` stripes `0 2px / 2px 6px` | `--tape-blend`, `--tape-grain` |
| margin rule opacity | `.85` on Home, `.5` on sheets | `--margin-o` |
| `.scene` placeholder gradient | `#E3E7ED → var(--fog) 55% → #ECEDEB` | `--sky-*` (placeholder only; drop in app) |
| `.scene .hl` hill opacity | `.4` | `--hill-o` (placeholder only) |

The rust color `#9A3A2A` (decision 5) is **not** in this mock. It belongs only to "Delete all data".

### 1.3 Type scale (every class on Home and the sheets)

The CSS is in px. In SwiftUI each size becomes `Font.custom(name, size:, relativeTo:)`. The `relativeTo` column is a suggestion.

| Class | Family / weight | Size / line-height | Tracking | Color | Used for | relativeTo |
|---|---|---|---|---|---|---|
| `.date` | SC 500 | 15 / 1 | .06em | ink-2 | header date "Thu, Oct 9" | `.subheadline` |
| `.pencil` | Reenie Beanie | 22 / 1, rotate −4°, translateY 2 | – | pen | header note (mock only, "example data") | `.title3` |
| `.mlab` | SC 500 | 11.5 / 1, right-aligned in 59pt margin, pad-right 9 | .08em | ink-3 | margin label "today" | `.caption2` |
| `.today p` | Sans italic 400 | 19.5 / 1.2 | – | ink | today line | `.title3` |
| `.lab` | SC 500 | 12.5 / 1 | .08em | ink-2 | entry label "Slope" | `.caption` |
| `.stamp` | Mono 400 | 10.5 / 1 | – | ink-3 | entry time stamp | `.caption2` |
| `.ttl` | Sans 500 | 17.5 / 22px, nowrap + ellipsis | – | ink | entry sentence | `.body` |
| `.val` | Mono **300** | 20 / 1, tabular-nums, −.01em | −.01em | ink | entry value | `.title3` |
| `.val small` | Mono 400 | 11 / 1, margin-left 2 | 0 | ink-2 | unit "ms", "h", "yrs", "steps" | `.caption2` |
| `.ctx` | Sans 400 | 14 / 1, nowrap + ellipsis | – | ink-2 | entry context "usual 41–55" | `.footnote` |
| `.reveal` | SC 500 | 12.5 / 1 | .07em | pen | "Tap to show" | `.caption` |
| `.primary` | Sans 500 | 17 / 1 | .005em | paper on ink | "Start focus" | `.body` |
| `.secondary` | Sans 500 | 16 / 1 | – | pen | "How do you feel?" | `.callout` |
| `.s-title` | Sans 500 | 27 / 1.12 | −.005em | ink | sheet title | `.title` |
| `.big` | Mono **300** | 54 / .86 | −.03em | ink | sheet headline figure | `.largeTitle` |
| `.big small` | Mono 400 | 14 / 1, margin-left 5 | 0 | ink-2 | unit | `.footnote` |
| `.fig-cap` | Sans 400 | 15 / 1.3, margin-top 10 | – | ink-2 | caption under big figure | `.subheadline` |
| `.conf` | SC 500 | 12.5 / 1 | .07em | pen | "High confidence" + tally | `.caption` |
| `.facts dt` | SC 500 | 11.5 / 1.2 | .07em | ink-2 | fact label | `.caption2` |
| `.facts dd` | Mono 400 | 12 / 1 | – | ink-2 | unit | `.caption` |
| `.facts dd b` | Mono 400 | 19 / 1, margin-right 3 | −.02em | ink | fact value | `.title3` |
| `.facts dd>span` | Sans 400 | 13 / 1.25, margin-top 6 | – | ink-2 | fact sub-line | `.footnote` |
| `.sec h3` | SC 500 | 12.5 / 1.2 | .08em | ink-2 | section heading | `.caption` |
| `.h3n` | Mono 400 | 10.5 / 1 | 0 | ink-3 | heading meta (date range, count) | `.caption2` |
| `.sec p` | Sans 400 | 15.5 / 1.45 | – | ink | method paragraph | `.body` |
| `.sec p.small` | Sans 400 | 13.5 | – | ink-2 | footnote paragraph | `.footnote` |
| `.c-ax` | Mono 400 | 10 | – | ink-2 | chart axis labels | `.caption2` |
| `.c-endl` | Mono 500 | 12 | – | pen | chart end-point label | `.caption` |
| `.c-markl` | Mono 500 | 11 | – | pen | chart marked time ("2:10 PM") | `.caption2` |
| `.c-now` | Mono 400 | 10 | – | ink | "Now" | `.caption2` |
| `.c-seg` | SC 500 | 11.5 | .06em | ink | weather segment words | `.caption2` |
| `.c-hand` | Reenie Beanie | 19 | – | pen | chart pencil note | `.body` |
| `.legend` | Sans 400 | 13 / 1.3 | – | ink-2 | legend | `.footnote` |
| `.tier b` / `.tier span` | Sans 500 14 / Sans 400 12.5 | 1.15 | – | ink-2, ink when current | tier scale | `.subheadline` / `.caption` |
| `.src b` / `.src span` | Sans 500 15 / Sans 400 13 | 1.2 / 1.3 | – | ink / ink-2 | data-source row | `.subheadline` / `.footnote` |
| `.link` | Sans 500 | 14 / 1 | – | pen | "Open WHOOP ›" | `.footnote` |
| `.bar-row` / `.bar-row b` | Sans 400 13.5 / Mono 400 13 | 1.2 | – | ink | accuracy bars | `.footnote` |
| `.cn` / `.cn small` / `.cv` / `.cv small` / `.ce` | Sans 400 15 / 12.5 / Mono 400 15 / 10.5 / SC 500 12 .07em | – | – | ink / ink-2 / ink / ink-2 / ink-2 (pen for `helps`, ink-3 for `off`) | "What moves it" rows | – |
| `.veilbox b` / `span` | Sans 500 15 / Sans 400 13 | – | – | ink / ink-2 | hidden body-age box | – |
| `.pill` | Sans 500 | 15 / 1 | – | pen, 1px pen border, radius 4 | "Show" | `.subheadline` |
| `.hide-again` | Sans 500 | 14 / 1 | – | pen | "Hide on Home again" | `.footnote` |
| `.chart-veil` | SC 500 | 12 / 1 | .07em | ink-2 | "Hidden with the number" | `.caption` |

`.screen sub` (VO₂) is set at .72em with `vertical-align:-.28em`. In the app, write it as `VO₂` with U+2082. U+2082 is **not** in `CharacterSet.decimalDigits` (Unicode category No), so it also passes the catalog's no-digit check.

Comma in mono figures: `6<span class="cm">,</span>240` uses `.cm{margin:0 -.2em}`, which tightens the comma inside a monospaced number. Charts do the same with `<tspan dx="-2.4">`. Apply a negative kern of about −0.2em to the grouping separator in Reddit Mono numbers.

### 1.4 Layout geometry (390 × 844 pt screen)

- **Page background**: `--paper`. A 15 × 15 pt grid of 1 pt lines in `--grid`, offset y 7 pt on Home (`background-position:0 7px`, none on sheets).
- **Margin rule**: two 1 pt apricot lines at x = 59 and x = 63 (a 4 pt box with left and right borders), full height. Opacity .85 on Home and .5 on sheets.
- **Margin column**: 60 pt wide. Icons are centered in it. **Text column** starts at x = 72–73 (60 + 12/13 padding). Right gutter 16 pt.
- **Header**: top 54 (below the status bar), height 48. Settings icon button 44 × 44 (icon 24) at x = 8. Date 20 pt after it. Pencil note pushed right, 22 pt from the edge.
- **Scene card**: top 104, left and right 16 (so 358 wide), height 270, radius 2. `--scene-edge` hairline. The tape strip is 112 × 28, centered, top −12, rotated −2.5°, `--tape` with multiply blend and grain stripes, with a torn-edge `clip-path` polygon (14 points). The placeholder adds a 10 pt-inset dashed border and a caption ("Hand-painted scene / placeholder · art to come"). Both are mock-only.
- **Today line**: top 383, height 30. Margin label "today" sits in the 59 pt margin. Sentence starts 13 pt into the text column.
- **Entries**: top 418, each **83 pt** tall. Grid columns `60px | 1fr | 34px` (margin icon, text, chevron). Rules run from x = 72 to right −16, one above the first entry and one under each. Margin icon 26 pt (`.ic`), padding-top 30. Text padding 13 0 0 13. Label row height 13. Title margin-top 4, line-height 22. Measure row margin-top 4, height 22, **three fixed columns `82px | 56px | 1fr`** with 12 column gap (value, micro-mark, context). Chevron 16 pt in ink-3, vertically centered.
- **Micro-mark**: 56 × 12 SVG (`.mark`).
- **Actions**: top 762, left 72, right 16, gap 4. Primary is 50 tall, padding 0 20 0 15, radius 4, icon 24, gap 10. Secondary is 50 tall, padding 0 10, radius 6, icon 22, gap 7.
- **Sheet**: top 84 (so 760 tall), radius 26 26 0 0, `--sheet` with the grid. Margin rule at .5. Slides up with `transform .44s cubic-bezier(.22,.9,.24,1)`, scrim fades `.3s ease`. Reduced motion turns both transitions off.
- **Sheet top**: 62 tall, grid `60 | 1fr | 54`. Grabber (`x-grabber`, 40 × 6) at top 8, centered, ink-3 at .75. Icon 24. Label and stamp. Close button 44 (icon 22).
- **Sheet body**: padding `2 22 72 72`, scrolls with the scrollbar hidden. The bottom 64 pt fade out (mask gradient).
- **Block rhythm**: `.s-title` margin-bottom 12. `.tiers` margin-bottom 18. `.fig` padding-bottom 16. `.sec` margin-top 24. `.sec h3` margin-bottom 9.

**Fit risk**: Home is laid out with absolute positions that exactly fill 844 pt (actions end at 812). There is no scrolling. At larger Dynamic Type sizes, on a 375 × 667 SE, or with a longer today line it overflows. Entry titles and context use nowrap with ellipsis, which truncates at accessibility sizes. The SwiftUI Home needs a `ScrollView`, with the scene card and entries flowing, and the entry text should wrap at accessibility sizes. Keep the three-column alignment at default sizes.

---

## 2. Home, top to bottom

The sample data is the mock's "example data". Everything marked **[fixed]** is copy and goes into the String Catalog. **[data]** comes from a port. Exact strings are quoted.

### 2.1 Header

- Settings icon button: icon `settings`, accessible label "Settings" **[fixed; key `common.settings` exists]**. Existing ID `scene.settingsButton`. Opens Settings.
- Date: "Thu, Oct 9" **[data: today, abbreviated weekday, month, day]**.
- Pencil note: "example data". **Mock-only, do not ship.** If a Reenie Beanie note is used on Home, it counts against the "at most twice per screen" rule.

### 2.2 Scene card (taped-in painting)

- Content in app: the existing `SceneView(parameters: model.parameters(at:), context: .appScreen(focusTimer:))` inside a 358 × 270 card, plus the tape strip. Placeholder `.dash`, `figcaption` and the inline hill and walker SVG (`x-hill`, `x-walker`, coral head dot) are mock-only.
- ARIA in the mock: `figure aria-label="Placeholder for the hand-painted scene"`. The app keeps the existing scene narration (`SceneVocabulary.accessibilityLabel`) and the ID `scene.canvas`.
- **Risk**: `.appScreen` has reference size 402 × 874 (portrait). The renderer lays out by container size (`SceneCanvas.referenceSize` comment), but `PlaceholderLayout` was tuned for a portrait full screen: weather symbol at (0.82W, 0.12H), slope length and margins. A 358 × 270 landscape card has to be checked visually. Owner rule: no changes to `Sources/SceneRendering`.

### 2.3 Today line

- Margin label "today" **[fixed]** in small caps, ink-3, right-aligned in the margin.
- Sentence: "A 25-min walk will do" **[data]**. This is action A wording 2 ("A {N}-min walk will do"), so the sentence is the snapshot subtitle.
- In app this slot is `SceneChromeState` (`SceneScreenModel.chrome`): `.subtitle(action/system sentence)`, `.setup(SetupPrompt)`, `.notice`, `.firstRun`, `.trialEndingSoon`, `.empty`. The night mock adds the status sentence plus a printed rule that fills with pen. That is decision 11 (backfill) and needs a progress fraction that no port has. Keep ID `scene.chromeLine`.
- `.pendingStart` ("Tap again to cancel") becomes dead under decision 1 (see 8.1).

### 2.4 Readout entries (four, fixed order: Slope, Weather, Body age, Today's road)

Common structure (`entryHTML`):
- `<li class="entry">`.
- A full-row `<button class="hit">` with `aria-label="{label}, {title}. Open details"`, so the whole entry is one button. Hover tints with pen wash 3.5%, press 7%.
- Margin icon. A small-caps label and a mono stamp. One plain sentence (`.ttl`). A measure line of value, 56 × 12 micro-mark and context. A chevron.
- Tap opens the detail sheet.

| Entry | Icon | Label [fixed] | Stamp (sample) [data] | Title (sample) [data + copy template] | Value (sample) | Micro-mark | Context (sample) |
|---|---|---|---|---|---|---|---|
| slope | `slope` | "Slope" | "since Oct 3" | "Gentle slope · Steady" | `46` + small "ms" | `markRange(34, 62, 41, 55, 46)`: base rule, band 41–55 in `--mark-band`, pen dot at 46 (r 3.2, paper stroke 1.5) | "usual 41–55" |
| weather | `weather-clear` (in app: current weather icon; `pending` when no forecast, per night mock) | "Weather" | "10:00 AM" | "Clear until 2:10 PM" | `4` small "h" `10` small "m" | `markStrip()`: 56 wide, clear wash for the first 250/480 of the next 8 h, cloud wash after, ink "now" tick at x 0.75 | "hit rate 72%" |
| body | `body-age` | "Body age" | "Mon, Oct 6" | hidden: "Hidden for privacy" / shown: "3 yrs younger than 40" | hidden: reveal button / shown: `37` small "yrs" | shown: `markRange(30, 46, 35, 39, 37, ref 40)`, with a dashed ink-3 reference tick at 40 | hidden: "updates Mondays" / shown: "range 35–39" |
| road | `todays-road` | "Today’s road" | "10:00 AM" | "62% of today’s road" | `6,240` small "steps" | `markRoad()`: solid ink line 1→34.7 (≈ 62%), dashed ink-3 38.5→55, pen dot at 34.7 | "slept 7 h 20 min" |

Body-age hidden state (the default on Home):
- `<button class="reveal" aria-label="Show body age">` spans columns 1–2 of the measure row, 44 pt tall, z-index 2 above the row button.
- It holds a `.veil` (46 × 20 hatched box with a 1 pt dashed border `rgba(82,91,108,.55)` and hatch `repeating-linear-gradient(135deg, --hatch 0 1px, transparent 1px 5px)`) plus "Tap to show" **[fixed]** in pen small caps.
- Tapping re-renders the list in place (no sheet) and returns focus to the row.

Micro-mark geometry (all 56 × 12, overflow visible):
- `markRange(d0, d1, lo, hi, v, ref)`: x(t) = 3 + (t − d0)/(d1 − d0) × 50. Base line y = 6, `--rule` 1 pt. Band rect y 3.5, h 5. Reference line dashed 1.5/1.5 from y .5 to 11.5. Dot r 3.2. **The domain (d0, d1) is a presentation choice. Slope uses 34–62, body uses 30–46.** The app needs a rule, for example band ± one band-width, widened to include the value. That is layout, not an algorithm, but it must be written down and unit-tested.
- `markStrip()`: in the app, segments come from `weatherTimeline` over the next 8 h. 8 h is a mock constant; the night mock generalizes it to `markStrip(segs)`.
- `markRoad()`: progress = u. The dashed remainder is the rest of the road, **not** the projection û.

### 2.5 Actions

- Primary (ink fill, paper text): focus icon + "Start focus" **[fixed]**. Decision 1: in session it becomes "End focus" in place, and the kind is picked by current state. The night mock adds an outline variant for dark mode (decision 12).
- Secondary (pen text, no fill): check-in icon + "How do you feel?" **[fixed]**. It opens the existing `CheckInSheet`. The existing key `scene.link.checkIn` "How I Feel" changes to the mock text. Keep ID `scene.checkInLink`.
- The old bottom links "Open WHOOP" and "Open Health" (`BottomLinks`, `scene.link.whoop` / `scene.link.health`) move into each detail page's Data source rows. Nothing on Home links out.

### 2.6 Mock-only chrome (do not build)

Status bar, Dynamic Island, home bar, phone bezel, `--desk`, "Try it" aside, intro and kicker, `figcaption` lines ("Home · tap any entry", "Home, Slope entry open · detail sheet").

---

## 3. Detail sheet (shared frame) and the four pages

### 3.1 Shared frame (`top()` + `.sheet-body`)

- Presentation: `role="dialog" aria-modal="true" aria-labelledby=<title id>`. Home becomes `inert` and focus moves to Close after 80 ms. Close with the X (`aria-label="Close"`, use `common.close`), a scrim tap or Esc. Focus then returns to the entry that opened the sheet.
- In app: a system `.sheet` with `.presentationBackground` (sheet paper + grid + .5 margin rule), `presentationCornerRadius(26)`, near-full height (the mock top is 84) and the system dimming as scrim. The R-P6-5 glass rule is void; "system sheets as usual".
- Top row: grabber, margin icon (the entry icon; weather can override with the current weather icon), label + stamp, Close.
- Body sections in order: title → (slope only: tier scale) → figure block (big number + caption + confidence) → two-column facts → chart section → "How it’s figured" → (weather: "How often it’s right") → (body: "What moves it") → "Data source".

Shared components:
- **Confidence** `.conf`: `tally(n)` is 3 rounded bars (rect x = 1, 5.6, 10.2; w 1.7; h 10; rx .85) in a 14 × 12 viewBox drawn at 15 × 13. On bars are pen; off bars are pen at .22. Then "{Level} confidence": High = 3, Medium = 2, Low = 1. Decision 10 adds "Early estimate" with 1 bar.
- **Facts** `.facts`: a 2-column `dl` with rules above and below and a rule between the columns. Each cell has a dt (small caps), a dd made of a bold mono value plus a mono unit, and a sans sub-line.
- **Section** `.sec`: h3 in small caps with an optional mono meta on the right (`.h3n`).
- **Data source** row `.src`: min height 56, ruled. Bold name, plain description, optional pen link with a 14 pt chevron (`.link`, min 44 tall).
- **Legend** `.legend`: swatches `lg-band` (hatch over wash-band), `lg-line` (2 pt ink), `lg-dot` (6 pt ink-3 at .6), `lg-proj` (1.5 pt dashed pen), `lg-area` (wash-clear).
- **Hatch pattern**: `pattern 5×5, rotate 45°, wash-band fill + 1pt --hatch line`.
- **Chart primitives**: grid dashed 2/3 `--rule`. Axis 1 pt ink-3. Night dots r 2, ink-3 at .45. Line 1.75 ink, round joins. End dot r 4.5 pen with a 2 pt sheet-colored stroke. Projection dashed 4/4 pen 1.5. Reference dashed 3/3 ink-3. Marker 1.5 pen. Segment cut dashed 2/2 ink-3. Smoothing is the Catmull-Rom→Bézier `smooth()`, a presentation curve only.
- Charts use `role="img"` with a full-sentence `aria-label` that contains the numbers (see 3.2–3.5). Those labels are copy with placeholders.

### 3.2 Slope page (`slopeSheet`)

- Stamp: "since Fri, Oct 3" **[data]**. Home shows "since Oct 3", a shorter date format.
- Title: "Gentle slope · Steady" **[data]**.
- **Tier scale** (`tierScale`, `aria-label="The four slopes"`): 4 equal columns, gap 2. Each column is glyph `x-tier-{flat|gentle|uphill|steep}` (36 × 22, ink-3; ink when current), then a bold word and a sub-word:
  - Flat · Go
  - Gentle · Steady
  - Uphill · Care
  - Steep · Recover

  The current tier gets the pencil ring `x-ring` (pen, 96 × 60 viewBox, `preserveAspectRatio none`, inset −3/−2 pt), `aria-current="true"` and visually-hidden "(today)". **[fixed words]** The short words "Flat/Gentle/Uphill/Steep" differ from `SceneVocabulary.slopeWord` ("Gentle slope"), and the English tier words "Go/Steady/Care/Recover" exist **only as literals in InspectCore**, not in the catalog. New keys are needed.
- Figure: big "46" small "ms". Caption "Heart rate variability, 7-night average". Confidence "High confidence" (3).
- Facts:
  - "Your usual range": **41–55** ms, sub-line "Within range".
  - "Sleeping heart rate": **54** bpm, sub-line "Last night".
- Section "Last 28 nights", meta "Sep 12 – Oct 9". Chart 346 × 172 (L 28, R 34, T 16, B 24):
  - Y domain fixed 34–62 in the mock. Gridlines at 40 and 50 with labels.
  - Hatched usual band 41–55, drawn constant across the chart.
  - 28 night dots. 7-night average line from night 7 on. End dot plus label "46".
  - Pencil note "within your usual" (Reenie Beanie 19, pen, right-aligned at x 281, y 34) with the inked arrow `x-arrow` in chart coordinates (285–309, 30–83).
  - X labels "Sep 12", "Sep 26", "Oct 9".
  - aria-label "Nightly HRV over the last 28 nights with its 7-night average. The average ends at 46 ms, inside your usual range of 41 to 55 ms."
  - Legend "Usual range", "7-night average", "Each night".
- "How it’s figured": "We compare your last 7 nights of HRV with your own past 4 weeks. The slope only changes after a clear, lasting shift, so it won’t flip day to day."
- "Data source":
  - WHOOP · "Overnight HRV and sleeping heart rate" · link "Open WHOOP"
  - Apple Watch · "Daytime heart rate" · link "Open Health"

### 3.3 Weather page (`weatherSheet`)

- Stamp "forecast at 10:00 AM". Title "Clear until 2:10 PM".
- Figure: big "4" h "10" m. Caption "Focus time left before the afternoon dip". Confidence "Medium confidence" (2).
- Facts:
  - "Then cloudy": **2:10** PM, sub-line "A dip until 8:00 PM".
  - "Rain": **8:00** PM, sub-line "In a dip. A walk helps."
- Section "Rest of today", meta "10 AM – 10 PM". Chart 346 × 96:
  - Timeline 10:00–22:00. Wash bars at y 30, height 28: Clear 10:00–14:10, Cloudy 14:10–20:00, Rain 20:00–22:00, with small-caps labels "Clear", "Cloudy", "Rain".
  - From 18:00 a sheet-colored .5 overlay fades the washes while the words stay full ink. A dashed cut line sits at 18:00 with "less sure".
  - "Now" tick plus label at 10:00. Pen marker plus "2:10 PM" at the first change. "8:00 PM" label above.
  - Axis "10 AM", "2 PM", "6 PM", "10 PM".
  - aria-label "Forecast: clear from 10:00 AM to 2:10 PM, cloudy from 2:10 PM to 8:00 PM, rain after 8:00 PM. After 6 PM the forecast is less certain."
- "How it’s figured": "Built from how long you’ve been awake, last night’s sleep, your body clock’s afternoon dip, recent exercise and sleep debt. It’s tuned to your own focus ratings."
- "How often it’s right", meta "48 of your ratings":
  - Bars (label 112, track, value 36): "This forecast" 72% (pen fill); "Always “cloudy”" 51% (hatched ink-3 fill, label in ink-2).
  - Small text: "Guessing “cloudy” every time would be right 51% of the time for you. The forecast has to beat that to be worth showing."
- "Data source":
  - Apple Watch · "Wake time, workouts, daytime heart rate" · "Open Health"
  - WHOOP · "Last night’s sleep and sleep debt" · "Open WHOOP"
  - Your ratings · "48 focus check-ins since Aug 20" · no link

### 3.4 Body age page (`bodySheet(st)`)

- Stamp "updated Mon, Oct 6".
- **Shown**:
  - Title "3 yrs younger than 40".
  - Figure: big "37" small "yrs". Caption "Compared with people your age and sex". Confidence "Medium confidence" (2).
  - Facts: "Likely range" **35–39** yrs, sub-line "About 2 yrs either way"; "Your age" **40** yrs, sub-line "By the calendar".
- **Hidden**:
  - Title "Body age is hidden".
  - `.veilbox`: veil 92 × 46, "Hidden on Home" / "Shown only when you ask.", pill button "Show" (`data-act="reveal"`).
- Section "Last 12 weeks", meta "Jul 21 – Oct 6":
  - Shown: chart 346 × 150 (L 28, R 34, T 14, B 24), y domain 33–42.5.
    - Hatched likely-range band narrowing from ±2.4 to ±2.0. Grid at 35.
    - Dashed reference at 40 with "your age" on the right. Line through 12 weekly points. End dot plus "37".
    - X labels "Jul 21", "Aug 25", "Oct 6".
    - aria-label "Body age over the last 12 weeks, from 38.6 down to 37, with a likely range of about plus or minus 2 years. Your age is 40."
    - Legend "Body age", "Likely range".
  - Hidden: a `.chart-veil` box (136 tall, hatched, dashed) with "Hidden with the number".
- "What moves it" (`.contrib`, 3 columns: name | value 54 | effect 82):
  - "Cardio fitness" / small "VO₂ max" · "44" · **helps** (pen)
  - "Sleeping heart rate" · "54" small "bpm" · **helps**
  - "Sleep regularity" / small "score out of 100" · "82" · **neutral** (ink-2)
  - "Walking speed" / small "counted from age 50" · "–" · **not counted** (ink-3)
- "How it’s figured": "Compared with typical people your age and sex, from slow-moving signals. It moves over months, not days, so it updates once a week, on Mondays." When shown, it adds a link button "Hide on Home again" (`data-act="hide"`).
- "Data source":
  - Apple Watch · "VO₂ max and walking speed" · "Open Health"
  - WHOOP · "Sleeping heart rate and sleep timing" · "Open WHOOP"
- Reveal and hide re-render both the list and the sheet. Focus moves to Close after reveal, or to the "Show" pill after hide.

### 3.5 Today’s road page (`roadSheet`)

- Stamp "10:00 AM". Title "62% of today’s road".
- Figure: big "6,240". Caption "Steps so far today". Confidence "High confidence" (3).
- Facts:
  - "Slept": **7** h **20** min, sub-line "11:10 PM – 6:30 AM".
  - "By bedtime": **~9,100** steps, sub-line "At today’s pace, by 11 PM".
- Section "Steps today", meta "6 AM – 11 PM". Chart 346 × 160 (L 34, R 50, T 18, B 24), x 06:00–23:00, y 0–10,000:
  - Cumulative steps as a wash-clear area plus ink line. Grid "5k", "10k".
  - Dashed pen projection to 23:00. End dot plus "6,240". Hollow pen dot plus "~9,100".
  - Axis "6 AM", "10 AM", "4 PM", "11 PM".
  - aria-label "Steps today: 6,240 by 10:00 AM. At today’s pace, about 9,100 by 11 PM."
  - Legend "Steps so far", "At today’s pace".
- "How it’s figured": "Your place on the road blends last night’s sleep with today’s steps, each measured against your own usual day. The dashed line ahead shows where today’s pace leads by bedtime."
- "Data source":
  - Apple Watch · "Steps, all day" · "Open Health"
  - WHOOP · "Last night’s sleep" · "Open WHOOP"

---

## 4. Proposed `App/Notebook/` components (mock class → component)

| Mock | Component (proposed name) | Notes |
|---|---|---|
| `:root` + night block | `NotebookPalette` (light and dark) + `NotebookTokens` | color assets or a `Color` extension; dark values from the night mock |
| fonts | `NotebookFont` (`.text`, `.textItalic`, `.smallCaps`, `.mono(.light/.regular/.medium)`, `.hand`) | `Font.custom(_:size:relativeTo:)`; register in the app target only |
| `.screen` bg + `::before` | `NotebookPage` (grid + double margin rule; `opacity` param .85/.5) | used by Home, sheets and Settings |
| `.ic` sprite | `NotebookIcon` (enum of the asset names) | template-rendered vector assets from `tools/notebook-icons/` |
| `.entry` | `ReadoutEntry` (icon, label, stamp, sentence, value, mark, context, state: ready/hidden/notYet) | three-column alignment; one button |
| `.mark` | `MicroMark.range/.strip/.road/.pending/.steps` | pure SwiftUI `Canvas` or `Path` |
| `.reveal` + `.veil` | `HatchedVeil` + `RevealButton` | hatching = "hidden" |
| `.primary` / `.secondary` / `.pill` / `.link` / `.hide-again` / `.iconbtn` | `NotebookButtonStyle.primary/.primaryOutline/.secondary/.pill/.link/.icon` | 44 pt minimum hit areas |
| `.tape` | `TapeStrip` | clip-path polygon → `Path` |
| `.sheet-top` | `DetailSheetHeader` | grabber is `x-grabber` |
| `.fig` + `.conf` | `HeadlineFigure`, `ConfidenceTally(level)` | |
| `.facts` | `FactsGrid` | |
| `.sec` | `NotebookSection(title:meta:)` | |
| `.tiers` + `x-ring` | `TierScale(current:)` + `PencilRing` | |
| `.src` | `DataSourceRow` (+ the "Data by WHOOP" line, decision 7) | |
| charts | `NightsChart`, `ForecastStrip`, `WeeklyRangeChart`, `CumulativeStepsChart` | no third-party dependencies; SwiftUI `Canvas`/`Path` (Swift Charts is first-party but the hatching, pencil note and inked arrow are easier in `Canvas`) |
| `.bars` | `AccuracyBars` | |
| `.contrib` | `ContributionList` | |
| `.legend` | `ChartLegend` | |
| `.c-hand` + `x-arrow` | `PencilNote` (max two per screen) | the arrow is in chart coordinates (see 6.3) |

---

## 5. Readout → data map

Status: **A** available from an existing port. **D** derivable with a pure function in `AppPresentation` over existing port data, plus a unit test. **M** missing, so a port field is needed. **U** undefined anywhere in code or spec, so a new definition is needed (owner decision; no new algorithms allowed).

### 5.1 Home

| Readout | Source | Status | ui-scene-elements.md section |
|---|---|---|---|
| Date | clock | A | – |
| Scene picture | `ScenePort.latestSceneSnapshot()` → `SceneScreenModel.parameters(at:)` | A | all of 月尺度 / 日尺度 / 小时尺度 / 此刻 |
| Today line | `SceneScreenModel.chrome` (`SceneChrome.resolve`) | A | 字幕行（总则）, 字幕·动作 A–E, 字幕·系统状态句, app 屏叠层行 |
| Slope title words | `DailyReport.readiness.displayTier` (`InsightsPort.report(for:)`), mapped go→Flat/Go, steady→Gentle/Steady, care→Uphill/Care, recover→Steep/Recover; `SceneVocabulary.slopeWord` for the long form | A (copy keys new) | 坡度 ⑧⑩, 当日冻结 |
| Slope "since {date}" | first day of the current run of `displayTier` across `InsightsPort.reports(days:)`. `ReadinessSummary.tierChange.evaluableDaysHeld` counts *evaluable* days, not calendar days, so prefer the report scan | D | 坡度 ⑨, 当日冻结与修订 |
| Slope value "46 ms" | `exp(readiness.rolling7LnRMSSD)` (same conversion as `ReadinessInputsBuilder` `displayValue`) | D | 坡度 ④ |
| Slope band "usual 41–55" + micro-mark | `exp(readiness.band.lower/upper)`; dot from `rolling7`; domain rule needed | D | 坡度 ③ |
| SDNN wording | `series(.hrv).points.last?.hrvMeasure == .sdnn` → caption must say SDNN (T38) | A | 坡度 ① |
| Slope not-yet | `haze.isFull` / `readiness == nil` / `sketch.dashedGround` → not-yet entry (night mock) | A | 坡面虚线, 线稿态总览 |
| Weather icon and title "Clear until 2:10 PM" | current = `SceneTimelineBuilder.parameters(at: now).weather`; next change from `snapshot.weatherTimeline` | D | 晴 / 多云 / 雨, 当日天气时刻表 |
| Weather value "4h 10m" | next transition − now (clear state). **Cloudy and rain value meaning undefined in this mock** | D (clear) / U (other states) | 当日天气时刻表 |
| Weather stamp "10:00 AM" | `snapshot.generatedAt` (the timeline is recomputed at each refresh) | A | 当日天气时刻表 |
| Weather strip | `weatherTimeline` over [now, now + 8 h] (8 h is a mock constant) | D | 当日天气时刻表 |
| "hit rate 72%" | `ExperimentStatusPort.forecastScorecard()?.forecast.rate`; nil when fewer than 20 scored labels → use the `ForecastScorecardCopy.notEnough` idea ("…once there are 21 ratings") | A | 预报记分卡 |
| Weather no forecast | `sketch.emptySky` / `weather == nil` → `pending` icon (night mock) | A | 天空空白 |
| Body age value "37 yrs" | `floor(age) + bodyAge.displayDelta`. **Actual age is on no port** (`ProfileFactsDisplay` has birth year only; `AgeLine` stores a frozen Chinese form in the snapshot) | M (age) | 年龄行, 基准年龄 Δ |
| Body "range 35–39" | `actualAge + bodyAge.interval`, rounded half away from zero and clamped so the display point is inside (the `AgeLine` rule). Note that the age line also adds the daily status term; the report interval does not | D (+M age) | 年龄行 |
| Body stamp "Mon, Oct 6" | Monday of `bodyAge.weekIndex` (epoch Mon 2020-01-06, `WeekIndex`) | D | 基准年龄 Δ 周更节拍 |
| Body calibrating (decision 10) | `DailyReport.bodyAge` is **nil while calibrating**; the series skips calibrating weeks. The settlement stores `ageDelta`, `baselineAgeLower/Upper` and `ageIsCalibrating`, and `AgeWeeklyEvent` stores `estimate` + `gate: CalibrationGateInputs` | M | 基准年龄 Δ 校准门 |
| Body opt-out | `SettingsPort.preferences.bodyAgeOptOut` → report has no `bodyAge`; **Home behavior undefined in the mock** | U | 年龄行 缺数据 |
| Road title "62%" | `round(parameters(at: now).position × 100)` (u). `figureSketch` with u fixed at 0 → not-yet entry | A | 位置 u |
| Road value "6,240 steps" | `stepsNow` is computed in `SceneService` and **not stored in `SceneSnapshot` or any port**. `series(.steps)` comes from daily aggregates (closed days) | M | 位置 u 输入 |
| Road "slept 7 h 20 min" | `DailyReport.coverage.asleepHours` | A | 位置 u (睡眠项) |
| Start/End focus | `FocusPort` + `SceneScreenModel.isSessionActive` | A (view-model change, see 8.1) | 专注按钮与会话入口 |

### 5.2 Detail pages

| Readout | Source | Status | Section |
|---|---|---|---|
| Slope tier scale current | `displayTier` | A | 坡度 |
| Slope confidence | `DailyReport.confidence` (nil when haze is full) | A | 置信三档 |
| "Within range" | prefer a text keyed by `displayTier` / `sustainedTier`. `bandPosition` uses ±w, but hysteresis switches at 1.1w/0.9w, so a dot just outside the drawn band can still be "Steady" | D | 坡度 ③⑤ |
| Sleeping heart rate "54 bpm last night" | `series(.sleepingHeartRate)` last point value | A | 坡度 (acute channels) |
| 28-night chart | `series(.hrv, days: −27…0)`: `value` (ms), `rolling7` (**ln** → exp; that is a geometric mean), `band` (**ln** → exp, **changes per day**; the mock draws one constant band) | D | 坡度 ③④ |
| Pencil note "within your usual" | the same tier/band text; needs variants for above and below | D (copy new) | – |
| Weather facts "Then cloudy 2:10 PM / A dip until 8:00 PM / Rain 8:00 PM" | `weatherTimeline` transitions | D | 当日天气时刻表 |
| Weather chart end "10 PM" | the timeline ends at the **habitual bedtime** (`SceneInputsBuilder.habitualBedtime…`, 28-day median), which is **not stored** in the snapshot | M | 当日天气时刻表 (end) |
| "less sure" after 6 PM | **no forecast-certainty concept in code** (the 3-hour window only feeds Live Activity) | U | 多云 (3-hour window note) |
| Weather "Medium confidence" | **no weather confidence in code** | U | – |
| Accuracy bars, "48 of your ratings" | `ForecastScorecard.labels`, `.forecast.rate`, `.alwaysCloudy.rate`; also `.persistence.rate` and the two `versus…` comparisons (the mock omits them) | A | 预报记分卡 |
| "48 focus check-ins since Aug 20" | the scorecard has no first-label date; labels are focus self-ratings + segment ratings + feel check-ins | M / copy fix | 个人校准 |
| Body confidence "Medium" | **undefined** (only `figureOpacity` from interval half-width exists) | U | 不透明度 α |
| Body "Likely range 35–39" | as on Home | D (+M age) | 年龄行 |
| Body 12-week chart | `series(.bodyAge)`: **values are integer `displayDelta`** with `uncertainty` = the Δ interval; calibrating weeks are skipped. The mock plots decimal centers (38.6…37.0) on an absolute-age axis, so it needs `+ actualAge`, and the decimal center (`ageDelta`) is not in the series | D (integer) / M (center) | 基准年龄 Δ |
| "What moves it" rows | `AgeWeeklyEvent.estimate.contributions` (`MetricContribution`: deviation, years, weight, isGreyed) are **not on any port**. Values shown: VO₂ 60-day mean ≈ `series(.cardioFitness).rolling7` (sparse = 60-day mean); RHR uses the DLM level (not exposed as a value); SRI uses the mean of 4 weekly values; walking speed uses the DLM level; SBP the 30-day mean | M | 基准年龄 Δ |
| helps / neutral / not counted | sign of `years`; "not counted" = `weight == 0` (under 50, walking speed) or `isGreyed`. **The "neutral" threshold is undefined** | U (neutral) | 基准年龄 Δ |
| Calibration checklist (decision 10) | `CalibrationGateInputs` counts. Per-gate pass needs `CalibrationGate.gatePasses`, which is **internal** (only `isCalibrating` is public) | M | 基准年龄 Δ 校准门 |
| Road chart (cumulative steps by time) | **5-minute step buckets are on no port** | M | 位置 u, 虚线投影 |
| "By bedtime ~9,100" | `steps_proj = min(cap, stepsNow + rate₁₂₀ × minutes to habitual bedtime)`. Only û (`projectedPosition`, hidden when û − u ≤ 0.05) is stored. Public helpers exist in AppCore: `SceneInputsBuilder.stepsNow(buckets:)`, `stepRatePerMinute120`, `habitualBedtime…` | M | 虚线投影 û |
| "Slept 11:10 PM – 6:30 AM" | start = `series(.bedtime)` value (minute of day); end = start + `coverage.inBedHours` | D | – |
| Road confidence "High" | **undefined** | U | – |
| Road grid "10k" | the ladder cap is 10,000, or **8,000 at age 60 and over**, so the grid line should follow the cap | D (+M age) | 位置 u 阶梯 |
| Data source rows + links | `WhoopConnectionPort.nightSource` (R-P6-36: only show WHOOP when `.whoop`), `x-apple-health://`, `https://app.whoop.com` (existing `BottomLinks` URLs) | A | 场景屏外框 |

---

## 6. Icons

### 6.1 Icon set (`ICONS`, `SCALE = 0.8`, viewBox `0 0 32 32`, fill = currentColor)

| Key | Generator | Role text (`build.py` SET) | Composition |
|---|---|---|---|
| `settings` | `settings()` | "Header, top left. Three sliders, knobs left open." | 3 rule pairs + 3 open-loop knobs `arc(... 380°)` |
| `slope` | `slope()` | "Readiness entry. The dot is you on the hill." | ground line, catmull slope, angle arc, `dot(19.6, 11.6, 1.7)` |
| `weather-clear` | `clear()` | "A good focus window is open." | sun loop `arc(16, 16, 5.6, 385°)` + 8 alternating rays |
| `weather-cloudy` | `cloud_parts(1.14, 1.14, 0.0, 0.6)` | "A dip is coming." | 3 arcs + base line |
| `weather-rain` | `rain()` = `cloud_parts(0.92, 0.92, 0, −3.4, seed=41)` + 3 streaks | "In a dip. Go for a walk." | |
| `body-age` | `backpack()` (uses `rrect`) | "The backpack the walker carries." | body, handle arc, pocket, strap line |
| `todays-road` | `road()` | "Walked so far, then dashes ahead." | solid path, `dot(18.4, 19, 1.95)`, 3 tapering dashes |
| `focus` | `book()` | "Start focus. An open book." | spine + 2 pages + 2 text lines |
| `check-in` | `checkin()` | "How do you feel? A pencil, mid-line." | pencil body + 2 bands + wave |
| `info` | `info()` | "Plain-words explanations." | circle + `dot(16.1, 11, 1.5)` + stem (**not used on Home or the sheets in this mock**) |
| `close` | inline (2 strokes, seeds 101/102) | (not in the shown set) | X |
| `chevron` | inline (seed 111) | (not in the shown set) | › |

### 6.2 Extras (`EXTRA`, `SCALE = 1.0`)

| Key | Generator | viewBox / use |
|---|---|---|
| `grabber` | `stroke(line((2,3.2),(38,2.8)…), w=3.0)` | 40 × 6, sheet grabber; also the rules bullet |
| `tier-flat` / `tier-gentle` / `tier-uphill` / `tier-steep` | loop over `rise` 3.2 / 8.0 / 13.5 / 19.0 (ground line seed 130 + catmull slope seed 131 + int(rise)) | 40 × 24, tier scale glyphs |
| `ring` | `arc(48, 30.5, 43.5, 392°, ry=26.5)` | 96 × 60, `preserveAspectRatio="none"`, pencil ring around today’s tier |
| `hill` | catmull through (−6,254)…(364,80) | 358 × 288 scene placeholder (**mock-only**) |
| `walker` | 4 short strokes | scene placeholder (**mock-only**) |
| `arrow` | catmull + 2 head strokes **in slope-chart coordinates** (x 285–309, y 30–83) | inlined into the slope chart via `__ARROW__` (not in the sprite) |

### 6.3 Pipeline notes

- Pen model parameters: `stroke(pts, w=2.2, wmin=0.55, seed, step=1.0, smooth=1, press=0.3, wobble=0.045)`. The width profile is a sine ramp to the `press` fraction, then a cos^0.55 taper. Wobble is deterministic (`sin(t·total·0.9 + seed·1.7)`). `SCALE` multiplies `w` (and `wmin` by min(1, SCALE + .1)). Output is filled quadratic outlines (`poly_to_path`, precision 1 decimal). Dots are two-arc circles.
- Icons scale with no stroke-width change ("same weight at 24 pt as at 72 pt"), so export them as **filled single-color vector assets (PDF or SVG, "Preserve Vector Data", template rendering)**.
- `x-arrow` and `x-ring` are layout-coupled. The arrow's absolute coordinates only fit this mock's chart and label position. In the app it should be generated in a local box (for example a 24 × 54 pt arrow asset) and placed next to the pencil note. The ring stretches non-uniformly (`preserveAspectRatio none`), so it needs a resizable vector or a SwiftUI `Path` scaled to the tier cell.
- Other mocks add icons with the same pen model: `check` and `pending` (+ `hill-dash`, `hill-steep`, `hill-ground`, `head-ring`, `arrow-low`) in `src/dark/strokes.py`; heart, walk, run, moon, person, watch, band, phone, globe, calendar, tag, pause, card in `src/onboarding/strokes.py`; plus focus and store marks. `tools/notebook-icons/` should merge them into one script so every icon has one source.

---

## 7. "How this extends the system" equivalents in this mock (verbatim)

### 7.1 Icon set lede

"Ten marks inked on a 32-unit grid. Each line is a filled shape that swells after the pen touches down and thins as it lifts, so weight varies along the stroke. Shown at 72 pt and at the 24 pt size they’re used at."

### 7.2 Design rules (`build.py` RULES)

- **Type.** Alegreya Sans for words, with its old-style figures inside sentences (“usual 41–55”). Reddit Mono Light for every measured value, so numbers line up and read as recorded; its zero is plain, not slashed, so figures read as a field log rather than code. Alegreya Sans SC for entry labels. Reenie Beanie is a pencil note, used at most twice per screen and never for anything you must read to use the app.
- **Color.** Graphite ink on cool notebook paper, with an apricot double margin rule. Fountain-pen blue marks only what you can tap or what the app marked for you. Data washes come from the painting: apricot for clear, lavender for cloudy, slate for rain. Coral stays in the painting, on the person.
- **Icons.** Inked on a 32-unit grid as filled shapes, not stroked lines: each stroke swells to about 1.8 units after the pen lands and thins to 0.5 as it lifts. Circles overshoot their start like a pen loop. At most one solid dot per icon, no fills, no shading. Same weight at 24 pt as at 72 pt.
- **Entries.** Every readout is a dated entry with the same four parts: a small-caps label with when it was noted, one plain sentence, a measurement line (value, micro-mark, context), and a chevron. Value, mark and context start on the same three columns in every entry, so the eye can run down them. The micro-mark is the detail chart in miniature, so opening an entry feels like turning to its page.
- **Details.** A faint printed graph grid. Icons hang in the margin column. One strip of masking tape, holding the painting. A pencil ring around today’s tier. Hatching means “your usual range” in charts and “hidden” for private numbers. Confidence is a tally of three marks with a small-caps word, never a colored badge. Data is printed precisely; only people-made marks are inked.
- **Other screens.** Focus session: a clean sheet of graph paper, the timer in Reddit Mono Light, the open book in the margin. Check-in: one ruled line to write on and three answer chips under the pencil. Settings: margin icons and ruled rows, never gray grouped lists. Widgets stay picture-only.

Old-style figures: the CSS sets no `font-feature-settings`, so it relies on Alegreya Sans's default figures. Check that the bundled build defaults to old-style. If not, enable `onum` through a `UIFontDescriptor` feature on the `.text` font only. Reddit Mono stays lining and tabular.

### 7.3 Related extension notes elsewhere

These live in other mocks and are covered by other maps. They are listed here because Home depends on them.
- `night-and-home-states.html` names the inline values from 1.2 as tokens and gives the night values.
- It defines the **not-yet entry**: value "—" in mono, dashed baseline micro-mark, context says what it's waiting for, icon and sentence in secondary ink.
- It defines the **status sentence in the today line** with a pen-filling rule, the **sketch marks** (dashedGround, emptySky, figureSketch), a **checklist with margin ticks** (body-age gates), a **steps micro-mark** (four short rules) and a **waiting chart end**.
- It adds the `check` and `pending` icons. A weather entry with no forecast uses `pending`.

---

## 8. Conflicts with decisions.md and with existing rulings, and how to change

### 8.1 Against the owner's answers

1. **Focus start (decision 1)**:
   - The mock's primary button is right. Add the in-session state "End focus" (same button, in place).
   - Removing single-tap reading and double-tap exercise touches the **view model**: `SceneScreenModel.tap(_:onFigure:)`, `beginPendingReadingStart`, `pendingStartAt`, `SceneChromeState.pendingStart` (+ `SceneChrome.resolve` row 2), `scene.pendingStart` copy, and AppCore `GestureArbiter`/`TapKind`, which then have no callers.
   - This conflicts with the handoff rule "view models and AppCore unchanged", but "no dead code" requires deleting them. The plan needs an explicit exception.
   - Kind choice: decision 1 says "recognized exercise **or a HealthKit workout in progress** → exercise". The code checks only the recognizer (`FocusToggle` → `start(kind: nil)`); ui-scene-elements lists this as a known spec gap. The HealthKit check is new AppCore logic, so ask the owner or record it as a follow-up.
   - UI tests that tap the canvas to start (`UITests/FocusSessionTests.swift:16`) or to open the paywall (`UITests/PaywallRestoreTests.swift:27`) must move to the new button and the lock card.
2. **No timer digits (decision 2)**: the mock's Design rules item "Other screens. Focus session: … the timer in Reddit Mono Light" contradicts it. Amend D-UI-9 and the `RULES` text in `build.py` (then rebuild `field-notebook.html`) so the design doc does not keep the old rule.
3. **Rating figures (decision 3)**: not on Home.
4. **Body age (decision 4)**:
   - (a) Home default hidden with veil and "Tap to show" is as the mock.
   - (b) Remove the facts sub-line "About 2 yrs either way". The range shows numbers only, "35–39".
   - (c) Remove the tap-figure age line: `App/Screens/AgeLineOverlay.swift`, `FigureHitArea.swift`, `SceneScreenModel.showAgeLine*`/`ageLineText`/`showsAgeLine`, the `scene.action.showAge` VoiceOver action, and ID `scene.ageLine`. The readout lives in the Body age entry instead.
   - (d) **Unclear mapping**: "Tap to show" and "Hide on Home again" must write the persisted `hidesAgeLine`, whose default is **false** (`AppCore/Settings/AppPreferences.swift:33`). "Default hidden" therefore means flipping the default (an AppCore change plus existing users) or reinterpreting the key.
   - `hidesAgeLine` also drives the **widget** age line (`WidgetCore/AgeLinePreference`). Ask whether the widget's tap-figure age line goes too; the handoff says widget visuals stay unchanged.
5. **Rust (decision 5)**: not on Home.
6. **Lock (decision 6)**: Home shows only the line sketch plus the lock card (night and unlock mocks). The current "tap canvas when locked opens the paywall" becomes the card's Unlock button.
7. **WHOOP (decision 7)**: add a "Data by WHOOP" line on every detail page that shows WHOOP-sourced numbers: slope (HRV, sleeping HR), weather (sleep), body age (sleeping HR, sleep timing) and road (sleep). The mock has no such line. Suggested placement: a pen-free small-caps line under the "Data source" heading, or the WHOOP row's sub-line. Hide all WHOOP rows and links when `nightSource != .whoop` (R-P6-36).
8. **Page counts (decision 8)**: not on Home.
9. **"resistance" (decision 9)**: the Home mock has no "effort". The existing `onboarding.tour.slope.title` "The Slope Is Today's Effort" changes in the onboarding step. Any slope explanation written for the sheet should use "resistance".
10. **Calibration early estimate (decision 10)**:
    - Not in this mock. The Home body entry needs a state: "Early estimate" + 1 tally bar, value from the center `ageDelta` and the `baselineAge` interval. The figure stays in sketch.
    - The detail page lists the 4 gates (night-mock checklist).
    - Needs port fields (5.1, 5.2) and amends spec 6.4 / §14.
    - Open question: should the early estimate also be veiled by default? Recommend yes, with the same rule as calibrated.
11. **Backfill (decision 11)**: today-line variant with a qualitative sentence and a thin rule filling with progress. `ScenePort.backfillPhase()` returns only the `Phase`, and `BackfillProgress` has no fraction, so a port field is needed. The fraction itself is a new pure definition, for example the share of the 90-day window fetched. This also revises R-P6-24.
12. **Dark Start focus (decision 12)**: outline variant of `.primary` in dark.

### 8.2 Against existing rulings and code facts (the mock is wrong or incomplete)

- **R-P7-33 presentation**: the body title "3 yrs younger than 40" for Δ = −3 contradicts `BodyAgePresentation` (|Δ| ≤ 4 is "on par with peers"; younger or older only at |Δ| ≥ 5). The sentence must come from `bodyAge.presentation`, for example on par / younger / older. The number "37 yrs" can stay. Same on Home.
- **Weather certainty and confidence**: "less sure" after 6 PM, its fade, and "Medium confidence" have no source. Options: drop them (recommended; the "How often it’s right" section carries the evidence), or get an owner definition.
- **Road copy is factually wrong**: "each measured against your own usual day". The position ladder uses fixed population step nodes (0 / 4,000 / 6,000 / 8,000 / 10,000; −2,000 at age 60 and over) and a sleep under 6 h start penalty, not personal norms. Rewrite it.
- **Road and body confidence tallies** have no definition. Recommend dropping them or getting an owner rule. Decision 10 only fixes "Early estimate" at 1 bar.
- **Data source rows are inaccurate**:
  - Slope lists "Apple Watch · Daytime heart rate", which is not a slope input. The slope uses overnight HRV plus the acute layer: sleeping HR, breathing rate, skin temperature.
  - Body age attributes walking speed to Apple Watch; `AgeMetric.walkingSpeed` is iPhone-produced.
  - Body age omits **blood pressure**: `AgeMetric.systolicBP` has been wired since 2026-10-08 and needs 3 or more readings in 30 days. "What moves it" should iterate `AgeMetric.allCases` and show SBP when present.
  - Weather says "48 focus check-ins" but the labels mix focus self-ratings, segment ratings and feel check-ins.
  - Steps come from Apple Watch **and iPhone**.
  - Apple-only users must see the Apple wording (night mock: "nothing on this phone names WHOOP").
- **Scorecard honesty (R-P7-I22 ③)**: the mock omits the persistence baseline and the verdict. Use `ForecastScorecardCopy` (summary + better / notClearlyBetter / notBetter / notEnough with N = 21) or at least add the verdict line.
- **R-P6-4** ("VoiceOver doesn't read measurements") and **the no-digit catalog rule** (`NO_DIGIT_PREFIXES = scene., focus., landing., widget., onboarding.tour.`) predate D-UI-8. The readout area shows digits, and its VoiceOver labels (the mock's chart `aria-label`s) contain numbers. Both rulings need a recorded scope revision, and fixed copy must use placeholders for every number (see 9).
- **Weather states**: the mock defines only "Clear until …" plus a time-left value. Cloudy and rain need titles and values ("Cloudy until …", "Rain until …", the end-of-timeline case). The night mock's "Steep and rain" state is the reference.
- **HRV chart**: the band changes daily, so draw the per-day band or say "today's range". The 7-night line is a geometric mean (ln average). It is drawn constant in the mock.

---

## 9. Copy inventory and catalog constraints

- **Fixed copy on Home**: "today", "Slope", "Weather", "Body age", "Today’s road", "Tap to show", "Hidden for privacy", "updates Mondays", "Start focus", "How do you feel?", "Show body age" (a11y), "Open details" (a11y hint).
- **Fixed copy on the sheets**: all section headings, captions, fact labels and sub-lines, method paragraphs, legend words, tier words, confidence words, "Show", "Hide on Home again", "Body age is hidden", "Hidden on Home", "Shown only when you ask.", "Hidden with the number", "your age", "Now", "less sure" (if kept), effect words "helps / neutral / not counted", data-source descriptions, and the links "Open WHOOP" / "Open Health" (keys exist as `scene.link.whoop` / `scene.link.health`).
- **Sample data**: never in the catalog. That includes every number and date, and the sentence "A 25-min walk will do", which comes from the action engine's existing copy.
- **Templates with placeholders**: "since %@", "%@ until %@", "%@ of today’s road" (percent formatted), "usual %@", "range %@", "slept %@", "hit rate %@", "%@ yrs younger than %@" (replace per R-P7-33), "Last %lld nights", "Last %lld weeks", "%lld-night average", "%lld of your ratings", "counted from age %lld", "score out of %lld", "At today’s pace, by %@", "forecast at %@", "updated %@", and the chart accessibility sentences.
- **Numbers inside method paragraphs** ("last 7 nights", "past 4 weeks"): bind them to the engine constants (`EngineParameters.SWC` window 7 / 28, `AgeParameters…` thresholds) through placeholders. That satisfies the no-digit rule and keeps copy and code in sync.
- **Key prefix**: valid prefixes are `common, root, onboarding, paywall, locked, scene, focus, landing, settings, methods, widget` (`tools/strings.py` `PREFIXES`). Readouts fit under `scene.` (for example `scene.entry.slope.label`, `scene.detail.slope.method`). A new prefix would mean editing `strings.py` and `UIStringCatalogTests`.
- **Forbidden lists**: wellness, tone and statistics apply to every non-`methods.` key. None of the mock's English hits them; checked words include "risk", "should", "medical", "acute", "cold" and "microlife". Keep "Recover", and avoid "acute" in any slope explanation.
- `tools/ui-strings-legacy.txt`, named in the handoff ("empty at close-out"), **does not exist** in this checkout.

---

## 10. Accessibility IDs (`App/Chrome/AccessibilityID.swift`; values must not change)

Keep and reuse:
- `scene.canvas` → scene card. The audit currently excludes it as placeholder art (`AccessibilityAuditTests.placeholderArt`); keep that exclusion and add no new ones.
- `scene.settingsButton` → header settings.
- `scene.chromeLine` → today line.
- `scene.checkInLink` → "How do you feel?".
- `scene.setupPrompt` and `scene.trialEndingSoon` → today-line states.
- `scene.landingCard`, `scene.landingDismiss`, `scene.landingUseful`, `scene.landingNotRelevant`.
- `focus.*` (end button and panel; the night and focus mocks place them).
- `checkIn.*`.
- `settings.bodyAgeToggle`.

Retire, together with their views and tests:
- `scene.ageLine` (decision 4).
- `scene.bottomLinks` (the links move into the sheets).

Proposed new IDs, appended to the existing namespaces:
- `scene.startFocusButton`
- `scene.entry.slope`, `scene.entry.weather`, `scene.entry.bodyAge`, `scene.entry.road`
- `scene.bodyAgeReveal`
- `scene.detail.sheet`, `scene.detail.close`
- `scene.detail.bodyAgeShow`, `scene.detail.bodyAgeHide`
- `scene.detail.sourceLink.whoop`, `scene.detail.sourceLink.health`
- `scene.detail.tierScale`

`UITests/Support/ScreenshotTour.swift` needs Home plus four sheet shots (plus hidden and shown body age).

---

## 11. Superseded by Home + detail pages (delete in the same commit as the replacement)

- `App/Screens/SceneScreenContent.swift`: rewritten. Keep the sheet, alert, onOpenURL and paywall wiring.
- Deleted, with their keys and tests:
  - `App/Screens/BottomLinks.swift`
  - `App/Screens/SettingsButton.swift` (→ Notebook icon button)
  - `App/Screens/SceneChromeLine.swift` (→ today line)
  - `App/Screens/AgeLineOverlay.swift`
  - `App/Screens/FigureHitArea.swift`
- `App/Chrome/ChromeColors.swift`, `ChromeMetrics.swift`, `FloatingGlassControl.swift` and `SectionCaption.swift`: delete once no screen uses them (other screens still do until steps 3–5). `ActionButtonLabel`, `FootnoteText`, `PointLabel` and `QualitativeProgressValue`: check their callers per step.
- `App/Screens/CheckInSheet.swift` and `NotificationLandingCard.swift` are restyled later (focus and feeling step), not on Home.
- Keys that become dead on Home:
  - `scene.link.whoop` and `scene.link.health`, unless reused for the sheet links (recommended: reuse).
  - `scene.link.checkIn` (value changes).
  - `scene.pendingStart`, `scene.action.showAge`, `scene.action.startReading`, `scene.action.startExercise`. These are the VoiceOver custom actions on the canvas; the new button replaces them.
  - `scene.figure`.

---

## 12. Open questions for the plan (beyond the 12 answered)

1. Body-age "Tap to show" persistence and `hidesAgeLine` default and semantics, including the widget age line (8.1 item 4).
2. The **opt-out** Home state: drop the entry, or show "Off"? Recommend dropping the entry, so Home shows three readouts.
3. Weather: titles and values for the cloudy and rain states and after the last transition; keep or drop "less sure" and weather confidence.
4. Confidence tallies for weather, road and body age when calibrated: define them or drop them (only slope has a source).
5. Body-age "What moves it": the neutral threshold, which value to show per metric (DLM level vs. last value), and whether to include SBP.
6. Port additions:
   - `actualAge` (or birth date)
   - early estimate (`ageDelta`, interval, gate counts and per-gate pass)
   - `MetricContribution` list
   - `stepsNow` plus 5-minute buckets
   - `stepsProjected`
   - habitual bedtime
   - backfill fraction

   These touch `App/Ports` and very likely AppCore and Ingestion accessors. `CalibrationGate.gatePasses` is internal in AgeEngine; making it public is an engine API visibility change with no numeric change.
7. Exceptions to "view models / AppCore unchanged" for the gesture removal (8.1 item 1).
8. Amend D-UI-9 (timer sentence), R-P6-4 and the no-digit catalog rule for the readout area, R-P6-24 (backfill progress), and spec 6.4 / §14 (calibration display).
