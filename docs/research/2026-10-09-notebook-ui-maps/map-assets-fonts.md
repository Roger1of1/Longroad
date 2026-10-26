# Map: design-system plumbing (icons, fonts, guards, project.yml)

Area: the pipes the Field Notebook UI (D-UI-9) needs before any screen is redone: the icon pipeline, the bundled fonts, the
repository guards and tests those touch, and `project.yml` / `Info.plist`. Read-only investigation of branch
`claude/gifted-ride-wodtmy` @ `6e8b368` (working tree clean). Owner answers in `scratchpad/notebook/decisions.md` override the mocks.

Everything below was checked by running things in this container (Python 3.11.15, network through the agent proxy). Nothing
was written into the repo. Scratch artifacts referenced below (all under
`/tmp/claude-0/-home-user-Longroad/d038225c-1dcc-56a5-bc81-a8ffa88bc36d/scratchpad/notebook/`):

| Scratch path | What |
|---|---|
| `regen/<home,focus,onboarding,store,dark>/` | copies of the mock generators plus their regenerated JSON (`out-*.json`) |
| `proto-xcassets/Assets.xcassets/Notebook/` | prototype export: 60 `.imageset`s (SVG + `Contents.json`), 952 KB on disk |
| `tools/export_proto.py` | the prototype exporter (reads committed mock JSON, writes the catalog) |
| `tools/ttfinfo.py`, `tools/glyphs.py`, `tools/coverage.py` | stdlib TTF readers: name table, OS/2, GSUB feature tags, fvar, default figures, cmap coverage |
| `tools/fonts.py`, `tools/typescale.py` | extract font family, weight, style and size usage from the mock CSS |
| `dl-meta/*.METADATA.pb`, `dl-meta/*.OFL.txt` | Google Fonts metadata and license texts (downloaded) |
| `dl-fonts/*.ttf` | the font files (downloaded for inspection only) |

---

## 0. Top findings and risks (details in the sections below)

1. **Live Activity and Dynamic Island need fonts and marks in the widget extension.** The handoff says "register the fonts in
   the app target only", and it places the design system in `App/Notebook/`. But the focus mock's Live Activity and island use
   Alegreya Sans, SC and Reddit Mono plus 14 marks (4 poses, 5 rating figures, `ring-tall`, 3 weather icons, `check`).
   `Widget/LiveActivity/*.swift` is compiled only into `LongroadWidget`, which sees only `Widget/` and `Shared/`, and today it
   uses system text styles. **Decide up front:** either (A) put marks and fonts in `Shared/` so both targets get them (recommended),
   or (B) keep the Live Activity on system fonts. See §1.8, §2.5 and question Q1.
2. **The five `strokes.py` copies share one identical core. Three icon names have conflicting drawings.** Lines 1–270 are
   byte-identical in all five copies (md5 `0e2b2ad5…`). They differ only in their tails. Across the mocks, `check` has **three**
   different drawings, and `walk` and `run` have **two** each. One must be chosen before export (Q2, Q3). Every generator
   reproduces its committed JSON **byte for byte** here, using the standard library only.
3. **One published mock does not match its source.** `first-launch.html` references `#x-arrow-hill` ("tap the hillside"), but
   `onboarding/strokes.py` and `template.html` produce `arrow-tap` ("tap to start"). The HTML was patched after it was built.
   Owner decision 1 (no tap or double-tap to start focus) makes both annotations obsolete anyway. `build_focus.py`,
   `build_store.py` and `build_dark.py` also read files that are not in the repo (`../ui-dirs/notebook.html`,
   `nb-notebook/nb-paths.json`, `sys.txt`). So only the **path generators** are reproducible; the HTML assembly is not.
4. **Fonts are OFL 1.1. Reddit Mono on Google Fonts is a variable font whose named instances have no PostScript names.** Bundle
   the upstream **static** TTFs `RedditMono-{Light,Regular,Medium}.ttf` from `reddit/redditsans` at the commit Google Fonts pins
   (`60e19b50…`). Never subset or instance the fonts: Reenie Beanie's embedded license string declares the Reserved Font Name
   "Reenie Beanie". `Font.custom` with a misspelled name **silently falls back to the system font**, so add a Linux test that
   reads PostScript names out of the TTFs, plus a DEBUG launch assertion.
5. **Guards that will trip, and their traps.** `DynamicTypeSourceGuardTests` bans `.custom(` everywhere in `App/` with no
   allowances. It also has live-allowance entries for three files the redesign deletes (`App/Screens/SceneChromeLine.swift`,
   `App/Screens/SceneScreenContent.swift`, `App/Paywall/LockedOverlay.swift`), so `allowancesAreLive` fails the moment those
   files go. Other traps:
   - The `.custom(` pattern also matches `PresentationDetent.custom(…)`.
   - It scans only `App/`, so fonts in `Shared/` would go unguarded.
   - `noDigitsInNoNumberAreas` forbids digits in `onboarding.tour.*` values. The tour mock says "next 1–3 hours".
   - Two license files both named `OFL.txt`, copied flat into the bundle, cause a "Multiple commands produce …/OFL.txt" build error.
   - `Image("name")` reads the asset name aloud. Use `Image(decorative:)`.

---

## 1. Icons and marks

### 1.1 How a path is produced (the pen model, `strokes.py` lines 1–140)

The pen model has no randomness. `seed` only shifts sine phases, so the output is deterministic.

| Function | What it does |
|---|---|
| `catmull(pts, n=10)` | Catmull–Rom spline through the control points, `n` samples per segment, end points duplicated |
| `arc(cx, cy, r, a0, a1, n=40, wob=0.0, ry=None)` | Elliptical arc in degrees. `wob` multiplies the radius by `1+wob·sin(2a+0.7)`. Circles are drawn past 360° (for example `200 → 580`) to make the "pen loop overshoot". |
| `line(p, q, bow=0.0, n=12)` | Straight segment with a sinusoidal bow along the normal |
| `chaikin(pts, it)` | Corner cutting; `smooth=1` means one pass |
| `resample(pts, step)` | Even arc-length resampling, at least 4 segments |
| `SCALE = [1.0]` | **Global** weight multiplier read at call time: `w *= SCALE`, `wmin *= min(1, SCALE+0.1)`. 32-grid icons use `SCALE[0] = 0.8`; extras and figures use 1.0. |
| `stroke(pts, w=2.2, wmin=0.55, seed=1, step=1.0, smooth=1, press=0.3, wobble=0.045)` | Centerline → offset outline. Width profile: `sin((t/press)·π/2)^0.8` while `t < press` (the pen landing), then `cos(…)^0.55` as it lifts. Width wobble `1+wobble·sin(t·total·0.9+seed·1.7)`. Centerline jitter `0.06·sin(t·total·0.6+seed)`. Round end caps with 3 interpolated points. Result: a closed outline ring. |
| `poly_to_path(ring, prec=1)` | Outline → SVG `d`: `M` at the last midpoint, then one `Q` per vertex (vertex as control point, edge midpoint as end), then `Z`. **Coordinates use one decimal.** |
| `dot(cx, cy, r)` | The single solid dot: `M… a r r 0 1 0 2r 0 a r r 0 1 0 -2r 0 Z` (two relative arcs) |
| `rrect(x0,y0,x1,y1,r,start,overlap)` | Rounded rectangle as one centerline that starts at `start` and overshoots by `overlap` |

The output is **filled shapes, not strokes**. Every stroke becomes its own `<path>`. Path commands that appear in the mock JSON
are only `M`, `Q`, `Z` and `a` (`a` only in dots). `L` appears only in `hill-ground`, which is not exported. Outlines of
overshooting loops overlap themselves, so they must be filled **nonzero**, the SVG default. Never merge them under even-odd.

The mocks paint every mark with `fill: currentColor` (or `var(--ink)` or `var(--pen)`). Nothing in a mark carries its own color,
so every mark can be a **template image**.

### 1.2 Script inventory (`docs/specs/ui-mocks/src/`)

