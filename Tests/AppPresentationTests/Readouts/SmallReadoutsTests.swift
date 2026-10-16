import Foundation
import Insights
import Testing
@testable import AppPresentation

/// 几个小的版式与日子算术：置信刻痕（D-UI-10 第 5 条）、小刻度值域、昨晚在床时段、周序号的星期一、今天一行的小标。
@Suite("Readouts：置信刻痕、小刻度、在床时段、周一、今天一行小标")
struct SmallReadoutsTests {

    @Test("置信刻痕：高 3、中 2、低 1、没有不画；早期估计一道")
    func confidenceTally() {
        #expect(ConfidenceTally.marks(.high) == 3)
        #expect(ConfidenceTally.marks(.medium) == 2)
        #expect(ConfidenceTally.marks(.low) == 1)
        #expect(ConfidenceTally.marks(nil) == nil)
        #expect(ConfidenceTally.earlyEstimate == 1 && ConfidenceTally.maximum == 3)
    }

    @Test("小刻度：带两端各外扩半个带宽（41–55 → 34–62，批准稿的刻度）；读数点与参照在外时框进来、留四分之一带宽")
    func microMarkContainsValueAndBand() throws {
        #expect(MicroMarkDomain.range(band: 41...55, value: 46) == 34...62)
        let low = try #require(MicroMarkDomain.range(band: 41...55, value: 30))
        #expect(low.lowerBound == 30 - 3.5 && low.upperBound == 62)
        let withReference = try #require(MicroMarkDomain.range(band: 35...39, value: 37, reference: 42))
        #expect(withReference.lowerBound == 33 && withReference.upperBound == 43)
        #expect(MicroMarkDomain.range(band: nil, value: 50) == 49.5...50.5, "只有一个点：按最窄宽度撑开")
        #expect(MicroMarkDomain.range(band: 40...40, value: 40, minimumSpan: 4) == 38...42)
        #expect(MicroMarkDomain.range(band: nil, value: nil) == nil)
        #expect(MicroMarkDomain.range(band: nil, value: 37, reference: 40) == 37...40)
    }

    @Test("在床时段：入睡钟点在正午之前算锚点日次日（凌晨入睡、夜班上午入睡），正午及之后在锚点日；终点 = 起点 + 在床时长")
    func sleepWindowCrossesMidnight() throws {
        let anchor = LocalDay(year: 2026, month: 10, day: 8)
        let offset: TimeInterval = -14_400
        let midnight: TimeInterval = TimeInterval(anchor.dayNumber) * 86_400 - offset
        let eveningMinute: Double = 1_390
        let eveningHours: Double = 7 + 1.0 / 3
        let evening = try #require(SleepWindow.make(
            bedtimeMinute: eveningMinute, inBedHours: eveningHours, nightAnchorDay: anchor, timezoneOffset: offset
        ))
        let eveningStart: TimeInterval = midnight + eveningMinute * 60
        let morningEnd: TimeInterval = midnight + 86_400 + 390 * 60
        #expect(evening.lowerBound == Date(timeIntervalSince1970: eveningStart))
        #expect(abs(evening.upperBound.timeIntervalSince1970 - morningEnd) < 1e-6, "23:10 起 7 小时 20 分 → 次日 06:30")
        let lateMinute: Double = 80
        let afterMidnight = try #require(SleepWindow.make(
            bedtimeMinute: lateMinute, inBedHours: 6, nightAnchorDay: anchor, timezoneOffset: offset
        ))
        let lateStart: TimeInterval = midnight + 86_400 + lateMinute * 60
        #expect(afterMidnight.lowerBound == Date(timeIntervalSince1970: lateStart))
        let noonMinute: Double = 780
        let afternoon = try #require(SleepWindow.make(
            bedtimeMinute: noonMinute, inBedHours: 6, nightAnchorDay: anchor, timezoneOffset: offset
        ))
        let noonStart: TimeInterval = midnight + noonMinute * 60
        #expect(afternoon.lowerBound == Date(timeIntervalSince1970: noonStart))
    }

    @Test("在床时段：入睡钟点或在床时长缺失、非有限、负 → nil")
    func sleepWindowNilWithoutBedtime() {
        let anchor = LocalDay(year: 2026, month: 10, day: 8)
        #expect(SleepWindow.make(bedtimeMinute: nil, inBedHours: 7, nightAnchorDay: anchor, timezoneOffset: 0) == nil)
        #expect(SleepWindow.make(bedtimeMinute: 1_380, inBedHours: nil, nightAnchorDay: anchor, timezoneOffset: 0) == nil)
        #expect(SleepWindow.make(bedtimeMinute: .nan, inBedHours: 7, nightAnchorDay: anchor, timezoneOffset: 0) == nil)
        #expect(SleepWindow.make(bedtimeMinute: 1_380, inBedHours: -1, nightAnchorDay: anchor, timezoneOffset: 0) == nil)
    }

    @Test("周序号 → 星期一：第 0 周是 2020-01-06（星期一）；每周 7 天；负数向前；日历下是那天 00:00")
    func weekIndexMonday() throws {
        #expect(WeekIndexDate.monday(ofWeek: 0) == LocalDay(year: 2020, month: 1, day: 6))
        #expect(WeekIndexDate.monday(ofWeek: 1) == LocalDay(year: 2020, month: 1, day: 13))
        #expect(WeekIndexDate.monday(ofWeek: -1) == LocalDay(year: 2019, month: 12, day: 30))
        #expect(WeekIndexDate.monday(ofWeek: 352) == LocalDay(year: 2026, month: 10, day: 5))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        let start = try #require(WeekIndexDate.mondayStart(ofWeek: 0, calendar: calendar))
        #expect(start == Date(timeIntervalSince1970: TimeInterval(LocalDay(year: 2020, month: 1, day: 6).dayNumber) * 86_400))
        #expect(calendar.component(.weekday, from: start) == 2, "星期一")
    }

    @Test("周序号 → 星期一 00:00 按公历建、只取日历的时区：手机设成和历、佛历时还是同一个星期一（不落到别的世纪、别的星期几）")
    func weekIndexMondayIgnoresNonGregorianCalendars() throws {
        let zone = try #require(TimeZone(secondsFromGMT: 8 * 3_600))
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = zone
        let expected = try #require(WeekIndexDate.mondayStart(ofWeek: 352, calendar: gregorian))
        #expect(expected == Date(timeIntervalSince1970: TimeInterval(LocalDay(year: 2026, month: 10, day: 5).dayNumber) * 86_400 - 8 * 3_600))
        for identifier in [Calendar.Identifier.japanese, .buddhist] {
            var calendar = Calendar(identifier: identifier)
            calendar.timeZone = zone
            let monday = try #require(WeekIndexDate.mondayStart(ofWeek: 352, calendar: calendar))
            #expect(monday == expected, "\(identifier)")
            #expect(calendar.component(.weekday, from: monday) == 2, "\(identifier)")
        }
    }

    @Test("今天一行小标：动作行与空行 today；系统状态句与各种状态 now；锁定与未判定没有这一行")
    func todayLineLabel() {
        #expect(TodayLineLabel.kind(.subtitle(isSystemState: false)) == .today)
        #expect(TodayLineLabel.kind(.empty) == .today)
        #expect(TodayLineLabel.kind(.subtitle(isSystemState: true)) == .now)
        #expect(TodayLineLabel.kind(.status) == .now)
        #expect(TodayLineLabel.kind(.hidden) == nil)
    }
}
