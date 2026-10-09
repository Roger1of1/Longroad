import Foundation

/// 一个地区的静态休息日表（阶段 4 Task 3；规格 5.1 工作日二值项、5.2 WEEKEND「及公共假日」）。
///
/// 表是**打包进 app 的静态数据**（`Resources/Holidays.json`，`bundled(region:)` 经 `Bundle.module` 读），不联网。
/// 区域是**居住地**：与寿命表同一条解析链（设置页 > 设备「地区」> WORLD，`HolidayRegion`），旅行不换表（旅行已有 TRAVEL）。
///
/// 内置表（2026-09-24 逐条抄自官方原文，每区每年一条 `HolidaySource`）：
/// - CN 2024–2026：国务院办公厅年度「部分节假日安排的通知」的放假日与调休上班日（2027 年的通知尚未发布；「鼓励」除夕休息不算放假）；
/// - JP 2024–2027：内閣府「国民の祝日」CSV（含振替休日、国民の休日；年末年始不是国民の祝日，不收）；
/// - GB 2024–2027：GOV.UK bank holidays，England and Wales（含 substitute day）。
/// 静态表更新是发布任务：`HolidayRegion.renewalReminderMonth` 起仍不覆盖次年即落 degraded。
///
/// **规则日历**（阶段 5 C 线，裁定 R-P5-C1）：US 不再是逐年表，而是 `USFederalHolidays`（OPM observed 日，按法条规则生成）——
/// `rule` 非 nil、静态集合为空、`coveredYears` 为空，由规则对 `firstYear` 起的每一年负责（`covers(year:)`）。判定时规则的休息日与
/// `restDays` 同等对待（两者可以并存，内置的只用其一）。
///
/// # 判定（`dayKind`）
///
/// 优先级：`makeUpWorkdays`（调休上班的周末日）→ 工作日；`restDays` 或规则的休息日（法定假日，含落在工作日的补休 / observed /
/// substitute day）→ 休息日；周六、周日 → 休息日；否则工作日。年份不归这张表管（`covers(year:)` 为 false：不在 `coveredYears`、
/// 规则也不管）→ 只判星期，`covered == false`——表只对它覆盖的年份负责，表外与 `.weekdayOnly` 逐位相同。
///
/// 日期键是当地日历日 `"yyyy-MM-dd"`（`dateKey`）；传入 `Date` 时由调用方的日历（引擎一律 `Calendar.deterministic(offset:)`）
/// 取年月日与星期。
public struct HolidayCalendar: Sendable, Equatable, Codable {
    public let region: String
    /// 升序、无重复（`init` 归一）；静态表只对这些年份负责（规则日历为空，覆盖交给 `rule`）。
    public let coveredYears: [Int]
    /// `"yyyy-MM-dd"`，当地日历日：法定假日，含落在工作日的补休。
    public let restDays: Set<String>
    /// `"yyyy-MM-dd"`：调休上班的周末日（目前只有 CN）。
    public let makeUpWorkdays: Set<String>
    /// 静态表：每个覆盖年份一条官方出处；规则日历：规则的法条与官方表。
    public let sources: [HolidaySource]
    /// 按规则生成的休息日（nil = 纯静态表）。见类型注释「规则日历」。
    public let rule: HolidayRule?

    /// 规格 5.2「周五、周六夜」= 次日是周六、周日：只判星期时的休息日。Gregorian：1 = 周日，7 = 周六。
    public static let restWeekdays: Set<Int> = [1, 7]
    /// 只判星期的「无假日表」区域名，与 `LifeTable.fallbackRegion`（AgeEngine）同一个字符串——VitalsCore 不依赖 AgeEngine，
    /// 两者相等由 `HolidayRegionTests` 钉住。
    public static let weekdayOnlyRegion = "WORLD"
    /// 内置资源名（`Resources/Holidays.json`）。
    public static let resourceName = "Holidays"

    public init(
        region: String, coveredYears: [Int], restDays: Set<String>, makeUpWorkdays: Set<String>, sources: [HolidaySource],
        rule: HolidayRule? = nil
    ) {
        self.region = region
        self.coveredYears = Array(Set(coveredYears)).sorted()
        self.restDays = restDays
        self.makeUpWorkdays = makeUpWorkdays
        self.sources = sources
        self.rule = rule
    }

