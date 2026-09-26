## Task 6：SceneEngine——两过程精神预报与天气时刻表

**目标**：规格 10.3 的 R(t) = S + C + W + E，三档天气带滞回，当日转换时刻一次算出。

**Files**
- `Sources/SceneEngine/SceneEngine.swift`、`Calendar+Scene.swift`、`SceneConstants.swift`、`SceneConstants+Forecast.swift`、`SleepEpisode.swift`、`ForecastInputs.swift`、`ForecastParameters.swift`、`Weather.swift`、`WeatherTransition.swift`、`TwoProcessModel.swift`、`WeatherForecaster.swift`
- `Tests/SceneEngineTests/ForecastTests.swift`

**Interfaces**

Consumes：无（只依赖 Foundation、VitalsCore）。

Produces：
```swift
public enum SceneEngine { public static let version = "3.0.0" }
extension Calendar { public static func sceneCalendar(offset: TimeInterval) -> Calendar }   // 与 ModelEngine 的 deterministic 同定义
public struct SleepEpisode: Sendable, Equatable, Codable { public let start: Date; public let end: Date; public init(start: Date, end: Date) }
public struct ForecastInputs: Sendable, Equatable, Codable {
    public let episodes: [SleepEpisode]              // 最近 7 个周期的睡眠段（含小睡），按 start 升序
    public let wakeTime: Date                        // 今晨起床；来源见 usesSteadyStateStart
    public let habitualWakeSecondsOfDay: TimeInterval  // 28 日中位主睡眠 end 的当地钟点
    public let lastWorkoutEnd: Date?
    public let timezoneOffset: TimeInterval
    public let usesSteadyStateStart: Bool            // wakeTime 来自 Apple 首个心率样本 → S₀ 取稳态
    public init(...)
}
public struct ForecastParameters: Sendable, Equatable, Codable {
    public var tauRiseHours, tauDecayHours, a24, a12, phi12OffsetHours, w0, tauWHours, e0, tauEMinutes, theta, hysteresis: Double
    public var sunnyMinimumWindow: TimeInterval, forecastWindow: TimeInterval
    public static let initial: ForecastParameters
}
public enum Weather: String, Sendable, Codable, CaseIterable { case clear, cloudy, rain }
public struct WeatherTransition: Sendable, Equatable, Codable { public let at: Date; public let weather: Weather }
public enum TwoProcessModel {
    public static func homeostaticAtWake(inputs: ForecastInputs, parameters: ForecastParameters) -> Double     // S₀
    public static func components(at t: Date, inputs: ForecastInputs, s0: Double, parameters: ForecastParameters) -> (s: Double, c: Double, w: Double, e: Double)
    public static func resistance(at t: Date, inputs: ForecastInputs, s0: Double, parameters: ForecastParameters) -> Double
}
public enum WeatherForecaster {
    public static func weather(at now: Date, previous: Weather?, inputs: ForecastInputs, s0: Double, parameters: ForecastParameters) -> Weather
    /// 从 start 到 end 每 step 求值一次，滞回状态沿时间推进，只输出变化点（首点总输出）。
    public static func timeline(from start: Date, until end: Date, step: TimeInterval, inputs: ForecastInputs, parameters: ForecastParameters) -> [WeatherTransition]
}
```

**常量表（`SceneConstants.Forecast`，规格 10.3、15）**

| 常量 | 值 | 状态 |
|---|---|---|
| `tauRiseHours` / `tauDecayHours` | 18.2 / 4.2 | 固定 |
| `steadyStateS0` / `steadyWakeHours` / `steadySleepHours` / `recursionCycles` | 0.09 / 16 / 8 / 7 | 固定 |
| `a24` / `a12` | 0.18 / 0.08 | 待校准（阶段 4） |
| `phi24OffsetHours` / `phi12OffsetHours` | −2 / +9.5 | 固定 / 待校准 |
| `w0` / `tauWHours` | 0.30 / 0.5 | 固定 |
| `e0` / `tauEMinutes` | 0.20 / 60 | 待校准 |
| `theta` / `hysteresis` | 0.33 / 0.02 | 待校准 |
| `sunnyMinimumWindow` / `forecastWindow` | 90 min / 3 h | 固定 |
| `timelineStep` | 5 min（**裁定**：与桶长一致） | |
| `Calibration.minimumRatings` / `thetaGrid` / `a12Grid` / `e0Grid` / `intervalWeeks` / `maxStepsPerRun` | 40 / 0.25…0.45 步 0.02 / 0.04…0.16 步 0.02 / 0…0.4 步 0.05 / 4 / 1（常量在本阶段落地；校准例程阶段 4） | |

