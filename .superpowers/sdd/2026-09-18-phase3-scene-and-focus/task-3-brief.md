## Task 3：AgeEngine 核——常量表、HR 表换算、收缩、保留比、截断、一致性检查

**目标**：建 `AgeEngine` 包，把规格 6.2–6.3 的换算做成纯函数，金标准值对拍。

**Files**
- `Sources/AgeEngine/AgeEngine.swift`、`AgeParameters.swift`、`AgeParameters+Metrics.swift`、`AgeParameters+Norms.swift`、`AgeMetric.swift`、`MetricObservation.swift`、`AgeInputs.swift`、`MetricContribution.swift`、`RetentionSet.swift`、`BaselineAgeCalculator.swift`、`RetentionConsistencyCheck.swift`
- `Tests/AgeEngineTests/`

**Interfaces**

Consumes：`UserProfile`、`Sex`（ModelEngine）。

Produces：
```swift
public enum AgeEngine { public static let version = "3.0.0" }
public enum AgeMetric: String, Sendable, Codable, CaseIterable { case vo2Max, sleepRHR, sleepRegularity, walkingSpeed, systolicBP }
public enum RetentionSet: String, Sendable, Codable, CaseIterable { case low, mid, high }
public struct MetricObservation: Sendable, Equatable, Codable {
    public let value: Double          // 指标单位：mL/kg/min、bpm、SRI 分、m/s、mmHg
    public let posteriorSD: Double    // 同单位；SRI 传周间样本 SD/√n，SBP 传 30 日样本 SD/√n
    public let sampleCount: Int
    public let isStale: Bool          // VO2 max ≥4 周无合格样本
    public init(value: Double, posteriorSD: Double, sampleCount: Int, isStale: Bool = false)
}
public struct AgeInputs: Sendable, Equatable, Codable {
    public let profile: UserProfile
    public let metrics: [AgeMetric: MetricObservation]
    public let vo2MaxCalibrationOffset: Double?      // 实验室值 − 同期 Apple 60 日均值；nil → 偏置区间
    public let sleepRHRReferenceOverride: Double?
    public let hasRecentHypertensionEvent: Bool      // 90 日内
    public init(profile: UserProfile, metrics: [AgeMetric: MetricObservation], vo2MaxCalibrationOffset: Double? = nil, sleepRHRReferenceOverride: Double? = nil, hasRecentHypertensionEvent: Bool = false)
}
public struct MetricContribution: Sendable, Equatable, Codable {
    public let metric: AgeMetric
    public let deviation: Double      // value（含校准偏置）− 参照，指标单位，已截断到允许区间
    public let years: Double          // r·w·yearsPerUnit·deviation（未收缩、未截断）
    public let weight: Double; public let retention: Double
    public let isGreyed: Bool         // stale 或缺失 → years = 0
}
public enum BaselineAgeCalculator {
    public static func yearsPerUnit(for metric: AgeMetric, b: Double) -> Double            // ln(HR_unit)/b/unitSize
    public static func reference(for metric: AgeMetric, profile: UserProfile) -> Double
    public static func weight(for metric: AgeMetric, profile: UserProfile) -> Double
    public static func retention(for metric: AgeMetric, set: RetentionSet) -> Double
    public static func shrinkage(ageYears: Double) -> Double
    public static func clampedValue(for metric: AgeMetric, _ value: Double) -> Double
    public static func contributions(_ inputs: AgeInputs, b: Double, retention: RetentionSet) -> [MetricContribution]   // 按 allCases 顺序
    /// s(age) × Σ years，再截断 ±10。
    public static func center(_ inputs: AgeInputs, b: Double = AgeParameters.Gompertz.b, retention: RetentionSet = .mid) -> Double
}
public enum RetentionConsistencyCheck {
    public static func jointRetention(correlation: [[Double]], marginalLnHRPerSD: [Double]) -> [Double]   // R⁻¹β / β，钳制 [0.3, 1.0]；顺序同 AgeMetric.allCases 前四项 + 步数
}
```

**常量表（`AgeParameters`，规格 6.2、6.3、15；核对日期 2026-09-18）**

