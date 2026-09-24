import AgeEngine
import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// 阶段 4 Task 3：假日表的区域与寿命表同一条解析链（设置页 > 设备「地区」> WORLD），以及「表外年份」的判定。
@Suite("公共假日：区域与覆盖")
struct HolidayRegionTests {

    @Test("区域解析与 LifeTableRegion 同链；不在表内的区域回退 weekdayOnly", arguments: [
        (nil as String?, "zh_US", "US"),        // Roger：语言 zh、地区 US → US，不是 CN
        (nil, "zh_CN", "CN"),
        (nil, "en_GB", "GB"),
        (nil, "ja_JP", "JP"),
        ("jp", "en_US", "JP"),                  // 设置页显式选择优先，大小写不敏感
        ("WORLD", "zh_CN", "WORLD"),            // 设置页选了 WORLD：只判星期
        ("DE", "en_GB", "GB"),                  // 设置页的值不在可用集合：按没选处理，走 locale
        (nil, "fr_FR", "WORLD"),                // 地区不在内置表
        (nil, "de_DE", "WORLD"),
    ])
    func resolvesLikeLifeTableRegion(setting: String?, localeIdentifier: String, expected: String) throws {
        let settings = ProfileSettings(lifeTableRegion: setting)
        let locale = Locale(identifier: localeIdentifier)
        let region = HolidayRegion.resolve(settings: settings, locale: locale)
        #expect(region == expected)
        // 同链：寿命表对同一输入给出同一个区域（假日表的区域都在寿命表里，见下一条）。
        #expect(LifeTableRegion.resolve(settings: settings, locale: locale) == region)
        let calendar = HolidayRegion.calendar(settings: settings, locale: locale)
        if region == "WORLD" {
            #expect(calendar == .weekdayOnly)
        } else {
            #expect(calendar == (try HolidayCalendar.bundled(region: region)))
            #expect(calendar.region == region)
        }
    }

    @Test("假日表的区域是寿命表区域的子集，只差 WORLD；WORLD 与寿命表的回退区域是同一个字符串")
    func regionsAlignWithLifeTables() {
        #expect(HolidayCalendar.weekdayOnlyRegion == LifeTable.fallbackRegion)
        #expect(Set(HolidayCalendar.bundledRegions).union([LifeTable.fallbackRegion]) == Set(LifeTable.bundledRegions))
    }

    // MARK: - 表外年份

    /// 第 d 天 23:00 UTC 入睡的行（与 `EngineFixtures` 同一纪元：第 d 天 = 2026-09-(1+d)）。
    private func rows(days: ClosedRange<Int>) -> [FeatureRow] {
        let set = EngineFixtures.consecutiveDays(days.count, from: days.lowerBound)
        return FeatureRowBuilder.rows(
            cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries, appleDailies: [:], labels: [:]
        )
    }

    private func calendar(covering years: [Int]) -> HolidayCalendar {
        HolidayCalendar(region: "CN", coveredYears: years, restDays: [], makeUpWorkdays: [], sources: [])
    }

    @Test("表外年份：锚点日的年份不在表内给「区域:年」；当年在表内而 12 月 1 日起表仍不覆盖次年，提前给次年；每个 (区域, 年) 一条、按年升序、附首次碰到的行")
    func uncoveredYears() {
        // 第 0…89 天 = 2026-09-01…11-29：2026 在表内、还没到 12 月 → 空。
        #expect(HolidayRegion.uncoveredYears(rows: rows(days: 0...89), holidays: calendar(covering: [2026])).isEmpty)
        // 第 91 天 = 2026-12-01：次年 2027 不在表内 → "CN:2027"，记在第 91 天的周期上；之后到 2027 的夜同一条。
        let december = HolidayRegion.uncoveredYears(rows: rows(days: 85...130), holidays: calendar(covering: [2026]))
        #expect(december.map(\.reason) == ["CN:2027"])
        #expect(december.first?.cycleID == HolidayFixtures.id(91))
        // 次年已覆盖：12 月不提醒。
        #expect(HolidayRegion.uncoveredYears(rows: rows(days: 85...130), holidays: calendar(covering: [2026, 2027])).isEmpty)
        // 当年就不在表内：表已过期，12 月不另提次年；跨进 2027 的夜再给次年一条（第 122 天 = 2027-01-01）。
        #expect(HolidayRegion.uncoveredYears(rows: rows(days: 0...95), holidays: calendar(covering: [2025])).map(\.reason) == ["CN:2026"])
        let stale = HolidayRegion.uncoveredYears(rows: rows(days: 0...125), holidays: calendar(covering: [2025]))
        #expect(stale.map(\.reason) == ["CN:2026", "CN:2027"])
        #expect(stale.map(\.cycleID) == [HolidayFixtures.id(0), HolidayFixtures.id(122)])
        // WORLD（无假日表）：没有「表外」。
        #expect(HolidayRegion.uncoveredYears(rows: rows(days: 0...130), holidays: .weekdayOnly).isEmpty)
    }
}
