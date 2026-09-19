import Foundation

/// 冷启动门控。纯函数：输入两个计数，输出哪些层运行；输入连续缺失天数，输出重置级别。
/// 两个计数由调用方（Task 14 `EngineRunner`）维护：
/// - `scoredNights`：累计 `isScored` 夜数（`.coldStart` 重置后从 0 重数）。
/// - `daysSinceFirstScored`：`dayIndex − firstScoredDay`，首个打分日为 0；尚无打分日传 0（`.coldStart` 重置后同样归零）。
public enum ColdStartGate {
    private typealias Timeline = EngineParameters.ColdStart

    /// 规格 7.5 / 第 14 节，计数语义按 R-1-10 / R-13-2：SWC 带与 CUSUM 看夜数（它们是基线统计量，要真实样本）；
    /// 急性规则、行为层、长期层看日历天（它们是「第 N 周起」的时间线，`firstDayIndex(ofWeek:)` 换算）。
    /// SWC 的 28 夜取规格 5.5「前 28 天基线」同一个数，用 `SWC.establishmentWindowCycles`；本任务把它读成
    /// 夜数而不是 `firstDayIndex(ofWeek:)` 换出的行下标，是本任务裁定（R-13-2），覆盖契约「第 4 周起」的字面。
    public static func activeLayers(scoredNights: Int, daysSinceFirstScored: Int) -> ActiveLayers {
        ActiveLayers(
            acuteRules: daysSinceFirstScored >= Timeline.firstDayIndex(ofWeek: Timeline.acuteRulesStartWeek),
            acuteCUSUM: scoredNights >= Timeline.acuteCUSUMMinimumScoredNights,
            longTerm: daysSinceFirstScored >= Timeline.firstDayIndex(ofWeek: Timeline.longTermStartWeek),
            behavior: daysSinceFirstScored >= Timeline.firstDayIndex(ofWeek: Timeline.behaviorStartWeek),
            swcBand: scoredNights >= EngineParameters.SWC.establishmentWindowCycles
        )
    }

    /// 规格 5.7：连续缺失 >14 天重置检测器；>60 天重新冷启动。边界：14 → none，15 → detectors，60 → detectors，61 → coldStart。
    public static func resetKind(consecutiveMissingDays: Int) -> ResetKind {
        if consecutiveMissingDays > Timeline.coldStartResetMissingDays {
            return .coldStart
        }
        if consecutiveMissingDays > Timeline.detectorResetMissingDays {
            return .detectors
        }
        return .none
    }
}