| Dir | File | Role | Inputs → outputs | Runs from the repo as-is? |
|---|---|---|---|---|
| home | `strokes.py` (12 817 B) | pen model + 12 icons + 9 extras | → `argv[1]` = `nb-paths.json` | yes (no `__main__` guard; writes on import) |
| home | `build.py` | sprite + icon set + "Design rules" → HTML | `nb-paths.json`, `template.html` → `argv[1]` | yes |
| focus | `strokes.py` (12 848 B) | = home copy + `if __name__ == '__main__':` guard | — | library |
| focus | `focus_marks.py` | skeleton figures, 5 icons, 4 extras, hill centerline | → `paths.json` `{icons, figs, extra, hill}` | yes (`import strokes`) |
| focus | `build_focus.py` | HTML | reads `../ui-dirs/notebook.html` and `../nb-notebook/nb-paths.json` | **no**: those paths are gone (written before the docs were moved) |
| focus | `preview_marks.py` | contact sheet `marks.html` | `paths.json` | yes |
| focus | `build.py` | stray copy of home `build.py` (identical; reads `nb-paths.json`, which is not in `focus/`) | — | no |
| onboarding | `strokes.py` (20 900 B) | = home copy + 16 icons (`ONB`) + 3 pencil arrows (`ONBX`) | → `argv[1]` = `nb-paths.json`, `argv[2]` = `onb-paths.json` | yes |
| onboarding | `build_onb.py`, `iconprev.py`, `build.py` (home copy) | HTML, contact sheet | `nb-paths.json`, `onb-paths.json` | yes (but see the `arrow-hill` drift, §1.4) |
| store | `strokes.py` (12 848 B) | = focus copy | — | library |
| store | `store_marks.py` | re-inks 11 shared icons + 9 new ones | → `paths.json` `{icons(32), extra(8), new}` | yes |
| store | `build_store.py` | HTML | reads `../ui-dirs/notebook.html` | **no** |
| dark | `strokes.py` (15 649 B) | = home copy + `check`, `pending`, 5 hill and arrow extras, `lines` samples | → `argv[1]` = `paths.json` | yes |
| dark | `build_dark.py` | HTML + token table `TOK` (light and dark values) | `paths.json`, **`sys.txt`** (missing), `template.html` | **no** |
| dark | `contrast.py` | WCAG contrast of light and dark tokens | — | yes |
| dark | `grid.py` | tiles screenshots | needs **Pillow** (not installed here; not needed for icons) | no |
| dark | `build.py` | home copy | — | — |

**Dependencies:** only the standard library (`math`, `json`, `sys`, `os`, `re`, `html`). The one exception is `grid.py`, which
needs Pillow. The syntax is compatible with Python 3.9, so macOS `/usr/bin/python3` from the Command Line Tools works.

### 1.3 Duplication between the five `strokes.py` copies

```
md5 (whole file)                   md5 of lines 1–270 (all identical: 0e2b2ad5a729640df247f07bab6ea9ae)
b2312550…  home/strokes.py         tail: json.dump(...) at module level (no guard)
daea79ef…  focus/strokes.py        tail: if __name__ == '__main__': json.dump(...)
daea79ef…  store/strokes.py        identical to focus
e99bcbbc…  dark/strokes.py         tail: + check(), pending(), hill-dash/-steep/-ground, head-ring, arrow-low, LINES; dump adds 'lines'
104fec17…  onboarding/strokes.py   tail: dump nb-paths, then ONB icons + ONBX arrows → argv[2]
```

- Lines 1–140 are the pen model. Lines 140–270 hold the home icon set and extras, which every copy re-runs.
- `store_marks.py` re-implements `back`, `moon`, `person`, `band`, `phone`, `calendar`, `check`, `tag`, `pause` and `card` from
  onboarding, and `bell` from focus, with the same geometry and seeds. It adds `poly()` and `stadium()`. `poly()` is duplicated
  in onboarding.
- Onboarding `moon()` has a dead line: `outer = arc(16, 16, 10.0, 300, 60 - 360 + 360, 1) # placeholder`. Drop it in the merge.

### 1.4 Reproducibility check (run here)

Each source folder was copied to `regen/` and its generator run with `PYTHONDONTWRITEBYTECODE=1`, so no `__pycache__` landed in
the repo.

| Generator | Output vs committed | 
|---|---|
| `home/strokes.py out.json` | byte-identical to `home/nb-paths.json` |
| `onboarding/strokes.py nb.json onb.json` | both byte-identical (`onboarding/nb-paths.json` is also identical to `home/nb-paths.json`) |
| `dark/strokes.py out.json` | byte-identical to `dark/paths.json` |
| `focus/focus_marks.py out.json` | byte-identical to `focus/paths.json` |
| `store/store_marks.py out.json` | byte-identical to `store/paths.json` |

The sprites embedded in the published mocks were compared with the JSON, one `<g id>` at a time:

| Mock HTML | Sprite symbols that match JSON | Notes |
|---|---|---|
| `field-notebook.html` | 20/20 | `x-arrow` is inlined (`__ARROW__`), not in the sprite |
| `focus-and-feeling.html` | 38/38 | |
| `night-and-home-states.html` | 26/26 | `arrow`, `arrow-low` inlined |
| `unlock-settings-methods.html` | 40/40 | |
| `first-launch.html` | 33/33 | **plus `x-arrow-hill`, which no script produces.** The script makes `arrow-tap`, which is not in the HTML. `template.html` line ~443 says `tap to start` + `#x-arrow-tap` + `#x-ring`; the HTML line 450 says `tap the hillside` + `#x-arrow-hill`. |

Platform determinism: path coordinates are rounded to 0.1 after `math.sin`/`cos`. macOS libm could differ from glibc only in the
last ulp, which flips a rounding only at an exact tie. The odds are negligible, but not zero. The repo already treats Linux and
macOS libm as different (the about-16 bitwise fingerprint tests). **Make the cloud Linux run the canonical generator**, and
`--check` only there.

### 1.5 Complete inventory of marks

**Distinct names on the 32-unit icon grid: 40.** That is 12 home + 16 onboarding + `pending` (night) + `bell` and `end` (focus)
+ 9 store. **Distinct drawings: 44**, because `check` ×3, `walk` ×2 and `run` ×2. Add **9 figures** (36×46) and **7 exportable
extras**.

`viewBox` and sizes as the mocks use them: margin icon `.ic` 26 px; header, primary button and sheet icon 24 px; secondary
button and close 22 px; link chevron 14 px; figures 44×56 (Live Activity), 34×44 (Live Activity rating), 19×24 (compact
island), 40×51 (expanded island).

#### 32-grid icons

