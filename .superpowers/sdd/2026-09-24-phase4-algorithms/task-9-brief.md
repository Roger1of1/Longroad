## Task 9：实验分析——中心化回归、按日聚合的 Newey–West、渐近置信序列、三态、非平稳、次要结局

**目标**：规格 9.3 的推断落成纯函数。输入是单元表与引擎输出，输出是一份可落库、可重放的 `ExperimentAnalysis`。

**模型**（主结局 = 自评；次要 = 段心率抬升、远端当夜 d）
- 行 k（合格且有该结局的单元）：
  - 处理列 t_k = [(W_k − p_w), (I_k − p_i), (W_k − p_w)(I_k − p_i)]。W、I 取 0/1；p 取单元自己的记录；p 为 nil、0 或 1（不在实验里或已固定）时该列取 0。交互列只在两个因子都随机时非 0。
  - 协变量 g_k = [1, isFirst_k, c^w_k, c^i_k, ȳprev_k, tier_k, rest_k]：
    - isFirst = (k == 0)（此时走动项为 0，W 的系数只由 k ≥ 1 识别；缺失指示法对随机化处理无偏）；
    - c^w、c^i = carry 的中心化值（无则 0）；
    - ȳprev = 前一个有结局的日历日的结局均值 − 此前全部结局的均值（规格「前一日同一近端结局」；只用严格更早的日，保证是处理前变量；没有则 0）；
    - tier = Go 0 / Steady 1 / Care 2 / Recover 3，nil 取 1；
    - rest = 会话当地日是否休息日（Task 3），替代规格的「星期几」6 个哑变量——n = 60 时 6 列吃掉 10% 自由度，随机化下星期只影响精度不影响无偏。「曝光代理」不需要（曝光恒为 1）。
