## Task 4：AgeEngine——区间传播、整数滞后、校准中、状态项与四档、周更器、年龄行

**目标**：给出显示用的 Δ 与区间：区间按规格 6.4 的五个来源联合传播，整数显示带滞后，冷启动显示"校准中"，状态项只调区间并给出四档。

**Files**
- `Sources/AgeEngine/AgeInterval.swift`、`AgeIntervalPropagator.swift`、`DisplayLagState.swift`、`IntegerLag.swift`、`CalibrationGate.swift`、`StatusAdjustment.swift`、`StatusItem.swift`、`BaselineAgeEstimate.swift`、`WeeklyAgeUpdater.swift`、`AgeLineFormatter.swift`、`AgeParameters+Status.swift`、`AgeParameters+Display.swift`

**Interfaces**

Consumes：Task 3 全部；`DailyEngineOutput`、`FeatureDailyOutput`、`BandPosition`、`FeatureRow.isDetectorEligible`、`ContextLabel`（ModelEngine / VitalsCore）；`StatusTier`（Task 5 定义于 VitalsCore——**Task 5 先于本任务落 `StatusTier` 与 `MicrolifeLadder` 两个文件**，实现顺序 3 → 5(仅 VitalsCore 两文件) → 4 → 5 其余；本任务 Files 不含它们）。

Produces：
```swift
public struct AgeInterval: Sendable, Equatable, Codable {
    public let lower: Double; public let upper: Double
    public let systematic: ClosedRange<Double>     // b × r 四角的 [min, max]（含收缩与截断）
    public let statisticalHalfWidth: Double        // √Σ(hwHRCI² + hwPosterior²)
    public let biasHalfWidth: Double               // VO2 max 未校准 2.6，否则 0
    public let hypertensionUpperExtension: Double  // 0 或 2
    public var halfWidth: Double { get }           // (upper − lower)/2
}
public enum AgeIntervalPropagator { public static func interval(_ inputs: AgeInputs) -> AgeInterval }
public struct DisplayLagState: Sendable, Equatable, Codable {
    public var displayedDelta: Int?
    public var lastRounded: Int?                   // 上一次周更的 round(Δ)
    public var levelsAtLastChange: [AgeMetric: Double]
    public var weekIndex: Int?                     // 上次周更的 ISO 周序号
    public init()
}
public enum IntegerLag {
    /// 规则见下。返回本次显示整数（可能不变）。
    public static func update(_ state: inout DisplayLagState, delta: Double, levels: [AgeMetric: Double], weekIndex: Int) -> Int
}
public enum CalibrationGate {
    public static func isCalibrating(vo2MaxSamples: Int, scoredNights: Int, sriValidWeeks: Int, walkingSpeedWeeks: Int, daysSinceFirstScored: Int) -> Bool
}
public struct StatusAdjustment: Sendable, Equatable, Codable {
    public let years: Double                       // 合并、截断 ±1.5、×增益、×0.25 之后；正 = 偏老
    public let tier: StatusTier?                   // nil = 不评估
    public static let unavailable: StatusAdjustment
}
public enum StatusItem {
    public static func tier(band: BandPosition, acuteIsYellow: Bool, cusumIsRed: Bool, labels: Set<ContextLabel>, isScored: Bool) -> StatusTier?
    public static func adjustmentYears(output: DailyEngineOutput, row: FeatureRow, intraCorrelation rho: Double) -> Double
    public static func evaluate(output: DailyEngineOutput, row: FeatureRow, intraCorrelation rho: Double) -> StatusAdjustment
    /// 冷启动 6 周后用自身日级 d_t 估个体内 RHR–HRV 相关；配对 <42 或结果非有限 → nil。钳制 [0, 0.9]。
    public static func intraIndividualCorrelation(outputs: [DailyEngineOutput]) -> Double?
}
public struct BaselineAgeEstimate: Sendable, Equatable, Codable {
    public let delta: Double
    public let interval: AgeInterval
    public let displayedDelta: Int?                // nil = 校准中
    public let isCalibrating: Bool
    public let contributions: [MetricContribution]
    public let weekIndex: Int
}
public enum WeeklyAgeUpdater {
    public static func update(_ lag: inout DisplayLagState, inputs: AgeInputs, isCalibrating: Bool, weekIndex: Int) -> BaselineAgeEstimate
}
public enum AgeLineFormatter {
    /// "比实际 −3 岁 (35–39)"；校准中 → "校准中"。区间端点 = actualAge + 区间 ⊕ 当日状态项（单侧）后取整。
    public static func line(actualAgeYears: Int, estimate: BaselineAgeEstimate, statusAdjustment: Double) -> String
}
```

**常量表（`AgeParameters.Status` / `.Display`，规格 6.4、6.5、15）**

