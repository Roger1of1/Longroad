import Foundation

/// 按规则生成的假日（阶段 5 C 线，裁定 R-P5-C1）：法定假日由法律按「第几个星期几」与固定日期写死、每年可算的区域，不再抄年度表。
///
/// 规则日历对 `firstYear` 起的**每一年**负责（没有「表外年份」，也就没有 `holiday.yearNotCovered`）。规则的输出一旦改变（修正、
/// 加一个假日、改 `firstYear`）就必须升 `version`：`identifier` 进假日表身份（`HolidayTableIdentity`），版本变了手机上恰好全量重放一次
///（R4-C-1）。`USFederalHolidaysTests` 钉住规则 1986…2100 全部日期的 SHA-256，改了输出而没升版本会在那里红。
public struct HolidayRule: Sendable, Equatable, Hashable, Codable {
    /// 规则的种类（决定用哪一个生成器）。原始值进身份，不改。
    public enum Kind: String, Sendable, Equatable, Hashable, Codable {
        /// 美国联邦假日的 OPM observed 日（`USFederalHolidays`）。
        case usFederalObserved = "US-federal-observed"
    }

    public let kind: Kind
    /// 规则输出的版本：输出变了就加一。
    public let version: Int
    /// 规则负责的第一年（含）；更早的年份按表外处理（只判星期）。
    public let firstYear: Int

    public init(kind: Kind, version: Int, firstYear: Int) {
        self.kind = kind
        self.version = version
        self.firstYear = firstYear
    }

    /// 进假日表身份的标识：`"<kind>.v<version>"`。
    public var identifier: String { kind.rawValue + ".v" + String(version) }

    /// 规则是否对这一年负责。
    public func covers(year: Int) -> Bool { year >= firstYear }

    /// 这一天是不是规则给出的休息日（observed 日；周末本身不在此列，由日历按星期判）。年份不归规则管时为 false。
    public func isRestDay(year: Int, month: Int, day: Int) -> Bool {
        guard covers(year: year) else { return false }
        return restDays(year: year).contains { $0.month == month && $0.day == day }
    }

    /// 规则在 `year` 这一年里给出的休息日（按日期升序）；年份不归规则管时为空。
    public func restDays(year: Int) -> [(month: Int, day: Int)] {
        guard covers(year: year) else { return [] }
        switch kind {
        case .usFederalObserved:
            return USFederalHolidays.observedDays(year: year)
        }
    }
}
