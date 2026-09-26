import Foundation

/// 一夜的月经周期相位（阶段 7 Task 12，裁定 R-P7-17；计划第 4.7 节契约）。由 `CycleModel.phase(atNight:)` 给出，只看不晚于这一夜的起点
///（as-of，裁定 R-P7-M1）。
///
/// - `follicular(day:)`：最近一次开始后的第 `day` 夜（开始当夜为 0），在黄体窗之前。
/// - `luteal(daysToNext:)`：黄体窗 [预测下次 − 13, 预测下次) 与超期第 1–7 天；`daysToNext` = 预测下次的日序 − 这一夜的日序，
///   黄体窗内 1…13，超期为 0…−6（0 = 预测的下次开始日当夜，即超期第 1 天）。
/// - `unknown`：没有可用的相位（原因见 `UnknownReason`）。
/// - `suppressed`：门控区间内（`ReproductiveGate`）。
/// `unknown` 与 `suppressed` 的下游完全相同：不打 LUTEAL、Fourier 该夜 F = 0、不扣偏移。
public enum MenstrualPhase: Sendable, Hashable, Codable {
    case follicular(day: Int)
    case luteal(daysToNext: Int)
    case unknown(UnknownReason)
    case suppressed(ReproductiveGate)

    public enum UnknownReason: String, Sendable, Hashable, Codable, CaseIterable {
        /// 这一夜之前（含当夜）没有任何经期起点。
        case noPeriodStart
        /// 最近一次开始距这一夜超过 60 天（`staleAnchorDays`）。
        case stale
        /// 超期第 8 天起（预测的下次开始已过 7 天仍没有登记）。
        case overdue
        /// 没有可用的周期长度：已登记周期不足 3 个且档案没有周期长度。
        case noCycleLength
        /// 没读到生殖健康区间（Q2 未获批）时，已登记周期不足 3 个——规律性无从判断（宫内节育器规则对所有人，R-P7-G1）。
        case fewLoggedCycles
        /// 没读到生殖健康区间时，最近已登记周期长的 CV ≥ 20%（同上）。
        case irregularCycles
    }

    /// 打 LUTEAL 的夜：黄体窗与超期第 1–7 天。
    public var isLuteal: Bool {
        if case .luteal = self { return true }
        return false
    }

    /// 有可用相位（卵泡或黄体）：回归 Fourier 有角度、偏移可扣。
    public var isKnown: Bool {
        switch self {
        case .follicular, .luteal: true
        case .unknown, .suppressed: false
        }
    }
}
