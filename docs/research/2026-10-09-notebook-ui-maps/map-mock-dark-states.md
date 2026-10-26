# Map: `night-and-home-states.html` + `src/dark/` → app (dark tokens, contrast, the four Home states)

Read-only survey, 2026-10-09, branch `claude/gifted-ride-wodtmy` @ `6e8b368`. Nothing in the repo was changed.
Sources read: `docs/specs/ui-mocks/night-and-home-states.html` (221 191 B), `docs/specs/ui-mocks/src/dark/{template.html, build_dark.py, build.py, contrast.py, grid.py, strokes.py, paths.json}`,
`docs/specs/ui-mocks/field-notebook.html` (`:root`), the other three mocks (only to find tokens that have no night value), the handoff
`docs/plans/2026-10-09-ui-notebook-handoff.md`, `docs/specs/ui-design-decisions.md` (D-UI-8, D-UI-9) and the owner's 12 answers (`scratchpad/notebook/decisions.md`, cited below as **Q1…Q12**).
Code read: `Sources/AppPresentation/Scene/*`, `Sources/AppPresentation/Ports/{ScenePort,InsightsPort,ExperimentStatusPort,SettingsPort}.swift`,
`Sources/AppCore/Scene/{SceneService,SceneScreenFrame,SubtitleComposer}.swift`, `Sources/SceneEngine/{SceneComposer,SketchFlags,SlopeTier,SceneParameters,SceneSnapshot}.swift`,
`Sources/SceneRendering/SceneTheme.swift`, `Sources/Ingestion/Backfill/{BackfillProgress,BackfillResourceProgress,BackfillResource,BackfillService}.swift`,
`Sources/AgeEngine/{CalibrationGate,BaselineAgeEstimate,WeeklyAgeUpdater,AgeLineFormatter,BodyAgePresentation,AgeInterval}.swift`, `Sources/Ingestion/Age/{AgeService,AgeWeeklyEvent}.swift`,
`Sources/Ingestion/Engine/CalibrationGateInputs.swift`, `Sources/Insights/Report/{DailyReport,BodyAgeSummary,ReportCopy}.swift`, `Sources/Insights/Readiness/{Haze,HazeReason,ConfidenceLevel}.swift`,
`App/Screens/{SceneScreenContent,SceneChromeLine}.swift`, `App/Chrome/{AccessibilityID,ChromeColors}.swift`, `App/Root/AppRootView.swift`, `App/Debug/*`, `UITests/{ScreenshotTourTests,AccessibilityAuditTests}.swift`, `UITests/Support/ScreenshotTour.swift`,
`Tests/VitalsCoreTests/DynamicTypeSourceGuardTests.swift`, `Shared/Localizable.xcstrings`, `tools/strings.py`.

---

## 0. Top findings and risks (read first)

1. **The first-run Home state is unreachable today.** `SceneChrome.firstRun` (`Sources/AppPresentation/Scene/SceneChrome.swift`) returns a status only when `!inputs.hasSnapshot`.
   Since T36 (`6476169`) `SceneService` writes a snapshot even with no settlement (cycle ID `AppCoreConstants.Scene.unsettledCycleID = "unsettled"`). So once the first scene refresh runs during onboarding,
   `hasSnapshot == true`, the `.firstRun(.fetchingHistory)` line never shows, and `backfillPhase` isn't even loaded (`SceneScreenModel.load()` only reads it when `snapshot == nil`).
   The mock's first-run state (status sentence + backfill line + "not yet" entries) needs **one new port field** (is the latest snapshot unsettled, i.e. `SceneSnapshotSnapshot.cycleID == "unsettled"`; the adapter
   `App/Ports/AppEnvironment+ScenePort.swift` currently drops `cycleID`) and **a change to `SceneChrome.firstRun`'s predicate** ("no settlement" instead of "no snapshot"), plus its tests in `Tests/AppPresentationTests/SceneChromeTests.swift`.
   That's an edit to an existing AppPresentation pure function, which goes beyond "add a field". The owner needs to OK it.
2. **The unsettled snapshot's today-line names WHOOP for Apple-Watch-only users** (an AppCore bug that exists today, not part of this task). Unsettled facts have `isProvisional == true` (`SceneInputsBuilder.unsettledFacts`, `UnsettledSceneTests`).
   `appleNight` comes from `AppleNightRecord.isAppleNight(CycleID("unsettled"))`, which is `false`, so `SubtitleComposer` writes **"Awaiting WHOOP score"** into the snapshot, even when `nightSource == .appleWatch`.
   The mock (and R-P6-36, "nothing on this phone names WHOOP") wants "Waiting on sleep data". It can only be fixed in `SceneService.writeSnapshot`, which is AppCore and outside the hard rules. Flag it to the owner as a separate backend fix.
3. **Body-age early estimate (Q10) has no port today.** `DailyReport.bodyAge` is `nil` while calibrating (`BodyAgeSummary` doc: "关闭或校准中 nil"). The centre `delta`, the `interval` and the four gate counts exist only in the
   `ageWeekly` event (`AgeWeeklyEvent{estimate: BaselineAgeEstimate, gate: CalibrationGateInputs}`, written weekly by `AgeService.persistWeekly`). New port field + pure functions are needed (§8).
   Two traps:
   - `CalibrationGate.gatePasses` is `internal`, so AppPresentation can't reuse the per-gate rule without duplicating it or making it `public` in AgeEngine.
   - The mock's "about 3 more weeks" / "~3 more weeks" is a projection that Q10 drops.

   Also, the mock titles "3 yrs younger than 40" contradict R-P7-33 (`BodyAgePresentation.classify`: |Δ| ≤ 4 means "on par with peers"). The early estimate has to go through the same classifier.
4. **Dark tokens are complete for Home and detail pages only.** These have no night value:
   - `--rust #9A3A2A` and `--edge rgba(100,108,126,.8)` (unlock/settings mock);
   - about 15 inline colours in the focus, onboarding and unlock mocks (Lock-screen gradient, disabled primary `#3A4150`, pill pressed `#EEF0F4`, dotted leaders, …).

   A same-hue dark rust that passes 4.5:1 on dark paper lands at **coral's lightness** (contrast vs night coral `#EC7B63` is about 1.0–1.15). Options are in §3.6. Contrast checks don't cover these, and the XCUITest audit runs light-only and skips the bottom 120 pt, where `Start focus` sits at y = 762 of 844.
5. **Build hygiene and guards that will trip.** All three are cheap to fix up front:
   - `DynamicTypeSourceGuardTests` forbids `.custom(` anywhere in `App/` (allowance list empty). Adding `Font.custom(_:size:relativeTo:)` in `App/Notebook/` needs an allowance entry with a reason. The live-check also forces removing the `SceneChromeLine` / `SceneScreenContent` allowances when those files go.
   - `AppRootView` applies `.sceneTint()`, so the app-wide tint is scene ink (`#3F4756` / `#ECE6DA`), not the notebook pen.
   - In `src/dark/`, `build_dark.py` needs a missing `sys.txt`, and `build.py` is a stale copy that reads a missing `nb-paths.json`. Otherwise the mock is byte-for-byte reproducible (§11).

---

## 1. What the mock page contains

| Phone | Section | Config (JS) | Opens | Caption (verbatim) |
|---|---|---|---|---|
| `#p1` | **At night** (`<section class="band night">`) | `NIGHT` = `BASE` + `night:true`, scene cap `dusk version · art to come` | Home | `Home, dark` · `tap any entry` |
| `#p2` | At night | `NIGHT`, `openKey 'slope'` | Slope sheet | `Slope page, dark` · `detail sheet` |
| `#p3` | At night | `NIGHT`, `openKey 'weather'` | Weather sheet | `Weather page, dark` · `detail sheet` |
| `#p4` | **Home states** (light) | `FIRST` | Home | `First run` · `tonight, history importing` |
| `#p5` | Home states | `CALIB` | Home | `Body age calibrating` · `figure still a sketch` |
| `#p6` | Home states | `STEEP` | Home | `Steep and rain` · `a Recover day` |
| `#p7` | Home states | `AW_WAIT` ⇄ `AW_SYNC` (toggle `#p7-toggle` "Let the watch sync" / "Back to before the sync"; caption `#p7-cap` "before the watch syncs" / "after the watch syncs") | Home | `Apple Watch only` |

- Every entry on every phone opens a sheet. Body age has the hide/reveal (`data-act="reveal"` / `"hide"`).
- **There's no lock state in this mock.** The lock card is in `unlock-settings-methods.html`; see §6.5 for how it maps.
- The four states exist only in light. Dark versions of them follow from the tokens alone.
- Page title `Night Pages & Home States`. Concept line (verbatim): "The same notebook after dark: slate paper, chalk ink, a dimmer pen, and a painting redrawn at dusk. Then Home on the days it can't say everything yet. Each entry stays where it is and says in plain words what it's waiting for."
- Night lede (verbatim): "Dark mode, with the same example data as the approved light Home so the two can be laid side by side. Nothing is inverted. The page is slate, the ink is chalk, and the pen is lifted just enough to stay the pen."
- States lede (verbatim): "Light mode. Four days that aren't the usual one. The scene placeholder shows which part of the painting is still a sketch, and every entry can be opened to see what it's waiting for."
- "Try it" list (mock-only).

**"How this extends the system"** has nine items. Each is listed with what it means for the app:

