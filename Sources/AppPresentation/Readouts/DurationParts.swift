import Foundation

/// 一段时长拆成时、分（首页天气「4 h 10 m」、各页句子里的「7h 20m」：`CatalogLine.duration`）。纯函数：四舍五入到整分钟再拆，
/// 所以 7.333… 小时是 7 时 20 分、59 分 40 秒是 1 时 0 分。负数与非有限为 nil（调用方写「—」）。
public struct DurationParts: Sendable, Hashable {
    public let hours: Int
    public let minutes: Int

    public init(hours: Int, minutes: Int) {
        self.hours = hours
        self.minutes = minutes
    }

    public static func make(seconds: TimeInterval) -> DurationParts? {
        guard seconds.isFinite, seconds >= 0 else { return nil }
        let total = Int((seconds / 60).rounded())
        return DurationParts(hours: total / 60, minutes: total % 60)
    }

    /// 到一个还没到的时刻还有多久（天气「4 h 10 m」的倒数）：同 `make(seconds:)`，但不足一分钟按一分钟——那一刻还没到
    ///（画面正好在那一刻才换），四舍五入写「0 m」就说早了。负数与非有限为 nil。
    public static func make(countdown seconds: TimeInterval) -> DurationParts? {
        guard seconds.isFinite, seconds >= 0 else { return nil }
        return make(seconds: max(seconds, 60))
    }

    public static func make(hours: Double) -> DurationParts? {
        guard hours.isFinite else { return nil }
        return make(seconds: hours * 3_600)
    }
}
