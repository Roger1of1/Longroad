## Task 7：Experiment 包——臂、确定性随机化、会话计划、段级结局、合格判定

**目标**：规格 9.2 的设计落成纯函数：2 × 2 因子、按读段独立随机化、p = 0.5 固定、确定性可重放。

**设计裁定（规格 9.2 的具体化）**
- **单元 = 读段 k**（规格「合格单位：读书专注里的一个读段」）。单元 k 的两个处理：**W_k = 紧挨在它前面的走动段是否 10 分钟**（k ≥ 1；k = 0 无），**I_k = 它自己是否 25 分钟**（「间隔即读段长度」）。结局取在读段 k 的末尾（自评）与读段 k 之内（心率）。这正是规格「走动段 → 下一读段结束时的自评」；间隔因子的结局就是这段读完时的状态。
- **编码**：高水平 = 「多动」——走动 10 分钟、读段 25 分钟。三态里的「看起来有帮助」因此读作「多动有帮助」。
- **随机化时机**：规格「每个读段开始时随机化」与「会话开始时一次抽完」等价（各段独立、p 固定、不看结局）——`FocusSessionMachine.plannedSegments(kind:start:rhythms:)` 的注释早已写明这个注入点。一次抽 6 对（⌈180 / (25 + 5)⌉），段表用得上几对算几对。
- **carryover**：A_{k−1} = 上一单元的处理 (W_{k−1}, I_{k−1})，作协变量（规格原文）。
- **不随机化的情形**（本场用表节奏或用户覆盖，单元仍落库、带 `skipReason`）：实验关闭、运动会话、今晨急性候选（R2 黄）激活、用户在设置里覆盖了该档节奏、显式传入节奏的开始（快捷指令）。已结论的因子固定为赢家（p = 1 或 0），另一因子照常随机。
- **合格判定在分析时做**（规格要的 I_k），因为 EXOGENOUS 要到次夜才改标：会话未被 3 小时兜底截断、读段有效 ≥ 10 分钟、当日不带 EXOGENOUS / TRAVEL / TRANSIENT_IMMUNE、当日急性候选未激活。单元里另存开始时的标签与判定，供审计。

**Files**
- `Package.swift`（`Experiment` 与 `ExperimentTests` target）
- `Sources/Experiment/`：`Experiment.swift`、`ExperimentConstants.swift`、`ExperimentFactor.swift`、`RhythmArm.swift`、`ArmRandomizer.swift`、`ExperimentContext.swift`、`ExperimentUnit.swift`、`SessionPlan.swift`、`ExperimentPlanner.swift`、`SegmentHeartRate.swift`、`RatingAttribution.swift`、`UnitEligibility.swift`、`ExperimentCodec.swift`

**Interfaces**

Consumes：`FocusSessionMachine.plannedSegments(kind:start:rhythms:)`、`FocusSessionMachine.isEligibleReadingSegment(_:session:)`、`Rhythm`、`Segment`、`FocusKind`、`FocusSessionState`、`SelfRating`、`FocusConstants.{minimumEligibleReadingMinutes, walkAdoptionStepsPerMinute}`、`FocusConstants.Cost.minimumHRCoverage`、`HeartRateBucket`、`StatusTier`、`ContextLabel`。

