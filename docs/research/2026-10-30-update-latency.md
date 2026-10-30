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

Filled in with the implementation (section 6 has the table after).