| Name | Source (seeds) | Strokes | Mock meaning (exact text from the mock scripts) | Used on (screens) | Target |
|---|---|---|---|---|---|
| `settings` | home 1–9 | 9 | "Header, top left. Three sliders, knobs left open." | Home header | app |
| `slope` | home 11–13 + dot | 4 | "Readiness entry. The dot is you on the hill." | Home entry, Slope sheet | app |
| `weather-clear` | home 21–29 | 9 | "A good focus window is open." | Home entry, Weather sheet, tour, **Live Activity next sky** | app + widget |
| `weather-cloudy` | home 31–34 | 4 | "A dip is coming." | same | app + widget |
| `weather-rain` | home 41–47 | 7 | "In a dip. Go for a walk." | same; island compact trailing | app + widget |
| `body-age` | home 51–54 | 4 | "The backpack the walker carries." | Home entry, Body age sheet | app |
| `todays-road` | home 61–64 + dot | 5 | "Walked so far, then dashes ahead." | Home entry, Today's road sheet | app |
| `focus` | home 71–75 | 5 | "Start focus. An open book." | Start focus button, focus session entry, tour | app |
| `check-in` | home 81–84 | 4 | "How do you feel? A pencil, mid-line." | Check-in button | app |
| `info` | home 91–92 + dot | 3 | "Plain-words explanations." | sheets, Settings › About | app |
| `close` | home 101–102 | 2 | (sheet close) | sheets | app |
| `chevron` | home 111 | 1 | (entry arrow, link) | entries, rows, links | app |
| `back` | onb 201 (= store) | 1 | "Back, in the page header's margin." / "Every page header, in the margin." | onboarding, settings pages | app |
| `heart` | onb 211 | 1 | "Heart rate and blood pressure." | onboarding Health list | app |
| `walk` | **onb 221–225 (stick figure with a dot head)** vs **focus 500+ (protagonist, `fig_icon('okay')`)** | 6 / 10 | onb: "Steps, walking, stand-up reminders." · focus: "Margin icon for the walk break. The walker, small." | onboarding Health list; focus walk break | app |
| `run` | **onb 231–235** vs **focus 520+ (`fig_icon('run')`, headband)** | 6 / 10 | onb: "Workouts and cardio fitness." · focus: "Margin icon for an exercise session, headband on." | same | app |
| `moon` | onb 241 (= store) | 1 | "Sleep, and the Sleep Focus." / "Night data; nightly sync." | onboarding, settings | app |
| `person` | onb 251–252 (= store) | 2 | "Birth date and sex." / "Settings › You." | onboarding, settings | app |
| `watch` | onb 261–264 | 4 | "Apple Watch: case, straps, crown." | onboarding | app |
| `band` | onb 271–273 (= store) | 3 | "WHOOP: a strap laid flat, pod in the middle." / "WHOOP; the Journal import." | onboarding, settings; candidate for the "Data by WHOOP" line (decision 7: no WHOOP logo) | app |
| `phone` | onb 281–282 (= store) | 2 | "Calculated on this iPhone." / "Data stays on this iPhone." | onboarding, settings | app |
| `globe` | onb 291–293 | 3 | "Region, for life tables and holidays." | onboarding | app |
| `calendar` | onb 311–314 + dot (= store) | 5 | "Dates: birth year, Sundays, 14 days. The dot is the day." | onboarding, paywall | app |
| `pulse` | onb 321 | 1 | "Strain alerts." | onboarding | app |
| `check` | **onb/store 331** vs **focus 551** vs **night 181** | 1 each | onb: "Done: connected, requested, chosen." · store: "Tick boxes and done states, in pen." · focus: "Ticks a box, confirms a rating. Inked in pen blue." · night: "Done. Inked in the margin, in pen." | everywhere; **island "ended"** | app + widget |
| `tag` | onb 341 + dot (= store) | 2 | "The one-time price." / "Longroad Unlock; the trial ledger." | onboarding, paywall | app |
| `pause` | onb 351–353 (= store) | 3 | "What stops after the trial." | onboarding, paywall | app |
| `card` | onb 361–363 (= store) | 3 | "Payment info." | onboarding, paywall | app |
| `pending` | night 191–194 | 4 | "Not yet. A ring left in four dashes." | first-run, calibrating and "not yet" entries | app |
| `bell` | focus 531–533 + dot (= store) | 4 | "Heads the landing card. The clapper is its one dot." / "Notifications (Focus)." | notification landing card, settings | app |
| `end` | focus 541 | 1 | "On the End focus button. A square, one stroke." | End focus button (decision 1: it replaces Start focus in place) | app |
| `lock` | store 601–603 + dot | 4 | "Heads the locked Home card. The keyhole is its one dot." | locked Home card | app |
| `link` | store 611–612 | 2 | "Settings › Connections. Two links of a chain." | settings | app |
| `archive` | store 621–623 | 3 | "Settings › Data. A box with its lid on." | settings | app |
| `export` | store 631–633 | 3 | "Export encrypted backup. Out of the tray." | Data page | app |
| `import` | store 641–643 | 3 | "Import backup. Into the tray." | Data page | app |
| `trash` | store 651–655 | 5 | "Delete all data, inked in rust there." (decision 5: rust only here) | Data page | app |
| `page` | store 661–664 | 4 | "Share diagnostics. A page with a folded corner." | Data page | app |
| `minus` | store 671 | 1 | "Stepper, shorter." | walk rhythm steppers | app |
| `plus` | store 672–673 | 2 | "Stepper, longer." | walk rhythm steppers | app |

#### Figures (36×46 grid, `SCALE` 1.0, one shared skeleton in `focus_marks.py`)

| Name | Meaning (exact) | Used on | Target |
|---|---|---|---|
| `rate-drag` | "Dragging" — "Bent over, arms hanging, the back foot dragging its toe." | end-of-focus rating, segment rating, check-in, Live Activity (decision 3: the same five on all four) | app + widget |
| `rate-tired` | "A bit tired" — "Standing, head and shoulders a little low." | same | app + widget |
| `rate-okay` | "Okay" — "An easy walk." | same | app + widget |
| `rate-good` | "Good" — "A brisk stride, head up, arms swinging." | same | app + widget |
| `rate-full` | "Full of energy" — "A skip, both arms up and open." | same | app + widget |
| `pose-read` | "Reading" — "On the rock, book in hand." | Live Activity, island | widget (app only if previewed) |
| `pose-walk` | "Walk break" — "The same easy walk as Okay." | Live Activity, island | widget |
| `pose-run` | "Exercise" — "The hat swaps for a headband that streams back into a line." | Live Activity, island | widget |
| `pose-stand` | "Ended" — "Standing, waiting for your rating." | Live Activity, island | widget |

Decision 3 says "use the mock-script figures first; when the illustrator's character sheet arrives, swap only the assets". So
the figures must be **assets addressed by name**, never drawn in code.

#### Extras worth exporting (non-square grids)

| Name | viewBox | Use | Target |
|---|---|---|---|
| `grabber` | 40×6 | sheet grabber (`.grab`) | app |
| `tier-flat`, `tier-gentle`, `tier-uphill`, `tier-steep` | 40×24 | Slope sheet four-tier scale and the onboarding slope page (`TIERS = [['flat','Flat','Go'],['gentle','Gentle','Steady'],['uphill','Uphill','Care'],['steep','Steep','Recover']]`) | app |
| `ring` | 96×60, drawn with `preserveAspectRatio="none"` (stretched) | "A pencil ring around today's tier"; Night-data choice ring | app |
| `ring-tall` | 60×92 | the pencil ring around the chosen rating figure | app + widget |

#### Not exported (scene placeholders or obsolete)

- `hill`, `walker`, `hill-dash`, `hill-steep`, `hill-ground`, `head-ring`, `rock`, `sitter`, `runner`, and the data `lines`
  (dark) and `hill` (focus). All of these draw the **placeholder painting**. The app keeps `SceneView` /
  `SceneRendererRegistry` (handoff §2: "画不动").
- `arrow` (home Slope chart note), `arrow-low` (dark steep chart): pencil arrows in absolute chart coordinates (285–309,
  30–83). Re-cut them as normalized marks (`pencil-arrow-*`) only if the chart notes survive into SwiftUI charts.
