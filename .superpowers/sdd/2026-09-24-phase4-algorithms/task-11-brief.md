## Task 11：精神预报自评校准（规格 10.3；阶段 3 附录 A「例程阶段 4」）

**目标**：规格 10.3「≥ 40 条自评后，在 θ ∈ [0.25, 0.45]、A₁₂ ∈ [0.04, 0.16]、E₀ ∈ [0, 0.4] 的网格上取与自评 Spearman 相关最高的组合，每 4 周重跑一次，参数每次最多移动网格一步」。网格与节拍常量已在 `SceneConstants.Forecast.Calibration`，例程没做，`SceneService` 三处写死 `.initial`。

**裁定**
- **相关的对象是天气档，不是连续的 R**：R 与 θ 无关，拿 R 算 Spearman 时 θ 不可识别；天气档（晴 0 / 多云 1 / 雨 2）同时依赖 θ、A₁₂、E₀。目标 = ρ(自评, −天气档)，即雨越多自评越低时最大。并列用中位秩（Pearson on mid-ranks）。
- 天气档按参考时刻取：从起床用候选参数跑 `WeatherForecaster.timeline`，取参考时刻生效的那一档（滞回由此正确体现）。
- 标签：会话结束自评时落 `forecastLabel` 事件 {参考时刻 = 会话结束, 自评, 当时场景用的 `ForecastInputs`}。没有预报输入（无主睡眠且无心率）不落。以后的分段自评（Task 8 `segmentRated`）同样落，参考时刻 = 该读段结束。
- 一步 = 每个参数 ∈ {当前 − 步, 当前, 当前 + 步} ∩ 网格，≤ 27 个候选；取 ρ 最大者，严格更大才移动，并列保持当前（再取移动总步数少者、再按 (θ, A₁₂, E₀) 字典序）。
- 用最近 26 周的标签（≥ 40 条才跑）；每 4 周跑一次（`WeeklyJob.everyWeeks = 4`）。τ、φ₂₄、W 不参与（规格）。
- 校准结果存 SharedDefaults `"forecast.calibration"`，每次运行落 `forecastCalibration` 事件；widget 不受影响（天气时间线由 app 预算进快照）。

**Files**
- `Sources/SceneEngine/ForecastCalibration.swift`（新）、`SceneEngine.swift`（3.2.0）
- `Sources/AppCore/SceneService.swift`（`forecastParameters` 注入、`currentForecastInputs()`）、`FocusSessionService.swift`（自评时落标签）、`ForecastCalibrationJob.swift`（新）

**Interfaces**

Consumes：`WeatherForecaster.timeline(from:until:step:inputs:parameters:)`、`Weather`、`ForecastInputs`、`ForecastParameters`、`SceneConstants.Forecast.{timelineStep, Calibration}`、Task 10 `WeeklyJob`。

Produces：
```swift
// SceneEngine
public struct ForecastLabel: Sendable, Equatable, Codable {
    public let referenceTime: Date
    public let rating: Int
    public let inputs: ForecastInputs
}
public struct ForecastCalibrationRun: Sendable, Equatable, Codable {
    public let ranAt: Date
    public let labels: Int
    public let from: ForecastParameters
    public let to: ForecastParameters
    public let rhoFrom: Double?
    public let rhoTo: Double?
}
public struct ForecastCalibrationState: Sendable, Equatable, Codable {
    public var parameters: ForecastParameters
    public var lastRunAt: Date?
    public static let initial: ForecastCalibrationState   // parameters = .initial
}
public enum ForecastCalibrator {
    public static let labelWindowWeeks = 26
    public static func weatherOrdinal(label: ForecastLabel, parameters: ForecastParameters) -> Int?
    public static func spearman(_ x: [Double], _ y: [Double]) -> Double?     // 任一侧零方差 → nil
    public static func objective(labels: [ForecastLabel], parameters: ForecastParameters) -> Double?
    public static func step(state: ForecastCalibrationState, labels: [ForecastLabel], now: Date) -> (state: ForecastCalibrationState, run: ForecastCalibrationRun?)
}
// AppCore
extension SceneService {
    /* init 末尾加 */ forecastParameters: @escaping @Sendable () -> ForecastParameters = { .initial }
    public func currentForecastInputs() async -> ForecastInputs?
}
public struct ForecastCalibrationJob: WeeklyJob { /* id "forecastCalibration"，everyWeeks 4 */ }
```

**测试清单**
- `Spearman：无并列时等于秩相关黄金值；并列用中位秩`
- `Spearman：一侧零方差返回 nil`
- `天气档：同一输入 θ 降低时雨不减少（单调）`
- `天气档：从起床跑时间线取参考时刻那一档（滞回生效）`
- `少于 40 条不跑`
- `距上次不足 28 天不跑`
- `每个参数最多移动一步且不出网格`
- `并列保持当前参数`
- `按已知 θ*、A₁₂* 生成的合成标签：多轮后落到真值的邻格内`
- `τ、φ₂₄、W 前后不变`
- `自评时落 forecastLabel；没有预报输入时不落`
- `SceneService 用校准后的参数出天气时间线`

**变异验证**：1. 允许一次两步 → 「最多一步」红。2. 目标改用连续 R → 合成收敛测试在 θ 上红。

**提交信息**：`feat(scene): 精神预报自评校准——四周一次、≥ 40 条、θ / A₁₂ / E₀ 邻格搜索取与自评 Spearman 最高者，每次最多一步`

---

