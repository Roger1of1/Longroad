import Foundation

/// 动作库 v1（规格 8.2：4 条日动作 + 1 条空动作 + 1 条周动作）。
///
/// 措辞是**占位**（规格 8.5 的示例 + 每条至少一个等价说法），UI 阶段定稿；定稿时只换这里的字符串，换措辞不换 `ActionEngine.libraryTag`。
/// 约束（规格 8.5、10.6、15「组件文本」；Task 14 的文案测试逐条钉住）：收益框架、具体可完成、一次性；代入参数极值后
/// ≤ 12 字（字幕行小号）；不含规格 8.5 / 7.4 的禁用词；除 `{N}` `{X}` `{M}` 代入的动作参数外不含数字（画面无度量数字）。
public enum ActionLibrary {

    /// 按 `ActionID.allCases` 的顺序。
    public static let v1: [ActionEntry] = ActionID.allCases.map(entry)

    /// 一条动作的库条目。规格 8.2 载体表：
    /// - A：读书专注的走动段为主；无会话的日子写字幕行（早间位）。
    /// - B / C：早间位 + 20:00 的 timeline 条目（规格 8.3「晚间动作由组件 timeline 在 20:00 再渲染一次」，载体表「不变」）。
    /// - D：坡度与会话节奏表承载；字幕行只在候选条件成立时写（早间位）。
    /// - E：字幕行的巩固句或留空。
    /// - W：周通知；组件不放周动作。
    public static func entry(_ id: ActionID) -> ActionEntry {
        switch id {
        case .walk:
            ActionEntry(
                id: id, cadence: .daily, carriers: [.sessionWalks, .morningLine],
                templates: ["今天走 {N} 分钟，够了", "走 {N} 分钟就好"]
            )
        case .bedtime:
            ActionEntry(
                id: id, cadence: .daily, carriers: [.morningLine, .eveningLine],
                templates: ["今晚 {X} 前躺下", "{X} 前上床"]
            )
        case .extraSleep:
            ActionEntry(
                id: id, cadence: .daily, carriers: [.morningLine, .eveningLine],
                templates: ["今晚多睡 {M} 分钟", "今晚补 {M} 分钟觉"]
            )
        case .easyDay:
            ActionEntry(
                id: id, cadence: .daily, carriers: [.slopeAndRhythm, .morningLine],
                templates: ["今天别上强度", "今天轻松点动"]
            )
        case .hold:
            ActionEntry(id: id, cadence: .daily, carriers: [.morningLine], templates: [""])
        case .weeklyAerobic:
            ActionEntry(
                id: id, cadence: .weekly, carriers: [.weeklyDigest],
                templates: ["本周补一次户外有氧", "这周出门快走或跑一次"]
            )
        }
    }

    /// E 巩固句（规格 8.2 E「巩固型措辞」；「好转日」的可执行定义见裁定 R-A17，由 Task 14 判定）：按昨日被采纳的动作选句，
    /// 每个 ≥ 2 句轮换。键只有 A–D：E 与 W 不会被巩固。
    public static let consolidation: [ActionID: [String]] = [
        .walk: ["昨天走够了，今天照旧", "走得不错，照旧就好"],
        .bedtime: ["昨晚睡得早，今天照旧", "作息稳住了，照旧就好"],
        .extraSleep: ["昨晚睡够了，今天照旧", "睡够了，照旧就好"],
        .easyDay: ["缓过来了，今天照旧", "歇好了，照常就行"],
    ]
}