| # | Item (bold lead verbatim) | App consequence |
|---|---|---|
| 1 | **A second token block, `.night`.** "…In the app it is the dark appearance of `:root`… Sheets lift by being one step lighter, never by shadow… The margin rule is a dimmed apricot, visible at 3.6:1… Tape is laid on flat instead of multiplied. Values the approved mock had written inline … are now named tokens…" | One token set with light and dark values (§3) |
| 2 | **Dusk placeholder.** "In dark mode the painting is redrawn, not dimmed (spec 10.8)… coral still only on the person." | `SceneView` / `SceneTheme.dark` already does this. `Sources/SceneRendering` is off-limits; the view layer only frames it (§5.3) |
| 3 | **Not-yet entry.** "Same four parts and the same three columns. The value is an em dash in Reddit Mono, the micro-mark is a dashed baseline…, and the context says what it's waiting for. The margin icon and the sentence drop to secondary ink. It never shows yesterday's number as today's." | Entry component gets a `pending` variant (§6.0) |
| 4 | **Status sentence in the today line.** "System states ("Waiting on sleep data", "Getting your history from WHOOP") take the slot where the day's one sentence goes. When there is progress to show, the printed rule under the line fills in with pen." | Today line = `SceneChromeState` slot, plus the backfill rule (Q11) (§7.1, §8) |
| 5 | **Sketch marks for the scene placeholder.** "…These follow the code's flags: dashedGround, emptySky, figureSketch. A steep hill and faint rain streaks mark the hard day." | Already drawn by `SceneView` from `SceneParameters.sketch` |
| 6 | **Checklist with ticks in the margin.** "Ruled rows, each with a printed count. The tick (pen, because the app made it) or the open dashed ring is inked in the margin column… Used for body-age calibration, one row per gate." | New component `NotebookChecklist` (§6.2) |
| 7 | **Two small chart and entry marks.** "A steps micro-mark (four short rules: solid for done, dashed for still to come…), and a waiting chart end (today's column as a dashed pen rule, with no point drawn until the night is in…). Dashed always means not yet, so "No age line yet" is a dashed frame. Hatching keeps its two meanings, usual range or hidden." | `MicroMark.steps(done:of:)`, `MicroMark.pending`, chart `waitingEnd`, `ChartWaitFrame` |
| 8 | **"What comes when".** "The onboarding timeline, set as ruled rows with small-caps labels. The next step gets the app's pen dot in the margin." | `NotebookTimeline` (shared with onboarding's finale) |
| 9 | **Two icons, `check` and `pending`,** "made with the same pen model in a copy of the tools (`nb-dark/strokes.py`). Every weather icon is itself a forecast, so a weather entry with no forecast takes `pending` in the margin instead of a sun…" | Two new asset icons (§11) |

---

## 2. Geometry that matters for states (same in light and dark)

Phone screen 390 × 844 (bezel 410 × 864 is mock-only). All positions are absolute in the mock and should become layout in SwiftUI:

- Margin column 59 pt. Double margin rule at x = 59…63 (`border-left` and `border-right` 1 px `--margin`, opacity `--margin-o`). On sheets the opacity is a fixed **.5** in both modes (`.sheet::before`, not a token).
- Header y = 54, h = 48: settings `iconbtn` 44 × 44 (icon 24), date `.date` SC 15/1 ink-2 (`Thu, Oct 9`). The `pencil` "example data" is mock-only.
- Scene `figure.scene`: inset 16, top 104, h = 270, radius 2, `box-shadow: var(--scene-edge)`. Tape `.tape` 112 × 28 at top −12, rotated −2.5°.
- Today line `.today`: top 383, h = 30.
  - Margin label `.mlab`: 59 wide, right-aligned, SC 11.5 ink-3, text **`today`**, or **`now`** for system states (FIRST, AW_WAIT).
  - Sentence `.today p`: italic 19.5/1.2, single line with ellipsis.
  - **Progress rule** `.prule`: left 72, right 0, top 34, h = 2, `linear-gradient(90deg, var(--pen) var(--p), transparent var(--p))`. Hidden text `.vh` carries the VoiceOver value.
- Entries `ul.entries`: top 418. Each `li.entry` is 83 tall, grid `60px | 1fr | 34px`, with rules (`--rule`) above the first and below each.
- Actions `.actions`: top 762, left 72. `button.primary` "Start focus" (h = 50, radius 4, bg `--ink`, fg `--paper`, double inset ring `--primary-ring`). `button.secondary` "How do you feel?" (pen).
- Sheet `section.sheet`: top 84, radius 26 26 0 0, bg `--sheet` + grid, `box-shadow: var(--sheet-lift)`, slide `.44s cubic-bezier(.22,.9,.24,1)`. Scrim `--scrim`. Grabber `x-grabber` 40 × 6 ink-3 at .75. Close `iconbtn` (icon 22).

---

## 3. Tokens

### 3.1 Approved light tokens (`field-notebook.html` `:root`, verbatim)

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

`focus-and-feeling.html`, `first-launch.html` and `unlock-settings-methods.html` repeat these 24 exactly (checked with a script). The night page's `:root` keeps all 24 unchanged.

### 3.2 Light values the night page newly **names** (were inline in the approved mock; the values are verified identical to the literals in `field-notebook.html`)

```css
  --tape-grain:rgba(255,255,255,.10);
  --mark-band:#C3CADA;
  --hover:rgba(38,44,56,.05);
  --pen-wash:rgba(52,73,138,.06);
  --pen-wash-1:rgba(52,73,138,.035);
  --pen-wash-2:rgba(52,73,138,.07);
  --dashline:rgba(82,91,108,.32);
  --dashline-2:rgba(82,91,108,.55);
  --scrim:rgba(27,31,39,.30);
  --sheet-lift:0 -1px 0 rgba(38,44,56,.06),0 -16px 36px -22px rgba(27,31,39,.45);
  --scene-edge:0 0 0 1px rgba(38,44,56,.06),0 1px 2px rgba(38,44,56,.07);
  --primary-hover:#1D222C;
  --primary-ring:rgba(244,245,241,.26);
  --tape-blend:multiply;
  --margin-o:.85;
  --hill-o:.4;
  --sky-clear:linear-gradient(180deg,#E3E7ED 0%,var(--fog) 55%,#ECEDEB 100%);
  --sky-rain:linear-gradient(180deg,#CED4E0 0%,#D9DEE7 58%,#E6E8EB 100%);
  --sky-empty:var(--fog);
```

### 3.3 Night block (verbatim, `night-and-home-states.html` lines 62–102)

```css
.night{
  --desk:#14171E;        /* the table at night */
  --paper:#1D222D;       /* slate page, blue-gray, never black */
  --sheet:#252B38;       /* a fresh page lifts by being lighter, not by shadow */
  --ink:#E7E6DF;         /* chalk, 12.7:1 on paper */
  --ink-2:#A9AEB8;       /* 7.2:1 on paper, 6.4:1 on sheet */
  --ink-3:#9097A4;       /* 5.4:1 on paper, 4.8:1 on sheet */
  --pen:#9FB0E2;         /* the pen, dimmed and lifted: 7.4:1 */
  --rule:#3A4252;
  --grid:rgba(159,176,226,.04);
  --margin:#9C6C56;      /* apricot at dusk, 3.6:1 as a line */
  --fog:#262C3C;
  --tape:rgba(201,172,126,.28);
  --tape-grain:rgba(255,255,255,.045);
  --wash-clear:#5D4634;  /* amber dusk; chalk on it 7.0:1 */
  --wash-cloud:#414868;  /* lavender at night; 7.1:1 */
  --wash-rain:#58648A;   /* slate, the strongest wash, as in day; 4.7:1 */
  --wash-band:#2D3445;
  --hatch:rgba(159,176,226,.30);
  --coral:#EC7B63;
  --bezel:#1B1F27;
  --mark-band:#4D576E;
  --hover:rgba(231,230,223,.06);
  --pen-wash:rgba(159,176,226,.10);
  --pen-wash-1:rgba(159,176,226,.05);
  --pen-wash-2:rgba(159,176,226,.12);
  --dashline:rgba(169,174,184,.30);
  --dashline-2:rgba(169,174,184,.50);
  --scrim:rgba(6,8,12,.55);
  --sheet-lift:0 -1px 0 rgba(231,230,223,.08);
  --scene-edge:0 0 0 1px rgba(231,230,223,.06);
  --primary-hover:#F3F2EC;
  --primary-ring:rgba(29,34,45,.24);
  --tape-blend:normal;
  --margin-o:.8;
  --hill-o:.62;
  --sky-dusk:radial-gradient(150% 82% at 6% 100%,rgba(172,126,70,.78) 0%,rgba(124,94,58,.36) 36%,transparent 68%),linear-gradient(180deg,#1A2032 0%,#252A3E 46%,#3C3946 100%);
  --sky-empty:var(--fog);
  --dusk-ground:#181C27;
  color-scheme:dark;
}
```

The night token table is printed on the page by `build_dark.py` `TOK`, with these notes verbatim. "Also redefined at night" (verbatim):
"Also redefined at night, same names: `--fog #262C3C`, `--hover` chalk at 6%, `--pen-wash`, `-1`, `-2` pen at 10, 5 and 12%, `--dashline` and `-2` #A9AEB8 at 30 and 50%, `--scrim` #06080C at 55%, `--sheet-lift` a chalk hairline at 8% with no shadow, `--scene-edge` a chalk hairline at 6%, `--primary-hover #F3F2EC`, `--primary-ring` #1D222D at 24%, `--tape-blend normal`, `--tape-grain` white at 4.5%, `--margin-o .8`, `--hill-o .62`, and for the scene placeholder only `--sky-dusk` and `--dusk-ground #181C27`."

### 3.4 Pairing table: what goes into `App/Notebook/`

The Swift names are a proposal. Following the existing pattern (`App/Chrome/ChromeColors.swift`: `Color(uiColor: UIColor { traits in traits.userInterfaceStyle == .dark ? … : … })`), one file `App/Notebook/NotebookColor.swift` gives every token a light and a dark value, and the system appearance switches between them. The debug override `-DVColorScheme light|dark` keeps working because it uses `.preferredColorScheme` at the root.

| Token | Light | Dark | Role in mock | Into app? | Swift name |
|---|---|---|---|---|---|
| `--paper` | `#F4F5F1` | `#1D222D` | page bg, primary-button text | yes | `NotebookColor.paper` |
| `--sheet` | `#FAFAF7` | `#252B38` | detail sheet bg; knockout stroke on chart end dots (`.c-end`) | yes | `.sheet` |
| `--ink` | `#262C38` | `#E7E6DF` | body text, primary bg | yes | `.ink` |
| `--ink-2` | `#525B6C` | `#A9AEB8` | secondary text, SC labels | yes (replaces `ChromeColors.secondaryText`: `#5C5C63` / `#ABABB1`) | `.ink2` |
| `--ink-3` | `#646C7E` | `#9097A4` | stamps, meta, chevrons, pending icons, `m-dash` | yes | `.ink3` |
| `--pen` | `#34498A` | `#9FB0E2` | tappable, app-made marks, tick, progress rule, tally | yes; also the app tint (replaces `.sceneTint()` at `AppRootView`) | `.pen` |
| `--rule` | `#CDD3DD` | `#3A4252` | ruled lines, chart grid | yes | `.rule` |
| `--grid` | `rgba(111,127,166,.085)` | `rgba(159,176,226,.04)` | 15-pt graph grid | yes | `.grid` |
| `--margin` | `#E2B396` | `#9C6C56` | double margin rule | yes, with opacity `--margin-o` .85 / .8 (sheet .5 both) | `.margin`, `NotebookMetrics.marginOpacity` |
| `--tape` | `rgba(212,183,136,.62)` | `rgba(201,172,126,.28)` | the tape strip | yes | `.tape` |
| `--tape-grain` | `rgba(255,255,255,.10)` | `rgba(255,255,255,.045)` | 2-on/4-off grain stripes on the tape | yes | `.tapeGrain` |
| `--tape-blend` | `multiply` | `normal` | blend mode | yes (`.blendMode(colorScheme == .dark ? .normal : .multiply)`) | `NotebookStyle.tapeBlend` |
| `--wash-clear` | `#F2D6BE` | `#5D4634` | weather strip clear; road chart area; legend area | yes | `.washClear` |
| `--wash-cloud` | `#C9CFE6` | `#414868` | weather strip cloudy | yes | `.washCloud` |
| `--wash-rain` | `#8C9AC0` | `#58648A` | weather strip rain | yes | `.washRain` |
| `--wash-band` | `#E2E7F0` | `#2D3445` | usual-range band under hatching; bar tracks | yes | `.washBand` |
| `--hatch` | `rgba(111,127,166,.42)` | `rgba(159,176,226,.30)` | hatching (usual range, or hidden) | yes | `.hatch` |
| `--mark-band` | `#C3CADA` | `#4D576E` | band in the entry micro-mark | yes | `.markBand` |
| `--hover` | `rgba(38,44,56,.05)` | `rgba(231,230,223,.06)` | icon-button hover | **pressed** state only (iPhone-only target, `TARGETED_DEVICE_FAMILY "1"`) | `.pressWash` |
| `--pen-wash` / `-1` / `-2` | pen at 6 / 3.5 / 7 % | pen at 10 / 5 / 12 % | hover/press on pen controls; entry hover (`-1`), entry press (`-2`) | pressed states (`-2` for entry press; `pen-wash` for pen buttons) | `.penWash`, `.penWashPressed` |
| `--dashline` | `rgba(82,91,108,.32)` | `rgba(169,174,184,.30)` | dashed inner frame on scene placeholder | probably no (frame inside the scene placeholder only) | — |
| `--dashline-2` | `rgba(82,91,108,.55)` | `rgba(169,174,184,.50)` | dashed frames: `.veil`, `.chart-veil`, `.chart-wait` | yes | `.dashline` |
| `--primary-hover` | `#1D222C` | `#F3F2EC` | primary hover | pressed fill for filled primaries; **not** for dark Start focus (Q12 outlined) | `.primaryPressed` |
| `--primary-ring` | `rgba(244,245,241,.26)` | `rgba(29,34,45,.24)` | inner ring of filled primary | yes for filled primaries | `.primaryRing` |
| `--scrim` | `rgba(27,31,39,.30)` | `rgba(6,8,12,.55)` | sheet scrim | **only if** the detail page is a custom overlay. With system `.sheet` + detents the dimming is the system's (handoff: "系统弹层照常"). Decide once | (`.scrim`) |
| `--sheet-lift` | top hairline + soft shadow | chalk hairline only | sheet edge | same caveat as scrim. With a system sheet use `.presentationBackground(NotebookColor.sheet)` and accept system chrome | — |
| `--scene-edge` | 1 px hairline + 1–2 px shadow | chalk hairline 6 % | frame of the taped painting | yes (overlay stroke; shadow only in light) | `NotebookStyle.sceneEdge` |
| `--coral` | `#E8735C` | `#EC7B63` | the walker's head in placeholders | **no**: "never in the chrome". The real figure is drawn by `SceneView`; `SceneTheme.dark.coral` is `#EE8A6E` (differs, untouched) | — |
| `--fog`, `--sky-clear`, `--sky-rain`, `--sky-empty`, `--sky-dusk`, `--dusk-ground`, `--hill-o` | — | — | scene placeholder only | **no**: `SceneView` paints the sky and hill (`SceneTheme.light.paper #F7F4EE`, `SceneTheme.dark.paper #171B26`) | — |
| `--desk`, `--bezel` | — | — | presentation page, phone bezel | no | — |
| `--f-*` | fonts | — | — | `App/Notebook/NotebookFont.swift` | — |

**Dark `Start focus` (Q12, outlined).** The mock doesn't draw it: in dark, `.primary` stays filled (bg `--ink` chalk, fg `--paper`). Proposed spec, matching the existing outlined grammar (`.toggle` / `.pill`, which are 1 px pen outlines, radius 4):
- height 50, radius 4, transparent fill, **1.5 pt `--ink` stroke**, label and icon in `--ink` (12.7:1 on paper);
- pressed state `--pen-wash-2`;
- the same button flips in place to `End focus` (Q1).

The owner still has to say whether **other** dark primaries (paywall "Unlock", onboarding "Continue", delete-all confirm) stay filled. Q12 names only Start focus.

### 3.5 Tokens and colours elsewhere that have **no** night value (dark must be invented before those screens ship)

| Where | Token or literal (light) | Use |
|---|---|---|
| `unlock-settings-methods.html` 2nd `:root` | `--rust:#9A3A2A` ("correction ink: destructive actions only, 6.4:1 on paper") | `.drow.danger b`, `.drow.danger .mi`, `.primary.rust` (bg, inset ring `rgba(244,245,241,.3)`), `.secondary.rust` |
| same | `#83301F` | `.primary.rust:hover` |
| same | `--edge:rgba(100,108,126,.8)` ("printed outline of a control, 3.6:1 on paper"; I measure **3.29:1** composited on `#F4F5F1`) | control outlines |
| same | `rgba(100,108,126,.5)` dotted leaders (`.ld`, `.toc .lx::after`); `rgba(82,91,108,.4)` (`.stub` dashed); `rgba(52,73,138,.04)` (`.scene-hit:hover`); `rgba(38,44,56,.08)` (shadow) | |
| `first-launch.html` | `#3A4150` + `rgba(244,245,241,.2)` | `.primary[disabled]` |
| `focus-and-feeling.html` | `#2E3546 → #465069 → #6F7DA3 → #8C9AC0` gradient + `#fff` text | `.lock` (Lock Screen backdrop for Live Activity, mock-only) |
| same | `#EEF0F4` | `.card-acts .pill:hover` |
| same | `#E9EBE7` | `.other` (another app's bg, mock-only) |
| same | `rgba(111,127,166,.17)` | 24-pt ruled lines of the focus page |
| same | `rgba(244,245,241,.7)`, `rgba(255,255,255,.12)` | Dynamic Island text and inset line |

### 3.6 Rust in dark (Q5: "same hue, enough contrast")

Computed with the `contrast.py` formulas (scratch script `scratchpad/dark/rust.py`). Light rust: hue 8.6°, L .38, S .57. In light: 6.37:1 on paper, 6.67 on sheet, paper-text-on-rust 6.37, contrast vs light coral 2.34.

| Candidate (same hue) | on dark paper | on dark sheet | dark-paper text on it | vs night coral `#EC7B63` |
|---|---|---|---|---|
| `#D57767` (L .62) | 5.05 | 4.50 | 5.05 | 1.14 |
| `#D9806F` (L .64) | 5.51 | 4.91 | 5.51 | 1.04 |
| `#DE9387` (L .70) | 6.54 | 5.83 | 6.54 | 1.14 |
| `#D29389` (L .68, S .45) | 6.27 | 5.59 | 6.27 | 1.09 |
| keep `#9A3A2A` as a **fill** with chalk `#E7E6DF` label | (as text: 2.28 ✗) | — | chalk on it **5.57** | — |

Two clean options:

- **(A) One token.** `--rust` dark `#D9806F`, used both as text and as button fill (label `--paper`).
- **(B) Two tokens.** `--rust` (ink) dark `#DE9387` for the danger row's text and icon, plus `--rust-fill` = `#9A3A2A` in **both** modes for the destructive button, label chalk in dark and paper in light. The pressed fill would be `#83301F` light and `#7E2E20` dark (chalk on it 7.30).

Either way, any dark rust that passes AA has **coral's lightness and hue**. It sits on a settings sheet, far from the painting, but the owner should see it once. `--edge` dark candidate: ink-3 at 70 % gives about 3.4:1 on dark paper (`#6E7480`).

### 3.7 Opacity and geometry constants the dark block changes

- `--margin-o` .85 → .8 on the page.
- Sheet margin rule .5 in both modes (not tokenised).
- `--hill-o` .4 → .62 is placeholder-only.
- `.night .phone` bezel shadow is mock-only.
- Tally "off" marks: pen at **.22** opacity in both modes (`.tally .off{opacity:.22}`).
- Grabber `ink-3` at .75.

---

## 4. Contrast checks

### 4.1 `src/dark/contrast.py` (what it checks; output verbatim, re-run 2026-10-09)

It implements WCAG relative luminance, `cr(a,b)`, and `mix(a,b,t)` (sRGB lerp, used for the "faded" washes = 50 % toward sheet, i.e. `.c-later`). For each mode it checks:
- ink, ink2, ink3 and pen on paper and on sheet;
- ink on each wash, and on the wash faded 50 % toward sheet;
- each wash against the sheet;
- primary text (paper on ink).

Dark only, it adds rule, markband and margin vs paper, pen vs wash-band, ink3 on band, and ink2 on the dusk-sky top `#1F2538`.

```
DARK
  ink   on paper 12.72  sheet 11.33
  ink2  on paper 7.15  sheet 6.37
  ink3  on paper 5.42  sheet 4.83
  pen   on paper 7.42  sheet 6.60
  ink on wclear 7.02  (faded #413836 9.10)  wash vs sheet 1.61
  ink on wcloud 7.14  (faded #333A50 9.01)  wash vs sheet 1.59
  ink on wrain  4.66  (faded #3E4861 7.28)  wash vs sheet 2.43
  primary text (paper on ink) 12.72
LIGHT
  ink   on paper 12.79  sheet 13.39
  ink2  on paper 6.24  sheet 6.54
  ink3  on paper 4.81  sheet 5.04
  pen   on paper 7.78  sheet 8.14
  ink on wclear 10.09  (faded #F6E8DA 11.65)  wash vs sheet 1.33
  ink on wcloud 9.04  (faded #E2E4EE 11.05)  wash vs sheet 1.48
  ink on wrain  5.00  (faded #C3CADC 8.54)  wash vs sheet 2.68
  primary text (paper on ink) 12.79
dark rule vs paper 1.58, markband vs paper 2.20, margin vs paper 3.56, pen vs wash-band 5.79
dark ink3 on band 4.23; ink2 on dusk top #1F2538 6.84
```

### 4.2 Extra pairs I computed (same formulas; script `scratchpad/dark/matrix.py`)

| Pair | Light | Dark | Verdict |
|---|---|---|---|
| ink-3 on wash-band | 4.24 | 4.23 | **< 4.5. Never set ink-3 text on the band or a bar track** |
| ink-2 on wash-band | 5.51 | 5.59 | ok |
| pen on wash-band (bar fill) | 6.86 | 5.79 | ok |
| `--dashline-2` composited on paper / sheet | 2.40 / 2.43 | 2.85 / 2.70 | below 3:1 (non-text). OK only because every dashed frame carries a text label ("No age line yet", "Hidden with the number", "Tap to show") |
| `--hatch` composited on sheet | 1.64 | 1.85 | decorative; the hidden state must always say so in text |
| mark-band vs paper | 1.50 | 2.20 | decorative; the pen dot carries the value (pen vs mark-band 5.18 / 3.37) |
| margin rule vs paper | 1.72 | 3.56 | decorative |
| ink-3 dashed `m-dash` (pending micro-mark) on paper | 4.81 | 5.42 | ok |
| `.c-seg` labels: ink on wash-rain | 5.00 | 4.66 | passes, just above 4.5 at 11.5 SC. Don't lighten `--wash-rain` dark |

### 4.3 Gaps in contrast coverage

- `contrast.py` doesn't cover `--rust`, `--edge`, the disabled primary, the dark **outlined** Start focus (ink on paper 12.7, fine), or tally `.off` (pen at .22, decorative).
- **The app's XCUITest audit** (`UITests/AccessibilityAuditTests.swift`) runs English and pseudo-language passes in the default (light) appearance only. It exempts the bottom `bottomUnmeasurable = 120` pt, so the Home actions row (y = 762–812) is **never** contrast-audited.
  Recommend adding dark passes (`LaunchScenario.appearance = .dark`) for Home, one detail sheet and settings.
- The scene canvas (`Scene.canvas`) stays exempt as placeholder art.
- There's no app unit-test target (only `LongroadUITests`). A Linux-runnable guard in the style of `Tests/VitalsCoreTests/DynamicTypeSourceGuardTests.swift` (it reads `App/` sources) could parse the hex table in `App/Notebook/NotebookColor.swift` and assert the §4.1/4.2 pairs. That keeps the mock's numbers enforced. `SceneTheme` already has the equivalent test in `SceneRenderingTests`.

---

## 5. Dark Home and dark detail pages (p1–p3)

### 5.1 Dark Home (`NIGHT` = `BASE` with `night:true`)

The data is identical to the approved light Home (`BASE`):
- `time '10:00'`, `date 'Thu, Oct 9'`, today `A 25-min walk will do`;
- entries `BASE_SLOPE_E`, `BASE_WEATHER_E`, `eBody(SRC.body)` (hidden by default), `eRoad(R_BASE, 0.62, 'slept 7 h 20 min')`.

Differences are all token-driven:
- slate page; chalk text; lighter pen; dimmer margin (.8);
- tape laid flat (`--tape-blend normal`);
- scene panel with a chalk hairline and no shadow (`--scene-edge`);
- scene placeholder = `--sky-dusk` plus `x-hill-ground` silhouette (`.gr{fill:var(--dusk-ground);opacity:.92}`), hill opacity .62. **In the app all of this is `SceneView` (`SceneTheme.dark`)**, already "redrawn, not dimmed".
- The Start focus primary is **filled chalk** in the mock; Q12 overrides it to **outlined** (§3.4).
- `.m-dot` (micro-mark dot) uses `stroke:var(--paper)` and `.c-end` uses `stroke:var(--sheet)` as knockouts. They become dark rings automatically; keep them token-bound, not white.

### 5.2 Dark Slope page (p2 = `slopeSheet(SLOPE_GENTLE(SRC.slope))`) and dark Weather page (p3 = `weatherSheet(W_BASE)`)

These are the approved light pages with the night tokens; no structural change.
- **Slope:** `top('Slope','since Fri, Oct 3','slope')`, title `Gentle slope · Steady`, tier scale with pencil ring `x-ring` around `Gentle / Steady`, big `46` `ms`, fig-cap `Heart rate variability, 7-night average`, conf `High confidence` (3 tally marks).
  - Facts: `Your usual range` `41–55 ms` `Within range` · `Sleeping heart rate` `54 bpm` `Last night`.
  - Section `Last 28 nights` (`Sep 12 – Oct 9`): chart with hatched band, dots, 7-night line, end dot, Reenie note `within your usual` and arrow `x-arrow`.
  - `How it's figured`, then `Data source`: WHOOP and Apple Watch rows with `Open WHOOP` / `Open Health` links.
- **Weather:** `top('Weather','forecast at 10:00 AM','weather-clear')`, title `Clear until 2:10 PM`, big `4h10m`, cap `Focus time left before the afternoon dip`, conf `Medium`.
  - Facts: `Then cloudy` `2:10 PM` `A dip until 8:00 PM` · `Rain` `8:00 PM` `In a dip. A walk helps.`
  - `Rest of today` strip (washes, `less sure` cut at 6 PM, `Now` rule), `How it's figured`.
  - `How often it's right`: bars `This forecast` 72 %, `Always "cloudy"` 51 %, and the hatched baseline bar; header number `48 of your ratings`.
  - `Data source` (three rows incl. `Your ratings` `48 focus check-ins since Aug 20`).
- **Dark-specific details to carry over:**
  - `.c-later` (the "less sure" tail) = sheet at 50 % over the wash. In dark that fades toward slate; contrast is fine (§4.1 "faded" lines).
  - Hatch pattern colours: band `--wash-band` + hatch line `--hatch`.
  - Bar `.fill` = pen.
  - Base bar = ink-3 hatching on the band track.
- **Owner overrides that hit these pages:**
  - Q7: add one line "Data by WHOOP" to detail pages whose reading comes from WHOOP. The slope's HRV and sleeping HR are WHOOP-sourced when `nightSource == .whoop`.
  - Q9: any "effort" wording becomes "resistance". The night mock has none.

### 5.3 Scene panel in dark: what the view layer can and can't do

- `SceneView(parameters:context:)` reads `@Environment(\.colorScheme)` and picks `SceneTheme.dark`: paper `#171B26`, apricot `#6B5433`, lavender `#232A40`, mist `#2E3546`, grayBlue `#8391B8`, sand `#4A3D2C`, ochre `#B08A55`, coral `#EE8A6E`, ink `#ECE6DA`. These are placeholder values "until the art is final" (`SceneTheme` doc).
  They differ from the mock's dusk placeholder; that's fine, because the panel is "the painting taped in". Don't touch `Sources/SceneRendering`.
- In the new layout `SceneView` sits in a 358 × 270 framed panel instead of full-bleed (`.ignoresSafeArea()` in `SceneScreenContent.sceneLayer`). The frame stroke, tape and margin rule are view layer.
- `AppRootView` applies `.sceneTint()` (`Sources/SceneRendering/SceneTint.swift`, ink). The notebook needs `.tint(NotebookColor.pen)` at the root. Keep `.sceneTint()` in Widget and Live Activity, which are unchanged.

---

## 6. The four Home states

### 6.0 Shared "not yet" pieces (mock code to component)

| Mock | Behaviour | Proposed component |
|---|---|---|
| `entryHTML` with `e.pending` | `li.entry.is-pending`. Margin icon `ink-3`; title (`.ttl`) `ink-2`; value `<span class="val none">—</span>` (em dash, Reddit Mono, ink-3); micro-mark `markPending()` = one dashed baseline (`m-dash`: ink-3, 1.5, dash 2.5 3); context = what it waits for. Same four parts and columns; chevron kept; tappable | `NotebookEntry(state: .pending(title:, context:, stamp:))` |
| aria label | `"<Label>, not yet: <title>. Open details"` (pending) / `"<Label>, <title>. Open details"` | VoiceOver label pattern (keys §9) |
| stamp | `not yet` (first run) or the time (`7:52 AM`) | — |
| `markSteps(done, n)` | n short rules, gap 4; solid (`m-solid`, ink 2) for done, dashed (`m-dash`) for still to come | `MicroMark.steps` (only if the owner keeps a steps mark somewhere after Q10) |
| `.prule` | 2-pt pen line under the today sentence, filled to `--p` | `TodayLine(progress: Double?)` (Q11) |
| `.entry.inked` | when an entry's title changes on data arrival: `.tx` and `.mi` fade in, `ink .7s ease` from opacity 0; off under Reduce Motion | `.transition(.opacity)` keyed on content; respect `accessibilityReduceMotion` |
| `.chart-wait` | 112-tall dashed frame (`--dashline-2`), SC 12 ink-2 label | `ChartWaitFrame("No age line yet")` |
| `.c-wait` + legend `lg-wait` | today's column as a dashed **pen** vertical line, no end point; legend `Today, not in yet` | chart option `todayPending: true` |
| `.checks` | rows ≥ 56 pt, ruled; icon 24 at x −55 (margin column): `check` in pen (done) / `pending` in ink-3 (wait); title 15/500; sub 13 ink-2; right value Reddit Mono 15 + `<small>`; optional pen hint `em` 12; VoiceOver suffix `, done` / `, not yet` | `NotebookChecklist` |
| `.when` | ruled rows; SC label 12.5 ink-2; text 15 ink; `li.next` label in pen + 8-pt pen dot at x −46 | `NotebookTimeline` |
| weather margin icon | `pending` instead of a sun when there's no forecast | icon rule: `weather == nil → pending` |

### 6.1 First run (`FIRST`, phone p4; caption "tonight, history importing")

**Mock (verbatim):**
- time `7:45`, date `Thu, Oct 9`. Today line label **`now`**, text **`Getting your history from WHOOP`**, progress `[58, '52 of 90 days read']`.
- Scene `{ sky:'empty', hill:'dash', x:212, sketch:true }`, aria `dashed slope, blank sky, figure still a sketch`.
- Entries:
  - Slope: pending, stamp `not yet`, title `After tomorrow morning's score`, ctx `dashed until then`; sheet `firstSheet('Slope','slope')`.
  - Weather: icon `pending`, stamp `not yet`, title `Starts tomorrow morning`, ctx `from when you wake`; sheet `firstSheet('Weather','pending')`.
  - Body age: pending, stamp `not yet`, title `Calibrating`, ctx `a few weeks`; sheet `firstSheet('Body age','body-age')`. **Not veiled** in the mock.
  - Today's road: **live**, `R_FIRST`. Stamp `7:45 PM`, title `71% of today's road`, value `7,180 steps`, `markRoad(0.71)`, ctx `steps only so far`.
- `firstSheet` (Slope, Weather and Body age share it): `top(label,'not yet',icon)`, then:
  - title `Your first hillside arrives after tomorrow morning's score`;
  - lead `Longroad needs a few weeks to learn your normal. Until then, the figure is an unfinished sketch. That's an honest "not yet," not an error.`;
  - section `Getting your history` (header number `52 of 90 days`): bars `From WHOOP` 58 % `52`, `From Apple Health` 100 % `90`; small `Days read, of the last 90. Everything is worked out on this iPhone, and your data stays here.`;
  - section `What comes when`:
    - (`next`) `Tomorrow morning`: `The first score comes in and today's hillside is drawn, with the figure still in sketch.`
    - `The first few weeks`: `The figure stays a sketch while Longroad calibrates. Its place on the path follows your steps from day one.`
    - `After about a month`: `The slope is drawn against your own normal.`
    - `Over the following months`: `Once there's enough data, body age appears. Slower changes come into view after that.`
  - fine print `For general wellness only. Not a medical device. Talk with your doctor about medical decisions.`;
  - sources WHOOP `Sleep, recovery and workouts` `Open WHOOP`; Apple Watch `Heart rate, steps and VO2 max` `Open Health`.
- `roadSheet(R_FIRST)`:
  - title `71% of today's road`, big `7,180`, cap `Steps so far today`, conf **`Low`**;
  - facts `Slept` `—` `Not in yet` · `By bedtime` `~7,900 steps` `At today's pace, by 11 PM`;
  - chart `Steps today` `6 AM – 11 PM` with projection legend `Steps so far` / `At today's pace`;
  - how `Until Longroad knows your usual day, your place on the road follows today's steps against a typical one. Last night's sleep joins in once your history is in.`;
  - sources Apple Watch `Steps, all day`; WHOOP `Last night's sleep, once it's in`.

**Owner overrides:**
- **Q11:** drop every number about the backfill. That covers the `.vh` "52 of 90 days read", the section header `52 of 90 days`, both bars with `52` / `90`, and "Days read, of the last 90".
  Replace them with one qualitative sentence and one thin pen line that fills with the backfill. That's the **same line** as under the today sentence, and the same shape as the focus timer (Q2).
  VoiceOver reads a `ProgressBucket` word (`Just started` / `Halfway through` / `Almost done`; `Sources/AppPresentation/Common/ProgressBucket.swift`).
- **R-P6-36 / Q7:** "from WHOOP" can't be unconditional. For Apple-Watch-only users the backfill's `.whoop` phase is the Apple night reader answering in WHOOP's shape (`BackfillService`, T32).
  The shipped key is device-neutral: `scene.firstRun.fetchingHistory` = "Getting your history". Either keep it, or add per-source variants keyed on `WhoopConnectionPort.nightSource`.
- Sources rows and `Open WHOOP` only when `nightSource == .whoop` (existing `SceneScreenModel.showsWhoopLink`).
- "score" is WHOOP vocabulary. The shipped `scene.firstRun.waitingForFirstScore` says "…tomorrow morning's **data**", and so does `onboarding.finale.tomorrow.body`. Align the sheet title with that.

**How the app decides it today:**

| Mock element | Existing value | Note |
|---|---|---|
| status sentence | `SceneChromeState.firstRun(.fetchingHistory)` when `backfillPhase ∈ {.whoop, .health, .replay}`, or `.firstRun(.waitingForFirstScore)` when `.completed / .notNeeded / nil` and the source is ready (`nightSource == .appleWatch \|\| whoopState == .connected`) | **gated on `!hasSnapshot`, which T36 makes false** (Finding 1) |
| scene: dashed + blank + sketch | `SceneScreenFrame.noData` sketch `[.dashedGround, .emptySky, .figureSketch, .lockedBody]` when there's no snapshot. **With the T36 unsettled snapshot:** `unsettledFacts` gives `statusTier nil → .dashedGround`; `hasSleepRecord` follows "this morning's main sleep" (`unsettledWakeSleep`), so the sky can be **non-empty** on a first-run morning; `isAgeCalibrating → .figureSketch + .lockedBody` | the mock's `x:212` (figure on the road) matches T36: position from today's steps on the **reference ladder** (35-year-old male) |
| road entry live | T36 snapshot `base.position` (and `projectedPosition`) | matches the mock's "against a typical one" wording; sourced from the unsettled snapshot |
| road conf `Low` | — | **no source**: no `DailyReport` before the first settlement. Omit the tally, or add a rule (owner) |
| road `Slept —` | `wakeSleep == nil` in the unsettled basis | — |
| progress line | `BackfillProgress` (`Sources/Ingestion/Backfill/BackfillProgress.swift`); the port only exposes `.phase` | new port field + pure fraction function (§8) |
| sentence "now" label | — | needs "is this a system state" (§7.1) |
| body age `Calibrating` | no `ageWeekly` yet (or `estimate.isCalibrating`) | §6.2 |

### 6.2 Body age calibrating (`CALIB`, phone p5; caption "figure still a sketch")

**Mock (verbatim):**
- Same as `BASE` except: scene `sketch:true` (cap `figure still a sketch · art to come`, aria `gentle slope, clear sky, figure still a sketch`), and the Body age entry is replaced by:
  `{ stamp:'Mon, Oct 6', title:'Calibrating · about 3 more weeks', val:'2 of 4', mark: markSteps(2,4), ctx:'checks passed', sheet: calibSheet }`. **Not veiled.**
- `calibSheet`:
  - `top('Body age','updated Mon, Oct 6','body-age')`, title `Calibrating · about 3 more weeks`;
  - fig big `2` `of 4`, cap `Checks passed. Walking speed sets the wait.` (no conf);
  - section `What it's waiting for`, checklist:

    | Row | Status | Title | Sub | Value | Hint (`em`) |
    |---|---|---|---|---|---|
    | 1 | done | `Scored nights` | `Overnight HRV and heart rate` | `21` `of 21` | — |
    | 2 | done | `Sleep regularity` | `Weeks with enough nights` | `4` `of 4 wks` | — |
    | 3 | wait | `Cardio fitness` | `VO2 max estimates from the watch` | `2` `of 3` | `one more` |
    | 4 | wait | `Walking speed` | `Weeks with walking data, of the last 8` | `1` `of 4 wks` | `~3 more weeks` |

    then small `If a watch reading still hasn't come in 8 weeks after your first scored night, it stops holding things up.`;
  - section `Last 12 weeks`: `<div class="chart-wait">No age line yet</div>`;
  - section `How it's figured`: `Body age compares slow-moving signals with typical people your age and sex. Until each one has enough data, the figure stays a sketch and its build stays in the middle.`;
  - sources Apple Watch `VO2 max and walking speed` `Open Health`; WHOOP `Sleeping heart rate and sleep timing` `Open WHOOP`.

**Owner overrides (Q10, Q4):**
- Show the **early estimate**: the centre `delta` and `interval` the AgeEngine already computes weekly (`BaselineAgeEstimate`; while calibrating `displayedDelta == nil`, `isCalibrating == true`). Labelled `Early estimate`, with **one** tally mark. The figure stays a sketch (`SketchFlags.figureSketch + .lockedBody`, unchanged).
- The detail page lists the **four gates and how many are met**. That means the checklist stays, and the header count "2 of 4" stays (as a fig or `h3n`).
- Drop:
  - "about 3 more weeks", "~3 more weeks" and "Walking speed sets the wait" (projections; Q10 picked counts, not time);
  - "About 2 yrs either way" (Q4; interval as values only, e.g. `35–39`);
  - "Calibrating · …" as the Home title (the Home now shows the estimate).
- Q4: Home body age is veiled by default (`Hidden for privacy` / `Tap to show` / `updates Mondays`). So the calibrating Home entry is the same veil; revealed, it shows the early estimate. **Confirm with the owner**, because the mock shows it un-veiled. Suggest: veil only when there's a number to hide (first run has none).
- "one more" (VO2) is plain arithmetic (3 − total), allowed; the owner can drop it for symmetry.
- Spec 6.4 / §14 ("no age while calibrating") is revised by Q10. The scene's age line (`AgeLineFormatter`, `.calibrating` text "Calibrating") is unchanged.

**The gates in code** (`Sources/AgeEngine/CalibrationGate.swift`, constants `AgeParameters.Display.CalibrationExit`, counts `Sources/Ingestion/Engine/CalibrationGateInputs.swift`):

| Checklist row | Field(s) | Passes when | Mock value |
|---|---|---|---|
| Scored nights | `scoredNights` (cumulative `isScored` nights) | `≥ 21` | `21 of 21` |
| Sleep regularity | `sriValidWeeks` (weeks in the last 35 days with an SRI week value) | `≥ 4` | `4 of 4 wks` |
| Cardio fitness | `vo2MaxSamples` (last 8 weeks), `vo2MaxSamplesTotal` (cumulative) | `(window ≥ 1 && total ≥ 3) \|\| (window == 0 && daysSinceFirstScored ≥ 56)` → second case = **exempt, not counted** | `2 of 3` (= total) |
| Walking speed | `walkingSpeedWeeks` (weeks with ≥ 1 iPhone sample, last 8) | `(weeks ≥ 1 && weeks ≥ 4) \|\| (weeks == 0 && daysSinceFirstScored ≥ 56)` | `1 of 4 wks` |

Rows that need copy the mock lacks:
- an **exempt** state (gate passes because there's no source after 56 days). Suggest the "What moves it" wording `not counted`;
- VO2 "total ≥ 3 but none in the last 8 weeks" (not passed). Suggest a sub-line such as `None in the last 8 weeks`.

**Data path:** `AgeService.persistWeekly` writes the event `kind == "ageWeekly"`, detail `AgeWeeklyEvent { ageEngineVersion, weekIndex, estimate: BaselineAgeEstimate, gate: CalibrationGateInputs, bodyShape, vo2 }`. The `_ageWeekly` state row holds the estimate but **not** the gate, so read the event. `VitalsStore.events(kind:)` exists.
The counts refresh only at the weekly update (Mondays, or right after backfill completes, which invalidates `_ageWeekly`). That's why the mock's stamp reads `updated Mon, Oct 6`. Keep that stamp; never present them as live.

**Early-estimate numbers** (pure function, mirroring `AgeLineFormatter.ageLine`, rounding `.toNearestOrAwayFromZero`):
- `point = actualAge + round(delta)`, `range = actualAge + round(interval.lower) … actualAge + round(interval.upper)`, with the point clamped inside the range.
- **No** daily status adjustment, since Q10 says "weekly centre and interval".
- Title category: `BodyAgePresentation.classify(displayDelta: round(delta))`. |Δ| ≤ 4 means on par (R-P7-33), so the mock's "3 yrs younger than 40" style must not be used for |Δ| ≤ 4.
- `actualAge` comes from the profile (`SettingsPort.profileSettings` / `HealthProfileFacts`, the same source as `AgeService`'s `profile.ageYears`, floored).
- Opt-out (`AppPreferences.bodyAgeOptOut`): no entry content at all (existing rule: the report omits body age).

**Chart while calibrating:** keep `No age line yet` (Q10 doesn't ask for a line). Every week's `ageWeekly` already has `delta` and `interval`, so an early line could be drawn later with no new algorithm. Note it as an option for the owner.

### 6.3 Steep and rain (`STEEP`, phone p6; caption "a Recover day")

**Mock (verbatim):**
- time `2:40`. Today `Take it easy today`; label `today`, no progress.
- Scene `{ sky:'rain', hill:'steep', x:104 }`, cap `placeholder · steep, rain`, aria `steep slope, rain`.
- Entries:
  - Slope: stamp `since Oct 7`, title `Steep slope · Recover`, value `34 ms`, `markRange(26,62,41,55,34)`, ctx `usual 41–55`.
  - Weather: icon `weather-rain`, stamp `2:40 PM`, title `Rain until 4:30 PM`, value `1h50m`, strip `[[110,'rain'],[200,'cloud'],[170,'rain']]`, ctx `hit rate 72%`.
  - Body age: veiled.
  - Road: `R_STEEP` `38% of today's road`, `3,410 steps`, `markRoad(0.38)`, ctx `slept 5 h 50 min`.
- `slopeSheet(SLOPE_STEEP)`:
  - stamp `since Tue, Oct 7`, title `Steep slope · Recover`, ring on `Steep / Recover`, big `34 ms`, conf `High`;
  - facts `Your usual range` `41–55 ms` **`Below range`** · `Sleeping heart rate` `61 bpm` `Last night`;
  - chart `HRV_STEEP` (dom 22–62, ticks 30/40/50), end `34`, Reenie note **`below your usual`** at (289,143) with **`x-arrow-low`** (new asset, §11);
  - aria `Nightly HRV over the last 28 nights. The 7-night average fell over the last week and ends at 34 ms, below your usual range of 41 to 55 ms.`
- `weatherSheet(W_RAIN)`:
  - stamp `forecast at 2:40 PM`, icon `weather-rain`, title `Rain until 4:30 PM`, big `1h50m`, cap **`Until the dip lifts`**, conf `Medium`;
  - facts `Then cloudy` `4:30 PM` `Lighter until 7:50 PM` · **`Rain again`** `7:50 PM` `Into the evening`;
  - range `2:40 – 10:40 PM`, strip rain/cloudy/rain, **no** "less sure" cut (`later:null`);
  - aria `Forecast: rain now until 4:30 PM, cloudy from 4:30 PM to 7:50 PM, then rain into the evening.`
- `roadSheet(R_STEEP)`: slept `5 h 50 min` `1:20 AM – 7:10 AM`, by bedtime `~6,200`.

**How the app decides it today:**
- `StatusTier.recover` → `SlopeTier.steep` (`SlopeTier(tier:)`). "Steep · Recover" means tier key `steep` with words `Steep` / `Recover` (`TIERS` in the mock).
- Weather `.rain` at `now` comes from `SceneTimelineBuilder.parameters(at:snapshot:).weather` (the snapshot's `weatherTimeline`). The next transitions come from the same timeline.
- Today line = snapshot subtitle = ActionEngine copy D `Take it easy today` (`ActionConstants+Copy.swift`, en exact). `SceneChromeState.subtitle(text)`.
- Rain streaks and the steep hill are `SceneView`'s job (placeholder only in the mock).
- Readout specifics belong to the Home map: "Below range" (band position) and the caption choice "Until the dip lifts" vs "Focus time left before the afternoon dip" (state of the current segment). Every one must be a port field or pure function over existing `DailyReport.readiness` and the weather timeline, not a new rule.

### 6.4 Apple Watch only (`AW_WAIT` then `AW_SYNC`, phone p7)

**Mock before the sync (verbatim):**
- time `7:52`. Today label **`now`**, text **`Waiting on sleep data`**.
- Scene `{ sky:'empty', hill:'dash', x:32 }`, cap `placeholder · slope not set yet`, aria `dashed slope, blank sky`. The figure is **not** sketched.
- Entries:
  - Slope: pending, stamp `7:52 AM`, title `On hold until last night's data`, ctx `dashed for now`.
  - Weather: icon `pending`, pending, stamp `7:52 AM`, title `Starts with last night's sleep`, ctx `after the sync`.
  - Body age: veiled, sources `SRC_AW.body`.
  - Road: `R_AW`. Stamp `7:52 AM`, title `7% of today's road`, value `520 steps`, `markRoad(0.07)`, ctx `sleep not in yet`.
- `slopeWaitSheet`:
  - `top('Slope','on hold','slope')`, title `Waiting on sleep data`;
  - lead `Last night's data hasn't come in yet, so today's reading is on hold.`;
  - facts `Your usual range` `41–55 ms` `From your past 4 weeks` · `Last night's HRV` `—` `Not in yet`;
  - `Last 28 nights` chart with `c-wait` and legend `Usual range` / `7-night average` / `Today, not in yet`, Reenie note `not in yet`;
  - section `Why it waits`: `Your watch hands last night's sleep to the Health app after you wake. Until it arrives, the slope is drawn dashed. Longroad never shows yesterday's reading as today's.`;
  - sources Apple Watch only: `Sleep, overnight HRV and heart rate` `Open Health`.
- `weatherWaitSheet`:
  - `top('Weather','on hold','pending')`, title `Starts with last night's sleep`;
  - lead `The forecast starts from when you woke and how you slept. Both come in with last night's data, and until then the sky stays blank.`;
  - facts `Woke up` `—` `Not in yet` · `Slept` `—` `Not in yet`;
  - `How it's figured`, then `How often it's right` (72 % / 51 %, `48 of your ratings`);
  - sources Apple Watch `Sleep, wake time, workouts, daytime heart rate` `Open Health`; `Your ratings` `48 focus check-ins since Aug 20`.
- `roadSheet(R_AW)`: conf `Medium`, `Slept` `—` `Waiting on sleep data`; how `Your place on the road blends last night's sleep with today's steps. Until last night's sleep comes in, only steps count.`; source `Steps and last night's sleep`.

**After the sync (`AW_SYNC`):**
- time `8:00`, today `A 25-min walk will do`, scene gentle and clear, `x:74`.
- Slope `since Oct 3` `Gentle slope · Steady` `46 ms`; weather `Clear until 12:40 PM` `4h40m`; road `R_SYNC` `24% of today's road` `610` `slept 7 h 05 min`.
- Entries whose title changed get `.inked` (fade-in). **"Nothing on this phone names WHOOP"** (sources `SRC_AW`).

**How the app decides it today:**

| Mock element | Existing value |
|---|---|
| Apple-only | `WhoopConnectionPort.nightSource == .appleWatch` (`NightSource.appleWatch`). `SceneScreenModel.showsWhoopLink` is already `nightSource == .whoop` |
| "Waiting on sleep data" | snapshot subtitle = `SubtitleComposer` system state `AppCoreConstants.Subtitle.awaitingNightData` (en **"Waiting on sleep data"**, zh "等待昨晚的数据"). Chosen when `facts.isProvisional && appleNight` (cycle ID prefix of `AppleNightRecord`). WHOOP equivalent: `awaitingScore` "Awaiting WHOOP score". `needsReauth` → "Reconnect WHOOP". **But for an unsettled snapshot `appleNight` is false** (Finding 2) |
| dashed hill + blank sky | `SceneComposer`: no sleep record → `[.dashedGround, .emptySky]`, weather nil, the ladder's sleep term 0 ("only steps count", matching the mock's how-text) |
| figure not sketched, 7 % | `facts.watchWornYesterday && stepsNow != nil` → position on the personal ladder |
| slope pending lead | `ReportCopy.hazeAwaitingScore` en **"Last night's data hasn't come in yet, so today's reading is on hold"** (device-neutral since T35). This is the mock's lead minus the final period. Use `ReportCopy.haze(reason)` for every pending-page lead (§7.3) |
| pending reason | `DailyReport.haze` `.full([.awaitingScore])` (provisional) or `.full([.noSleepRecord])` |
| sources rows | per `nightSource`: Apple-only lists Apple Watch only and **no** "Data by WHOOP" (Q7) |
| "inked" on arrival | view-level transition on content change after `SceneScreenModel.reloadIfSceneChanged()` / `load()` |

### 6.5 Lock state (not in this mock) and the pre-entitlement seconds

- `SceneChromeState.locked(LockReason)` is exclusive. `drawsLastScene == false`, so `parameters(at:)` returns `SceneScreenFrame.noDataParameters` (full line art); this is Q6 / R-P5-B6, already implemented.
  The lock card is in `unlock-settings-methods.html` (`AccessibilityID.Locked.*` kept). "Unlock" opens the paywall first (Q6, R-P6-8; `model.requestPaywall(from: .locked)`, existing).
  **Open:** do the four entries show while locked? R-P5-B6's spirit says no last values: show pending "not yet" rows, or hide them behind the card. The owner or the unlock map should decide.
- `.pendingEntitlement(drawsLastScene:)` (≤ 5 s cold start, R-P6-23): no prompts, taps are no-ops, the scene follows the access cache. The new Home needs a rule for the entries in these seconds; suggest rendering them as pending with no stamps. No mock covers it.
- Dark lock card: the card uses `--sheet` / `--paper` tokens. Its focus-mock Lock-Screen gradient is mock-only (Live Activity is out of scope until the last step).

---

## 7. Existing state machinery: reference for the plan

### 7.1 `SceneChrome.resolve` (`Sources/AppPresentation/Scene/SceneChrome.swift`) → new today-line slot

The priority table is unchanged (R-P6-22): 0 pending entitlement → 1 locked → 2 pendingStart → 3 notice → 4 setup → 4½ trialEndingSoon → 5 firstRun → 6 subtitle → 7 empty.

| `SceneChromeState` | Today slot in Notebook | Margin label | Existing key or text | Mock |
|---|---|---|---|---|
| `.pendingEntitlement` | empty | — | — | — |
| `.locked(reason)` | hidden; lock card instead | — | `locked.*` | unlock mock |
| `.pendingStart` | **becomes dead under Q1** (no tap-to-start): `GestureArbiter.startReading`, `SceneScreenModel.pendingStartAt`, `SceneChromeInputs.pendingStart`, key `scene.pendingStart` | — | "Tap again to cancel" | — |
| `.notice(n)` | one sentence, 3 s | `now` | `scene.notice.startFailed` / `.endFailed` / `.ratingNotSaved` | — |
| `.setup(p)` | sentence as a pen link (was a capsule) | `now` | `scene.setup.reconnectWhoop` / `.connectWhoop` / `.completeProfile`, hint `scene.setup.hint` | other maps |
| `.trialEndingSoon` | pen link → paywall | `now` | `scene.trialEndingSoon`, hint `scene.trialEndingSoon.hint` | other maps |
| `.firstRun(.fetchingHistory)` | sentence + **progress rule** (Q11) | **`now`** | `scene.firstRun.fetchingHistory` "Getting your history" | **FIRST** |
| `.firstRun(.waitingForFirstScore)` | sentence | `now` | `scene.firstRun.waitingForFirstScore` "Your first hillside arrives after tomorrow morning's data" | — |
| `.subtitle(text)` (system state) | sentence | **`now`** | backend copy: `subtitle.awaitingScore` "Awaiting WHOOP score", `subtitle.awaitingNightData` "Waiting on sleep data", `subtitle.needsReauth` "Reconnect WHOOP" | **AW_WAIT** |
| `.subtitle(text)` (action) | sentence | `today` | ActionEngine copy, e.g. "A {N}-min walk will do", "Take it easy today" | BASE, STEEP |
| `.empty` | empty | `today` | — | — |

**Gap:** the view receives the subtitle as a rendered string and can't tell a system state from an action. That matters for the `now` / `today` label.
- Options: add a port field (the snapshot's `isProvisional` / `needsReauth`, i.e. what `SubtitleComposer.systemState` saw), or always label `today`.
- String-matching against `SubtitleComposer.catalog` is deterministic but fragile.
- This is a design question for the owner.

### 7.2 `SketchFlags` (`Sources/SceneEngine/SketchFlags.swift`), set by `SceneComposer`

| Flag | Set when | Mock mark |
|---|---|---|
| `.dashedGround` | `effectiveStatusTier == nil` (PENDING / UNSCORABLE / provisional / TRAVEL / missing), or no sleep record | dashed hill (`x-hill-dash`) |
| `.emptySky` | no sleep record, or weather nil | blank sky; weather entry pending with `pending` icon |
| `.figureSketch` | watch worn too little yesterday / HealthKit unreadable (also position u = 0), or age calibrating | faded walker + open head ring (`x-head-ring`), no coral |
| `.lockedBody` | age calibrating (with figureSketch) or body-age opt-out (alone) | — |

### 7.3 Pending reasons → copy (all existing, device-neutral, `Sources/Insights/Report/ReportCopy.swift`, catalog keys `report.haze.<rawValue>`)

| `HazeReason` | `isFull` (slope pending) | en |
|---|---|---|
| `awaitingScore` | yes | "Last night's data hasn't come in yet, so today's reading is on hold" |
| `unscorable` | yes | "Last night's data couldn't be scored, so there's no reading for today" |
| `noSleepRecord` | yes | "No sleep was recorded last night" |
| `travelNotAssessed` | yes | "You're traveling across time zones, so today isn't assessed" |
| `weekWindowThin` | yes | "Too few nights this week to place you in your range" |
| `bandNotEstablished` | yes | "Still learning your personal range" |
| `stale` | yes | "The latest data is more than a day and a half old" |
| `watchWearLow` | no (road/figure) | "Your watch wasn't worn long enough yesterday" |
| `appleDataUnavailable` | no (road/figure) | "Apple Health data isn't available right now" |
| `bodyAgeCalibrating` | no (body age) | "Body age is still calibrating" |

The mock only writes Home-entry titles and contexts for first run and awaiting. The other reasons (unscorable, travel, thin week, band not established, stale, watch wear, Apple data unavailable) need short entry titles and contexts in the same voice. Write them as catalog keys (§9), or have the owner approve reusing the haze sentence as the entry's context.

### 7.4 Backfill (`Sources/Ingestion/Backfill/`)

- `BackfillProgress.Phase`: `whoop` (night pages: sleeps, recoveries, cycles, workouts; for Apple night source the Apple reader answers in WHOOP's shape), `health` (Apple daytime aggregates), `replay` (one full engine replay), `completed`, `notNeeded`.
- Measurable progress fields:
  - `BackfillResourceProgress.daysCovered(windowEnd:windowDays:)`. Doc: "调试页的「x/90 天」". `isDone` gives the full window; otherwise the days from `windowEnd` back to `oldestStart`.
  - `dailiesIngested` for the health phase. `DebugDigest.backfillRow` already shows "WHOOP <resource> x/90 天" and "Apple 日聚合 x/90".
  - `BackfillPlanner.windowDays` (90).
- `ScenePort.backfillPhase()` returns only `.phase` (adapter `await backfill.progress()?.phase`).

### 7.5 Data the readouts read (states-relevant subset)

- `DailyReport` (`InsightsPort.report(for:)`): `settlementKind` (`final` / `provisional` / `corrected`), `haze`, `confidence: ConfidenceLevel?` (`low` / `medium` / `high` → 1 / 2 / 3 tally marks, `conf()` in the mock: High 3, Medium 2, Low 1), `baseline` (`validHRVNights`, `isTentative` < 21, `bandEstablished`), `bodyAge: BodyAgeSummary?` (nil while calibrating or opted out), `dataNotes`.
- `ConfidenceLevel` text in the mock: `"<Level> confidence"`. The early estimate uses the word `Early estimate` with 1 mark (Q10).

---

## 8. New port fields and pure functions this area needs (allowed: "port fields + pure functions in AppPresentation")

| # | Need | Proposal | Where | Tests |
|---|---|---|---|---|
| P1 | "no settlement yet" (first-run predicate after T36) | `ScenePort.latestSceneSnapshotIsUnsettled: Bool` (or return `cycleID` alongside the snapshot). Adapter: `row.cycleID == AppCoreConstants.Scene.unsettledCycleID` | `Sources/AppPresentation/Ports/ScenePort.swift`, `App/Ports/AppEnvironment+ScenePort.swift` | `SceneChromeTests`: first run with unsettled snapshot; **predicate change in `SceneChrome.firstRun`** (owner OK) |
| P2 | backfill fraction for the progress rule | `ScenePort.backfillProgress() async -> BackfillProgress?`, plus pure `BackfillFraction.fraction(_ progress: BackfillProgress) -> Double` (0…1, monotone; e.g. WHOOP phase = mean of `daysCovered / 90` over the 4 resources, scaled to [0, 0.7]; health = `dailiesIngested / 90` to [0.7, 0.95]; replay = 0.95; finished = 1). **Weights are a presentation choice; write them down and get the owner's OK.** VoiceOver: `ProgressBucket.bucket(fraction:)` | `Sources/AppPresentation/Scene/BackfillFraction.swift` | monotone across phases, clamps, nil means hidden |
| P3 | early body-age estimate and gate counts | `InsightsPort.latestAgeWeekly() async -> AgeWeeklyReading?` with `{ weekIndex, at: Date, estimate: BaselineAgeEstimate, gate: CalibrationGateInputs }`. Adapter reads the latest `ageWeekly` event (`store.events(kind: AgeService.weeklyEventKind)`) and decodes `AgeWeeklyEvent` | port + `App/Ports/AppEnvironment+InsightsPort.swift` | decode of an older event without `vo2MaxSamplesTotal` (the `CalibrationGateInputs` decoder already backfills it) |
| P4 | early estimate display | pure `EarlyBodyAgeEstimate.make(estimate:, actualAgeYears:) -> (point: Int, range: ClosedRange<Int>, presentation: BodyAgePresentation)`, rounding as in `AgeLineFormatter` (half away from zero, point clamped into the range), category from `BodyAgePresentation.classify` | `Sources/AppPresentation/BodyAge/` | parity with `AgeLineFormatter.ageLine` when `statusAdjustment == 0` |
| P5 | checklist rows | pure `CalibrationChecklist.rows(_ gate: CalibrationGateInputs) -> [Row]`, where `Row { kind: .scoredNights/.sleepRegularity/.cardioFitness/.walkingSpeed, count: Int, required: Int, state: .done/.waiting/.exempt }` plus `passedCount`. **Reuse `AgeParameters.Display.CalibrationExit` constants.** The per-gate rule (`CalibrationGate.gatePasses`) is `internal`: either make it `public` (engine file touched, no output change, so no version bump) or duplicate it with a parity test (`rows(gate).allSatisfy(done or exempt) == !CalibrationGate.isCalibrating(...)` for a grid of inputs) | `Sources/AppPresentation/BodyAge/` | parity test against `CalibrationGate.isCalibrating` |
| P6 | system-state vs action today line (`now` / `today`) | e.g. snapshot-derived `todayLineIsSystemState: Bool` exposed by `SceneScreenModel` (from `SubtitleComposer.hasSystemState`-equivalent facts) | model property | — |
| P7 | per-entry pending kind | pure `HomeEntryState.slope(report:, sketch:, chrome:)` etc. → `.value(...)` / `.pending(reason)` / `.firstRun`; reasons from `HazeReason` and `SketchFlags` | `Sources/AppPresentation/Scene/` | table tests per reason |

Each one is a read of an existing value, not a new number. Only P2's weights and P5's possible duplication are choices to record in the plan.

---

## 9. Strings

### 9.1 Existing keys and copy to reuse

| Key / source | en (verbatim) |
|---|---|
| `scene.firstRun.fetchingHistory` | Getting your history |
| `scene.firstRun.waitingForFirstScore` | Your first hillside arrives after tomorrow morning's data |
| `onboarding.finale.lead` | Longroad needs a few weeks to learn your normal. Until then, the figure is an unfinished sketch. That's an honest "not yet," not an error. (**the first-run sheet lead, identical apart from quote style**) |
| `onboarding.finale.tomorrow.body` | Your first hillside arrives after tomorrow morning's data. |
| `onboarding.finale.weeks.body` | The figure stays a sketch while Longroad calibrates. Its place on the path follows your steps from day one. (= "What comes when" row 2) |
| `scene.link.health` / `scene.link.whoop` | Open Health / Open WHOOP (the sources-row links) |
| `scene.notice.*`, `scene.setup.*`, `scene.trialEndingSoon(.hint)` | see §7.1 |
| `AppCoreConstants.Subtitle.awaitingNightData` (backend, rendered into the snapshot) | Waiting on sleep data |
| `ReportCopy.haze(_:)` (`report.haze.*`, backend) | §7.3 |
| `MethodsContent.disclaimer` (backend) | For general wellness only. Not a medical device. Talk with your doctor about medical decisions. (= first-run sheet fine print) |
| `AgeLineText.calibrating` (`ageLine.calibrating`, backend) | Calibrating |

Reusing `onboarding.finale.*` on a Home sheet couples two screens. Prefer new `home.*` keys with the same English, or one shared key. Decide in the plan.

### 9.2 New semantic keys this area needs

en values are verbatim from the mock except where marked ★ (changed by an owner decision); zh-Hans to be written.

| Proposed key | en |
|---|---|
| `home.today.label` | today |
| `home.today.label.now` | now |
| `home.today.backfill.a11y.justStarted` / `.midway` / `.almostDone` | ★ use the shared `ProgressBucket` keys (Q2 words: Just started / Halfway through / Almost done) |
| `home.entry.a11y %@ %@` | %@, %@. Open details |
| `home.entry.a11y.pending %@ %@` | %@, not yet: %@. Open details |
| `home.entry.stamp.notYet` | not yet |
| `home.entry.slope.firstRun.title` | ★ After tomorrow morning's data (mock: "…score") |
| `home.entry.slope.firstRun.context` | dashed until then |
| `home.entry.slope.waiting.title` | On hold until last night's data |
| `home.entry.slope.waiting.context` | dashed for now |
| `home.entry.weather.firstRun.title` | Starts tomorrow morning |
| `home.entry.weather.firstRun.context` | from when you wake |
| `home.entry.weather.waiting.title` | Starts with last night's sleep |
| `home.entry.weather.waiting.context` | after the sync |
| `home.entry.bodyAge.firstRun.title` | Calibrating |
| `home.entry.bodyAge.firstRun.context` | a few weeks |
| `home.entry.bodyAge.early.context` | ★ early estimate |
| `home.entry.road.context.stepsOnly` | steps only so far |
| `home.entry.road.context.sleepNotIn` | sleep not in yet |
| `detail.stamp.notYet` / `detail.stamp.onHold` | not yet / on hold |
| `detail.firstRun.title` | ★ Your first hillside arrives after tomorrow morning's data |
| `detail.firstRun.history.header` | Getting your history |
| `detail.firstRun.history.body` | ★ Everything is worked out on this iPhone, and your data stays here. (drop "Days read, of the last 90.") |
| `detail.when.header` | What comes when |
| `detail.when.tomorrow.label` / `.body` | Tomorrow morning / The first score comes in and today's hillside is drawn, with the figure still in sketch. ★ ("score" → "data" for Apple-only?) |
| `detail.when.weeks.label` / `.body` | The first few weeks / The figure stays a sketch while Longroad calibrates. Its place on the path follows your steps from day one. |
| `detail.when.month.label` / `.body` | After about a month / The slope is drawn against your own normal. |
| `detail.when.months.label` / `.body` | Over the following months / Once there's enough data, body age appears. Slower changes come into view after that. ★ (body age now appears early as an estimate: reword) |
| `detail.slope.waiting.title` | Waiting on sleep data |
| `detail.slope.waiting.why.header` / `.body` | Why it waits / Your watch hands last night's sleep to the Health app after you wake. Until it arrives, the slope is drawn dashed. Longroad never shows yesterday's reading as today's. ★ (WHOOP-source variant needed: WHOOP scores in its own app) |
| `detail.fact.usualRange.fromPast` | From your past 4 weeks |
| `detail.fact.lastNightHRV` | Last night's HRV |
| `detail.fact.notInYet` | Not in yet |
| `detail.chart.legend.todayPending` | Today, not in yet |
| `detail.chart.note.notInYet` | not in yet (Reenie Beanie, at most two hand notes per screen) |
| `detail.weather.waiting.title` / `.lead` | Starts with last night's sleep / The forecast starts from when you woke and how you slept. Both come in with last night's data, and until then the sky stays blank. |
| `detail.fact.wokeUp` / `detail.fact.slept` | Woke up / Slept |
| `detail.road.how.firstRun` | Until Longroad knows your usual day, your place on the road follows today's steps against a typical one. Last night's sleep joins in once your history is in. |
| `detail.road.how.waiting` | Your place on the road blends last night's sleep with today's steps. Until last night's sleep comes in, only steps count. |
| `detail.bodyAge.early.conf` | ★ Early estimate |
| `detail.bodyAge.checks.header` | What it's waiting for |
| `detail.bodyAge.checks.count %lld %lld` | ★ %lld of %lld (header count, e.g. "2 of 4") |
| `detail.bodyAge.check.scoredNights.title` / `.sub` | Scored nights / Overnight HRV and heart rate |
| `detail.bodyAge.check.sleepRegularity.title` / `.sub` | Sleep regularity / Weeks with enough nights |
| `detail.bodyAge.check.cardio.title` / `.sub` | Cardio fitness / VO2 max estimates from the watch |
| `detail.bodyAge.check.walking.title` / `.sub` | Walking speed / Weeks with walking data, of the last 8 |
| `detail.bodyAge.check.unit.weeks` | of %lld wks |
| `detail.bodyAge.check.oneMore` | one more (optional) |
| `detail.bodyAge.check.exempt` | ★ not counted (new state) |
| `detail.bodyAge.check.a11y.done` / `.notYet` | , done / , not yet |
| `detail.bodyAge.checks.footnote` | If a watch reading still hasn't come in 8 weeks after your first scored night, it stops holding things up. |
| `detail.bodyAge.chart.none` | No age line yet |
| `detail.bodyAge.how.calibrating` | Body age compares slow-moving signals with typical people your age and sex. Until each one has enough data, the figure stays a sketch and its build stays in the middle. |
| `detail.source.dataByWhoop` | ★ Data by WHOOP (Q7) |

**Drop entirely:**
- `Calibrating · about 3 more weeks`, `~3 more weeks`, `Checks passed. Walking speed sets the wait.` (Q10);
- `About 2 yrs either way` (Q4);
- `52 of 90 days`, `52 of 90 days read`, `Days read, of the last 90.` (Q11);
- `From WHOOP` / `From Apple Health` bars (Q11; the single line replaces them);
- the mock-only strings `example data`, `Hand-painted scene`, `placeholder · …`, `Let the watch sync`.

`tools/strings.py check` (`tools/strings.py:194`) already enforces "no dead keys". `tools/ui-strings-legacy.txt` was deleted at phase-6 close, and the tool fails if it reappears, so the handoff's "收口时 … 为空" is already satisfied.

---

## 10. AccessibilityID (`App/Chrome/AccessibilityID.swift`; values unchanged, append only)

**Keep:** `Scene.canvas` (used 11× by UI tests, the anchor of the `scene` and `sceneFirstRun` tour stops and of the audit), `Scene.chromeLine` (the today-line sentence), `Scene.settingsButton` (4×), `Scene.setupPrompt`, `Scene.trialEndingSoon`, `Scene.checkInLink`, `Scene.landingCard`, `Locked.*` (`overlay` 8×).

**Proposed new** (namespace `Scene` for Home, new `Detail` for sheets):

| Constant | Value |
|---|---|
| `Scene.todayProgress` | `scene.todayProgress` (backfill rule; value = bucket word) |
| `Scene.entry(_ key: String)` | `"scene.entry." + key` (`slope`, `weather`, `bodyAge`, `road`) |
| `Scene.bodyAgeReveal` | `scene.bodyAgeReveal` ("Tap to show", aria "Show body age") |
| `Scene.startFocus` | `scene.startFocus` (Home agent / focus agent) |
| `Detail.sheet` | `detail.sheet` |
| `Detail.close` | `detail.close` |
| `Detail.calibrationChecklist` | `detail.calibrationChecklist` |
| `Detail.calibrationGate(_ key:)` | `"detail.calibrationGate." + key` (`scoredNights`, `sleepRegularity`, `cardioFitness`, `walkingSpeed`) |
| `Detail.timeline` | `detail.timeline` ("What comes when") |

---

## 11. Icons and generator (`src/dark/`)

- `strokes.py` (dark copy, 15 649 B) = `home/strokes.py` plus a block "nb-dark additions: same pen model, same grid".
  - Re-running it reproduces `paths.json` **byte-identically** (checked).
  - Every icon and extra shared with `home/nb-paths.json` is identical: settings, slope, weather-clear, weather-cloudy, weather-rain, body-age, todays-road, focus, check-in, info, close, chevron; grabber, tier-flat/gentle/uphill/steep, ring, hill, walker, arrow.
  - Additions:
    - icons `check` (pen, `SCALE 0.8`, one stroke w 2.15) and `pending` (four dashes of a radius-8.4 ring, w 2.0, seeds 191–194);
    - extras `hill-dash`, `hill-steep`, `hill-ground`, `head-ring`, `arrow-low` (pencil arrow for the low "below your usual" note on the steep chart);
    - `lines` (gentle and steep hill centrelines, sampled every 2 units, used to stand the placeholder walker on the hill).
- **For `tools/notebook-icons/` (handoff):**
  - Take the **dark** `strokes.py` as the base for these icons. The focus, onboarding and store copies (`src/focus/strokes.py` 12 848 B, `src/onboarding/strokes.py` 20 900 B, `src/store/strokes.py` 12 848 B) each add their own icons and must be merged into one generator. Watch for seed or name clashes.
  - App assets from this area: `check`, `pending`, `arrow-low` (and the shared ones).
  - **Not** assets: `hill`, `hill-dash`, `hill-steep`, `hill-ground`, `walker`, `head-ring`, `lines`. They're scene placeholders; `SceneView` draws the scene.
- `build_dark.py` builds `nb-dark.html`. The comment names that file; the checked-in output is `night-and-home-states.html`.
  - It reads `paths.json`, `template.html` and **`sys.txt` (missing from the repo)**.
  - With `sys.txt` rebuilt from line 610 of the HTML (the status-bar SVG `var SYS = …`), the output is **byte-identical** to `night-and-home-states.html`.
  - It substitutes `<!--SPRITE-->`, `__TOKENS__`, `__DASH__`, `__CHECKICON__` (replaced with `''`), `__SYSLINE__`, `__ARROWLOW__`, `__ARROW__`, `__LINES__`.
- `build.py` in `src/dark/` is an exact copy of `src/home/build.py`. It reads `nb-paths.json`, which isn't in `src/dark/`, so it's dead in that folder.
- `grid.py` is a review helper (tiles PNG screenshots side by side; needs PIL). It isn't part of the app pipeline.
- `contrast.py` (§4.1) should become the seed of a token-contrast guard (§4.3).
- Icons render as **template** images (single colour). `check` is tinted pen and `pending` ink-3 per row state; the night page's "New icons" pair shows "The same strokes in chalk… No new weight for night", so there are no dark-specific assets.

---

## 12. Files touched or deleted by this area (view layer)

| File | Fate |
|---|---|
| `App/Screens/SceneChromeLine.swift` | **replace** with `App/Notebook/…/TodayLine.swift` (sentence + margin label + progress rule); delete. Also remove its `minimumScaleFactor(` allowance in `DynamicTypeSourceGuardTests` |
| `App/Screens/SceneScreenContent.swift` | rebuilt by the Home work. The `dynamicTypeSize(...` allowance must move or go |
| `App/Chrome/ChromeColors.swift` (`secondaryText` light `#5C5C63` / dark `#ABABB1`, used in about 30 files) | superseded by `NotebookColor.ink2`. Delete when the last user is redone (handoff: replace, don't coexist) |
| `App/Chrome/ChromeMetrics.swift`, `FloatingGlassControl.swift`, `SectionCaption.swift`, `QualitativeProgressValue.swift`, `FootnoteText.swift`, `PointLabel.swift`, `ActionButtonLabel.swift` | handoff list; `QualitativeProgressValue` maps `ProgressBucket` to keys and is reusable for the backfill rule |
| `App/Root/AppRootView.swift` | `.sceneTint()` → notebook pen tint |
| `Tests/VitalsCoreTests/DynamicTypeSourceGuardTests.swift` | add an allowance for `.custom(` in `App/Notebook/NotebookFont.swift` (`Font.custom(_:size:relativeTo:)` scales with Dynamic Type) |
| `App/Debug/UITest/UITestScenario.swift`, `UITestFixtures.swift` | new scenarios for the states (below) |
| `UITests/Support/ScreenshotTour.swift` | new stops; it already loops light and dark (`LaunchScenario.Appearance.light, .dark`) |
| `UITests/AccessibilityAuditTests.swift` | add dark passes; reconsider the 120-pt bottom exemption for the actions row |

**UI-test scenarios needed** (today: `fresh`, `lockedExpired`, `unlocked`, `unlockedWithHistory`; `UITestFixtures.snapshot` = gentle, clear, walking, 0.45):

| Scenario | Fixture rows needed |
|---|---|
| `firstRunBackfilling` | unsettled snapshot (`cycleID "unsettled"`, noData flags but with a position) + `_backfill` progress row mid-WHOOP-phase |
| `bodyAgeCalibrating` | snapshot with `figureSketch + lockedBody` + an `ageWeekly` event (`isCalibrating`, gate 21/4/2-of-3/1) + report |
| `steepRain` | snapshot slope `.steep`, weather `.rain` + weather timeline + report `recover` |
| `appleWatchAwaitingSleep` | night source Apple, provisional `aw-` snapshot with `[.dashedGround, .emptySky]`, subtitle `awaitingNightData` |

The existing tour stop `sceneFirstRun` (`.unlocked`, no snapshot) still covers the no-snapshot line art.

---

## 13. Questions for the owner (from this area)

1. **First-run predicate after T36:** OK to change `SceneChrome.firstRun` from "no snapshot" to "no settlement" (needs port field P1)?
2. **Apple-only "Awaiting WHOOP score"** in unsettled snapshots: fix in AppCore `SceneService` (backend, separate task)?
3. **Backfill line weights** (P2): accept a fixed phase-weighted fraction (WHOOP pages by days covered, then Apple days, then replay)?
4. **Status sentence names a device?** Keep "Getting your history", or "…from WHOOP" / "…from Apple Health" by night source?
5. **Calibrating Home entry veiled** by default like the shown estimate (Q4)? And the first-run body-age entry (no number): not veiled?
6. **Gate rule reuse:** make `CalibrationGate.gatePasses` public (engine file, no output change), or duplicate it in AppPresentation with a parity test?
7. **Exempt gate wording** ("not counted") and the "VO2 total met but none in the last 8 weeks" sub-line.
8. **Calibrating chart:** keep "No age line yet", or draw the weekly early estimates already stored in `ageWeekly`?
9. **Dark primaries:** only Start focus / End focus outlined (Q12), or every dark primary?
10. **Dark rust:** option A (`#D9806F` single) or B (`#DE9387` ink + `#9A3A2A` fill with chalk label)? Note the coral proximity.
11. **Detail page container:** system sheet with detents (system scrim; `--scrim` / `--sheet-lift` unused) or custom overlay (mock-exact)?
12. **`now` vs `today` label** for system-state subtitles: worth a port field (P6), or always `today`?
13. **Locked Home and pre-entitlement seconds:** show the four entries as pending, or hide them?
14. **First-run road confidence:** the mock's `Low` has no source before the first report. Omit?
