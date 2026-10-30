# Update latency: from the body to the picture

30 October 2026. Roger: "Updates must be fast — not hours before the animation changes. The UI is not finished, but the
backend must be ready." This note measures, from the code and its constants, how long each signal takes to reach the app's
picture and the Home Screen / Lock Screen widget, names the causes, and records what changed. Spec references: 10.1 (update
rules per picture element), 10.3 (forecast timeline), 10.4 (activity recognition and its latency note), 10.6 "刷新", 11.4,
11.5, and section 15 "组件刷新".

## 1. Limits the app does not control

| Limit | Value | Source |
|---|---|---|
| HealthKit background delivery | `sleepAnalysis`, `workoutType`: `.immediate`; `stepCount`, `heartRate`: `.hourly` (the iOS maximum for steps; "the system wakes your app from the background at most once per time period") | `BackgroundDeliveryPlan.entries`; Apple, `enableBackgroundDelivery(for:frequency:withCompletion:)` |
| Observer queries while the app runs | `HKObserverQuery` calls its handler whenever matching samples are saved, whatever the background frequency | Apple, `HKObserverQuery` |
| Apple Watch to iPhone sync | Not real time; up to about an hour (heart rate always comes from the Watch; steps also from the iPhone, which has no sync delay) | Spec 11.5; `SourceAllowlist` |
| Locked device | HealthKit is encrypted: a background wake reads nothing and exits; unlock runs trigger 3 | Spec 11.5, `TriggerHub` |
| Force-quit | No background wakes until the user opens the app again | Spec 11.5 |
| WidgetKit budget | A frequently viewed widget: 40–70 reloads a day ("roughly every 15 to 60 minutes"). Not counted: the containing app is in the foreground; the widget performs an app intent (a button) | Apple, "Keeping a widget up to date" |
| BGAppRefreshTask | One request a day: median wake + 20 min; opportunistic, rarely granted to apps the user seldom opens | `BackgroundRefreshPolicy`, spec 11.4 trigger 4 |

## 2. The app's own rules

| Rule | Value | Where |
|---|---|---|
| Bucket length | 5 min, aligned to the local day | `HealthBuckets.length` |
| Recognition: enter | walking 1 bucket (≥ 100 steps); sitting 2 buckets (< 20 steps); exercise 2 buckets (≥ 650 steps, or HR ≥ base + 30) | `SceneConstants.Activity` |
| Recognition: unknown | no heart-rate sample for 15 min | `unknownAfterNoHR` |
| Posture time rules | standing until 10 min of sitting; resting when E(t) > 0.1, Recover, or past habitual bedtime − 30 min | `PostureMapper`, `SceneConstants.Activity.PostureRule` |
| Reload budget | `postureOrPosition` ≥ 10 min apart and ≤ 24 a day; `settlement` ≤ 3 a day; `sessionStart`, `sessionEnd`, `exerciseEnd`, `ageLine` always, counted; daily total target 30 (log only) | `ReloadBudget`, `AppCoreConstants.Reload` |
| Widget timeline | entries from now to the next 04:00 at weather transitions, session segment ends, 20:00 and the age-line end; `.atEnd`; past 04:00 a stale placeholder until the app writes a new snapshot | `SceneWidgetPlanner` |
| App picture | Home draws the latest snapshot at its transitions and every minute (`SceneSchedule`); it re-reads the snapshot every 60 s and when `sceneRevision` changes | `SceneScreenModel`, `HomePage` |

## 3. Latency before this change (code at `42d4441`)

"Sync" below is the Watch-to-iPhone sync delay for the samples the step needs (minutes, up to about an hour).