    /// 无假日表：WORLD、空表，周六日休息。WEEKEND 与工作日二值项在它下面与 ModelEngine 2.3.0 的旧规则逐日相同。
    public static let weekdayOnly = HolidayCalendar(
        region: weekdayOnlyRegion, coveredYears: [], restDays: [], makeUpWorkdays: [], sources: []
    )

    // MARK: - 判定

    /// 这张表是否对 `year` 负责：静态覆盖年份之一，或规则管这一年。
    public func covers(year: Int) -> Bool {
        coveredYears.contains(year) || (rule?.covers(year: year) ?? false)
    }

    /// weekday：Gregorian，1 = 周日 … 7 = 周六。
    public func dayKind(year: Int, month: Int, day: Int, weekday: Int) -> (kind: DayKind, covered: Bool) {
        let weekdayKind: DayKind = Self.restWeekdays.contains(weekday) ? .restDay : .workday
        guard covers(year: year) else { return (weekdayKind, false) }
        let key = Self.dateKey(year: year, month: month, day: day)
        if makeUpWorkdays.contains(key) { return (.workday, true) }
        if restDays.contains(key) || (rule?.isRestDay(year: year, month: month, day: day) ?? false) { return (.restDay, true) }
        return (weekdayKind, true)
    }

    /// `date` 在 `calendar` 下的当地日历日。引擎传 `Calendar.deterministic(offset:)`。
    public func dayKind(of date: Date, calendar: Calendar) -> (kind: DayKind, covered: Bool) {
        let parts = calendar.dateComponents([.year, .month, .day, .weekday], from: date)
        return dayKind(
            year: parts.year ?? calendar.component(.year, from: date),
            month: parts.month ?? calendar.component(.month, from: date),
            day: parts.day ?? calendar.component(.day, from: date),
            weekday: parts.weekday ?? calendar.component(.weekday, from: date)
        )
    }

    // MARK: - 日期键

    /// `"yyyy-MM-dd"`，年补足 4 位、月日补足 2 位。本包里的日期键都走这里（`SleepSessionBuilder.anchorDay` 同此）。
    static func dateKey(year: Int, month: Int, day: Int) -> String {
        padded(year, width: 4) + "-" + padded(month, width: 2) + "-" + padded(day, width: 2)
    }

    /// `dateKey` 的逆：必须恰好是 `dddd-dd-dd` 且是公历里存在的日子，否则 nil。
    static func parseDateKey(_ key: String) -> (year: Int, month: Int, day: Int)? {
        let parts = key.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              parts.allSatisfy({ $0.allSatisfy { $0.isASCII && $0.isWholeNumber } }),
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              (1...12).contains(month), day >= 1, day <= daysInMonth(year: year, month: month) else { return nil }
        return (year, month, day)
    }

