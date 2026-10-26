# Home clarity: implementation plan (D-UI-14)

Status: draft, 26 October 2026. Implementation starts after Roger approves the mock-ups in
`docs/specs/ui-mocks/home-clarity/`. Branch: `claude/home-clarity`. Decision:
[D-UI-14](../specs/ui-design-decisions.md) (two layers: a clear public Home, a hand-made notebook layer one tap deeper;
Chinese gets no handwriting face).

This plan comes from a read-only survey of the code at `77bbda1`. Line numbers are as of that commit.

## What exists

- **Home** (`App/Home/HomePage.swift`). From top to bottom: `HomeHeader` (settings button and date), `HomePicture`, `TodayLine`
  (the verdict: italic Alegreya 24, `NotebookTextStyle.swift:94`, small-caps "Today/Now" label), then `HomeBody` with
  `SessionEntry` and `HomeEntries`. The footer `HomeFooter` still uses a `ViewThatFits` (`HomePage.swift:187`).
- **Rows** (`HomeEntries.swift:29-70`). Slope and weather are `CompactEntry` lines. Today's road and body age are
  `ReadoutEntry` entries; `BodyAgeVeil` carries `scene.bodyAgeReveal`.
- **Model.** Order and flags come from `HomeLayout` (`Sources/AppPresentation/Readouts/HomeLayout.swift`). Values come from
  `HomeReadouts.make`, which reads `SceneScreenModel` and `HomeReadoutsModel`.
- **Detail pages.** They open in a sheet from `@State detail: HomeDetailRoute?` (`App/Screens/SceneScreenContent.swift:30`,
  `.sheet(item:)` at :68-72). `HomeDetailSheet.swift` switches between the four pages.
- **Font guards.**
  - `DynamicTypeSourceGuardTests` bans `.system(size:`, any `.custom(` outside `NotebookFont.swift`, `fixedSize:`,
    `minimumScaleFactor(` and `dynamicTypeSize(`. Text-style calls such as `.font(.title2)` and
    `Font.system(.title2, weight: .semibold)` pass.
  - `NotebookTextStyleTests` requires every `NotebookTextStyle` case to map to a bundled face, so system styles need an
    enum of their own.
- **Button styles** set their font inside `makeBody` (`NotebookButtonStyles.swift:45`, :109, :158). A caller's `.font`
  does not override it.

## Steps

Each step compiles and can be reviewed on its own.

