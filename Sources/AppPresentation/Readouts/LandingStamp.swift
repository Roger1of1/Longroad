import Foundation
import Insights
import VitalsCore

/// 通知落点卡片页眉的日子（Field Notebook 样稿 focus-and-feeling p7–p8 的「Sun, Oct 5」；D-UI-10 第 15 条：不加送达时刻、
/// 不改 AppCore 的 `NotificationLanding`，只写日期能从通知 id 推出的部分）。纯函数。
///
/// - **周报** `weekly.<周序号>`：周序号是送达时刻所在的周（`NotificationCoordinator` 按送达时刻取 `WeekIndex`），周报固定在周日晚送出，
///   所以是那一周的星期日（`WeekIndexDate` 的星期一 + 6）。
/// - **急性** `acute.<周期号>`：只有 Apple 夜的周期号带日子（`aw-<yyyy-MM-dd>`，夜锚点日 = 入睡那晚，提醒在醒来后送出），写「那一夜」；
///   WHOOP 的周期号是不透明的 id，推不出日子，不写。
/// - 前缀由调用方给（`AppCoreConstants.Notification` 的两个前缀；这里不 import AppCore，例外 E10）。
public enum LandingStamp: Sendable, Equatable {
    /// 周报：送达那天（星期日）。
    case weekly(sunday: LocalDay)
    /// Apple 夜的急性提醒：那一夜的锚点日（入睡那晚）。
    case night(anchorDay: LocalDay)

    /// 卡片上写的那一天。
    public var day: LocalDay {
        switch self {
        case .weekly(let sunday): sunday
        case .night(let anchorDay): anchorDay
        }
    }

    /// 通知 id → 日子；推不出（WHOOP 的周期号、认不出的 id、坏的日期）为 nil。
    public static func make(notificationID: String, weeklyPrefix: String, acutePrefix: String) -> LandingStamp? {
        if !weeklyPrefix.isEmpty, notificationID.hasPrefix(weeklyPrefix) {
            let digits = notificationID.dropFirst(weeklyPrefix.count)
            // 至多 5 位（约 1900 年的周数）：再长的不是真 id，也免得 `7 × 周序号` 溢出。
            guard isPlainNumber(digits), digits.count <= 5, let index = Int(digits) else { return nil }
            return .weekly(sunday: WeekIndexDate.monday(ofWeek: index).adding(days: 6))
        }
        if !acutePrefix.isEmpty, notificationID.hasPrefix(acutePrefix) {
            let cycleID = notificationID.dropFirst(acutePrefix.count)
            let applePrefix = AppleNightRecord.cycleIDPrefix
            guard cycleID.hasPrefix(applePrefix), let day = parseDay(cycleID.dropFirst(applePrefix.count)) else { return nil }
            return .night(anchorDay: day)
        }
        return nil
    }

    /// 这一天在 `timeZone` 里的零点（公历；显示时交给日期格式，按本人的日历与语言写出来）。算不出为 nil。
    public func startOfDay(in timeZone: TimeZone) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let day = self.day
        return calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day))
    }

    /// `yyyy-MM-dd`（夜锚点日的写法，`SleepSessionBuilder.anchorDay`）→ 当地日；格式不对或日子不存在为 nil。
    static func parseDay(_ text: Substring) -> LocalDay? {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              parts.allSatisfy(isPlainNumber),
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              LocalDay.isValid(year: year, month: month, day: day) else { return nil }
        return LocalDay(year: year, month: month, day: day)
    }

    /// 非空、只有 ASCII 数字（`Int("+5")` 也认，这里不认）。
    static func isPlainNumber(_ text: Substring) -> Bool {
        !text.isEmpty && text.allSatisfy { $0.isASCII && $0.isNumber }
    }
}
