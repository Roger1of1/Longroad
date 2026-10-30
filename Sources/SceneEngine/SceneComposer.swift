import Foundation
import VitalsCore

/// 场景合成（规格 10.1 / 10.2 / 10.6）：把结算事实、阶梯、日内步数、识别状态、天气、会话状态与时刻合成一个 `SceneParameters`。
/// 纯函数：同一 `SceneInputs` 两次合成逐位相同；不读墙钟、不读日历。
///
/// 线稿态表（规格 10.6）在这里逐行落地：
///
/// | 情况 | 标志 | 其余 |
/// |---|---|---|
/// | PENDING / UNSCORABLE / 临时 / TRAVEL / 状态档缺失 | `dashedGround` | 坡角与精神头取 Steady，天空照常 |
/// | 睡眠记录缺失 | `dashedGround` + `emptySky` | 睡眠项按睡够 = 0 出发，天气置 nil |
/// | 昨日手表佩戴不足 / HealthKit 读不到 | `figureSketch` | u = 0，无投影 |
/// | 基准年龄校准中 | `figureSketch` + `lockedBody` | 体型持平 |
/// | 用户关闭身体年龄（阶段 7 Task 7） | `lockedBody`（不画年龄的线稿，压过「校准中」） | 体型持平、不透明度全实、年龄行空 |
/// | 天气缺失 | `emptySky` | |
///
/// 不透明度按半宽照算（线稿态时渲染忽略）。
public enum SceneComposer {

    public static func compose(_ inputs: SceneInputs) -> SceneParameters {
        let facts = inputs.facts
        var sketch: SketchFlags = []

        // 坡度与精神头：同一个档；缺档 → 缓坡 + Steady + 虚线。
        let tier = facts.effectiveStatusTier
        if tier == nil {
            sketch.insert(.dashedGround)
        }
        let slopeTier = SlopeTier(tier: tier)
        // Spirit (LP4): `.morningTier` (the default) keeps the coupled mapping above, bit-identical; `.currentEnergy` (Step C, not yet
        // switched on) draws the current-energy reading and never reads the slope's tier. A missing spirit sets no sketch flag.
        let spirit: Spirit = switch inputs.spiritPolicy {
        case .morningTier: SpiritMapper.spirit(for: tier)
        case .currentEnergy: spiritReading(inputs).spirit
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

        // 位置与投影：手表 / HealthKit 不可用 → 线稿，停在 u = 0。
        let position: Double
        let projected: Double?
        if let steps = inputs.stepsNow, facts.watchWornYesterday {
            position = PositionMapper.position(ladder: ladder, steps: steps)
            projected = projection(ladder: ladder, steps: steps, position: position, inputs: inputs)
        } else {
            sketch.insert(.figureSketch)
            position = 0
            projected = nil
        }

        // 体型：关闭身体年龄 → 锁持平、不画线稿（用户不要这个维度，不是「还在校准」）；否则校准中锁持平 + 线稿。
        if facts.bodyAgeOptOut {
            sketch.insert(.lockedBody)
        } else if facts.isAgeCalibrating {
            sketch.insert([.figureSketch, .lockedBody])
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
            figureOpacity: facts.bodyAgeOptOut ? 1 : figureOpacity(halfWidth: facts.ageHalfWidth),
            subtitle: inputs.subtitle,
            ageLine: facts.bodyAgeOptOut ? "" : facts.ageLine,
            sceneVersion: SceneEngine.version
        )
    }

    // MARK: - Current energy (LP4)

    /// The current-energy reading these inputs give (`CurrentEnergyPolicy.reading` with the build's fallback): what `.currentEnergy`
    /// draws, and what AppCore shows as the shadow reading under `.morningTier` (LP4 Step B). The prediction is used only when the
    /// sky is drawn (`facts.hasSleepRecord`, the same gate that blanks the weather), so spirit is predicted exactly when the sky is.
    public static func spiritReading(_ inputs: SceneInputs) -> SpiritReading {
        CurrentEnergyPolicy.reading(
            reports: inputs.currentEnergy,
            knownSleepStarts: inputs.knownSleepStarts,
            horizon: inputs.spiritHorizon,
            predicted: inputs.facts.hasSleepRecord ? inputs.predictedSpirit : [],
            now: inputs.now
        )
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

    // MARK: - 不透明度

    /// α = clamp(1 − slope × (hw − 1.5) / 1.5, 0.7, 1.0)；半宽非有限按全实。
    static func figureOpacity(halfWidth: Double) -> Double {
        typealias Opacity = SceneConstants.Scene.Opacity
        guard halfWidth.isFinite else { return 1 }
        let span = Opacity.minHalfWidth - Opacity.fullHalfWidth
        let alpha = 1 - Opacity.slope * (halfWidth - Opacity.fullHalfWidth) / span
        return Swift.min(1, Swift.max(Opacity.floor, alpha))
    }
}
