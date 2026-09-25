import Foundation
import ModelEngine

/// 阶段 7 人群的逐周期抽样（计划 Task 1「Bull 周期」）。
///
/// 每个周期：卵泡期 F ~ N(μ_F, σ_F)、黄体期 L ~ N(μ_L, σ_L)，各自取整；周期长 = F + L 裁到 [21, 45]，裁掉的部分由卵泡期吸收
///（黄体期长度稳定是 Bull 2019 的主结论之一，裁剪不该改它的分布）。无排卵周期（概率见 `ReproductiveProfile.anovulatoryProbability`）
/// 没有黄体生理，长度按「卵泡 + 14」抽。激素避孕：每 28 天一次撤退性出血，没有排卵。
/// 黄体效应从排卵夜（开始 + 卵泡长）起到下次开始前止——不再是旧口径的固定 `length − 14`。
///
/// 取数：每个周期恰好 5 个数（两个正态、三个均匀：无排卵、登记选择、登记延迟），与结果无关；第一个周期的起点在第 0 夜之前
///（与旧口径同一做法，第 0 夜就有相位）。
public enum BullCycleModel {

    /// 周期长度的裁剪区间，天。
    public static let lengthClamp: ClosedRange<Int> = 21...45
    /// 无排卵周期长度里代替黄体期的天数（计划 Task 1：长度按卵泡 + 14 抽）。
    static let anovulatoryTailDays = 14
    /// 抽到回放末尾之后再多抽的夜数（下一个起点落在回放之外，最后一夜也有完整周期）。
    static let tailNights = 40

    public static func cycles(days: Int, profile: ReproductiveProfile, generator g: inout SeededGenerator) -> [MenstrualCycle] {
        let nominal = Int(profile.meanCycleDays.rounded())
        var start = -g.integer(0, max(nominal - 1, 0))
        var cycles: [MenstrualCycle] = []
        while start < days + tailNights {
            let cycle = next(start: start, profile: profile, generator: &g)
            cycles.append(cycle)
            start = cycle.nextStart
        }
        return cycles
    }

    /// 从 `start` 起的下一个周期（恰好取 5 个数）。
    static func next(start: Int, profile: ReproductiveProfile, generator g: inout SeededGenerator) -> MenstrualCycle {
        let zFollicular = g.nextGaussian()
        let zLuteal = g.nextGaussian()
        let uAnovulatory = g.nextUnitOpen()
        let uLogChoice = g.nextUnitOpen()
        let uLogDelay = g.nextUnitOpen()
        let logDelay = profile.logging.logDelay(choice: uLogChoice, delay: uLogDelay)

        guard profile.hasCyclePhysiology else {
            return MenstrualCycle(
                start: start, length: ReproductiveProfile.withdrawalIntervalDays, follicularDays: nil, isOvulatory: false,
                logDelayDays: logDelay
            )
        }
        let follicular = max(1, Int((profile.meanFollicularDays + profile.follicularSD * zFollicular).rounded()))
        let anovulatory = uAnovulatory < profile.anovulatoryProbability
        let luteal = anovulatory
            ? anovulatoryTailDays
            : max(1, Int((profile.meanLutealDays + profile.lutealSD * zLuteal).rounded()))
        let length = min(max(follicular + luteal, lengthClamp.lowerBound), lengthClamp.upperBound)
        return MenstrualCycle(
            start: start, length: length, follicularDays: length - luteal, isOvulatory: !anovulatory, logDelayDays: logDelay
        )
    }
}
