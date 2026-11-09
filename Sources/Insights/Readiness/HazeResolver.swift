import Foundation

/// haze 与规格 10.6 线稿态表的一一映射（计划 Task 3「haze 映射」）：
///
/// | 情况 | 原因 | haze | 线稿态（`SceneComposer`） |
/// |---|---|---|---|
/// | 临时结算（PENDING） | awaitingScore | 全 | 坡面虚线 |
/// | UNSCORABLE | unscorable | 全 | 坡面虚线 |
/// | TRAVEL | travelNotAssessed | 全 | 坡面虚线 |
/// | 7 日窗太薄 / 带未建立（状态档缺失） | weekWindowThin / bandNotEstablished | 全 | 坡面虚线 |
/// | 睡眠记录缺失 | noSleepRecord | 全 | 坡面虚线 + 天空空白 |
/// | 快照过期（按未 SCORED + 无睡眠记录画） | stale | 全 | 坡面虚线 + 天空空白 |
/// | 昨日手表佩戴不足 | watchWearLow | 部分 | — (details only, SceneEngine 3.10.0) |
/// | HealthKit 读不到 | appleDataUnavailable | 部分 | — (details only; without steps the figure stands at the start) |
/// | 基准年龄校准中 | bodyAgeCalibrating | 部分 | 体型锁 |
///
/// Since SceneEngine 3.10.0 (9 November 2026, Roger's decision) the figure is sketched (`figureSketch`) only when the picture has
/// none of today's data: no sleep record, no score and no step sample today. That is not a haze reason of its own; the scene's
/// side of the mapping reads the steps as well (`InsightsHazeParityTests.sketch(for:stepsToday:)`).
///
/// 多个原因并存时取最重（全压过部分），原因全列（按 `HazeReason.allCases` 顺序）。HealthKit 读不到时不再另列佩戴不足（同一个现象）；
/// 带未建立时不再另列 7 日窗太薄。纯函数。
public enum HazeResolver {

    public static func haze(from facts: HazeFacts) -> Haze {
        let reasons = reasons(from: facts)
        if reasons.contains(where: \.isFull) { return .full(reasons) }
        return reasons.isEmpty ? .clear : .partial(reasons)
    }

    /// 全部成立的原因，按 `HazeReason.allCases` 顺序。
    public static func reasons(from facts: HazeFacts) -> [HazeReason] {
        var present: Set<HazeReason> = []
        if facts.isProvisional {
            present.insert(.awaitingScore)
        } else if !facts.isScored {
            present.insert(.unscorable)
        }
        if !facts.hasSleepRecord { present.insert(.noSleepRecord) }
        if facts.isTravel { present.insert(.travelNotAssessed) }
        if !facts.bandEstablished {
            present.insert(.bandNotEstablished)
        } else if !facts.weekWindowEvaluable {
            present.insert(.weekWindowThin)
        }
        if !facts.appleDataAvailable {
            present.insert(.appleDataUnavailable)
        } else if !facts.watchWornYesterday {
            present.insert(.watchWearLow)
        }
        if facts.isAgeCalibrating { present.insert(.bodyAgeCalibrating) }
        if facts.isStale { present.insert(.stale) }
        return HazeReason.allCases.filter(present.contains)
    }
}