    /// 公历某月的天数（`USFederalHolidays` 推算观察日也用它）。
    static func daysInMonth(year: Int, month: Int) -> Int {
        switch month {
        case 2: (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 ? 29 : 28
        case 4, 6, 9, 11: 30
        default: 31
        }
    }

    private static func padded(_ value: Int, width: Int) -> String {
        let digits = String(value)
        return String(repeating: "0", count: max(0, width - digits.count)) + digits
    }

    // MARK: - 自洽

    /// 表的自洽问题（nil = 自洽）：覆盖年份严格升序；每个日期键合法且年份在覆盖年份内；同一日期不同时在两个集合。
    /// 解码时校验（坏 payload 抛错而不是给出半对的判定），内置表测试也用它。
    static func consistencyIssue(coveredYears: [Int], restDays: Set<String>, makeUpWorkdays: Set<String>) -> String? {
        for index in coveredYears.indices.dropFirst() where coveredYears[index] <= coveredYears[index - 1] {
            return "coveredYears 不是严格升序"
        }
        let covered = Set(coveredYears)
        for key in restDays.union(makeUpWorkdays).sorted() {
            guard let parsed = parseDateKey(key) else { return "日期键 \(key) 不是合法的 yyyy-MM-dd" }
            guard covered.contains(parsed.year) else { return "日期 \(key) 不在覆盖年份内" }
        }
        if let both = restDays.intersection(makeUpWorkdays).min() {
            return "日期 \(both) 同时在 restDays 与 makeUpWorkdays"
        }
        return nil
    }

    // MARK: - 内置资源

    /// 按规则生成的内置日历（不在 `Holidays.json` 里；与资源里的区域不许重名）。
    public static let ruleCalendars: [HolidayCalendar] = [USFederalHolidays.calendar]

    /// 内置表的区域名，升序（`["CN", "GB", "JP", "US"]`）：静态资源 ∪ 规则日历。资源坏了只剩规则日历（资源里的区域解析到 WORLD、
    /// 用 `.weekdayOnly`）。
    public static let bundledRegions: [String] = Set(
        ((try? staticCatalogue.get()) ?? [:]).keys
    ).union(ruleCalendars.map(\.region)).sorted()

    /// 取指定区域：规则日历优先（资源坏了也照给）、再查包资源 `Holidays.json`；都没有（含 WORLD）抛 `regionNotFound`；要查资源而
    /// 资源坏了抛 `resourceUnavailable`；资源里出现了与规则日历重名的区域同样抛 `resourceUnavailable`（两份来源必须说清用哪份）。
    public static func bundled(region: String) throws -> HolidayCalendar {
        if let ruled = ruleCalendars.first(where: { $0.region == region }) {
            if case .success(let calendars) = staticCatalogue, calendars[region] != nil {
                throw HolidayCalendarError.resourceUnavailable("区域 \(region) 同时在 \(resourceName).json 与规则日历里")
            }
            return ruled
        }
        let calendars = try staticCatalogue.get()
        guard let calendar = calendars[region] else { throw HolidayCalendarError.regionNotFound(region) }
        return calendar
    }

    /// 资源只解析一次；失败保留原因，每次 `bundled` 都重新抛出。
    private static let staticCatalogue: Result<[String: HolidayCalendar], HolidayCalendarError> = {
        guard let url = Bundle.module.url(forResource: resourceName, withExtension: "json") else {
            return .failure(.resourceUnavailable("缺少资源 \(resourceName).json"))
        }
        do {
            let file = try JSONDecoder().decode(HolidayFile.self, from: Data(contentsOf: url))
            var calendars: [String: HolidayCalendar] = [:]
            for calendar in file.calendars {
                guard calendars.updateValue(calendar, forKey: calendar.region) == nil else {
                    return .failure(.resourceUnavailable("区域 \(calendar.region) 重复"))
                }
            }
            return .success(calendars)
        } catch {
            return .failure(.resourceUnavailable("解析 \(resourceName).json 失败：\(error)"))
        }
    }()

    /// `Resources/Holidays.json` 的形状：`note` 是给人看的说明，`calendars` 逐区域一张表。
    private struct HolidayFile: Decodable {
        let note: String?
        let calendars: [HolidayCalendar]
    }

    // MARK: - Codable（解码时校验；编码按排序后的数组，字节确定；`rule` 为 nil 时不写键，静态表的字节与加规则之前相同）

    private enum CodingKeys: String, CodingKey {
        case region, coveredYears, restDays, makeUpWorkdays, sources, rule
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let region = try container.decode(String.self, forKey: .region)
        let coveredYears = try container.decode([Int].self, forKey: .coveredYears)
        let restDays = Set(try container.decode([String].self, forKey: .restDays))
        let makeUpWorkdays = Set(try container.decode([String].self, forKey: .makeUpWorkdays))
        let sources = try container.decode([HolidaySource].self, forKey: .sources)
        let rule = try container.decodeIfPresent(HolidayRule.self, forKey: .rule)
        if let issue = Self.consistencyIssue(coveredYears: coveredYears, restDays: restDays, makeUpWorkdays: makeUpWorkdays) {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(codingPath: container.codingPath, debugDescription: "假日表 \(region)：\(issue)")
            )
        }
        self.init(
            region: region, coveredYears: coveredYears, restDays: restDays, makeUpWorkdays: makeUpWorkdays, sources: sources,
            rule: rule
        )
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(region, forKey: .region)
        try container.encode(coveredYears, forKey: .coveredYears)
        try container.encode(restDays.sorted(), forKey: .restDays)
        try container.encode(makeUpWorkdays.sorted(), forKey: .makeUpWorkdays)
        try container.encode(sources, forKey: .sources)
        try container.encodeIfPresent(rule, forKey: .rule)
    }
}
