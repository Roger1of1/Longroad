import Foundation
import Testing
@testable import VitalsCore

/// 阶段 4 Task 3：按地区的静态休息日表。判定逻辑用手工构造的夹具（不依赖真实日期）；最后几组读内置表（US 自阶段 5 起是规则日历，
/// 逐日证明在 `USFederalHolidaysTests`）。
///
/// 夹具：2026-09-09 是星期三（2026-09-01 是星期二），当作一个落在周三的法定假日；2026-09-12 是星期六，当作调休上班日。
@Suite("公共假日表")
struct HolidayCalendarTests {

    private let fixture = HolidayCalendar(
        region: "XX", coveredYears: [2026],
        restDays: ["2026-09-09"], makeUpWorkdays: ["2026-09-12"],
        sources: [HolidaySource(title: "夹具", url: "https://example.invalid", retrievedOn: "2026-09-24")]
    )

    // MARK: - 判定

    @Test("调休上班的周六是工作日")
    func makeUpSaturdayIsWorkday() {
        let result = fixture.dayKind(year: 2026, month: 9, day: 12, weekday: 7)
        #expect(result.kind == .workday)
        #expect(result.covered)
        // 同一个周六在只判星期的表下是休息日：区别只来自 makeUpWorkdays。
        #expect(HolidayCalendar.weekdayOnly.dayKind(year: 2026, month: 9, day: 12, weekday: 7).kind == .restDay)
    }

    @Test("落在周三的法定假日是休息日")
    func wednesdayHolidayIsRestDay() {
        let result = fixture.dayKind(year: 2026, month: 9, day: 9, weekday: 4)
        #expect(result.kind == .restDay)
        #expect(result.covered)
        // 前后两天是普通周二、周四：工作日。
        #expect(fixture.dayKind(year: 2026, month: 9, day: 8, weekday: 3).kind == .workday)
        #expect(fixture.dayKind(year: 2026, month: 9, day: 10, weekday: 5).kind == .workday)
        // 覆盖年份内的普通周日仍是休息日。
        #expect(fixture.dayKind(year: 2026, month: 9, day: 13, weekday: 1) == (.restDay, true))
    }

    @Test("表外年份退回只判星期且 covered == false")
    func uncoveredYearFallsBackToWeekday() {
        // 表只覆盖 2026：2025 年同月同日即使「看起来」是假日也只判星期。
        #expect(fixture.dayKind(year: 2025, month: 9, day: 10, weekday: 4) == (.workday, false))
        #expect(fixture.dayKind(year: 2025, month: 9, day: 13, weekday: 7) == (.restDay, false))
        #expect(fixture.dayKind(year: 2027, month: 9, day: 12, weekday: 1) == (.restDay, false))
        // 无假日表：任何年份都 covered == false，周六日休息。
        for weekday in 1...7 {
            let result = HolidayCalendar.weekdayOnly.dayKind(year: 2026, month: 9, day: 9, weekday: weekday)
            #expect(result.covered == false)
            #expect(result.kind == (weekday == 1 || weekday == 7 ? .restDay : .workday))
        }
        #expect(HolidayCalendar.weekdayOnly.region == "WORLD")
    }

    @Test("按 Date 判定取调用方日历的当地日：+08:00 的 2026-09-09 00:30 是假日，同一时刻在 −07:00 是 09-08 周二（工作日）")
    func dateOverloadUsesCallerCalendar() {
        // 2026-09-08T16:30:00Z = +08:00 的 09-09 00:30 = −07:00 的 09-08 09:30。
        let instant = Date(timeIntervalSince1970: 1_788_885_000)
        #expect(fixture.dayKind(of: instant, calendar: .deterministic(offset: 8 * 3600)) == (.restDay, true))
        #expect(fixture.dayKind(of: instant, calendar: .deterministic(offset: -7 * 3600)) == (.workday, true))
    }

    @Test("init 把覆盖年份归一为升序无重复")
    func coveredYearsNormalized() {
        let calendar = HolidayCalendar(region: "XX", coveredYears: [2027, 2025, 2027], restDays: [], makeUpWorkdays: [], sources: [])
        #expect(calendar.coveredYears == [2025, 2027])
    }

    // MARK: - Codable

