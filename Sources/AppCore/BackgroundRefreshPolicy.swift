import Foundation
import VitalsCore

/// BGAppRefreshTask 的 `earliestBeginDate`（规格 11.4 触发 4、15「BGAppRefresh」；承接清单第一节第 8 条）：
/// 近 14 天主睡眠结束时刻的当地钟点中位数 + 20 分钟，在 `now` 之后的下一次；没有历史 → `now + 8 h`。纯函数。
public enum BackgroundRefreshPolicy {

    /// - `mainSleepEnds`：近 `AppCoreConstants.Background.medianWindowDays` 天的主睡眠 `end`（调用方按窗口过滤；更早的在这里也会被裁掉）。
    public static func earliestBeginDate(mainSleepEnds: [Date], now: Date, calendar: Calendar) -> Date {
        let windowStart = now.addingTimeInterval(-Double(AppCoreConstants.Background.medianWindowDays) * 86_400)
        let secondsOfDay = mainSleepEnds
            .filter { $0 >= windowStart && $0 <= now }
            .map { $0.timeIntervalSince(calendar.startOfDay(for: $0)) }
        guard let median = DeterministicStats.median(secondsOfDay) else {
            return now.addingTimeInterval(AppCoreConstants.Background.fallbackLeadTime)
        }
        let target = median + AppCoreConstants.Background.earliestBeginLeadTime
        let today = calendar.startOfDay(for: now).addingTimeInterval(target)
        if today > now { return today }
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? calendar.startOfDay(for: now).addingTimeInterval(86_400)
        return tomorrow.addingTimeInterval(target)
    }
}
