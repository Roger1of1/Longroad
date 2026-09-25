import Foundation

/// 跨源静息心率的学习状态（阶段 7 Task 5，裁定 R-P7-22；规则见 `CrossSourceRHRCheck` 类型注释「判定」）。
///
/// 日期一律是 `CrossSourceRHRDay.date` 的 `yyyy-MM-dd`（夜锚点日，周期自己的时区），与 `CrossSourceRHRStatus.latestDate` 同一口径
///（裁定 R-P7-G10：计划草图写 `Date`，但这些「日」是当地日历日、不是时刻，换成 `Date` 要么丢时区、要么假装是 GMT 零点）。
/// `offset` 与 `band` 是 D_d（Apple 28 日均值 − WHOOP 28 日均值）的单位，bpm。
///
/// 编码：合成的 `Codable`（关联值按标签名成键），进 `crossSourceRHR` 事件的 `detail`（计划「detail 加 state、offset、band」——
/// 偏移与带就在 `consistent` / `shifted` 的关联值里，不在外层重复一份）。
public enum CrossSourceRHRState: Sendable, Equatable, Codable {
    /// 学习期（从头、或 WHOOP 换设备登记之后）：当前学习窗（重起点起、最近 56 个日历日）里有 D_d 的天数。不抑制。
    case learning(daysWithDifference: Int)
    /// 学完：个人偏移（学习窗 D_d 的中位）与它的带；最近 14 天不是全在带外。不抑制。
    case consistent(offset: Double, band: ClosedRange<Double>)
    /// 最近 14 个日历日的 D_d 全在且全在带外：两源的差变了。**抑制** RHR 急性推送，状态在设置与报告里可见。
    /// `since` = 成立的第一天；`recentMedian` = 这 14 个 D_d 的中位。
    case shifted(since: String, offset: Double, band: ClosedRange<Double>, recentMedian: Double)
    /// `shifted` 持续满 28 天之后按新的差重学（`since` = 重学的第一天）。与 `learning` 一样不抑制。
    case relearning(since: String)

    /// 四个 case 的名字（事件「翻转」的判据、日志与报告用）。
    public enum Kind: String, Sendable, Equatable, CaseIterable {
        case learning, consistent, shifted, relearning
    }

    public var kind: Kind {
        switch self {
        case .learning: .learning
        case .consistent: .consistent
        case .shifted: .shifted
        case .relearning: .relearning
        }
    }

    /// 学到的偏移；学习与重学期间 nil。
    public var offset: Double? {
        switch self {
        case .consistent(let offset, _), .shifted(_, let offset, _, _): offset
        case .learning, .relearning: nil
        }
    }

    /// 偏移的带；学习与重学期间 nil。
    public var band: ClosedRange<Double>? {
        switch self {
        case .consistent(_, let band), .shifted(_, _, let band, _): band
        case .learning, .relearning: nil
        }
    }
}
