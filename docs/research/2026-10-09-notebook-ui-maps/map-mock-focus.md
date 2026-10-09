# Map: `focus-and-feeling.html` → current code (Field Notebook, D-UI-9)

Scope: mock `docs/specs/ui-mocks/focus-and-feeling.html` and its sources `docs/specs/ui-mocks/src/focus/`
(`template.html`, `build_focus.py`, `focus_marks.py`, `preview_marks.py`, `strokes.py`, `paths.json`, plus a stray `build.py`).
Read-only survey done on branch `claude/gifted-ride-wodtmy` (2026-10-09). Owner answers in `scratchpad/notebook/decisions.md` override the mock.

---

## 0. Source facts (verified)

| Fact | Detail |
|---|---|
| Built mock = template | `focus-and-feeling.html` script section is byte-identical to `src/focus/template.html` from `function ic(` onward; captions identical. The template is the source of truth for texts. |
| Marks regenerate exactly | Copying `strokes.py` + `focus_marks.py` to a scratch dir and running `python3 focus_marks.py out.json` reproduces `src/focus/paths.json` **byte-identically** (icons, figs, extra, hill). `python3 strokes.py base.json` reproduces `src/home/nb-paths.json` icons + extra identically. Seeded, deterministic → safe to move into `tools/notebook-icons/`. |
| `build_focus.py` paths are stale | It reads `ROOT/ui-dirs/notebook.html` and `ROOT/nb-notebook/nb-paths.json`; neither exists after the docs reorg (now `ui-mocks/field-notebook.html`, `ui-mocks/src/home/nb-paths.json`). It cannot run as-is. Only matters for re-building the mock HTML, not for icon export. |
| `src/focus/build.py` is a stray copy | Identical (md5 `776b967…`) to `home/`, `dark/`, `onboarding/` `build.py`: it builds the *home* page from `nb-paths.json` in CWD. Not part of the focus pipeline. Do not port. |
| `preview_marks.py` | Dev preview only: writes `marks.html` showing every fig (144×184 and 40×51), icon (128 and 26) and `ring-tall`. Not needed in the app pipeline (maybe keep as `tools/notebook-icons/preview.py`). |
| `strokes.py` copies differ | focus = store copy (`daea79…`, home + `if __name__` guard). home lacks the guard; dark and onboarding append their own additions (dark redefines `ICONS['check']`, adds `pending`, hill lines; onboarding adds `back`, `heart`, `walk`, `run`, …). One canonical `strokes.py` must be chosen (focus/store version = home + import guard is the clean base). |
| Icon-name collisions across mocks | `check`: **3 different drawings** (focus `focus_marks.py` seed 551; store = onboarding seed 331 ("re-inks … so one concept keeps one icon"); dark `strokes.py` seed 181). `walk` / `run`: focus (skeleton walker, seeds 500/520) ≠ onboarding versions. `bell`: focus = store (same). The single icon source in `tools/notebook-icons/` must pick one per name. Recommendation: `check` = store/onboarding version (store explicitly unified it); `walk`/`run` = focus versions (they are the same person as the rating figures) and onboarding should switch to them — owner/plan decision. |
| Scene props are mock-only | `x-rock`, `x-sitter`, `x-runner`, `hill` (85 pts) and the placeholder `.scene` drawing are stand-ins for the painting. In the app the painting stays `SceneView`/`SceneRendererRegistry` (handoff: do not touch `Sources/SceneRendering`). Do **not** port them. |

Mark inventory in `src/focus/paths.json` (all filled paths, graphite ink, no fills/shading):

| Group | Name | ViewBox | Paths / chars | Built from |
|---|---|---|---|---|
| figs | `rate-drag`, `rate-tired`, `rate-okay`, `rate-good`, `rate-full` | 0 0 36 46 | 10 paths each, ~13.1–13.3 k chars | `focus_marks.py` `POSES['drag'…'full']`, shared skeleton, `build_strip(RATING, 36, 46, 300)` (one shared scale) |
| figs | `pose-stand`, `pose-read` (12 paths, book + rock), `pose-walk` (= `okay` pose), `pose-run` (headband) | 0 0 36 46 | 10–12 paths | `build_strip([...], 36, 46, 420)` |
| icons | `walk`, `run` (figure on 32 grid, k = 1.12), `bell` (dome, lip, loop, clapper dot), `end` (rounded square), `check` | 0 0 32 32 | 1–10 paths | `S.SCALE[0] = 0.8` |
| extra | `ring-tall` (pencil ring stood up, 392° overshoot) | 0 0 60 92 | 1 path, 7.4 k | `arc(30, 46, 27.0, …, ry=42.5)` |
| extra | `rock`, `sitter`, `runner` | scene coords | — | placeholder only, not ported |

Also used by the focus mock but owned by the home set (`src/home/nb-paths.json`): icons `settings`, `weather-clear|cloudy|rain`, `body-age`, `todays-road`, `focus` (open book), `check-in` (pencil), `close`, `chevron`, `info`, `slope`; extras `grabber`, `ring`, `hill`, `walker`, `tier-*`.

---

## 1. Where decisions.md overrides the mock (focus area)

| # | Mock says | Owner decision (wins) | Consequence for implementation |
|---|---|---|---|
| 1 | p4 note: "Started with a double tap on the painting."; placeholder has `.scene-hit` button, aria "Painting. Tap to start reading focus"; intro "Start focus waits 1.5 s … tap again in that time to cancel" | **Only the Home "Start focus" button starts focus.** Type chosen by current state, like the widget button (recognised as exercising / HealthKit workout in progress → exercise, else reading). Remove single-tap-painting → reading and double-tap → exercise. In session the button turns into "End focus" in place. | Delete `.onTapGesture(count: 2)`, `.onTapGesture`, and the three `.accessibilityAction(named: "scene.action.*")` on `SceneScreenContent.sceneLayer`; delete `FigureHitArea` (also decision 4). Painting becomes inert (keeps `scene.canvas` id). Kind-by-state needs an API that today is only on the widget path (`FocusSessionService.start(kind: nil)`); `FocusPort.startFocus(_:)` takes a non-optional `FocusKind`, and `SceneScreenModel`'s pending start always commits `.reading`. See §7 (model/port gap). Whether the 1.5 s cancel fuse still applies (mock keeps it on the button) — confirm; recommended: keep it for reading only (it is the "walker heads for the rock" beat), exercise starts at once. |
| 2 | "Timers are shapes … This replaces the notebook's 'timer in Reddit Mono Light'" | Same: no timer digits; reading = ruled page fills with lines; walk break = road mark moves toward the book; progress only in words (Just started / Halfway through / Almost done). D-UI-9 sentence "计时用 Reddit Mono" is revised. | Mock already conforms. Note that "every timer fills as time passes … the shipped reading bar would count up instead of down": reading currently `countsDown: true` (`SessionProgress.countsDown`, `SceneFocusTimer.countsDown`, `FocusTimerBar`). View must draw fill = elapsed fraction for all stages (ignore `countsDown` in the new views; do not change AppCore). The only number left on the session entry is the walk length ("then walk 5 min") — confirm it is allowed under decision 2 (it is a plan, not progress). |
| 3 | Five figures on "the walk break, the end of a session, the check-in and the Live Activity" | Same: one set of five figures everywhere (end rating, segment rating, check-in, Live Activity); mock script figures now, painter assets later (swap assets only). | Mock's Live Activity walk state shows **no** segment-rating figures (only end state has `la-rate`), but shipped LA has `SegmentRatingButtonsView` (R-P6-11). Recommend keep segment buttons on LA walk break, drawn with the figures — mock omission, confirm. |
| 4 | Home body-age entry "Hidden for privacy / Tap to show / updates Mondays" visible under pending/home states | Hidden by default; remove "tap the figure for the age line" gesture. | Affects home mapper; in focus area only: session state hides slope + body-age entries (mock shows only weather + road under the session). |
| 9 | (no "effort" in this mock) | "resistance" replaces "effort" | Nothing in focus texts. |
| 10 | — | Body-age early estimate | Not in this mock. |
| 12 | Light only | Dark "Start focus" is outlined | `primary` button needs a dark variant (outline) — also applies to "End focus" and the pending fuse state (fuse colour = paper on ink in light; define for dark). |

