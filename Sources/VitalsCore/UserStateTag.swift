import Foundation

/// 用户标的一段状态（阶段 7 Task 15，裁定 R-P7-25；计划第 4.6 节的草图）：目前只有「身体不适」。引擎（经 Ingestion 的序列器）读它打
/// `ContextLabel.feelingUnwell`，Insights 读它画区间与报告里的「你标了身体不适」。
///
/// 日子是当地日零点（标的那一刻所在时区）；`lastDay` 为 nil = 仍在进行，最多算到 `firstDay` 起第 `maximumOpenDays` 天（防忘关）。
public struct UserStateTag: Sendable, Equatable, Hashable, Codable {
    public let id: String
    public let kind: UserStateKind
    public let firstDay: Date
    public let lastDay: Date?
    public let createdAt: Date
    public let source: UserStateSource

    /// 进行中的标签最多覆盖几天（含开始那天）。
    public static let maximumOpenDays = 14

    public init(id: String, kind: UserStateKind, firstDay: Date, lastDay: Date?, createdAt: Date, source: UserStateSource) {
        self.id = id
        self.kind = kind
        self.firstDay = firstDay
        self.lastDay = lastDay
        self.createdAt = createdAt
        self.source = source
    }

    /// 实际覆盖的最后一天：填了结束日取它（早于开始按开始），没填取开始起第 14 天与 `today` 里早的那个。
    /// `today` = 调用方此刻的当地日零点（进行中的标签不往未来延）。日子按 `calendar` 加。
    public func effectiveLastDay(today: Date, calendar: Calendar) -> Date {
        if let lastDay { return max(firstDay, lastDay) }
        let cap = calendar.date(byAdding: .day, value: Self.maximumOpenDays - 1, to: firstDay) ?? firstDay
        return max(firstDay, min(cap, today))
    }

    /// 当地日零点 `day` 在不在这段里（两端都含）。
    public func covers(_ day: Date, today: Date, calendar: Calendar) -> Bool {
        day >= firstDay && day <= effectiveLastDay(today: today, calendar: calendar)
    }
}