    @Test("编解码往返后相等；编码字节确定（集合按排序写出）")
    func codableRoundTrip() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(fixture)
        #expect(try JSONDecoder().decode(HolidayCalendar.self, from: data) == fixture)
        let wide = HolidayCalendar(
            region: "XX", coveredYears: [2026], restDays: ["2026-10-03", "2026-10-01", "2026-10-02"], makeUpWorkdays: [], sources: []
        )
        let first = try encoder.encode(wide)
        let second = try encoder.encode(try JSONDecoder().decode(HolidayCalendar.self, from: first))
        #expect(first == second)
        #expect(String(decoding: first, as: UTF8.self).contains(#"["2026-10-01","2026-10-02","2026-10-03"]"#))
    }

    @Test("坏表解码抛错：日期同时在两个集合、日期键不合法、日期不在覆盖年份、覆盖年份不升序", arguments: [
        #"{"region":"XX","coveredYears":[2026],"restDays":["2026-09-12"],"makeUpWorkdays":["2026-09-12"],"sources":[]}"#,
        #"{"region":"XX","coveredYears":[2026],"restDays":["2026-02-30"],"makeUpWorkdays":[],"sources":[]}"#,
        #"{"region":"XX","coveredYears":[2026],"restDays":["2026-9-09"],"makeUpWorkdays":[],"sources":[]}"#,
        #"{"region":"XX","coveredYears":[2026],"restDays":["2027-01-01"],"makeUpWorkdays":[],"sources":[]}"#,
        #"{"region":"XX","coveredYears":[2026,2025],"restDays":[],"makeUpWorkdays":[],"sources":[]}"#,
    ])
    func corruptTableThrows(json: String) {
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(HolidayCalendar.self, from: Data(json.utf8))
        }
    }

    @Test("日期键：补零写出；解析只认公历里存在的 yyyy-MM-dd（闰年 2 月 29 日合法、平年不合法）")
    func dateKeys() {
        #expect(HolidayCalendar.dateKey(year: 2026, month: 1, day: 4) == "2026-01-04")
        #expect(HolidayCalendar.parseDateKey("2028-02-29")?.day == 29)
        #expect(HolidayCalendar.parseDateKey("2027-02-29") == nil)
        #expect(HolidayCalendar.parseDateKey("2000-02-29") != nil)
        #expect(HolidayCalendar.parseDateKey("1900-02-29") == nil)
        #expect(HolidayCalendar.parseDateKey("2026-13-01") == nil)
        #expect(HolidayCalendar.parseDateKey("2026-12-1") == nil)
        #expect(HolidayCalendar.parseDateKey("2026-12-+1") == nil)
    }

    // MARK: - 内置表

    @Test("内置表：四个区域都有来源与覆盖年份，可解码；CN / GB / JP 是静态表，US 是规则日历（阶段 5，R-P5-C1）")
    func bundledCatalogueDecodes() throws {
        #expect(HolidayCalendar.bundledRegions == ["CN", "GB", "JP", "US"])
        for region in HolidayCalendar.bundledRegions {
            let calendar = try HolidayCalendar.bundled(region: region)
            #expect(calendar.region == region)
            // 计划：覆盖 2024–2026（2027 已发布的一并收）；规则日历覆盖 firstYear 起的每一年。
            #expect((2024...2026).allSatisfy(calendar.covers(year:)), "\(region)")
            for source in calendar.sources {
                #expect(!source.title.isEmpty)
                #expect(source.url.hasPrefix("https://"))
                #expect(HolidayCalendar.parseDateKey(source.retrievedOn) != nil)
            }
            guard calendar.rule == nil else {
                // 规则日历：没有逐年表与逐年出处，出处是法条与官方逐年表。
                #expect(region == "US")
                #expect(calendar.coveredYears.isEmpty && calendar.restDays.isEmpty && calendar.makeUpWorkdays.isEmpty)
                #expect(calendar.sources.contains { $0.url.contains("opm.gov") })
                #expect(calendar.sources.contains { $0.url.contains("uscode/text/5/6103") })
                continue
            }
            // 静态表：每个覆盖年份一条来源。
            #expect(calendar.sources.count == calendar.coveredYears.count, "\(region)")
            for year in calendar.coveredYears {
                #expect(calendar.sources.contains { $0.title.contains(String(year)) }, "\(region) \(year) 缺来源")
            }
        }
        #expect(throws: HolidayCalendarError.regionNotFound("WORLD")) { try HolidayCalendar.bundled(region: "WORLD") }
        #expect(HolidayCalendar.ruleCalendars.map(\.region) == ["US"])
    }

    @Test("规则日历：coveredYears 为空也覆盖 firstYear 起的每一年，更早的年份只判星期；编解码往返带上 rule，静态表的编码里没有 rule 键")
    func ruleCalendarCoverageAndCodable() throws {
        let us = try HolidayCalendar.bundled(region: "US")
        #expect(us.covers(year: 1986) && us.covers(year: 2026) && us.covers(year: 2099))
        #expect(!us.covers(year: 1985))
        // 1985-12-25 是周三：表外，只判星期 → 工作日、covered == false。
        #expect(us.dayKind(year: 1985, month: 12, day: 25, weekday: 4) == (.workday, false))
        // 2099-07-03 是周五：7-4 逢周六的 observed 日。
        #expect(us.dayKind(year: 2099, month: 7, day: 3, weekday: 6) == (.restDay, true))
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(us)
        #expect(try JSONDecoder().decode(HolidayCalendar.self, from: data) == us)
        let ruleJSON = #""rule":{"firstYear":1986,"kind":"US-federal-observed","version":1}"#
        #expect(String(decoding: data, as: UTF8.self).contains(ruleJSON))
        #expect(!String(decoding: try encoder.encode(fixture), as: UTF8.self).contains("rule"))
    }

    @Test("内置表自洽：同一日期不同时在两个集合；日期都在覆盖年份内；调休上班日都是周末；CN 每年休息日（含周末）落在 [110, 125]")
    func bundledCatalogueIsConsistent() throws {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = .gmt
        for region in HolidayCalendar.bundledRegions {
            let calendar = try HolidayCalendar.bundled(region: region)
            #expect(HolidayCalendar.consistencyIssue(
                coveredYears: calendar.coveredYears, restDays: calendar.restDays, makeUpWorkdays: calendar.makeUpWorkdays
            ) == nil, "\(region)")
            for key in calendar.makeUpWorkdays {
                let parts = try #require(HolidayCalendar.parseDateKey(key))
                let date = try #require(gregorian.date(from: DateComponents(year: parts.year, month: parts.month, day: parts.day)))
                #expect([1, 7].contains(gregorian.component(.weekday, from: date)), "\(region) \(key) 不是周末")
            }
            if region != "CN" { #expect(calendar.makeUpWorkdays.isEmpty, "只有 CN 有调休上班日") }
            for year in calendar.coveredYears {
                let count = restDayCount(calendar, year: year, gregorian: gregorian)
                if region == "CN" {
                    #expect((110...125).contains(count), "CN \(year) 休息日 \(count)")
                } else {
                    // 其余三区只多不少：52 周 × 2 天起，法定假日一年不超过二十来天。
                    #expect((104...130).contains(count), "\(region) \(year) 休息日 \(count)")
                }
            }
        }
    }

    @Test("内置表抽查（逐条对照官方原文）：CN 调休与假期、JP 国民の休日、GB substitute day、US observed 日（含 2028 表首行的 2027-12-31）")
    func bundledSpotChecks() throws {
        let cn = try HolidayCalendar.bundled(region: "CN")
        // 国办发明电〔2025〕7号：春节 2 月 15 日至 23 日；2 月 14 日（周六）、2 月 28 日（周六）上班；国庆 10 月 1 日至 7 日。
        #expect(cn.dayKind(year: 2026, month: 2, day: 23, weekday: 2) == (.restDay, true))
        #expect(cn.dayKind(year: 2026, month: 2, day: 14, weekday: 7) == (.workday, true))
        #expect(cn.dayKind(year: 2026, month: 2, day: 28, weekday: 7) == (.workday, true))
        #expect(cn.dayKind(year: 2026, month: 10, day: 7, weekday: 4) == (.restDay, true))
        #expect(cn.dayKind(year: 2026, month: 10, day: 8, weekday: 5) == (.workday, true))
        // 国办发明电〔2024〕12号：元旦 1 月 1 日（周三）放假 1 天，不调休；国庆中秋 10 月 1 日至 8 日。
        #expect(cn.dayKind(year: 2025, month: 1, day: 1, weekday: 4) == (.restDay, true))
        #expect(cn.dayKind(year: 2025, month: 10, day: 8, weekday: 4) == (.restDay, true))
        // 国办发明电〔2023〕7号：春节 2 月 4 日（星期日）上班。
        #expect(cn.dayKind(year: 2024, month: 2, day: 4, weekday: 1) == (.workday, true))
        #expect(cn.coveredYears == [2024, 2025, 2026])

        let jp = try HolidayCalendar.bundled(region: "JP")
        // 2026-09-22（火）：敬老の日と秋分の日に挟まれた国民の休日。
        #expect(jp.dayKind(year: 2026, month: 9, day: 22, weekday: 3) == (.restDay, true))
        // 2027-03-22（月）：春分の日（日）の振替休日。
        #expect(jp.dayKind(year: 2027, month: 3, day: 22, weekday: 2) == (.restDay, true))

        let gb = try HolidayCalendar.bundled(region: "GB")
        // England and Wales：2026-12-28 Boxing Day（substitute day）。
        #expect(gb.dayKind(year: 2026, month: 12, day: 28, weekday: 2) == (.restDay, true))
        #expect(gb.dayKind(year: 2026, month: 12, day: 29, weekday: 3) == (.workday, true))

        let us = try HolidayCalendar.bundled(region: "US")
        // OPM：2026-07-03（周五）Independence Day observed；2027-12-24 Christmas observed；2028 表首行 2027-12-31。
        #expect(us.dayKind(year: 2026, month: 7, day: 3, weekday: 6) == (.restDay, true))
        #expect(us.dayKind(year: 2027, month: 12, day: 24, weekday: 6) == (.restDay, true))
        #expect(us.dayKind(year: 2027, month: 12, day: 31, weekday: 6) == (.restDay, true))
        #expect(us.rule?.restDays(year: 2026).count == 11)
    }

    /// 覆盖年份内 `dayKind` 判为休息日的天数（含周末）。
    private func restDayCount(_ calendar: HolidayCalendar, year: Int, gregorian: Calendar) -> Int {
        guard let start = gregorian.date(from: DateComponents(year: year, month: 1, day: 1)),
              let end = gregorian.date(from: DateComponents(year: year + 1, month: 1, day: 1)) else { return -1 }
        var count = 0
        var cursor = start
        while cursor < end {
            if calendar.dayKind(of: cursor, calendar: gregorian).kind == .restDay { count += 1 }
            cursor = cursor.addingTimeInterval(86_400)
        }
        return count
    }
}
