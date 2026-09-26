import Foundation

/// 一次校准运行的记录（阶段 4 计划 Task 11）：app 落成 `forecastCalibration` 事件，Mac 工具据此看参数轨迹与 ρ 的变化。
/// 只有真正跑了（距上次 ≥ 4 周且有效标签 ≥ 30 条）才有；没动参数时 `from == to`。记分卡（`ForecastScorecard`）据这些记录还原每条标签
/// 当时生效的参数（`ranAt` 起用 `to`）。
public struct ForecastCalibrationRun: Sendable, Equatable, Codable {
    /// 运行记录的事件种类（`AppCoreConstants.ForecastCalibration.runEventKind` 取它；`lr-inspect` 读参数轨迹）。
    public static let eventKind = "forecastCalibration"

    /// 运行时刻（周任务传入的截止时刻）。
    public let ranAt: Date
    /// 参与的有效标签数（窗内、参考时刻在起床之后）。
    public let labels: Int
    /// 运行前的参数。
    public let from: ForecastParameters
    /// 运行后的参数（θ / A₁₂ / E₀_general / κ 各至多一格之差，其余与 `from` 逐位相同）。
    public let to: ForecastParameters
    /// 运行前参数下的 ρ(自评, −天气档)；天气档或自评没有变化时 nil。
    public let rhoFrom: Double?
    /// 运行后参数下的 ρ。
    public let rhoTo: Double?

    public init(ranAt: Date, labels: Int, from: ForecastParameters, to: ForecastParameters, rhoFrom: Double?, rhoTo: Double?) {
        self.ranAt = ranAt
        self.labels = labels
        self.from = from
        self.to = to
        self.rhoFrom = rhoFrom
        self.rhoTo = rhoTo
    }
}
