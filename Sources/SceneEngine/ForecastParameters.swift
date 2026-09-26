import Foundation

/// 精神预报的可调参数（规格 10.3 参数表）。`initial` 逐条取自 `SceneConstants.Forecast`；
/// 校准例程只在 θ / A₁₂ / 一般锻炼 E₀ / κ 四个网格上移动这里的副本（阶段 7 Task 26；τ、φ₂₄、W、长或高强度 E₀ 不参与校准，φ₂₄ 因此不在这里）。
///
/// **编码**（阶段 7 Task 26，裁定 R-P7-F4）：3.4.0 之前的 JSON 有键 `"e0"`（那时一切运动共用的 E₀），没有 `e0LongOrHard`、`e0General`、
/// `sleepDebtKappa`。解码时 `"e0"` 不读——它是在「一切运动后都加阻力」的旧模型下拟合的，换到分两类的新模型没有意义；三个新键缺席时取规格初值
///（长或高强度 +0.20、一般锻炼 0、κ 0.006），θ、A₁₂ 等其余字段照读，所以已校准过的个人参数只有运动项回到初值。编码只写新键。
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
    /// 长或高强度锻炼的 E₀（固定 +0.20，不校准；R-P7-32）。
    public var e0LongOrHard: Double
    /// 一般锻炼的 E₀（初值 0，校准网格 [−0.2, 0.4]；负值 = 运动后更晴）。
    public var e0General: Double
    /// τ_E（分钟）。
    public var tauEMinutes: Double
    /// 慢性睡眠债的系数 κ（R += κ·D，D 以小时计；初值 0.006，网格 {0, 0.003, 0.006, 0.012}）。
    public var sleepDebtKappa: Double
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
        e0LongOrHard: Double,
        e0General: Double,
        tauEMinutes: Double,
        sleepDebtKappa: Double,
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
        self.e0LongOrHard = e0LongOrHard
        self.e0General = e0General
        self.tauEMinutes = tauEMinutes
        self.sleepDebtKappa = sleepDebtKappa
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
        e0LongOrHard: SceneConstants.Forecast.e0LongOrHard,
        e0General: SceneConstants.Forecast.e0General,
        tauEMinutes: SceneConstants.Forecast.tauEMinutes,
        sleepDebtKappa: SceneConstants.Forecast.SleepDebt.kappa,
        theta: SceneConstants.Forecast.theta,
        hysteresis: SceneConstants.Forecast.hysteresis,
        sunnyMinimumWindow: SceneConstants.Forecast.sunnyMinimumWindow,
        forecastWindow: SceneConstants.Forecast.forecastWindow
    )

    /// 这类运动的 E₀（`nil` = 没有类别信息，按一般锻炼）。
    public func e0(for intensity: WorkoutIntensity?) -> Double {
        intensity == .longOrHard ? e0LongOrHard : e0General
    }

    // MARK: - Codable（类型注释「编码」）

    private enum CodingKeys: String, CodingKey {
        case tauRiseHours, tauDecayHours, a24, a12, phi12OffsetHours, w0, tauWHours
        case e0LongOrHard, e0General, tauEMinutes, sleepDebtKappa
        case theta, hysteresis, sunnyMinimumWindow, forecastWindow
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        tauRiseHours = try container.decode(Double.self, forKey: .tauRiseHours)
        tauDecayHours = try container.decode(Double.self, forKey: .tauDecayHours)
        a24 = try container.decode(Double.self, forKey: .a24)
        a12 = try container.decode(Double.self, forKey: .a12)
        phi12OffsetHours = try container.decode(Double.self, forKey: .phi12OffsetHours)
        w0 = try container.decode(Double.self, forKey: .w0)
        tauWHours = try container.decode(Double.self, forKey: .tauWHours)
        e0LongOrHard = try container.decodeIfPresent(Double.self, forKey: .e0LongOrHard) ?? SceneConstants.Forecast.e0LongOrHard
        e0General = try container.decodeIfPresent(Double.self, forKey: .e0General) ?? SceneConstants.Forecast.e0General
        tauEMinutes = try container.decode(Double.self, forKey: .tauEMinutes)
        sleepDebtKappa = try container.decodeIfPresent(Double.self, forKey: .sleepDebtKappa) ?? SceneConstants.Forecast.SleepDebt.kappa
        theta = try container.decode(Double.self, forKey: .theta)
        hysteresis = try container.decode(Double.self, forKey: .hysteresis)
        sunnyMinimumWindow = try container.decode(TimeInterval.self, forKey: .sunnyMinimumWindow)
        forecastWindow = try container.decode(TimeInterval.self, forKey: .forecastWindow)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(tauRiseHours, forKey: .tauRiseHours)
        try container.encode(tauDecayHours, forKey: .tauDecayHours)
        try container.encode(a24, forKey: .a24)
        try container.encode(a12, forKey: .a12)
        try container.encode(phi12OffsetHours, forKey: .phi12OffsetHours)
        try container.encode(w0, forKey: .w0)
        try container.encode(tauWHours, forKey: .tauWHours)
        try container.encode(e0LongOrHard, forKey: .e0LongOrHard)
        try container.encode(e0General, forKey: .e0General)
        try container.encode(tauEMinutes, forKey: .tauEMinutes)
        try container.encode(sleepDebtKappa, forKey: .sleepDebtKappa)
        try container.encode(theta, forKey: .theta)
        try container.encode(hysteresis, forKey: .hysteresis)
        try container.encode(sunnyMinimumWindow, forKey: .sunnyMinimumWindow)
        try container.encode(forecastWindow, forKey: .forecastWindow)
    }
}