---

## 2. Surface-by-surface map

Layout constants below are mock CSS px at 390-pt screen width; convert to points 1:1 and use Dynamic Type-relative fonts (`Font.custom(_:size:relativeTo:)`).

Shared page grammar (from base CSS): 60-pt margin column with apricot double rule (`--margin #E2B396`, two 1-px lines 4 pt apart at x = 59), entries start at x = 72, rules `--rule #CDD3DD`, graph grid 15 pt `--grid rgba(111,127,166,.085)`, paper `--paper #F4F5F1`, sheet `--sheet #FAFAF7`, ink `--ink #262C38`, ink-2 `#525B6C`, ink-3 `#646C7E`, pen `#34498A`.
Type: `--f-text` Alegreya Sans; `--f-sc` Alegreya Sans SC (labels, 12.5/500, tracking .08em); `--f-num` Reddit Mono (stamps 10.5/400, values 20/300); `--f-hand` Reenie Beanie (pencil notes).

### 2.1 Home actions row + pending start (mock p1; also every home/session phone)

**Mock**
- Row at y = 762, x = 72…−16: `primary` (ink fill, paper text, 50 h, r 4, inset double ring `inset 0 0 0 3px ink, inset 0 0 0 4px rgba(244,245,241,.26)`, icon 24 + 17/500 text) + `secondary` (transparent, pen-blue 16/500, icon 22).
- States:
  - Home: [`focus` icon] **"Start focus"** + [`check-in` icon] **"How do you feel?"**
  - Pending (1.5 s): primary gets class `fuse` (bg `#1D222C`), label **"Tap again to cancel"**, aria-label **"Starting reading focus. Tap again to cancel"**; a 1.5-pt paper-coloured line burns left→right along the button bottom (`left/right 14, bottom 8`, linear 1.5 s). Secondary hidden (`display:none`, aria-hidden). Today line becomes the **now** line: margin label `now`, text **"Walking to the rock"** (ink). Placeholder walker moves toward the rock (mock-only; in app the renderer already handles `pendingReadingStart` via `SceneScreenFrame`).
  - Session: [`end` icon] **"End focus"** + "How do you feel?".
  - Disabled primary style (used by check-in Save): transparent, ink-3 text, 1-px rule inset.
- Today line (home mapper owns it): label `today`, italic 19.5 text, e.g. "A 25-min walk will do"; p8 "Take it easy today".
- Rule text: "Pending start. For the 1.5 s cancel window the button stays put and a paper-colored fuse burns along it, so “tap again” means the same spot. The today line turns into a now line. The rock appears in the placeholder only once a reading session is starting."
- Intro notes: "Every phone is live. Tap Start focus, End focus, a figure, Save or Useful. reset under a phone puts it back." / "Start focus waits 1.5 s while the walker heads for the rock; tap again in that time to cancel." / "next under a session phone skips to the next stretch; auto-end plays the workout ending." / "All numbers and times are example data."
- p1 caption "Home, starting · 1.5 s to cancel"; note "Frozen at 0.9 s. The walker heads for the rock and a fuse burns along the button. Tap the button again to cancel; nothing is recorded."

**Current code it replaces**
- `App/Screens/SceneScreenContent.swift`: `sceneLayer` tap gestures (count 2 → `model.tap(.double…)`, single → `model.tap(.single…)`), accessibility actions `scene.action.startReading|startExercise|endFocus`; `chrome` VStack with `GlassEffectContainer`.
- `App/Screens/SceneChromeLine.swift` case `.pendingStart` → `line("scene.pendingStart")` ("Tap again to cancel") — moves into the button.
- `App/Focus/SessionPanel.swift` End button (`focus.end` = "End", `.glassProminent`, `AccessibilityID.Focus.endButton`).
- `App/Screens/BottomLinks.swift` "How I Feel" link (`scene.link.checkIn`, `AccessibilityID.Scene.checkInLink`) → becomes the secondary button.
- `App/Screens/FigureHitArea.swift` (single tap figure → age line, double tap → exercise) — delete (decision 1 + 4).

**Data / behaviour**
- Start / cancel / end with zero model change: `model.tap(.single, onFigure: false)` already gives the exact mock semantics via `GestureArbiter` (no session → pending reading start, 1.5 s `FocusConstants.sitDownCancelWindow`; within window → cancel; in session → `endSession()`; locked → paywall; pending entitlement → no-op). But it always starts **reading** — decision 1's kind-by-state is not reachable (§7).
- Pending state visible to views only as `model.chrome == .pendingStart` (`pendingStartAt` is private) — the fuse can be a view-local 1.5 s animation started when the chrome enters `.pendingStart`.
- `model.isSessionActive` chooses Start vs End. Locked: model routes to paywall; R-P6-9 says in-progress sessions can still be ended while locked → End focus stays visible in locked state.
- Notices `scene.notice.startFailed|endFailed|ratingNotSaved` (chrome line, home mapper) still needed.

### 2.2 Session entry — Reading (mock p2)

**Mock** (`sessionHTML` seg `read`): a two-row entry replacing the slope + body-age entries, top 418, height 166, columns `60 | 1fr | 16`, rules above/below starting x = 72.
- Margin icon `focus` (open book).
- Eyebrow: label **"Reading"** + stamp **"since 10:02 AM"** (current segment start, Reddit Mono 10.5).
- Title (17.5/500): **"Read till the page is full"**.
- Timer `pageTimer(p)`: SVG 270×62: a printed page (paper fill, rule stroke) with dog-ear fold (12×12 top-right), 4 ruled lines (y 18 + 12·n), word bars (h 2.8, r 1.4, ink-2 @ .5) from a **fixed seeded layout** (`rng(11)`, first line indented 12, last line 62 % width) filling in reading order up to fraction p, and a pen-blue caret (1.5) at the current position. role img, aria-label **"Time left in this stretch: {bucket}"** (lower-cased bucket word).
- Context line: **bold small-caps bucket word** (`Just started` / `Halfway through` / `Almost done`, thresholds 1/3, 2/3 — identical to `ProgressBucket.bucket(fraction:)`) + **"· then walk 5 min"**.
- Below the session: entries Weather + Today's road (home components), shifted to y 584.
- Note: "The page fills with lines as the stretch goes by. When it’s full, it’s time to walk. No countdown digits: the session’s only number is the length of the walk ahead."

**Current code**: `App/Focus/SessionPanel.swift` (Label with SF Symbol `book` + `SessionProgress.title`, `ProgressView(timerInterval:countsDown:)` linear, `floatingGlassControl`), `App/Chrome/QualitativeProgressValue.swift`, `App/Chrome/FloatingGlassControl.swift`.