0. **Records.** D-UI-14 is done. Before the code lands, revise:
   - D-UI-8 (numbers on Home);
   - D-UI-9 (fonts; the four-part entries; "at most two Reenie Beanie notes per screen", also in `NotebookTextStyle.swift:19`);
   - D-UI-12 item 1;
   - D-UI-10 items 3 and 21 (`docs/plans/2026-10-10-ui-notebook-implementation.md:50, :80`);
   - spec 10.6 (lines 970, 1001, 1003, 1009: body age through the Home entry's "Tap to show").
1. **Plain type layer.**
   - Add `Shared/Notebook/PlainTextStyle.swift`: `.plainText(.verdict)` and the other cases, system text styles, upright,
     no kerning, colours from `NotebookColor` tokens. Give it a guard test: every case uses `.system(.<textStyle>`
     without `size:`.
   - Give the primary, secondary and link button styles an opt-in `typeface:` parameter. Keep the default, because
     onboarding and settings share these styles.
   - Linux runs the guards.
2. **Pure model.**
   - Add `HomeSummary`: the slope tier word, the sky word and the road word. It is empty until `isLoaded` and while the
     entitlement is pending.
   - Add `HomeLayout` flags `showsSummary` and `showsMore`.
   - Add table tests in `Tests/AppPresentationTests/Readouts/`. Linux runs them.
3. **Public Home.**
   - The verdict, the summary and the buttons use plain text styles.
   - The footer's `ViewThatFits` becomes `RowOrColumnLayout` (as in `LockCard.swift`).
   - A "Notes ›" toggle under the summary unfolds the existing rows **in place**. A sheet would put the detail sheet
     inside another sheet and complicate the deep-link close (:243-254).
   - Copy goes in through `tools/strings.py add`, in the same commit as the code. The summary keys go under
     `scene.summary.*`, where the no-digits guard covers them.
   - Add `AccessibilityID.Scene.summary` and `moreButton`, and a DEBUG `homeMore` launch screen.
4. **Notebook "more" section.**
   - Restyle the rows with `TapedFrame`/`IndexCard`, `PencilCircle` and `HatchedVeil`.
   - Body age stays veiled and resets on background, as now.
   - If `CompactEntry` goes, `home.weather.wait.firstData` goes with it.
5. **Hand-drawn marks.**
   - Add underline, arrow and bracket marks in a new `tools/notebook-icons/marks_notes.py`, using `pen.stroke`, which
     already wobbles. The mock's pencil arrows come from `docs/specs/ui-mocks/src/home/strokes.py`.
   - Run `build.py`, then extend the `NotebookMark` enum.
   - Check with `NotebookMarkCatalogTests` and `build.py --check` (Linux).
6. **Detail pages.**
   - Add a `MarginNote` view, modelled on `OnboardingPencilNote`: Reenie Beanie in English, the system font in Chinese
     (D-UI-14 item 4), hidden from VoiceOver when it repeats visible content.
   - Add a seeded, deterministic `HandDrawnLine` beside `ChartLine` (`ChartKit.swift:40`) and use it in the charts.
7. **Wrap-up.** Add the progress entry and run the Mac close-out round.

## What changes in the tests

- **`UITests/HomeTests.swift`** (:14, 16, 34-36, 41, 50, 73). These tests expect the rows and `bodyAgeReveal` on Home, so
  they must tap "Notes" first. Decide whether the section stays open after the app goes to the background; the
  recommendation is that it collapses, like the body-age veil.
- **`UITests/AccessibilityAuditTests.swift`** (`testHome` and `testHomeDark`, anchored on `bodyAgeReveal`). Re-anchor them on
  `Scene.summary`, and add `testHomeMore` with a dark variant (`CONTRIBUTING.md:79`).
- **`UITests/Support/ScreenshotTour.swift`** (`home`, `home-bodyAgeShown`, `home-earlyEstimate`, `home-steepRain`,
  `public-home`). These stops need new anchors or a "Notes" tap first. Add a `home-more` stop with `alsoDark`.
- **`UITests/PaywallRestoreTests.swift:27`.** Point it at `moreButton`.
- **Catalog keys used only by the Home rows** stay alive while the rows use them. If the "Now" label goes,
  `home.today.label.now` becomes a dead key, and `UIStringCatalogTests` fails on it.

## Risks

- **Audit "Text clipped".** Labels with chevrons or icons go in `LabelStampLayout`/`RowOrColumnLayout`, never in
  `ViewThatFits` or a bare `HStack` (see `RowOrColumnLayout`). The unfolded rows still sit under the floating footer.
- **Dynamic Type.**
  - `.title2` wraps at AX5: keep `fixedSize(horizontal: false, vertical: true)` and the stacked label at accessibility
    sizes (`TodayLine.swift:24-37`).
  - The bundled faces keep `relativeTo:` scaling. Bold Text needs a check for them.
- **VoiceOver.**
  - The picture's label already reads the slope and weather words, so the summary must not read as a duplicate.
  - The toggle carries an expanded or collapsed value, and focus moves into the section when it opens.
  - Keep `.privacySensitive()` on the verdict and on body age.
- **Dark mode.** Use tokens only. "Start focus" keeps its dark outline.

## What only the Mac verifies

Building the app and the widget; the UI tests, the audit (with the pseudo-language pass) and the screenshot tour; how
SF Pro, PingFang and Reenie Beanie render; VoiceOver order; dark mode and AX5 by eye. Linux covers the guards,
AppPresentation, `strings.py check`, `build.py --check` and `tools/linux-check/app-typecheck`.
