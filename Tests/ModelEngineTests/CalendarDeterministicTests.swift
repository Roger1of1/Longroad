import Foundation
import Testing
@testable import ModelEngine

@Suite("确定性日历")
struct CalendarDeterministicTests {

    /// 2026-03-15 00:30:00 UTC，星期日。选在 UTC 午夜附近，使东西半球的偏移落在不同日历日。
    private let sundayJustAfterMidnightUTC = Date(timeIntervalSince1970: 1_773_534_600)

    @Test("公历、en_US_POSIX、固定偏移时区，不取 Calendar.current")
    func identityLocaleAndZoneArePinned() {
        let calendar = Calendar.deterministic(offset: 28_800)
        #expect(calendar.identifier == .gregorian)
        #expect(calendar.locale?.identifier == "en_US_POSIX")
        #expect(calendar.timeZone.secondsFromGMT() == 28_800)
    }

    @Test("同一瞬间在东八区是周日 08:30，在西五区是周六 19:30")
    func offsetMovesTheCalendarDay() {
        let east = Calendar.deterministic(offset: 8 * 3600)
        let west = Calendar.deterministic(offset: -5 * 3600)
        let eastParts = east.dateComponents([.day, .hour, .minute, .weekday], from: sundayJustAfterMidnightUTC)
        let westParts = west.dateComponents([.day, .hour, .minute, .weekday], from: sundayJustAfterMidnightUTC)
        #expect(eastParts.day == 15)
        #expect(eastParts.hour == 8)
        #expect(eastParts.minute == 30)
        #expect(eastParts.weekday == 1)   // 周日
        #expect(westParts.day == 14)
        #expect(westParts.hour == 19)
        #expect(westParts.minute == 30)
        #expect(westParts.weekday == 7)   // 周六
    }

    @Test("周规则钉死为 ISO 8601：周一起，周日与前一个周一同周、与后一个周一不同周")
    func weekRulesAreISO8601() {
        let calendar = Calendar.deterministic(offset: 0)
        #expect(calendar.firstWeekday == 2)
        #expect(calendar.minimumDaysInFirstWeek == 4)
        let mondayBefore = Date(timeIntervalSince1970: 1_773_057_600)   // 2026-03-09 12:00 UTC
        let mondayAfter = Date(timeIntervalSince1970: 1_773_662_400)    // 2026-03-16 12:00 UTC
        let weekOfSunday = calendar.component(.weekOfYear, from: sundayJustAfterMidnightUTC)
        // 若周规则是周日起（en_US 默认），周日 15 号会和 16 号同周、和 9 号不同周，两条都反过来。
        #expect(weekOfSunday == calendar.component(.weekOfYear, from: mondayBefore))
        #expect(weekOfSunday != calendar.component(.weekOfYear, from: mondayAfter))
        #expect(weekOfSunday == 11)   // ISO 2026-W11
    }

    @Test("跨年：2027-01-01（周五）属于 ISO 2026 年第 53 周，yearForWeekOfYear 与 weekOfYear 一起给")
    func isoWeekYearAtYearBoundary() {
        // Task 13 的周序号 = yearForWeekOfYear × 100 + weekOfYear。2026-01-01 与 2026-12-31 都是周四，
        // 所以 2026 有 53 个 ISO 周，2027 年 1 月 1–3 日归 2026-W53。
        // 周日起（美国规则）下 2027-01-01 会是 2027 年第 1 周；minimumDaysInFirstWeek = 1 时亦然。
        let calendar = Calendar.deterministic(offset: 0)
        let newYear = Date(timeIntervalSince1970: 1_798_804_800)   // 2027-01-01 12:00 UTC
        let parts = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear, .year], from: newYear)
        #expect(parts.year == 2027)
        #expect(parts.yearForWeekOfYear == 2026)
        #expect(parts.weekOfYear == 53)
    }

    @Test("半小时偏移（如 UTC+5:30）原样保留")
    func halfHourOffsetIsPreserved() {
        let calendar = Calendar.deterministic(offset: 19_800)
        #expect(calendar.timeZone.secondsFromGMT() == 19_800)
        let parts = calendar.dateComponents([.hour, .minute], from: sundayJustAfterMidnightUTC)
        #expect(parts.hour == 6)
        #expect(parts.minute == 0)
    }

    @Test("超出 ±18 小时、非有限或超出 Int 值域的偏移回退到 GMT 而不是崩溃")
    func outOfRangeOffsetFallsBackToGMT() {
        #expect(Calendar.deterministic(offset: 100_000).timeZone.secondsFromGMT() == 0)
        #expect(Calendar.deterministic(offset: -100_000).timeZone.secondsFromGMT() == 0)
        #expect(Calendar.deterministic(offset: .nan).timeZone.secondsFromGMT() == 0)
        #expect(Calendar.deterministic(offset: .infinity).timeZone.secondsFromGMT() == 0)
        // 1e300 是有限数但超出 Int 值域：若实现直接 Int(offset) 会在这里崩溃，而不是返回 GMT。
        #expect(Calendar.deterministic(offset: 1e300).timeZone.secondsFromGMT() == 0)
        // 恰好 ±18 小时仍合法。
        #expect(Calendar.deterministic(offset: 64_800).timeZone.secondsFromGMT() == 64_800)
        #expect(Calendar.deterministic(offset: -64_800).timeZone.secondsFromGMT() == -64_800)
    }

    @Test("同一偏移两次构造相等，不同偏移不相等")
    func equalityFollowsOffset() {
        #expect(Calendar.deterministic(offset: 3600) == Calendar.deterministic(offset: 3600))
        #expect(Calendar.deterministic(offset: 3600) != Calendar.deterministic(offset: 0))
    }
}
