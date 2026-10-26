# Map: First-launch mock (onboarding) → current code

Scope: `docs/specs/ui-mocks/first-launch.html` and its sources `docs/specs/ui-mocks/src/onboarding/`, mapped to
`Sources/AppCore/Settings/OnboardingStep.swift`, `Sources/AppCore/Settings/OnboardingFlow.swift`,
`Sources/AppPresentation/Onboarding/{OnboardingModel,TourPage}.swift`, `App/Onboarding/*`, the shared pieces in
`App/Settings`, `App/Paywall`, `App/Chrome`, the catalog `Shared/Localizable.xcstrings`, and the tests.
Owner answers in `scratchpad/notebook/decisions.md` override the mock (numbered **O1–O12** below).
Read-only survey of `claude/gifted-ride-wodtmy` @ 6e8b368, 2026-10-09.

---

## 0. Findings that change the plan (most important first)

1. **Production WHOOP connect is the developer-credentials form, not "Sign in with WHOOP".**
   `AppCoreConstants.Whoop.connectMethod = .developerCredentials` (`Sources/AppCore/Constants/AppCoreConstants+Whoop.swift:10`).
   The mock draws only the future one-tap path (`oneTap`, now DEBUG-only via `-DVWhoopConnect oneTap`). The Client ID /
   Client Secret form, redirect-address note, "Change credentials", "Reconnect WHOOP" and the four failure messages
   (`WhoopConnectOutcome`) have **no mock**. `OnboardingFlowTests.testFreshInstallReachesSceneWithTrial` drives exactly that
   form (`credentialClientID` → `connectButton`). The Notebook version of the form must be designed in the plan
   (recommend: field rows like About you, input in Reddit Mono, pen underline; "Connect WHOOP" as the foot primary via
   `connection.submit()`; redirect note as `.fine` with text selection; failures as the `.msg` block).
