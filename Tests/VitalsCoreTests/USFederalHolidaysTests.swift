import CryptoKit
import Foundation
import Testing
@testable import VitalsCore

/// 阶段 5 C 线（裁定 R-P5-C1）：US 联邦假日按规则生成，取代 `Holidays.json` 里 2024–2027 的逐年静态表。
///
/// 证明分三层：
/// 1. **与旧表逐位相同**：旧表（main `cc1adbf` 的 `Holidays.json` US 一段，逐条抄自 OPM 2024–2028 各年表）以字面量留在这里；
///    2024-01-01…2027-12-31 的每一天，`dayKind` 在旧表与规则日历下给出同一个 `(kind, covered)`。
/// 2. **与 OPM 其他年份逐条对照**：2021、2022、2023、2028、2029、2030 的 observed 日（出处见各用例注释）。
/// 3. **独立实现对拍**：Python `datetime`（另一套星期算法）按同一规则生成 1986…2100 的全部日期，SHA-256 钉在这里——规则的输出一旦改变
///    （这一条会红）就必须升 `USFederalHolidays.rule.version`（假日表身份随之变、手机上恰好重放一次，R4-C-1）。
@Suite("US 联邦假日（规则生成）")
struct USFederalHolidaysTests {

    /// main `cc1adbf` 的 `Holidays.json` US 表（OPM observed 日，含 2028 表首行的 2027-12-31；Inauguration Day 不收）。
    static let legacyOPMTable: Set<String> = [
        "2024-01-01", "2024-01-15", "2024-02-19", "2024-05-27", "2024-06-19", "2024-07-04", "2024-09-02", "2024-10-14",
        "2024-11-11", "2024-11-28", "2024-12-25",
        "2025-01-01", "2025-01-20", "2025-02-17", "2025-05-26", "2025-06-19", "2025-07-04", "2025-09-01", "2025-10-13",
        "2025-11-11", "2025-11-27", "2025-12-25",
        "2026-01-01", "2026-01-19", "2026-02-16", "2026-05-25", "2026-06-19", "2026-07-03", "2026-09-07", "2026-10-12",
        "2026-11-11", "2026-11-26", "2026-12-25",
        "2027-01-01", "2027-01-18", "2027-02-15", "2027-05-31", "2027-06-18", "2027-07-05", "2027-09-06", "2027-10-11",
        "2027-11-11", "2027-11-25", "2027-12-24", "2027-12-31",
    ]

    /// 旧表原样构造的静态日历（与 `cc1adbf` 的 `HolidayCalendar.bundled(region: "US")` 逐字段相同，出处略）。
    static let legacyCalendar = HolidayCalendar(
        region: "US", coveredYears: [2024, 2025, 2026, 2027], restDays: legacyOPMTable, makeUpWorkdays: [], sources: []
    )

    private static func keys(_ year: Int) -> [String] {
        USFederalHolidays.observedDays(year: year).map { HolidayCalendar.dateKey(year: year, month: $0.month, day: $0.day) }
    }

    private static var gregorian: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    // MARK: - 1. 与旧表逐位相同

    @Test("2024–2027：规则生成的日期集合与旧 OPM 表逐条相同")
    func matchesLegacyTableAsSets() {
        #expect(Set((2024...2027).flatMap(Self.keys)) == Self.legacyOPMTable)
    }

    @Test("2024-01-01…2027-12-31 逐日：dayKind 在旧表与规则日历下完全相同（kind 与 covered 都相同）")
    func matchesLegacyTableDayByDay() throws {
        let gregorian = Self.gregorian
        let rule = USFederalHolidays.calendar
        var cursor = try #require(gregorian.date(from: DateComponents(year: 2024, month: 1, day: 1)))
        let end = try #require(gregorian.date(from: DateComponents(year: 2028, month: 1, day: 1)))
        var days = 0
        var restDays = 0
        while cursor < end {
            let legacy = Self.legacyCalendar.dayKind(of: cursor, calendar: gregorian)
            let ruled = rule.dayKind(of: cursor, calendar: gregorian)
            #expect(legacy == ruled, "\(cursor)")
            if ruled.kind == .restDay { restDays += 1 }
            days += 1
            cursor = cursor.addingTimeInterval(86_400)
        }
        #expect(days == 1_461)
        // 周末 + 落在工作日的 observed 日（旧表 45 条全落在周一至周五）。
        #expect(restDays == 416 + 45)
    }

