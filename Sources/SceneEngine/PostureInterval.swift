import Foundation

/// 会话里一段固定姿态的时间区间（规格 10.5 读 / 走交替；10.6「会话开始时放入整段会话的读 / 走交替条目」）。
/// `[start, end)`；走动段带位移 Δu（按节奏表的预期步数经阶梯换算，Task 9 算好），读段 Δu = 0。
public struct PostureInterval: Sendable, Equatable, Codable {
    public let start: Date
    public let end: Date
    public let posture: Posture
    /// 本段结束时小人前移的位置量 Δu（走动段 > 0，其余 0）；展开时在段内按时间线性累积。
    public let positionDelta: Double

    public init(start: Date, end: Date, posture: Posture, positionDelta: Double) {
        self.start = start
        self.end = end
        self.posture = posture
        self.positionDelta = positionDelta
    }
}
