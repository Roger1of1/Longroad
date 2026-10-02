import Foundation
import ModelEngine

/// 一次回放实验的全部结果：配置 + 按 (种子序, 用户序) 排好的逐用户汇总，以及报告要用的合计。
public struct ReplayResults: Sendable, Equatable {
    public let configuration: ReplayConfiguration
    public let outcomes: [UserOutcome]

    public init(configuration: ReplayConfiguration, outcomes: [UserOutcome]) {
        self.configuration = configuration
        self.outcomes = outcomes.sorted { ($0.seedIndex, $0.userIndex) < ($1.seedIndex, $1.userIndex) }
    }

    /// 某场景的空假设合计；`cohort` / `seedIndex` 为 nil 时不筛。
    public func nullTally(
        _ scenario: ReplayScenario = .null, cohort: UserTraits.Cohort? = nil, seedIndex: Int? = nil
    ) -> NullTally {
        outcomes
            .filter { cohort == nil || $0.cohort == cohort }
            .filter { seedIndex == nil || $0.seedIndex == seedIndex }
            .compactMap { $0.nullTallies[scenario] }
            .reduce(NullTally(), +)
    }

    /// 某空假设场景的残差诊断合计；配置里没有该场景时为 nil。
    public func diagnostics(_ scenario: ReplayScenario = .null) -> ResidualDiagnostics? {
        guard configuration.scenarios.contains(scenario) else { return nil }
        return outcomes.compactMap { $0.diagnostics[scenario] }.reduce(ResidualDiagnostics(), +)
    }

    /// 空跑里确认层全部残差夜的成因计数（红色成因的基线占比）。
    public var nightAttributions: AttributionCounts {
        outcomes.map(\.nightAttributions).reduce(AttributionCounts(), +)
    }

    public var redAttributions: [RedAttribution] {
        outcomes.flatMap(\.redAttributions)
    }

    public var calibrations: [ARCalibrationResult] {
        outcomes.flatMap(\.calibrations)
    }

    public var effectOutcomes: [EffectOutcome] {
        outcomes.flatMap(\.effectOutcomes)
    }

    public func acuteVariant(_ variant: CUSUMVariant) -> VariantTally {
        outcomes.compactMap { $0.acuteVariants[variant] }.reduce(VariantTally(), +)
    }

    public func longTermVariant(_ variant: LongTermVariant) -> VariantTally {
        outcomes.compactMap { $0.longTermVariants[variant] }.reduce(VariantTally(), +)
    }

    public func behaviorVariant(_ variant: BehaviorVariant) -> VariantTally {
        outcomes.compactMap { $0.behaviorVariants[variant] }.reduce(VariantTally(), +)
    }

    public func bundle(_ bundle: ReplayBundle) -> BundleTally {
        outcomes.compactMap { $0.bundles[bundle] }.reduce(BundleTally(), +)
    }

    /// 某场景（生产引擎）各特征 DLM 没有输出的计数合计（第 11.3 节「数值失效」的口径）。
    /// 某空假设场景的坡度档与动作 D 的 HRV 来源合计（实地核对 1，R-F1）。
    public func slopeTiers(_ scenario: ReplayScenario = .null) -> SlopeTierTally {
        outcomes.compactMap { $0.slopeTiers[scenario] }.reduce(SlopeTierTally(), +)
    }

    /// 全部 ln rMSSD 慢变化注入的附加痕迹（坡度、周报候选口径、反方向发现）。
    public var hrvChanges: [HRVChangeOutcome] {
        outcomes.flatMap(\.hrvChanges)
    }

    /// 长期层 ln rMSSD 在空跑与急性注入里的发现合计（裁定 R-F2）。
    public var hrvLongTerm: HRVLongTermTally {
        outcomes.map(\.hrvLongTerm).reduce(HRVLongTermTally(), +)
    }

    public func hrvVariant(_ variant: HRVLongTermVariant) -> HRVVariantTally {
        outcomes.compactMap { $0.hrvVariants[variant] }.reduce(HRVVariantTally(), +)
    }

    /// 裁定 R-F3 网格上一个设置的合计。
    public func hrvTuning(_ settings: LongTermTrendSettings) -> HRVTuningTally {
        outcomes.compactMap { $0.hrvTuning[settings] }.reduce(HRVTuningTally(), +)
    }

    /// 一种 ln rMSSD 慢波动本身的合计（U 表）。
    public func hrvWander(_ shape: HRVWander.Shape) -> HRVWanderTally {
        outcomes.compactMap { $0.hrvWander[shape] }.reduce(HRVWanderTally(), +)
    }

    /// SRI 通道的合计（阶段 7 Task 1 的 U 表）。
    public var sri: SRITally {
        outcomes.map(\.sri).reduce(SRITally(), +)
    }

    /// 记录状态 × 真实相位的合计（阶段 7 Task 1 的 V 表）。
    public var cyclePhases: CyclePhaseTally {
        outcomes.map(\.cyclePhases).reduce(CyclePhaseTally(), +)
    }

    /// 阶段 7 Task 2 的合计：W、X、AA（真值）、AB、AD（模型）。
    public var confounders: ConfounderTally {
        outcomes.map(\.confounders).reduce(ConfounderTally(), +)
    }

