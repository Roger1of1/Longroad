import Foundation
import VitalsCore

/// 动作库（规格 8.2：4 条日动作 + 1 条空动作 + 1 条周动作；`actions-v2` 起 C 是「提前 M 分钟上床」，阶段 7 Task 27）。
///
/// 措辞是**占位**，存在 `ActionConstants.Copy`（规格 8.5 的示例 + 每条至少一个等价说法，每句中英两种语言），UI 定稿时再定；定稿时只换
/// 那里的字符串，换措辞不换 `ActionEngine.libraryTag`。约束（规格 8.5 及其英文部分、10.6、15「组件文本」；`ActionCopyTests` 逐条钉住）：
/// 收益框架、具体可完成、一次性；代入参数极值后不超 `ActionConstants.Copy.budget`（字幕行小号：中文 12 字、英文 22 字符）；不含
/// `ForbiddenList` 的词；除 `{N}` `{X}` `{M}` 代入的动作参数外不含数字（画面无度量数字）。
public enum ActionLibrary {

    /// 当前库（`ActionEngine.libraryTag`），按 `ActionID.allCases` 的顺序。
    public static let current: [ActionEntry] = ActionID.allCases.map { entry($0) }

    /// 一条动作的库条目。规格 8.2 载体表：
    /// - A：读书专注的走动段为主；无会话的日子写字幕行（早间位）。
    /// - B / C：早间位 + 20:00 的 timeline 条目（规格 8.3「晚间动作由组件 timeline 在 20:00 再渲染一次」，载体表「不变」）。
    /// - D：坡度与会话节奏表承载；字幕行只在候选条件成立时写（早间位）。
    /// - E：字幕行的巩固句或留空。
    /// - W：周通知；组件不放周动作。
    ///
    /// 字幕时窗由载体决定（`ActionSubtitle`）：有 `.morningLine` 才有早窗，有 `.eveningLine` 才有晚窗。
    /// `library`：决定的库标签（缺省当前的）；只影响措辞（`actions-v1` 的 C 是旧措辞），载体与节奏各版相同。
    public static func entry(_ id: ActionID, library: String = ActionEngine.libraryTag) -> ActionEntry {
        let templates = ActionConstants.Copy.templates(id, library: library)
        return switch id {
        case .walk:
            ActionEntry(id: id, cadence: .daily, carriers: [.sessionWalks, .morningLine], templates: templates)
        case .bedtime, .extraSleep:
            ActionEntry(id: id, cadence: .daily, carriers: [.morningLine, .eveningLine], templates: templates)
        case .easyDay:
            ActionEntry(id: id, cadence: .daily, carriers: [.slopeAndRhythm, .morningLine], templates: templates)
        case .hold:
            ActionEntry(id: id, cadence: .daily, carriers: [.morningLine], templates: templates)
        case .weeklyAerobic:
            ActionEntry(id: id, cadence: .weekly, carriers: [.weeklyDigest], templates: templates)
        }
    }

    /// E 巩固句（规格 8.2 E「巩固型措辞」；「好转日」的可执行定义见裁定 R-A17，由 `ActionSelector` 判定）：按昨日被采纳的动作
    /// 选句，每个 ≥ 2 句轮换。键只有 A–D：E 与 W 不会被巩固。句子存在 `ActionConstants.Copy.consolidation`。
    public static let consolidation: [ActionID: [LocalizedCopy]] = ActionConstants.Copy.consolidation
}
