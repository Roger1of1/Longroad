import Foundation

/// 数据说明的种类（只陈述，不判断）。rawValue 是契约。
public enum DataNoteKind: String, Sendable, Codable, CaseIterable {
    /// 跨源 RHR：学习期（R-P7-22，学完前不抑制）。
    case crossSourceLearning
    /// 跨源 RHR：两源之差离开个人带（`shifted`，RHR 急性推送被抑制）。
    case crossSourceShifted
    /// 跨源 RHR：个人偏移本身不寻常（[−5, +25] 之外，只提示）。
    case crossSourceUnusualOffset
    /// 月经周期：锚点过期（degraded `menstrual.anchorStale`）。
    case menstrualAnchorStale
    /// 月经周期：避孕 / 妊娠 / 哺乳门控（degraded `menstrual.gatedByStatus`）。
    case menstrualGatedByStatus
    /// VO2 max：高温锻炼后的样本剔除（R-P7-34，留痕不校正）。
    case vo2HeatExcluded
    /// 换了设备（WHOOP 更换登记、Apple 来源变化）。
    case deviceChanged
    /// 白天零步心率读不到（degraded `apple.zeroStepHeartRateUnavailable`）。
    case zeroStepHeartRateUnavailable
}
