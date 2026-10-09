import Foundation
import ModelEngine

/// 一条 `finding` 事件的去重单位（阶段 5 C 线，裁定 R-P5-C3）：周期号 + 层 + 特征键 + 发现的**内容**，忽略行下标。
///
/// 重放路径的事件集合含「上次的最后一行」（它的白天字段今天才齐）与同日重跑的目标（R-17-2），这几行的发现原先每次重算都重记一条。
/// 不照搬降级的 (周期, key)「留第一条」（R-A28）：上次最后一行的重放正是为了让它的白天字段第一次齐全，长期层 walkingSpeed / vo2Max
/// 的第一版可能少一天观测——内容变了的第二版是精化，照落（消费方与之前看到的一样）；只有**内容相同**的副本不再落。
///
/// 内容里不含行下标（`EngineFindingEvent.dayIndex`、`LongTermFinding.evaluatedAtDay`）：回填插入更早的周期之后全部行下标平移，
/// 同一周期同一发现的下标变了，它仍是同一条。也不含 `cycleStart`：同一个周期的开始时刻由周期号决定，这一版之前落的事件没有这个键。
/// 浮点按位比较（±0 归一为 +0，与 `==` 同义）：JSON 往返对 `Double` 是精确的（最短往返表示），库里解回来的与刚算出的同一个值逐位相等；
/// NaN 不会出现（`JSONEncoder` 拒绝编码非有限值，这样的发现根本落不了库）。
struct EngineFindingSlot: Hashable {
    let cycleID: String
    let layer: EngineFindingLayer
    let key: FeatureKey
    /// 长期层：累计变化、可信区间两端、方向与两道门；行为层：斜率、下降概率、累计变化、周数。`Double` 按位存（见类型注释）。
    let content: [UInt64]

    /// `event` 里对应层的发现缺失（坏事件）时 nil。
    init?(cycleID: String, event: EngineFindingEvent) {
        self.cycleID = cycleID
        layer = event.layer
        switch event.layer {
        case .longTerm:
            guard let finding = event.longTerm else { return nil }
            key = finding.key
            content = [
                Self.bits(finding.cumulativeChange),
                Self.bits(finding.credibleInterval.lowerBound),
                Self.bits(finding.credibleInterval.upperBound),
                finding.isImprovement ? 1 : 0,
                finding.exceedsMDC ? 1 : 0,
                finding.exceedsMCID ? 1 : 0,
            ]
        case .behavior:
            guard let finding = event.behavior else { return nil }
            key = finding.key
            content = [
                Self.bits(finding.slopePerWeek),
                Self.bits(finding.probabilityDeclining),
                Self.bits(finding.cumulativeChange),
                UInt64(bitPattern: Int64(finding.weeks)),
            ]
        }
    }

    /// ±0 同一个位模式（`-0.0 == 0.0`），其余按位。
    private static func bits(_ value: Double) -> UInt64 {
        value == 0 ? 0 : value.bitPattern
    }
}
