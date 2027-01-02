import Foundation
import VitalsCore

/// 场景合成（规格 10.1 / 10.2 / 10.6）：把结算事实、阶梯、日内步数、识别状态、天气、会话状态与时刻合成一个 `SceneParameters`。
/// 纯函数：同一 `SceneInputs` 两次合成逐位相同；不读墙钟、不读日历。
///
/// 线稿态表（规格 10.6）在这里逐行落地：
///
/// | 情况 | 标志 | 其余 |
/// |---|---|---|
/// | PENDING / UNSCORABLE / 临时 / TRAVEL / 状态档缺失 | `dashedGround` | 坡角取 Steady（精神头在 `.morningTier` 下也取 Steady；`.currentEnergy` 下照常跟此刻的精力），天空照常 |
/// | 睡眠记录缺失 | `dashedGround` + `emptySky` | 睡眠项按睡够 = 0 出发，天气置 nil |
/// | No step sample today (Health data unreadable, or not synced since waking) | — | u = 0, no projection |
/// | None of today's data: no main sleep this morning, no steps, no scored settlement (3.10.0) | `figureSketch` | u = 0 (no steps) |
/// | 基准年龄校准中 | `lockedBody` | 体型持平; the figure is in color (3.10.0) |
/// | 用户关闭身体年龄（阶段 7 Task 7） | `lockedBody` | 体型持平、年龄行空 |
/// | 天气缺失 | `emptySky` | |
/// | The figure's age (3.12.0) | — | `figureAge` from the morning's record; grown-up when body age is off; nil while sketched |
/// | No age today (3.16.0) | — | `lastFigureAge`: he stays who he was last, sketched or not |
/// | Why it has that age (3.15.0) | — | `figureAgeCause` from the same record; nil when body age is off or while sketched |
/// | The day's numbers beside the usual ones (3.15.0) | — | `readout` from the settlement's own report; only the walk's steps without a sleep record or while sketched |
/// | Recovering from a workout (3.13.0) | — | `recovering` while E(t) is above the resting threshold, whatever the posture |
///
/// 3.10.0 (9 November 2026, Roger: "只要有当天的数据，小人就用彩色画……只有新装第一天、还完全没有数据的时候，才用灰色线稿"):
/// the figure is a sketch only when the picture has none of today's data (`hasTodayData`). Body-age calibration keeps the body lock
/// and no longer sketches the figure (the body-age card says "Early estimate"); low watch wear yesterday no longer changes the
/// picture (the report's partial haze still says so in the details), so the position follows today's steps whenever there are any.
///
/// The figure is always drawn at full strength (3.15.0, D-UI-25): until then a wide body-age range faded it, so a person was drawn
/// pale because a number was unsure.
public enum SceneComposer {

