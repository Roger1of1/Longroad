import Foundation
import ModelEngine

/// 一个用户全部回放的汇总（轨迹本身不留，只留统计要用的量）。
public struct UserOutcome: Sendable, Equatable {
    public let seedIndex: Int
    public let userIndex: Int
    public let cohort: UserTraits.Cohort
    /// V 表的记录状态（阶段 7 Task 1；阶段 6 人群没有避孕这一类）。
    public let recordStatus: CycleRecordStatus
    /// 平均每周饮酒夜数（按饮酒分层看红色率）。
    public let drinkingNightsPerWeek: Double
    public let days: Int
    /// 空假设类场景的计数。
    public let nullTallies: [ReplayScenario: NullTally]
    /// 各空假设场景的残差诊断（生产口径与「只有噪声」对照，把方法本身与生活扰动分开）。
    public let diagnostics: [ReplayScenario: ResidualDiagnostics]
    /// 空跑里每次红色的成因。
    public let redAttributions: [RedAttribution]
    /// 空跑里确认层全部残差夜的成因计数（红色成因的基线占比）。
    public let nightAttributions: AttributionCounts
    /// 空跑里的全部校准（φ、h）。
    public let calibrations: [ARCalibrationResult]
    /// 注入跑里每个效应的结果（现行规则）。
    public let effectOutcomes: [EffectOutcome]
    /// 确认层反事实。
    public let acuteVariants: [CUSUMVariant: VariantTally]
    /// 长期层反事实（在引擎发现上收紧）。
    public let longTermVariants: [LongTermVariant: VariantTally]
    /// 行为层反事实（离线重评）。
    public let behaviorVariants: [BehaviorVariant: VariantTally]
    /// 候选参数组合的推送合计与检出。
    public let bundles: [ReplayBundle: BundleTally]
    /// 确认层冻结上限的变体（引擎按各 L 重跑，R4-5-1）。
    public let freezeCapVariants: [LevelFreezeCapVariant: FreezeCapTally]
    /// 各场景（生产引擎）里各特征 DLM 没有输出的天数（第 11.3 节「数值失效」的口径，R4-5-2 的验收计数）。
    public let featureOutages: [ReplayScenario: FeatureOutage]
    /// 空假设类场景的坡度档分布与动作 D 的 HRV 来源（实地核对 1，R-F1）。
    public let slopeTiers: [ReplayScenario: SlopeTierTally]
    /// ln rMSSD 慢变化注入（缓慢下降、较快下降、回升）的坡度痕迹、周报候选口径与反方向发现（配置里有这些场景时）。
    public let hrvChanges: [HRVChangeOutcome]
    /// 长期层 ln rMSSD 在空跑与急性注入里的发现与红色后 14 天内的部分（裁定 R-F2）。
    public let hrvLongTerm: HRVLongTermTally
    /// 长期层 ln rMSSD 的反事实（在引擎发现上收紧）。
    public let hrvVariants: [HRVLongTermVariant: HRVVariantTally]
    /// 裁定 R-F3 的网格：每个 `LongTermTrendSettings` 的误报、推送与检出（配置的 `hrvTuningGrid` 为空时为空）。
    public let hrvTuning: [LongTermTrendSettings: HRVTuningTally]
    /// 两种 ln rMSSD 慢波动本身的幅度、时间尺度与 8 周前后差（配置里有对应空跑时）。
    public let hrvWander: [HRVWander.Shape: HRVWanderTally]
    /// SRI 通道（阶段 7 Task 1 的 U 表；只在阶段 7 人群里算）。
    public let sri: SRITally
    /// 按记录状态 × 真实相位分格（阶段 7 Task 1 的 V 表；只在阶段 7 人群里算）。
    public let cyclePhases: CyclePhaseTally
    /// 阶段 7 Task 2（只在阶段 7 人群里算）：W 高原与夏令时、X 白天零步心率与跨源 RHR、AA 行为真值、AB 急性诊断、AD 心肺通道。
    public let confounders: ConfounderTally
    public let daytimeHeart: DaytimeHeartTally
    /// X 表的跨源 RHR 行（阶段 7 Task 5：三种判据）。
    public let crossSource: CrossSourceTally
    public let behaviorTruth: BehaviorTruthTally
    public let acuteDiagnostics: AcuteDiagnostics
    public let cardio: CardioTally
    /// 各场景（生产引擎）协变量缺列的夜与 ln rMSSD / 睡眠 RHR 入滤波的夜（阶段 7 Task 14 的 AF 表）。
    public let covariates: [ReplayScenario: CovariateTally]
    /// 坡度档的取档规则变体（阶段 7 Task 16 的 Z 表：滞回网格与 C5 的两个变体；只在阶段 7 人群里算）。
    public let tierPolicies: [TierPolicyVariant: TierPolicyOutcome]
    /// Apple 单持的手表档（阶段 7 车道 I Task 29；配置里有 `.appleWatch` 口径时才有）。
    public let appleDevice: AppleDeviceClass?
    /// Apple 单持的覆盖（AI 表；空跑口径）。
    public let appleCoverage: AppleCoverageTally
    /// 车道 I T33d 的门网格（Apple 口径，每个网格点一份）；配置里有成对的 Apple 空跑与急性注入时才有。
    public let appleGates: [AppleGatePoint: AppleGateTally]
    /// 同一批人 WHOOP 口径的参照（现行门），AL 表的 WHOOP 行。
    public let whoopGateReference: AppleGateTally?
    /// AA 表的检验部分（阶段 7 Task 25：生产的行为关联在行为真值上报出了什么；只在阶段 7 人群里算）。
    public let associations: AssociationTally
    /// 车道 I T38 的 AN 表（只有 SDNN 的表的离线坡度变体；配置里有 Apple 空跑时才有数）。
    public let sdnnSlope: SDNNSlopeTally
    /// 阶段 7 Task 21 的 Y 表（「有点不对劲」：生产设置与预注册六格；阶段 7 人群、有 WHOOP 空跑与急性注入时才有数）。
    public let offSignals: OffSignalTally
    /// 车道 I T37 第二部分 (b)（裁定 R-P7-I23）：Apple 口径上 T16 的现行 (0, 1) 与生产 (m, n) 两行（阶段 7 人群、有 Apple 空跑时才有）。
    public let appleTierPolicies: [TierPolicyVariant: TierPolicyOutcome]
    /// 同上 (c)：Apple 口径的 Y 表，只数只给 likely 与生产两格（有 Apple 空跑与急性注入时才有数）。
    public let appleOffSignals: OffSignalTally

