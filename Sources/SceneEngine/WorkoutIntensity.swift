import Foundation

/// 最近一次运动的类别（规格 10.3 E 项；阶段 7 Task 26，裁定 R-P7-32、R-P7-F3）：决定运动后项 E 的起始幅度 E₀。
///
/// - `longOrHard`：时长 ≥ 60 分钟，或 zone 4–5 合计 ≥ 10 分钟 → E₀ 固定 +0.20（运动后 1–2 小时未回落，Stanley 2013）。
/// - `general`：其余锻炼，以及只被活动识别看到、时长与区间都不可知的运动 → E₀ 是个人参数 `e0General`（初值 0，可校准成负值 = 提神）。
///
/// `ForecastInputs.lastWorkoutIntensity` 为 nil（3.5.0 之前落的标签、没有运动）时按 `general`。
public enum WorkoutIntensity: String, Sendable, Codable, CaseIterable {
    case general
    case longOrHard

    /// 按时长与高强度秒数分类。`highIntensitySeconds` = zone 4–5 合计秒数；区间不可用时传 nil（只看时长）。
    /// 边界含等号：恰好 60 分钟、恰好 10 分钟算长 / 高强度。
    public static func classify(duration: TimeInterval, highIntensitySeconds: TimeInterval?) -> WorkoutIntensity {
        typealias Bounds = SceneConstants.Forecast.WorkoutClass
        if duration >= Bounds.longMinimumMinutes * 60 { return .longOrHard }
        if let high = highIntensitySeconds, high >= Bounds.hardZoneMinimumMinutes * 60 { return .longOrHard }
        return .general
    }

    /// zone 4–5 合计秒数（`WorkoutClass.hardZones`）；区间为空、含负数或非有限值、总和为 0 → nil（不可用，与动作引擎的 `usableZones` 同一口径）。
    public static func highIntensitySeconds(zoneDurations zones: [TimeInterval]) -> TimeInterval? {
        guard !zones.isEmpty, zones.allSatisfy({ $0.isFinite && $0 >= 0 }), zones.reduce(0, +) > 0 else { return nil }
        return SceneConstants.Forecast.WorkoutClass.hardZones.reduce(0) { zones.indices.contains($1) ? $0 + zones[$1] : $0 }
    }
}
