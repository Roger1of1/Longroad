import Foundation
import VitalsCore

/// 一个结算周期恰好一条的日动作决定（规格 8.3「每天最多一条日动作（含 E）」），`ActionSelector.decideDay` 的输出；
/// Task 16 把它整条落进 `actionDecision` 事件的 `detail`（CanonicalJSON）。`rawValue` 类的键（动作码、源、挡法）是事件里的稳定键。
///
/// **语言中立**（阶段 5 copy-en，裁定 R-P5-A4；`ActionEngine` 1.1.0）：决定不存文字。字幕上显示的那一行是 `line`（由动作、参数、
/// 措辞序号、巩固对象算出），文字由 `text(_:)` 按显示时的语言渲染。1.0.0 的旧事件带中文 `"text"`（与两个时窗里的 `"text"`）：
/// 解码进 `legacyText`，只在库标签对不上、没法重新渲染时显示（见 `text(_:)`）。
public struct DailyActionDecision: Sendable, Equatable, Codable {
    public let cycleID: String
    public let dayIndex: Int
    /// 决定时刻（调用方给的时钟；字幕时窗按它所在的当地日算）。
    public let decidedAt: Date
    /// A–E（W 只在周选择里出）。
    public let action: ActionID
    /// 使选中动作成立的第一个源（`TriggerSource.allCases` 序）；E 为 nil。
    public let chosenSource: TriggerSource?
    /// 选中动作的参数（A 的 N、B 的 X、C 的 M）；D、E 为 `.none`。
    public let parameters: ActionParameters
    /// 措辞序号（规格 8.3「≥ 2 种等价措辞轮换」）；E 空行为 0。
    public let variant: Int
    /// E 巩固句时 = 被巩固的动作（R-A17）；其余 nil。
    public let consolidatedAfter: ActionID?
    /// 1.0.0 旧事件里存的文案（当时只有中文）；新决定恒为 nil、不编码（编码键仍是 `"text"`）。只在 `text(_:)` 重渲染不了时显示。
    public let legacyText: String?
    /// 早窗 [决定, 20:00)（决定早于 12:00 时）。
    public let morning: SubtitleWindow?
    /// 晚窗 [max(20:00, 决定), 次日 04:00)（只有 B、C）。
    public let evening: SubtitleWindow?
    /// 当天的触发判定（含偏离量，审计用）。
    public let evaluation: TriggerEvaluation
    /// 被挡下的候选，按优先级 D、A、B、C 的顺序，每条动作至多一条。
    public let blocked: [BlockedCandidate]
    /// 设备不一致（规格 4.4）：只记录、不改选择（裁定 R-A15）。
    public let deviceInconsistent: Bool
    /// `ActionEngine.version`。
    public let engineVersion: String
    /// `ActionEngine.libraryTag`。
    public let libraryTag: String
    /// 替代决定（安全降级，或替代上不了屏的决定，裁定 R-A26）所替代的那条的 `decidedAt`（Task 16 填）；选择器给的恒为 nil。
    public let supersedesDecidedAt: Date?
    /// 决定时字幕行被系统状态句占着（临时结算 / 需要重新连接 WHOOP，`SubtitleComposer.systemState` 非 nil）：这条决定上不了屏，
    /// 粘性不保护它，下一次上得了屏的结算的重算替代它（裁定 R-A26，Task 16 的服务填 `true`）；没被替代的不算投放（`isIssued`，
    /// R-A26 修订）。选择器给的、上得了屏的恒为 nil——
    /// nil 不编码，旧事件与可上屏的决定的 detail 逐位不变；解码缺键为 nil。
    public let maskedBySystemState: Bool?

    public init(
        cycleID: String,
        dayIndex: Int,
        decidedAt: Date,
        action: ActionID,
        chosenSource: TriggerSource?,
        parameters: ActionParameters,
        variant: Int,
        consolidatedAfter: ActionID?,
        legacyText: String?,
        morning: SubtitleWindow?,
        evening: SubtitleWindow?,
        evaluation: TriggerEvaluation,
        blocked: [BlockedCandidate],
        deviceInconsistent: Bool,
        engineVersion: String,
        libraryTag: String,
        supersedesDecidedAt: Date?,
        maskedBySystemState: Bool?
    ) {
        self.cycleID = cycleID
        self.dayIndex = dayIndex
        self.decidedAt = decidedAt
        self.action = action
        self.chosenSource = chosenSource
        self.parameters = parameters
        self.variant = variant
        self.consolidatedAfter = consolidatedAfter
        self.legacyText = legacyText
        self.morning = morning
        self.evening = evening
        self.evaluation = evaluation
        self.blocked = blocked
        self.deviceInconsistent = deviceInconsistent
        self.engineVersion = engineVersion
        self.libraryTag = libraryTag
        self.supersedesDecidedAt = supersedesDecidedAt
        self.maskedBySystemState = maskedBySystemState
    }