    public static func compose(_ inputs: SceneInputs) -> SceneParameters {
        let facts = inputs.facts
        var sketch: SketchFlags = []

        // The slope and, under `.morningTier`, the spirit: one tier; a missing tier draws Steady's flat ground (dashed) and spirit.
        let tier = facts.effectiveStatusTier
        if tier == nil {
            sketch.insert(.dashedGround)
        }
        let slopeTier = SlopeTier(tier: tier)
        // Spirit (LP4): `.morningTier` (the `SceneInputs` default, the rollback) keeps the coupled mapping above, bit-identical to
        // 3.10.0; `.currentEnergy` (production since Step C, 3.11.0) draws the current-energy reading under the strain-day ceiling
        // and never reads the slope's tier. A missing spirit sets no sketch flag.
        let spirit: Spirit
        let reading: SpiritReading?
        switch inputs.spiritPolicy {
        case .morningTier:
            spirit = SpiritMapper.spirit(for: tier)
            reading = nil
        case .currentEnergy:
            let drawn = drawnSpiritReading(inputs)
            spirit = drawn.spirit
            reading = drawn
        }

        // 睡眠记录缺失：虚线 + 天空空白，睡眠项从 0 出发。
        var ladder = inputs.ladder
        var weather = inputs.weather
        if !facts.hasSleepRecord {
            sketch.insert([.dashedGround, .emptySky])
            weather = nil
            ladder = MicrolifeLadder(
                sleepMicrolives: 0,
                sleepMinimum: ladder.sleepMinimum,
                stepKnots: ladder.stepKnots,
                microliveKnots: ladder.microliveKnots
            )
        }
        if weather == nil {
            sketch.insert(.emptySky)
        }

        // Position and projection: no step sample today -> u = 0, no projection. Since 3.10.0 low watch wear yesterday no longer
        // pins today's position at the start.
        let position: Double
        let projected: Double?
        if let steps = inputs.stepsNow {
            position = PositionMapper.position(ladder: ladder, steps: steps)
            projected = projection(ladder: ladder, steps: steps, position: position, inputs: inputs)
        } else {
            position = 0
            projected = nil
        }

        // The figure is a sketch only with none of today's data (3.10.0).
        if !hasTodayData(inputs) {
            sketch.insert(.figureSketch)
        }

        // Body: locked level when body age is off or calibrating (since 3.10.0 calibration no longer sketches the figure).
        if facts.bodyAgeOptOut || facts.isAgeCalibrating {
            sketch.insert(.lockedBody)
        }
        let body = BodyShapeSmoother.shape(for: inputs.body, isCalibrating: facts.isAgeCalibrating || facts.bodyAgeOptOut)

        // 姿态。
        let stateDuration = inputs.activity.stateSince.map { Swift.max(0, inputs.now.timeIntervalSince($0)) } ?? 0
        let posture = PostureMapper.posture(
            activity: inputs.activity.current,
            stateDuration: stateDuration,
            exerciseRecovery: inputs.exerciseRecovery,
            statusTier: tier,
            now: inputs.now,
            habitualBedtime: inputs.habitualBedtime,
            session: inputs.session
        )

        return SceneParameters(
            slopeTier: slopeTier,
            position: position,
            projectedPosition: projected,
            weather: weather,
            body: body,
            spirit: spirit,
            posture: posture,
            keyframePhase: 0,
            sketch: sketch,
            figureOpacity: 1,
            subtitle: inputs.subtitle,
            ageLine: facts.bodyAgeOptOut ? "" : facts.ageLine,
            sceneVersion: SceneEngine.version,
            spiritReading: reading,
            figureAge: figureAge(facts: facts, sketch: sketch),
            figureAgeCause: figureAgeCause(facts: facts, sketch: sketch),
            lastFigureAge: lastFigureAge(facts: facts, sketch: sketch),
            recovering: recovering(exerciseRecovery: inputs.exerciseRecovery),
            advice: inputs.advice,
            readout: readout(inputs.readout, facts: facts, sketch: sketch)
        )
    }

    // MARK: - Recovering (3.13.0)

    /// Whether the body is still recovering from a workout (`SceneParameters.recovering`; the action pruning's section 10): E(t)
    /// of the two-process forecast (`SceneInputs.exerciseRecovery`, 0 without a workout) above the threshold a seated figure rests
    /// by (`SceneConstants.Activity.PostureRule.restingRecoveryThreshold`, the one `PostureMapper` reads). A value that is not
    /// finite is not recovering. Nothing else reads it: the posture is `PostureMapper`'s, as before.
    public static func recovering(exerciseRecovery e: Double) -> Bool {
        e.isFinite && e > SceneConstants.Activity.PostureRule.restingRecoveryThreshold
    }

    // MARK: - The figure's age (3.12.0)

    /// The age the figure is drawn at today (the daily age's phase 2, design note `docs/plans/2026-11-10-figure-daily-age-design.md`;
    /// Roger's answers, 10 November 2026): the morning's recorded level (`facts.figureAge`), fixed for the day; with body age turned
    /// off a grown-up's day (`.middle`, one switch, spec §6.4); none while the figure is the no-data sketch (`figureSketch`: the
    /// reference figure, as before) or when there is no record. It reads neither the spirit nor the slope's tier, and nothing reads
    /// it back: the two axes stay independent.
    public static func figureAge(facts: SettlementFacts, sketch: SketchFlags) -> FigureAgeLevel? {
        guard let level = facts.figureAge, !sketch.contains(.figureSketch) else { return nil }
        return facts.bodyAgeOptOut ? .middle : level
    }

    /// Why the figure has the age it is drawn at (3.15.0): the reason of the record `figureAge(facts:sketch:)` takes the level from,
    /// so the two never come from different mornings; none while there is no level, while the figure is the no-data sketch, and with
    /// body age off (the grown-up's day drawn then is a setting, not something the body did).
    public static func figureAgeCause(facts: SettlementFacts, sketch: SketchFlags) -> FigureAgeCause? {
        guard facts.figureAge != nil, !facts.bodyAgeOptOut, !sketch.contains(.figureSketch) else { return nil }
        return facts.figureAgeCause
    }

