## Task 5：微生命——寿命表、k、行为当量、截断与粒度、28 天均值、位置阶梯、SRI

**目标**：规格 6.6 的日更微生命及其不确定性区间，规格 10.1 的位置阶梯（画面版 0–4,000 步线性过渡），SRI 的 7 天窗定义与 4 周平滑。

**Files**
- `Sources/VitalsCore/StatusTier.swift`、`Sources/VitalsCore/MicrolifeLadder.swift`（先于 Task 4 落）
- `Sources/AgeEngine/LifeTable.swift`、`MicrolifeConverter.swift`、`DailyMicrolives.swift`、`DailyMicrolifeSettler.swift`、`MicrolifeLadderBuilder.swift`、`SleepRegularityIndex.swift`、`AgeParameters+Microlife.swift`、`Resources/LifeTables.json`（`Package.swift` 加 `resources: [.process("Resources")]`）

**Interfaces**

Consumes：Task 3 的 `RetentionSet`、`BaselineAgeCalculator.shrinkage(ageYears:)`；`UserProfile`、`Sex`；`SleepRecord`、`ContextLabel`（VitalsCore）。

Produces：
```swift
// VitalsCore
public enum StatusTier: Int, Sendable, Codable, CaseIterable { case recover = 0, care = 1, steady = 2, go = 3 }   // 与 DailySettlement.statusTier 同编码
public struct MicrolifeLadder: Sendable, Equatable, Codable {
    public let sleepMicrolives: Double        // ML_sleep(昨夜)；未知按睡够 = 0
    public let sleepMinimum: Double           // ML_sleep(<6 h)
    public let stepKnots: [Double]            // 升序，画面版：[0, 4000, 6000, 8000, 10000]（≥60 岁整体 −2000 且首点 0）
    public let microliveKnots: [Double]       // 与 stepKnots 等长
    public init(sleepMicrolives: Double, sleepMinimum: Double, stepKnots: [Double], microliveKnots: [Double])
    public func stepMicrolives(atSteps steps: Double) -> Double      // 分段线性，两端封顶
    public var minimum: Double { get }        // sleepMinimum + microliveKnots.first
    public var maximum: Double { get }        // 0 + microliveKnots.last（睡够）
    public var stepCap: Double { get }        // stepKnots.last
}

// AgeEngine
public struct LifeTable: Sendable, Equatable, Codable {
    public let region: String
    public let ages: [Int]                    // 0, 5, …, 100
    public let maleRemaining: [Double]; public let femaleRemaining: [Double]
    public func remainingLifeExpectancy(sex: Sex, ageYears: Double) -> Double   // 线性插值，越界取端值
    public static func bundled(region: String) throws -> LifeTable               // 找不到 region 抛错；调用方回退 "WORLD"
    public static let fallbackRegion = "WORLD"
}
public enum MicrolifeConverter {
    public static func k(ageYears: Double, sex: Sex, lifeTable: LifeTable) -> Double
    public static func stepsYears(steps: Double, ageYears: Double) -> Double       // 表值（未乘 r·w），结算版：≤4000 常数
    public static func sleepYears(totalSleepTime: TimeInterval) -> Double          // <6 h +1.3；其余 0
    public static func behaviorDeltaYears(steps: Double?, totalSleepTime: TimeInterval?, ageYears: Double, retention: RetentionSet) -> Double   // Σ r·w·years，缺失项记 0
    public static func microlives(deltaYears: Double, k: Double) -> Double         // −k × Δ，截断 ±5
    public static func displayGranule(_ microlives: Double) -> Double              // 0.5 粒度，half away from zero
}
public struct DailyMicrolives: Sendable, Equatable, Codable {
    public let value: Double; public let lower: Double; public let upper: Double   // 中心 (r mid, b 0.09)；区间 = r 低/高 × b 两端四角，已 ×(−k) 与截断
    public let sleepComponent: Double; public let stepsComponent: Double            // 未截断，微生命
    public let isEvaluable: Bool     // TRAVEL → false（不计入 28 天）
    public let isPartial: Bool       // 步数或睡眠缺失
}
public enum DailyMicrolifeSettler {
    public static func settle(steps: Double?, totalSleepTime: TimeInterval?, labels: Set<ContextLabel>, profile: UserProfile, lifeTable: LifeTable) -> DailyMicrolives
    public static func rollingMean28(_ days: [DailyMicrolives]) -> Double?         // 输入按日期升序、最多 28 条；可评估 ≥14 条才给
}
public enum MicrolifeLadderBuilder {
    public static func ladder(profile: UserProfile, lifeTable: LifeTable, totalSleepTime: TimeInterval?) -> MicrolifeLadder
}
public enum SleepRegularityIndex {
    /// 8 个连续当地日（7 对）的分钟级同态比例：SRI = 200·p − 100。有效日 = 有非小睡记录；有效日 <5 → nil。
    public static func weekly(sleeps: [SleepRecord], weekEnding: Date, calendar: Calendar) -> Double?
    public static func smoothed(weekly: [Double]) -> Double?                        // 最近 4 个非 nil 周均值，<4 → nil；截断 [60, 95]
}
```

**常量表（`AgeParameters.Microlife`，规格 6.6、10.1、15）**