    /// 编码键：`legacyText` 沿用 1.0.0 的 `"text"` 键（旧事件的中文文案解进来；新决定是 nil，合成的编码不写这个键）。
    enum CodingKeys: String, CodingKey {
        case cycleID, dayIndex, decidedAt, action, chosenSource, parameters, variant, consolidatedAfter
        case legacyText = "text"
        case morning, evening, evaluation, blocked, deviceInconsistent, engineVersion, libraryTag, supersedesDecidedAt
        case maskedBySystemState
    }

    /// 字幕行上的那一行（语言中立）；E 空行、或选中的动作缺参数为 nil。选中但没有时窗（如 12:00 后决定的 A）照样有一行，只是不投放。
    public var line: ActionLine? {
        ActionCopy.line(action: action, parameters: parameters, variant: variant, consolidatedAfter: consolidatedAfter)
    }

    /// 这条决定在 `language` 下的文字；没有一行为 nil。
    ///
    /// 旧事件怎么显示（裁定 R-P5-A4）：库标签等于当前的 `ActionEngine.libraryTag` → 按（动作、措辞序号、参数、语言）重新渲染——
    /// 现有的 1.0.0 事件都是 `actions-v1`，中文模板一字未改，中文重渲染与当时存的字逐字相同，英文照样出得来；库标签对不上
    ///（将来换了动作库，旧的序号与模板不再对应）→ 显示存的旧文字（`legacyText`，不翻译），没有就 nil。
    /// 1.2.0（`actions-v2`）起：`actions-v1` 的决定也重新渲染——它们（1.1.0）不存文字，旧库的 C 措辞留在 `ActionConstants.Copy.extraSleepV1`。
    public func text(_ language: CopyLanguage) -> String? {
        guard ActionEngine.renderableLibraryTags.contains(libraryTag) else { return legacyText }
        return line.map { ActionCopy.text($0, language: language, library: libraryTag) }
    }

    /// What the decision asks for, without its wording (`ActionLine.advice`); nil without a line, and for a library whose stored words
    /// are all that can be shown (`text(_:)`): its parameters are not today's.
    public var advice: DayAdvice? {
        guard ActionEngine.renderableLibraryTags.contains(libraryTag) else { return nil }
        return line?.advice
    }

    /// 决定时上不了屏（`maskedBySystemState == true`，裁定 R-A26）。
    public var isMasked: Bool {
        maskedBySystemState == true
    }

    /// 已投放：早窗或晚窗至少一个非空（时窗只在有文案时给），且决定时没被系统状态句占着。冷却与措辞轮换只数这些，采纳也只判这些
    ///（`AdoptionJudge.window`）。
    ///
    /// 上不了屏的决定（`isMasked`，裁定 R-A26）不算投放（R-A26 修订，2026-09-24）：它被下一次上得了屏的结算替代时，算的是替代的那条；
    /// 一直没被替代（整天都是临时结算）的就是从没显示过——不进冷却与措辞轮换、不判采纳（与 E 一样没有窗口）。只看决定自己的标志，
    /// 同一份事件表逐位同一结论。选择器给的决定恒不带这个标志，`ActionSelector.replay` 与选择器的输出不受影响。
    public var isIssued: Bool {
        !isMasked && (morning != nil || evening != nil)
    }

    /// 已投放时的冷却 / 轮换记录；没投放为 nil。
    public var issued: IssuedAction? {
        guard isIssued else { return nil }
        return IssuedAction(dayIndex: dayIndex, action: action, variant: variant, consolidatedAfter: consolidatedAfter)
    }

    /// 投放在字幕行上的内容种类：A–D 为 `.action`，E 巩固句为 `.consolidation`；没投放为 nil。
    public var subtitleKind: SubtitleKind? {
        guard isIssued else { return nil }
        return action == .hold ? .consolidation : .action
    }
}
