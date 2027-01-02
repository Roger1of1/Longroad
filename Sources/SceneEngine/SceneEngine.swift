import Foundation

/// 场景引擎的命名空间与版本（规格第 10 节：山坡小人）。
///
/// 计划「命名与版本」表起于 3.0.0。3.1.0（阶段 3 第二波优化）：`SceneParameters` 不再编码 `slopeDegrees`（改为坡度档的派生量）；
/// 时间线展开以快照 `generatedAt` 为 Δu 累积原点、最后一个姿态区间之后画站着；运动结束只认 `step` 的真转换（`ActivityRecognizer.advance`）。
/// 3.2.0（阶段 4 Task 11）：精神预报的自评校准（`ForecastCalibrator`）——天气时刻表与 E(t) 改用个人参数（场景服务注入，
/// 没校准过时即规格初值，与 3.1.0 逐位相同）。
/// 3.3.0（阶段 4b Task 16）：快照加 `eveningSubtitle`（20:00 晚间条目起的字幕行，动作引擎的晚间动作与 20:00 清空），时间线展开
/// ≥ `eveningEntryAt` 的条目用它；旧快照没有这个键，解出 nil，展开与 3.2.0 逐位相同。
/// 3.4.0（阶段 7 Task 7，裁定 R-P7-33）：拄杖阈值 +4 / 收杖 +3.5 → +5 / +4.5，与身体年龄呈现类别的「±4 持平」对齐；用户关闭身体年龄
///（`SettlementFacts.bodyAgeOptOut`）时体型锁持平（`lockedBody`）、不画年龄的线稿、不透明度全实、年龄行空。平滑 Δ 不在 [4, 5) 的体型与
/// 3.3.0 逐位相同（只有 `sceneVersion` 不同）。
/// 3.5.0（阶段 7 Task 26，裁定 R-P7-32、R-P7-F1…F6；审计第 9 项、缺陷 15）：精神预报的运动项分两类——长（≥ 60 分钟）或高强度
///（zone 4–5 ≥ 10 分钟）锻炼 E₀ 固定 +0.20，一般锻炼 E₀ 初值 0、校准网格 [−0.2, 0.4]（可学成提神）；加慢性睡眠债项 κ·D（近 14 天
/// 清醒超过 16 h 的部分按 7 天漏积，κ 0.006）；校准四维（θ、A₁₂、一般 E₀、κ）、标签并入感觉打卡、≥ 30 条启用；记分卡对照两个基线。
/// 无运动（或一般锻炼、E₀ 为 0）且每段清醒 ≤ 16 h 的输入上 R 与时刻表与 3.4.0 逐位相同。
/// 3.6.0（2026-10-08，规格 10.3 的 TRAVEL 相位过渡，审计查到阶段 5 漏做）：`ForecastInputs.travel`（`CircadianTravel`）——跨时区后
/// φ₂₄ 先停在出发地的身体钟、按 TRAVEL 标签的持续天数线性挪到新时区的习惯起床 − 2 h；习惯起床 / 入睡改按各夜自己的当地钟点取中位
///（AppCore）。没有跨时区（`travel` 为 nil）时 R 与时刻表与 3.5.0 逐位相同。
/// 3.7.0 (22 October 2026, research handoff LP2): forecast labels carry an explicit `ForecastLabel.outcome` (energy, feeling,
/// session rating, legacy unknown), and `ForecastCalibrator.step` and `ForecastScorecard.evaluate` use only `.energy` labels, so the
/// energy forecast no longer learns from or is scored against session ratings or the feel answer. On label sets that contain only
/// energy labels both results are bit-for-bit identical to 3.6.0; the forecast itself (R and the weather timeline) is unchanged.
/// 3.8.0 (22 October 2026, LP1; preregistration `docs/plans/2026-10-22-lp1-nap-aware-preregistration.md`; written as 3.7.0 on the
/// LP1 lane branch and renumbered when it was integrated after LP2): the spirit forecast propagates S through completed daytime sleep
/// known at issue time (`ForecastInputs.daytimeSleep`, `DaytimeSleep`) and restarts the wake inertia W at its end (main-wake W₀ and
/// τ_W reused, a declared assumption). Only episodes with `end` and `availableAt` at or before `issuedAt` count. Without such sleep
/// (nil, empty, or nothing qualifying), R and the timeline are bitwise identical to 3.7.0 (and so to 3.6.0). With it, R (S, C, W, E, D)
/// is bitwise identical up to and including the first one's start; a timeline point t is identical only while its clear window
/// [t, t + `sunnyMinimumWindow`] ends by that start, because the clear rule looks 90 minutes ahead into the nap and the post-nap
/// inertia (LP1 review, 23 October 2026; preregistration addendum).
/// 3.9.0 (30 October 2026, `docs/research/2026-10-30-update-latency.md`): snapshots carry the base posture's own changes over the
/// rest of the day (`SceneSnapshot.basePostureTimeline`, `BasePostureSchedule`): while the user sits, reading 10 minutes in,
/// resting from habitual bedtime − 30 minutes, reading again when E(t) falls to 0.1, so the widget and the app change the pose on
/// time without a refresh. `SceneTimelineBuilder` applies them where no session interval does. Snapshots without the field (older
/// ones, and every snapshot whose pose holds) expand bitwise as 3.8.0; the composer, the forecast and the recognizer are unchanged.
/// LP4 Steps A–B (30 October 2026, with 3.9.0; design `docs/plans/2026-10-22-lp4-scene-axes-design.md`; no output change): the
/// current-energy axis for spirit is added as API only — `CurrentEnergyPolicy` (explicit answers with validity and corrections, else a prediction
/// from the forecast, LP4-D10 as changed by Roger), `SpiritReading`, `SpiritBand`, `SceneHorizon`, `CurrentEnergyFreshness`, and
/// additive `SceneInputs` fields read only under `SpiritPolicy.currentEnergy`. The default `.morningTier` composes bit-identically to
/// 3.8.0; switching the default (Step C) is an output change and takes the next version. 31 October 2026 (LP4 Step C evidence, still
/// 3.9.0): snapshots carry the reading's inputs undrawn (`SceneSnapshot.currentEnergyInputs`, `CurrentEnergyInputs`) and the policy's
/// rules have their own version (`SceneConstants.Scene.CurrentEnergy.rulesVersion`); nothing composed or expanded changes.
/// 3.10.0 (9 November 2026, Roger's decision after TestFlight 1567.2: "只要有当天的数据，小人就用彩色画"): `SceneComposer` sets
/// `figureSketch` only when the picture has none of today's data (no main sleep this morning, no step sample today, no scored
/// settlement; `SceneComposer.hasTodayData`). Body-age calibration (including every unsettled snapshot) keeps `lockedBody` and the
/// level body but no longer sketches the figure; low watch wear yesterday sets no flag and no longer pins the position at u = 0 (the
/// position follows today's steps whenever there are any; with none it is 0 as before); no step sample with a sleep record or a
/// score is in color at u = 0. Compositions with steps where neither calibration nor low wear applies, and every composition with
/// none of today's data, are bitwise 3.9.0 apart from `sceneVersion` (`FigureColorTests.unchangedOutsideTheDecision`). The expansion
/// (`SceneTimelineBuilder`) is unchanged, but it adds a focus walk's Δu whenever the figure is not sketched, so a calibrating user's
/// figure now walks during a walking segment (LP5 audit gap G6). The forecast, the recognizer and the snapshot encoding are unchanged.
/// 3.11.0 (10 November 2026, LP4 Step C; Roger's go in `docs/plans/2026-11-10-picture-combinations-plan.md` §3; design
/// `docs/plans/2026-10-22-lp4-scene-axes-design.md` and its 30 October addendum): the figure's spirit follows current energy. Production
/// composes with `SpiritPolicy.currentEnergy`: spirit is the latest explicit energy answer while it is valid (3 hours, cut by a
/// recorded sleep and the 04:00 scene day; LP4-D5's bands), else the body's prediction from the sky's forecast (`.predicted`), else
/// unknown (the Steady vector), and never the slope's tier. On an acute yellow or red day (`SettlementFacts.isAcuteStrain`) the drawn
/// band is never above steady (`SceneConstants.Scene.CurrentEnergy.strainCeiling`, plan row R3); the slope stays steep.
/// `SceneParameters.spiritReading` carries the reading (nil under `.morningTier`), and the expansion takes it at each entry from the
/// snapshot's `currentEnergyInputs` (with the new `ceiling`), adding entries where it changes, so the app and the widgets change the
/// spirit on time with the app asleep. The `.morningTier` policy still composes and expands bitwise as 3.10.0 apart from
/// `sceneVersion` (`MorningTierGoldenTests`); the slope, sky, body, posture, position and the forecast are unchanged.
/// 3.12.0 (11 November 2026, the figure's daily age, phase 2; design note `docs/plans/2026-11-10-figure-daily-age-design.md`, Roger's
/// "可以" of 10 November and his request of the same day for "a complete version"): `SettlementFacts.figureAge` (the current cycle's
/// recorded `figureAgeShadow` level, read by AppCore, never recomputed) becomes `SceneParameters.figureAge` (`SceneComposer.figureAge`:
/// a grown-up's day when body age is off; nil while the figure is the no-data sketch), and the expansion carries it unchanged all day,
/// so the app and the widgets draw the day's body from the stored snapshot. Both fields are optional and not encoded when nil:
/// facts without a level compose and expand bitwise as 3.11.0 apart from `sceneVersion` (`MorningTierGoldenTests`,
/// `FigureAgeSceneTests`). The spirit, slope, sky, body, posture, position and the forecast are unchanged.
/// 3.13.0 (14 November 2026, the action pruning, `docs/research/2026-11-14-action-pruning.md` section 10; Roger: only actions that
/// show the body's state): `SceneParameters.recovering`, true while the recovery value E(t) of the last workout
/// (`SceneInputs.exerciseRecovery`, the end from `ActivityRecognizer`'s `lastExerciseEnd` or a recorded workout) is above the threshold
/// a seated figure rests by (`restingRecoveryThreshold`, 0.1, `PostureMapper`'s), whatever the posture (`SceneComposer.recovering`),
/// so the moving figure plays its recovering table after a workout (a brow wipe, the hands on the knees) for as long as the body is
/// recovering, not at a moment Home would rarely be open for. The snapshot carries when it ends (`SceneSnapshot.recoveringUntil`,
/// `BasePostureSchedule.recoveryEnd`, the scan 3.9.0's reading-again instant already made), and the expansion turns it off then.
/// Both are written only when set: every composition with E(t) at or below the threshold, and every snapshot of one, encodes and
/// expands bitwise as 3.12.0 apart from `sceneVersion` (`MorningTierGoldenTests`, `RecoveringSceneTests`). The posture, spirit, slope,
/// sky, body, age, position and the forecast are unchanged.
/// 3.14.0 (2 December 2026; Roger: "那个路的坡度要有下坡、平地、上坡和很陡坡", D-UI-24): four kinds of slope. Go draws a downhill
/// (`SlopeTier.degrees` −6°, descending to the right, the way the figure walks), Steady flat ground (0°, and so does a missing tier,
/// dashed), Care an uphill (11°) and Recover a very steep slope (18°); Go was flat (0°) and Steady a gentle slope (5°). Only
/// `SlopeTier.degrees`, and so `SceneParameters.slopeDegrees`, moves, for Go and Steady (and a missing tier). The tier each morning
/// gets, `SlopeTier`'s raw values and every encoded snapshot are unchanged, so compositions and expansions are bitwise 3.13.0 apart
/// from `sceneVersion` (`MorningTierGoldenTests`). The posture, spirit, sky, body, age, position and the forecast are unchanged.
/// 3.15.0 (25 December 2026, "a clear first minute", D-UI-25): the figure is never faded, and the picture knows why he has today's
/// age. `figureOpacity` is always 1: from 3.0.0 to 3.14.0 a body-age range wider than 1.5 years to either side faded him, to 0.7 at
/// 3 years, so nearly everyone without a lab value was drawn as a pale person. And the scene carries the reason of the morning's
/// recorded figure age beside its level (`SettlementFacts.figureAgeCause` → `SceneParameters.figureAgeCause`), never one without
/// the other: the widget answers a tap with it, so a reason can never be yesterday's. The snapshot adds when that record was
/// written (`SceneSnapshot.figureAgeSetAt`), which ends the morning in which the widget leads with the reason. The posture, spirit,
/// sky, body, age, position and the forecast are unchanged; without a record the compositions are bitwise 3.14.0 apart from
/// `sceneVersion` and the fade (`MorningTierGoldenTests`), and a picture without a cause encodes as before.
/// Beside the day's sentence the picture carries what the sentence asks for (`SceneInputs.advice` → `SceneParameters.advice`,
/// `VitalsCore.DayAdvice`; `SceneSnapshot.eveningAdvice` for the line from 20:00), nil without a sentence and beside a sentence about
/// the system: the widget knows by it which of the numbers below belongs to the sentence, and reads no sentence back. The expansion
/// changes the two together, and a picture without advice encodes as before.
/// And it carries the day's numbers beside the person's usual ones (`SceneInputs.readout` → `SceneParameters.readout`,
/// `VitalsCore.DayReadout`: last night's hours, the week's recovery, the steps behind the day's walk, and whether the figure's age is the
/// morning before's), from the settlement's own report: the widget says them, and never another day's. A picture without them encodes
/// as before.
/// All that is said of last night ends with it, twenty hours after its main sleep ended (`AppCore.LastNight`): from then on a settled
/// picture is composed without the level, the cause and the numbers, while its slope (seven nights) and its sky (today's forecast) are
/// what they were. The snapshot tells that moment (`SceneSnapshot.lastNightUntil`), for the numbers Home reads beside the picture.
/// 3.16.0 (1 January 2027, D-UI-35): an age that is not known changes nobody. While the picture has none of today (past the twenty hours
/// of a night, before the watch has synced in the morning, on a day without the watch, on the no-data sketch) it carries who he was last
/// (`SettlementFacts.lastFigureAge` → `SceneParameters.lastFigureAge`, the newest morning's record), and he is drawn as that
/// (`SceneParameters.drawnFigureAge`). Until then he was drawn as the reference figure, so an older man became a child at three in the
/// morning, from one moment to the next, which is very likely what Roger saw on his phone. Nothing is said of an age that is not today's:
/// `figureAge` and its cause are as they were. With a level of today, and where no morning ever had one, the compositions are bitwise 3.15.0 apart
/// from `sceneVersion` (`MorningTierGoldenTests`).
/// 版本号随每张画的 `sceneVersion` 写进快照。
/// 依赖边界：只 import Foundation、VitalsCore（不依赖 ModelEngine，widget 进程因此更轻）。
public enum SceneEngine {
    public static let version = "3.16.0"
}
