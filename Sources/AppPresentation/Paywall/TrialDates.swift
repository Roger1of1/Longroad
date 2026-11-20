import Foundation

/// 免费试用的日子（设置「Longroad Unlock」一节的「day 6 of 14」与刻痕、付费墙页眉的「free trial · ends Oct 18」；调研地图
/// map-ports-coverage 第 7 节、计划第 4 节的 `TrialDates`）。纯函数，只 import Foundation（例外 E10 的做法：AppPresentation 只在 Mac 上编，
/// 这个文件另在云端的探测包里编、跑测试）。
///
/// - The trial is the yearly plan's first period (`EntitlementSubscription` with `isTrial`, 20 November 2026): its start and end
///   (exclusive) come from the transaction (`init(start:end:)`); `init(end:length:)` takes the end and a length instead. 这里不读
///   AppCore。
/// - 第几天按当地的日历日数：开始那一天是第 1 天（样稿：10 月 4 日开始，10 月 9 日是 14 天里的第 6 天）。夏令时切换那天照样算一天。
/// - 钳在 1…总天数：时钟拨乱、或结束时刻已过而权益还没转成「已结束」的那几秒，不出第 0 天或第 15 天。
public struct TrialDates: Sendable, Equatable {
    /// 试用开始的时刻（结束 − 长度）。
    public let start: Date
    /// 试用结束的时刻（不含；权益的 `until`）。
    public let end: Date
    /// 试用一共几天（长度按天四舍五入，至少 1）。
    public let lengthDays: Int

    /// `end`：权益给出的结束时刻；`length`：试用长度（秒）。
    public init(end: Date, length: TimeInterval) {
        self.end = end
        start = end.addingTimeInterval(-length)
        lengthDays = max(1, Int((length / 86_400).rounded()))
    }

    /// The trial period's `start` (the transaction's purchase date) and `end` (exclusive, its expiration date).
    public init(start: Date, end: Date) {
        self.init(end: end, length: end.timeIntervalSince(start))
    }


    /// `now` 是试用的第几天（1…`lengthDays`，按 `calendar` 的当地日历日）。
    public func day(at now: Date, calendar: Calendar) -> Int {
        let first: Date = calendar.startOfDay(for: start)
        let today: Date = calendar.startOfDay(for: now)
        let elapsed: Int = calendar.dateComponents([.day], from: first, to: today).day ?? 0
        return min(max(elapsed + 1, 1), lengthDays)
    }
}