- **裁定（纠正规格 9.2 的一句推理）**：坡度档与上下文标签**不会**混淆主效应——臂的分配与它们独立（p 固定、不看任何状态）。它们进 g 是为了精度；「调节变量」是异质性问题，放次要分析、n ≥ 150 才出、永不驱动回写。
- 估计：OLS β̂ = (X'X)⁻¹X'y。零方差列（截距除外）按固定列序确定性丢弃并记入 `droppedColumns`；处理列零方差 → 该因子本次不出估计。
- **方差**：按日聚合的 Newey–West（规格「Newey-West，滞后 7」）。S_d = Σ_{k ∈ 日 d} x_k e_k；Ω = Σ_d S_d S_d' + Σ_{l=1}^{7} (1 − l/8) Σ_d (S_d S_{d−l}' + S_{d−l} S_d')，d 为日历日序号（空日计入间隔）；V = n/(n − q) · (X'X)⁻¹ Ω (X'X)⁻¹。同日单元的相关因此不虚增有效样本，跨日相关截到 7 天。不用 GEE sandwich（规格原文）；不用 moving-block bootstrap（确定性、省算）。
- **置信序列**（anytime-valid，规格「任意时刻可看、可停」）：Robbins 正态混合边界的渐近形式（Waudby-Smith 等「Time-uniform central limit theory and asymptotic confidence sequences」）。系数 j 的半宽 = √V_jj · m(n)，
  m(n) = √[(1 + 1/(nρ²)) · (2 ln(1/α) + ln(1 + nρ²))]，ρ² = [2 ln(1/α) + ln(2 ln(1/α) + 1)] / n*，α = 0.05，n* = 60（规格的显示门槛，边界在此处最紧）。n = 该因子处理列非 0 的单元数。黄金值：m(60) = 3.035、m(150) = 3.080、m(365) = 3.177（固定 n 为 1.96）。
- **功效的诚实说法**（写进方法页，Task 10）：主效应 SE = 2σ/√n；80% 功效可检出 (m(n) + 0.84) · 2σ/√n：n = 60 约 1.0 SD、150 约 0.64 SD、365 约 0.42 SD。规格 9.3 的 0.7 / 0.5 / 0.3 SD 是固定样本量的数，任意时刻可停的代价是约 1.5 倍。
- **三态**（主结局，每个因子）：n < 60 → 还在观察 (n/60)；CS 下界 > 0 → 看起来有帮助（多动更好）；CS 上界 < 0 → 看不出差别或可能反效果；否则还在观察。交互只报告，不出态。
- **非平稳**（规格「每 28 天分窗检验」）：首末单元跨度 ≥ 56 天且近 28 天有 ≥ 15 个单元时，在近 28 天上重拟同一模型得 β_r；decaying ⇔ sign(β_r) ≠ sign(β̂) 或 |β_r| < 0.5 |β̂|。报告「近 4 周」估计。
- **心率次要结局**：同一模型，只收覆盖 ≥ 60% 的单元；只报方向（CS 定号：higher / lower / unclear），不作判断。
- **远端次要结局**（规格「当夜 d_t」）：日级。暴露_w(d) = 当日单元 (W − p_w) 的均值、暴露_i(d) 同理；结局 = 会话所在周期之后那个周期的 lnRMSSD `deviationFromLevel`；g = [1, 当晨 d, tier, rest]；同一 HAC（滞后 7 天）与 CS（n* = 60 天）。只报告，不驱动回写。
- **调节**（n ≥ 150）：每次加一个调节变量 m ∈ {WEEKEND, TRAINING, LATE, lowTier = Care/Recover, alcohol（有 WHOOP journal 导入时，规格 9.2）}，加列 t_j × m；固定 n 的 95% 区间，标「探索」。

**Files**
- `Sources/Experiment/ExperimentAnalyzer.swift`、`ExperimentAnalysis.swift`、`ConfidenceSequence.swift`、`DayClusteredHAC.swift`、`SmallLinearAlgebra.swift`（≤ 16 维的 Cholesky 与求逆，internal）
- `Tests/ExperimentTests/Support/ExperimentSimulator.swift`（测试支撑：按给定效应与日内相关生成单元）

**Interfaces**

Consumes：Task 7 `ExperimentUnit`、`UnitEligibility`、`ExperimentFactor`；引擎输出（调用方传入的映射，Experiment 不 import ModelEngine）。

Produces：
```swift
public enum OutcomeKind: String, Sendable, Codable { case rating, heartRate, distalHRV }
public struct FactorEstimate: Sendable, Equatable, Codable {
    public let factor: ExperimentFactor?          // nil = 交互
    public let n: Int
    public let estimate: Double
    public let standardError: Double
    public let csLower: Double, csUpper: Double
    public let fixedNLower: Double, fixedNUpper: Double   // 仅供方法页对照
}
public enum FactorState: Sendable, Equatable, Codable { case observing(n: Int, needed: Int), helps, noDifferenceOrHarm }
public enum EffectDirection: String, Sendable, Codable { case higher, lower, unclear }
public struct OutcomeAnalysis: Sendable, Equatable, Codable {
    public let outcome: OutcomeKind
    public let n: Int
    public let main: [ExperimentFactor: FactorEstimate]
    public let interaction: FactorEstimate?
    public let states: [ExperimentFactor: FactorState]          // 只对 rating
    public let directions: [ExperimentFactor: EffectDirection]  // 只对 heartRate / distalHRV
    public let recent: [ExperimentFactor: FactorEstimate]
    public let decaying: [ExperimentFactor: Bool]
    public let droppedColumns: [String]
}
public struct ModeratorEstimate: Sendable, Equatable, Codable { public let moderator: String; public let factor: ExperimentFactor; public let estimate: Double; public let lower: Double; public let upper: Double; public let n: Int }
public struct ExperimentAnalysis: Sendable, Equatable, Codable {
    public let asOf: Date
    public let totalUnits: Int
    public let eligibleUnits: Int
    public let rating: OutcomeAnalysis?
    public let heartRate: OutcomeAnalysis?
    public let distal: OutcomeAnalysis?
    public let moderators: [ModeratorEstimate]
}
public struct AnalysisInputs: Sendable, Equatable {
    public let units: [ExperimentUnit]
    public let dayLabels: [String: Set<ContextLabel>]     // cycleID → 最新有效标签（含改标）
    public let acuteCandidateCycles: Set<String>
    public let nextCycleDeviation: [String: Double]       // cycleID → 其后一个周期的 lnRMSSD deviationFromLevel
    public let morningDeviation: [String: Double]         // cycleID → 该周期当晨的 deviationFromLevel
    public let alcoholCycles: Set<String>?                // journal 导入过才非 nil
    public let unitDayIndex: [String: Int]                // unitID → 会话当地日历日序号（调用方用确定性日历算好）
}
public enum ExperimentAnalyzer {
    public static let displayThreshold = 60
    public static let moderatorThreshold = 150
    public static let hacLagDays = 7
    public static let recentWindowDays = 28
    public static let recentMinimumUnits = 15
    public static func analyze(_ inputs: AnalysisInputs, asOf: Date) -> ExperimentAnalysis
}
public enum ConfidenceSequence {
    public static func multiplier(n: Int, alpha: Double = 0.05, targetN: Int = 60) -> Double
}
public enum DayClusteredHAC {
    public static func covariance(design: [[Double]], residuals: [Double], dayIndex: [Int], lag: Int) -> [[Double]]?
}
```

**测试清单**
- `CS 乘数黄金值：60 → 3.035、150 → 3.080、365 → 3.177（容差 1e-3）`
- `CS 乘数恒大于 1.96`
- `OLS 在无噪声合成数据上恢复已知系数`
- `HAC：每日一个单元且滞后 0 时退化为 HC0 夹心`
- `HAC：把每个单元复制成同日两条，SE 不变（小样本校正前）`——按日聚合的性质
- `HAC：日级 AR(1) 结局上滞后 7 的 SE 大于滞后 0`
- `Bartlett 权重按日历日，空日计入间隔`
- `零效应：1,000 条序列、60–600 单元每 20 个看一次，任一时刻 CS 排除 0 的比例 ≤ 0.071`（α 0.05 + 3 倍 MC 标准误 0.0069；规格 13「α 控制」）
- `0.5 SD 效应：n = 365 时下界 > 0 的比例 ≥ 0.6`（功效健全性）
- `三态：n < 60 恒为 observing`
- `三态：下界 > 0 → helps；上界 < 0 → noDifferenceOrHarm`
- `固定因子（p = 1）的单元对该因子系数无贡献`
- `第一读段：isFirst = 1 且走动列为 0；W 系数只由 k ≥ 1 识别`
- `ȳprev 只用严格更早的日`
- `不合格单元（EXOGENOUS 日、急性候选日、兜底截断）不进分析`
- `零方差协变量列被确定性丢弃并记录`
- `非平稳：近 28 天反号 → decaying；近 28 天单元 < 15 不判`
- `心率：覆盖 < 60% 的单元不进心率分析；方向按 CS 定号`
- `远端：按日聚合暴露，以次个周期的 d 为结局`
- `调节：n < 150 不出；journal 未导入时无 alcohol`
- `坡度档与臂独立的合成数据：g 含不含 tier 的主效应估计之差 < 1 个 SE`（随机化下无混淆的数值见证）
- `单元顺序打乱，分析结果逐位相同`
- `ExperimentAnalysis Codable 往返 ==`

**变异验证**
1. HAC 不按日聚合（逐单元）→ 「复制成同日两条 SE 不变」红。
2. m(n) 换成 1.96 → 零效应 α 测试红（重复看会膨胀到 0.2 以上）。

**提交信息**：`feat(experiment): 实验分析——中心化回归、按日聚合 Newey–West（滞后 7 天）、渐近置信序列（n* = 60）、三态、近 4 周非平稳、心率与远端次要结局`

---

