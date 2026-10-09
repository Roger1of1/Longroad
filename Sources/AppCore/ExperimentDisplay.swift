import Foundation

/// 方法页上个人实验的显示（规格 9.3，阶段 6 裁定 R-P6-13）：只进方法页，不显示数值区间、不进画面与组件。
///
/// Task 1 先给最小形状（跨车道契约，`ExperimentStatusPort` 的返回类型）；Task 12 在这里补全因子与分析时刻，`init(availability:)` 照旧可用
///（另两个参数有缺省）。由 `ExperimentDisplayBuilder`（纯函数）从最新一份周分析与生命周期状态拼出，`ExperimentStatusReader` 读库与 App Group。
///
/// - `factors`：按 `ExperimentFactor.allCases` 的顺序。实验开着且有周分析（`running`）时两个因子都在；关闭、还没开始或读不出来时
///   只列已有结论的因子（定案或一年回表）——设置里关掉实验后，已定下的默认节奏照旧生效，页上照样说。
/// - `analyzedAt`：这份周分析的截止（`ExperimentAnalysis.asOf`，那一周之后的周一 00:00）；只在 `running` 时有。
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
    public let factors: [ExperimentFactorDisplay]
    public let analyzedAt: Date?

    public init(availability: Availability, factors: [ExperimentFactorDisplay] = [], analyzedAt: Date? = nil) {
        self.availability = availability
        self.factors = factors
        self.analyzedAt = analyzedAt
    }
}
