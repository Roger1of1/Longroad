## Task 2：ModelEngine 补丁——校准夜不进检测器；女性用户急性层与月经锚点

**目标**：`user_calibrating` 的夜只入滤波不进任何检测器（承接第 3 条）；女性用户黄体期不再让 CUSUM 每月红一次（承接第 4 条），月经相位改用 HealthKit 真实锚点。

**Files**
- `Sources/VitalsCore/ContextLabel.swift`（加 `.luteal = "LUTEAL"`）
- `Sources/ModelEngine/FeatureRow.swift`（加 `isDetectorEligible`）、`RobustBaseline.swift`、`BaselineOptions.swift`（新）、`AcuteRuleEngine.swift`、`SWCBand.swift`、`EngineRunner.swift`、`CovariateBuilder.swift`、`MenstrualAnchor.swift`（新）、`EngineParameters+Baseline.swift`、`EngineParameters+AcuteRules.swift`、`ModelEngine.swift`（版本 2.1.0）
- `Sources/Ingestion/ContextLabelSequencer.swift`、`Sources/Ingestion/FeatureRowBuilder.swift`
- `Sources/HealthKitSource/HealthKitSource.swift`（`menstrualPeriodStarts`）、`HealthQuerying.swift`

**Interfaces**

Consumes：`FeatureRow`、`RobustBaseline.assess(rows:at:labelOverrides:)`、`AcuteRuleEngine.step(_:dayIndex:baseline:row:previousRow:)`、`SWCBand.step(_:rows:at:labelOverrides:)`、`UnivariateCUSUM.step(_:residual:thresholdMultiplier:dayIndex:)`、`EngineRunner.advance(_:rows:at:)`、`CovariateBuilder.regressors(rows:at:profile:)`、`ContextLabelSequencer.labels(...)`、`UserProfile`。

Produces：
```swift
// VitalsCore
extension ContextLabel { case luteal = "LUTEAL" }   // suppressesLevelUpdate false；pausesActionTriggerCounting false

// ModelEngine
extension FeatureRow {
    /// isScored && !isCalibrating。基线窗成员、CUSUM 喂入、R1–R4 当夜观测、SWC 窗、校准残差都只看它；DLM 仍照常入滤波（×4 噪声）。
    public var isDetectorEligible: Bool { get }
}
public struct BaselineOptions: Sendable, Equatable {
    public let skinTempScaleFloor: Double          // 女性 0.3 °C，否则 0
    public let stratifyByLuteal: Bool
    public let channels: Set<AcuteChannel>         // 只算这些通道（校准重算传 [.sleepRHR]）
    public init(skinTempScaleFloor: Double = 0, stratifyByLuteal: Bool = false, channels: Set<AcuteChannel> = Set(AcuteChannel.allCases))
    public static let standard: BaselineOptions
    public static func forProfile(_ profile: UserProfile) -> BaselineOptions
}
extension RobustBaseline {
    public static func assess(rows: [FeatureRow], at t: Int, labelOverrides: [Int: ContextLabel] = [:], options: BaselineOptions) -> BaselineAssessment?
}
public struct MenstrualAnchor: Sendable, Equatable, Codable {
    public let periodStarts: [Date]                // 升序
    public let cycleLengthDays: Double
    public init(periodStarts: [Date], cycleLengthDays: Double)
    /// 最近一次不晚于 `date` 的经期起点算起的相位 [0, 2π)；无锚点 nil。
    public func phase(at date: Date) -> Double?
    public func isLuteal(at date: Date) -> Bool     // 相位 ∈ [π, 2π)
}
extension CovariateBuilder {
    public static func regressors(rows: [FeatureRow], at t: Int, profile: UserProfile, anchor: MenstrualAnchor?) -> Regressors   // anchor 非 nil 时相位来自锚点；否则沿用 dayIndex 占位
}
extension EngineParameters.Baseline {
    public static let femaleSkinTempScaleFloor: Double = 0.3          // 规格 7.1；仅 sex == .female
    public static let lutealWindowStartDays: Int = 49                  // 裁定值，规格未给：约 1.75 个周期，凑够 ≥10 个同相位夜
    public static let lutealMinimumValidNights: Int = 10               // 同 R-1-3
}
extension EngineParameters.AcuteRules { public static let contextLabels: Set<ContextLabel> /* 加 .luteal */ }
extension EngineSnapshot { public var anchor: MenstrualAnchor? }        // Codable 布局加一个可选字段；老 JSON 解出 nil

// HealthKitSource
extension HealthKitSource { public func menstrualPeriodStarts(from: Date, to: Date) async throws -> [Date] }   // menstrualFlow 非 none 的日，连续日合并为一次经期，取首日

// Ingestion
extension ContextLabelSequencer {
    public static func labels(rows: [FeatureRow], at t: Int, anchor: MenstrualAnchor?, calendar: Calendar) -> Set<ContextLabel>   // 原参数 + anchor；anchor.isLuteal(rows[t].cycleStart) → .luteal
}
```

