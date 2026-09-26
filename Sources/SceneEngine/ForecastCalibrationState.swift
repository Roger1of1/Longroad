import Foundation

/// 精神预报的个人参数与校准节拍（阶段 4 计划 Task 11）。app 存在 App Group defaults（`"forecast.calibration"`），
/// 场景服务每次刷新读它的 `parameters` 出天气时刻表；规格表的初值（`SceneConstants.Forecast`、`ForecastParameters.initial`）不动。
public struct ForecastCalibrationState: Sendable, Equatable, Codable {
    /// 当前的个人参数：只有 θ / A₁₂ / 一般锻炼 E₀ / κ 会被校准移动，其余恒为初值（阶段 7 Task 26）。3.4.0 之前存的状态照样解得开：
    /// 旧的 `e0` 不读，运动项与 κ 回到初值，θ、A₁₂ 与 `lastRunAt` 照旧（`ForecastParameters` 的「编码」，R-P7-F4）。
    public var parameters: ForecastParameters
    /// 上次真正运行（有效标签 ≥ 30 条）的时刻；从没跑过为 nil。标签不够时不跑、不改它。
    public var lastRunAt: Date?

    public init(parameters: ForecastParameters, lastRunAt: Date?) {
        self.parameters = parameters
        self.lastRunAt = lastRunAt
    }

    /// 没有任何校准时：规格初值、从没跑过。
    public static let initial = ForecastCalibrationState(parameters: .initial, lastRunAt: nil)
}
