import Foundation

/// 体型平滑的持久化状态（规格 10.2「半衰期 4 周的指数平滑」；Storage 快照行 `EngineStateRecord.featureKey == "_bodyShape"` 存它的 JSON）。
///
/// 由 `BodyShapeSmoother.update` 逐周推进（Task 11 在周更后调用），`BodyShapeSmoother.shape(for:isCalibrating:)` 读出体型。
public struct BodyShapeState: Sendable, Equatable, Codable {
    /// 指数平滑后的 Δ；nil = 还没收到过任何周更。
    public var smoothedDelta: Double?
    /// 上一次推进的周序号（同一周重复调用无副作用）。
    public var lastWeekIndex: Int?
    /// 拄杖滞回状态：平滑后 Δ ≥ +5 上、< +4.5 下（`Body.caneOnDelta` / `caneOffDelta`，3.4.0）。
    public var caneOn: Bool

    public init() {
        smoothedDelta = nil
        lastWeekIndex = nil
        caneOn = false
    }
}