| 常量 | 值 |
|---|---|
| `hrvClipLn` / `hrvYearsPerLn` / `hrvCapYears` | 0.5 / 2.5 / 1.25 |
| `rhrYearsPer5bpm` | 0.55（即 0.11 岁/bpm） |
| `defaultIntraCorrelation` / `intraCorrelationMinimumPairs` / `intraCorrelationClamp` | 0.5 / 42 / 0...0.9 |
| `combinedCapYears` / `weight` | 1.5 / 0.25 |
| `observationNoiseSD`（增益用） | lnRMSSD 0.15、sleepRHR 2.0（= 规格 5.6 初值） |
| `zeroedLabels` | {EXOGENOUS, TRAINING, TRANSIENT_IMMUNE}；TRAVEL → tier nil 且 years 0 |
| `Display.lagConsecutiveWeeks` | 2 |
| `Display.mdc95`（累计变化超过即立即改） | vo2Max 3.3；walkingSpeed 0.22；sleepRHR 4.7；sleepRegularity **裁定** 5（= MCID）；systolicBP **裁定** 5 |
| `Display.calibrationExit` | vo2Max ≥3 次、scoredNights ≥21、SRI ≥4 有效周、步速 ≥4 周；**裁定**：VO2 max 与步速的门只在该指标 8 周内有过 ≥1 个样本时生效（无 iPhone 步态数据的用户否则永远校准中），无样本视为"不可用"并标灰 |
| `Display.hrCIHalfWidthRule` | 每指标取 HR CI 两端贡献与中心差的较大者 |

**核心规则**
- **区间**：center 用 (b=0.09, r=mid)。systematic = 四角 {b ∈ {0.085, 0.10}} × {r ∈ {low, high}} 上 `center` 的 [min, max]；statistical：每指标 hw_HRCI = max(|years(HR_hi) − years(HR_mid)|, |years(HR_lo) − years(HR_mid)|)，hw_post = 1.96 × posteriorSD × |r·w·yearsPerUnit|，statisticalHalfWidth = s(age) × √Σ(hw_HRCI² + hw_post²)；bias = 2.6（VO2 max 存在且未校准）；lower = systematic.lower − stat − bias；upper = systematic.upper + stat + bias + hypertension。方法页三来源 = HR CI（stat 的一部分）、重叠（r 角）、Gompertz（b 角），各自可从 `AgeInterval` 字段分离。
- **整数滞后**：候选 = round(Δ)（half away from zero）。改显示当且仅当：(a) `displayedDelta == nil`；或 (b) 候选 ≠ displayed 且 `lastRounded == 候选`（连续两次周更同侧）；或 (c) 任一指标 |level − levelsAtLastChange| > 该指标 mdc95。改后记 `levelsAtLastChange = levels`。每次调用更新 `lastRounded`。
- **状态项**：HRV 项 = −hrvYearsPerLn × clamp(d_t^{lnRMSSD}, ±0.5)（d 取 `features[.lnRMSSD]?.deviationFromLevel`）；RHR 项 = 0.11 × d_t^{sleepRHR} × √(1−ρ²)；合并 clamp ±1.5；增益 g = P/(P + σ²)，P = (lnRMSSD 的 levelInterval 半宽 / 1.645)²，σ = 0.15；years = 0.25 × g × 合并值。带 zeroedLabels 或 `!row.isDetectorEligible` → 0；TRAVEL 或未打分 → `unavailable`。
- **四档**：TRAVEL 或 `!isScored` 或 band == .unavailable → nil；`acuteIsYellow || cusumIsRed` → recover；band == .below → care；band == .above → go；.within → steady。
- **周更器**：估计 center、interval、`IntegerLag.update`；`isCalibrating` 时 `displayedDelta = nil` 且不推进滞后状态。周更节拍与 ISO 周序号由 Task 11 决定，本包只收 `weekIndex`。

**测试清单**
- `区间四角取 min/max 且中心在其内` — 单指标正负偏离两例。
- `统计半宽按平方和合成并乘收缩` — 两指标各 hw 3、4 → 5 × s。
- `VO2 max 未校准加 2.6 偏置、校准后为 0` —。
- `高血压事件只加上界 2` — lower 不变。
- `典型输入的半宽落在 2–3 岁` — 规格 6.4 的"典型"作为回归夹具。
- `整数滞后：单次越过 x.5 不改显示` —。
- `整数滞后：连续两次同侧改显示` —。
- `整数滞后：某指标累计变化超 MDC95 立即改` —。
- `整数滞后：首次显示不需要等待` —。
- `校准中判定四门与 8 周无样本豁免` — 六种组合。
- `HRV 状态项裁剪 ±0.5 ln 且上限 1.25 岁` —。
- `RHR 项乘 √(1−ρ²)` — ρ 0.5 → 0.866。
- `合并截断 ±1.5 再乘增益与 0.25` — 上限 0.375。
- `噪声大时增益趋零` — levelInterval 极窄 vs 极宽。
- `带标签夜状态项为零、TRAVEL 为 unavailable` —。
- `四档映射全表` — 参数化 12 例。
- `个体内相关需要 ≥42 对且钳制` —。
- `年龄行格式"比实际 −3 岁 (35–39)"与校准中` — 正负零三例、端点取整规则。
- `估计与滞后状态 Codable 往返` —。

**变异验证**
1. 把连续同侧条件改成"一次即改" → 两条滞后测试红。
2. 把增益公式改成常数 1 → "噪声大时增益趋零"红。

**提交信息**：`feat(age): 区间五源传播、整数滞后、校准中门、状态项与四档、周更器、年龄行`

---

