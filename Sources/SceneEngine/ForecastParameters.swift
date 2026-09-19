import Foundation

/// 精神预报的可调参数（规格 10.3 参数表）。`initial` 逐条取自 `SceneConstants.Forecast`；
/// 阶段 4 的校准例程只在 θ / A₁₂ / E₀ 三个网格上移动这里的副本（τ、φ₂₄、W 不参与校准，φ₂₄ 因此不在这里）。
public struct ForecastParameters: Sendable, Equatable, Codable {
    /// τ_r（小时）。
    public var tauRiseHours: Double
    /// τ_d（小时）。
    public var tauDecayHours: Double
    /// A₂₄。
    public var a24: Double
    /// A₁₂。
    public var a12: Double
    /// φ₁₂ − φ₂₄（小时）。
    public var phi12OffsetHours: Double
    /// W₀。
    public var w0: Double
    /// τ_W（小时）。
    public var tauWHours: Double
    /// E₀。
    public var e0: Double
    /// τ_E（分钟）。
    public var tauEMinutes: Double
    /// θ。
    public var theta: Double
    /// 滞回半宽 h。
    public var hysteresis: Double
    /// 晴的最短窗（秒）。
    public var sunnyMinimumWindow: TimeInterval
    /// 预报窗（秒），供 Live Activity 携带未来转换条目。
    public var forecastWindow: TimeInterval

    public init(
        tauRiseHours: Double,
        tauDecayHours: Double,
        a24: Double,
        a12: Double,
        phi12OffsetHours: Double,
        w0: Double,
        tauWHours: Double,
        e0: Double,
        tauEMinutes: Double,
        theta: Double,
        hysteresis: Double,
        sunnyMinimumWindow: TimeInterval,
        forecastWindow: TimeInterval
    ) {
        self.tauRiseHours = tauRiseHours
        self.tauDecayHours = tauDecayHours
        self.a24 = a24
        self.a12 = a12
        self.phi12OffsetHours = phi12OffsetHours
        self.w0 = w0
        self.tauWHours = tauWHours
        self.e0 = e0
        self.tauEMinutes = tauEMinutes
        self.theta = theta
        self.hysteresis = hysteresis
        self.sunnyMinimumWindow = sunnyMinimumWindow
        self.forecastWindow = forecastWindow
    }

    /// 规格 10.3 参数表的初值（`SceneConstants.Forecast`）。
    public static let initial = ForecastParameters(
        tauRiseHours: SceneConstants.Forecast.tauRiseHours,
        tauDecayHours: SceneConstants.Forecast.tauDecayHours,
        a24: SceneConstants.Forecast.a24,
        a12: SceneConstants.Forecast.a12,
        phi12OffsetHours: SceneConstants.Forecast.phi12OffsetHours,
        w0: SceneConstants.Forecast.w0,
        tauWHours: SceneConstants.Forecast.tauWHours,
        e0: SceneConstants.Forecast.e0,
        tauEMinutes: SceneConstants.Forecast.tauEMinutes,
        theta: SceneConstants.Forecast.theta,
        hysteresis: SceneConstants.Forecast.hysteresis,
        sunnyMinimumWindow: SceneConstants.Forecast.sunnyMinimumWindow,
        forecastWindow: SceneConstants.Forecast.forecastWindow
    )
}
