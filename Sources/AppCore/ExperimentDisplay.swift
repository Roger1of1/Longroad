import Foundation

/// 方法页上个人实验的显示（规格 9.3，阶段 6 裁定 R-P6-13）。
///
/// Task 1 只给最小形状（跨车道契约，`ExperimentStatusPort` 的返回类型）；因子三态、定案与衰减（`factors`、`analyzedAt`）与
/// 读取器在 Task 12 补全。
public struct ExperimentDisplay: Sendable, Equatable {
    public enum Availability: Sendable, Equatable {
        /// 设置里关掉了个人实验。
        case off
        /// 开着，但还没有任何一次周分析。
        case notStarted
        /// 开着，有周分析。
        case running
        /// 读不出来（最新分析解不开等）；页上如实说。
        case unavailable
    }

    public let availability: Availability

    public init(availability: Availability) {
        self.availability = availability
    }
}
