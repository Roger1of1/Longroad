import Foundation
import Testing
import VitalsCore
@testable import AppPresentation

/// 打卡页「身体不适」那一行的结束日（Field Notebook 第 3 步）：进行中的标签含开始那天共 14 天，与 `UserStateTag.effectiveLastDay` 的上限同一个算法；
/// 填了结束日的取结束日。纯函数，云端探测包也跑。
@Suite("打卡：身体不适的结束日 UnwellMarkSpan")
struct UnwellMarkSpanTests {

    private static func calendar() throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 8 * 3_600))
        return calendar
    }

    private static func day(_ year: Int, _ month: Int, _ day: Int, in calendar: Calendar) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }

    private static func tag(first: Date, last: Date?) -> UserStateTag {
        UserStateTag(id: "unwell.1", kind: .feelingUnwell, firstDay: first, lastDay: last, createdAt: first, source: .userTag)
    }

    @Test("进行中：开始那天起第 14 天（10 月 9 日 → 10 月 22 日），跨月照算")
    func openTagEndsAfterFourteenDays() throws {
        let calendar = try Self.calendar()
        let first = try Self.day(2026, 10, 9, in: calendar)
        #expect(UnwellMarkSpan.endsBy(Self.tag(first: first, last: nil), calendar: calendar) == (try Self.day(2026, 10, 22, in: calendar)))
        let late = try Self.day(2026, 10, 25, in: calendar)
        #expect(UnwellMarkSpan.endsBy(Self.tag(first: late, last: nil), calendar: calendar) == (try Self.day(2026, 11, 7, in: calendar)))
        #expect(UserStateTag.maximumOpenDays == 14)
    }

    @Test("填了结束日：取结束日，早于开始按开始")
    func closedTagUsesLastDay() throws {
        let calendar = try Self.calendar()
        let first = try Self.day(2026, 10, 9, in: calendar)
        let last = try Self.day(2026, 10, 11, in: calendar)
        #expect(UnwellMarkSpan.endsBy(Self.tag(first: first, last: last), calendar: calendar) == last)
        let early = try Self.day(2026, 10, 1, in: calendar)
        #expect(UnwellMarkSpan.endsBy(Self.tag(first: first, last: early), calendar: calendar) == first)
    }
}
