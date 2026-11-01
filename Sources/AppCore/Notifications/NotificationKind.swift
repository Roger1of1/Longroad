import Foundation

/// 一条检测器通知的种类（规格 7.1 / 7.4）。
public enum NotificationKind: String, Sendable, Codable {
    /// 急性事件里第一条**实际送出**的红夜。Since decision 12 (F3, 1 November 2026) the only acute push of an event.
    case acuteInitial
    /// 同一事件的升级：以首推日为锚、每 7 天一个窗，每窗至多一条（规格 7.1 当时的「红色后同一事件 7 天内最多再报 1 次升级」）。
    /// No longer written (Roger, 1 November 2026, decision 12, F3: one push per red cluster; later red nights update the landing
    /// card, `NotificationUpdate`). The case stays so that records sent before then still decode, chain their event, count in
    /// the diagnostics report (`NotificationMonthCounts`) and open their landing card.
    case acuteEscalation
    /// 每周日晚一条的周报，正文就是一条发现（规格 7.4）。
    case weekly
}
