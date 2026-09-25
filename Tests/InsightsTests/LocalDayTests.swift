import Foundation
import Testing
import VitalsCore
@testable import Insights

/// 当地日的纯公历算术（计划第 4.1 节）。
@Suite("LocalDay：跨月、跨年、闰年")
struct LocalDayTests {

    @Test("LocalDay：跨月、跨年、闰年加减与间隔；日序号与公历互逆；比较按年月日")
    func arithmetic() {
        let leapDay = LocalDay(year: 2024, month: 2, day: 29)
        #expect(leapDay.adding(days: 1) == LocalDay(year: 2024, month: 3, day: 1))
        #expect(LocalDay(year: 2024, month: 3, day: 1).adding(days: -1) == leapDay)
        #expect(LocalDay(year: 2023, month: 2, day: 28).adding(days: 1) == LocalDay(year: 2023, month: 3, day: 1))
        #expect(LocalDay(year: 2025, month: 12, day: 31).adding(days: 1) == LocalDay(year: 2026, month: 1, day: 1))
        #expect(LocalDay(year: 2026, month: 1, day: 31).adding(days: 29) == LocalDay(year: 2026, month: 3, day: 1))
        #expect(LocalDay.days(from: LocalDay(year: 2024, month: 1, day: 1), to: LocalDay(year: 2025, month: 1, day: 1)) == 366)
        #expect(LocalDay.days(from: LocalDay(year: 2025, month: 1, day: 1), to: LocalDay(year: 2026, month: 1, day: 1)) == 365)
        #expect(LocalDay.days(from: LocalDay(year: 2026, month: 9, day: 25), to: LocalDay(year: 2026, month: 9, day: 1)) == -24)
        #expect(LocalDay(year: 1970, month: 1, day: 1).dayNumber == 0)
        #expect(LocalDay(year: 2000, month: 2, day: 29).adding(days: 365) == LocalDay(year: 2001, month: 2, day: 28))
        #expect(!LocalDay.isValid(year: 1900, month: 2, day: 29) && LocalDay.isValid(year: 2000, month: 2, day: 29))
        #expect(LocalDay(year: 2026, month: 9, day: 25) < LocalDay(year: 2026, month: 10, day: 1))
        #expect(LocalDay(year: 2025, month: 12, day: 31) < LocalDay(year: 2026, month: 1, day: 1))
        // 与确定性日历逐日对拍 4 年（含两个闰日）。
        let calendar = Calendar.deterministic(offset: 8 * 3_600)
        for dayNumber in 19_700..<(19_700 + 1_461) {
            let date = Date(timeIntervalSince1970: TimeInterval(dayNumber) * 86_400 - 8 * 3_600 + 3_600)
            let local = LocalDay(date: date, calendar: calendar)
            #expect(local.dayNumber == dayNumber && LocalDay(dayNumber: dayNumber) == local)
        }
    }
}