    public init(
        seedIndex: Int, userIndex: Int, cohort: UserTraits.Cohort, drinkingNightsPerWeek: Double, days: Int,
        nullTallies: [ReplayScenario: NullTally], diagnostics: [ReplayScenario: ResidualDiagnostics],
        redAttributions: [RedAttribution], nightAttributions: AttributionCounts,
        calibrations: [ARCalibrationResult], effectOutcomes: [EffectOutcome],
        acuteVariants: [CUSUMVariant: VariantTally], longTermVariants: [LongTermVariant: VariantTally],
        behaviorVariants: [BehaviorVariant: VariantTally], bundles: [ReplayBundle: BundleTally],
        freezeCapVariants: [LevelFreezeCapVariant: FreezeCapTally] = [:],
        featureOutages: [ReplayScenario: FeatureOutage] = [:],
        slopeTiers: [ReplayScenario: SlopeTierTally] = [:], hrvChanges: [HRVChangeOutcome] = [],
        hrvLongTerm: HRVLongTermTally = HRVLongTermTally(), hrvVariants: [HRVLongTermVariant: HRVVariantTally] = [:],
        hrvTuning: [LongTermTrendSettings: HRVTuningTally] = [:], hrvWander: [HRVWander.Shape: HRVWanderTally] = [:],
        recordStatus: CycleRecordStatus? = nil, sri: SRITally = SRITally(), cyclePhases: CyclePhaseTally = CyclePhaseTally(),
        confounders: ConfounderTally = ConfounderTally(), daytimeHeart: DaytimeHeartTally = DaytimeHeartTally(),
        crossSource: CrossSourceTally = CrossSourceTally(),
        behaviorTruth: BehaviorTruthTally = BehaviorTruthTally(), acuteDiagnostics: AcuteDiagnostics = AcuteDiagnostics(),
        cardio: CardioTally = CardioTally(), covariates: [ReplayScenario: CovariateTally] = [:],
        tierPolicies: [TierPolicyVariant: TierPolicyOutcome] = [:],
        appleDevice: AppleDeviceClass? = nil, appleCoverage: AppleCoverageTally = AppleCoverageTally(),
        appleGates: [AppleGatePoint: AppleGateTally] = [:], whoopGateReference: AppleGateTally? = nil,
        associations: AssociationTally = AssociationTally(),
        sdnnSlope: SDNNSlopeTally = SDNNSlopeTally(),
        offSignals: OffSignalTally = OffSignalTally(),
        appleTierPolicies: [TierPolicyVariant: TierPolicyOutcome] = [:], appleOffSignals: OffSignalTally = OffSignalTally()
    ) {
        self.seedIndex = seedIndex
        self.userIndex = userIndex
        self.cohort = cohort
        self.recordStatus = recordStatus ?? {
            switch cohort {
            case .male: .male
            case .femaleTracked: .femaleTracked
            case .femaleUntracked: .femaleUntracked
            }
        }()
        self.drinkingNightsPerWeek = drinkingNightsPerWeek
        self.days = days
        self.nullTallies = nullTallies
        self.diagnostics = diagnostics
        self.redAttributions = redAttributions
        self.nightAttributions = nightAttributions
        self.calibrations = calibrations
        self.effectOutcomes = effectOutcomes
        self.acuteVariants = acuteVariants
        self.longTermVariants = longTermVariants
        self.behaviorVariants = behaviorVariants
        self.bundles = bundles
        self.freezeCapVariants = freezeCapVariants
        self.featureOutages = featureOutages
        self.slopeTiers = slopeTiers
        self.hrvChanges = hrvChanges
        self.hrvLongTerm = hrvLongTerm
        self.hrvVariants = hrvVariants
        self.hrvTuning = hrvTuning
        self.hrvWander = hrvWander
        self.sri = sri
        self.cyclePhases = cyclePhases
        self.confounders = confounders
        self.daytimeHeart = daytimeHeart
        self.crossSource = crossSource
        self.behaviorTruth = behaviorTruth
        self.acuteDiagnostics = acuteDiagnostics
        self.cardio = cardio
        self.associations = associations
        self.sdnnSlope = sdnnSlope
        self.offSignals = offSignals
        self.appleTierPolicies = appleTierPolicies
        self.appleOffSignals = appleOffSignals
        self.covariates = covariates
        self.tierPolicies = tierPolicies
        self.appleDevice = appleDevice
        self.appleCoverage = appleCoverage
        self.appleGates = appleGates
        self.whoopGateReference = whoopGateReference
    }
}
