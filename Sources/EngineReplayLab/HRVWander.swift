import Foundation
import ModelEngine

/// ln rMSSD 的月尺度慢波动（裁定 R-F3 的「慢波动空跑」，`ReplayScenario.DataVariant.hrvWander` / `.hrvWanderSinusoid`）。
///
/// 为什么要它：合成人群的 ln rMSSD 只有个人均值、季节（冬夏振幅 0.02–0.06）、夜间 AR(1) 残差与逐夜的已知扰动（饮酒、训练、晚睡、时差、
/// 黄体期、热夜）。真人还有按月起伏的阶段——压力期、训练周期、作息与饮酒的阶段性变化——长期层的斜率检验会把它们的上坡段读成
/// 「8 周趋势」。这是一个空假设：波动均值回归、没有持续的变化，长期层在它上面报的都算误报（第 15 节的约束 ≤ 0.60 / 激活人年）。
///
/// 幅度与时间尺度是**假设**，不是文献估计：我们没有找到一般成年人夜间 ln rMSSD 在「月」这一尺度上的个体内波动的发表估计
///（找得到的是日间 / 周内变异，例如奥运水球运动员 16 周 WHOOP 夜间 ln rMSSD 的周内 CV 5.4% ± 0.7%，PMC9505647；
/// 不是周均值在月尺度上的起伏）。取值依据：(1) 任务书给的量级——振幅 0.03–0.05 ln、周期 6–12 周；(2) 与本实验室对 RHR 已有的慢波动同一相对量级：
/// `UserTraits.SlowWander` 的 RHR 波动 SD 0.3–0.6 bpm，约为夜间 RHR SD（1.3–2.6 bpm）的 0.2–0.3 倍；ln rMSSD 夜间 SD 0.10–0.20，
/// 同一倍数即 0.02–0.06。上线后用真实数据核对（校准清单第 46 条：专用滤波器 56·β̂ 的逐月分布）。
///
/// 两种形状（各自从 `ReplaySeed.Stream.hrvWander` 的开头取数，不动任何既有场景的随机数）：
/// - `weeklyAR1`（约束用）：周节点上的平稳 AR(1)，节点 SD `amplitude` ~ U[0.03, 0.05] ln，周自相关 φ_w ~ U[0.72, 0.85]
///  （e 折时间 3–6 周，「月尺度」），节点之间线性插值成逐夜值（周与周之间没有台阶）。8 周前后差的 SD = amplitude·√(2(1 − φ_w⁸))
///   ≈ 0.036–0.060 ln。
/// - `sinusoid`（敏感性对照）：amplitude ~ U[0.03, 0.05] ln、周期 ~ U[42, 84] 天、相位 ~ U[0, 2π)。8 周前后差最大
///   2·amplitude·|sin(π·56 / 周期)|，周期 12 周时 0.052–0.087——正弦的上坡段斜率可达 amplitude·2π / 周期 ≈ 0.0022–0.0075 ln / 夜，
///   与 −0.12 / 8 周（0.0021 / 夜）同量级或更陡：这是斜率检验最难分辨的空假设。
public struct HRVWander: Sendable, Equatable {

    public enum Shape: String, Sendable, CaseIterable {
        case weeklyAR1
        case sinusoid
    }

    public let shape: Shape
    /// `weeklyAR1`：周节点的平稳 SD；`sinusoid`：振幅。ln 单位。
    public let amplitude: Double
    /// `weeklyAR1`：周自相关 φ_w；`sinusoid`：周期（天）。
    public let timescale: Double
    /// 逐夜的波动值（与 `SyntheticUser.nights` 对齐），加到 ln rMSSD 上。
    public let values: [Double]

    /// 周节点间隔（夜）。
    static let knotSpacingNights = 7

    /// 某数据口径下的逐夜波动；不是慢波动口径时 nil（生产口径与另三种对照口径逐位不变）。
    public static func values(for user: SyntheticUser, data: ReplayScenario.DataVariant) -> [Double]? {
        switch data {
        case .hrvWander: generate(for: user, shape: .weeklyAR1).values
        case .hrvWanderSinusoid: generate(for: user, shape: .sinusoid).values
        case .production, .unroundedRHR, .legacyAppleWindows, .noiseOnly, .appleWatch, .appleWatchFullWear, .appleWatchQuietRHR,
             .appleWatchQuietRespiration, .appleWatchWristTemperatureEverywhere, .appleWatchAllIdeal,
             .appleWatchLoadNone, .appleWatchLoadStrain, .appleWatchLoadColumn: nil
        case .realismWear, .appleWatchRealismWear, .realismTails, .realismHRVNoise, .realismSkinTemperature, .realismSleep,
             .realismSleepWeekend, .realismAll, .realismAllRealWear, .appleWatchRealismAll, .appleWatchRealismAllRealWear: nil
        }
    }

