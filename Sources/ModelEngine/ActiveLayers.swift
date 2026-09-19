import Foundation

/// 冷启动门控的结果：当天哪些检测层运行。规格 7.5 / 第 14 节。
/// `Codable` 是因为它随 `DailyEngineOutput` 一起序列化（R-13-2）。
public struct ActiveLayers: Sendable, Equatable, Codable {
    /// 急性规则 R1/R2/R4：首个打分日起 ≥28 天（第 5 周起，只写组件；看 `daysSinceFirstScored`，R-1-10）。
    public let acuteRules: Bool
    /// 急性确认层 CUSUM：打分夜 ≥56（第 9 周起，可推送；看 `scoredNights`，R-1-10，规格 7.5「≥56 夜」原文）。
    public let acuteCUSUM: Bool
    /// 长期层：首个打分日起 ≥182 天（第 27 周起，进周报；看 `daysSinceFirstScored`，R-1-10）。
    public let longTerm: Bool
    /// 行为层：首个打分日起 ≥56 天（第 9 周起，不推送；看 `daysSinceFirstScored`，R-1-10）。
    public let behavior: Bool
    /// SWC 带：打分夜 ≥28（看 `scoredNights`，R-1-10；本任务裁定，覆盖契约「第 4 周起」与 R-1-4 的下标读法——
    /// SWC 带是基于真实夜数的基线统计量，与 `acuteCUSUM` 同源看夜数，不看日历天）。
    public let swcBand: Bool

    public init(acuteRules: Bool, acuteCUSUM: Bool, longTerm: Bool, behavior: Bool, swcBand: Bool) {
        self.acuteRules = acuteRules
        self.acuteCUSUM = acuteCUSUM
        self.longTerm = longTerm
        self.behavior = behavior
        self.swcBand = swcBand
    }
}