**核心规则**
- **S 递推**：起点 = 第一段 episode 之前 7×24 h 处 S = 0.09；把 [起点, wakeTime] 按 episodes 切成醒/睡交替段，醒段 S = 1 − (1 − S_prev)·exp(−Δt/τ_r)，睡段 S = S_prev·exp(−Δt/τ_d)（小睡同睡段）；某周期没有任何记录（>36 h 无 episode）按 16 h 醒 / 8 h 睡补齐。`usesSteadyStateStart` → 直接 S₀ = 0.09。
- **C**：φ₂₄ = 当地当日 `habitualWakeSecondsOfDay` − 2 h；φ₁₂ = φ₂₄ + 9.5 h；C = a24·cos(2π(t − φ₂₄)/24 h) + a12·cos(2π(t − φ₁₂)/12 h)。单日起床早晚不动相位；TRAVEL 相位过渡是阶段 5。
- **W** = w0·exp(−(t − wake)/τ_W)；**E** = e0·exp(−(t − lastWorkoutEnd)/τ_E)，t ≥ 结束时刻，无运动 0。
- **三档**：雨进入 R ≥ θ + h，退出 R < θ − h（状态量 `previous`）；晴 = 非雨且 max_{[now, now+90 min]} R < θ − h（同一 5 分钟栅格求值）；多云 = 其余。规格 10.3 的"预报窗 3 h"在判定表里没有独立作用（"其余"已覆盖）；作为常量保留，供 Task 12 的 Live Activity 内容状态携带未来 3 h 内的转换条目。
- 黄金算例（35 岁、习惯起床 07:00、昨夜 8 h、无运动，两位小数）：10:00 0.22（晴）→ 12:00 0.28（多云）→ 14:30 0.34（雨）→ 16:30 0.32（多云）→ 20:00 0.35（雨）→ 22:00 0.50。昨夜 5 h：14:30 0.40，首次入雨 11:30–12:00。习惯起床 09:00：所有转换时刻 +2 h。

**测试清单**
- `16/8 h 稳态递推收敛到 S₀ 0.09 ±0.005` — 7 周期。
- `S_bed 在稳态为 0.62、5 h 睡后 S₀ 0.19、3 h 后 0.31` — 容差 0.01。
- `缺记录周期按 16/8 补齐后与稳态相同` —。
- `小睡按睡眠段衰减` — 有无小睡 S₀ 不同且方向正确。
- `usesSteadyStateStart 直接取 0.09` —。
- `C 的两个相位由习惯起床时刻决定` — φ₂₄、φ₁₂ 峰值时刻断言。
- `无运动时 E 恒为 0；运动后 60 分钟衰减到 e⁻¹` —。
- `黄金算例六个时刻的 R` — 容差 0.01。
- `黄金算例天气序列 晴→多云→雨→多云→雨` — 转换时刻 ±10 分钟。
- `睡眠越少低谷越早越深` — TST 8 → 5 → 3 首次入雨单调提前、14:30 的 R 单调升高。
- `起床越晚低谷越晚` — 习惯 07:00 → 09:00 全部转换时刻整体 +2 h ±5 分钟。
- `滞回下同一输入不产生 5 分钟内的来回切换` — 在 θ 附近注入 ±0.01 抖动。
- `晴需要未来 90 分钟都低于 θ−h` — 85 分钟后越阈 → 多云。
- `timeline 只输出变化点且首点总输出` —。
- `两次求值逐位相同` — 确定性。
- `ForecastInputs / Parameters Codable 往返` —。

**变异验证**
1. 把小睡当醒段 → "小睡按睡眠段衰减"红。
2. 把晴的窗改成 60 分钟 → "85 分钟后越阈 → 多云"红。

**提交信息**：`feat(scene): 两过程精神预报（S/C/W/E）、三档天气滞回与当日时刻表，算例黄金值`

---

