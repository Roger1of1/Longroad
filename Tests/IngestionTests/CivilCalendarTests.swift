import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

@Suite("组合根的后端日历：手机设成和历、佛历时照样按公历算档案年龄与周序号")
struct CivilCalendarTests {

    private let tokyo = Calendar.deterministic(offset: 9 * 3600)
    private let birthday = DateComponents(year: 1986, month: 3, day: 2)

    /// 东九区的设备日历（`identifier`），地区取日本的；周规则特意设成与 ja_JP 缺省（周日起、首周 1 天）不同的周一起、首周至少 4 天，
    /// 好让「周规则照抄」的断言真能分辨：`CivilCalendar` 漏抄周规则时，新建的公历退回地区缺省 1 / 1。周规则在设地区之后再设（设地区可能把它们
    /// 重置成地区缺省）；档案年龄与 `WeekIndex.index` 不读周规则，别的用例不受影响。
    private func device(_ identifier: Calendar.Identifier) -> Calendar {
        var calendar = Calendar(identifier: identifier)
        calendar.locale = Locale(identifier: "ja_JP")
        calendar.timeZone = tokyo.timeZone
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    private func noon(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try #require(tokyo.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
    }

    @Test("设备日历本来就是公历：原样返回")
    func gregorianDeviceIsUnchanged() {
        var device = Calendar(identifier: .gregorian)
        device.locale = Locale(identifier: "en_GB")
        device.timeZone = tokyo.timeZone
        device.firstWeekday = 2
        #expect(CivilCalendar.gregorian(from: device) == device)
    }

    @Test("和历、佛历：换成公历，时区、地区与周规则照抄")
    func nonGregorianDeviceKeepsZoneLocaleAndWeekRules() {
        for identifier in [Calendar.Identifier.japanese, .buddhist] {
            let source = device(identifier)
            let civil = CivilCalendar.gregorian(from: source)
            // 前提：设备日历确实带着非缺省的周规则（平台没把它们重置掉），下面两条照抄的断言才有分辨力。
            #expect(source.firstWeekday == 2 && source.minimumDaysInFirstWeek == 4, "\(identifier)")
            #expect(civil.identifier == .gregorian, "\(identifier)")
            #expect(civil.timeZone == source.timeZone, "\(identifier)")
            #expect(civil.locale?.identifier == source.locale?.identifier, "\(identifier)")
            #expect(civil.firstWeekday == source.firstWeekday, "\(identifier)")
            #expect(civil.minimumDaysInFirstWeek == source.minimumDaysInFirstWeek, "\(identifier)")
        }
    }

    @Test("档案年龄：和历、佛历下与公历一样（设备日历直接取年月日会得负数或几百岁）；2028-02-29 生日当天照常翻新")
    func profileAgeMatchesGregorian() throws {
        let date = try noon(2026, 10, 16)
        let leapDay = try noon(2028, 2, 29)
        let leapBirthday = DateComponents(year: 2000, month: 2, day: 29)
        for identifier in [Calendar.Identifier.japanese, .buddhist] {
            let raw = device(identifier)
            let civil = CivilCalendar.gregorian(from: raw)
            #expect(UserProfileBuilder.ageYears(dateOfBirth: birthday, on: date, calendar: raw) != 40, "改前的样子：\(identifier)")
            #expect(UserProfileBuilder.ageYears(dateOfBirth: birthday, on: date, calendar: civil) == 40, "\(identifier)")
            #expect(UserProfileBuilder.ageYears(dateOfBirth: leapBirthday, on: leapDay, calendar: civil) == 28, "\(identifier)")
            let profile = UserProfileBuilder.profile(
                sex: .male, dateOfBirth: birthday, settings: ProfileSettings(),
                menstrualCycleLengthDays: nil, on: date, calendar: civil
            )
            #expect(profile?.ageYears == 40, "\(identifier)")
        }
    }

    @Test("周序号：和历、佛历下 2026-10-16 与公历同是第 353 周（设备日历直接建纪元会落到别的世纪）")
    func weekIndexMatchesGregorian() throws {
        let date = try noon(2026, 10, 16)
        #expect(WeekIndex.index(of: date, calendar: tokyo) == 353)
        for identifier in [Calendar.Identifier.japanese, .buddhist] {
            let raw = device(identifier)
            #expect(WeekIndex.index(of: date, calendar: raw) != 353, "改前的样子：\(identifier)")
            #expect(WeekIndex.index(of: date, calendar: CivilCalendar.gregorian(from: raw)) == 353, "\(identifier)")
        }
    }
}
