## Task 5：δ_level 第 12 周重选（ModelEngine 2.6.0）

**目标**：规格 5.1 / 14「12 周后在 0.95–0.98 网格按一步预测对数似然重选 δ_level」。`EngineParameters.FeatureModel.levelDiscountGrid` 与 `ColdStart.discountReselectionWeek` 已在，`DLMStep.logPredictiveDensity` 无消费方。

**裁定**
- 网格 G = {0.95, 0.96, 0.97, 0.98}（规格只给区间，步长 0.01）。
- 只重选 `.level` 块：lnRMSSD、respiratoryRate、skinTemp、spo2、steps、standHours、sleepOnsetShift、totalSleepTime。**趋势块（sleepRHR、vo2Max、walkingSpeed）不重选**：它们的折扣是阶段 2 裁定的 `trendDiscount`，不是规格的 δ_level；长期层 8 周检验的误报率（Task 1）是在固定 0.97 下校的，按人改趋势折扣会让那次回放失效。Mac 工具在真实数据上算趋势特征的 ℓ(δ) 曲线供以后裁定（校准清单第 3 条）。
- **影子滤波器而不是事后回放**：从第 0 天起，每个重选键对 G∖{0.97} 各跑一个影子 `FeatureFilterState`，喂与主滤波器完全相同的输入（改标后的行、协变量、`cusumFrozen`、lnRMSSD 第 15 夜替换、硬件更换计数）。选定当天把选中的影子状态整体换入 → 该键的状态与「从第 0 天起就用选定 δ」逐位相同；不需要保存历史的冻结信号（DLM 水平冻结依赖当天的 CUSUM，事后回放拿不到）。
- 选择判据：ℓ_k(g) = 燃烧期后贡献步的 Σ logPredictiveDensity（Student-t 一步预测密度，用原始残差）。燃烧期 = 前 14 个贡献步（先验主导，δ 之间的差异来自先验而非动态）。贡献步 < 42 → 保持 0.97。否则 g* = argmax ℓ；只有 ℓ(g*) − ℓ(0.97) ≥ 1.0 nat（对数贝叶斯因子；Kass & Raftery 1995「positive」下界 2 ln BF = 2）才换，否则保持 0.97。argmax 并列取最接近 0.97、再取较大者。
- 一次性：选定后丢弃影子。冷启动重置（>60 天缺失）→ 选择状态回初值、已选 δ 清空，12 周后重选。
- 成本：选定前每天多 24 个小滤波器步（8 键 × 3），快照多 24 份 `FeatureFilterState`；选定后归零。

**Files**
- `Sources/ModelEngine/DiscountSelection.swift`（新：`DiscountSelectionState`、`ShadowFilter`、`DiscountReselector`、`DiscountChoice`、`DiscountReselection`）
- `FeatureModelSpecs.swift`（`spec(for:profile:levelDiscount:)`）、`EngineRunContext.swift`（按快照的 δ 建模型、选定时重建）、`EngineRunner.swift`（第 6 步影子与选定）、`EngineSnapshot.swift`（字段、`resetColdStart`）、`DailyEngineOutput.swift`（字段）、`EngineParameters+FeatureModel.swift`、`ModelEngine.swift`（2.6.0）
- `Sources/Ingestion/EngineService.swift`（选定日落 `discountReselection` 事件）

**Interfaces**

Consumes：`FeatureFilter.step`（含内部 `DLMModel` 重载）、`DLMStep.logPredictiveDensity`、`FeatureFilterState`、`EngineRunContext`、`EngineParameters.ColdStart.discountReselectionWeek`、`snapshot.firstScoredDay`、`EngineCheckpoint`。

