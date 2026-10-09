import Foundation

/// 7 日滚动 ln rMSSD 均值相对 SWC 带的位置(规格 5.5)。
public enum BandPosition: String, Sendable, Codable {
    /// 均值 > 带中心 + SWC。
    case above
    /// 带内,含恰在上下沿。
    case within
    /// 均值 < 带中心 − SWC。
    case below
    /// 带未建立,或 7 日窗有效夜不足,或 SWC 层未激活(`EngineRunner` 不调用 `step` 时直接写这个值)。
    case unavailable
}