| 命名空间 | 常量 | 值 |
|---|---|---|
| `Gompertz` | `b` / `bRange` | 0.09 / 0.085...0.10 |
| `Shrinkage` | `byAge` | <45: 1.0；45–54: 0.9；55–64: 0.8；≥65: 0.7 |
| `Clamp` | `totalDeltaYears` | ±10 |
| `Metric.vo2Max` | HR 0.87 / MET（CI 0.84–0.90）；`metPerMLKgMin = 1/3.5`；w 0.6；r mid 0.90（low 0.85, high 1.0）；参照 HUNT 常模（Norms）；截断 [15, 80] mL/kg/min（裁定）；`uncalibratedBiasYears = 2.6`；`staleAfterDays = 28` | |
| `Metric.sleepRHR` | HR 1.12 / +10 bpm（CI **裁定** 1.09–1.17 = Zhang 与 Johansen 两端）；w 0.6；r 0.75（0.65–1.0）；参照 60 男 / 64 女；截断 [40, 90] | |
| `Metric.sleepRegularity` | HR 0.87 / +10 分（CI **裁定** 0.83–0.91）；w 0.5；r 0.85（0.80–0.90）；参照 80；截断 [60, 95] | |
| `Metric.walkingSpeed` | HR 0.88 / +0.1 m/s（CI 0.87–0.90，Studenski 汇总）；w <50 岁 0、50–64 0.3、≥65 0.5；r 0.55（0.50–0.70）；参照 1.3；截断 [0.8, 1.6] | |
| `Metric.systolicBP` | HR 1.4 / +20 mmHg（CI **裁定** 1.2–1.6）；w 0.5；r 1.0（1.0–1.0）；参照 120；≥60 岁再 ×0.75；截断 [90, 200] | |
| `Hypertension` | `upperExtensionYears = 2` | |
| `Correlation.matrix` | 5×5，顺序 vo2Max, sleepRHR, steps, walkingSpeed, sleepRegularity：VO2–RHR 0.30、VO2–步数 0.35、VO2–步速 0.50、VO2–SRI 0.10、RHR–步数 0.20、RHR–步速 0.15、RHR–SRI 0.10、步数–步速 0.30、步数–SRI 0.15、步速–SRI 0.05；对角 1 | |
| `Correlation.marginalLnHRPerSD` | **裁定** SD：VO2 7.0 mL/kg/min（2 MET）、RHR 8 bpm、步数 3,500/日、步速 0.2 m/s、SRI 12 分 → β = ln(HR_unit) × SD/unit | |
| `Correlation.empiricalRetention` | [0.90, 0.75, 0.50, 0.55, 0.85] | |
| `Correlation.tolerance` | 0.2 | |
| `Norms.hunt` | Loe 2013 表 2 按性别 × 十年龄段的 VO2peak 均值；**计划给的是回忆值，实现前对照原文核对**：男 20s 54.4、30s 49.3、40s 46.5、50s 42.4、60s 37.4、70+ 32.7；女 43.0、40.0、37.8、34.0、30.6、27.4；段内按年龄线性插值 | |

换算列黄金值（b = 0.09）：VO2 −1.5474 岁/MET；RHR +0.12592 岁/bpm（+1.26/10 bpm）；SRI −0.15474 岁/分；步速 −14.204 岁/(m/s)；SBP +0.18693 岁/mmHg。

**核心规则**
- `deviation` = clampedValue(value + 校准偏置) − reference；`years` = r × w × yearsPerUnit × deviation；VO2 max 的 deviation 先换成 MET。缺失或 stale 的指标 `years = 0`、`isGreyed = true`。
- `reference(sleepRHR)` 用 `sleepRHRReferenceOverride ?? 按性别默认`。
- `center` = clamp(s(age) × Σ years, ±10)。
- `jointRetention`：β_joint = R⁻¹β_marg（5×5 高斯消元，纯 Swift），r_joint = β_joint/β_marg 钳制 [0.3, 1.0]。这是**测试用**函数，运行时路径不调用。

**测试清单**
- `换算列黄金值对拍` — 五个 yearsPerUnit 与上表容差 1e-3。
- `Spiegelhalter 金标准 HR 1.3 在 b 0.10 下为 2.62 岁` — 容差 0.005。
- `收缩系数四段与边界` — 44.99 → 1.0、45 → 0.9、64.99 → 0.8、65 → 0.7。
- `Pang & Hanley 上界性质：同一 HR 在 70 岁的年数是 40 岁的 0.7 倍` — 收缩作用在总和上。
- `保留比三集合逐值回归` — 五指标 × 三集合 15 个数。
- `HR 表每一个数值的回归` — HR、CI、w、参照、截断逐条钉死（避免阶段 2 审查发现的"只钉三行"）。
- `HUNT 常模男高于女且随年龄单调下降` — 结构性质；数值以核对后的表为准。
- `步速权重按年龄三段` — 49/50/64/65。
- `SBP 在 ≥60 岁乘 0.75` — 59 与 60 对比。
- `全部指标处于有利 1 SD 时总偏移落在预先计算的区间` — 规格 13"版本化常量回归"。
- `总偏移截断 ±10` — 极端输入。
- `缺失与 stale 指标贡献为零且标灰` — 只给 RHR 时结果等于 RHR 单项。
- `contributions 顺序固定为 allCases 顺序` — 字典输入乱序不影响。
- `R⁻¹ 一致性检查：除 sleepRHR 外偏差 ≤ 0.2，sleepRHR 符号翻转被钳到 0.3 并记录` — 规格 6.2 明说 RHR 会翻转，测试把已知偏差集合当回归夹具。
- `AgeInputs 与 MetricContribution Codable 往返` —。

**变异验证**
1. 把 `yearsPerUnit` 的 b 写死 0.10 → 黄金值对拍红、Spiegelhalter 测试仍绿（它显式传 0.10），证明两条测试互补。
2. 把收缩作用在单项而非总和 → 截断与"全部有利 1 SD"测试至少一条红（区间预先按总和收缩算）。

**提交信息**：`feat(age): AgeEngine 包——HR 表换算、收缩、保留比、截断与 R⁻¹ 一致性检查，金标准对拍`

---