| Signal | What triggers | What refreshes | App picture (foreground) | App picture (after returning) | Widget |
|---|---|---|---|---|---|
| Step burst, starting a walk | `stepCount` / `heartRate` observers | `refreshPosition`: position from every bucket (partial ones too); recognition advances over complete buckets not processed before, and never reads one again | Position: sync + up to 60 s (observers do not bump `sceneRevision`, so Home waits for its minute reload). Walking pose: a complete bucket with ≥ 100 steps and a delivery after it: typically 5–15 min; **missed for good** when the bucket was processed before its samples synced | At once from what has synced (trigger 2); buckets read before their samples arrived stay wrong | Next background delivery (≤ 60 min) and the 10-min spacing. Every delivery and every app opening spends one of the 24 slots even when nothing changed, so on an active day the cap can run out by mid-afternoon and the widget **freezes until 04:00** |
| Stopping to sit | same | same | Reading pose 10 min after the sitting state starts (≈ 15 min after sitting down), but only at the next delivery after that: no refresh happens at that moment | at once | ≤ 60 min after it is due, if a slot is left |
| Workout start | same (HealthKit gives no workout in progress, D-UI-10 #24) | same | Exercise needs 2 buckets: 10–20 min + sync | at once | ≤ 60 min + spacing |
| Workout end | `workoutType` (immediate, once the workout reaches the phone) | `exerciseEnded`: snapshot + `exerciseEnd` reload (uncapped) | ≤ 60 s after the delivery | at once | At once |
| Heart-rate rise (cycling, stairs) | `heartRate` observer | same as the walk | HR ≥ base + 30 for 2 buckets: 10–20 min + sync | at once | ≤ 60 min + spacing |
| Nap end | `sleepAnalysis` (immediate) | Settlement re-reads the last 72 h of nights and stores the nap, answers `.alreadySettled`, and **nothing refreshes** | The sky (LP1 nap-aware forecast) waits for another trigger | at once | ≤ 60 min (next steps/HR delivery) |
| Main sleep end | `sleepAnalysis` (immediate) | New settlement → settlement refresh + reload (≤ 3 a day). Night still pending (Apple data incomplete, WHOOP not scored): **no refresh** | at once when settled; else the next trigger | at once | Settled: at once. Pending: the stale 04:00 placeholder stays until the next steps/HR delivery (≤ 60 min) |
| Check-in | `FeelCheckInService.record` | **Nothing** | Next trigger (the check-in feeds no picture input yet; the current-energy lane adds one) | at once | next delivery |
| Focus session start / end | `FocusSessionService` | Snapshot with the session's posture timeline + uncapped reload (the widget button is not counted) | at once | at once | At once; segment changes are timeline entries |
| Time: sky transitions, 20:00 | — | precomputed in the snapshot | on time | on time | on time |
| Time: posture rules (10 min of sitting, bedtime − 30 min, E(t) falling below 0.1) | — | not precomputed | next refresh | at once | ≤ 60 min after it is due |
| Time: today's road | — | position moves only with steps; the dashed projection is fixed between refreshes | — | — | — |

Headline: in the foreground the picture's position followed within about a minute of a sync, but the pose took 5–15 minutes
and could miss a walk entirely; the widget lagged up to an hour on a quiet day and could stop for the rest of the day once
no-op reloads had used up its 24 slots. Naps, a wake before scoring and check-ins refreshed nothing.

## 4. Causes

1. **Buckets read once.** The recognizer processed each complete bucket on the first refresh after it ended and never read it
   again. Heart rate always comes from the Watch, so a refresh shortly after a bucket ended often saw it without its samples
   (no HR: towards "unknown"; no steps: sitting), and the later sync could not correct it.
2. **No refresh while Home is open.** Home re-read the stored snapshot every 60 s, but nothing recomposed it: the pose waited
   for a HealthKit delivery that happened to come after a bucket completed, and the time rules for the pose ran only then.
3. **No-op reloads.** `refreshPosition` reloaded the widget whenever the budget allowed, changed or not; foreground refreshes
   spent the same slots although WidgetKit does not count reloads while the app is in the foreground.
4. **Silent sleep deliveries.** The sleep observer refreshed only on a new settlement: a nap, or a wake still waiting for its
   score, changed nothing until another trigger.
5. **Check-ins** refreshed nothing.
6. **Observer refreshes in the foreground** did not tell Home (no `sceneRevision` bump).

## 5. Changes

Items 1–7 (commit `537454d`) change no engine output. Item 8 is an engine output change: SceneEngine 3.9.0. Every new number is
a ruled value with its reason next to it (`AppCoreConstants`, `SceneConstants`).

1. **The last hour is read again** (`ActivityRecognitionSnapshot`, `SceneService.advanceRecognition`). Buckets that ended at least
   `Intraday.recognitionRereadWindow` (60 min, the spec's worst Watch sync) ago are final and advanced once, as before; on every
   refresh a copy of that state is advanced over the newer complete buckets as HealthKit has them then. A walk whose samples
   arrive late now shows as soon as they arrive. Without late data both passes see the same buckets in the same order as the
   single pass did, so the state is the same (`splitRecognitionMatchesOnePass`). Twelve buckets of a pure state machine; no extra
   queries.
2. **Live refresh while the app is in the foreground** (`TriggerHub.liveRefresh()`, `LiveSceneRefresh`, the composition root's
   loop): one position / posture refresh 20 s after each 5-minute bucket ends, skipped when an observer delivery or the foreground
   trigger already refreshed since. It reads the local HealthKit store and the database (the usual refresh: about eight queries
   and a snapshot row), at most twelve times an hour while the app is open. The pose's time rules and the dashed projection follow
   within a bucket.
3. **Home redraws at once** after every refresh in the foreground (HealthKit deliveries, the live refresh, a check-in bump
   `sceneRevision`); it used to wait for its minute reload.
4. **No reload without a visible change** (`WidgetReloadRecord`, `SceneTimelineComparison`). A posture or position refresh
   reloads the widget only when the picture the widget would draw from now to the end of its timeline differs from the one of the
   last reload: any pose, sky, slope, spirit, line, sketch or entry-time change, or a move of the figure or the dashed path of at
   least `Reload.visiblePositionChange` (0.02 of the road, about 200 steps mid-ladder; smaller moves add up against the last
   reload). A last reload whose timeline has ended (past 04:00) always counts as changed. A no-op neither reloads nor spends a slot
   nor records a degradation. Settlements, sessions, exercise ends and the age line reload as before: each marks an event.
5. **Foreground reloads are free** (`ReloadBudget.Reason.foreground`). WidgetKit does not count reloads while the containing app is
   in the foreground, so a settlement or posture / position reload made then is not held by the 10-minute spacing and does not
   spend the background caps (24 posture / position, 3 settlement), which stay for the hours the app is closed. Opening the app no
   longer spends a background slot. The widget is current when the user goes back to the Home Screen.
6. **Sleep writes refresh** (`TriggerHub`, sleep observer). A `sleepAnalysis` delivery that brings no new settlement (a nap; a wake
   whose night still waits for its data or score) refreshes the position from a fresh read: the settlement's 72-hour re-read has
   just stored the sleep, so the day's start and the nap-aware sky (LP1) change at once.
7. **Check-ins refresh** (`TriggerHub.checkInRecorded()`, `AppEnvironment+CheckInPort`): at once, from a fresh read (a refresh
   already in flight that read before the check-in is followed by another). Today the check-in changes no picture input, so the
   widget's no-op rule sends nothing; the current-energy axis will show without further wiring.
8. **Poses that change with time are timeline entries** (SceneEngine 3.9.0, `BasePostureSchedule`,
   `SceneSnapshot.basePostureTimeline`). While the user sits, the pose changes with time alone: reading 10 minutes into sitting,
   resting from habitual bedtime − 30 minutes, reading again when E(t) falls to 0.1 after a long workout. Each snapshot now
   carries these instants to the end of the widget's timeline (04:00), computed with `PostureMapper` and the inputs the composer
   gives it; `SceneTimelineBuilder` applies them where no session interval does, so the widget's timeline and Home's schedule
   change the pose on time with no refresh and no reload. The version is bumped because new snapshots expand differently; a
   snapshot without the field (older ones, every snapshot whose pose holds: walking, exercising, unknown, sessions) expands
   bitwise as 3.8.0, and the composer, the forecast and the recognizer are unchanged. `SceneSnapshot.replacing(base:ageLineUntil:)`
   carries every field for the widget's age-line copies.

The daily caps keep their spec values; with no-ops and foreground reloads out of them, the 24 background slots go to visible
changes only (at most two deliveries an hour reach a refresh, so a day with the figure on the move all the time is the only case
that can still use them up).

## 6. Latency after this change

| Signal | App picture (foreground) | App picture (after returning) | Widget |
|---|---|---|---|
| Step burst, starting a walk | Position: as soon as the samples reach the phone (redraw at once). Walking pose: by the live refresh 20 s after the first bucket with ≥ 100 steps ends (≤ 5 min 20 s + sync), or when late samples arrive (re-read for an hour) | at once, late samples included | Foreground: with the app. Background: next delivery (≤ 60 min), 10-min spacing, slots spent on visible changes only |
| Stopping to sit | Sitting is recognized after 2 buckets (by the live refresh); the reading pose then comes on time, 10 min after the sitting state starts (timeline entry) | at once | Once a delivery has seen the sitting state: reading on time (timeline entry) |
| Workout start / heart-rate rise | Exercise after 2 buckets: ≤ 10 min 20 s + sync | at once | ≤ 60 min (background) |
| Workout end | At once after the delivery | at once | At once |
| Nap end | At once after the delivery (sky recomputed) | at once | At once when the sky changes (gated, 10-min spacing) |
| Main sleep end | At once, settled or still pending | at once | At once (the first refresh after 04:00 always reloads) |
| Check-in | At once | — | At once, when the picture changes |
| Focus session start / end | At once | at once | At once (unchanged) |
| Time: sky transitions, 20:00 | On time | on time | On time (unchanged) |
| Time: posture rules (reading after 10 min, bedtime − 30 min, E(t) falling) | On time (timeline entries) | on time | On time (timeline entries) |
| Time: dashed projection | Within one bucket (≤ 5 min 20 s) | at once | Next delivery |

Headline: in the foreground the picture now follows within one 5-minute bucket of the data reaching the phone, and a late Watch
sync corrects it instead of being lost; the widget never spends its budget on a picture it already shows, opening the app spends
none, the pose's time rules change on the minute in both, and naps, a pending wake and check-ins refresh at once. What remains
is the system: the Watch-to-iPhone sync and hourly background deliveries for steps and heart rate.

## 7. Not done here

- **The dashed projection** still moves only on a refresh (it depends on the step rate, which only new data changes); with the
  app closed that is the next delivery.
- **Version numbering.** The current-energy axis lane changes the composer and will bump SceneEngine too; whichever lands second
  renumbers (3.9.0 / 3.10.0), as LP1 did after LP2.
- **Partial buckets.** Walking could show before its bucket ends once a partial bucket already has ≥ 100 steps (steps only grow);
  it changes the recognizer's input contract and is left for a ruling.
- **Device measurements** (spec 18): how fast observer queries fire in the foreground for Watch samples, WidgetKit's real delay
  after a reload, and whether foreground reloads are really free in practice.
