import Foundation

/// 今天的一行动作（语言中立；AppCore 从 `ActionEngine.DailyActionDecision` 映射——`Insights` 不依赖 ActionEngine）。句子由渲染层取。
public struct ActionLineFact: Sendable, Equatable, Codable {
    /// `ActionID.rawValue`（A–E）。
    public let actionKey: String
    /// 措辞序号。
    public let variant: Int
    /// 使动作成立的来源（`TriggerSource.rawValue`）；E 为 nil。
    public let sourceKey: String?
    /// 动作参数（A 的分钟、B 的当地钟面分钟、C 的分钟）；D、E 为 nil。
    public let parameter: Double?
    /// 依据是几个相似的日子（只在动作证据里记数，不写字幕；用户需求 P1-9）。
    public let basisDays: Int?

    public init(actionKey: String, variant: Int, sourceKey: String?, parameter: Double?, basisDays: Int?) {
        self.actionKey = actionKey
        self.variant = variant
        self.sourceKey = sourceKey
        self.parameter = parameter
        self.basisDays = basisDays
    }
}
