import Foundation

/// 一夜的真实周期相位（实验室真值，阶段 7 Task 1 的 V 表）。
/// - `follicular`：有排卵周期里排卵夜之前；
/// - `luteal`：有排卵周期里排卵夜起到下次开始前（黄体效应所在的夜）；
/// - `unknown`：没有可分的相位——无排卵周期、激素避孕（撤退性出血之间没有周期生理）、男性。
public enum CyclePhase: String, Sendable, CaseIterable, Comparable {
    case follicular
    case luteal
    case unknown

    public static func < (lhs: CyclePhase, rhs: CyclePhase) -> Bool {
        (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
    }

    public var title: String {
        switch self {
        case .follicular: "卵泡期"
        case .luteal: "黄体期"
        case .unknown: "无相位"
        }
    }

    /// 第 `night` 夜在 `cycles` 里的真实相位（周期外或无排卵为 `unknown`）。
    public static func of(night: Int, cycles: [MenstrualCycle]) -> CyclePhase {
        guard let cycle = cycles.last(where: { $0.start <= night }), cycle.contains(night: night), cycle.isOvulatory else {
            return .unknown
        }
        return night - cycle.start >= cycle.ovulationDay ? .luteal : .follicular
    }
}
