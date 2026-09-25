import Foundation

/// 主结局（自评）上每个因子的显示四态（规格 9.3；阶段 7 计划 Task 9，裁定 R-P7-11、缺陷 11）。高水平 = 「多动」，所以「有帮助」读作
/// 「多动有帮助」。判定顺序（`ExperimentAnalyzer.state`）：
///
/// 1. n < 60 → `observing(n, 60)`（不带原因）；回归里有单元的日历日 < 56 → `observing(…, .notEnoughDays)`；有效性门挡下
///    （完成率或应答率依赖臂）→ `observing(…, .attrition)`。
/// 2. 置信序列下界 > 0 → `helps`（「看起来有帮助」）；上界 < 0 → `noDifferenceOrHarm`（「可能反效果」，编码沿用旧名）。
///    近 4 周在衰减时这两个方向性结论改为 `observing(…, .decaying)`。helps 与「落在 (0, 0.5) 内」同时成立时取 helps（正向优先）。
/// 3. 置信序列整个落在 (−0.5, +0.5) 分内 → `probablyNoDifference`（「大概没差别」：等价判定，Lakens 2017；±0.5 = 五点量表半档）。
///    旧的三态里「没有差别」只能靠上界 < 0（有害证据）才到，零效应的因子最长 365 天停在「还在观察」（缺陷 11）。
/// 4. 否则 → `observing(n, 60)`。
///
/// 四态只进方法页，不显示数值区间、不进组件（规格 9.3）。`reason` 是阶段 7 新增的关联值：旧 `experimentAnalysis` 事件没有这个键，
/// 解出 nil；nil 时编码里不出这个键。
public enum FactorState: Sendable, Equatable, Codable {
    case observing(n: Int, needed: Int, reason: ObservingReason? = nil)
    case helps
    case noDifferenceOrHarm
    case probablyNoDifference
}