**核心规则**
- **校准夜**：`RobustBaseline` 窗内只计 `isDetectorEligible` 的夜；`EngineRunner` 对 `!isDetectorEligible` 的行给 CUSUM 传 `residual: nil`、给 `AcuteRuleEngine` 传一份四个清晨字段置 nil 的 row 副本（状态机看到"缺观测"）、SWC 的 7 日均值与建立窗剔除它、校准残差集合剔除它。DLM 路径不变（×4 噪声）。
- **黄体期分层基线**：row t 带 LUTEAL 且 `stratifyByLuteal` → 窗改为 `rows[t−49...t−7]` 里同为 LUTEAL 且合格的夜；≥10 夜用分层窗，否则退回标准窗并由 R0（LUTEAL 已入 `contextLabels`）把确认层阈值 ×1.5。`stratifyByLuteal = profile.sex == .female && profile.menstrualCycleLengthDays != nil`。
- **皮温下限**：女性用户 z 的分母 `max(1.4826 × MAD, 0.3)`。
- **锚点**：`EngineService` 在建行前查 HealthKit 最近 180 天经期起点，构造 `MenstrualAnchor`；`cycleLengthDays` 取 `profile.menstrualCycleLengthDays`。锚点存进快照；锚点变化不触发重放（相位项 β 会自然吸收）。
- 版本升 2.1.0，全量重放一次。

**测试清单**
- `校准夜不进基线窗的有效夜计数` — 15 夜里 6 夜校准 → 有效 9 → nil。
- `校准夜 CUSUM 收到 nil 残差且统计量不变` — 整段校准期统计量恒等。
- `校准夜 R2 连续夜计数不累积` — 两夜高 RHR 中夹一校准夜不构成 ≥2 夜。
- `校准夜不进 SWC 的 7 日均值` — 有效夜数少一。
- `校准夜仍照常更新 DLM` — 水平变化非零且噪声 ×4。
- `LUTEAL 夜用同相位窗且 ≥10 夜时不触发 R2` — 合成黄体期 +3 bpm 序列全程 verdict none。
- `同相位夜不足 10 时退回标准窗并 ×1.5 阈值` — thresholdMultiplier == 1.5。
- `女性皮温 z 分母不低于 0.3` — MAD 极小的合成序列。
- `男性档案 options 不分层不设下限` — `forProfile` 对男性等于 standard。
- `锚点相位在经期起点为 0、半周期为 π` — 以及跨两次经期取最近的一次。
- `锚点存在时协变量相位来自锚点` — 与 dayIndex 占位的结果不同。
- `channels 只含 sleepRHR 时不算皮温去趋势` — 用计时或调用计数替身证明省算。
- `快照 JSON 无 anchor 字段仍可解码` — 向后兼容。
- `2.1.0 与 2.0.0 在无校准夜无女性序列上逐位相同` — 补丁不改无关路径。
- `重放确定性（含 LUTEAL 与校准夜）` — 两次重放状态 `==`，Codable 往返 `==`。

**变异验证**
1. 把 `isDetectorEligible` 改成 `isScored` → 前四条测试至少三条红。
2. 把分层窗起点 49 改成 21 → "≥10 夜时不触发 R2"红（同相位夜不足退回标准窗，合成序列触发）。

**提交信息**：`fix(engine): 校准夜不进检测器；女性用户黄体期分层基线、皮温下限与 HealthKit 月经锚点（ModelEngine 2.1.0）`

---