    // MARK: - 2. 与 OPM 其他年份逐条对照

    /// 出处：OPM「Federal Holidays」https://www.opm.gov/policy-data-oversight/pay-leave/federal-holidays/ 的 2021 Holiday Schedule
    ///（2026-09-24 取得）：Juneteenth 首年 observed 为 06-18（周五）；12-24（周五）Christmas observed；2022 表首行 2021-12-31（周五）
    /// New Year's Day observed。Inauguration Day（01-20）只适用华盛顿特区一带，不收。
    @Test("OPM 2021：Juneteenth 首年、Christmas 与次年 New Year's 的 observed 都落在周五")
    func opm2021() {
        #expect(Self.keys(2021) == [
            "2021-01-01", "2021-01-18", "2021-02-15", "2021-05-31", "2021-06-18", "2021-07-05", "2021-09-06", "2021-10-11",
            "2021-11-11", "2021-11-25", "2021-12-24", "2021-12-31",
        ])
    }

    /// 出处：OPM 2022 Holiday Schedule（同上页）：首行「Friday, December 31, 2021 – New Year's Day」记在 2021；06-20（周一）Juneteenth、
    /// 12-26（周一）Christmas observed。
    @Test("OPM 2022：New Year's Day 逢周六，observed 日记在前一年；本年只有 10 个")
    func opm2022() {
        #expect(Self.keys(2022) == [
            "2022-01-17", "2022-02-21", "2022-05-30", "2022-06-20", "2022-07-04", "2022-09-05", "2022-10-10", "2022-11-11",
            "2022-11-24", "2022-12-26",
        ])
    }

    /// 出处：OPM 2023 Holiday Schedule（同上页）：01-02（周一）New Year's observed；11-10（周五）Veterans Day observed。
    @Test("OPM 2023：周日顺延到周一、周六提前到周五")
    func opm2023() {
        #expect(Self.keys(2023) == [
            "2023-01-02", "2023-01-16", "2023-02-20", "2023-05-29", "2023-06-19", "2023-07-04", "2023-09-04", "2023-10-09",
            "2023-11-10", "2023-11-23", "2023-12-25",
        ])
    }

    /// 出处：OPM 2028、2029、2030 Holiday Schedules（同上页）：2028 首行 2027-12-31 记在 2027（旧表也收了它）；2028-11-10（周五）
    /// Veterans Day observed；2029-11-12（周一）Veterans Day observed；2030 全部落在工作日。
    @Test("OPM 2028–2030：旧表覆盖不到的年份照样逐条对上")
    func opm2028Through2030() {
        #expect(Self.keys(2028) == [
            "2028-01-17", "2028-02-21", "2028-05-29", "2028-06-19", "2028-07-04", "2028-09-04", "2028-10-09", "2028-11-10",
            "2028-11-23", "2028-12-25",
        ])
        #expect(Self.keys(2029) == [
            "2029-01-01", "2029-01-15", "2029-02-19", "2029-05-28", "2029-06-19", "2029-07-04", "2029-09-03", "2029-10-08",
            "2029-11-12", "2029-11-22", "2029-12-25",
        ])
        #expect(Self.keys(2030) == [
            "2030-01-01", "2030-01-21", "2030-02-18", "2030-05-27", "2030-06-19", "2030-07-04", "2030-09-02", "2030-10-14",
            "2030-11-11", "2030-11-28", "2030-12-25",
        ])
    }

    @Test("Juneteenth 只从 2021 起：2020 没有 06-19（OPM 2020 表只有十个假日）；MLK Day 1986 起（首年 1986-01-20），更早的年份不归规则管")
    func firstYears() {
        #expect(!Self.keys(2020).contains { $0.hasPrefix("2020-06-") })
        #expect(Self.keys(2020).count == 10)
        #expect(Self.keys(1986).contains("1986-01-20"))
        #expect(Self.keys(1985).isEmpty)
        #expect(USFederalHolidays.rule.firstYear == 1986)
    }

    // MARK: - 3. 性质与独立实现对拍

    @Test("1986…2100：每个 observed 日都落在周一至周五；每年条数 = 名义假日数 − 本年 1-1 逢周六 + 次年 1-1 逢周六")
    func observedDaysAreWeekdaysAndCountsBalance() throws {
        let gregorian = Self.gregorian
        for year in 1986...2100 {
            let days = USFederalHolidays.observedDays(year: year)
            for day in days {
                let date = try #require(gregorian.date(from: DateComponents(year: year, month: day.month, day: day.day)))
                #expect((2...6).contains(gregorian.component(.weekday, from: date)), "\(year)-\(day.month)-\(day.day)")
            }
            let nominal = year >= USFederalHolidays.juneteenthFirstYear ? 11 : 10
            let thisNewYearSaturday = USFederalHolidays.weekday(year: year, month: 1, day: 1) == 7 ? 1 : 0
            let nextNewYearSaturday = USFederalHolidays.weekday(year: year + 1, month: 1, day: 1) == 7 ? 1 : 0
            #expect(days.count == nominal - thisNewYearSaturday + nextNewYearSaturday, "\(year)")
            #expect(Set(days.map { "\($0.month)-\($0.day)" }).count == days.count, "\(year) 有重复")
        }
    }

    @Test("Sakamoto 星期公式与 Foundation 公历逐日相同（1986-01-01…2100-12-31）")
    func weekdayMatchesFoundation() throws {
        let gregorian = Self.gregorian
        var cursor = try #require(gregorian.date(from: DateComponents(year: 1986, month: 1, day: 1)))
        let end = try #require(gregorian.date(from: DateComponents(year: 2101, month: 1, day: 1)))
        while cursor < end {
            let parts = gregorian.dateComponents([.year, .month, .day, .weekday], from: cursor)
            let year = try #require(parts.year), month = try #require(parts.month), day = try #require(parts.day)
            #expect(USFederalHolidays.weekday(year: year, month: month, day: day) == parts.weekday)
            cursor = cursor.addingTimeInterval(86_400)
        }
    }

    /// 独立实现：Python 3 `datetime.date.weekday()`、`timedelta`，同一规则（`nth` / `last` 周几、周六 → 前一天、周日 → 后一天、按落在
    /// 哪一年归属）生成 1986…2100 的全部 observed 日，`"\n".join(yyyy-MM-dd) + "\n"` 的 SHA-256 与条数如下（2026-09-24 算出）。
    @Test("1986…2100 全部日期的摘要与独立实现（Python datetime）相同：改规则输出必须升 rule.version")
    func goldenDigestMatchesIndependentImplementation() {
        let keys = (1986...2100).flatMap(Self.keys)
        #expect(keys.count == 1_231)
        let digest = SHA256.hash(data: Data((keys.joined(separator: "\n") + "\n").utf8))
            .map { byte in (byte < 16 ? "0" : "") + String(byte, radix: 16) }.joined()
        #expect(digest == "be4160b5c5d21538ea2fa58acec766208075ae42c5bfb189637b31a8a9acc64c")
        #expect(USFederalHolidays.rule.identifier == "US-federal-observed.v1")
    }

    @Test("isRestDay 与 observedDays 一致；规则日历上 7-4 逢周六的周五、逢周日的周一是休息日，名义日本身是周末照样休息")
    func ruleLookup() {
        let rule = USFederalHolidays.rule
        // 2026-07-04 周六 → 07-03 周五；2027-07-04 周日 → 07-05 周一。
        #expect(rule.isRestDay(year: 2026, month: 7, day: 3))
        #expect(!rule.isRestDay(year: 2026, month: 7, day: 4))
        #expect(USFederalHolidays.calendar.dayKind(year: 2026, month: 7, day: 4, weekday: 7) == (.restDay, true))
        #expect(rule.isRestDay(year: 2027, month: 7, day: 5))
        #expect(!rule.isRestDay(year: 1985, month: 12, day: 25))
    }
}
