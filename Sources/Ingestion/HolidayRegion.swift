import Foundation
import ModelEngine
import os
import VitalsCore

/// 假日表用哪个区域（阶段 4 Task 3；规格 5.1 / 5.2）。
///
/// 与寿命表**同一条解析链**（`LifeTableRegion.resolve`，阶段 3 Task 11 裁定）：设置页显式选择 > 设备「地区」（`Locale.region`，
/// 不是语言：`zh_US` → US）> WORLD；可用集合 = `HolidayCalendar.bundledRegions`（CN / GB / JP / US）加 WORLD。区域是**居住地**：
/// 旅行不换表（旅行已有 TRAVEL）。WORLD、或内置表里没有的区域 → `.weekdayOnly`（只判星期，与 ModelEngine 2.3.0 逐位相同）。
public enum HolidayRegion {

    /// 「表更新是发布任务」的提前量：夜锚点日到了某年这一天及以后、表仍不覆盖次年 → 落 `holiday.yearNotCovered`（reason = 次年）。
    /// 阶段 4 计划 Task 3「当年 12 月 1 日后仍不覆盖次年即落 degraded」（2026-09-24）。依据：CN 次年安排在 10–11 月发布
    ///（2024 年的 2023-10-25、2025 年的 2024-11-12、2026 年的 2025-11-04），留一个月给发版。
    public static let renewalReminderMonth = 12
    /// 同上，当月第几日。
    public static let renewalReminderDay = 1

    private static let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "holiday")

    /// 解析出的区域一定是 `HolidayCalendar.bundledRegions` 之一，或 WORLD。
    /// 可用集合里带上 WORLD：设置页显式选了 WORLD（寿命表用世界表）时假日表也只判星期，不越过设置去用设备地区——
    /// 与寿命表逐输入同一个结果（`HolidayRegionTests`）。
    public static func resolve(settings: ProfileSettings, locale: Locale) -> String {
        LifeTableRegion.resolve(
            settings: settings, locale: locale,
            available: HolidayCalendar.bundledRegions + [HolidayCalendar.weekdayOnlyRegion]
        )
    }

    /// 解析区域并取内置表；WORLD、解不出或资源坏 → `.weekdayOnly`（资源坏只记日志：只判星期正是 2.3.0 的行为）。
    public static func calendar(settings: ProfileSettings, locale: Locale) -> HolidayCalendar {
        let region = resolve(settings: settings, locale: locale)
        guard region != HolidayCalendar.weekdayOnlyRegion else { return .weekdayOnly }
        do {
            return try HolidayCalendar.bundled(region: region)
        } catch {
            logger.error("假日表 \(region, privacy: .public) 读取失败，按只判星期处理：\(String(describing: error), privacy: .public)")
            return .weekdayOnly
        }
    }

    /// 这些行里假日表不负责的 (区域, 年)：`SettlementDegradation.holidayYearNotCovered` 的 reason（`"<区域>:<年>"`），按年升序、
    /// 每个一条，附第一次碰到它的那一行的周期号。每行至多给一个年份：
    /// - 行的夜锚点日 D（`FeatureRow.nightAnchorDate`，行自己时区的 `Calendar.deterministic`）的年份 Y 表不负责（`covers(year:)`）→ Y；
    /// - 否则 D 在 Y 年 `renewalReminderMonth` 月 `renewalReminderDay` 日及以后、而 Y + 1 表不负责 → Y + 1（提前提醒发版）。
    ///   Y 本身已不在表内时不再另提 Y + 1：表已过期，那一条已经在了；跨进 Y + 1 的夜自然给 Y + 1。
    /// 每行一个年份、行按时间排，于是逐日推进时 reason 单调不减——`EngineService` 靠「最近一条」去重就够了（见那里的回退）。
    /// `holidays.region` 是 WORLD（`.weekdayOnly`）时恒为空：没有表就没有「表外」。规则日历（阶段 5 起的 US，裁定 R-P5-C1）对
    /// `firstYear` 起的每一年负责，实际行上恒为空——不再需要逐年发版。
    public static func uncoveredYears(
        rows: [FeatureRow], holidays: HolidayCalendar
    ) -> [(cycleID: CycleID, reason: String)] {
        guard holidays.region != HolidayCalendar.weekdayOnlyRegion else { return [] }
        var firstRow: [Int: CycleID] = [:]
        var calendars = DeterministicCalendarCache()
        for row in rows {
            let calendar = calendars.calendar(offset: row.timezoneOffset)
            let anchor = calendar.dateComponents([.year, .month, .day], from: row.nightAnchorDate(calendar: calendar))
            guard let year = anchor.year, let month = anchor.month, let day = anchor.day else { continue }
            let uncovered: Int
            if !holidays.covers(year: year) {
                uncovered = year
            } else if (month, day) >= (renewalReminderMonth, renewalReminderDay), !holidays.covers(year: year + 1) {
                uncovered = year + 1
            } else {
                continue
            }
            if firstRow[uncovered] == nil { firstRow[uncovered] = row.cycleID }
        }
        return firstRow.keys.sorted().compactMap { year in
            firstRow[year].map { (cycleID: $0, reason: "\(holidays.region):\(year)") }
        }
    }
}
