import Foundation

/// WHOOP recovery 尚未打分时的重试节奏。
///
/// 第三方运营经验是"通常几分钟内打分"，但社区也有卡数小时的长尾报告，
/// 官方没有任何分钟级 SLA。因此用分段退避而非固定间隔。
/// 这些是实证前的默认值，上线后用自身 2 周轮询数据（第 18 节）校准。
public enum RetrySchedule {
    /// 前 60 分钟密集重试。
    public static let earlyWindow: TimeInterval = 60 * 60
    public static let earlyInterval: TimeInterval = 5 * 60
    /// 60 到 240 分钟中等频率。
    public static let midWindow: TimeInterval = 240 * 60
    public static let midInterval: TimeInterval = 15 * 60
    /// 之后每小时一次。
    public static let lateInterval: TimeInterval = 60 * 60
    /// 当地时间的截止小时。之后转临时结算。
    public static let cutoffHour = 14

    /// 下一次尝试的时刻。返回 nil 有两种成因，调用方要分清：
    ///
    /// 1. 已过当日截止（`now >= cutoff`）。
    /// 2. **尚未过截止，但按当前档位排定的下一次会越过截止线** —— 例如 13:30 查询时
    ///    已进入 60 分钟档，下一次落在 14:30，超过 14:00 的截止。
    ///
    /// 第 2 种是离散间隔叠加硬截止线的必然产物，数学上无法避免：截止前的
    /// 最后一个间隔宽度内总会出现这样的缓冲区。调用方此时应当被动等待下一次
    /// 触发（前台、解锁、后台刷新）重新进入结算，而不是当成「已过截止」处理。
    public static func nextAttempt(sleepEnd: Date, now: Date, calendar: Calendar) -> Date? {
        guard let cutoff = cutoff(sleepEnd: sleepEnd, calendar: calendar) else { return nil }
        guard now < cutoff else { return nil }

        let elapsed = now.timeIntervalSince(sleepEnd)
        let interval: TimeInterval = if elapsed < earlyWindow {
            earlyInterval
        } else if elapsed < midWindow {
            midInterval
        } else {
            lateInterval
        }

        let next = now.addingTimeInterval(interval)
        return next <= cutoff ? next : nil
    }

    /// 是否已过当日截止，应转临时结算。
    public static func hasPassedCutoff(sleepEnd: Date, now: Date, calendar: Calendar) -> Bool {
        guard let cutoff = cutoff(sleepEnd: sleepEnd, calendar: calendar) else { return true }
        return now >= cutoff
    }

    /// 截止时刻 = 睡眠结束那天的当地 14:00。睡眠结束本身就晚于它时立即截止。
    private static func cutoff(sleepEnd: Date, calendar: Calendar) -> Date? {
        guard let sameDayCutoff = calendar.date(
            bySettingHour: cutoffHour, minute: 0, second: 0, of: sleepEnd
        ) else { return nil }
        return sameDayCutoff > sleepEnd ? sameDayCutoff : sleepEnd
    }
}