**Data**
- `SceneScreenModel.panel(at:) -> FocusPanelState?` (`progress: SessionProgress` stage + interval, `bucket: ProgressBucket`, `segmentRating: SegmentRatingPrompt?`). Driven every second (`TimelineView(.periodic(from: .now, by: 1))`) — keep; the page can also redraw per second.
- Label: `SessionProgress.title(_:)` (backend words en "Reading" / "Walk break" / "Exercising"; zh 在读书 / 起身走走 / 在运动).
- Stamp: `progress.interval.lowerBound` formatted as time (clock time — not a measurement).
- Fill fraction: `FocusPanelState.fraction(of:at:)` is `static` but internal (no `public`) → either make public (AppPresentation, trivial) or recompute in view from `progress.interval`.
- **Missing:** "then walk N min" — the next walk segment's length is not in `FocusPanelState`/`SessionProgress`. Add a field (e.g. `nextWalkMinutes: Int?`) to `FocusPanelState` computed from `session.plannedSegments` (pure, AppPresentation, unit-tested). `model.session` is public, so a view-side helper could also read it, but the rules prefer a port/presentation field.
- VoiceOver: current reads "Reading, Time left in this stretch: Halfway through" via `focus.progress.value %@ %@`; mock moves the bucket word on screen (printed). Keep the aria phrase on the page shape.

### 2.3 Walk break + segment rating (mock p3)