- `arrow-slope`, `arrow-sky` (tour pages, 358×288 scene space): same treatment if the tour keeps pencil notes.
  `arrow-tap` / `arrow-hill` are **obsolete** under decision 1. The focus tour page ("Tap to focus, then take a walk", "Tap the
  hillside to start a reading session.") needs new copy and, if any arrow, one that points at the Start focus button.

### 1.6 Conflicts the plan must resolve before the first export

| # | Conflict | Options | Recommended default |
|---|---|---|---|
| C1 | `check`: onb/store (seed 331, `w=2.4`, `press=0.35`, `poly` with bows `[0.2,-0.4]`), focus (seed 551, `w=2.4`, `wmin=0.5`, `press=0.18`), night (seed 181, `w=2.15`, `press=0.22`) | pick one | **onb/store 331.** `store_marks.py` says it re-inks shared marks "so one concept keeps one icon across the app", and two mocks already use it. |
| C2 | `walk` and `run`: onboarding stick figures (dot head) vs focus protagonist (hat and backpack, "same person" rule) | one pair everywhere, or two names | **One pair = the focus protagonist** (the person in the painting). The onboarding Health rows reuse it. Otherwise rename the onboarding pair `steps` / `workouts`. Ask Roger. |
| C3 | `arrow-hill` exists only in the HTML | — | Moot after decision 1. Do not port it. |

### 1.7 Proposed `tools/notebook-icons/` (one pen model, one generator)

```
tools/notebook-icons/
  README.md          中文：来源、命令、规则（导出物不手改、Linux 为准）、与 docs/specs/ui-mocks/src 的关系
  pen.py             pen model = strokes.py lines 1–140 verbatim (catmull, arc, line, chaikin, resample, SCALE, stroke,
                     poly_to_path, dot, rrect) + poly() + stadium() from store_marks.py. No side effects on import.
  marks_home.py      settings … chevron (the strokes.py 140–270 bodies) + grabber, tier-*, ring
  marks_figures.py   focus_marks.py skeleton/POSES/WEIGHT/ORDER/place/ink → rate-*, pose-*, walk, run, ring-tall
  marks_session.py   bell, end, check (the chosen variant), pending
  marks_setup.py     back, heart, moon, person, watch, band, phone, globe, calendar, pulse, tag, pause, card
  marks_settings.py  lock, link, archive, export, import, trash, page, minus, plus
  build.py           registry → catalog export; flags below
  registry.json      generated manifest (name, grid, group, targets, source mock + seed), read by the Swift test
```

Registry entry (one per exported mark): `name`, `grid` (`[32,32]`, `[36,46]`, `[40,24]`, `[40,6]`, `[96,60]` or `[60,92]`),
`scale` (0.8 or 1.0; replaces the mutable `SCALE[0]`, but must give identical numbers), `group`
(`icon`/`figure`/`mark`), `targets` (`app`, `widget`), and `build` (callable).

`build.py` commands:

| Command | Does |
|---|---|
| `python3 tools/notebook-icons/build.py` | writes every imageset (§1.8) and `registry.json`; deletes imagesets no longer in the registry (keeps "no dead assets") |
| `--check` | regenerates in memory and byte-compares with the committed catalog. Non-zero exit on any drift or hand edit. Run it in `tools/linux-check/run.sh`, which already syncs `App`, `Widget`, `Shared`, `tools` and `docs`, and has `python3`. |
| `--verify-mocks` | compares every mark's path strings with `docs/specs/ui-mocks/src/{home/nb-paths.json, onboarding/onb-paths.json, dark/paths.json, focus/paths.json, store/paths.json}`. It must report "identical" except the explicitly listed decisions (C1, C2). This proves the merge changed no drawing. |
| `--preview out.html` | contact sheet at 96 px and 24 px over the grid (as `iconprev.py` / `preview_marks.py`). Write it to scratch, not the repo. |

Rules to write in its README:

- **Exported files are never edited by hand.** `--check` and the Swift test (§3.5) enforce this.
- Keep `docs/specs/ui-mocks/src/` **frozen as the design record**, since the approved mock HTML is built from it. From now on,
  `tools/notebook-icons/` is the only source for the app.
- Python standard library only, compatible with 3.9 (macOS CLT). No Pillow, cairosvg or fontTools.
- Export transform: convert each `dot()` `a`-arc pair into four cubic Béziers (`k = 0.5523·r`), keeping the left-start and
  bottom-first direction. Exported SVGs then use only `M Q C Z`. The prototype does this; see `info.imageset`:
  `M14.6 11C14.6 11.83 15.27 12.5 16.1 12.5C… Z`.
- A PDF fallback is easy if SVG misbehaves in actool: each `Q(P0,Q,P2)` becomes the cubic `C(P0+⅔(Q−P0), P2+⅔(Q−P2), P2)`, and
  a ~60-line stdlib PDF writer can emit `m/c/h/f` operators. Keep it as a fallback only (`--format pdf`).

### 1.8 Asset catalog format and location

Per imageset, as generated by the prototype (`proto-xcassets/Assets.xcassets/Notebook/chevron.imageset/Contents.json`):

```json
{
  "images" : [ { "filename" : "chevron.svg", "idiom" : "universal" } ],
  "info" : { "author" : "xcode", "version" : 1 },
  "properties" : {
    "preserves-vector-representation" : true,
    "template-rendering-intent" : "template"
  }
}
```

Folder `Notebook/Contents.json`: `{"info":{"author":"xcode","version":1},"properties":{"provides-namespace":true}}`. This makes
the names `Notebook/<name>`.

SVG profile (what the prototype writes):

```xml
<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32"><g fill="#000000"><path d="M…Q…Z"/>…</g></svg>
```

The profile allows one `<g fill>`, one `<path>` per stroke, and only `M/Q/C/Z`. It has no `<use>`, `<style>`, CSS, `transform`,
`fill-rule` or `<image>`, and the color is plain sRGB black.

What Xcode accepts for SVG:

- Xcode 12+ supports SVG in asset catalogs. Vector preservation needs iOS 13+; the project is on iOS 26.
- Template rendering via `template-rendering-intent` works the same as for PDFs.
- Public notes report: CSS features beyond Safari basics are unsupported; Display-P3 colors render black (irrelevant here,
  since everything is a template); embedded bitmaps cause trouble. SVGs are bundled natively and rendered at runtime.
- Nothing authoritative was found on `<use>` or arcs, which is why the profile above avoids both.
- Verify on Xcode 26.3 in the first Mac run. **Any actool `warning:` counts against the zero-warning gate** (`mac-close-out.sh`
  counts lines matching `warning:` in `build.log`).

Location options:

| Option | Where | Pros / cons |
|---|---|---|
| **A (recommended)** | `Shared/Notebook.xcassets/Notebook/*.imageset` | `Shared/` is already a source path of **both** `Longroad` and `LongroadWidget` in `project.yml`, so the Live Activity gets the 14 marks it needs with no new YAML. One source of truth. The widget bundle carries all ~56 marks (about 330 KB of SVG text). |
| B | `App/Assets.xcassets/Notebook/` (all) + `Widget/Assets.xcassets/Notebook/` (14-mark subset, generated twice) | Smaller widget bundle; two generated copies; a second catalog in the widget |
| C | `App/Assets.xcassets/Notebook/` only | Matches the handoff wording, but the Live Activity cannot use the marks (it would have to keep SF Symbols, as today) |

Prototype numbers: 60 imagesets including the 4 conflict variants, so 56 after resolving C1 and C2. 327 803 bytes of SVG in
total. Largest: `figure-pose-read` 17 134 B and the other figures around 13.5 KB. Icons are 0.8–7.1 KB.

Generated asset symbols (`ImageResource`): set `ASSETCATALOG_COMPILER_GENERATE_ASSET_SYMBOLS` explicitly in `project.yml`
instead of relying on the Xcode or xcodegen default. Recommend **`NO`**, with a hand-written `NotebookMark` enum (below) kept in
sync by a Linux test. That one mechanism then works in both targets and is checkable on Linux.

### 1.9 Swift side (view layer only)

- `NotebookMark: String, CaseIterable` holds one case per imageset (raw value = asset name, for example
  `case weatherClear = "weather-clear"`, `case figureRateDrag = "figure-rate-drag"`). It lives in `Shared/Notebook/` under
  Option A, otherwise in `App/Notebook/`.
- `MarkImage(mark)` = `Image(decorative: "Notebook/" + mark.rawValue).renderingMode(.template).resizable().scaledToFit()`.
  **Use `Image(decorative:)`.** `Image("name")` would make VoiceOver read "slope" and so on. Labels belong to the row or button
  (R-P6-4 voice-over rules), as semantic keys.
- Sizes: `@ScaledMetric(relativeTo: .body) var margin = 26`, 24 (header, primary, sheet), 22 (secondary, close), 14 (link
  chevron). Icons then grow with Dynamic Type, as the D-UI-9 rule "same weight at 24 pt as at 72 pt" allows.
- Tint from tokens: ink by default, pen for "tappable or marked by the app", rust only for `trash` on Delete all data. In the
  island the marks are paper on black (`#F4F5F1`), `ring-tall` is pen, and figures are ink.
- `ring` is stretched non-uniformly in the mock (`preserveAspectRatio="none"`). Use `.resizable()` without `scaledToFit`
  inside the tier cell.

### 1.10 Data marks are not part of this pipeline

Entry micro-marks, detail charts, hatching, the graph grid, tape, the confidence tally and the backfill and focus progress lines
are drawn **printed** ("data is printed precisely; only people-made marks are inked"). They come from port data at runtime and
belong in SwiftUI `Path`/`Canvas` components in `App/Notebook/`, not in assets.

---

## 2. Fonts

### 2.1 License verification

Sources: Google Fonts `METADATA.pb` and `OFL.txt` fetched from `raw.githubusercontent.com/google/fonts/main/ofl/<dir>/`, plus
each TTF's own name table. The web search agreed for Alegreya Sans and Reenie Beanie
([online-fonts Alegreya Sans](https://online-fonts.com/fonts/alegreya-sans), [FreshPorts](https://www.freshports.org/x11-fonts/alegreya-sans),
[Fedora wiki](https://fedoraproject.org/wiki/Reenie_Beanie_Fonts), [online-fonts Reenie Beanie](https://online-fonts.com/fonts/reenie-beanie)).
Reddit Mono is confirmed by its METADATA (`license: "OFL"`), its `OFL.txt` section "Reddit Mono / Copyright © 2020-23, Reddit, Inc.",
and name ID 13.

| Family | Designer (METADATA) | Copyright (name ID 0) | License | Reserved Font Name | Version | fsType |
|---|---|---|---|---|---|---|
| Alegreya Sans | Juan Pablo del Peral, HT Fonts | "Copyright 2013 The Alegreya Sans Project Authors (https://github.com/huertatipografica/Alegreya-Sans)" | SIL OFL 1.1 | none declared | 2.004 | 0 (installable) |
| Alegreya Sans SC | same | same | SIL OFL 1.1 (same `OFL.txt`, md5 `2feaaabf…`) | none declared | 2.003 | 0 |
| Reddit Mono | Stephen Hutchings, OrangeRed | "Copyright (c) 2020-2023, Reddit, Inc. (https://github.com/reddit/redditsans)" | SIL OFL 1.1 | none declared | 1.014 | 0 |
| Reenie Beanie | James Grieshaber | "Copyright (c) 2010 Typeco. All rights reserved." `OFL.txt`: "Copyright (c) 2010, James Grieshaber (james@typeco.com)" | SIL OFL 1.1 | **"Reenie Beanie"**: declared in name ID 13 ("…with Reserved Font Name Reenie Beanie…"), though not in Google's `OFL.txt` | 1.000 | 0 |

What OFL 1.1 means for us (condition text from the downloaded `OFL.txt`):

- (1) The fonts may not be sold by themselves. Not applicable.
- (2) They may be bundled with software "provided that each copy contains the above copyright notice and this license… as
  stand-alone text files". **Ship the license texts as bundle resources.**
- (3) A Modified Version may not use the Reserved Font Name. **Do not subset, instance or convert any font.** This matters for
  Reenie Beanie and keeps things simple for all four.
- (5) The fonts stay under the OFL. Documents and apps made with them are not affected.
- The fonts are data, not code. They do not change the "不接任何第三方依赖（owner 2026-10-08）" rule in substance. But D-UI-9 (2026-10-09)
  is the explicit owner approval, so cite it in `progress.md` and the test docs (§3.4).

Optional and not in the mocks: a Settings › About row "Fonts" that lists the four families and "SIL Open Font License 1.1". The
OFL does not require an in-app notice (the bundled text satisfies condition 2). Ask Roger (Q6). The mock's About section is
exactly: Methods & disclaimer · Language · Privacy policy · Version.

### 2.2 Which families, weights and styles the mocks use

All five mocks load the same Google Fonts URL:
`Alegreya+Sans:ital,wght@0,400;0,500;0,700;1,400 & Alegreya+Sans+SC:wght@500;700 & Reddit+Mono:wght@300;400;500 & Reenie+Beanie`.
Tokens: `--f-text "Alegreya Sans"`, `--f-sc "Alegreya Sans SC"`, `--f-num "Reddit Mono"`, `--f-hand "Reenie Beanie"`.

Uses inside the phone frames, counted from CSS `font:` shorthands across the five mocks:

| Family | Weight / style | Count | Notes |
|---|---|---|---|
| Alegreya Sans | 400 | 119 | body, sentences, context |
| Alegreya Sans | 400 italic | 6 | `.today p` 19.5 (Home "today" line), `.agree p` 18, `.epi blockquote` 20 |
| Alegreya Sans | 500 | 62 | entry sentence `.ttl` 17.5, buttons `.primary` 17, titles `.s-title` 27 |
| Alegreya Sans SC | 500 | 80 | every entry label (`.lab` 12.5), `.date` 15, `.conf` 12.5, `.mlab` 11.5 |
| Reddit Mono | 300 | 12 | the measured values: `.val` 20, `.big` 54, `.num` 17, `.formula` 14.5, `.facts dd b.none` |
| Reddit Mono | 400 | 83 | stamps 10.5, units 11, facts 12/19, axes 10 |
| Reddit Mono | 500 | 14 | chart labels `.c-endl` 12, `.c-markl` 11 |
| Reenie Beanie | 400 | 11 | `.pencil` 22 (Home header note), `.c-hand` / `.pnote` 19 (chart and page notes) |

**Not used in the phone UI:** Alegreya Sans 700 and Alegreya Sans SC 700. They appear only in the presentation chrome around the
phones (`h1`, `.sec-h`, `.grp h2`, `.grp-h b`, `.rules li b`). Weight 700 is loaded, but no phone selector uses it.

#### Type scale (phone CSS, px = pt at 390 pt width) and proposed `relativeTo:`

Proposed mapping: ≤11.5 → `.caption2` (11) · 12–12.5 → `.caption` (12) · 13–14 → `.footnote` (13) · 14.5–15.5 →
`.subheadline` (15) · 16–16.5 → `.callout` (16) · 17–17.5 → `.body` (17) · 18–20 → `.title3` (20) · 22 → `.title2` (22) ·
24–28 → `.title` (28) · 54 → `.largeTitle` (34).

| Family | Wt | Size | Selectors (from the mocks) | relativeTo |
|---|---|---|---|---|
| Hand | 400 | 22 | `.pencil`, `.scene .note` | title2 |
| Hand | 400 | 19 | `.c-hand`, `.pnote` | title3 |
| Mono | 300 | 54 | `.big` (sheet hero value) | largeTitle |
| Mono | 300 | 20 | `.val`, `.lgv` (entry value, `tabular-nums`) | title3 |
| Mono | 300 | 17 | `.num` (settings values) | body |
| Mono | 300 | 14.5 | `.formula` | subheadline |
| Mono | 400 | 19 | `.facts dd b` | title3 |
| Mono | 400 | 15 | `.cv` | subheadline |
| Mono | 400 | 14 | `.big small` | footnote |
| Mono | 400 | 13 | `.di .x .xw em`, `.how li::before`, `.xr-st span` | footnote |
| Mono | 400 | 12.5 | `.toc .pg` | caption |
| Mono | 400 / 500 | 12 | `.facts dd`, `.la-top .wx em`, `.cap-btn` / `.c-endl`, `.tips li::before` | caption |
| Mono | 400 / 500 | 11 | `.val small`, `.num small`, `.lgv small` / `.c-markl` | caption2 |
| Mono | 400 | 10.5 / 10 | `.stamp`, `.pgno`, `.h3n` / `.c-ax`, `.c-now` | caption2 |
| SC | 500 | 15 | `.date`, `.backbtn span`, `.sub-h` | subheadline |
| SC | 500 | 13.5 / 13 | `.scene figcaption b`, `.other .dash` / `.epi figcaption` | footnote |
| SC | 500 | 12.5 / 12 | `.lab`, `.conf`, `.h3`, `.ixh`, `.done` / `.ce`, `.chart-veil`, `.di .x .xl`, `.msec h4` | caption |
| SC | 500 | 11.5 | `.mlab`, `.facts dt`, `.c-seg` | caption2 |
| Sans | 500 | 28 / 27 / 24 | `.otitle` (onboarding) / `.s-title`, `.p-title` / `.lc-b h2` | title |
| Sans | 500 | 20 / 19 | `.card h2`, `.msec h3` / `.la-say` (Live Activity) | title3 |
| Sans | 400 it | 19.5 / 20 / 18 | `.today p` / `.epi blockquote` / `.agree p` | title3 |
| Sans | 500 | 17.5 / 17 | `.ttl`, `.drow b`, `.fv` / `.primary`, `.di .x .xs` | body |
| Sans | 400 / 500 | 16.5 / 16 | `.lead`, `.k`, `.opt` / `.secondary`, `.act`, `.alt` | callout |
| Sans | 400 / 500 | 15.5 / 15 | `.sec p`, `.msec p`, `.cn`, `.fig-cap` / `.pill`, `.src b`, `.toggle`, `.veilbox b` | subheadline |
| Sans | 400 / 500 | 14 | `.ctx` / `.link`, `.hide-again`, `.tier b` | footnote |
| Sans | 400 | 13.5 / 13 / 12.5 / 12 | `.fine`, `.foot` / `.legend`, `.facts dd>span` / `.tier span`, `.loopnote` / `.checks .cv em` | footnote / caption |

There are 47 distinct (family, weight, size) combinations. Collapse them into about 16 named roles in `NotebookFont`, and give
the roles one name each. Suggested roles: `todayLine`, `entryLabel`, `entryStamp`, `entrySentence`, `value`, `valueUnit`,
`heroValue`, `sheetTitle`, `body`, `bodySmall`, `button`, `link`, `chartAxis`, `chartLabel`, `pencilNote`, `pageTitle`.
`map-mock-home.md` §84 suggests similar roles.

### 2.3 Files to bundle

Base set: covers every phone use above. 8 files, about 1.66 MB.

| File | PostScript name (name ID 6) | name ID 1 / 16 | usWeightClass | Bytes | sha256 (downloaded here) | Source URL |
|---|---|---|---|---|---|---|
| `AlegreyaSans-Regular.ttf` | `AlegreyaSans-Regular` | Alegreya Sans / – | 400 | 263 804 | `8fab6341…` | `https://raw.githubusercontent.com/google/fonts/main/ofl/alegreyasans/AlegreyaSans-Regular.ttf` |
| `AlegreyaSans-Italic.ttf` | `AlegreyaSans-Italic` | Alegreya Sans / – | 400 | 271 096 | `f49f6f2b…` | `…/alegreyasans/AlegreyaSans-Italic.ttf` |
| `AlegreyaSans-Medium.ttf` | `AlegreyaSans-Medium` | Alegreya Sans Medium / Alegreya Sans | 500 | 264 612 | `4b89fe78…` | `…/alegreyasans/AlegreyaSans-Medium.ttf` |
| `AlegreyaSansSC-Medium.ttf` | `AlegreyaSansSC-Medium` | Alegreya Sans SC Medium / Alegreya Sans SC | 500 | 266 120 | `532c7dc4…` | `…/alegreyasanssc/AlegreyaSansSC-Medium.ttf` |
| `RedditMono-Light.ttf` | `RedditMono-Light` | Reddit Mono Light / Reddit Mono | 300 | 149 816 | `b8dcf3fd…` | `https://raw.githubusercontent.com/reddit/redditsans/60e19b50bde6de34b695591a8a047a6a3618a37c/fonts/mono/ttf/RedditMono-Light.ttf` |
| `RedditMono-Regular.ttf` | `RedditMono-Regular` | Reddit Mono / – | 400 | 149 236 | `ff6ef603…` | `…/fonts/mono/ttf/RedditMono-Regular.ttf` (same commit) |
| `RedditMono-Medium.ttf` | `RedditMono-Medium` | Reddit Mono Medium / Reddit Mono | 500 | 150 324 | `28ce28b2…` | `…/fonts/mono/ttf/RedditMono-Medium.ttf` (same commit) |
| `ReenieBeanie.ttf` | `ReenieBeanie` | Reenie Beanie / – | **500** (sic) | 147 036 | `0ea608aa…` | `…/ofl/reeniebeanie/ReenieBeanie.ttf` |

Full sha256 values are in the scratch run (`sha256sum dl-fonts/*.ttf`). Record them in the commit message or in `App/Fonts/README`.
**Do not** put a README under `App/`, because xcodegen copies unknown file types into the app bundle as resources.

If Bold Text is honored (Q4), add 4 files, about +0.96 MB: `AlegreyaSans-Bold.ttf` (266 856 B), `AlegreyaSans-MediumItalic.ttf`
(272 856), `AlegreyaSansSC-Bold.ttf` (275 612), and `RedditMono-SemiBold.ttf` (150 440, same redditsans commit). Reenie Beanie
has no bold, and it never carries must-read information.

License files: Alegreya Sans and SC share one text, so 3 files: `OFL-AlegreyaSans.txt`, `OFL-RedditMono.txt`
(the redditsans `OFL.txt` covers Reddit Sans, Sans Condensed and Mono), and `OFL-ReenieBeanie.txt`. **Name them distinctly.** With
`createIntermediateGroups: true`, resources are copied **flat** into the bundle root, and two files named `OFL.txt` give
"Multiple commands produce '…/Longroad.app/OFL.txt'".

### 2.4 Reddit Mono: variable vs static

- Google Fonts ships only `RedditMono[wght].ttf` (wght 200–900, default 400). Its `fvar` named instances (Light, Regular,
  Medium, SemiBold, Bold, ExtraBold) have **no `postScriptNameID`**, because the instance record has no PS name field. So
  `Font.custom("RedditMono-Light", …)` cannot rely on an instance name. `.fontWeight(.light)` on a variable custom font is
  behavior we cannot test on Linux.
- The static TTFs at the pinned upstream commit have proper PS names and the same version (1.014). Use them, so that **every role
  maps to one PS name with no weight modifiers.**

### 2.5 Where and how to bundle

- **App-only (as in the handoff):** `App/Fonts/*.ttf` and `App/Fonts/OFL-*.txt`. They are picked up automatically by the
  `- path: App` source entry. xcodegen puts unknown extensions (`.ttf`, `.txt`) into the Resources phase. No YAML change is
  needed for inclusion.
- **If the Live Activity uses the notebook fonts (Q1):** `Shared/Fonts/` instead. `Shared` is a source path of both targets, so
  both bundles get the files (+1.66 MB in the appex), and `Widget/Info.plist` needs the same `UIAppFonts`. A narrower variant:
  keep `App/Fonts/` and add the four Live Activity faces (`AlegreyaSans-Regular`, `-Medium`, `AlegreyaSansSC-Medium`,
  `RedditMono-Regular`) to the widget target with an explicit `- path: App/Fonts/<file>` / `buildPhase: resources` entry under
  `LongroadWidget.sources`.

`App/Info.plist` is hand-written (`GENERATE_INFOPLIST_FILE: NO`). Add the entry next to the other top-level keys. Bundle paths are
flat, so use file names only:

```xml
	<!-- D-UI-9：Field Notebook 字体（SIL OFL 1.1，许可全文随包：OFL-*.txt）。只用 PostScript 名取字（App/Notebook/NotebookFont.swift）。 -->
	<key>UIAppFonts</key>
	<array>
		<string>AlegreyaSans-Regular.ttf</string>
		<string>AlegreyaSans-Italic.ttf</string>
		<string>AlegreyaSans-Medium.ttf</string>
		<string>AlegreyaSansSC-Medium.ttf</string>
		<string>RedditMono-Light.ttf</string>
		<string>RedditMono-Regular.ttf</string>
		<string>RedditMono-Medium.ttf</string>
		<string>ReenieBeanie.ttf</string>
	</array>
```

Effect on `XcodeCatalogTests.infoPlistMatches`: none. It iterates the `App/InfoPlist.xcstrings` entries, `UIAppFonts` is not
localizable, and the `CFBundleLocalizations` / `CFBundleDevelopmentRegion` checks are untouched.

### 2.6 SwiftUI usage rules

- Use `Font.custom("<PostScriptName>", size: <mock px>, relativeTo: <TextStyle>)` for every role. This is the Dynamic-Type-aware
  form that the handoff requires. **Never** use `.weight()`, `.bold()` or `.italic()` on these fonts: they can synthesize faces
  or silently pick a wrong one. Use the italic and medium faces by PS name.
- Old-style figures inside sentences come free. In Alegreya Sans (and SC) the default digits are glyphs `zero…nine`, the
  alternates are `.lf` (lining), `.tf`, `.tosf`, and there is no `.osf`. So the default is proportional old-style, as D-UI-9
  wants. **Do not** apply `.monospacedDigit()` to Alegreya text: it switches to tabular forms.
- Reddit Mono's default digits are tabular lining. The default zero is plain: `zero.zero` (slashed) is reached only through the
  `zero` feature. That matches "its zero is plain, not slashed". No OpenType feature plumbing is needed anywhere. SwiftUI could
  not pass arbitrary features with `relativeTo:` anyway.
- Small caps: use the **Alegreya Sans SC** family as designed. Write label strings in normal case ("Slope"), and the SC face
  renders the lowercase as small caps. VoiceOver reads the plain string. The alternative of Alegreya Sans with
  `.lowercaseSmallCaps()` (the regular face has `smcp`/`c2sc`) would save one file but departs from the mock's family. Not
  recommended.
- **Silent fallback:** `Font.custom` with an unknown name renders the system font without any error. Two mitigations:
  (a) a Linux test that cross-checks PS-name string literals in `NotebookFont.swift` against the TTF name tables (§3.5);
  (b) at app launch in DEBUG, `assert(UIFont(name: ps, size: 12) != nil)` for every role. UI tests then crash loudly if
  registration breaks.
- Glyph coverage, checked against every non-ASCII character in the five mocks: all of `’ · – “ ” § — › − … ± ≤ ×` are covered by
  all four fonts. **`Δ` and `Σ` are missing from Reddit Mono** (and `Σ` from Reenie Beanie). They appear on the Methods page
  formula `.formula`: "Δ = s(age) × Σ r·w·ln(HR) / b". CoreText falls back per glyph to the system font, which is acceptable,
  but visible.
- zh-Hans: none of the fonts has CJK glyphs. Chinese falls back per glyph to PingFang SC; Latin, digits and units stay in the
  notebook fonts. Reenie Beanie notes in Chinese lose the handwriting. Decide (Q5) whether the Sans, SC and Hand roles switch to
  system text styles under zh-Hans (Mono values keep Reddit Mono). The `.system(size:` pattern is banned, so use
  `.custom("PingFangSC-Regular", size:, relativeTo:)` or text-style fonts.
- Bold Text (`@Environment(\.legibilityWeight) == .bold`): custom fonts do not get bolder on their own. Honoring it needs the 4
  extra files in §2.3 and a one-step weight bump per role (400→500, 500→700, Mono 300→400→500→600). Q4.
- Dynamic Type caps: the three-column entry ("Value, mark and context start on the same three columns") will not fit at AX
  sizes. Prefer `ViewThatFits` / stacked layouts. Any new `dynamicTypeSize(...` cap or `minimumScaleFactor(` needs a guard
  allowance with a reason (§3.1).

### 2.7 Network check (this environment)

| URL | Result |
|---|---|
| `raw.githubusercontent.com/google/fonts/main/ofl/{alegreyasans,alegreyasanssc,redditmono,reeniebeanie}/OFL.txt` | 200 |
| same dirs, `METADATA.pb` and the `.ttf` files listed above | 200 (downloaded to scratch, sizes and hashes above) |
| `raw.githubusercontent.com/reddit/redditsans/60e19b50…/fonts/mono/ttf/RedditMono-{Light,Regular,Medium,SemiBold}.ttf` | 200 |
| `github.com/google/fonts/tree/…`, `github.com/…/commits/main.atom` | 403 (proxy). The GitHub API (`gh api repos/google/fonts/...`) is also refused: the repo is not attached to this session. |
| `fonts.googleapis.com/css2?family=Reenie+Beanie` | 200 · `pypi.org/simple/fonttools/` 200 (not needed; no font tooling should be added) |

So the implementing session can fetch the exact files with `curl` into `App/Fonts/` (or `Shared/Fonts/`) and verify the sha256
values above. `google/fonts` `main` is not commit-pinned. The pinned provenance is the font version strings (2.004 / 2.003 /
1.014 / 1.000) plus the sha256 values. Reddit Mono is pinned by commit `60e19b50bde6de34b695591a8a047a6a3618a37c`, the commit
named in Google's METADATA.

---

## 3. Guards and tests affected

### 3.1 `Tests/VitalsCoreTests/DynamicTypeSourceGuardTests.swift`

Today: `allowances` = `".system(size:": [:]`, `".custom(": [:]`, `"minimumScaleFactor(": ["App/Screens/SceneChromeLine.swift": …]`,
`"dynamicTypeSize(...": ["App/Screens/SceneScreenContent.swift": …, "App/Paywall/LockedOverlay.swift": …]`. It scans
`RepositorySources.swiftFiles(in: ["App"])` minus `App/Debug/`, and drops only lines starting with `//`.

- Any `Font.custom(` in `App/` trips `onlyAllowedFontScalingExceptions`. To satisfy it, add one allowance:
  `".custom(": ["App/Notebook/NotebookFont.swift": "Field Notebook 字体（D-UI-9）：一律 Font.custom(_:size:relativeTo:)，跟随 Dynamic Type"]`.
  All roles must live in that one file.
- Tighten it in the same commit. The pattern cannot tell `relativeTo:` from `fixedSize:`, so add a test: "every `.custom(` call
  with a string literal first argument includes `relativeTo:`, and `fixedSize:` appears nowhere in App/Shared/Widget".
- Trap: `.custom(` also matches `PresentationDetent.custom(MyDetent.self)`. The focus mock's "end of a session reuses the detail
  sheet at half height" may tempt one. Use `.fraction(0.5)` or `.medium` (`App/Focus/SessionEndSheet.swift` already uses
  `[.medium, .large]`).
- Trap: `allowancesAreLive` fails as soon as `SceneChromeLine.swift`, `SceneScreenContent.swift` or `LockedOverlay.swift` is
  deleted or loses its pattern. Remove each allowance **in the same commit** that deletes the file ("每重做一屏，同一提交删掉…").
- Gap: if fonts or tokens move to `Shared/Notebook/` (Q1), widen the scan to `["App", "Shared", "Widget"]`. Today the widget's
  Live Activity is unguarded. Its current `.font(.headline)` and similar are fine, but a future `.custom(` there would not be caught.

### 3.2 `Tests/VitalsCoreTests/UIStringCatalogTests.swift` and `XcodeCatalogTests.swift` (as they touch this area)

- Icons and fonts add no strings. But `Image("Notebook/x")` is **not** in `localizedInitializers`, so a non-decorative image's
  name would never be checked and would be read aloud. Use `Image(decorative:)` (§1.9).
- `noDigitsInNoNumberAreas` covers `scene.`, `focus.`, `landing.`, `widget.` and `onboarding.tour.`. The tour mock's sky page
  says "The sky is the next 1–3 hours" (title) and "next 1–3 hours" (Reenie Beanie note). As `onboarding.tour.*` keys these fail.
  Use `%lld` arguments or rephrase. D-UI-8 lets numbers appear outside the painting, but this test was written for spec 10.6.
- `StringCatalogFile.prefixes` = `common, root, onboarding, paywall, locked, scene, focus, landing, settings, methods, widget`.
  New Home readout and detail keys need either a new prefix (for example `home.` / `detail.`, appended) or the `scene.` prefix.
  The `scene.` prefix is a no-digit area, so it is wrong for readouts with numbers.
- A font-credits row (Q6) would be `settings.about.fonts` (en "Fonts", zh-Hans "字体"), next to the existing
  `settings.about.header/language/languageFooter/methods/privacyPolicy/version`.

### 3.3 `Tests/VitalsCoreTests/ThirdPartyDependencyGuardTests.swift`

- It checks `Package.swift` for `.package(`, `project.yml` `packages:` = only `LongroadKit` / `path: .`, no `framework:` /
  `carthage:` / `bundle:` dependencies, no `.xcframework` / `.framework` / `.a` under `App Widget Shared Sources Tests UITests tools`,
  and the privacy manifests. **`.ttf`, `.txt` and `.svg` pass all four.** No change is required.
- Recommended: one doc-comment sentence recording that the only third-party material is OFL fonts (D-UI-9, owner 2026-10-09),
  as assets rather than code, with license texts bundled. Also add the new font test in §3.5, so the exception is guarded, not just
  tolerated.

### 3.4 Privacy (`App/PrivacyInfo.xcprivacy`, `Widget/PrivacyInfo.xcprivacy`)

- Bundled fonts and SVGs touch no required-reason API. `UIAppFonts` registration is not `CTFontManager…` file-timestamp access,
  and nothing is fetched over the network. The mocks load Google Fonts over the web; the app must not.
- No change to either manifest. `privacyManifestsCollectNothing` stays green.

### 3.5 New Linux-runnable tests (proposal; `Tests/VitalsCoreTests/`, file-based like the existing guards)

`run.sh` rsyncs `App Widget Shared tools docs`, so these files are visible on Linux.

| Test suite (proposed name) | Checks |
|---|---|
| `NotebookMarkCatalogTests` | (1) Every `*.imageset` under `<catalog>/Notebook/` has `Contents.json` with `template-rendering-intent == "template"`, `preserves-vector-representation == true`, and exactly one `.svg` that exists. (2) Each SVG matches the profile: root `<svg … viewBox>`, `<g fill="#000000">`, `<path d>`, with `d` matching `^[MQCZ0-9 .\-]+$`; no `<use>`, `<style>`, `transform` or `a`. (3) Imageset names == `NotebookMark` raw values, parsed from the Swift source (no dead or missing marks). (4) Names == the `registry.json` entries from `tools/notebook-icons`. |
| `NotebookFontTests` | (1) The set of `.ttf` under `App/Fonts` (or `Shared/Fonts`) == `UIAppFonts` in each Info.plist that registers them. (2) Each family has its `OFL-*.txt` containing "SIL OPEN FONT LICENSE Version 1.1". (3) The name table of each TTF, parsed in about 40 lines of Swift (name ID 6), equals the PS-name literals in `NotebookFont.swift`. (4) Every `.custom(` call has `relativeTo:`, and no `fixedSize:` appears. |
| (tool) `python3 tools/notebook-icons/build.py --check` in `tools/linux-check/run.sh` | exported SVGs are byte-identical to the generator output (catches hand edits) |

The App target has **no unit-test target**; only `LongroadUITests` exists. So anything about the view layer must be file-based
like the above, or must live in `UITests/` (`ScreenshotTourTests`, `AccessibilityAuditTests`).

---

## 4. `project.yml` and plist changes (proposal)

| Change | Where | Why |
|---|---|---|
| Nothing for `App/Notebook/*.swift`, `App/Fonts/*` or `App/Assets.xcassets/Notebook/*` | `targets.Longroad.sources: - path: App` | already included recursively. `.ttf` and `.txt` go to Resources automatically. |
| `Shared/Notebook.xcassets` (Option A) | nothing | `Shared` is already in both `Longroad.sources` and `LongroadWidget.sources` |
| `ASSETCATALOG_COMPILER_GENERATE_ASSET_SYMBOLS: NO` (or YES, but explicit) | `settings.base` | one deterministic naming mechanism in both targets (§1.8) |
| If Option B: none for the widget catalog; it is picked up by `- path: Widget` | — | — |
| If Live Activity fonts, app-only folder variant: `- path: App/Fonts/AlegreyaSans-Regular.ttf` (etc.), `buildPhase: resources` | `targets.LongroadWidget.sources` | extension bundle needs its own copies; + `UIAppFonts` in `Widget/Info.plist` |
| `- path: App/Chrome/AccessibilityID.swift` → `App/Notebook/AccessibilityID.swift` (if moved), plus the comment at line ~151 | `targets.LongroadUITests.sources` | handoff: AccessibilityID may move into `App/Notebook/` with values unchanged. Also update `docs/architecture.md` line 23 and the doc comment in `Sources/AppPresentation/Common/ProgressBucket.swift:4` (mentions `App/Chrome/QualitativeProgressValue`). |
| `UIAppFonts` | `App/Info.plist` (and `Widget/Info.plist` if Q1 = yes) | §2.5 |
| Optional: `UILaunchScreen` → `<key>UIColorName</key><string>LaunchPaper</string>` with a colorset that has light `#F4F5F1` and dark `#1D222D` | `App/Info.plist` + a colorset | today `UILaunchScreen` is an empty dict, which gives a white launch flash before the paper color; dark mode flashes white |
| No change | `packages:`, dependencies, schemes | `ThirdPartyDependencyGuardTests.projectDependsOnlyOnThisRepository` stays green |

Never put `.md`, `.py` or `.json` scratch files under `App/` or `Shared/`. xcodegen would copy them into the bundle.

### 4.1 Colors (only the plumbing; values come from `map-mock-dark-states.md`)

- Light tokens are in `field-notebook.html` `:root`. Light and dark pairs are in `build_dark.py` `TOK`: `paper #F4F5F1 / #1D222D`,
  `sheet #FAFAF7 / #252B38`, `ink #262C38 / #E7E6DF`, `ink-2 #525B6C / #A9AEB8`, `ink-3 #646C7E / #9097A4`, `pen #34498A / #9FB0E2`,
  `rule #CDD3DD / #3A4252`, `grid rgba(111,127,166,.085) / rgba(159,176,226,.04)`, `margin #E2B396 / #9C6C56`,
  `wash-clear #F2D6BE / #5D4634`, `wash-cloud #C9CFE6 / #414868`, `wash-rain #8C9AC0 / #58648A`, `wash-band #E2E7F0 / #2D3445`,
  `hatch rgba(111,127,166,.42) / rgba(159,176,226,.30)`, `mark-band #C3CADA / #4D576E`, `tape rgba(212,183,136,.62) / rgba(201,172,126,.28)`,
  `coral #E8735C / #EC7B63`. Plus `--rust #9A3A2A`: 6.37:1 on paper (checked), with a dark value still to be chosen (decision 5).
- Plumbing option: generate **colorsets** (light and dark appearances) from one `tokens.json` with the same tool. Because the
  colorsets are JSON, a Linux test can then check them against the token table and WCAG contrast. `contrast.py` already does this
  math; port it into the test. The existing `ChromeColors` style (`UIColor { traits in … }` in Swift) cannot be checked on Linux.
- One finding for decision 5: the same-hue lightness search for dark rust that clears 4.5:1 on dark paper and sheet gives
  `#D77A6B` (5.22 / 4.65). That is very close to `coral #EC7B63`, which is "never in the chrome". The dark rust needs a hand pick
  (lower saturation or a deeper hue). Flag it to Roger with the dark tokens.

---

## 5. Questions for Roger (with recommended defaults)

| # | Question | Recommended default |
|---|---|---|
| Q1 | Should the Live Activity and Dynamic Island use the notebook fonts and marks, as in the approved focus mock? That means fonts and marks also in the widget extension, which revises the handoff's "fonts only in the app target". | **Yes.** Marks in `Shared/Notebook.xcassets`; fonts in `Shared/Fonts` (or the four Live Activity faces only); the cross-target part of the design system (tokens, `NotebookFont`, `NotebookMark`) in `Shared/Notebook/`; everything else in `App/Notebook/`. |
| Q2 | `check` has three drawings. Which one? | onboarding/store (seed 331) |
| Q3 | `walk` / `run`: protagonist figures (focus) or the onboarding stick figures? | protagonist everywhere |
| Q4 | Honor iOS Bold Text with heavier faces (+4 files, +0.96 MB)? | yes (accessibility) |
| Q5 | zh-Hans: keep the notebook fonts with per-glyph PingFang fallback, or switch the text roles to system fonts in Chinese? | per-glyph fallback (zero code), revisit after screenshots |
| Q6 | Credit the fonts in Settings › About (not in the mock)? | optional. The bundled OFL texts satisfy the license. |

---

## 6. Suggested commit slicing for step 1 (地基), plumbing part only

1. `feat(tools): notebook-icons——合并五份 strokes.py 为一个笔压模型与生成器，--verify-mocks 与样稿逐字相同（D-UI-9）`. This
   commit adds the tool only, with no assets yet.
2. `feat(app): Field Notebook 图标资产（模板矢量）与 NotebookMark；NotebookMarkCatalogTests`. Generated catalog, enum,
   `MarkImage`, the Linux test, and the `--check` hook in `tools/linux-check/run.sh`.
3. `feat(app): 随包字体 Alegreya Sans / SC、Reddit Mono、Reenie Beanie（SIL OFL 1.1）与 NotebookFont；字号守门放行并收紧`. Fonts,
   OFL texts, `UIAppFonts`, `NotebookFont`, the guard allowance and the `relativeTo:` rule, `NotebookFontTests`, and the DEBUG
   registration assert.
4. Tokens (colorsets or Swift), page background and margin, and the common components. Other maps cover these.

Each commit updates `docs/progress.md` (CLAUDE.md). The first Mac run after commit 3 should confirm: zero actool and app
warnings, fonts render (the screenshot tour), and the Live Activity draws its marks (if Q1 = yes).

### Sources consulted on the web

- Font licenses: [online-fonts Alegreya Sans](https://online-fonts.com/fonts/alegreya-sans) · [FreshPorts alegreya-sans](https://www.freshports.org/x11-fonts/alegreya-sans) ·
  [Fedora Reenie Beanie](https://fedoraproject.org/wiki/Reenie_Beanie_Fonts) · [online-fonts Reenie Beanie](https://online-fonts.com/fonts/reenie-beanie)
- Asset catalogs and SVG: [Apple Asset Catalog Format: Image Set](https://developer.apple.com/library/content/documentation/Xcode/Reference/xcode_ref-Asset_Catalog_Format/ImageSetType.html) ·
  [Bjango: Using SVGs in asset catalogs](https://bjango.com/articles/svgassetcatalogs/) (unreachable from here; known through search snippets) ·
  [Sarunw: SVG image assets supported in Xcode 12](https://sarunw.com/posts/svg-image-assets-supported-in-xcode12/) ·
  [Apple forums: Xcode SVG support](https://developer.apple.com/forums/thread/722536) · [AssetLib README](https://github.com/brightdigit/AssetLib/blob/master/README.md)