Produces：
```swift
public enum Experiment { public static let version = "1.0.0"; public static let protocolTag = "rhythm-2x2-v1" }
public enum ExperimentFactor: String, Sendable, Codable, CaseIterable { case walkLength, readingInterval }
public struct RhythmArm: Sendable, Equatable, Codable, Hashable {
    public let longWalk: Bool          // true = 走动 10 分钟
    public let shortInterval: Bool     // true = 读段 25 分钟
    public init(longWalk: Bool, shortInterval: Bool)
    public var rhythm: Rhythm { get }
}
public enum ExperimentConstants {
    public static let probability: Double = 0.5                    // 规格 9.2，前 12 个月固定
    public static let walkMinutes: (low: Int, high: Int) = (5, 10)
    public static let readingMinutes: (low: Int, high: Int) = (50, 25)
    public static let pairsPerSession: Int = 6
    public static let minimumEligibleReadingMinutes: Int = FocusConstants.minimumEligibleReadingMinutes
    public static let excludedLabels: Set<ContextLabel> = [.exogenous, .travel, .transientImmune]
}
public enum ArmRandomizer {
    /// 计数器式 SplitMix64：x = seed ⊕ fnv1a64(sessionID 的 16 字节) ⊕ ((pairIndex · 2 + factorIndex + 1) · 0x9E3779B97F4A7C15)；
    /// u = (splitmix64(x) >> 11) · 2⁻⁵³；high ⇔ u < p。跨进程、跨版本稳定。factorIndex：walkLength 0，readingInterval 1。
    public static func isHigh(seed: UInt64, sessionID: UUID, pairIndex: Int, factor: ExperimentFactor, p: Double) -> Bool
}
public enum FactorMode: String, Sendable, Codable { case randomized, fixedHigh, fixedLow, tableDefault }
public enum SkipReason: String, Sendable, Codable { case disabled, exerciseSession, acuteCandidate, userOverride, explicitRhythm }
public struct ExperimentContext: Sendable, Equatable {
    public let enabled: Bool
    public let seed: UInt64
    public let kind: FocusKind
    public let statusTier: StatusTier?
    public let acuteCandidateActive: Bool          // 今晨 DailyEngineOutput.acuteIsYellow
    public let userOverride: Rhythm?               // RhythmOverrides[tier]
    public let explicitRhythm: Rhythm?             // start(kind:rhythm:) 显式传入
    public let tableRhythm: Rhythm                 // Rhythm.standard(for: tier)
    public let factorModes: [ExperimentFactor: FactorMode]   // Task 10 生命周期给；缺省两者 randomized
    public let cycleID: String
    public let dayLabels: Set<ContextLabel>
    public let isRestDay: Bool?                    // Task 3 日历判定的会话当地日
    public init(...)
}
public struct ExperimentUnit: Sendable, Equatable, Codable {
    // 计划时写
    public let sessionID: UUID
    public let readingIndex: Int
    public let plannedStart: Date
    public let plannedEnd: Date
    public let assignedReadingMinutes: Int
    public let walkBeforeMinutes: Int?            // k = 0 为 nil
    public let pWalk: Double?                     // W_k 的 P(high)：0.5 随机、1/0 固定、nil 不在实验里（含 k = 0）
    public let pInterval: Double?
    public let walkBeforeHigh: Bool?
    public let intervalHigh: Bool?
    public let carryWalkHigh: Bool?               // W_{k−1}
    public let carryIntervalHigh: Bool?           // I_{k−1}
    public let skipReason: SkipReason?
    public let statusTier: StatusTier?
    public let cycleID: String
    public let labelsAtStart: [String]            // 排序后的 rawValue
    public let isRestDay: Bool?
    // 结束 / 自评 / 补填时写
    public var effectiveMinutes: Double?
    public var truncatedByTimeout: Bool?
    public var rating: Int?
    public var ratingAt: Date?
    public var ratingDelayMinutes: Double?
    public var ratingSource: RatingSource?
    public var hrElevationBPM: Double?
    public var hrCoverage: Double?
    public var hrFinalizedAt: Date?
    public var walkBeforeSteps: Double?
    public var walkAdopted: Bool?
    public var unitID: String { get }              // "<sessionID>#<readingIndex>"
}
public enum RatingSource: String, Sendable, Codable { case sessionEnd, segmentPrompt }
public struct SessionPlan: Sendable, Equatable {
    public let rhythms: [Rhythm]                   // 每对一个，恒为 pairsPerSession 个
    public let units: [ExperimentUnit]             // 每个预排读段一个；运动会话为空
    public let experimentTag: String?              // 有任一因子随机化时 = protocolTag
}
public enum ExperimentPlanner {
    public static func plan(sessionID: UUID, start: Date, context: ExperimentContext) -> SessionPlan
}
public enum SegmentHeartRate {
    /// [segment.start, min(segment.end, sessionEnd)) 内的 5 分钟桶：elevation = 有心率桶的均值 − baseline；coverage = 有心率桶 / 全部桶。
    public static func outcome(segment: Segment, sessionEnd: Date, buckets: [HeartRateBucket], baseline: Double) -> (elevationBPM: Double?, coverage: Double)
}
public enum RatingAttribution {
    /// 会话结束自评归哪个读段：结束落在读段 k 内且 k 的有效长度 ≥ 10 分钟 → (k, 0)；落在走动段 j 内 → (j 前的读段, 走动已过分钟)；其余 nil。
    public static func readingIndex(session: FocusSessionState) -> (index: Int, delayMinutes: Double)?
}
public struct EligibilityVerdict: Sendable, Equatable, Codable { public let eligible: Bool; public let reasons: [String] }
public enum UnitEligibility {
    public static func evaluate(unit: ExperimentUnit, dayLabels: Set<ContextLabel>, acuteCandidateActive: Bool) -> EligibilityVerdict
}
public enum ExperimentCodec { /* encode / decode ExperimentUnit、ExperimentAnalysis 等：.sortedKeys + .secondsSince1970 */ }
```

