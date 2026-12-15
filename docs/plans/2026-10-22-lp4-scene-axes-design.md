# LP4: Separate Scene Axes (Slope, Spirit, Body, Sky) — Design

Date: 22 October 2026 (revised 23 October 2026 after review)
Lane: LP4 + LP6 (design only; no production code)
Base: `77d408c` (Field Notebook branch head with the 14 October research merged)
Status: **proposal for Roger's review.** Nothing here is adopted. **30 October 2026:** LP4-D10 changed to "predicted" by Roger; Steps A and B are built (no visible change); Step C waits for his go — see the [addendum](#addendum-30-october-2026-lp4-d10-changed-to-predicted-steps-a-and-b-built). **10 November 2026: Step C built** (SceneEngine 3.11.0, Roger's go in the [picture-combinations plan](2026-11-10-picture-combinations-plan.md) §3), pending the Mac round and the 6f check on Roger's store; see the [Step C addendum](#addendum-10-november-2026-step-c-built). Engine output, storage, UI and the specification are unchanged on this branch. Decisions are numbered LP4-D1…LP4-D16 so they do not clash with existing rulings (R-…, D-UI-…).

Code note (14 December 2026): Step B's on-demand shadow reading (`SceneService.shadowSpiritReading`, `DebugDigest.spiritReadingRows`; row B of the staged plan and section 5.2) had no caller in the app and was removed in the repository cleanup of that day. The shadow reading a check-in records comes from the snapshot's own inputs (`SceneSnapshot.spiritReading(at:)`), which that removal did not touch.

Version note (23 October 2026, lanes integration): this design was written on `77d408c` (SceneEngine 3.6.0). On `claude/lanes-integration` SceneEngine is 3.8.0 (3.7.0 = LP2's typed labels, 3.8.0 = LP1's nap-aware forecast), and neither changes the slope, spirit or body composition. Read "bit-identical to 3.6.0" and "goldens recorded on 3.6.0" as "on the SceneEngine version current when Step A starts" (3.8.0 if LP1 and LP2 merge first), and Step C's "SceneEngine 3.7.0" as the next free version (3.9.0 at the earliest). No design choice changes.

Inputs read: [research handoff](2026-10-14-state-energy-research-handoff.md) (LP4 section), [algorithm combinations](../research/2026-10-14-state-energy-algorithm-combinations.md) §5–§7, [scientific foundations](../research/2026-10-14-scientific-algorithm-foundations.md) §7, specification §1, §10.1, §10.2, §10.6 ([spec](../specs/2026-09-12-dual-wearable-health-app-design.md)), the [scene-element reference](../specs/ui-scene-elements.md), UI decisions D-UI-7…D-UI-11 ([decisions](../specs/ui-design-decisions.md)), and the code cited below at `77d408c`.

## 1. Summary

Today the scene has four quantities but only three independent inputs: **slope and spirit are the same number** (the morning display tier). LP4 gives spirit its own input — a **current-energy report** with a source, an observation time and an expiry — and keeps the morning tier for the slope only. Body (weekly age difference) and sky (future-energy weather) already have their own inputs and horizons; the design keeps them and states their horizons explicitly so all four axes can be reasoned about the same way.

The change is designed in three steps: (A) additive types with a legacy policy that keeps output bit-identical to SceneEngine 3.6.0; (B) wiring of the typed energy report from LP2 with the result visible only in diagnostics; (C) switching the policy, which is an engine output change (SceneEngine 3.7.0, fingerprints, spec §1/§10.1/§10.2/§10.6, the methods page, the scene-element reference, UI strings). Step C needs Roger's decisions in §11.

## 2. Current coupling, with code evidence

| # | Where | What it does | Consequence |
|---|---|---|---|
| C1 | `Sources/SceneEngine/SceneComposer.swift:26-31` | `let tier = facts.effectiveStatusTier`; `SlopeTier(tier: tier)`; `SpiritMapper.spirit(for: tier)` | Slope and spirit are always the same tier. "Steep slope, high spirits after a nap" cannot be drawn. |
| C2 | `Sources/SceneEngine/SettlementFacts.swift:94-97` | `effectiveStatusTier` is nil when provisional, unscored or travel | A missing **slope** also erases **spirit** (both become Steady). The research requirement "a missing current-energy response does not erase valid chronic information" holds today only because spirit has no source of its own. |
| C3 | `Sources/SceneEngine/SpiritMapper.swift:4-15` | `StatusTier? → Spirit`; nil → Steady | Spirit has no unknown state: "not assessed" and "Steady" are the same value. |
| C4 | `Sources/SceneEngine/PostureMapper.swift:51` | `statusTier == .recover` makes a seated figure rest | A third use of the slope tier in the figure (posture). Kept as is in this design (decision LP4-D9). |
| C5 | `Sources/SceneEngine/SceneParameters.swift:15` | `spirit: Spirit` carries only render numbers (eye, head pitch, foot lift, cadence) | No semantic band, no provenance, no observation time; consumers cannot say "reported at 2:40 PM" or "not reported". |
| C6 | `Sources/SceneRendering/SceneVocabulary.swift:148-167` | VoiceOver's spirit word is recovered by matching `Spirit` against `SpiritByTier`, falling back to the nearest `eyeBrightness` | The accessibility label depends on `eyeBrightness`. D-UI-7 retired that channel from the target art (`docs/specs/ui-design-decisions.md:71-80`), but the removal is not implemented: the placeholder renderer still draws it as the spark's opacity (`Sources/SceneRendering/PlaceholderFigureStyle.swift:57`, `Sources/SceneRendering/PlaceholderFigure.swift:27-29`) until the artist's renderer replaces it. Any new spirit value set would make this inference fragile. |
| C7 | `Sources/SceneEngine/SceneTimelineBuilder.swift:145-163` | Timeline expansion replaces weather, posture, position, projection and subtitle; `spirit` is copied from `base` | Spirit is frozen for the life of a snapshot (until the next app write or the 04:00 widget horizon, `Sources/WidgetCore/SceneWidgetPlanner.swift:41`). An expiring input needs a timeline transition, not a base value. |
| C8 | `Sources/SceneRendering/SceneSamples.swift:21-27`, `App/Debug/UITest/UITestReadouts.swift:300` | Samples and UI-test scenes derive spirit from slope | Previews, tours and screenshots encode the coupling too. |
| C9 | Spec §10.2 axis two (`docs/specs/2026-09-12-dual-wearable-health-app-design.md:728-740`), §10.1 table row "小人本身" (`:682`), §10.6 sketch table (`:968`) | "Spirit = this morning's four tiers … comes from the same tier as the slope" | The coupling is specified, so decoupling is a specification change, not a bug fix. |
| C10 | `Sources/Insights/CheckIn/FeelCheckInRules.swift:60-62`; `Sources/AppCore/Insights/FeelCheckInService.swift:50-59` | Check-ins (`feel` 1–5, optional `energy` 1–5) are stored as `feelCheckIn` events and become forecast labels as `energy ?? feel` | The only current-energy evidence the app collects is never read by the scene. LP2 owns the label separation; LP4 needs LP2's typed energy record as its source. |
| C11 | Display-tier adjustments: spec §10.1 "显示档" (`docs/specs/2026-09-12-dual-wearable-health-app-design.md:683-684`); `docs/specs/ui-scene-elements.md:25`, `:623-626`, `:674`, `:729`, `:2472-2474` | Low confidence pulls the tier one step toward Steady, "possible" caps it at Steady, "likely" / acute red sets it to Recover; all of these reach spirit through C1 | After Step C they reach only the slope, the seated resting posture (C4, LP4-D9) and, outside the scene, the focus rhythm table (`FocusSessionService.statusTierThisMorning`, `Sources/AppCore/Focus/FocusSessionService.swift:503-506`, unchanged by LP4); spirit ignores them (LP4-D14). Step C's edit of the `ui-scene-elements.md:2472` entry removes only spirit from its list of consumers (four become three: slope, resting pose, focus rhythm). accessoryCircular has no slope, so it no longer shows the morning tier; acute days show there only through weather and the resting pose. |
| C12 | `Sources/AppCore/Settings/MethodsContent.swift:44-45`; `docs/specs/ui-scene-elements.md:5`, `:19`, `:418-434`; spec §1 (`docs/specs/2026-09-12-dual-wearable-health-app-design.md:15`) | The methods page tells users spirit is "energy (this morning's status)" / "精神头（今晨的状态）"; the scene-element reference says spirit "comes from the same tier" as the slope; spec §1 says "精神头是今晨状态" | The user-facing explanation and the design reference encode the coupling outside §10, so Step C must change them with the policy. `MethodsContent.swift:40` also calls the sky an "energy forecast" (精神预报), which matters for the readout name (LP4-D13). |