Produces：
```swift
public struct ShadowFilter: Sendable, Equatable, Codable {
    public let levelDiscount: Double
    public var state: FeatureFilterState
    public var logLikelihood: Double
    public var contributingSteps: Int        // logPredictiveDensity != nil 的步数（含燃烧期）
}
public struct DiscountSelectionState: Sendable, Equatable, Codable {
    public enum Phase: String, Sendable, Codable { case collecting, selected }
    public var phase: Phase
    public var shadows: [FeatureKey: [ShadowFilter]]      // 按 levelDiscount 升序；selected 后为空
    public var mainLogLikelihood: [FeatureKey: Double]    // 0.97 主滤波器的同口径累计
    public var mainContributingSteps: [FeatureKey: Int]
    public var chosen: [FeatureKey: Double]               // 缺键 = 0.97
    public var selectedAtDay: Int?
    public static func initial(filters: [FeatureKey: FeatureFilterState]) -> DiscountSelectionState
    public func levelDiscount(for key: FeatureKey) -> Double
}
public enum DiscountChoiceReason: String, Sendable, Codable { case selected, notDecisive, insufficient }
public struct DiscountChoice: Sendable, Equatable, Codable {
    public let grid: [Double]
    public let logLikelihoods: [Double]      // 燃烧期后
    public let observations: Int             // 燃烧期后贡献步
    public let chosen: Double
    public let reason: DiscountChoiceReason
}
public struct DiscountReselection: Sendable, Equatable, Codable {
    public let dayIndex: Int
    public let choices: [FeatureKey: DiscountChoice]
}
public enum DiscountReselector {
    public static func choose(grid: [Double], logLikelihoods: [Double], observations: Int) -> DiscountChoice
}
extension FeatureModelSpecs {
    /// 只替换 `.level` 块的折扣；其余块不变。原 `spec(for:profile:)` = levelDiscount 0.97。
    public static func spec(for key: FeatureKey, profile: UserProfile, levelDiscount: Double) -> DLMSpec
}
extension EngineParameters.FeatureModel {
    public static let levelDiscountGridValues: [Double] = [0.95, 0.96, 0.97, 0.98]
    public static let reselectedFeatureKeys: [FeatureKey] = [.lnRMSSD, .respiratoryRate, .skinTemp, .spo2, .steps, .standHours, .sleepOnsetShift, .totalSleepTime]
    public static let reselectionBurnInSteps: Int = 14
    public static let reselectionMinimumSteps: Int = 42
    public static let reselectionLogBayesFactorThreshold: Double = 1.0
}
extension EngineSnapshot { public var discountSelection: DiscountSelectionState }       // decodeIfPresent → .initial(filters:)
extension DailyEngineOutput { public let discountReselection: DiscountReselection? }   // 只在选定日非 nil；缺键 nil；init 末尾缺省 nil
```

**规则**
- 选定日 t* = 第一个满足 `t − firstScoredDay ≥ 12 × 7` 的 t，在第 6 步（当天各特征更新）之后判定。
- 影子与主滤波器同一天、同一顺序步进；lnRMSSD 第 15 夜替换对影子各自执行（它们的 `scoredNightCount` 与主滤波器相同）；硬件更换（Task 4）同时置影子的计数。
- 选定后 `EngineRunContext` 用 `discountSelection.levelDiscount(for:)` 重建 11 个 `DLMModel`（replay 循环里就地重建一次）。
- `EngineService` 在选定日另落一条 `discountReselection` 事件（detail = `DiscountReselection`），调试页可见。
- 检查点：选择状态在快照里，续跑天然正确；域不变。

**测试清单**
- `choose：领先 0.97 不足 1.0 nat 保持 0.97（notDecisive）`
- `choose：燃烧期后不足 42 步保持 0.97（insufficient）`
- `choose：并列取最接近 0.97、再取较大者`
- `spec(levelDiscount:) 只改 level 块，trend / regression / indicator / fourier 不变`
- `δ = 0.97 的影子与主滤波器逐位相同`（测试里临时建一个 0.97 影子）
- `选定后该键状态与「从头以选定 δ 全量跑」逐位相同`（核心性质）
- `水平随机游走方差大的合成序列选 0.95`
- `水平静止的合成序列 ℓ(0.98) > ℓ(0.95)，选定 ∈ {0.97, 0.98}`
- `趋势特征不建影子、δ 不变`
- `选定日之前的逐日输出与 2.5.0 逐位相同`（用截断到 t* 之前的行对拍）
- `增量 = 全量：跨选定日逐日 advance 与 replay 逐位相同`
- `检查点续跑跨选定日与全量逐位相同`（IngestionTests，经 `EngineService`）
- `冷启动重置清空已选 δ 并重新收集`
- `旧快照 JSON 无 discountSelection 可解码为初值；旧输出 JSON 无 discountReselection 可解码`
- `只在选定日带 discountReselection；EngineService 落一条 discountReselection 事件`

**变异验证**
1. 选定时不换入影子状态（只改之后的 δ）→ 「与从头以选定 δ 全量跑逐位相同」红。
2. 门槛 1.0 改 0 → 「领先不足 1.0 nat」红。

**提交信息**：`feat(engine): δ_level 第 12 周重选——影子滤波器累计一步预测对数似然，对数贝叶斯因子 ≥ 1 才换，选定即换入影子状态（ModelEngine 2.6.0）`

---