2. **Catalog rules will reject several mock texts as-is** (`Tests/VitalsCoreTests/UIStringCatalogTests.swift`,
   `Tests/VitalsCoreTests/OnboardingCatalogTests.swift`, `tools/strings.py check`):
   - `onboarding.tour.*` is a no-digit area (`noDigitPrefixes`, `NO_DIGIT_PREFIXES`). Mock title "The sky is the next **1–3** hours"
     and pencil note "next **1–3** hours" fail. Either keep "few hours" (current value) or revise the rule under D-UI-8
     (test + `tools/strings.py` change, owner call). Note "1–3 h" is not even the real lead time: the cloudy rule looks 90 min
     ahead (ui-scene-elements.md line 853).
   - `coldStartWaitsForData`: `onboarding.finale.tomorrow.body` must contain "data" / "数据". Mock "Your first hillside arrives."
     fails. Recommend "Your first hillside arrives with tomorrow morning's data."
   - Wellness list (`Sources/VitalsCore/ForbiddenList.swift`) forbids "medical" in every catalog value. The mock's
     "Not a medical device. Talk with your doctor about medical decisions." cannot be a catalog key; keep the sentence from
     `MethodsContent.disclaimer` (AppCore `LocalizedCopy`, en "For general wellness only. Not a medical device. Talk with your
     doctor about medical decisions.") and add only the label "Wellness reference" as a key.
   - Source neutrality: outside `onboarding.whoop.*`, `onboarding.night.*`, `onboarding.whoopWrites.*` no value may contain
     "WHOOP". All mock pages comply if keys are prefixed as proposed in section 7.
   - `tools/strings.py check` **fails if `tools/ui-strings-legacy.txt` exists** (line 203–204: "已清空删除，不许再加回来").
     The handoff's "收口时 ui-strings-legacy.txt 为空" means: do not recreate it.
3. **The mock contradicts owner answers on two pages, so copy must be rewritten, not copied:**
   - Tour page 3 (focus): title "Tap to focus, then take a walk", lead "Tap the hillside to start…", pencil note
     "tap the hillside" + arrow `x-arrow-hill` all describe the tap gesture removed by **O1** (only the Home "Start focus"
     button remains, type chosen automatically).
   - Finale row 4: "Tap the figure to see its age line." is removed by **O4**; **O10** adds an "Early estimate" during
     calibration, so "with enough data / slower changes come into view after that" needs new wording.
4. **Mock states that the current view model cannot produce** (changing them = AppPresentation/AppCore change + test change):
   - "Free trial, started" (ledger "Free until Oct 23", "Started today at 10:05 AM", Continue). `OnboardingModel.trialPhaseChanged()`
     auto-advances to `finale` as soon as `paywall.phase == .done`; locked by `OnboardingModelTests` (line 272/291
     "权益放行即进收尾"). Recommend: drop the started state (keep auto-advance).
   - Tour example parameters: mock slope page circles **Gentle** ("gentle today"), sky page draws **cloudy**, focus page a walker.
     `TourPage.sampleSlope/.sampleWeather/.samplePosture` are steep / rain / reading and locked by
     `OnboardingModelTests` line 336 ("坡度页陡坡、天气页下雨、专注页读书"). Recommend: keep the model, make the view match
     it (ring on **Steep**, note "steep today"; sky note on rain; focus page shows the reading figure) — or owner approves
     changing `TourPage` + test.
   - "WHOOP, connected 10:02 AM": no connected-at time exists on any port (`WhoopConnectionModel`, `WhoopConnectionPort`).
     Recommend stamp "connected" without time (or add a port field; not worth it).
5. **Page indicator vs O8 (no total):** the mock prints "4 of 10" and a ruled tally of **ten** marks with the unreached ones
   faint (22 % pen). Faint marks still reveal the total. Recommend: stamp "page 4" only, and the tally draws only the marks
   reached (no faint remainder) — or drop the tally. Page number needs a pure function (tour page index for `tour`,
   `3 + index(step in steps)` otherwise); conditional pages (`whoopWrites`, `trial`) make numbers shift, harmless without a total.
6. **Shared components with Settings / Paywall** (the "replace, don't coexist" rule bites here): `WhoopConnectView`,
   `DeveloperCredentialsForm`, `OneTapConnectButton`, `HealthAccessView` (+ `HealthRationaleList`), `ProfileFactsView`,
   `RegionPicker`, `OfferDetails`, `TrialTermsView`, `IncludedFeatureList` are used by both onboarding and
   `App/Settings/*` / `App/Paywall/*`. Handoff order puts onboarding (step 4) before paywall/settings (step 5). Either build the
   Notebook versions in step 4 and switch the Settings/Paywall call sites in step 5 (old components survive one step, used only
   by not-yet-redone screens), or merge steps 4 and 5 for these pieces. Plan must state which.
7. **Mock sources are stale versus the published mock.** `src/onboarding/template.html` + `build_onb.py` do not reproduce
   `first-launch.html`: the published page was patched afterwards (`x-arrow-hill` exists only in the HTML — `strokes.py` makes
   `arrow-tap`; finale stamps, "Which steps Longroad counts" heading, `.rows.note`, `.lab.nm`, clock `hm()`, `.tiers.two`
   columns). `src/onboarding/build.py` is a stray copy of the Home builder (expects `<!--ICONSET-->`, `<!--RULES-->`,
   `__ARROW__`, which this template does not have). When the icons move to `tools/notebook-icons/`, the HTML is the
   reference for text; `strokes.py` is the reference for icon geometry.
8. **Button placement moves into the foot.** The mock puts "Sign in with WHOOP", "Allow access" and "Start free trial" in the
   fixed foot (same spot as Home's Start focus). Today they live inside content (`WhoopConnectView`, `HealthAccessView`,
   `TrialStep`) and `OnboardingContent.primaryTitle` returns nil for `.connect/.allowHealth/.startTrial/.unlock`.
   `OnboardingModel.performPrimary()` already handles all of them (view-only change). Keep the IDs per action
   (`Onboarding.oneTapButton`/`connectButton`, `healthAllowButton`, `Paywall.trialButton`/`unlockButton`), and
   `Onboarding.primaryButton` for Continue/Allow notifications/Get started. The trial step deliberately had **no** bottom
   bar (guideline 3.1.1: terms must not be covered at large text). With the mock's foot as a separate region (not an overlay)
   the terms scroll above it; `testOnboardingTrialTermsAboveTrialButton` (`terms.maxY <= trialButton.minY`) still holds, but
   the plan should keep the foot outside the scroll (not `safeAreaInset` over it) and verify at AX5.
9. **Sentence case everywhere.** Mock uses sentence case for every title/button ("Not now", "Allow access", "Start free trial",
   "Restore purchases", "Get started", "Birth year", "Match this iPhone (…)", "World average"). Current en values are Title Case.
   `common.notNow`, `common.continue`, `paywall.action.*`, `settings.profile.*`, `settings.region.*` are app-wide keys, so the
   change is global (decide once in step 1, apply with the first screen that uses each key).
10. **"resistance" (O9):** in the catalog only `onboarding.tour.slope.title` ("The Slope Is Today's Effort") uses "effort" for
    the slope; zh is already 阻力 and `MethodsContent` already says "how much resistance your body has today". The other
    "effort" hits are HealthKit data names in `App/InfoPlist.xcstrings` `NSHealthShareUsageDescription` ("effort level",
    "physical effort") and `PrivacyPolicyContent.swift` — those are not the slope and must **not** change. The mock already
    says "The slope is today’s resistance".

---

## 1. Owner answers that touch onboarding

| # | Answer (decisions.md) | Effect on first launch |
|---|---|---|
| O1 | Only the Home "Start focus" button starts focus (type chosen by state); tap / double-tap on the scene removed | Tour page 3 copy, pencil note and arrow must change (mock is wrong) |
| O2 | No timer digits; progress in words | Tour page 3 cells use words only ("a few minutes") — already compliant |
| O4 | Body age hidden by default; "tap the figure to see age line" gesture removed | Finale row 4 rewrite |
| O7 | "Sign in with WHOOP" = system ink button, **no WHOOP logo**; WHOOP readouts get "Data by WHOOP" on detail pages | Foot primary is `.primary`; the mock adds the `band` icon (our strap pictogram, not WHOOP's mark) — recommend `.primary.plain` (no icon) to stay clearly logo-free; keep `band` as the margin icon of the WHOOP row. "Data by WHOOP" is not an onboarding item |
| O8 | Page number without total | Section 3.3 |
| O9 | "resistance" replaces "effort" for the slope in all English copy | Tour page 1 title; catalog key value change |
| O10 | Body age "Early estimate" during calibration; figure still a line sketch | Finale rows 2 and 4 wording |
| O12 | Dark "Start focus" outlined | The onboarding foot primary in dark mode: same rule? (not mocked; recommend follow O12 for consistency only if Roger wants; default = filled ink inverted per dark tokens) |

---

## 2. Flow: current steps ↔ mock pages

`OnboardingStep` (AppCore, rawValue = `-DVStep` argument and `AccessibilityID.Onboarding.step(raw)` = `onboarding.step.<raw>`):
`tour, whoop, health, profile, whoopWrites, notifications, trial, finale`.
`OnboardingFlow.next(after:hasWhoopStepWrites:showsTrial:)` / `steps(...)` (pure; `first = .tour`):
tour → whoop → health → profile → (whoopWrites if `health.hasWhoopStepWrites`) → notifications → (trial if `showsTrial`) → finale.
`OnboardingModel.steps` adds `|| step == .whoopWrites` / `|| step == .trial` so the current step is always in the sequence.

| Mock page (`PAGES[]` key) | Mock header label (`LABEL`) | Mock figcaption | `OnboardingStep` / sub-state | Model API | Current view file |
|---|---|---|---|---|---|
| 1 `slope` | The picture | Slope · page 1 of 10 | `.tour`, `tourPage == .slope` | `advance()` turns page | `App/Onboarding/TourPageView.swift` |
| 2 `sky` | The picture | Sky · page 2 of 10 | `.tour`, `.weather` | `advance()`, `back()` | `TourPageView.swift` |
| 3 `focus` | The picture | Focus · page 3 of 10 | `.tour`, `.focus` | `advance()` → `.whoop`; `back()` from `.whoop` lands on `.focus` | `TourPageView.swift` |
| 4 `night` (default / busy / `whoop` connected / `watch`) | Night data | Night data · page 4 · tap Sign in | `.whoop`, `nightPath` `.whoop` / `.appleWatch`, `connection.isConnected`, `connection.isWorking` | `performPrimary()` (`.connect` → `connection.submit()`, `.continueWithWhoop`, `.continueWithAppleWatch`), `chooseAppleWatch()`, `chooseWhoop()` | `NightDataStep.swift`, `WhoopConnectView.swift`, `OneTapConnectButton.swift`, `DeveloperCredentialsForm.swift`, `WhoopConnectOutcome+Copy.swift` |
| 5 `health` (asked) | Apple Health | Apple Health · page 5 | `.health`, `healthAccess.requested` | `.allowHealth` → `healthAccess.request()`, `notNow()` | `OnboardingContent.swift` (case `.health`), `HealthAccessView.swift`, `HealthRationaleList.swift` |
| 6 `about` (+ region sheet) | About you | About you · page 6 · tap Region | `.profile` | `ProfileSettingsModel` (`healthFacts`, `facts.needsHealthDetails`, `region` binding, `loadFactsIfNeeded()`) | `OnboardingProfileStep.swift`, `App/Settings/ProfileFactsView.swift`, `App/Settings/RegionPicker.swift` |
| 7 `steps` (conditional) | Duplicate steps | Duplicate steps · page 7 · if WHOOP writes steps | `.whoopWrites` | `advance()` | `OnboardingContent.swift` (case `.whoopWrites`), `WhoopStepWriteNotice.swift` |
| 8 `notify` | Notifications | Notifications · page 8 | `.notifications` | `allowNotifications()`, `notNow()` → `deferNotifications()` | `NotificationsStep.swift` |
| 9 `trial` (+ started, + restore msg) (conditional) | Free trial | Free trial · page 9 | `.trial`, `paywall.phase`, `paywall.offer` | `startTrial()`, `unlock()`, `restore()`, `notNow()`, `trialPhaseChanged()` | `TrialStep.swift`, `App/Paywall/OfferDetails.swift`, `TrialTermsView.swift`, `IncludedFeatureList.swift` |
| 10 `finale` | First weeks | First weeks · page 10 · last page | `.finale` | `finish()` (once) | `FinaleStep.swift`, `App/Methods/Disclaimer.swift` |

Mock's eight-step mental model matches: tour (3 pages) + 7 steps = 10 pages max; minimum 8 pages (no whoopWrites, no trial).
Mock demo-only behaviours to ignore: status-bar clock advancing, `finish` resetting to page 1.

Mock action → model method (view must not add logic):

| `data-act` | Model call |
|---|---|
| `next` (Continue) | `performPrimary()` (`.next`, `.continueWithWhoop`, `.continueWithAppleWatch`) |
| `back` | `back()`; show only when `canGoBack` |
| `whoop` (Sign in with WHOOP) | `performPrimary()` → `.connect` → `connection.submit()` (form path: saveAndConnect; else connect) |
| `use-watch` / `use-whoop` | `chooseAppleWatch()` / `chooseWhoop()` |
| `health` (Allow access) | `performPrimary()` → `.allowHealth` |
| health "Not now" | `notNow()` |
| `region` / `pick` / `close` | view state (sheet) + `ProfileSettingsModel.region = code` (`nil` = match device) |
| notify "Allow notifications" / "Not now" | `performPrimary()` (`.allowNotifications`) / `notNow()` (defers) |
| `trial` (Start free trial) | `performPrimary()` → `.startTrial` (or `.unlock` when trial used) |
| `restore` | `restore()`; inline message from `paywall.failure == .restoreFoundNothing` |
| trial "Not now" | `notNow()` |
| `finish` (Get started) | `performPrimary()` → `.finish` |
| steps "Open Health" (mock `noop`) | `openURL(AppCoreConstants.Links.health)` |

All disabled while `model.isBusy`.

---

## 3. Page chrome (every onboarding page)

### 3.1 Page frame (`.leaf`)
- Paper `--paper #F4F5F1` with printed grid (`--grid rgba(111,127,166,.085)`, 15 pt cells, offset 7 pt), apricot double margin
  rule (`--margin #E2B396`, two 1 pt lines 4 pt apart at x = 59–63 pt, opacity .85). Same as Home → `App/Notebook` page background.
- Layout: status bar 54 pt, header 48 pt, scrolling body (`.pbody`, padding 6/22/26/0, bottom 26 pt fade mask), fixed foot.
- Text column starts at x = 72 pt (`.c`, `margin-left:72px`); margin icons centred in the 60 pt margin column.
- Title `.otitle`: Alegreya Sans 500, 28/1.12, ink, margin 8/0/10/72; gets accessibility focus after each page turn
  (`tabindex=-1` + focus) → `@AccessibilityFocusState` on the title, `.accessibilityAddTraits(.isHeader)`.
- Lead `.lead`: Alegreya Sans 400 16.5/1.45 ink-2. Fine print `.fine`: 13.5/1.38 ink-2. Section head `.h3`: Alegreya Sans SC 500
  12.5 pt, tracking .08 em, ink-2.

### 3.2 Header (`.ohdr`, 48 pt)
- Back: 44 pt icon button `i-back` (24 pt) in the margin, `aria-label="Back"`; on page 1 an empty 44 pt spacer.
  Current: toolbar `Button("onboarding.back")` in a `NavigationStack`, ID `Onboarding.backButton`. New: custom header,
  same key as accessibility label, same ID; drop `NavigationStack`/`.toolbar`.
- Page label: Alegreya Sans SC 500 15 pt, tracking .06 em, ink-2 (`.date`, same style as Home's date) — values in `LABEL` above.
- Page number `.pgno`: Reddit Mono 400 10.5 pt, ink-3, tabular — mock "4 of 10"; **O8 → "page 4"** (or "4"). `aria-hidden`.
- Ruled tally `.ptally` (53 × 17.3 pt, viewBox 46 × 15, right-aligned, margin-right 20): base rule y = 14 (rule colour 1 pt);
  two gates; gate g at ox = 24·g: four rects x = ox + 1.6 + 4.6·i, y 1.5, 1.7 × 10, r .85; strike line (ox+0.4, 10.2) → (ox+18.4, 2.6),
  1.6 pt round cap. Reached = pen `#34498A`, unreached = pen at .22. `role=img`, label "Step n of N" (must lose "of N" per O8).
  Same drawing family as Home's 3-mark confidence tally → one `TallyMarks` shape in `App/Notebook` with `count`/`reached`.
- Whole page `aria-label`: "Night data, page 4 of 10" → "Night data, page 4".
- Current `OnboardingProgressDots` (`App/Onboarding/OnboardingProgressDots.swift`): capsule dots, label key
  `onboarding.progress %lld %lld` ("Step %1$lld of %2$lld"), ID `Onboarding.progressDots`, `.isStaticText`. Replace; keep the ID
  value `onboarding.progressDots` on the new page mark (handoff: identifier values unchanged).

### 3.3 Page number (pure function, AppPresentation)
Proposed `OnboardingModel.pageNumber: Int` (or `OnboardingPage.number(step:tourPage:steps:)`):
`.tour` → `tourPage.rawValue + 1`; otherwise `TourPage.allCases.count + steps.firstIndex(of: step)!` (whoop = 4).
Also gives page-turn direction (compare old/new). Unit test in `Tests/AppPresentationTests/OnboardingModelTests.swift`.
This is the only model addition onboarding needs (allowed: pure function in AppPresentation).

### 3.4 Foot (`.foot`) — same place on every page
- Padding 8/16/32/72; order: fine print (optional) → long alt link (optional) → action row (min height 50).
- Primary `.primary`: 50 pt high, padding 0/20/0/15 (plain 20), radius 4, ink fill, paper text Alegreya Sans 500 17 pt,
  inset ring `inset 0 0 0 3px ink, inset 0 0 0 4px rgba(244,245,241,.26)`; disabled `#3A4150`; optional 24 pt icon.
  Identical to Home's Start focus → `NotebookPrimaryButtonStyle` in `App/Notebook`.
- Secondary `.secondary`: 50 pt, transparent, pen `#34498A`, Alegreya Sans 500 16 pt ("Not now", "Use WHOOP instead",
  "Open Health"). Same as Home.
- Alt link `.alt`: min 44 pt, pen, 500 16 pt, trailing `i-chevron` 15 pt ("Use Apple Watch at night instead ›",
  "Restore purchases" uses `.alt.inlink` inside the body).
- Done mark `.done`: Alegreya Sans SC 500 12.5 pt pen + `i-check` 20 pt ("Access requested") — replaces the button that
  caused it; "No toasts, no green".
- Status message `.msg` (role=status): small-caps bold title + 14 pt ink-2 sentence ("No purchases found" / "This Apple Account
  has no Longroad trial or unlock to restore.").
- Current: `OnboardingContent.actionBar` (`safeAreaInset` + `.bar`, `.glassProminent`/`.glass`/`.borderless`,
  `ActionButtonLabel` with spinner). Replace; the busy spinner becomes the label change ("Opening WHOOP…") + disabled ink.

### 3.5 Page turn
Continue: next leaf slides in from the right over the old one (`translateX(104%) → 0`, .46 s `cubic-bezier(.22,.9,.24,1)`, left
edge shadow `-22px 0 30px -26px rgba(27,31,39,.6)`); Back: current leaf slides away to the right revealing the previous one.
Off with Reduce Motion (current already gates `.animation` on `accessibilityReduceMotion`). Each page starts scrolled to top
(current `.id(model.step)`; extend to `tourPage`).

---

## 4. Pages in detail

Notation: **[key]** = current catalog key; **new:** = proposed key (section 7 has the full table). Icons: `i-*` = 32-grid
icons, `x-*` = extras. Example data in the mock (names, times, dates, birth year, price, region) is not copy.

### Page 1 — Slope (`.tour` / `.slope`)
- Scene (`.scene`, 280 pt tall, margin 14/−6/18/16, `aria-label="Example scene: a figure walking up a gentle hillside"`):
  strip of masking tape (`.tape` 112 × 28, rotated −2.5°, `rgba(212,183,136,.62)` multiply, torn edges), caption
  **"Example"** (Alegreya Sans SC 500 13.5, ink-2) + mono "placeholder · art to come" (mock-only, drop), dashed inner frame (mock
  placeholder, drop). Pencil note (Reenie Beanie 22 pt, pen, ≤ 2 per screen) **"gentle today"** + `x-arrow-slope` (pencil
  arrow in the scene's 358 × 288 space, from (114,150) to (138,186)).
  App: keep `SceneView(parameters: SceneSamples.parameters(slope:position:weather:posture:), context: .widget(...))` (current uses
  `.systemMedium` 364 × 170; the mock frame is ~318 × 280 → `.systemSmall` 170 × 170 or a cropped `.appScreen` is closer;
  choose in plan; `Sources/SceneRendering` unchanged). Overlay tape + "Example" + pencil note/arrow anchored by fractions.
  Arrow/note positions depend on the art and must be re-tuned when the painted art lands (D-UI-3).
  **Sample mismatch:** `TourPage.slope.sampleSlope == .steep` (test-locked) vs mock "gentle today" → see finding 4.
- Title: **"The slope is today’s resistance"** — [onboarding.tour.slope.title] en "The Slope Is Today's Effort" (O9), zh 坡度是今天的阻力 (keep).
- Lead: **"Each morning Longroad reads last night and sets the slope. A gentle hill is an easier day; a steep one asks more of you."**
  — [onboarding.tour.slope.body] (current adds "Your figure moves along the path as you move through the day."; zh to rewrite).
- Tier scale `.tiers` (4 columns, `aria-label="The four slopes"`): `x-tier-flat` **Flat / Go**, `x-tier-gentle` **Gentle / Steady**,
  `x-tier-uphill` **Uphill / Care**, `x-tier-steep` **Steep / Recover**; glyph 36 × 22 ink-3 (current ink), name 14 pt 500,
  hint 12.5 pt; current tier gets pencil ring `x-ring` (pen) and hidden "(the example)". Same component and strings as Home's
  Slope sheet (field-notebook.html uses the identical array) → reuse the Home step's `TierScale` + keys; not in catalog yet.
- Foot: primary **Continue** [common.continue]. No back on page 1.
- IDs: `Onboarding.step("tour")`, `Onboarding.tourExample` (scene; excluded from contrast audit as placeholder art),
  `Onboarding.primaryButton`.

### Page 2 — Sky (`.tour` / `.weather`)
- Scene: as page 1 plus `i-weather-cloudy` drawn in the sky (opacity .62, translate(274 30) scale 1.9 — placeholder only; real art
  draws weather), pencil note **"next 1–3 hours"** + `x-arrow-sky` ((220,98) → (279,72)). `aria-label="Example scene: clouds over the hillside"`.
  **Sample mismatch:** `TourPage.weather.sampleWeather == .rain` vs mock cloudy. **Digits:** see finding 2.
- Title: **"The sky is the next 1–3 hours"** — [onboarding.tour.weather.title] en "The Sky Is the Next Few Hours" (recommend
  "The sky is the next few hours" unless the no-digit rule is revised).
- Lead: **"A forecast for your mind, not the weather: when focus comes easily, and when a dip is on the way."** —
  [onboarding.tour.weather.body] (current longer, mentions rain = go walk).
- Cells `.tiers.three`: `i-weather-clear` **Clear / focus now**, `i-weather-cloudy` **Cloudy / a dip ahead**, `i-weather-rain`
  **Rain / take a walk** (icon 26 pt ink; name 14/500; hint 12.5). new keys.
- Foot: Continue. Back.

### Page 3 — Focus (`.tour` / `.focus`) — copy must change (O1)
- Mock scene: pencil note **"tap the hillside"** + `x-arrow-hill`, `aria-label="Example scene: a pencil arrow points at the
  hillside, the place to tap"` — obsolete. `x-arrow-hill` is not produced by any script (`strokes.py` has `arrow-tap`).
  Recommend: no arrow; at most a note on the reading figure (sample posture `.reading`).
- Mock title **"Tap to focus, then take a walk"** / lead **"Tap the hillside to start a reading session. When a stretch is done,
  Longroad reminds you to stand up and walk for a bit."** — both wrong after O1. Proposal for Roger:
  title "Start focus, then take a walk"; lead "Tap Start focus to begin a reading session. When a stretch is done, Longroad
  reminds you to stand up and walk for a bit." (button picks workout vs reading automatically; whether to say so is a copy call).
  Keys [onboarding.tour.focus.title] ("Tap to Focus, Then Take a Walk"), [onboarding.tour.focus.body].
- Cells `.tiers.two` (3 columns, chevron in the middle): `i-focus` **Read / seated**, `i-chevron` (then, `aria-hidden`),
  `i-walk` **Walk / a few minutes**. new keys. Words only (O2 ok).
- Fine: **"Stretch lengths vary a little between sessions, so Longroad can learn which rhythm suits you. You can turn this off in
  Settings."** — [onboarding.tour.focus.experiment] (R-P6-21 transparency line; required by `OnboardingCatalogTests.tourPagesExist`).
- Foot: Continue.

### Page 4 — Night data (`.whoop`) — four states

Header label **Night data**. Content container ID `Onboarding.step("whoop")`; WHOOP-path block ID `Onboarding.whoopConnect`;
Apple-Watch block ID `Onboarding.appleWatchExplainer` (tests assert the first is absent on the Apple Watch path). No "Not now" (R-P6-34).

**4a. Default (WHOOP path, not connected)** — `nightPath == .whoop`, `!connection.isConnected`
- Title **"Where your night data comes from"** — [onboarding.night.title] ("Where Your Night Data Comes From").
- Lead **"Longroad draws each morning’s hillside from last night’s sleep and overnight readings."** — [onboarding.night.lead]
  (current adds "Connect WHOOP, or use an Apple Watch you wear to sleep.").
- Ruled rows with margin icons (entry rows: small-caps label, sentence):
  - `i-band` label **WHOOP** (lower-cased in the SC face, `.lab.nm`) — **"Overnight HRV, sleeping heart rate and sleep."** new
  - `i-watch` label **Apple Watch** — **"The same, from a watch you wear to sleep."** new
- Fine: **"You sign in on WHOOP’s own page. You can switch sources later in Settings."** new (true for both connect methods —
  `ASWebAuthenticationSession` opens WHOOP's page).
- Foot: primary **"Sign in with WHOOP"** (mock icon `band`; O7 → ink, recommend no icon) [onboarding.whoop.oneTap]; busy
  **"Opening WHOOP…"** disabled (new; `connection.isWorking`); alt link **"Use Apple Watch at night instead ›"**
  [onboarding.night.useAppleWatch] ("Use Apple Watch Instead"), ID `Onboarding.useAppleWatchButton`.
  Primary ID: `Onboarding.oneTapButton` (oneTap) / `Onboarding.connectButton` (developer form, "Connect WHOOP"
  [onboarding.whoop.connect]; "Reconnect WHOOP" [onboarding.whoop.reconnect] when `state == .needsReauthorization`).
- **Not mocked, must design:** developer-credentials form (`showsCredentialForm`): hint [onboarding.whoop.credentialsHint], fields
  [onboarding.whoop.clientID] / [onboarding.whoop.clientSecret] (IDs `credentialClientID`, `credentialSecret`; Secret without
  `textContentType`), "Change credentials" [onboarding.whoop.editCredentials] (ID `editCredentialsButton`), Cancel
  [common.cancel], redirect note [onboarding.whoop.redirect %@] (selectable), primary disabled until
  `canSubmitCredentials`. Failure line (`connection.outcome`, `WhoopConnectOutcome+Copy.messageKey`):
  [onboarding.whoop.outcome.cancelled|rejected %lld|credentialsNotSaved|failed] → `.msg` block.

**4b. Connected** — `connection.isConnected` (mock after Sign in)
- Same title and lead.
- Rows: `i-check` (pen, `.row.ok`, label pen) **WHOOP** stamp **"connected 10:02 AM"** — **"Your nights will come from WHOOP."**;
  `i-watch` **Apple Watch** — **"Still counts your day: steps, workouts and daytime heart rate."** (new ×3; time not available → "connected").
  Replaces [onboarding.whoop.connected] "Connected to WHOOP" in onboarding (key stays for Settings).
- Fine: **"You can switch to Apple Watch later in Settings."** new.
- Foot: primary **Continue** (`.continueWithWhoop`, ID `primaryButton`). Mock shows no "Use Apple Watch instead" here
  (model still allows it; view choice).

**4c. Apple Watch** — `nightPath == .appleWatch` (same page number)
- Title **"Using Apple Watch at night"** — [onboarding.night.appleWatch.title] (today a subheading under night.title; becomes the page title; no lead).
- One-line ruled rows:
  - `i-watch` **"Wear your Apple Watch to sleep. Longroad reads your sleep and overnight readings from it."** — [onboarding.night.appleWatch.wear] (same text)
  - `i-moon` **"Turn on the Sleep Focus at bedtime so the watch can also record wrist temperature."** — [onboarding.night.appleWatch.sleepFocus] ("your watch" → "the watch")
  - `i-info` **"A night without the watch counts as missing. Daytime parts, like your activity, keep working."** — [onboarding.night.appleWatch.missing] (drops ", just as it would with any device")
- Fine: **"You can switch to WHOOP later in Settings."** — [onboarding.night.appleWatch.footer] (same).
- Foot: primary **Continue** (`.continueWithAppleWatch` writes `nightSource = .appleWatch`), secondary **"Use WHOOP instead"**
  [onboarding.night.useWhoop] ("Use WHOOP Instead"), ID `useWhoopButton`.
- Current icons: SF `applewatch`, `bed.double`, `moon.zzz` via `PointLabel` → `i-watch`, `i-moon`, `i-info`.

### Page 5 — Apple Health (`.health`)
- Title **"Read from Apple Health"** [onboarding.health.title] (same). Lead **"Longroad reads a few kinds of data from the Health
  app to draw your hillside."** [onboarding.health.lead] (same).
- H3 **"What Longroad reads"** [onboarding.health.reasons.title] ("What Longroad Reads").
- One-line ruled rows (order per mock):
  - `i-heart` **"Heart rate, resting heart rate, and blood pressure"** [onboarding.health.reason.heart] (same)
  - `i-walk` **"Steps, walking speed, and time standing"** [onboarding.health.reason.movement] (same)
  - `i-run` **"Workouts and cardio fitness"** [onboarding.health.reason.workouts] (same)
  - `i-moon` **"Sleep"** [onboarding.health.reason.sleep] (same)
  - `i-watch` (only when night source is Apple Watch; current `environment.nightSource == .appleWatch`) mock **"Overnight HRV,
    breathing rate, blood oxygen, and wrist temperature"** vs [onboarding.health.reason.appleWatchNights] "Overnight heart rate
    variability, breathing rate, blood oxygen, wrist temperature, and active energy from Apple Watch". Mock drops **active energy**,
    which is really read (T33b) and requested → recommend keep it (accuracy over brevity). Mock puts this row before Profile.
  - `i-person` **"Birth date and sex, plus wheelchair use and cycle tracking if you’ve added them"** [onboarding.health.reason.profile] (same)
- Margin note (`.rows.note`, no rules): `i-phone` label **"Calculated on this iPhone"** — **"No account and no server. Your data
  stays here."** (new ×2; replaces [onboarding.health.onDevice] "Everything is worked out on this iPhone, and your data stays here."
  in onboarding; the old key stays while Settings' `HealthAccessView` uses it).
- Foot before request: primary **"Allow access"** [onboarding.health.allow] ("Allow Access"), ID `Onboarding.healthAllowButton`;
  secondary **"Not now"** [common.notNow], ID `Onboarding.notNowButton`; fine **"You can change this anytime in Settings."**
  [onboarding.laterInSettings].
- After request (`requested != false`): primary **Continue** (ID `primaryButton`) + done mark `i-check` **"Access requested"**
  [onboarding.health.requested] ("Access Requested"); same fine.
- Not mocked: loading (`!hasLoaded`, today `ProgressView`; button absent until loaded), unsupported device
  [onboarding.health.unsupported] "Health data isn't available on this device." (today warning triangle) → `.msg` style, primary Continue.
- Current: `HealthAccessView` (shared with `App/Settings/HealthSettingsSection.swift`) puts the button in content.

### Page 6 — About you (`.profile`)
- Title **"About you"** [onboarding.profile.title] ("About You"). Lead **"Sex and birth year come from the Health app and are only
  shown here."** [onboarding.profile.lead] (same).
- Field rows (entry rows: label + stamp, value under it):
  - `i-person` **Sex** stamp **"from Health"** value "Male" (Alegreya 500 17.5) — [settings.profile.sex] + [settings.profile.sex.male|female]
  - `i-calendar` **Birth year** stamp **"from Health"** value "1985" in Reddit Mono Light 20 — [settings.profile.birthYear] ("Birth Year"); `Text(year, format: .number.grouping(.never))`
  - `i-globe` **Region** stamp **"life tables & holidays"** value in pen 500 + `i-chevron`; whole row is a button
    (`aria-haspopup=dialog`, label **"Region, <value>. Change"**) — [settings.region.title]; value [settings.region.matchDevice %@]
    ("Match This iPhone (%@)" → "Match this iPhone (%@)"), [settings.region.matchDeviceWorld], [settings.region.world]
    ("World Average" → "World average"), other regions `Locale.localizedString(forRegionCode:)`.
  - Three-state facts via `ProfileFactsDisplay` (AppPresentation): not mocked — "Not read yet" [settings.profile.notRead],
    "Not set in Health" [settings.profile.missing], cycle row [settings.profile.cycle] + modeled/notModeled when `showsCycle`,
    link "Add details in Health" [settings.profile.openHealth] when `facts.needsHealthDetails`. Must be carried over.
- Fine: **"To change sex or birth year, edit your details in Health. Region sets the life table and public holidays."** new.
- Foot: Continue.
- Region sheet (half height, system sheet `.presentationDetents([.medium])`, sheet colour `--sheet #FAFAF7` + grid, margin rule at .5):
  grabber `x-grabber`, margin `i-globe`, label **Region** stamp **"life tables & holidays"**, close `i-close` (label "Close"
  [common.close]); radio list rows 50 pt: **"Match this iPhone (United States)"** (resolved region in ink-2), **China, Japan, United
  Kingdom, United States, World average**; checked row weight 500 + pen `i-check`; fine **"Used for the life table and public
  holidays."** [settings.region.footer] (same). Opening focuses the checked option; closing returns focus to the row.
  Region list source: `LifeTable.bundledRegions` + `LifeTable.fallbackRegion` ("WORLD"), `ProfileSettingsModel.deviceDefaultRegion(locale:)`.
- Current: `OnboardingProfileStep` embeds `ProfileFactsView` (`LabeledContent`) and `RegionPicker` (menu `Picker`), both shared
  with `App/Settings/ProfileSettingsPage.swift`; IDs `Settings.profileFacts`, `Settings.regionPicker` (keep on the new rows/sheet).
  Model `ProfileSettingsModel(settings:health:)` writes region through `updateProfileSettings` on each change.

### Page 7 — Duplicate steps (`.whoopWrites`, only if WHOOP writes steps)
- Title **"Turn off duplicate steps"** [onboarding.whoopWrites.title] ("Avoid Double-Counted Steps").
- Lead **"WHOOP is writing steps to Health. Longroad counts steps only from Apple Watch and iPhone, but the Health app’s total may
  count some twice."** new `onboarding.whoopWrites.lead` (today the page shows [settings.health.whoopStepWrites], which keeps the extra
  "You can turn off Steps and Workouts…" sentence and stays for Settings).
- H3 **"Which steps Longroad counts"**; counted list (`.contrib`, Home Body-age "What moves it" list): **Apple Watch — counted**,
  **iPhone — counted** (verdict SC 12 pt pen), **WHOOP** + small "also writes workouts" — **not counted** (ink-3). new keys.
- H3 **"To turn it off"**; numbered how-to (pen Reddit Mono numerals): **1 "In Health, tap your picture, then Apps."**
  **2 "Choose WHOOP."** **3 "Turn off Steps and Workouts."** new keys.
- No icons on this page; the current orange `exclamationmark.triangle` (`WhoopStepWriteNotice`) goes.
- Foot: primary **Continue**, secondary **"Open Health"** → `AppCoreConstants.Links.health` (new key under
  `onboarding.whoopWrites.*`; don't reuse `scene.link.health`, its only user `App/Screens/BottomLinks.swift` may disappear with Home).

### Page 8 — Notifications (`.notifications`)
- Title **"Notifications"** [onboarding.notifications.title] (same). Lead **"Longroad sends only three kinds."**
  [onboarding.notifications.lead] ("Longroad sends only a few kinds of notifications.").
- Entry rows (label, mono stamp, sentence):
  - `i-pulse` **Strain alerts** · *rare, any time* — **"When your nights point to unusual strain."**
  - `i-calendar` **Weekly summary** · *Sun 8:00 PM* — **"A short look back at your week."** Stamp must be formatted from
    `AppCoreConstants.Notification.Weekly.deliveryWeekday` (1 = Sunday) and `.deliveryHour` (20), not literal text.
  - `i-walk` **Stand up** · *during focus* — **"A nudge to get up and walk, marked Time Sensitive."**
  Replace [onboarding.notifications.strain|weekly|focus] (only used by `NotificationsStep.swift` → remove) with 8 new keys.
- Foot: primary **"Allow notifications"** [onboarding.notifications.allow] ("Allow Notifications"), ID `primaryButton`;
  secondary **"Not now"**, ID `notNowButton`; fine [onboarding.laterInSettings].
- Current SF symbols `bolt.heart`, `calendar`, `figure.stand` → `i-pulse`, `i-calendar`, `i-walk`.

### Page 9 — Free trial (`.trial`, only if not admitted)
- Title **"Try Longroad free"** [onboarding.trial.title] ("Try Longroad Free"). Lead **"Try every feature first, then unlock once to
  keep it going."** — [paywall.subtitle.trial] is "Try every feature free first, …" (shared with paywall; decide wording once).
- Terms ledger (`.ledger`, `aria-label="Free trial terms"`): row = margin icon, key (Alegreya 500 16.5), dotted leader
  (1.5 pt dotted `rgba(82,91,108,.55)`), value (Reddit Mono Light 20, unit 11 pt), sub-line 14 pt ink-2:
  - `i-calendar` **Free trial** ··· **14** *days* — **"Starts when you tap Start free trial."** (`PaywallOffer.trialDays`)
  - `i-pause` **After 14 days** (no value) — **"Nightly sync, daily analysis, hillside and widget updates, alerts, and new focus
    sessions stop. Your data stays on this iPhone to export or delete."**
  - `i-tag` **Unlock once** ··· **$8.99** — **"A one-time purchase, not a subscription."** (`offer.unlock.displayPrice`, never hard-coded)
  - `i-card` **Payment info** ··· **none** — **"Nothing to enter now, and no automatic charge."**
  All four 3.1.1 disclosures present (length + start, what stops, price one-time, no payment info / no auto charge) = same set as
  `TrialTermsView` ([paywall.terms.title|length %lld|afterTrial|price %@|noCharge]). Keep ID `Paywall.terms` on the ledger and
  `Paywall.price` on the price value.
- Alt link **"Restore purchases"** [paywall.action.restore] ("Restore Purchases"), ID `Paywall.restoreButton`; result inline
  `.msg` **"No purchases found"** / **"This Apple Account has no Longroad trial or unlock to restore."** =
  [paywall.failure.restoreFoundNothing.title|message] (today an `.alert`; inline works because `PaywallModel` clears `failure`
  at the start of each action). Other failures (`storeUnavailable`, `purchaseUnverified`, `purchaseFailed`) same block.
- Foot: primary **"Start free trial"** [paywall.action.startTrial] ("Start Free Trial"), ID `Paywall.trialButton`; secondary
  **"Not now"** ID `Onboarding.notNowButton`.
- Started state (mock only): `i-check` **Free until** ··· **Oct 23** — **"Started today at 10:05 AM. Nothing will be charged."** +
  Continue — not reachable (finding 4).
- Not mocked, must design: unlock path when trial used (`primaryAction == .unlock`: [paywall.title] "Unlock Longroad",
  [paywall.subtitle.unlock], [paywall.unlockOnce %@], primary [paywall.action.unlockFor %@], ID `Paywall.unlockButton`); loading
  [paywall.loading]; unavailable [paywall.unavailable] + retry [common.retry] (ID `Paywall.retryButton`); Ask to Buy
  [paywall.awaitingApproval]; done [paywall.done]. The mock drops `IncludedFeatureList` ("What's Included") from this page —
  the "After 14 days" row carries the same list; recommend drop it here (it stays on the paywall sheet).
- Current: `TrialStep` + `OfferDetails` + `TrialTermsView` (GroupBox, SF `calendar`, `pause.circle`, `tag`, `creditcard`) +
  `IncludedFeatureList`; shared with `App/Paywall/PaywallContent.swift`. The paywall mock (`unlock-settings-methods.html`) uses a
  different `dl.facts` layout, so the ledger is onboarding-only unless the plan unifies them.

### Page 10 — First weeks (`.finale`)
- Title **"The first weeks are a sketch"** [onboarding.finale.title] ("The First Weeks Are a Sketch").
- Lead **"Longroad needs a few weeks to learn your normal. Until then the figure is an unfinished sketch: an honest “not yet,” not
  an error."** [onboarding.finale.lead] (same meaning, punctuation differs).
- Road timeline `.road` (dashed 1.5 pt ink-3 line in the margin at x = 29.25, 2.5/3.5 dash; 11 pt dots, first dot filled pen):
  1. (now) **Tomorrow morning** · *Fri, Oct 10* (tomorrow's date, formatted) — **"Your first hillside arrives."** + pencil note
     (Reenie Beanie, rotated −4°) **"see you then"**. Keys [onboarding.finale.tomorrow.title|body]; body must keep "data" (finding 2).
  2. **The first few weeks** · *first 28 nights* — **"The figure stays a sketch while Longroad calibrates. Its place on the path
     follows your steps from day one."** [onboarding.finale.weeks.title|body] (body same). Stamp is inaccurate: the sketch figure
     is the body-age calibration (≥ 21 scored nights, ≥ 4 SRI weeks, VO2/gait gates, up to 8+ weeks; ui-scene-elements.md
     line 2527), not 28 nights. Recommend stamp "first few weeks" or none.
  3. **After about a month** · *after 28 nights* — **"The slope follows your own normal."** [onboarding.finale.month.title|body]
     (body today "The slope is drawn against your own normal."). 28 = scored nights before the SWC band activates (correct if
     read as scored nights).
  4. **The months after** · *with enough data* — mock **"Tap the figure to see its age line. Slower changes come into view after
     that."** — conflicts O4/O10. Proposal: "Body age starts as an early estimate and firms up as data builds. Slower changes come
     into view after that." [onboarding.finale.later.title|body] ("Over the Following Months" / "Once there's enough data, tapping
     the figure shows its age line…").
  Phase-6 rule "no day counts or thresholds here" (FinaleStep doc) is relaxed by D-UI-8; `onboarding.finale.*` is not a no-digit
  area, so stamps with 28 pass the tests.
- Margin note `i-info` **"Wellness reference"** — **"Not a medical device. Talk with your doctor about medical decisions."**
  Label new; sentence must stay `MethodsContent.disclaimer` (catalog wellness list forbids "medical"; finding 2). Today:
  `Disclaimer()` (`App/Methods/Disclaimer.swift`, SF `info.circle`), shared with Methods/About/Privacy.
- Foot: primary **"Get started"** [onboarding.finale.getStarted] ("Get Started"), ID `primaryButton`; `finish()` once.

---

## 5. Components for `App/Notebook/`

Shared with Home (built in step 1/2, reused here): page paper + grid + margin rule; header row (margin icon button, SC label,
mono stamp); entry row (label + stamp + sentence + margin icon, `.ok` pen variant, brand-name lower-case in SC); ruled one-line
row; margin note (row without rules); tally marks; tier scale + pencil ring; counted list (`.contrib`); tape strip; pencil note
text style (Reenie Beanie); half-height sheet chrome (grabber, margin icon, label/stamp, close); radio option row with pen check;
primary / secondary button styles; fine print and h3 text styles; status `.msg` block.

Onboarding-specific (new in step 4):
- `OnboardingPage` frame: header (Back + label + page stamp + tally) / scroll body / fixed foot; page-turn transition; title focus.
- Tour cells (`.tiers.three` weather, `.tiers.two` read → walk with chevron).
- Field row (label + source stamp + printed value; tappable variant pen + chevron opening a sheet).
- Terms ledger row (key, dotted leader, mono value with unit, sub-line).
- Road timeline (dashed margin road, dots, now dot in pen, pencil note).
- Numbered how-to list (pen mono numerals).
- Alt link (pen, trailing chevron) and done mark (SC pen + check).
- Credentials field rows (not mocked).

Tokens used (light, from `:root`): desk `#E3E6E1`, paper `#F4F5F1`, sheet `#FAFAF7`, ink `#262C38`, ink-2 `#525B6C`, ink-3
`#646C7E`, pen `#34498A`, rule `#CDD3DD`, grid `rgba(111,127,166,.085)`, margin `#E2B396`, fog `#E7EAEE`, tape
`rgba(212,183,136,.62)`, wash-clear `#F2D6BE`, wash-cloud `#C9CFE6`, wash-rain `#8C9AC0`, hatch `rgba(111,127,166,.42)`,
coral `#E8735C` (art only). Fonts: Alegreya Sans 400/500/700 + italic 400, Alegreya Sans SC 500/700, Reddit Mono 300/400/500,
Reenie Beanie 400. Onboarding has no dark mock; use the night-page dark tokens. zh-Hans: Reenie Beanie and the SC face have no
CJK glyphs → pencil notes and labels fall back to the system font (decide: show zh notes in a system face, or hide notes in zh).

---

## 6. Icons

Pen model and generator: `docs/specs/ui-mocks/src/onboarding/strokes.py` = Home's `strokes.py` lines 1–271 (identical) + an
onboarding section (lines 273–425: `ONB` icons, `ONBX` pencil arrows). Run: `python3 strokes.py nb-paths.json onb-paths.json`
(writes both JSONs), then `python3 build_onb.py <out.html>` (sprite + "New icons" + "How this extends" into `template.html`).
`iconprev.py <out.html>` = preview grid of both sets at 96 and 24 px. `nb-paths.json` is byte-identical to `src/home/nb-paths.json`.

| Name (sprite id) | Source JSON | Used on page | Replaces (SF Symbol today) |
|---|---|---|---|
| `back` | onb | header 2–10 | toolbar text button "Back" |
| `band` | onb | 4 (WHOOP row; mock also on the button) | `person.badge.key` (one-tap button) |
| `watch` | onb | 4, 5 | `applewatch` |
| `heart` | onb | 5 | `heart` |
| `walk` | onb | 3 (Walk cell), 5, 8 | `figure.walk`, `figure.stand` |
| `run` | onb | 5 | `figure.run` |
| `moon` | onb | 4c, 5 | `bed.double` |
| `person` | onb | 5, 6 | `person.text.rectangle` |
| `phone` | onb | 5 (on this iPhone) | — (footnote) |
| `globe` | onb | 6, region sheet | — (menu picker) |
| `calendar` | onb | 6 (birth year), 8, 9 | `calendar` |
| `pulse` | onb | 8 | `bolt.heart` |
| `check` | onb | 4b, 5 done, region sheet, 9 started | `checkmark.circle` |
| `tag` | onb | 9 | `tag` |
| `pause` | onb | 9 | `pause.circle` |
| `card` | onb | 9 | `creditcard` |
| `weather-clear/-cloudy/-rain` | nb | 2 | — |
| `focus` (open book) | nb | 3 | — |
| `info` | nb | 4c, 10 | `moon.zzz`, `info.circle` |
| `close`, `chevron` | nb | sheet; alt links, row chevrons, "then" | — |
| `x-grabber` | nb extra | sheet | — |
| `x-tier-flat/-gentle/-uphill/-steep`, `x-ring` | nb extra | 1 | — |
| `x-hill`, `x-walker` | nb extra | placeholder scene only | not shipped (SceneView draws art) |
| `x-arrow-slope`, `x-arrow-sky` | onb extra | 1, 2 pencil arrows | — |
| `x-arrow-tap` (script) / `x-arrow-hill` (HTML only) | onb extra / none | 3 | obsolete after O1 |

The store mock re-uses `calendar`, `pause`, `card`, `check` ("First launch") — export once. Tally marks, road dots and dotted
leaders are drawn shapes, not icons. `exclamationmark.triangle` (step-writes, unsupported Health) has no Notebook replacement
(none needed per mock).

---

## 7. String keys

### 7.1 Current `onboarding.*` keys and their fate (en today → mock / proposal)

| Key | en today | Fate in step 4 |
|---|---|---|
| `onboarding.back` | Back | keep (a11y label of `i-back`) |
| `onboarding.progress %lld %lld` | Step %1$lld of %2$lld | **remove**; new `onboarding.page %lld` "page %lld" / 第 %lld 页 |
| `onboarding.tour.example` | Example | keep (test-required) |
| `onboarding.tour.slope.title` | The Slope Is Today's Effort | value → "The slope is today’s resistance" (O9) |
| `onboarding.tour.slope.body` | Each morning, Longroad looks at last night… | value → mock lead; zh rewrite |
| `onboarding.tour.weather.title` | The Sky Is the Next Few Hours | value → "The sky is the next few hours" (or 1–3 if rule changes) |
| `onboarding.tour.weather.body` | Clear skies mean a good window… | value → mock lead |
| `onboarding.tour.focus.title` | Tap to Focus, Then Take a Walk | value → new copy (O1), owner to approve |
| `onboarding.tour.focus.body` | Tap the hillside to start a reading session… | value → new copy (O1) |
| `onboarding.tour.focus.experiment` | The length of reading and walking stretches varies… | value → mock fine text |
| `onboarding.night.title` | Where Your Night Data Comes From | sentence case |
| `onboarding.night.lead` | …Connect WHOOP, or use an Apple Watch you wear to sleep. | shorten to mock |
| `onboarding.night.useAppleWatch` | Use Apple Watch Instead | → "Use Apple Watch at night instead" |
| `onboarding.night.useWhoop` | Use WHOOP Instead | → "Use WHOOP instead" |
| `onboarding.night.appleWatch.title` | Using Apple Watch at Night | → "Using Apple Watch at night" (page title) |
| `onboarding.night.appleWatch.wear` | (same as mock) | keep |
| `onboarding.night.appleWatch.sleepFocus` | …so your watch can also… | "the watch" |
| `onboarding.night.appleWatch.missing` | …counts as missing, just as it would with any device… | shorten |
| `onboarding.night.appleWatch.footer` | You can switch to WHOOP later in Settings. | keep |
| `onboarding.whoop.oneTap` | Sign in with WHOOP | keep |
| `onboarding.whoop.connect` / `.reconnect` | Connect WHOOP / Reconnect WHOOP | keep (foot primary on form path) |
| `onboarding.whoop.connected` | Connected to WHOOP | keep for Settings (`WhoopConnectView`, `WhoopConnectOutcome+Copy`); not used by onboarding page |
| `onboarding.whoop.clientID` / `.clientSecret` / `.credentialsHint` / `.editCredentials` / `.redirect %@` | … / Change Credentials | keep; "Change credentials" sentence case |
| `onboarding.whoop.outcome.cancelled|rejected %lld|credentialsNotSaved|failed` | … | keep |
| `onboarding.health.title` / `.lead` / `.unsupported` | (same) | keep |
| `onboarding.health.reasons.title` | What Longroad Reads | sentence case |
| `onboarding.health.reason.heart|movement|workouts|sleep|profile` | (same as mock) | keep |
| `onboarding.health.reason.appleWatchNights` | …wrist temperature, and active energy from Apple Watch | keep (mock drops active energy — recommend not) |
| `onboarding.health.onDevice` | Everything is worked out on this iPhone… | keep while Settings' `HealthAccessView` uses it; onboarding uses new note keys |
| `onboarding.health.allow` | Allow Access | → "Allow access" |
| `onboarding.health.requested` | Access Requested | → "Access requested" |
| `onboarding.laterInSettings` | You can change this anytime in Settings. | keep |
| `onboarding.profile.title` | About You | → "About you" |
| `onboarding.profile.lead` | (same) | keep |
| `onboarding.whoopWrites.title` | Avoid Double-Counted Steps | → "Turn off duplicate steps" |
| `onboarding.notifications.title` | Notifications | keep |
| `onboarding.notifications.lead` | Longroad sends only a few kinds of notifications. | → "Longroad sends only three kinds." |
| `onboarding.notifications.strain|weekly|focus` | Strain alerts, which are rare… / A short summary every Sunday evening / Reminders to stand up… | **remove** (only `NotificationsStep`), replaced by 7.2 |
| `onboarding.notifications.allow` | Allow Notifications | → "Allow notifications" |
| `onboarding.trial.title` | Try Longroad Free | → "Try Longroad free" |
| `onboarding.finale.title|lead` | The First Weeks Are a Sketch / … | sentence case / punctuation |
| `onboarding.finale.tomorrow.title|body` | Tomorrow Morning / Your first hillside arrives after tomorrow morning's data. | title case; body keep "data" |
| `onboarding.finale.weeks.title|body` | The First Few Weeks / (same) | title case |
| `onboarding.finale.month.title|body` | After About a Month / The slope is drawn against your own normal. | → "After about a month" / "The slope follows your own normal." |
| `onboarding.finale.later.title|body` | Over the Following Months / Once there's enough data, tapping the figure… | → "The months after" / new body (O4, O10) |
| `onboarding.finale.getStarted` | Get Started | → "Get started" |

Shared keys used by onboarding (global effect): `common.continue` (Continue), `common.notNow` (Not Now → Not now),
`common.cancel`, `common.close`, `common.retry`, `paywall.action.startTrial` (Start Free Trial → Start free trial),
`paywall.action.restore` (Restore Purchases → Restore purchases), `paywall.subtitle.trial|unlock`, `paywall.title`,
`paywall.unlockOnce %@`, `paywall.action.unlockFor %@`, `paywall.loading|unavailable|awaitingApproval|done`,
`paywall.failure.*`, `settings.profile.sex|birthYear|notRead|missing|cycle*|openHealth`, `settings.region.title|footer|matchDevice %@|matchDeviceWorld|world`.
Keys that become unused when onboarding stops using them but Settings/Paywall still do: `paywall.terms.*`, `paywall.included.*`,
`settings.health.whoopStepWrites` (stay until step 5).

### 7.2 New keys (proposed names; en = mock text unless noted)

- Header labels: `onboarding.tour.label` "The picture"; `onboarding.night.label` "Night data"; `onboarding.health.label`
  "Apple Health"; `onboarding.profile.label` "About you"; `onboarding.whoopWrites.label` "Duplicate steps";
  `onboarding.notifications.label` "Notifications" (or reuse title); `onboarding.trial.label` "Free trial"; `onboarding.finale.label` "First weeks".
- Page: `onboarding.page %lld`.
- Tour (no digits!): `onboarding.tour.slope.note` (pencil, "gentle today"/"steep today"), `onboarding.tour.weather.note`,
  `onboarding.tour.weather.clear|clearHint|cloudy|cloudyHint|rain|rainHint` (Clear/focus now, Cloudy/a dip ahead, Rain/take a walk),
  `onboarding.tour.focus.read|readHint|walk|walkHint` (Read/seated, Walk/a few minutes), `onboarding.tour.slopes` a11y "The four slopes";
  tier names/hints from the Home step's keys (Flat/Go, Gentle/Steady, Uphill/Care, Steep/Recover).
- Night: `onboarding.night.whoop.detail`, `onboarding.night.appleWatch.detail`, `onboarding.night.signInNote`,
  `onboarding.night.connected.stamp` "connected", `onboarding.night.connected.detail`, `onboarding.night.appleWatchDay.detail`,
  `onboarding.night.whoopFooter` "You can switch to Apple Watch later in Settings.", `onboarding.whoop.opening` "Opening WHOOP…".
  Brand labels "WHOOP"/"Apple Watch": `Text(verbatim:)` or keys under `onboarding.night.*` (WHOOP allowed there).
- Health: `onboarding.health.onDevice.label` "Calculated on this iPhone", `onboarding.health.onDevice.detail` "No account and no server. Your data stays here."
- Profile: `onboarding.profile.fromHealth` "from Health", `onboarding.profile.regionStamp` "life tables & holidays",
  `onboarding.profile.footer`, `onboarding.profile.regionRow %@` a11y "Region, %@. Change".
- Duplicate steps: `onboarding.whoopWrites.lead`, `.countedTitle`, `.iphone` "iPhone", `.whoopAlsoWorkouts` "also writes workouts",
  `.counted` "counted", `.notCounted` "not counted", `.howTitle` "To turn it off", `.how1|how2|how3`, `.openHealth` "Open Health".
- Notifications: `onboarding.notifications.strain.label|stamp|detail`, `.weekly.label|detail` (stamp formatted from constants),
  `.focus.label|stamp|detail` ("Stand up" / "during focus" / "A nudge to get up and walk, marked Time Sensitive.").
- Trial ledger: `onboarding.trial.length.label` "Free trial", `onboarding.trial.length.value %lld` "%lld days",
  `onboarding.trial.length.detail` "Starts when you tap Start free trial.", `onboarding.trial.after.label %lld` "After %lld days",
  `onboarding.trial.after.detail`, `onboarding.trial.unlock.label` "Unlock once", `onboarding.trial.unlock.detail`,
  `onboarding.trial.payment.label` "Payment info", `onboarding.trial.payment.value` "none", `onboarding.trial.payment.detail`,
  `onboarding.trial.terms` a11y "Free trial terms". (Or put them under `paywall.terms.*` if the paywall adopts the ledger.)
- Finale: `onboarding.finale.tomorrow.stamp` (date, formatted — no key needed), `onboarding.finale.weeks.stamp`,
  `onboarding.finale.month.stamp %lld` ("after %lld nights", value from the band activation constant if exposed, else literal),
  `onboarding.finale.later.stamp` "with enough data", `onboarding.finale.note` "see you then", `onboarding.finale.disclaimer.label`
  "Wellness reference".
All new keys go through `tools/strings.py add … --en … --zh …`; dead-key test forces removal in the same commit as the view.

---

## 8. Files

| File | Step-4 action |
|---|---|
| `App/Onboarding/OnboardingScreen.swift` | keep (composition), body unchanged |
| `App/Onboarding/OnboardingContent.swift` | rewrite: Notebook page frame, header, foot, page turn; drop `NavigationStack`, `.glass*`, `ChromeMetrics` |
| `App/Onboarding/OnboardingHeader.swift` | delete (title/lead become Notebook text styles) |
| `App/Onboarding/OnboardingProgressDots.swift` | delete (page stamp + tally) |
| `App/Onboarding/TourPageView.swift` | rewrite (taped example, tier scale / cells, pencil note) |
| `App/Onboarding/NightDataStep.swift` | rewrite (rows, three states) |
| `App/Onboarding/NotificationsStep.swift` | rewrite (entries) |
| `App/Onboarding/OnboardingProfileStep.swift` | rewrite (field rows + region sheet) |
| `App/Onboarding/WhoopStepWriteNotice.swift` | delete (onboarding-only); new duplicate-steps page |
| `App/Onboarding/TrialStep.swift` | rewrite (ledger, inline msg, foot) |
| `App/Onboarding/FinaleStep.swift` | rewrite (road timeline, margin note) |
| `App/Onboarding/WhoopConnectView.swift`, `DeveloperCredentialsForm.swift`, `OneTapConnectButton.swift`, `WhoopConnectOutcome+Copy.swift` | shared with `App/Settings/WhoopSettingsPage.swift`; restyle with Settings or split (onboarding stops embedding `WhoopConnectView`; the one-tap button becomes the foot primary) |
| `App/Onboarding/HealthAccessView.swift`, `HealthRationaleList.swift` | shared with `App/Settings/HealthSettingsSection.swift`; onboarding page builds its own rows; delete when Settings is redone |
| `App/Settings/ProfileFactsView.swift`, `App/Settings/RegionPicker.swift` | shared with `ProfileSettingsPage`; replace with Notebook field rows + region sheet used by both |
| `App/Paywall/OfferDetails.swift`, `TrialTermsView.swift`, `IncludedFeatureList.swift` | shared with `PaywallContent`; onboarding stops using them |
| `App/Chrome/PointLabel.swift` | used only by onboarding files + `HealthRationaleList` → delete when the last user goes |
| `App/Chrome/ActionButtonLabel.swift`, `FootnoteText.swift` | used by paywall/settings/methods → later steps |
| `App/Methods/Disclaimer.swift` | keep the content source (`MethodsContent.disclaimer`); finale renders it as a margin note |
| `App/Chrome/AccessibilityID.swift` | keep `Onboarding.*` values; if moved to `App/Notebook/`, update `project.yml` line 159 (UITests target compiles this file by path) |
| `Sources/AppPresentation/Onboarding/OnboardingModel.swift` | add `pageNumber` (pure) + test; nothing else |
| `Sources/AppPresentation/Onboarding/TourPage.swift` | unchanged unless Roger changes the samples (test line 336) |
| `Sources/AppCore/Settings/OnboardingStep.swift`, `OnboardingFlow.swift` | unchanged |

---

## 9. Tests to touch

- `UITests/OnboardingFlowTests.swift`: IDs stay (`primaryButton`, `notNowButton`, `healthAllowButton`, `connectButton`,
  `credentialClientID`, `useAppleWatchButton`, `useWhoopButton`, `appleWatchExplainer`, `whoopConnect`, `tourExample`,
  `Paywall.trialButton`, `Paywall.terms`, `Paywall.price`). `tapPrimary` waits for hittable+enabled — the foot primary must be
  hittable at default size. Trial terms-above-button assertion holds with a fixed foot below the scroll.
- `UITests/AccessibilityAuditTests.swift` `testOnboarding` (tour page only; `tourExample` excluded from contrast). Risks: fixed
  48 pt header clipping at large sizes (clipped-text audit), faint tally (keep it an image with a label), Reenie Beanie notes
  must scale (`Font.custom(_:size:relativeTo:)`).
- `UITests/Support/ScreenshotTour.swift` `onboardingStops` (8 steps via `-DVStep`): add tour pages 2–3 (`taps:` primary), Apple
  Watch state (`taps: useAppleWatchButton`), region sheet, connected state (`-DVWhoopConnect oneTap` + stub), restore message.
  `UITests/SmokeTests.swift`, `DeleteAllDataTests.swift` use `Onboarding.screen`/`step` only.
- `Tests/VitalsCoreTests/OnboardingCatalogTests.swift`: tour title/body/experiment/example keys must exist; WHOOP only under
  night/whoop/whoopWrites; finale tomorrow body contains "data"/"数据", no "score"/"打分".
- `Tests/VitalsCoreTests/UIStringCatalogTests.swift`: no digits in `onboarding.tour.*`; wellness list; dead keys; placeholders paired;
  no exclamation marks.
- `Tests/AppPresentationTests/OnboardingModelTests.swift`: add page-number test; tests at lines 272/291/336 lock auto-advance after
  trial and the tour samples.
- `Tests/AppCoreTests/OnboardingFlowTests.swift`: unchanged.

---

## 10. Questions to settle in the plan (with recommended defaults)

1. WHOOP developer-credentials form in Notebook style (no mock) — design it from field rows; primary "Connect WHOOP" in the foot.
2. Tour page 3 copy after O1 — "Start focus, then take a walk" + "Tap Start focus to begin…"; no arrow.
3. Sky title digits — keep "next few hours" (no rule change).
4. Tour samples vs mock — keep `TourPage` (steep / rain / reading) and adapt notes and ring.
5. Tally vs O8 — page stamp "page N", tally shows reached marks only.
6. Trial "started" state — drop; keep auto-advance to finale.
7. Finale stamps and row 4 — stamp row 2 "first few weeks", row 3 "after 28 nights", row 4 body on early estimate (O10).
8. "Connected 10:02 AM" — stamp "connected" without time.
9. `band` icon on the Sign in button — remove (O7 "no WHOOP logo"); keep in the margin row.
10. Health Apple-Watch row — keep "active energy".
11. Sentence case for all shared keys (`common.notNow`, `paywall.action.*`, `settings.profile.*`, `settings.region.*`) — yes, global.
12. Shared Settings/Paywall components — build Notebook versions in step 4, switch Settings/Paywall call sites and delete the old
    ones in step 5 (state this explicitly in the plan).
13. Pencil notes in zh-Hans — render in the system face (no CJK in Reenie Beanie).