Already separate (kept): **body** comes from the weekly smoothed age difference (`BodyShapeSmoother`, `SceneComposer.swift:62-68`), and **sky** comes from the two-process forecast timeline (`WeatherForecaster.timeline`, written into `SceneSnapshot.weatherTimeline`; `SceneService.swift` `loadContext`). Their only shared dependency with the slope is the settlement freshness that decides `hasSleepRecord` (`Sources/AppCore/Scene/SceneInputsBuilder.swift:20-53`), which is correct: no main sleep means no forecast.

The Field Notebook home shows four readouts — slope, weather, body age, today's road (`Sources/AppPresentation/Readouts/HomeLayout.swift:115-121`). Spirit and posture have no readout, although D-UI-8 asks for one per picture element (`docs/specs/ui-design-decisions.md:82-94`). Posture shows what the person is doing right now, which they can see for themselves; this design adds a readout for spirit only (LP4-D7) and leaves posture as it is.

## 3. The four quantities after LP4

| Axis | Meaning (user reading) | Quantity | Source | Observation time | Horizon / refresh | Missing → |
|---|---|---|---|---|---|---|
| Body | How the body compares with peers over months | Smoothed weekly risk-equivalent age difference | AgeEngine weekly update → `BodyShapeState` | Weekly update time | Weeks–months; exponential smoothing, half-life 4 weeks | `lockedBody` (calibrating or opted out), unchanged |
| Slope | Today's resistance: how hard to push today | Display tier of this morning's report (R-P7-3) | `DailyReport.displayTier` via `SettlementFacts.effectiveStatusTier` | Settlement of the current cycle | Once per cycle, sticky after first shown | `dashedGround`, gentle angle, unchanged |
| Spirit | How much energy you reported **now** | Current-energy band from an explicit energy answer | LP2 typed energy report (§4) | The answer's `observedAt` | Valid for a declared window, cut by a recorded sleep and the 04:00 scene-day horizon (§4.3) | **Unknown**: neutral figure values, explicit "not noted" wording (§4.4) |
| Sky | Expected energy over the next one to three hours | Weather category from the forecast trajectory R(t) | `WeatherForecaster.timeline` with personal parameters | Snapshot `generatedAt` (issued at refresh) | Transitions precomputed for the day; recomputed after exercise and settlement | `emptySky`, unchanged |

These axes may be correlated — a Recover morning will often come with low reported energy and rain — but none is computed from another. A display may therefore show "steep, rain, high spirits" when the person reports high energy after a nap; this is the intended composable behaviour, not randomisation. Equal frequency of all Cartesian combinations is **not** a goal.

## 4. Current energy: the spirit source

### 4.1 Source