    public var daytimeHeart: DaytimeHeartTally {
        outcomes.map(\.daytimeHeart).reduce(DaytimeHeartTally(), +)
    }

    /// X 表的跨源 RHR 行（阶段 7 Task 5）。
    public var crossSource: CrossSourceTally {
        outcomes.map(\.crossSource).reduce(CrossSourceTally(), +)
    }

    public var behaviorTruth: BehaviorTruthTally {
        outcomes.map(\.behaviorTruth).reduce(BehaviorTruthTally(), +)
    }

    /// 阶段 7 Task 21 的 Y 表（全部用户合计）。
    public var offSignals: OffSignalTally {
        outcomes.map(\.offSignals).reduce(OffSignalTally(), +)
    }

    /// Apple 口径的 Y 表合计（车道 I T37 第二部分 (c)）：只给 likely 与生产两格。
    public var appleOffSignals: OffSignalTally {
        outcomes.map(\.appleOffSignals).reduce(OffSignalTally(), +)
    }

    /// Apple 口径上一种取档规则的合计（车道 I T37 第二部分 (b)；只算了现行与生产两行）。
    public func appleTierPolicy(_ variant: TierPolicyVariant) -> TierPolicyOutcome {
        outcomes.compactMap { $0.appleTierPolicies[variant] }.reduce(TierPolicyOutcome(), +)
    }

    /// 车道 I T38 的 AN 表（全部用户合计）。
    public var sdnnSlope: SDNNSlopeTally {
        outcomes.map(\.sdnnSlope).reduce(SDNNSlopeTally(), +)
    }

    /// AA 表的检验部分（阶段 7 Task 25）。
    public var associations: AssociationTally {
        outcomes.map(\.associations).reduce(AssociationTally(), +)
    }

    public var acuteDiagnostics: AcuteDiagnostics {
        outcomes.map(\.acuteDiagnostics).reduce(AcuteDiagnostics(), +)
    }

    public var cardio: CardioTally {
        outcomes.map(\.cardio).reduce(CardioTally(), +)
    }

    public func featureOutage(_ scenario: ReplayScenario = .null) -> FeatureOutage {
        outcomes.compactMap { $0.featureOutages[scenario] }.reduce(FeatureOutage(), +)
    }

    /// Apple 单持的覆盖合计（阶段 7 车道 I Task 29 的 AI 表）。
    public var appleCoverage: AppleCoverageTally {
        outcomes.map(\.appleCoverage).reduce(AppleCoverageTally(), +)
    }

    /// 车道 I T33d 的门网格：一个网格点在一组用户上的合计（AL 表按性别分行时传子集）。
    public static func appleGate(_ point: AppleGatePoint, in outcomes: [UserOutcome]) -> AppleGateTally {
        outcomes.compactMap { $0.appleGates[point] }.reduce(AppleGateTally(), +)
    }

    /// 同上，WHOOP 口径的参照（现行门）。
    public static func whoopGateReference(in outcomes: [UserOutcome]) -> AppleGateTally {
        outcomes.compactMap(\.whoopGateReference).reduce(AppleGateTally(), +)
    }

    /// 协变量缺列与入滤波夜的合计（阶段 7 Task 14 的 AF 表）。
    public func covariates(_ scenario: ReplayScenario = .null) -> CovariateTally {
        outcomes.compactMap { $0.covariates[scenario] }.reduce(CovariateTally(), +)
    }

    /// 一种取档规则的合计（阶段 7 Task 16 的 Z 表）：空跑的档位稳定性按人相加，爬坡痕迹按用户顺序拼接。
    public func tierPolicy(_ variant: TierPolicyVariant) -> TierPolicyOutcome {
        outcomes.compactMap { $0.tierPolicies[variant] }.reduce(TierPolicyOutcome(), +)
    }

    /// 一种取档规则在空跑里的档位稳定性合计。
    public func tierPolicyNull(_ variant: TierPolicyVariant) -> SlopeTierTally {
        tierPolicy(variant).null
    }

    /// 一种取档规则下某种慢变化注入的全部爬坡痕迹（按用户顺序）。
    public func tierPolicyRamps(_ variant: TierPolicyVariant, kind: EffectOutcome.Kind) -> [TierRampOutcome] {
        outcomes.flatMap { $0.tierPolicies[variant]?.ramps.filter { $0.kind == kind } ?? [] }
    }

    /// 配置里算了的取档规则（按 `TierPolicyVariant` 排序）。
    public var tierPolicyVariants: [TierPolicyVariant] {
        Set(outcomes.flatMap { $0.tierPolicies.keys }).sorted()
    }

    public func freezeCapVariant(_ variant: LevelFreezeCapVariant) -> FreezeCapTally {
        outcomes.compactMap { $0.freezeCapVariants[variant] }.reduce(FreezeCapTally(), +)
    }

    /// 每个用户在某场景下红色事件的率（每激活人年），用来看分布而不只看均值。
    public func perUserRedEventRates(_ scenario: ReplayScenario = .null) -> [Double] {
        outcomes.compactMap { outcome in
            outcome.nullTallies[scenario].flatMap { NullTally.rate($0.redEvents, perDays: $0.cusumDays) }
        }
    }
}