    public static func generate(for user: SyntheticUser, shape: Shape) -> HRVWander {
        var g = SeededGenerator(seed: ReplaySeed.derive(
            population: user.traits.populationSeed, user: user.traits.userIndex, stream: .hrvWander
        ))
        let nights = user.nights.count
        let amplitude = g.uniform(0.03, 0.05)
        switch shape {
        case .weeklyAR1:
            let phi = g.uniform(0.72, 0.85)
            let knotCount = nights / knotSpacingNights + 2
            let innovationSD = amplitude * (1 - phi * phi).squareRoot()
            var knots: [Double] = []
            knots.reserveCapacity(knotCount)
            // 平稳起点：第一个节点直接取平稳分布，没有预热段。
            knots.append(amplitude * g.nextGaussian())
            for _ in 1..<knotCount {
                knots.append(phi * (knots.last ?? 0) + innovationSD * g.nextGaussian())
            }
            let values = (0..<nights).map { night -> Double in
                let k = night / knotSpacingNights
                let fraction = Double(night - k * knotSpacingNights) / Double(knotSpacingNights)
                return (1 - fraction) * knots[k] + fraction * knots[k + 1]
            }
            return HRVWander(shape: shape, amplitude: amplitude, timescale: phi, values: values)
        case .sinusoid:
            let period = g.uniform(42, 84)
            let phase = g.uniform(0, 2 * Double.pi)
            let values = (0..<nights).map { night in
                amplitude * sin(2 * Double.pi * Double(night) / period + phase)
            }
            return HRVWander(shape: shape, amplitude: amplitude, timescale: period, values: values)
        }
    }
}

extension HRVWander.Shape {
    /// 这种形状对应的数据口径。
    public var dataVariant: ReplayScenario.DataVariant {
        switch self {
        case .weeklyAR1: .hrvWander
        case .sinusoid: .hrvWanderSinusoid
        }
    }
}

/// 慢波动本身的计数（U 表），可跨用户相加：每个用户的幅度与时间尺度，以及波动值自己的 8 周前后差 w(d) − w(d − 56)。
public struct HRVWanderTally: Sendable, Equatable {
    public var users = 0
    public var amplitudes: [Double] = []
    public var timescales: [Double] = []
    /// d ≥ 56 的夜数。
    public var nights = 0
    public var nightsAboveMCID = 0
    public var nightsAboveTarget = 0
    public var sumOfSquaredChanges = 0.0

    public init() {}

    /// 8 周前后差按 `EngineParameters.LongTerm.cumulativeWindowDays`（56）；MCID = ln rMSSD 的 0.075，目标 = 缓慢下降的 |−0.12|。
    public init(wander: HRVWander) {
        users = 1
        amplitudes = [wander.amplitude]
        timescales = [wander.timescale]
        let horizon = EngineParameters.LongTerm.cumulativeWindowDays
        let mcid = EngineParameters.LongTerm.mcid[.lnRMSSD] ?? 0
        let target = abs(EffectSchedule.hrvDeclineTotal)
        for night in wander.values.indices where night >= horizon {
            let change = abs(wander.values[night] - wander.values[night - horizon])
            nights += 1
            sumOfSquaredChanges += change * change
            if change > mcid { nightsAboveMCID += 1 }
            if change > target { nightsAboveTarget += 1 }
        }
    }

    /// 8 周前后差的均方根（均值为 0 的平稳过程即 SD）。
    public var eightWeekChangeSD: Double? {
        nights > 0 ? (sumOfSquaredChanges / Double(nights)).squareRoot() : nil
    }

    public static func + (lhs: HRVWanderTally, rhs: HRVWanderTally) -> HRVWanderTally {
        var sum = lhs
        sum.users += rhs.users
        sum.amplitudes += rhs.amplitudes
        sum.timescales += rhs.timescales
        sum.nights += rhs.nights
        sum.nightsAboveMCID += rhs.nightsAboveMCID
        sum.nightsAboveTarget += rhs.nightsAboveTarget
        sum.sumOfSquaredChanges += rhs.sumOfSquaredChanges
        return sum
    }
}