- **Accepted (default, LP4-D1):** an explicit answer to the energy question (today: the optional five boxes on the check-in page, `scene.checkIn.energy.question`, `App/Screens/CheckInSheet.swift:82`), delivered by LP2 as a typed record with `target = energy`.
- **Not accepted by default:** the feel answer (mood; LP2 keeps it separate), session-satisfaction ratings (end-of-session and segment ratings, spec §10.5; they rate the session, not current energy), any wearable-derived value (no validated mapping to the energy scale; LP6/F3 territory), and the forecast itself (that is the sky).
- A report must carry: `value` (1…5), `observedAt` (when the person answered), `availableAt` (when the app had it; equal to `observedAt` for in-app check-ins, later for any future delayed surface), `surface` (app check-in, widget, notification, Live Activity — whatever LP2 records), `questionVersion`, and `recordID` (LP2's stable record identifier; used for the tie-break in §4.3 rule 5).

### 4.2 Band mapping (default, LP4-D5)

Spirit keeps the four existing render vectors (`Sources/SceneEngine/SceneConstants+Scene.swift:67-76`), so no new art is needed:

| Energy answer | Spirit band | Render vector |
|---|---|---|
| 1 | `drained` | `SpiritByTier.recover` |
| 2 | `low` | `SpiritByTier.care` |
| 3 | `steady` | `SpiritByTier.steady` |
| 4, 5 | `high` | `SpiritByTier.go` |

The band names are the ones VoiceOver already uses (`SceneVocabulary.swift:148-152`). Promoting `SpiritBand` from a private enum in SceneRendering to a public SceneEngine type removes the `eyeBrightness` inference (C6).

### 4.3 Freshness and expiry (defaults LP4-D2–D4, LP4-D15)

A report is **valid at time t** when all hold:

1. `availableAt ≤ t` (never shown before the app had it; a late-arriving report is not back-dated into earlier snapshots).
2. `observedAt ≤ t < expiresAt`, where `expiresAt = min(observedAt + validity, cutoffs)`.
3. `validity` default **3 hours** (LP4-D2), a provisional starting value. The sky's "next one to three hours" (spec §10.3) is a forecast horizon, not evidence for how long a self-report stays true; Step B checks it (freshness check below). A late arrival never extends it (it counts from `observedAt`).
4. `cutoffs` (LP4-D4):
   - The start of the first sleep episode (main sleep or nap) that begins after `observedAt` and is **already recorded when the snapshot is composed** — a nap after the report changes the state the report described (LP1). A `SleepRecord` exists only after its episode ends (the scene reads sleeps with `end <= now`, `Sources/AppCore/Scene/SceneService.swift:470`, `:481`), so this cut takes effect at the first recompose after the record reaches the store (any refresh reason, e.g. the next `.postureOrPosition` reload). It never fires in real time at sleep onset. For an overnight main sleep the record arrives after waking, so in practice the 3-hour validity or the horizon ends the report first; the sleep cut matters for naps.
   - The scene-day horizon: the first local 04:00 strictly after `now`, passed in as `SceneInputs.spiritHorizon` (§5.1). It uses the same rule as the widget snapshot horizon (`SceneWidgetPlanner.horizon(after:calendar:)`, `Sources/WidgetCore/SceneWidgetPlanner.swift:19-25`), with the hour moved into SceneEngine as `SceneConstants.Scene.horizonHour` so the app and the widget cannot drift. Together with the candidate window (§5.2), no report crosses into the next scene day.
5. The newest valid report wins (by `observedAt`, then by `recordID`); `CurrentEnergyPolicy.reading` sorts its input itself, so input order does not matter. Reports within 5 minutes of a newer one are treated as corrections and never shown again. This read rule applies only to LP2's typed energy record and deliberately differs from the same-slot overwrite of R-P7-40 (`FeelCheckInRules.effective`, `Sources/Insights/CheckIn/FeelCheckInRules.swift:34-40`; `ForecastCalibrationJob.checkInLabels`): spirit is a point-in-time state, so a 09:00 answer stays the valid reading between 09:00 and 11:00 even after an 11:00 answer in the same slot exists. For live display the two rules agree (the newest available answer wins either way); they differ only when a dedupe would reach across answers that were not yet available at `t` (replays, late arrivals). R-P7-40 still governs the feel summary and the existing forecast labels (LP4-D15).

No fading in the default (LP4-D3): full strength until `expiresAt`, then unknown. A fade (one band toward steady after 90 minutes) is listed as an option; it doubles the number of timeline transitions and needs its own test rows.

**Freshness check (Step B; descriptive; rules committed before any data are read).** From LP2's typed energy records, take same-day pairs of consecutive answers with no recorded sleep episode between them (corrections merged as in rule 5). Report the pair count and, on LP6's three bands (1–2 / 3 / 4–5), the exact-match rate and the mean absolute band error by the earlier answer's age at the later answer: ≤ 90 min, 90 min–3 h, 3–6 h. Compare "hold" (the LP4-D3 default) with "one band toward steady after 90 minutes", and report the share of waking time spirit would show a reported band under 90 minutes, 3 hours and "until the next sleep". Roger revisits LP4-D2 and LP4-D3 with this table before Step C; if there are too few pairs to read, the defaults stand and the count is recorded. LP6's B-persist baseline uses a 6-hour look-back as a forecast baseline, not a display rule; LP6 reports its error by answer age (LP6 §7) so both analyses read the same data.

### 4.4 Unknown and expired

- When no report is valid, spirit is **unknown**. The picture uses the Steady render vector (bit-identical to today's nil-tier picture, so no art or snapshot change for the most common state) and the semantic reading says `unknown` with a reason: `notReported` (no candidate report in the current scene day), `expired` (there was one, but none is valid now; the reading keeps the last report's `observedAt`), or `notAssessed` (placeholders and line-art frames only, §5.4).
- Text surfaces must not call this "steady": VoiceOver says "spirits not noted" (a new `LocalizedCopy` word in `SceneVocabulary`, listed in its catalog as `scene.spirit.unknown`; not a String Catalog key; no digits); the readout says "Not noted" or "Noted 9:10 AM · expired" (§7).
- Whether the picture should also distinguish unknown from a reported 3 ("Okay") is decision LP4-D6. D-UI-7 retired the eye channel from the target art, so in the final art a visual distinction needs either a dedicated neutral pose (art work) or accepting that only text distinguishes them (default). Until the artist's renderer replaces `PlaceholderRenderer`, the placeholder still has this channel: the spark's opacity follows `eyeBrightness` (`PlaceholderFigureStyle.swift:57`, `PlaceholderFigure.swift:27-29`). Because unknown uses the Steady vector, the placeholder spark also looks the same for unknown and a reported 3. Hiding the spark for unknown would be possible only in the placeholder and would end when D-UI-7 is carried out.
- A missing spirit never sets a sketch flag: `SketchFlags` stays the exact image of the report's haze (`ReportSceneConsistencyTests`), because current energy is not part of the daily report.

## 5. Contract changes (additive, versioned)

### 5.1 SceneEngine

New public types (pure, `Sendable`, `Codable`, `Equatable`):

```swift
/// Four spirit bands; the render vectors stay in `SceneConstants.Scene.SpiritByTier`.
public enum SpiritBand: String, Sendable, Codable, CaseIterable, Hashable { case high, steady, low, drained }

/// An explicit current-energy answer as the scene sees it (built by AppCore from LP2's typed record).
public struct CurrentEnergyReport: Sendable, Equatable, Codable {
    public let value: Int              // 1...5
    public let observedAt: Date
    public let availableAt: Date
    public let surface: String         // LP2's surface identifier, opaque to the engine
    public let questionVersion: Int    // LP2's energy-question version; the §4.2 mapping covers only the current 1...5 question
    public let recordID: String        // LP2's stable record id; tie-break in §4.3 rule 5
    public init(value: Int, observedAt: Date, availableAt: Date, surface: String, questionVersion: Int, recordID: String)
}

/// What the figure's spirit means at a given instant.
public struct SpiritReading: Sendable, Equatable, Codable, Hashable {
    public enum Basis: String, Sendable, Codable, Hashable { case morningTier, reported, unknown }
    public enum UnknownReason: String, Sendable, Codable, Hashable { case notReported, expired, notAssessed }
    public let basis: Basis
    public let band: SpiritBand?           // nil when unknown
    public let value: Int?                 // 1...5; reported only (4 and 5 share band .high)
    public let observedAt: Date?           // reported: the answer's time; unknown(.expired): the last report's time; nil otherwise
    public let expiresAt: Date?            // reported only; drives a timeline transition
    public let unknownReason: UnknownReason?
    public init(basis: Basis, band: SpiritBand? = nil, value: Int? = nil, observedAt: Date? = nil, expiresAt: Date? = nil, unknownReason: UnknownReason? = nil)
}

/// How spirit is chosen. `.morningTier` reproduces 3.6.0 exactly.
public enum SpiritPolicy: String, Sendable, Codable { case morningTier, currentEnergy }

/// Pure validity rule of §4.3 (validity, recorded-sleep cut, horizon, correction window).
public enum CurrentEnergyPolicy {
    public static func reading(reports: [CurrentEnergyReport], knownSleepStarts: [Date], horizon: Date?, now: Date) -> SpiritReading
}

/// Scene-day boundary shared by the app and the widget (moved from WidgetCore).
public enum SceneHorizon {
    /// The first local `SceneConstants.Scene.horizonHour` strictly after `date`; the calendar is a parameter, never `Calendar.current`.
    public static func after(_ date: Date, calendar: Calendar) -> Date
}
```

Both structs have explicit public initializers, as every other public SceneEngine struct does (`SceneParameters.swift:30-58`, `SceneSnapshot.swift:26-42`): AppCore builds `CurrentEnergyReport` (§5.2), and AppCore and WidgetCore build `SpiritReading` for line-art frames (§5.4), while Swift's synthesized memberwise initializer is internal. The `= nil` defaults apply only to `SpiritReading`'s optional fields, so the full six-argument form (timeline, below) and the short `SpiritReading(basis: .unknown, unknownReason: .notAssessed)` (§5.4) are both valid; `SceneParameters.spiritReading` keeps its no-default rule. SceneEngineTests use `@testable import`, so they cannot catch a missing `public`; the static review of the macOS-only AppCore and WidgetCore sites (§9, Step A gate) must check it.

`CurrentEnergyPolicy.reading` sorts its input by (`observedAt`, `recordID`); ignores reports with `availableAt > now`, `observedAt > now`, a value outside 1…5 or a `questionVersion` the §4.2 mapping does not cover; and drops corrections. If a valid report remains, it returns `.reported` with band, value, `observedAt` and `expiresAt`. If candidates remain but none is valid at `now` (validity, a recorded sleep or the horizon ended them), it returns `.unknown(.expired)` with `observedAt` = the newest such report's `observedAt`. With no candidates it returns `.unknown(.notReported)` with `observedAt == nil`. A nil `horizon` means no horizon cut. The policy never produces `notAssessed`; only placeholders use it (§5.4).

Field additions:

| Type | Field | Encoding | Init |
|---|---|---|---|
| `SceneInputs` | `currentEnergy: [CurrentEnergyReport]` (candidates of the current scene day, in any order; §5.2), `spiritPolicy: SpiritPolicy`, `knownSleepStarts: [Date]` (starts of recorded sleep episodes, `end <= now`), `spiritHorizon: Date?` (end of the current scene day, §4.3 rule 4; nil = no horizon cut; read only under `.currentEnergy`) | `SceneInputs` is `Codable` but not persisted (built per refresh in `SceneService.writeSnapshot`); still add a hand-written `decodeIfPresent` decoder so test fixtures and any future replay encodings without the keys decode as `[]` / `.morningTier` / `[]` / nil | Defaults `[]`, `.morningTier`, `[]`, nil (fixtures unchanged) |
| `SceneParameters` | `spiritReading: SpiritReading?` | Optional; nil is not encoded, so in Step A a `.morningTier` snapshot encodes byte-identically to 3.6.0 (after Step C's bump, a rollback `.morningTier` snapshot differs from 3.6.0 only in `sceneVersion`) | **No default** — every construction site must pass it, following the `eveningSubtitle` precedent (`Sources/SceneEngine/SceneSnapshot.swift:24-25`). Production (12): `SceneComposer.swift:82` (the producer), `SceneTimelineBuilder.swift:148`, `SceneWidgetPlanner.swift:142,163`, `SceneWidgetPlaceholder.swift:47`, `SceneWidgetEntry.swift:66`, `SceneScreenFrame.swift:18`, `SceneParameters+Frame.swift:8`, `SceneSamples.swift:42`, `UITestReadouts.swift:298`, `SceneWidgetPreviews.swift:26,31`. Tests (15 calls in 11 files): SceneEngineTests `TimelineTests` ×5, `EveningSubtitleTests`, `SceneSnapshotCodecTests` (Linux-compiled); `WidgetCoreTests/TestSupport`; `SceneRenderingTests/PlaceholderFootingTests`; AppCoreTests `DebugDigestTests`, `SceneScreenFrameTests`, `NotificationTests`; AppPresentationTests `SceneScreenModelTests`, `Readouts/ReadoutFixtures`, `Readouts/RoadAndChartTests` (macOS only). All pass `spiritReading: nil` in Step A. |
| `SceneConstants.Scene` | `horizonHour = 4`, moved from `WidgetCoreConstants.horizonHour` (`Sources/WidgetCore/WidgetCoreConstants.swift:13`), following the `eveningEntryHour` precedent (`SceneConstants+Scene.swift:98`) | — | `WidgetCoreConstants.horizonHour` becomes an alias and `SceneWidgetPlanner.horizon(after:calendar:)` calls `SceneHorizon.after`; widget behaviour unchanged |
| `SceneSnapshot` | none | — | — |

Composition (`SceneComposer.compose`):

- `.morningTier`: unchanged; `spiritReading` = nil (legacy meaning); the new inputs are ignored.
- `.currentEnergy`: slope as today; `reading = CurrentEnergyPolicy.reading(reports: inputs.currentEnergy, knownSleepStarts: inputs.knownSleepStarts, horizon: inputs.spiritHorizon, now: inputs.now)`; `spirit` = render vector of `reading.band ?? .steady`; `spiritReading` = `reading`. The slope's missing state no longer touches spirit. The composer still reads no wall clock and no calendar (`SceneComposer.swift:5`): the horizon arrives as a value.

Timeline (`SceneTimelineBuilder`): when `base.spiritReading?.expiresAt` lies in `[from, until]`, it joins `candidateTimes` (`SceneTimelineBuilder.swift:123`), and `parameters(at:)` returns the Steady vector with `SpiritReading(basis: .unknown, band: nil, value: nil, observedAt: base.spiritReading?.observedAt, expiresAt: nil, unknownReason: .expired)` from that instant, so the expired entry keeps the last report's time. Widgets therefore drop an expired report on time without the app waking (the same mechanism as weather transitions). The entry cap (48) is unaffected in practice: at most one expiry per snapshot.

Versioning: Step A adds the types and the moved horizon constant with `.morningTier` as the only production policy; output is bit-identical, so **no version bump** (only API is added). Before any Step A type change, a separate commit records the `.morningTier` composer fingerprint and the literal `SceneSnapshotCodec` bytes on the unchanged 3.6.0 code (test 1); Step A must pass them unchanged. Step C switches production to `.currentEnergy`: that changes `SceneParameters.spirit` for every reported or unknown-while-tier-known case, so SceneEngine goes to **3.7.0**. The Step C commit states why, adds a `.currentEnergy` composer fingerprint next to the pre-Step-A one, updates the version expectation (`Tests/SceneEngineTests/SceneEnginePackageTests.swift:8`), and changes the tests that assert the coupling today: `Tests/SceneEngineTests/SceneComposerTests.swift:64-79` and `Tests/AppCoreTests/ReportSceneConsistencyTests.swift:62-71` (§8). The forecast fingerprint (`SleepDebtTermTests`) is unaffected.

### 5.2 AppCore

- `SceneService` gains an injected `currentEnergy: @Sendable (Date) async -> [CurrentEnergyReport]` and `spiritPolicy: @Sendable () -> SpiritPolicy`, following the existing `forecastParameters` / `actionLines` injection (`Sources/AppCore/Scene/SceneService.swift:74-75`). Defaults: `{ _ in [] }` and `{ .morningTier }`. `writeSnapshot` passes them into `SceneInputs` (`SceneService.swift:558-575`) together with `knownSleepStarts` (starts of sleep records with `end <= now` that begin after the earliest candidate report, from the sleeps `loadContext` already reads) and `spiritHorizon = SceneHorizon.after(now, calendar: calendar)`, computed with the service's injected calendar as it already computes `eveningEntryAt` (`SceneService.swift:583`).
- The composition root reads LP2's typed energy records with `dayStart ≤ observedAt ≤ now` and `availableAt ≤ now`, where `dayStart` is the latest local 04:00 at or before `now` (one scene day before `spiritHorizon`, computed with the calendar). This is the scene day, not the calendar day: a 22:30 report stays a candidate after midnight until the 04:00 cut, and a 03:00 report is no longer a candidate after 04:00. Reports inside the day stay in the input after they expire, so the reading can say `expired` and the Energy detail can list them.
- From Step C (not in Step B; see the shadow bullet below), after a check-in with an energy answer, the root asks the scene service to refresh through a new `ReloadBudget.Reason.checkIn` (additive case; `Sources/AppCore/Scene/ReloadBudget.swift:17-24`). Budget rule (LP4-D16): a hard cap of 3 per local day (`AppCoreConstants.Reload.dailyCheckInCap = 3`), enforced in `permit` like `.settlement`, with a new row in the `ReloadBudget` doc table (`ReloadBudget.swift:6-10`). A feel-only check-in requests no reload. A check-in over the cap still writes the snapshot, so the app picture updates at once, and the next permitted posture or settlement reload carries it to the widget. The existing caps already allow 27 reloads a day (posture 24 + settlement 3) before the uncapped session, exercise and age-line reasons, and the spec's ≤ 30/day (§10.6, spec `:960`) is a soft target that `dailyTotalTarget` only logs. Step C's spec edit lists "check-in ≤ 3/day" and restates the total (≤ 33/day, still inside WidgetKit's 40–70); the reason, its cap and its tests land in the same Step C commit, so the code's reload reasons match spec §10.6 at every step.
- No new reload reason is needed for nap records: the existing posture/position and settlement refreshes recompose, and that recompose applies the sleep cut (§4.3 rule 4). A dedicated refresh when a nap record arrives is an open option, not the default.
- `DebugDigest` prints the reading (basis, band, value, observed, expires) with a new pure `DebugDigest.spiritReadingRows(_ reading: SpiritReading?, timeZone: TimeZone) -> [DebugRow]` ("—" for nil fields). From Step C, `sceneRows` uses it for `snapshot.base.spiritReading`, next to the existing spirit numbers.
- Step B (shadow): the snapshot still carries `spiritReading == nil` (`.morningTier`), and `DebugDigest` only formats what it is given (it reads neither the store nor the clock, `Sources/AppCore/Diagnostics/DebugDigest.swift:7`), so the debug page computes the reading on demand. `SceneService` gains `shadowSpiritReading(at now: Date) async throws -> SpiritReading`: it builds the same `currentEnergy`, `knownSleepStarts` and `spiritHorizon` inputs as `writeSnapshot`, through one shared private helper, and returns `CurrentEnergyPolicy.reading(...)`. It writes no snapshot and no event and requests no reload. `AppEnvironment.debugReport()` (`App/Debug/AppEnvironment+Debug.swift:15`, DEBUG only) calls it and shows `spiritReadingRows` below the scene rows, labelled as a shadow. Step B adds no reload reason and requests no refresh after a check-in: under `.morningTier` a check-in cannot change the picture. No displayed change.

### 5.3 AppPresentation

- New pure `Readouts/SpiritReadout.swift`: `State = .reported(band, value, observedAt, expiresAt) | .expired(lastObservedAt) | .notReported | .legacy` derived from the **drawn** snapshot's reading at the display time, as `SlopeReadout` and `WeatherReadout` already do (`Sources/AppPresentation/Home/HomeReadoutsModel.swift:123-152`: the picture is the referee). `.reported` takes band, value, `observedAt` and `expiresAt` from the reading; `.expired` takes `lastObservedAt` from `reading.observedAt` when `basis == .unknown && unknownReason == .expired`.
- `HomeLayout.Entry` gains `.energy` if LP4-D7 is accepted (position after weather; hidden in session stages like the slope).
- Strings for `home.energy.*` / `detail.energy.*` go in via `tools/strings.py add` (numbers only through placeholders).
- The VoiceOver word for unknown spirit is not a String Catalog key. It goes into `SceneVocabulary` (`Sources/SceneRendering/SceneVocabulary.swift`) as `Words.spiritUnknown = LocalizedCopy(en: "spirits not noted", zhHans: …)` and into `SceneVocabulary.catalog` as `CopyEntry("scene.spirit.unknown", Words.spiritUnknown)`, alongside the four existing spirit words. `SceneVocabularyTests.catalog` checks it, and its expected count goes from `… + 4 + 5` to `… + 4 + 1 + 5` (`Tests/SceneRenderingTests/SceneVocabularyTests.swift:118`). Adding it to `Shared/Localizable.xcstrings` instead would make `tools/strings.py check` report a dead key, because SceneRendering is not one of its scanned source folders (`tools/strings.py:37`).
- `SceneVocabulary.accessibilityLabel(for:language:)` picks the spirit word from `parameters.spiritReading` when it is present: the band's word when `reading.band` is set, and `Words.spiritUnknown` when `basis == .unknown`. When `spiritReading == nil` (legacy snapshots, snapshots composed under the `.morningTier` policy, `SceneWidgetEntry.gallery`, `SceneSamples`) it falls back to `spiritWord(parameters.spirit, language:)` (`SceneVocabulary.swift:52`), whose `eyeBrightness`-nearest inference is kept only for that path. `spiritWord(_ spirit: Spirit, language:)` keeps its signature, so its callers in `SceneVocabularyTests.swift:80,88,108` are unchanged; a band overload `spiritWord(_ band: SpiritBand, language:)` is added once `SpiritBand` is public (Step A).

### 5.4 Widget snapshot and widget

- Payload contract: `SceneSnapshotCodec` (CanonicalJSON) unchanged; the new optional key appears only in `.currentEnergy` snapshots. The widget process decodes both old and new payloads.
- `SceneWidgetPlanner` copies the new field in its two hand-built `SceneParameters` (`SceneWidgetPlanner.swift:142,163`); the expiry transition comes from `SceneTimelineBuilder.entries`, which the planner already uses. Its horizon helper delegates to `SceneHorizon.after` (§5.1), with identical behaviour.
- Line-art frames keep `spiritReading == nil` in Steps A and B and carry `SpiritReading(basis: .unknown, unknownReason: .notAssessed)` from Step C, so VoiceOver on a frame that shows no data never says "steady". This covers `SceneWidgetPlaceholder.parameters` (every reason, including locked and stale) and the in-app twin `SceneScreenFrame.noData` (`Sources/AppCore/Scene/SceneScreenFrame.swift:18`; no snapshot yet, locked, pending entitlement). `noDataParameters` derives from `noData`, so the first-run and pending-entitlement home picture inherit the reading. `SceneWidgetEntry.gallery` and `SceneSamples` are illustrations, not anyone's data, so they keep `spiritReading == nil` (legacy word).

### 5.5 Storage

No schema change. Snapshot rows store the encoded payload in an existing `Data` column; LP2 owns the typed energy events (additive event kinds). The App Group defaults gain no keys (policy is a build/composition constant until LP4-D11 says otherwise).

## 6. Composition examples (target behaviour under `.currentEnergy`)

| Context | Body | Slope | Spirit | Sky |
|---|---|---|---|---|
| Recover morning; nap 13:30–14:00; energy 5 at 14:40 | Weekly shape | Steep (sticky for the cycle) | High until 17:40, then unknown | Forecast as computed (LP1 may improve it after the nap) |
| Go morning; no answer today | Weekly shape | Flat | Unknown (neutral vector, "not noted") | As computed |
| Provisional settlement (dashed); energy 2 at 07:50 | Locked if calibrating | Dashed, gentle | Low until 10:50 | As computed (sleep record present) |
| Travel day | Weekly shape | Dashed (not assessed) | As reported | As computed |
| Likely / acute-red morning; energy 5 at 10:00 | Weekly shape | Steep (Recover) | High until 13:00, then unknown; seated ≥ 10 min still rests (LP4-D9, LP4-D14) | As computed |
| Energy 4 at 21:30; main sleep 23:10–06:50 (record exists only after waking) | — | — | High until 00:30 (validity). The sleep is not recorded until it ends, so it cannot cut the reading; harmless, because the person is asleep | — |
| Energy 4 at 12:00; nap 13:00–13:30, recorded 13:40; next refresh 13:45 | — | — | High until the 13:45 refresh, then unknown (expired; `expiresAt` cut to 13:00, applied after the fact) | As computed |
| Energy 4 at 22:30; app reopened at 00:30 | — | — | High until 01:30 (still a candidate after midnight; the scene day ends at 04:00) | — |
| Energy 3 at 02:30 (awake late) | — | — | Steady until 04:00 (horizon cut), not 05:30 | — |
| Energy 1 answered in the widget at 09:00 but synced at 09:40 (future surface) | — | — | Drained from 09:40 until 12:00 (validity counts from 09:00) | — |

## 7. Surfaces: mixed states, expired reports, missing axes

| Surface | Mixed state (e.g. steep + high spirits) | Expired report | Spirit unknown | Other axis missing |
|---|---|---|---|---|
| Home picture (taped scene, `App/Home/HomePage.swift:99-107`) | Steep road, head up, light step | Figure returns to neutral at `expiresAt`: `SceneSchedule` takes its transition times from `SceneTimelineBuilder.entries` (`Sources/SceneRendering/SceneSchedule.swift:34-39`), so the expiry entry wakes the picture and the idle readouts with no extra code | Neutral vector | Unchanged rules: dashed ground, empty sky, sketch figure, locked body — independent of spirit |
| Readout entries (LP4-D7: new "Energy" entry) | Slope entry says "Steep slope · Recover"; Energy entry says "Full of energy · noted 2:40 PM" with "until 5:40 PM" | "Noted 9:10 AM · expired" (ink-3, no value) | "Not noted today" with the "How do you feel?" link as the action | Each entry keeps its own "Not yet" logic; an unknown energy entry never disables slope or weather |
| Detail pages | No `detail.slope.*` string ties the figure to the tier, so the slope detail needs no change; the methods page's sentence (`MethodsContent.swift:44-45`, "energy (this morning's status)") is rewritten instead (C12). Energy detail lists the scene day's reports (time, value, surface), the validity rule in one sentence and why the figure looks the way it does | Shows the last report struck through as expired | Explains that spirit only follows answers to the energy question | Slope detail "why it waits" unchanged |
| Widget (systemSmall/Medium, accessoryRectangular, accessoryCircular) | Same parameters as the app (same expansion); accessoryCircular's figure shows the reported spirit. accessoryCircular has no slope, so after Step C it no longer shows the morning tier; acute days show there only through weather and the resting pose (C11) | Expiry entry precomputed; works with the app asleep | Neutral; VoiceOver "spirits not noted" | Unchanged; stale snapshot after 04:00 → existing stale placeholder (unknown spirit) |
| accessoryInline | Unchanged (weather symbol + slope word) | — | — | — |
| Live Activity / Dynamic Island | Unchanged: pose figure only, no spirit channel (`Widget/LiveActivity/`). Session ratings stay session satisfaction (LP2) and do not set spirit (LP4-D1) | — | — | — |
| Locked / pending entitlement | Line-art placeholder; no readouts (`HomeLayout.layout`, `.locked`). From Step C the frame's reading is `unknown(.notAssessed)` (§5.4), so VoiceOver never says "spirits steady" there | — | — | — |

## 8. Test plan

SceneEngine (Linux-capable):

1. `.morningTier` goldens, recorded before Step A: in a separate commit before any type change, still at SceneEngine 3.6.0 (`77d408c` code), record two goldens from the unchanged code, following the `ForecastVersionParityTests` precedent (`Tests/SceneEngineTests/SleepDebtTermTests.swift:172-210`, recorded on the old code before the change). (a) An FNV-1a 64 composer fingerprint over a named grid of `SceneFixtures` inputs (status tier go/steady/care/recover/nil, provisional, travel, session versus no session), hashing the canonical JSON bytes (`SceneSnapshotCodec`) of each composed snapshot and of its `SceneTimelineBuilder.entries` over a fixed window. It is recorded on macOS; on Linux it joins the known bitwise-fingerprint failures. (b) The literal bytes (hex or base64) of `SceneSnapshotCodec.encode` for the `SceneSnapshotCodecTests.snapshot` fixture. Step A must reproduce both unchanged, with the new `SceneInputs` fields at their defaults and `spiritReading: nil`, and (b) must also decode to an equal value. The existing `bytesMatchLegacyEncoder` (`SceneSnapshotCodecTests.swift:31`) serialises the current type on both sides, so it pins only the encoder configuration and is not parity evidence. Step C adds a `.currentEnergy` fingerprint next to (a), and its `.morningTier` rollback case must still match (a) apart from `sceneVersion`.
2. Independence matrix: for every slope state (4 tiers + nil) × every reading (bands × reported, expired, notReported), `.currentEnergy` gives `slopeTier` from the tier only and `spirit` from the reading only.
3. `CurrentEnergyPolicy` table: boundaries (`now == observedAt`, `now == expiresAt` exclusive); `availableAt > now` ignored; late arrival does not extend; sleep cut by a recorded main sleep and by a recorded nap; a sleep start that is not passed in (episode not yet recorded) does not cut; horizon cut (a report at 02:30 with `spiritHorizon` 04:00 expires at 04:00, not 05:30); nil horizon means no horizon cut; correction window; newest wins; input order irrelevant; out-of-range values and unknown `questionVersion` rejected; future-dated `observedAt` ignored; `value` carried; a report that expired before `now` yields `unknown(.expired)` with its `observedAt`; `notReported` leaves `observedAt` nil.
4. Timeline: an expiry inside `[from, until]` yields exactly one extra entry with neutral spirit and `unknown(.expired)` carrying the base reading's `observedAt`; expiry outside the window adds nothing; dedupe and `maxEntries` unchanged.
5. Codec: a 3.6.0 payload (the literal bytes recorded in test 1(b)) decodes with `spiritReading == nil` and expands identically; a 3.7.0 payload round-trips, including the optional `value` key; CanonicalJSON key order stable.
6. Property: no Cartesian forcing — the spirit band is a function of the energy reports, the recorded sleep starts, the horizon and `now` only.
7. `SceneHorizon.after` gives the same instants as the old `SceneWidgetPlanner.horizon(after:calendar:)`, including across daylight-saving changes; the existing planner tests pass unchanged.

SceneRendering: `SceneVocabulary` reads the band; the unknown word is in `SceneVocabulary.catalog` in both languages (`SceneVocabularyTests.catalog`: count `… + 4 + 1 + 5`, both languages, no digits, forbidden lists). Strings: `UIStringCatalogTests`, `ReadoutCatalogTests` and `python3 tools/strings.py check` cover only the `home.energy.*` / `detail.energy.*` keys.

AppCore (macOS):

- `SceneService` wiring with a fake energy source: energy answer → reported; feel-only → unknown; expired at refresh; report after a nap; travel day.
- `spiritHorizon` equals `SceneHorizon.after(now, calendar:)` with the injected calendar; `knownSleepStarts` come only from records with `end <= now`, so replays cannot see future sleeps.
- Candidate window: a 22:30 report recomposed at 00:30 is still reported until 01:30; a 03:00 report recomposed at 05:00 is not a candidate (`notReported`).
- `ReportSceneConsistencyTests` changed in Step C: `compose` passes `spiritPolicy: .currentEnergy` (no reports), and `sceneEqualsReport` keeps slope = report display tier and `SketchFlags` = haze mapping. It drops `scene.spirit == SpiritMapper.spirit(for: report.displayTier)` (`:71`) and instead asserts that, for every tier and haze case, spirit is the Steady vector with `spiritReading` basis `.unknown` / `.notReported`, independent of `displayTier`. The suite doc (`:10-11`) and the `@Test` title (`:62-63`) drop "精神头同档". One explicit `.morningTier` case pins the legacy coupling for rollback.
- Reload reason `.checkIn` (Step C): permitted and counted; the 4th on the same local day is refused while the snapshot is still written; the day rollover resets the count; a feel-only check-in requests no reload.
- The shadow step leaves snapshots byte-identical.
- `shadowSpiritReading(at:)` (Step B) equals the `spiritReading` that a `.currentEnergy` compose gives for the same fake inputs, writes no snapshot and no event, and uses no reload budget; a Step B check-in requests no reload.
- `DebugDigest.spiritReadingRows` table: reported (band, value, observed, expires), expired (last `observedAt`), notReported (no times), nil (every field "—").
- `SceneScreenFrame.noDataParameters(at:session:)` carries `unknown(.notAssessed)` from Step C, and its accessibility label contains the unknown word rather than "spirits steady".

AppPresentation: `SpiritReadout` table tests (value carried; `.expired` takes `lastObservedAt` from the reading); `HomeLayout` rows with `.energy`; `HomeReadoutsModel` reads the drawn snapshot only.

WidgetCore: planner timeline contains the expiry entry; stale and locked placeholders carry unknown from Step C; `gallery` keeps nil; field copies keep `spiritReading`; `WidgetCoreConstants.horizonHour` equals `SceneConstants.Scene.horizonHour`.

UI tests and tour (Mac round): new launch scenarios `homeMixedAxes` (steep + high spirits), `homeSpiritExpired`, `homeSpiritUnknown`; light and dark screenshots; accessibility audit of the Energy entry and VoiceOver label.

## 9. Migration and versioning plan

| Step | Content | Output change | Version | Gate |
|---|---|---|---|---|
| A | Pre-commit: record the test 1 goldens at 3.6.0 (`77d408c` code, no source change); then types, optional fields, `.morningTier` default, `SpiritBand` promotion, `SceneHorizon` and the moved horizon hour, `spiritReading: nil` at every construction site and test fixture (§5.1), tests 1, 5, 7 | None (bit-identical) | none | Test 1 goldens recorded before the type changes still pass (the fingerprint against its macOS value); Linux tests (SceneEngine, SceneEngineTests); static review of the macOS-only sites listed in §5.1; Mac round building the app, the widget and every test target |
| B | LP2 energy source wired; on-demand shadow reading on the debug page (`SceneService.shadowSpiritReading`, `DebugDigest.spiritReadingRows`; no refresh or reload on check-in, §5.2); freshness check (§4.3) | None displayed | none | LP2 merged; Mac round |
| C | Policy `.currentEnergy`; Energy readout and detail; strings and the `SceneVocabulary` unknown word; `ReloadBudget.Reason.checkIn` with `AppCoreConstants.Reload.dailyCheckInCap = 3`, its `ReloadBudget` doc-table row, the root's refresh after an energy check-in and its tests (§5.2, LP4-D16); spec §1/§10.1/§10.2/§10.6 (including §10.6's reload sum, in the same commit); methods page (`MethodsContent.swift:44-45`); `docs/specs/ui-scene-elements.md` spirit, off-signal, acute and confidence entries (C11, C12); D-UI note | Yes | SceneEngine 3.7.0 + fingerprints | Roger's decisions LP4-D1–D16; Mac round with UI tests |

- Old snapshots in the store or the widget decode as legacy (`spiritReading == nil`) and are replaced at the next refresh; nothing is migrated in place.
- Rollback is a policy switch back to `.morningTier` (a constant in the composition root), not a data migration.
- LP3's issued-forecast records and LP6's candidate models are unaffected: spirit is display semantics, not a forecast. LP3 should still record the displayed spirit reading as **exposure** when an energy answer is collected (§10). Step C does change how people answer: it adds an Energy entry with a check-in action, the figure echoes the answer, and LP4-D8 may raise prominence. Ship Step C before LP6 enrolment; otherwise its rollout, or any later change to the energy question's placement or prominence, starts a new LP6 evaluation block (LP6-Q10), and LP4-D8 changes wait until the trial ends (LP6-Q8).

## 10. Risks

1. **Spirit is unknown most of the time.** The energy question is optional and check-ins are sparse, so the figure may look neutral on most days. Measure the report rate in Step B before C; LP4-D8 offers making the energy question more prominent.
2. **Exposure bias.** A displayed spirit or sky can influence the next answer. LP2/LP3 should store what was displayed at answer time so LP6 can stratify.
3. **Unknown vs "Okay" look identical** in the default (LP4-D6). Text surfaces disambiguate; the picture does not.
4. **Copy-site drift.** Twelve production `SceneParameters` construction sites (eleven besides `SceneComposer`) and 15 test calls in 11 files exist (§5.1). The no-default init turns a missed site into a compile error. Only `SceneComposer`, `SceneTimelineBuilder` and the three SceneEngineTests files compile on Linux; the other 10 production sites and 8 test calls compile only on macOS, so static review plus a Mac round building every target, test targets included, are required.
5. **Reload budget.** From Step C, check-in refreshes add reloads; `.checkIn` is capped at 3 per local day (LP4-D16) and visible in `sceneReload` events.
6. **Specification drift.** Spec §1 and §10.2 state the coupling (C9, C12), and the methods page and the scene-element reference repeat it (C11, C12). Step C must update spec §1, §10.1, §10.2, §10.6, `MethodsContent.swift:44-45` and the listed `ui-scene-elements.md` entries in the same commit.
7. **Privacy.** The energy value itself is not displayed on widgets (only posture); `SpiritReading.value` travels in the snapshot payload (App Group) but widgets do not render it. The Energy readout shows a value and time and should be `.privacySensitive()` like the age line.

## 11. Decisions for Roger (recommended default in bold)

1. **LP4-D1 Spirit source:** **only explicit answers to the energy question**; alternatives: also the feel answer, also session ratings.
2. **LP4-D2 Validity window:** **3 hours from `observedAt`** (provisional; revisit with the Step B freshness table, §4.3); alternatives: 90 minutes, until the next sleep.
3. **LP4-D3 Fade:** **none** (full strength, then unknown; provisional, as LP4-D2); alternative: one band toward steady after 90 minutes.
4. **LP4-D4 Expiry cuts:** **the next recorded sleep episode (main or nap) and the 04:00 scene-day horizon**. A sleep cuts the report only from the first refresh after its completed record is in the store, so in practice it shortens reports before naps, never a main sleep in progress.
5. **LP4-D5 Band mapping:** **1 drained, 2 low, 3 steady, 4–5 high** (existing four render vectors).
6. **LP4-D6 Unknown in the picture:** **Steady render vector; only text says "not noted"**; alternative: a dedicated neutral pose from the artist. (Until the artist's renderer replaces the placeholder, the placeholder's spark still follows `eyeBrightness`; unknown and a reported 3 both use the Steady vector, so the spark looks the same for both.)
7. **LP4-D7 Home readout:** **add a fifth entry "Energy" after Weather** (D-UI-8 asks for a readout per picture element; posture stays without one, §2); alternatives: no entry, or a line under "How do you feel?".
8. **LP4-D8 Check-in prominence:** **keep the energy question optional for now; revisit after Step B measures the answer rate** (during an LP6 trial, see LP6-Q8 and LP6-Q10); alternative: ask energy first.
9. **LP4-D9 Resting posture:** **keep it tied to the slope tier (Recover)**; alternative: also rest when spirit is drained.
10. **LP4-D10 Fallback when no report:** **unknown** (no fallback to the morning tier, per LP4 acceptance criteria); alternative: legacy tier-coupled spirit labelled "from this morning".
11. **LP4-D11 Rollout:** **ship Steps A and B first, switch policy in Step C after the Mac round** (before LP6 enrolment, §9).
12. **LP4-D12 Live Activity:** **no spirit channel** (pose only, as today).
13. **LP4-D13 Naming:** **picture axis stays "spirit"; the readout is called "Energy"**. Naming clash: `MethodsContent.swift:40` and the scene-focus settings already call the sky the "energy forecast" (精神预报), and `:44` uses "energy" for spirit; Step C must word the readout and those strings so the readout stays distinct from the sky's forecast.
14. **LP4-D14 Acute and off-signal days on the figure:** **no override** — likely / acute red and possible keep acting through the slope and the resting posture only, and spirit follows reports alone (§3, LP4-D10); alternative: while likely / acute red is active, cap spirit at `low` even when a higher energy is reported, and say so in the readout.
15. **LP4-D15 Correction rule:** **5-minute correction window for the typed energy record; R-P7-40 slot overwrite unchanged for the feel summary and existing labels** (§4.3 rule 5); alternative: apply R-P7-40 slot overwrite to the spirit source too.
16. **LP4-D16 Check-in reload budget (from Step C):** **hard cap of 3 per local day; over the cap the snapshot is still written and the next permitted reload carries it** (§5.2); alternative: always permitted and counted, like `sessionStart`, with ≤ 30/day kept as a soft target.

## Addendum, 30 October 2026: LP4-D10 changed to predicted; Steps A and B built

**Decision (Roger, 30 October 2026):** "even predicted attributes must fit the user's body, so using it feels magical." **LP4-D10 changed to predicted:** when no energy answer is valid, spirit is predicted from the body instead of unknown — the two-process forecast's current value R(now) (sleep pressure, circadian rhythm, completed naps per LP1, sleep debt, workouts) with the person's forecast parameters, marked `source: .predicted` so text surfaces can say "estimated". A fresh explicit energy answer (LP4-D1, validity LP4-D2/D4, corrections LP4-D15) overrides the prediction. Roger may still choose "unknown": the fallback is one constant, `CurrentEnergyPolicy.fallback` (`.predicted`; `.unknown` restores the original default). All other decisions take the recommended defaults (LP4-D1–D9, D11–D16). **Step C (the switch) waits for Roger's explicit go after he has seen the shadow reading and the freshness table.**

**Predicted band rule** (`CurrentEnergyPolicy.predictedTimeline`, constants in `SceneConstants.Scene.CurrentEnergy`): R on the sky's 5-minute grid from the wake time, with the sky's θ and hysteresis h, state carried like the sky's rain. Trough (low or drained) enters at R ≥ θ + h and leaves only below θ − h — exactly the sky's rain rule, so the figure is low or drained exactly when it rains, and a clear sky implies high spirit. Outside the trough: high below θ − h, steady otherwise. Inside it: drained at a second line θ_d = θ + 0.08 (= θ + 4h) with the same hysteresis (a ruling of this lane, confidence low; θ_d follows the person's calibrated θ). With the initial parameters an 8 h night reads high until about 12:55, steady through the post-lunch dip, briefly high around 18:00, low from 20:00 and drained from about 21:15; a 7 h night turns the dip into low (13:50); a 5 h night is low from 11:20; a 3 h night is drained all day; a nap after a 6 h night stays low for its inertia and reads high by 16:40. The prediction exists only when the sky is drawn (same forecast inputs, same `hasSleepRecord` gate).

**Built (Steps A and B, no visible change, no SceneEngine version bump):**

- SceneEngine: `CurrentEnergyPolicy` (reading and predicted timeline), `SpiritReading` {source reported / predicted / unknown, band, value, observedAt, expiresAt, noReport, lastReportAt}, `SpiritBand`, `SpiritPolicy`, `SpiritTransition`, `CurrentEnergyReport`, `SceneHorizon` with `SceneConstants.Scene.horizonHour` (the widget's horizon now delegates to it), and `CurrentEnergyFreshness` (the §4.3 freshness check, rules fixed in code). `SceneInputs` gains `spiritPolicy` (default `.morningTier`), `currentEnergy`, `knownSleepStarts`, `spiritHorizon` and `predictedSpirit`, additive in code and encoding. `SceneComposer` keeps the coupled mapping under `.morningTier` and draws the reading only under `.currentEnergy`.
- AppCore: every refresh builds those inputs from stored check-ins (the explicit `energy` field — the same value LP2 stores as the `.energy` label and LP3 reads as `EnergyResponse`; `questionVersion` stamped 1), recorded sleep starts and the same forecast the sky uses, and keeps the last snapshot's reading in memory (`SceneService.shadowSpiritReading()`; formatted by `DebugDigest.spiritReadingRows`). lr-inspect prints the freshness table as section 6e.
- Test 1 (golden): a hash of 90 composed snapshots recorded on `42d4441` before any type change; the grid avoids libm, so it is platform-independent. With every new input populated the default policy reproduces it.

**Deviations from §5, for Step C to pick up:**

1. `SpiritReading` has `source` instead of `basis` (no `morningTier` case: under `.morningTier` there is no reading) and adds `noReport` and `lastReportAt`, because a predicted reading needs both its own start time and the expired answer's time.
2. `SceneParameters.spiritReading` is not added yet: under `.morningTier` it would always be nil, and its twelve construction sites include `App/` and `Widget/` files other lanes were editing. Step C adds it together with the switch.
3. The shadow reading is the last written snapshot's, kept in memory, instead of an on-demand recompute: it cannot diverge from the snapshot's inputs and needs no second read path. The debug page in `App/` does not show it yet.
4. Step C's timeline needs both the report's `expiresAt` and the predicted transitions: the snapshot should carry the predicted timeline (`spiritTimeline`, like `weatherTimeline`) so widgets change spirit on time with the app asleep.

**Step C would switch:** `spiritPolicy: .currentEnergy` in the composition root (one argument of `SceneService.init`); `SceneParameters.spiritReading` and the snapshot's predicted timeline with their timeline transitions; the Energy readout ("estimated" for `.predicted`), the VoiceOver words (including unknown); `ReloadBudget.Reason.checkIn` (LP4-D16); spec §1/§10.1/§10.2/§10.6, the methods page and the scene-element reference; SceneEngine version, fingerprints, and the tests that pin the coupling (§5.1, §8).

**Step C evidence (31 October 2026, no visible change, no SceneEngine version bump):** before Roger switches spirit to "predicted from the body", each check-in records what the figure would have shown, and lr-inspect compares it with the energy then answered.

- Every scene snapshot carries the reading's inputs undrawn (`SceneSnapshot.currentEnergyInputs`, `CurrentEnergyInputs`: the scene day's answers, recorded sleep starts, the 04:00 horizon and the predicted timeline gated by the sky). This also gives Step C the snapshot timeline of deviation 4. The policy's rules carry their own version (`SceneConstants.Scene.CurrentEnergy.rulesVersion`, 1), because changing them in shadow moves no engine version.
- The check-in's exposure, taken when the check-in opens from the picture Home draws, adds the shadow spirit (`CheckInExposure.shadowSpirit`): the drawn snapshot's reading at the opening (source reported / predicted / unknown, band, the earlier answer and its times), the body's prediction alone and the rules version. It reads only what that snapshot knew, so the answer being given (stored after the opening) and anything recorded later never take part. Older check-ins, line art, the locked picture and snapshots without the inputs record none.
- `SpiritShadowEvaluation` (Insights, `lp4-spirit-shadow 1.0.0`; the rules were fixed in code before any answer was read) pairs each explicit energy answer with its shadow reading and with the morning-tier spirit the figure wore, on the same answers. It reports, per source and for the Step C picture and the body's prediction alone, exact matches on LP4-D5's bands, the mean ordinal error, the bias and the confusion table; a group is readable from 20 pairs. lr-inspect prints it as section 6f, after the freshness table (6e).

## Addendum, 10 November 2026: Step C built

Roger's go: [picture-combinations plan](2026-11-10-picture-combinations-plan.md) §3 (item 1). Built on a work branch, not yet
validated on the Mac and not shipped: before it ships, the Mac round, then the reading of lr-inspect section 6f on Roger's store
(plan §3 step 1; if the Step C picture is not at least as close to the answers as the morning tier, the numbers go to Roger first).
The open choices keep their defaults: validity 3 hours cut by a recorded sleep and the 04:00 scene day (LP4-D2–D4), the band
mapping 1 / 2 / 3 / 4–5 (LP4-D5), the fallback `.predicted` (30 October), no fade (LP4-D3).

**What switched.** The composition root composes with `SpiritPolicy.currentEnergy` (`App/AppEnvironment.swift`; `.morningTier`
there is the rollback). SceneEngine 3.11.0: `SceneParameters.spiritReading` (the drawn reading; nil under `.morningTier`),
`SettlementFacts.isAcuteStrain`, `CurrentEnergyInputs.ceiling`, `drawnReading(at:)` and `changeTimes(from:until:)`,
`SpiritReading.uncappedBand`, `capped(at:)` and `notAssessed`; the expansion draws the reading at every entry and adds its change
instants. AppCore: `SceneInputsBuilder.isAcuteStrain` (the report's sustained tier is Recover), `ReloadBudget.Reason.checkIn` with
`AppCoreConstants.Reload.dailyCheckInCap = 3` (`dailyTotalTarget` 33), `TriggerHub.checkInRecorded(withEnergy:)`, the no-data
frame's `notAssessed` reading, the debug page's one-line reading. Surfaces: the Energy entry and page (`SpiritReadout`,
`HomeLayout.Entry.energy`, after the weather, idle only), VoiceOver (`SceneVocabulary.spiritWord(for:language:)` and the unknown
word), the widgets and lock-screen families through the same expansion and label, the widget placeholder's `notAssessed`
reading. The Live Activity has no spirit channel (LP4-D12) and is unchanged. Spec §1, §10.1, §10.2, §10.6 and §15, the Methods
page, `docs/specs/ui-scene-elements.md`.

**Decided differently from the design, with the reason:**

1. **Strain days (LP4-D14).** The design's default was no override. Plan row R3 (agreed in principle by Roger on 10 November)
   replaces it: on an acute yellow or red day the spirit follows current energy but is drawn never above steady
   (`SceneConstants.Scene.CurrentEnergy.strainCeiling`, one named constant), and the Energy readout says so. It is a display rule
   applied after the policy: the shadow reading the check-ins record and `rulesVersion` are unchanged, and the drawn reading keeps
   the policy's band in `uncappedBand`.
2. **Deviation 4, the timeline.** No separate `spiritTimeline` field: the snapshot's `currentEnergyInputs` (31 October) already
   holds the answers, the sleep starts, the horizon and the predicted transitions, so the expansion recomputes the reading at each
   entry from them (`drawnReading(at:)`) and takes its change instants from `changeTimes`. One source of truth; the additive
   encoding is the new optional `ceiling` key.
3. **`SceneParameters.spiritReading` has a default (nil).** The design wanted no default so every site must pass it. The copy
   sites (`SceneTimelineBuilder`, `SceneParameters+Frame`, `SceneWidgetPlanner` twice) pass it and are tested; the line-art
   sites pass `notAssessed`; illustrations keep nil (the legacy word), as §5.4 says.
4. **The unknown word** is "spirits not known yet" / 「精神头还不知道」 instead of "spirits not noted": with the predicted fallback,
   unknown means there is neither an answer nor an estimate, so "not noted" would mislead. The readout says "Not known yet".
5. **The check-in reload** is not sent as `.foreground` while the app is open (unlike the settlement and posture reloads,
   30 October 2026): LP4-D16's cap of 3 a day holds as decided. Over the cap the snapshot is written and the next permitted
   reload carries it.
6. **The Energy page** shows the band, its source and time, until when it holds, how it is figured and the data sources; it does
   not list the day's answers (§7). The answers stay in the check-in history.

**Versions and fingerprints.** SceneEngine 3.10.0 → 3.11.0. `MorningTierGoldenTests.goldenHash` (the `.morningTier` grid, recorded
before Step A) is unchanged and still passes with every LP4 input populated; `currentEnergyHash` is new (the same grid under
`.currentEnergy`, recorded on Linux from the grid, which avoids libm). The forecast fingerprints are unchanged. No storage
schema change; the snapshot payload gains optional keys only (`spiritReading`, `uncappedBand`, `ceiling`; `SettlementFacts.isAcuteStrain`
is encoded only when true), and older payloads decode and expand as before.