| 常量 | 值 |
|---|---|
| `minutesPerMicrolife` / `microlivesPerYear` | 30 / 17,532 |
| `daysPerYear` | 365.25 |
| `dailyCap` / `displayGranule` | ±5 / 0.5 |
| `steps.knots`（<60 岁，岁当量） | ≤4,000 +2.2；6,000 0；8,000 −1.7；≥10,000 −2.8 |
| `steps.over60Shift` | **裁定** −2,000 步（平台点下移到 6,000–8,000：≤2,000 +2.2；4,000 0；6,000 −1.7；≥8,000 −2.8；与规格 8.2 动作 A ≥60 岁目标 6,000 一致） |
| `steps.over60Age` / `steps.w` / `steps.r` | 60 / 0.5 / 0.50（0.3–0.6） |
| `sleep.shortThreshold` / `sleep.shortYears` / `sleep.w` / `sleep.r` | 6 h / +1.3（已含 0.5 反向因果折扣）/ 0.4 / 0.85（0.85–0.85） |
| `sleep.longThreshold` | 8.5 h（第一版 0，常量保留） |
| `sedentary.w` | 0 |
| `rollingWindowDays` / `rollingMinimumEvaluable` | 28 / **裁定** 14 |
| `Scene.zeroStepYears` | +3.0（画面版 0 步当量，只进阶梯） |
| `SRI.windowDays` / `SRI.minimumValidDays` / `SRI.smoothingWeeks` / `SRI.clamp` | 7 / 5 / 4 / 60...95 |
| `LifeTables.json` | 区域 `CN`、`US`、`JP`、`GB`、`WORLD`；来源 WHO GHE 2021 / 各国统计局最新完整寿命表，URL 与年份写在 JSON 的 `source` 字段；**校验值**：`WORLD`/`CN` 男 35 岁 RLE ≈ 45 年 |

**核心规则**
- `k = 17,532 × s(age) / (RLE × 365.25)`；校验 35 岁男 RLE 45 → 1.0667。
- `DailyMicrolives`：中心 = microlives(Δ(r mid, b 0.09))；四角 (r ∈ {low, high}) × (b ∈ {0.085, 0.10}) 各算一次 × (−k) 后取 [min, max] 再截断 ±5；`sleepComponent`/`stepsComponent` 各自 = −k × r·w·years（未截断）。TRAVEL → `isEvaluable = false` 但数值照算。
- **阶梯**：`microliveKnots[i] = −k × r_steps × w_steps × years_i`，其中 years 序列画面版为 [+3.0, +2.2, 0, −1.7, −2.8]（≥60 岁 knots 平移）；`sleepMicrolives = −k × r_sleep × w_sleep × sleepYears(TST)`（TST nil → 0）；`sleepMinimum` 同式取 <6 h。**数学事实**：u = (ML − min)/(max − min) 里 k 是公因子，u 与年龄性别无关（规格 10.1 写"35 岁男 k ≈ 1.07"只是举例）；阶梯仍带 k，因为 `stepMicrolives` 也被 Task 9 的走动段位移与 Task 11 的结算复用。
- 黄金 u（Task 8 用，这里先在阶梯层钉 ML）：睡够 0 步 → u 0.234；4,000 → 0.339；6,000 → 0.630；8,000 → 0.855；10,000 → 1.0；短睡 0 步 → 0。
- **SRI**：状态 s(d, m) = 落在任一 `SleepRecord`（含小睡）[start, end) 内为 asleep；每对 (d, d+1) 只在两日都有效时计入分母；`weekly` 的日边界按 `calendar`（当地）。注：API 只给整段区间、不给夜内醒段，SRI 会略高估；方法页写明。

**测试清单**
- `k 校验 35 岁男 RLE 45 年 ≈ 1.07` — 容差 0.01。
- `k 在 25 岁与 45 岁落在原文 ±20% 区间` — 用内置表。
- `寿命表插值单调且女性不低于男性` — 每 5 岁点检查。
- `找不到区域抛错` —。
- `步数当量结算版在 0–4000 为常数、≥10000 封顶` —。
- `≥60 岁阶梯整体左移 2000 步` — 6,000 步 = <60 岁的 8,000 步。
- `短睡 +1.3、6–8.5 h 为 0、长睡为 0` —。
- `单日截断 ±5 与 0.5 粒度` — 含负数 half-away。
- `四角区间包含中心且经截断` —。
- `TRAVEL 日不可评估但数值仍算` —。
- `28 天均值只计可评估日且不足 14 天为 nil` —。
- `阶梯黄金 ML 与 u 六点` — 用 (ML − min)/(max − min) 在测试里算 u。
- `阶梯的 u 与年龄性别无关` — 25 岁女与 65 岁男（<60 与 ≥60 段分开比）在同 knots 下 u 相等。
- `TST 缺失时阶梯睡眠项为 0` —。
- `SRI 完全规律为 100、完全随机接近 0` — 合成 8 天。
- `SRI 有效日 <5 为 nil、缺一对只缩分母` —。
- `SRI 4 周平滑与截断 [60, 95]` —。
- `Codable 往返（阶梯、日微生命）` —。

**变异验证**
1. 把阶梯首点 +3.0 改回 +2.2 → 黄金 u 的"睡够 0 步 0.234"红（会变成 0.29）。
2. 把 `rollingMean28` 的可评估过滤去掉 → TRAVEL 测试红。

**提交信息**：`feat(age): 微生命换算——寿命表 k、步数与短睡当量、截断粒度、28 天均值、画面位置阶梯与 SRI`

---

