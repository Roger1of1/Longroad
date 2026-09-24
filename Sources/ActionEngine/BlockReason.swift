import Foundation

/// 候选动作没被选中的原因（写进决定事件，复盘与校准清单第 27 条用）。一条候选只记第一个挡住它的原因，按选择规则的顺序：
/// 冷启动 → 急性 → 连续冷却 → 窗冷却 → 参数 → 优先级。`rawValue` 是事件里的稳定键。
public enum BlockReason: String, Sendable, Codable {
    /// 冷启动未开放（规格 8.4）。
    case coldStart
    /// 急性激活期只留 D / E、禁用 A 与 W（规格 8.1 禁忌；R-A4、R-A16）。
    case acuteRestriction
    /// 同一动作连续 ≤ 2 天 / W 连续 ≤ 2 周（规格 8.3；R-A6、R-A12）。
    case cooldownConsecutive
    /// 14 天内 ≤ 5 次 / 8 周内 ≤ 3 次（规格 8.3；R-A12）。
    case cooldownWindow
    /// 参数取不到（B 的 X 窗内 < 14 夜、C 的 M 缺睡眠需求或时长）。
    case parameterUnavailable
    /// 同日有优先级更高的动作被选中（D > A > B > C，R-A2）。
    case lowerPriority
}
