import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

@Suite("组合根的档案构造：整年量化与缺省不冒充")
struct UserProfileBuilderTests {

    private let utc = Calendar.deterministic(offset: 0)
    private let eastEight = Calendar.deterministic(offset: 8 * 3600)
    private let birthday = DateComponents(year: 1990, month: 6, day: 15)

    /// `calendar` 时区下的当地日期 → 该日 12:00 的时刻。
    private func noon(_ year: Int, _ month: Int, _ day: Int, in calendar: Calendar) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
    }

    @Test("整年量化在生日前一天与当天分别得到 N−1 与 N")
    func floorsAndTurnsOnBirthday() throws {
        let dayBefore = try noon(2026, 6, 14, in: utc)
        let onBirthday = try noon(2026, 6, 15, in: utc)
        #expect(UserProfileBuilder.ageYears(dateOfBirth: birthday, on: dayBefore, calendar: utc) == 35)
        #expect(UserProfileBuilder.ageYears(dateOfBirth: birthday, on: onBirthday, calendar: utc) == 36)
    }

    @Test("整年量化按日历时区取当地日")
    func usesCalendarTimeZoneForLocalDay() throws {
        // 2026-06-14T20:00Z：UTC 仍是 14 日（生日前一天），东八区已是 15 日 04:00（生日当天）。
        let instant = try #require(utc.date(from: DateComponents(year: 2026, month: 6, day: 14, hour: 20)))
        #expect(UserProfileBuilder.ageYears(dateOfBirth: birthday, on: instant, calendar: utc) == 35)
        #expect(UserProfileBuilder.ageYears(dateOfBirth: birthday, on: instant, calendar: eastEight) == 36)
    }

    @Test("缺年份的生日返回 nil")
    func missingYearIsNil() throws {
        let monthDayOnly = DateComponents(month: 6, day: 15)
        let date = try noon(2026, 6, 15, in: utc)
        #expect(UserProfileBuilder.ageYears(dateOfBirth: monthDayOnly, on: date, calendar: utc) == nil)
    }

    @Test("生日在未来返回 nil，不产生负年龄")
    func futureBirthdayIsNil() throws {
        let date = try noon(1989, 1, 1, in: utc)
        #expect(UserProfileBuilder.ageYears(dateOfBirth: birthday, on: date, calendar: utc) == nil)
    }

    @Test("档案缺性别或生日时返回 nil")
    func missingSexOrBirthdayIsNil() throws {
        let date = try noon(2026, 6, 15, in: utc)
        let settings = ProfileSettings()
        #expect(
            UserProfileBuilder.profile(
                sex: nil, dateOfBirth: birthday, settings: settings,
                menstrualCycleLengthDays: nil, on: date, calendar: utc
            ) == nil
        )
        #expect(
            UserProfileBuilder.profile(
                sex: .female, dateOfBirth: nil, settings: settings,
                menstrualCycleLengthDays: nil, on: date, calendar: utc
            ) == nil
        )
    }

    @Test("档案的 ageYears 是整数值")
    func profileAgeIsWholeYears() throws {
        // 生日当天下午：任何按秒算的小数年龄都不是整数，量化后必须是。
        let date = try #require(utc.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 17, minute: 42)))
        let profile = try #require(
            UserProfileBuilder.profile(
                sex: .male, dateOfBirth: birthday, settings: ProfileSettings(isRegularlyTrained: true),
                menstrualCycleLengthDays: nil, on: date, calendar: utc
            )
        )
        #expect(profile.ageYears == profile.ageYears.rounded(.down))
        #expect(profile.ageYears == 36)
        #expect(profile.sex == .male)
        #expect(profile.isRegularlyTrained)
        #expect(profile.menstrualCycleLengthDays == nil)
    }

    @Test("轮椅使用（阶段 7 Task 4）：只有明确设了「是」才按轮椅用户算；没设置 / 未授权（nil）与「否」都按步数照常")
    func wheelchairOnlyWhenExplicitlySet() {
        #expect(UserProfileBuilder.usesWheelchair(true))
        #expect(!UserProfileBuilder.usesWheelchair(false))
        #expect(!UserProfileBuilder.usesWheelchair(nil))
    }

    @Test("周期长度越界归 nil", arguments: [(15.0, nil), (60.0, nil), (28.0, 28.0), (20.0, 20.0), (45.0, 45.0)] as [(Double, Double?)])
    func cycleLengthOutOfRangeIsNil(input: Double, expected: Double?) throws {
        let date = try noon(2026, 6, 15, in: utc)
        let profile = try #require(
            UserProfileBuilder.profile(
                sex: .female, dateOfBirth: birthday, settings: ProfileSettings(),
                menstrualCycleLengthDays: input, on: date, calendar: utc
            )
        )
        #expect(profile.menstrualCycleLengthDays == expected)
    }

    @Test("档案周期长（阶段 7 Task 12，R-P7-M4）：≥ 3 个已登记周期（间隔 20–45 天）取中位；有起点但不足 3 个取 28；没有起点为 nil；越界间隔不算")
    func menstrualCycleLengthFromStarts() {
        let day = { (d: Int) in Date(timeIntervalSince1970: 1_767_225_600 + Double(d) * 86_400) }
        #expect(UserProfileBuilder.menstrualCycleLengthDays(periodStarts: []) == nil)
        #expect(UserProfileBuilder.menstrualCycleLengthDays(periodStarts: [day(0)]) == 28)
        #expect(UserProfileBuilder.menstrualCycleLengthDays(periodStarts: [day(0), day(31), day(62)]) == 28)
        #expect(UserProfileBuilder.menstrualCycleLengthDays(periodStarts: [0, 30, 61, 92].map(day)) == 31)
        // 92 → 150 = 58 天（漏登）：不算已登记周期，中位仍按 30、31、31。
        #expect(UserProfileBuilder.menstrualCycleLengthDays(periodStarts: [0, 30, 61, 92, 150].map(day)) == 31)
        #expect(UserProfileBuilder.menstrualCycleLengthRange == 20...45)
        #expect(EngineParameters.Menstrual.loggedCycleLengthRange == 20...45)
    }
}