**Mock** (seg `walk`, height 252 unrated / 176 rated):
- Margin icon `walk`; label **"Walk break"**, stamp **"since 10:42 AM"**; title **"Stand up and walk"**.
- Timer `roadTimer(p)`: SVG 270×26: start tick (ink-3), solid ink line 2-pt round to a pen dot (r 4.2, paper stroke) at p, dashed remainder (`m-dash` 2.5/3), the `focus` (book) icon 18×18 at the end in ink-2. aria **"Walk break: {bucket}"**. Rule: "the walk break moves the Today’s road mark along toward the book".
- Context: **bucket** + **"· then back to the book"**.
- Ask (small caps 12.5): **"How did that reading stretch feel?"** + rating strip (5 figures, §2.10).
- After one tap: `noted` row: pen `check` icon 20 + **"Noted for that reading stretch: <b>Good</b>"** (word in pen blue); entry shrinks.
- Below: only the Weather entry (Today's road hidden during walk break), y 670 / 594.
- Caption "Walk break · rate the stretch"; note "The road counts up toward the book. One tap on a figure rates the reading stretch you just finished."

**Current code**: `App/Focus/SegmentRatingStrip.swift` (prompt key `focus.segmentRating.prompt` — en value already **exactly** "How did that reading stretch feel?") + `App/Focus/RatingFaces.swift` (SF Symbols via `SceneSymbols.selfRating`, words via `SceneVocabulary.selfRatingWord`); embedded in `SessionPanel` when `state.segmentRating != nil`.

**Data**: `FocusPanelState.segmentRating: SegmentRatingPrompt?` (already hidden by model when self-rating is off or already tapped); `model.rateSegment(prompt, rating:)`. Model collapses the strip immediately after a tap (`ratedSegmentPrompts`), so the **"Noted for that reading stretch: X" state does not exist in the model** — the view must keep a local "just rated (prompt, word)" for the remaining walk segment (view state, OK) or the note disappears at once. Words: `SceneVocabulary.selfRatingWord(_:language:)` = Dragging / A bit tired / Okay / Good / Full of energy (zh 拖着腿 / 有点累 / 还行 / 挺好 / 精神抖擞) — match the mock exactly.

### 2.4 Exercise (mock p4)

**Mock** (seg `run`, height 144):
- Margin icon `run` (headband figure); label **"Exercising"**, stamp **"since 6:12 PM"**; title **"Ends on its own when you stop"**.
- Timer `trailTimer(p)`: SVG 270×40: start tick, solid line to pen dot, then up to 18 fading dots (r 1.1, opacity 0.9 − 0.055·i), **no end mark**; pencil note (Reenie Beanie 19, pen blue, rotated −3°, aria-hidden) **"no finish line"**. aria **"Exercise in progress. It has no set end."**
- Paragraph (14, ink-2): **"Start your workout on your watch or WHOOP as usual."**
- Below: Weather (PM, cloudy→rain) + Today's road; y 562.
- Caption "Exercise · ends on its own"; note "Started with a double tap on the painting. The trail has no end mark: the session wraps up when your watch or WHOOP sees you stop." → **first sentence obsolete** (decision 1).

**Data**: `SessionProgress.stage == .exercising`, interval = start…timeout (4 h). Dot position: fraction of the 4 h timeout moves very slowly — decide (e.g. elapsed/timeout clamped, or fixed walk-in). Paragraph names WHOOP even for Apple-Watch-only users (R-P6-36 avoids naming the night source in the widget) — consider a source-aware variant or "on your watch or band".

### 2.5 Focus ended sheet (mock p5)

**Mock** (`endSheet`, sheet `.half` top 376 ≈ medium detent; scrim tap = no-op; no close X):
- Sheet chrome: `grabber` extra, margin icon `focus` (reading) / `run` (exercise), eyebrow label **"Focus ended"** + stamp **"10:02 – 11:47 AM"** (exercise "6:12 – 7:00 PM").
- Title (`s-title` 27/500): the cost sentence, e.g. **"Sat 95 min, HR a bit high, fast drop after walks"**; exercise example **"HR quite high"**. Other examples in script: "Sat 22 min, HR as usual", "Sat 40 min, HR a bit high", "Sat 41 min, HR a bit high".
- Caption (15, ink-2): **"What this session cost your body. It isn’t a score."**
- Facts row (`dl.facts`, top/bottom rules, column rules; dt small caps 11.5; value Reddit Mono 19 + unit 12; sub 13 text):
  - Reading (3 columns): **Seated** `95` min "3 stretches" · **Heart rate** `+8` bpm "over your usual" · **After walks** `≤5` min "back to usual". Variants: After walks `–` with "walk not finished" / "too soon to tell" / "no walk yet"; Seated sub "1 stretch" / "2 stretches".
  - Exercise (2 columns): **Heart rate** `+22` bpm "over your usual" · **Session** `48` min "wrapped up on its own".
- Ask: **"How did this session feel?"** + rating strip (group `end`).
- Footer: text button **"Skip"** (pen, 15/500) + small **"One tap. You can turn this off in Settings."**
- After a tap: strip goes `.done` (others opacity .38, aria-disabled), then **"Noted: Good"** row; sheet closes after 0.9 s.
- Caption "Focus ended · one-time sheet"; note "What the session cost your body, said once and not kept on Home. Then one tap on a figure, or Skip."
- Rule: "Sheets. The end of a session reuses the detail sheet at half height: the cost sentence as the title, a three-column facts row with the numbers behind it, the figures, Skip."

**Current code**: `App/Focus/SessionEndSheet.swift` (sentence `.title3.bold` centred, `privacySensitive`; `focus.endSheet.question`; `RatingFaces`; Skip `focus.endSheet.skip`; or OK `common.ok` when `asksForRating == false`; detents medium/large, `.large` at accessibility sizes or `-DVEndSheetLarge`; opaque `presentationBackground`). Presented from `SceneScreenContent` `.sheet(item: $model.endSheet, onDismiss: model.endSheetDismissed)`.

**Data**
- `SessionEndSummary` (AppCore): `sessionID`, `sentence` (may be empty → current falls back to "Focus ended"), `asksForRating`. **No numbers, no times, no kind.**
- Facts and stamp need `FocusSessionState` + `FocusCost`: `model.session` (public) holds the ended state incl. `start`, `end`, `kind`, `endReason` (`.user/.auto/.timeout`), `plannedSegments`, `cost: FocusCost?` (`seatedMinutes: Int`, `elevationBPM: Double?`, `recoveryMinutes: Double?`, `slopePer10Min`, `hrCoverage`, `hasSufficientHRCoverage`).
- **Missing:** a pure `SessionEndFacts.make(state:)` in AppPresentation (stretch count = reading segments started before `end`; HR shown only when `hasSufficientHRCoverage`; "after walks" status: value vs "no walk yet" / "walk not finished" / "too soon to tell" from segments + `recoveryMinutes == nil`; exercise "wrapped up on its own" when `endReason == .auto`, else ? (user-ended exercise has no sub-text in the mock); `≤5` in the mock is the band ceiling `FocusConstants.Cost.recoveryFastMax`, not the measured value — decide whether to print rounded `recoveryMinutes` or the band). Must not re-derive the sentence (use `summary.sentence`).
- When `asksForRating == false` (setting off): mock has no design — recommend no ask/strip, footer = primary "OK"/"Done" keeping `focus.okButton`.
- When `sentence` is empty: title fallback "Focus ended" duplicates the eyebrow — recommend title "Focus ended" and eyebrow kept, or eyebrow = kind label.
- Numbers on screen vs R-P6-4 / spec 10.6 "VoiceOver does not read measured numbers": D-UI-8 allows numbers outside the painting; confirm VoiceOver may read the facts row.
- "One tap. You can turn this off in Settings." — the setting is `settings.sceneFocus.selfRating` ("Rate Focus Sessions").

### 2.6 Check-in sheet (mock p6)

**Mock** (`checkSheet`, sheet `.tall` top 150 ≈ large detent; scrim tap / Escape = close):
- Chrome: grabber, margin icon `check-in`, eyebrow **"Check-in"** + stamp **"10:00 AM"**, close button (icon `close`, aria **"Close"**).
- Title (25/500): **"How do you feel right now?"**
- Feel: rating strip (group `feel`, picking changes selection, others NOT dimmed, ring on the pick).
- Section h3 **"And your energy?"** + right note **"optional"** (Reddit Mono 10.5): five printed boxes (22×22, 1-px ink-3, sheet fill) on a rule; tapping ticks a pen `check` (30×30) in the box; second tap clears; role radiogroup aria **"And your energy? Optional"**, each radio aria = rating word. Ends row: **"Dragging"** … selected word (pen, centred) … **"Full of energy"**.
- Save row: primary **"Save"** (disabled style until feel picked) + small **"Morning check-in"** (when feel picked) / **"Pick how you feel first"**.
- After Save (sheet stays open): `agree` block — eyebrow **"Noted"** + stamp; italic 18 line, one of:
  - **"How you felt this morning matches today’s reading"**
  - **"You feel better than today’s reading. Your own sense counts too"**
  - **"You feel worse than today’s reading. Go with how you feel"**
  - small 13.5: **"On 14 of your last 20 mornings, how you felt matched the reading."**
- Section h3 **"Feeling unwell"**: one checkbox row (`flag`, rules top/bottom, 52 h): box + pen check, **"I’m feeling unwell"** + mono small **"off"** / **"on since Oct 9 · ends by itself Oct 23"**; footnote **"Mark the days you feel unwell. Those nights stay out of your baseline, and strain alerts pause while the mark is on. It ends by itself after two weeks."**
- Caption "Check-in · how do you feel?"; note "Feel now, energy if you like, then Save. The feeling-unwell mark is separate and takes effect when ticked."
- Rule: "The check-in is the tall sheet: figures for how you feel, five printed boxes ticked in pen for energy, and a checkbox row for feeling unwell with its footnote. The notebook’s “three answer chips” become five figures, because the check-in records feel and energy on 1–5."

**Current code**: `App/Screens/CheckInSheet.swift` (`NavigationStack` + `Form`, private `ScalePicker` with SF Symbols, toolbar Close, `scene.checkIn.*` keys) built on `CheckInModel(port: any CheckInPort)` (`Sources/AppPresentation/CheckIn/CheckInModel.swift`).

**Data / gaps**
- `CheckInModel`: `feel: Int?`, `energy: Int?`, `latestToday: FeelCheckIn?`, `unwell: UserStateTag?`, `isWorking`, `failure` (`.recordFailed` / `.tagFailed`), `canRecord`, `record() -> Bool`, `markUnwell()`, `markBetter()`, `removeUnwellMark()`.
- Behaviour change: current `record()` → `dismiss()`; UI test asserts "记下即收起". Mock keeps the sheet open showing "Noted". Decide; tests change either way.
- Agreement line: classification exists — `FeelAgreementClassifier.classify(feel:displayTier:)` (adjacent bands agree; `.noData` when no display tier) and after a check-in `FeelCheckInService` writes `DailyReport.feel: FeelSummary(latest, agreement)` into today's report → readable through `InsightsPort.reports(days:)`/`report(for:)`. Mock's JS (`v>=5` better, `v<=1` worse) is illustrative only. Need a 4th text for `.noData` (no reading yet) — not in mock. "this morning" is wrong for afternoon/evening slots (`CheckInSlot`) → slot-aware or neutral text.
- "On k of your last n mornings": `InsightsPort.feelAgreement() -> FeelAgreementReport?` (`stats.count`, `stats.agreeRate`). The report only exists after **≥ 60 total check-ins** (written every 4 weeks; stats need ≥ 20 comparable mornings, rolling last 60). So the line is absent for most users for months; hide when nil. k = round(agreeRate × count).
- "Morning check-in" label: `FeelCheckInRules.slot(recordedAt:timezoneOffset:)` → morning / afternoon / evening (needs 3 strings).
- `CheckInSheet` currently only gets `CheckInPort`; agreement + stats need `InsightsPort` → model or view gets a second port (AppPresentation change: add optional fields/port to `CheckInModel` — allowed as "port field", flag).
- Unwell: mock's single checkbox vs model's three actions. Tick → `markUnwell()`; untick → `markBetter()` (end today). **"Remove (marked by mistake)" has no surface in the mock** — needs a decision (e.g. a small pen link under the row while on). `CheckInTests` asserts `unwellRemove` exists.
- "ends by itself Oct 23": `UserStateTag.maximumOpenDays = 14` counting the start day → auto-end = `firstDay + 13 days` (mock's Oct 9 → Oct 23 is +14; example data, but compute from the constant). Pure helper in AppPresentation.
- Feel picker semantics: mock feel tap always selects (no toggle-off), energy toggles; current `ScalePicker` toggles both.
- `latestToday` ("Earlier today: Good", `checkIn.latest`) has no mock surface; the "Noted" block can show the latest check-in on reopen and carry `checkIn.latest`.

### 2.7 Notification landing index card (mock p7 weekly, p8 strain alert)

**Mock** (`cardHTML`; card at left/right 14, top 58, z above scrim; slides down 14 pt + fades 0.42 s; scrim tap = dismiss without answer):
- Card: sheet colour, 3-pt radius, hairline + soft shadow; pale ruled lines every 24 pt (`rgba(111,127,166,.17)`) that the text sits on; head 60 pt (`52 | 1fr | 52`) with margin icon `bell`, eyebrow label + stamp, close (`close` icon, aria **"Close without answering"**); **apricot double rule** (`3px double var(--margin)`) under the head; body padding `6 18 12 52`; h2 20/24; body 15/24.
- Weekly: label **"Weekly summary"**, stamp **"Sun, Oct 5"**, title **"This week’s change"**, body ¶1 **"Your walking heart rate has trended higher over the past 3 weeks, by more than a meaningful amount."** ¶2 **"One thing this week: Add one outdoor cardio session"**; measurement line `98 bpm` + `markWeeks([92,94,95,98])` (4 Sundays, dashed ref at first value, last point pen dot) + ctx **"92 on Sep 14"**.
- Strain alert: label **"Strain alert"**, stamp **"7:12 AM"**, title **"Your body is showing signs of strain"**, body **"Your sleeping resting heart rate has been above your usual range for 3 nights in a row. Common everyday reasons: alcohol, travel, hard training, a recent vaccine, your menstrual cycle, a warm bedroom. Take it easy today and rest well."**; measurement line `61 bpm` + `markNights` (7 nights, usual band 50–56 shaded, nights above in pen r 2.6, others ink-3 r 1.6) + ctx **"usual 50–56"**. Home underneath shows "Take it easy today", steep slope entry.
- Actions: outlined pen pills **"Useful"** / **"Not relevant"** (min-width 96, 44 h). After: pen check + **"Thanks. Noted as useful."** / **"Thanks. Noted as not relevant."**, auto-close after 1.1 s.
- Captions/notes: "Landing card · weekly summary" — "Opened from Sunday’s notification. The card is an index card laid on the page: read it, answer, and it’s gone. It isn’t saved anywhere."; "Landing card · strain alert" — "Same card for the morning alert. The measurement line shows the three nights behind it; Home underneath already says to take it easy."
- Rule: "Index card. Notification landings are an index card laid on the page: the apricot double rule under its head, pale rules that the text sits on, the measurement line from Home, and Useful / Not relevant as outlined pen buttons. Close records nothing. The card is never stored or listed."

**Current code**: `App/Screens/NotificationLandingCard.swift` (`.regularMaterial`, title, body, `landing.question` "Was this useful?", bordered buttons `landing.useful` / `landing.notRelevant`, xmark close `common.close`, `privacySensitive`). Model: `SceneScreenModel.landing`, `landingFeedback(useful:)` (collapses first, then records), `dismissLanding()`. Debug: `AppRootView` `.landing` overlays `NotificationLandingCard(landing: DebugLaunchScreen.sampleLanding …)` (title "Weekly summary", body "Sample landing").

**Data / gaps**
- `NotificationLanding` (AppCore): `notificationID` (`acute.<cycleID>` / `weekly.<WeekIndex>`), `kind` (`acuteInitial` / `acuteEscalation` / `weekly`), `title`, `body` (single string, sentences joined with a space — the mock's two paragraphs would need a split), `isRevised`. **No delivery time, no feature, no values.**
- Label: from `kind` (weekly → "Weekly summary"; acute → "Strain alert"; revised acute → title already "Update: a brief disturbance, now settled").
- Stamp: not available. Options: add `deliverAt` to `NotificationLanding` (AppCore type; resolver has `record.deliverAt`) or derive (weekly → `WeeklyDigest.days.upperBound`; acute → `DailyReport.day`).
- Measurement line (D-UI-8 numbers): derivable from existing ports with pure AppPresentation helpers: weekly → parse week index from id → `InsightsPort.weeklyDigest(weekIndex:)` (`pushedFindingKey`, `charts: [MetricID]`) → `InsightsPort.series(_:days:)`; acute → parse cycle id → `InsightsPort.report(for:)` + `series(.sleepingHeartRate, last 7 days)` (feature for acute is in `NotificationFacts.featureKey` but not on the landing). Mock's "past 3 weeks"/4 Sundays conflicts with the real window (`windowWeeks` = 8) — mark should follow the real window. If owner prefers no new derivations, the card can ship without the measurement line.
- `landing.question` ("Was this useful?") has no mock surface → delete key; `landing.notRelevant` en value "Not Relevant" → "Not relevant".
- Keep: not stored, dropped when locked (model), `privacySensitive`.

### 2.8 Live Activity, Lock Screen (mock p9: read / walk / run / end)

**Mock** (`mountLock`; `.la` strip: left/right 12, bottom 56, radius 24, paper + 15-pt grid; columns `64 | 1fr`; padding `14 18 16 0`; apricot double margin rule at x 61 (opacity .8)):
- Margin: pose figure 44×56 in ink.
- Top line: small-caps label; stamp only in end state; right-aligned weather: icon 18 + text 13.5 ink-2 + Reddit Mono 12 time.
- Say line 19/500 (end: 16.5, cost sentence).
- Tail: `sysbar` (4-pt, ink fill on `rgba(82,91,108,.2)`, role progressbar, aria-label **"Reading progress"** / **"Walk break progress"**, aria-valuetext = bucket word) or five rating figures (end).

| State | Figure | Label | Stamp | Say | Weather | Tail |
|---|---|---|---|---|---|---|
| read | `pose-read` | **Reading** | — | **Read till the page is full** | `weather-cloudy` **"Clouds at" 2:10 PM** | bar (fills, count-up) |
| walk | `pose-walk` | **Walk break** | — | **Stand up and walk** | none | bar |
| run | `pose-run` | **Exercising** | — | **Ends on its own when you stop** | `weather-rain` **"Rain at" 8:00 PM** | none |
| end | `pose-stand` | **Focus ended** | **10:02 – 11:47 AM** | cost sentence **"Sat 95 min, HR a bit high, fast drop after walks"**; after tap **"Noted: Good"** | none | five figures (34×44, 56-h buttons, `ring-tall` on pick, others .38) group aria "How did this session feel?" |

- Lock-screen date "Thursday, October 9" and clock are system chrome (mock only). Caption "Live Activity"; note "On the Lock Screen, a strip of the notebook: the figure in the margin, what you’re doing, the next change in the sky, and a plain bar that fills like the page. At the end, the five figures."
- Rule: "Live Activity and Dynamic Island. The Live Activity is a strip of the notebook: paper and grid, the margin rule with the posture figure inside it, the next sky change, and a plain system bar, because iOS only animates its own progress styles from a timer. On the island the ink turns to paper on black, and the trailing side is a ring, the next sky, or a check."

**Current code**: `Widget/LiveActivity/FocusLiveActivity.swift` (`ActivityConfiguration(for: FocusActivityAttributes.self)`, `.sceneTint()`, `.widgetLanguageEnvironment()`, `widgetURL`), `FocusActivityLockScreenView.swift`, `FocusActivityDetail.swift`, `FocusTimerBar.swift` (`ProgressView(timerInterval:countsDown:)`, labels empty), `FocusFigureGlyph.swift` (`SceneView(…, .widget(.accessoryCircular, layers: .figure))`), `RatingButtonsView.swift` (`RateFocusIntent(rating:)`, SF Symbols), `SegmentRatingButtonsView.swift` (`RateSegmentIntent(sessionID:readingEnd:rating:)`), `UpcomingWeatherLabel.swift` (SF weather symbol multicolor + `FocusActivityWeather.word` + `Text(at, style: .time)`, zh order time-first). Presentation logic: `Sources/WidgetCore/FocusActivityPresentation.swift` (posture, `timer: SceneFocusTimer?`, `ending`, `upcomingWeather`, `segmentRatingTarget`, `caption(language:)`), copy `Sources/WidgetCore/WidgetCopy.swift` (`LocalizedCopy`, **not** the String Catalog). Content `Sources/FocusSession/LiveActivityContent.swift` + `LiveActivityContentBuilder.swift`; attributes `Shared/FocusActivityAttributes.swift` (`sessionID` only). Previews `Widget/Previews/FocusActivityPreviews.swift` (锁屏 / 灵动岛展开 / 紧凑 / 最小).

**Gaps / constraints**
- Say lines ("Read till the page is full", "Stand up and walk", "Ends on its own when you stop") must be added to `WidgetCopy` (WidgetCore, Mac-only compile) — not to the String Catalog. Labels already exist (`widget.reading` "Reading", `widget.walkBreak`, `widget.exercising`, `widget.focusEnded`). zh of `widget.reading` = 读书中 vs app `SessionProgress` 在读书 — align.
- End stamp "10:02 – 11:47 AM": `LiveActivityContent` has no session start/end once ended (`current` = nil). Adding fields changes the FocusSession content contract (engine package) — alternative: put session start into `FocusActivityAttributes` (Shared, static) and drop the end time, or omit the stamp.
- "Noted: Good" after tapping + dimming: not implementable — ActivityKit content cannot change after `end` (Task 12 ruling, documented in `FocusActivityPresentation`), and intents run in the app process. Buttons stay as one-shot controls; mock behaviour is aspirational. Flag to owner.
- Bar counts up: draw `ProgressView(timerInterval:countsDown: false)` regardless of stage (view change only).
- Figures in widget: pose and rating figure assets must be in a catalog the widget target can see (`project.yml`: `Shared/` is compiled into both app and widget; `App/Assets.xcassets` is app-only). Handoff wants the design system in `App/Notebook/` and fonts "registered only in the app target" → the LA's Alegreya / Reddit Mono typography is impossible unless fonts are also bundled in the widget extension (widget `Info.plist` `UIAppFonts`). Decision needed (system fonts on LA, or bundle fonts in widget too).
- `FocusFigureGlyph` → pose assets means LA no longer goes through `SceneView` (spec "lock screen and island show the same posture snapshot", auto-follow when real art lands). `FocusActivityPresentation.figureParameters` becomes dead code in WidgetCore. Decide: pose assets (mock) vs keep renderer.
- Background: paper + grid via content background; `activityBackgroundTint` / system margins; check contrast on dark lock screens.
- Segment rating on LA walk break: keep (R-P6-11), drawn with the five figures (mock omits it).

### 2.9 Dynamic Island (mock p10 + "Dynamic Island, at size")

**Mock** (pill `#0D0F13`, ink → paper `#F4F5F1`):
- Compact (184 wide): leading `pose-*` 19×24; trailing 22×22:
  - reading: ring (r 8.5, track `rgba(244,245,241,.22)` 2.6, fill paper, round cap, from 12 o'clock) — "The ring is the system’s timer style. It fills as the stretch goes by, like the page."
  - walk break: ring — "Same ring, filling as you walk."
  - exercise: next-sky icon (`weather-rain` in paper) — "No timer, so the next sky change takes the ring’s place. Empty when none is due."
  - ended: `check` — "Until you rate or 15 minutes pass."
- Minimal (37): `pose-read` — "When another app shares the island."
- Expanded (372×136, r 44): figure 40×51 top-left; centre label (small caps 12, 70 % paper) **"Reading"** + say 17 **"Read till the page is full"**; trailing `weather-cloudy` 24 + **"Clouds at"** (12.5, 72 %) + Reddit Mono 13 **"2:10 PM"**; bottom bar 4 pt at y 108. aria **"Longroad, reading. Clouds at 2:10 PM"**.
- Lede: "The compact and minimal forms at 1:1. The leading side is always the walker in the pose of the moment; only the trailing side changes."; note "Ink turns to paper on black. Compact: the figure and a ring for the stretch. Expanded: the same four parts as the Lock Screen."

**Current code**: `FocusLiveActivity.dynamicIsland` regions (`.leading` `FocusFigureGlyph` 44, `.trailing` `UpcomingWeatherLabel`, `.center` caption `.headline`, `.bottom` `FocusActivityDetail`), `compactLeading` glyph 24, `compactTrailing` `FocusCompactTrailing` (SF `checkmark` / circular `FocusTimerBar` / SF weather multicolor), `minimal` glyph 22. Mapping is 1:1; restyle with notebook assets (template-rendered, paper colour), circular `ProgressView` count-up, notebook `check` / weather icons (non-multicolor).

### 2.10 Rating strip component (used by 2.3, 2.5, 2.6, 2.8)

- Five buttons in a 5-column grid (`margin 0 -4`), each min-height 92, figure 38×49 (`fill currentColor` = ink), word below (Alegreya Sans 13/1.12, ink-2, centred, balanced); hover/press tint `rgba(52,73,138,.05)`; selected: `ring-tall` (pen, 56×86, stretched) around the figure, word in pen; `done` (end / segment): unpicked opacity .38 + aria-disabled; group role with aria-label = the question.
- Words: `SceneVocabulary.selfRatingWord(1…5)`; values `FocusConstants.ratingRange`; `SelfRating(rawValue:)`.
- Accessibility sizes: current `RatingFaces` stacks vertically (one row per figure + word) to avoid clipping (audit) — keep that behaviour.
- Ids: `focus.ratingFace.N` (end + segment), `checkIn.feelOption.N` (check-in).
- Figure descriptions (mock "New marks"): Dragging — "Bent over, arms hanging, the back foot dragging its toe."; A bit tired — "Standing, head and shoulders a little low."; Okay — "An easy walk."; Good — "A brisk stride, head up, arms swinging."; Full of energy — "A skip, both arms up and open." Lede: "The five rating figures are the walker from the painting, inked with the same pen as the icon set: hat and backpack, no face. They read left to right from low to high and are the same everywhere you rate: the walk break, the end of a session, the check-in and the Live Activity."
- Poses: Reading — "On the rock, book in hand."; Walk break — "The same easy walk as Okay."; Exercise — "The hat swaps for a headband that streams back into a line."; Ended — "Standing, waiting for your rating."; Pencil ring, tall — "The tier ring stood up. Circles the figure you picked."
- Icons: walk — "Margin icon for the walk break. The walker, small."; run — "Margin icon for an exercise session, headband on."; bell — "Heads the landing card. The clapper is its one dot."; end — "On the End focus button. A square, one stroke."; check — "Ticks a box, confirms a rating. Inked in pen blue."

---

## 3. Components to add under `App/Notebook/` (focus area)

| Component (proposed) | Used by | Notes |
|---|---|---|
| `NotebookPrimaryButton` (ink fill; `fuse` state with 1.5 s burn line; disabled; dark = outline per decision 12) | Start/End focus, check-in Save | Fuse respects Reduce Motion (mock keeps 1.5 s even reduced — it is a timer). |
| `NotebookSecondaryButton` (pen text + icon) | "How do you feel?" | |
| `NotebookTextButton` | Skip | 44-pt hit area |
| `NotebookPillButton` (outlined pen) | Useful / Not relevant | min-width 96 |
| `EntryEyebrow` (small-caps label + mono stamp) | session entry, sheets, card, LA | shared with home entries |
| `SessionEntry` (two-row entry, margin icon) | §2.2–2.4 | replaces `SessionPanel` |
| `PageTimerShape`, `RoadTimerShape`, `TrailTimerShape` | §2.2–2.4 | SwiftUI `Canvas`/`Shape`, fraction-driven; fixed seeded word layout (port the `rng(11)` Lehmer generator: `seed = seed*16807 % 2147483647`) |
| `RatingFigureStrip` (+ `.done` state, stacked layout at AX sizes) | §2.10 | replaces `RatingFaces` + `ScalePicker` |
| `NotedRow` (pen check + text + pen word) | segment, end sheet, card | |
| `NotebookSheet` (grabber, margin rule, eyebrow, optional close, half/tall detents) | end sheet, check-in | shared with detail sheets (home) |
| `FactsRow` (2/3 columns, dt/dd) | end sheet | shared with detail sheets |
| `TickBoxScale` (five printed boxes on a rule, pen tick) | energy | radiogroup semantics |
| `CheckboxRow` (box + pen check + title + mono sub) | feeling unwell | |
| `IndexCard` (ruled card, apricot double rule under head) | landing | presented over scrim, not a sheet |
| `MeasurementLine` + micro-marks `markWeeks`, `markNights` | landing card | share with home's `markRange/markStrip/markRoad` |
| LA: `NotebookActivityStrip`, `IslandRing` | widget | needs assets/fonts in widget target (§2.8) |

Icons/figures to export (template-rendered vectors): icons `walk`, `run`, `bell`, `end`, `check`; figs `rate-drag|tired|okay|good|full`, `pose-stand|read|walk|run`; extra `ring-tall`; plus home icons used here (`focus`, `check-in`, `close`, `weather-*`, `grabber`). Figures need ink (app) and paper-on-black (island) — template rendering covers both.

---

## 4. Strings (String Catalog `Shared/Localizable.xcstrings`, via `tools/strings.py`)

Catalog rule to remember: `noDigitPrefixes = ["scene.", "focus.", "landing.", "widget.", "onboarding.tour."]` (`Tests/VitalsCoreTests/UIStringCatalogTests.swift:25`, `tools/strings.py NO_DIGIT_PREFIXES`) — values under these prefixes may contain digits only via placeholders. All mock numbers must be placeholders (`%lld`, `%@`).

**Reuse as is (en matches mock)**
| Key | en |
|---|---|
| `focus.segmentRating.prompt` | How did that reading stretch feel? |
| `focus.endSheet.question` | How did this session feel? |
| `focus.endSheet.skip` | Skip |
| `focus.endSheet.ended` | Focus ended (eyebrow) |
| `focus.progress.justStarted` / `.midway` / `.almostDone` | Just started / Halfway through / Almost done (now printed on screen too) |
| `focus.progress.remaining` | Time left in this stretch (page timer aria; consider "Time so far" now that it counts up) |
| `scene.pendingStart` | Tap again to cancel (now the button label) |
| `scene.checkIn.feel.question` | How do you feel right now? |
| `scene.checkIn.save` | Save |
| `scene.checkIn.unwell.footer` | Mark the days you feel unwell. Those nights stay out of your baseline, and strain alerts pause while the mark is on. It ends by itself after two weeks. (exact) |
| `scene.notice.*` | unchanged |
| `landing.useful` | Useful |
| `common.close`, `common.ok` | Close / OK |

**Change value**
| Key | Now | Mock |
|---|---|---|
| `focus.end` | End | End focus |
| `scene.link.checkIn` | How I Feel | How do you feel? |
| `scene.checkIn.energy.question` | Energy (optional) | And your energy? (+ separate "optional") |
| `scene.checkIn.unwell.header` | Feeling Unwell | Feeling unwell |
| `scene.checkIn.unwell.begin` | I'm Feeling Unwell | I’m feeling unwell |
| `landing.notRelevant` | Not Relevant | Not relevant |

**New (proposed keys)**
| Key | en |
|---|---|
| `focus.start` | Start focus |
| `focus.pendingStart.accessibility` | Starting reading focus. Tap again to cancel |
| `focus.now` / `focus.pendingStart.line` | now / Walking to the rock |
| `focus.session.since %@` | since %@ |
| `focus.reading.title` | Read till the page is full |
| `focus.walk.title` | Stand up and walk |
| `focus.exercise.title` | Ends on its own when you stop |
| `focus.reading.next %lld` | then walk %lld min |
| `focus.walk.next` | then back to the book |
| `focus.exercise.hint` | Start your workout on your watch or WHOOP as usual. |
| `focus.exercise.note` | no finish line (pencil) |
| `focus.walk.progress %@` | Walk break: %@ |
| `focus.exercise.progress` | Exercise in progress. It has no set end. |
| `focus.segmentRating.noted %@` | Noted for that reading stretch: %@ |
| `focus.endSheet.caption` | What this session cost your body. It isn’t a score. |
| `focus.endSheet.fact.seated` / `.heartRate` / `.afterWalks` / `.session` | Seated / Heart rate / After walks / Session |
| `focus.endSheet.unit.min` / `.bpm` | min / bpm |
| `focus.endSheet.stretches %lld` (plural) | %lld stretch / %lld stretches |
| `focus.endSheet.overUsual` / `.backToUsual` / `.walkNotFinished` / `.tooSoon` / `.noWalkYet` / `.wrappedUp` | over your usual / back to usual / walk not finished / too soon to tell / no walk yet / wrapped up on its own |
| `focus.endSheet.footnote` | One tap. You can turn this off in Settings. |
| `focus.rating.noted %@` | Noted: %@ |
| `scene.checkIn.eyebrow` | Check-in |
| `scene.checkIn.optional` | optional |
| `scene.checkIn.slot.morning` / `.afternoon` / `.evening` | Morning check-in / Afternoon check-in / Evening check-in |
| `scene.checkIn.pickFirst` | Pick how you feel first |
| `scene.checkIn.noted` | Noted |
| `scene.checkIn.agree.agrees` / `.better` / `.worse` (+ `.noData`) | How you felt this morning matches today’s reading / You feel better than today’s reading. Your own sense counts too / You feel worse than today’s reading. Go with how you feel / (no mock text) |
| `scene.checkIn.agree.rate %lld %lld` | On %lld of your last %lld mornings, how you felt matched the reading. |
| `scene.checkIn.unwell.on %@ %@` / `.off` | on since %@ · ends by itself %@ / off |
| `landing.kind.weekly` / `landing.kind.acute` | Weekly summary / Strain alert |
| `landing.close` | Close without answering |
| `landing.noted.useful` / `.notRelevant` | Thanks. Noted as useful. / Thanks. Noted as not relevant. |
| `landing.ctx.usual %@ %@`, `landing.ctx.since %@ %@` | usual %@–%@ / %@ on %@ |

WidgetCopy (WidgetCore `LocalizedCopy`, not the catalog): add `readingSay` "Read till the page is full", `walkSay` "Stand up and walk", `exerciseSay` "Ends on its own when you stop"; existing labels reused.

**Become dead (delete in the same commit as the screen)**: `scene.action.startReading`, `scene.action.startExercise`, `scene.action.endFocus` (canvas actions gone), `scene.action.showAge` + `scene.figure` (figure hit area, home step), `landing.question`, `scene.checkIn.title` ("How I Feel" nav title), `scene.checkIn.latest %@` (unless reused), `scene.checkIn.unwell.since %@`, possibly `scene.checkIn.unwell.better` / `.remove` (depends on the unwell decision), `focus.progress.value %@ %@` / `focus.progress.elapsed` (if not reused).

---

## 5. AccessibilityID (keep values; UI tests locate by them)

| Id | Today on | New home |
|---|---|---|
| `scene.canvas` | tappable scene | painting (inert) |
| `focus.panel` | `SessionPanel` | `SessionEntry` container |
| `focus.endButton` | End in panel | primary button in session state |
| `focus.segmentRatingStrip` | `SegmentRatingStrip` | walk-break ask + strip |
| `focus.ratingFace.1…5` | `RatingFaces` | `RatingFigureStrip` (end + segment) |
| `focus.endSheet`, `focus.skipButton`, `focus.okButton` | `SessionEndSheet` | rewritten sheet (`okButton` only when rating is off) |
| `scene.checkInLink` | `BottomLinks` | secondary "How do you feel?" |
| `checkIn.sheet`, `checkIn.close`, `checkIn.saveButton`, `checkIn.feelOption.N`, `checkIn.energyOption.N` | `CheckInSheet` | same roles |
| `checkIn.latest` | "Earlier today" line | "Noted" block |
| `checkIn.unwellBegin` / `unwellBetter` / `unwellRemove` | three buttons | checkbox off / checkbox on / remove link (needs decision) |
| `scene.landingCard`, `scene.landingDismiss`, `scene.landingUseful`, `scene.landingNotRelevant` | landing card | `IndexCard` |

New (append only): `focus.startButton` (Start focus), `focus.pendingStartButton` (fuse state) or same id with value, `focus.segmentRatingNoted`, `focus.endSheetFacts`, `scene.landingNoted`, `checkIn.noted` (if `latest` not reused). File: `App/Chrome/AccessibilityID.swift` (may move to `App/Notebook/`; `project.yml` lists it for the UI test target — update the path there if moved).

---

## 6. Port / AppPresentation additions needed (rule: only port fields + pure functions)

| Need | Where today | Minimal addition | Allowed? |
|---|---|---|---|
| Start focus picks kind by state (decision 1) | `FocusPort.startFocus(_ kind: FocusKind)` non-optional; `SceneScreenModel` pending start commits `.reading`; auto-kind only in `FocusToggle`/`FocusSessionService.start(kind: nil)` (recognition `.exercising` → exercise) | `FocusPort.startFocus(_ kind: FocusKind?)` (nil = auto) **and** a model entry `startFromButton()` (or make pending commit pass nil); optionally a port query for the predicted kind so the fuse/now-line can say "reading" | Model behaviour change — **needs owner sign-off** (beyond "fields + pure functions") |
| Walk length "then walk N min" | not in `FocusPanelState` | `FocusPanelState.nextWalkMinutes` (pure, from `plannedSegments`) | yes |
| Fill fraction | `FocusPanelState.fraction` internal | make `public` | yes |
| End-sheet facts + stamp | `SessionEndSummary` has sentence only | pure `SessionEndFacts.make(state:)` reading `model.session` | yes |
| Check-in agreement + k-of-n | `CheckInModel` uses `CheckInPort` only | read `InsightsPort.reports(days:)` (today's `feel.agreement`) and `feelAgreement()`; slot via `FeelCheckInRules.slot` | port/model field — yes-ish |
| Unwell auto-end day | `UserStateTag.maximumOpenDays` | pure helper | yes |
| Landing stamp | not in `NotificationLanding` | add `deliverAt` (AppCore type) or derive from Insights | AppCore change — flag |
| Landing measurement line | none | pure helpers: id → week index / cycle id; Insights `weeklyDigest`/`series`/`report` | yes (reads existing ports) |
| LA say lines | `WidgetCopy` | 3 `LocalizedCopy` entries | WidgetCore change (Mac-only compile) |
| LA end stamp | not in `LiveActivityContent` | session start in `FocusActivityAttributes` (Shared) or drop | contract decision |

---

## 7. Tests and tooling touched

- `UITests/FocusSessionTests.swift` — starts by tapping `scene.canvas` at (0.5, 0.2); must tap `focus.startButton` and wait out the fuse; rest (panel, end, sheet, skip/ok, `ratingFace(4)`, sheet disappears) keeps ids.
- `UITests/CheckInTests.swift` — asserts sheet dismisses on Save ("记下即收起"), `checkIn.latest` on reopen, unwell begin → better + remove exists. Changes with the Save/unwell decisions.
- `UITests/PaywallRestoreTests.swift:27` — taps canvas while locked to open the paywall; if canvas taps are removed entirely, route via the lock card (decision 6, other area).
- `UITests/AccessibilityAuditTests.swift` — `testFocus` (anchor `focus.panel`), `testSessionEnd` (+ `-DVEndSheetLarge`), `testSessionEndMedium`, `testCheckIn`, `testScene` (canvas exempt for contrast as placeholder art). No new exemptions allowed: Reenie Beanie "no finish line" (pen on paper) and ink-3 stamps must pass contrast; `.done` figures at opacity .38 will likely fail contrast → mark disabled/hidden from audit or raise opacity.
- `UITests/Support/ScreenshotTour.swift` stops `focus`, `segmentRating`, `sessionEnd`, `landing`, `checkIn` — add `focusStarting` (pending fuse), `focusExercise`, `landingAcute`; Live Activity has no tour stop (use Xcode previews).
- Debug wiring: `App/Debug/DebugLaunchScreen.swift` (`focus`, `sessionEnd`, `landing`, `segmentRating`, `checkIn`, `sampleLanding`, `forcesLargeEndSheet`), `App/Root/AppRootView.swift` `.landing` / `.segmentRating` overlay the old `NotificationLandingCard` / `SegmentRatingStrip` directly (must change in the same commit), `SceneScreenContent.runDebugLaunch` (starts reading via `model.start(.reading)`). Add `-DVScreen focusExercise` (via `model.start(.exercise)`).
- Unit tests: `Tests/AppCoreTests/GestureArbiterTests.swift` stays (arbiter untouched); new pure functions need tests in `Tests/AppPresentationTests` (Linux-runnable? AppPresentation is Mac-only per CLAUDE.md).
- `Tests/VitalsCoreTests/UIStringCatalogTests.swift` (no digits, both languages, no dead keys); `tools/strings.py check`.
- Widget previews `Widget/Previews/FocusActivityPreviews.swift` — update for the four states + island forms.

## 8. Files removed / rewritten per step (replace, don't coexist)

- Focus & feeling step: rewrite `App/Focus/SessionPanel.swift` → `SessionEntry`; delete `App/Focus/RatingFaces.swift`, `App/Focus/SegmentRatingStrip.swift` (or rewrite on notebook components); rewrite `App/Focus/SessionEndSheet.swift`, `App/Screens/CheckInSheet.swift` (drop private `ScalePicker`), `App/Screens/NotificationLandingCard.swift`; remove canvas gestures/actions in `App/Screens/SceneScreenContent.swift`; delete `App/Screens/FigureHitArea.swift` + `AgeLineOverlay.swift` (with home step), `App/Screens/BottomLinks.swift` (check-in moves to actions; WHOOP/Health links have no mock surface on Home — home decision), `App/Chrome/QualitativeProgressValue.swift` (move to Notebook if still used), `App/Chrome/FloatingGlassControl.swift` (last users: SessionPanel, SettingsButton).
- LA step: restyle all of `Widget/LiveActivity/*.swift`; `SceneSymbols.selfRating` (SceneRendering) and `FocusActivityPresentation.figureParameters` (WidgetCore) become unused — SceneRendering is off-limits, so leave and log for the animation line, or get owner OK.

## 9. Mac verification per step (for the plan)

- Each step: `cd ~/Longroad && git pull && LONGROAD_BRANCH=<work branch> caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow`.
- Manual look (simulator): `xcrun simctl launch booted com.longroad.app -DVScreen focus` (reading entry), `-DVScreen segmentRating`, `-DVScreen sessionEnd` (+ `-DVEndSheetLarge YES`), `-DVScreen checkIn`, `-DVScreen landing`, `-DVColorScheme dark`; tap Start focus to see the fuse; Settings → turn off "Rate Focus Sessions" and end a session to see the no-rating sheet.
- LA/DI: Xcode canvas previews in `FocusActivityPreviews.swift`; on device start a session, lock the phone, check the strip in read → walk (wait out a short rhythm or use the debug rhythm), end and rate from the Lock Screen; long-press the island for the expanded form.

## 10. Top risks / open questions (summary)

1. **Decision 1 needs a model/port change**, not just a view: the button can reuse `model.tap(.single, onFigure: false)` for start/cancel/end with zero model change, but kind-by-state (exercise) is unreachable from `FocusPort` today. Also confirm the 1.5 s fuse applies to the button and to which kind.
2. **Widget target cannot see `App/Notebook/`**: LA/DI need the figures, icons and (per mock) the four fonts; handoff limits fonts to the app target. Decide: shared asset catalog in `Shared/` + fonts in the widget too, or system fonts on the LA.
3. **Missing readouts**: end-sheet facts/stamp, "then walk N min", landing stamp + measurement line, check-in agreement (needs `InsightsPort`; k-of-n only after ≥ 60 check-ins). All derivable from existing ports with pure AppPresentation helpers except the landing stamp (AppCore type) and the LA end stamp (content contract).
4. **Mock behaviours that ActivityKit/models can't do**: LA "Noted: Good" after rating (content frozen after `end`); check-in sheet staying open after Save and "Remove (marked by mistake)" have no mock surface; tests assert current behaviour.
5. **Single icon source collision**: `check` exists in 3 drawings, `walk`/`run` in 2, across mock folders; `build_focus.py` input paths are stale. Pick canonical marks when creating `tools/notebook-icons/` (focus marks regenerate byte-identically, so the pipeline itself is sound).
