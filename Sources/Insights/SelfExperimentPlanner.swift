import Foundation
import ModelEngine

/// 把一条 clear 的关联转成分块自我实验的提议（计划 Task 25「钩子」，裁定 R-P7-31）。纯函数、确定性。**本阶段不做块实验的分析器**（附录 B）。
///
/// - 块长 3 天（SleepBandits 2020：越短越多人做完）。
/// - 所需天数：配对块设计的正态近似 n = 2(z₀.₉₇₅ + z₀.₈)²σ²/δ²（σ = 本人这个结局在关联回归里的残差 SD，δ = 观测到的效应，同为模型单位），
///   再乘 1.2 容忍漏天，向上取整。
/// - 排程：块数 = ⌈所需天数 / 块长⌉ 向上凑成偶数；每两块一对、对内随机先后（有 / 没有这个行为），从提议后的第一天起连着排——提前显示
///   接下来的条件。随机源是带种子的 `SeededGenerator`：种子 = 引擎种子与（行为、结局）的序号混合（SplitMix64 的两个常数），同一输入逐位相同。
public enum SelfExperimentPlanner {

    public static func proposal(
        behavior: BehaviorKey, outcome: AssociationOutcome, effect: Double, residualSD: Double, startDay: LocalDay, seed: UInt64
    ) -> SelfExperimentProposal? {
        typealias A = InsightsConstants.Associations
        guard let days = daysNeeded(effect: effect, residualSD: residualSD) else { return nil }
        let length = A.proposalBlockLength
        return SelfExperimentProposal(
            behavior: behavior, outcome: outcome, blockLengthDays: length, estimatedDaysNeeded: days,
            schedule: schedule(days: days, blockLength: length, start: startDay, seed: mixedSeed(seed, behavior: behavior, outcome: outcome))
        )
    }

    /// 所需天数（见类型注释）；效应为 0、SD 非正或非有限时 nil。
    public static func daysNeeded(effect: Double, residualSD: Double) -> Int? {
        typealias A = InsightsConstants.Associations
        guard effect.isFinite, residualSD.isFinite, effect != 0, residualSD > 0 else { return nil }
        let z = A.proposalAlphaZ + A.proposalPowerZ
        let n = 2 * z * z * residualSD * residualSD / (effect * effect) * A.proposalMissedDayAllowance
        guard n.isFinite, n < 10_000 else { return nil }
        return Int(n.rounded(.up))
    }

    /// 排程（见类型注释）。
    public static func schedule(days: Int, blockLength: Int, start: LocalDay, seed: UInt64) -> [ExperimentBlock] {
        guard days > 0, blockLength > 0 else { return [] }
        var blocks = (days + blockLength - 1) / blockLength
        if blocks % 2 == 1 { blocks += 1 }
        var generator = SeededGenerator(seed: seed)
        var result: [ExperimentBlock] = []
        var day = start
        for _ in 0..<(blocks / 2) {
            let withFirst = generator.next() & 1 == 0
            for withBehavior in [withFirst, !withFirst] {
                let end = day.adding(days: blockLength - 1)
                result.append(ExperimentBlock(days: day...end, withBehavior: withBehavior))
                day = end.adding(days: 1)
            }
        }
        return result
    }

    /// 引擎种子与（行为、结局）的序号混合。
    static func mixedSeed(_ seed: UInt64, behavior: BehaviorKey, outcome: AssociationOutcome) -> UInt64 {
        let b = UInt64(BehaviorKey.allCases.firstIndex(of: behavior) ?? 0) + 1
        let o = UInt64(AssociationOutcome.allCases.firstIndex(of: outcome) ?? 0) + 1
        return seed ^ (b &* 0x9E37_79B9_7F4A_7C15) ^ (o &* 0xBF58_476D_1CE4_E5B9)
    }
}
