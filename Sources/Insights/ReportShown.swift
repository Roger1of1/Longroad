import Foundation
import VitalsCore

/// 「这份报告的档上过屏」的记号（裁定 R-P7-3 的「上过屏」，R-P7-E2）：场景快照按报告画出了坡度档（不是虚线占位）并写成功时，
/// 每个周期记第一次。事件种类 `eventKind`，事件的记录时刻就是上屏时刻，detail = `CanonicalJSON` 编码的本类型；粘性的锚点按
/// `reportGeneratedAt` 认（`ReportStickiness.resolve(new:previous:shown:)`，容差 1 ms，风险名单审查第 5 条）。
/// 与动作的「上不了屏」（R-A26）不同：「需要重新连接 WHOOP」的系统状态句只占字幕行，坡度照画，所以那时画出的档算上过屏。
public struct ReportShown: Sendable, Equatable, Codable {
    public static let eventKind = "dailyReportShown"

    /// 画的是哪一份（报告的生成时刻）。
    public let reportGeneratedAt: Date
    /// 画出的档（报告的显示档）。
    public let displayTier: StatusTier

    public init(reportGeneratedAt: Date, displayTier: StatusTier) {
        self.reportGeneratedAt = reportGeneratedAt
        self.displayTier = displayTier
    }
}