    /// Who he was last, while the picture has no age of today (3.16.0): the facts' own; with body age off the grown-up he is then on
    /// every day that has one. The no-data sketch is a sketch of him too. nil while `figureAge(facts:sketch:)` has an age, and where
    /// nobody was ever known.
    public static func lastFigureAge(facts: SettlementFacts, sketch: SketchFlags) -> FigureAgeLevel? {
        guard figureAge(facts: facts, sketch: sketch) == nil, let last = facts.figureAge ?? facts.lastFigureAge else { return nil }
        return facts.bodyAgeOptOut ? .middle : last
    }

    /// The day's numbers beside the usual ones (3.15.0): the inputs' own. Without a sleep record of this morning, and while the figure
    /// is the no-data sketch, only the walk's steps, which no night gave: the picture says then that there is no reading. Body age off
    /// changes nothing here: the numbers are the night's and the week's, not an age.
    public static func readout(_ readout: DayReadout?, facts: SettlementFacts, sketch: SketchFlags) -> DayReadout? {
        let hasNight: Bool = facts.hasSleepRecord && !sketch.contains(.figureSketch)
        return hasNight ? readout : DayReadout(walkSteps: readout?.walkSteps)
    }

    // MARK: - Today's data (3.10.0)

    /// Whether the picture has any of today's data, which is when the figure is drawn in color (SceneEngine 3.10.0, Roger's
    /// decision of 9 November 2026): this morning's main sleep (`facts.hasSleepRecord`, after the freshness rewrite), any step
    /// sample today (`stepsNow`), or a scored settlement of the current cycle (`facts.isScored`; provisional, pending and stale
    /// ones are not). Without any of them the figure stays the gray sketch (`figureSketch`), at the start. Body-age calibration,
    /// an unsettled snapshot and low watch wear yesterday do not enter: they are marked where they belong (the body-age card's
    /// "Early estimate", the report's haze in the details).
    public static func hasTodayData(_ inputs: SceneInputs) -> Bool {
        inputs.facts.hasSleepRecord || inputs.stepsNow != nil || inputs.facts.isScored
    }

    // MARK: - Current energy (LP4)

    /// The current-energy reading these inputs give (`CurrentEnergyPolicy.reading` with the build's fallback), before the strain-day
    /// ceiling: the policy's reading, which AppCore keeps as the shadow reading (LP4 Step B) and the check-ins record. The prediction is used only when the
    /// sky is drawn (`facts.hasSleepRecord`, the same gate that blanks the weather), so spirit is predicted exactly when the sky is.
    /// The same values travel in the snapshot (`CurrentEnergyInputs`, `SceneSnapshot.currentEnergyInputs`).
    public static func spiritReading(_ inputs: SceneInputs) -> SpiritReading {
        CurrentEnergyInputs(inputs).reading(at: inputs.now)
    }

    /// What `.currentEnergy` draws (Step C, 3.11.0): `spiritReading(_:)` under the strain-day ceiling
    /// (`CurrentEnergyInputs.drawnReading(at:)`; on an acute yellow or red day never above steady). The snapshot's expansion
    /// takes the same reading at later instants from `SceneSnapshot.currentEnergyInputs`.
    public static func drawnSpiritReading(_ inputs: SceneInputs) -> SpiritReading {
        CurrentEnergyInputs(inputs).drawnReading(at: inputs.now)
    }

    // MARK: - 投影

    /// 速率与习惯入睡时刻缺一 → nil；剩余清醒分钟 = (习惯入睡 − now) / 60，已过入睡按 0（`PositionMapper.projection` 钳）；
    /// û − u ≤ 0.05 → nil（不画）。
    static func projection(ladder: MicrolifeLadder, steps: Double, position: Double, inputs: SceneInputs) -> Double? {
        guard let rate = inputs.stepRatePerMinute120, let bedtime = inputs.habitualBedtime else { return nil }
        let remaining = bedtime.timeIntervalSince(inputs.now) / 60
        let projected = PositionMapper.projection(ladder: ladder, steps: steps, ratePerMinute: rate, minutesRemaining: remaining)
        return visibleProjection(projected, position: position)
    }

    /// 只有比当前位置领先超过 `minimumGap` 的投影才画出。
    static func visibleProjection(_ projected: Double?, position: Double) -> Double? {
        guard let projected, projected - position > SceneConstants.Scene.Projection.minimumGap else { return nil }
        return projected
    }
}