**规则**
- 节奏：第 i 对 = (读段：interval 因子的值或表值, 走动：walk 因子的值或表值)；跳过时整对用 `explicitRhythm ?? userOverride ?? tableRhythm`。
- p 的记法：随机 → 0.5；固定赢家 → 1.0 / 0.0；`tableDefault` 或跳过 → nil。k = 0 的 `pWalk` 恒 nil。
- 单元的 `plannedStart/End` 取 `plannedSegments(kind:start:rhythms:)` 的读段；兜底截断的读段也出单元（`isEligibleReadingSegment` 在分析时判）。

**测试清单**
- `RhythmArm 四臂的节奏`
- `随机化：同一 (seed, 会话, 对, 因子) 恒同一结果`
- `随机化：10⁵ 次抽样高水平比例 ∈ 0.5 ± 0.005（3 倍标准误 0.0047），两因子相关 |r| < 0.01`
- `SplitMix64 黄金值`（三组输入的 64 位输出，钉住算法跨版本不变）
- `计划：读书会话按每对节奏预排，段表与 plannedSegments(rhythms:) 一致`
- `计划：运动会话无单元、无标签`
- `计划：急性候选日不随机化、用表节奏、单元带 skipReason`
- `计划：用户覆盖该档时用覆盖节奏、不随机化`
- `计划：一个因子已固定、另一个仍随机（p 分别为 1 与 0.5）`
- `计划：W_k 取第 k−1 对的走动，carry 取上一单元的处理`
- `计划：兜底截断的读段仍出单元`
- `段心率：覆盖率与抬升；会话提前结束按实际截断`
- `自评归属：结束在读段内 ≥ 10 分钟 → 该段；在走动段 → 前一读段带延迟；读段 < 10 分钟 → nil`
- `合格：EXOGENOUS / TRAVEL / TRANSIENT_IMMUNE 日、急性候选日、兜底截断、< 10 分钟都不合格`
- `合格判定用分析时的最新标签（次日改标 EXOGENOUS 后变不合格）`
- `ExperimentUnit Codable 往返 ==`

**变异验证**
1. 计数器去掉 factorIndex（两因子同一位）→ 「两因子相关」红。
2. W_k 取第 k 对的走动 → 「W_k 取第 k−1 对」红。

**提交信息**：`feat(experiment): 节奏实验包——2×2 臂、计数器式确定性随机化、会话计划、段级心率结局、自评归属与合格判定`

---

