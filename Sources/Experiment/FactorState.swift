import Foundation

/// 主结局（自评）上每个因子的显示三态（规格 9.3）。高水平 = 「多动」，所以「有帮助」读作「多动有帮助」。
///
/// - n < 60，或回归里有单元的日历日 < 56（`ExperimentConstants.Analysis.minimumClaimDays`）→ `observing(n, 60)`；
/// - 置信序列下界 > 0 → `helps`（「看起来有帮助」）；
/// - 置信序列上界 < 0 → `noDifferenceOrHarm`（「看不出差别或可能反效果」，规格原文）；
/// - 否则 → `observing(n, 60)`（「还在观察 (n/60)」）。
/// 三态只进方法页，不显示数值区间、不进组件（规格 9.3）。
public enum FactorState: Sendable, Equatable, Codable {
    case observing(n: Int, needed: Int)
    case helps
    case noDifferenceOrHarm
}
