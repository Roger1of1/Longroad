import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

@Suite("周序号（周更节拍）")
struct WeekIndexTests {

    private let calendar = Calendar.deterministic(offset: 0)

    private func date(_ iso: String) throws -> Date {
        try #require(ISO8601DateFormatter().date(from: iso))
    }

    @Test("纪元 2020-01-06（周一）为第 0 周；周日 23:59 仍是同一周，下一个周一 00:00 换周")
    func mondayBoundary() throws {
        #expect(WeekIndex.index(of: try date("2020-01-06T00:00:00Z"), calendar: calendar) == 0)
        #expect(WeekIndex.index(of: try date("2020-01-12T23:59:59Z"), calendar: calendar) == 0)
        #expect(WeekIndex.index(of: try date("2020-01-13T00:00:00Z"), calendar: calendar) == 1)
        // 纪元前一天（周日）是第 −1 周，不是 0。
        #expect(WeekIndex.index(of: try date("2020-01-05T12:00:00Z"), calendar: calendar) == -1)
    }

    @Test("跨年连续：2025-12-29（周一）与 2026-01-04（周日）同一周，2026-01-05 加一")
    func continuousAcrossYears() throws {
        let lastMonday = WeekIndex.index(of: try date("2025-12-29T00:00:00Z"), calendar: calendar)
        #expect(WeekIndex.index(of: try date("2026-01-04T23:00:00Z"), calendar: calendar) == lastMonday)
        #expect(WeekIndex.index(of: try date("2026-01-05T00:00:00Z"), calendar: calendar) == lastMonday + 1)
        // 2020-01-06 → 2025-12-29 恰好 312 周。
        #expect(lastMonday == 312)
    }

    @Test("按传入日历的时区取当地日：UTC+8 的周一 00:30 在 UTC 还是周日")
    func usesCalendarTimeZone() throws {
        let instant = try date("2026-09-13T16:30:00Z")   // 北京时间 2026-09-14（周一）00:30
        let beijing = Calendar.deterministic(offset: 8 * 3600)
        #expect(WeekIndex.index(of: instant, calendar: beijing) == WeekIndex.index(of: instant, calendar: calendar) + 1)
    }

    @Test("向下取整的整除对负数正确")
    func floorDivision() {
        #expect(WeekIndex.floorDivide(-1, by: 7) == -1)
        #expect(WeekIndex.floorDivide(-7, by: 7) == -1)
        #expect(WeekIndex.floorDivide(-8, by: 7) == -2)
        #expect(WeekIndex.floorDivide(6, by: 7) == 0)
        #expect(WeekIndex.floorDivide(7, by: 7) == 1)
    }
}
