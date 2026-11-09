import Foundation
import VitalsCore

/// 引擎的全部可持久化状态（契约「引擎快照与每日输出」+ Task 14 契约修订第 2 条）。Task 17 把它编成 JSON 存进
/// `EngineStateRecord.featureKey == "_snapshot"` 的 `payload`；`engineVersion != ModelEngine.version` 时全量重放。
/// 只含值类型，`Codable` 往返后 `==`。
public struct EngineSnapshot: Sendable, Equatable, Codable {
    public let engineVersion: String
    /// 引擎内一切随机性的种子（目前只有 AR(1) 校准用）。由 `replay(rows:profile:seed:)` 写入，`advance` 从这里取
    ///（R-10-2「种子固定用 replay 的 seed」）。
    public let seed: UInt64
    /// 建快照时的用户画像（R-14-2）。`advance` 的状态布局、先验与月经相位只从这里取，没有 `profile` 参数——
    /// 「快照与档案不一致」（例如中位周期 28 → 30 让 lnRMSSD / sleepRHR 的 Fourier 块 G 矩阵变化）在引擎侧因此不可能发生；
    /// Task 17 比较 app 当前档案与 `snapshot.profile`，不等即全量重放。
    public let profile: UserProfile
    /// AR(1) 校准的模拟路径条数（规格 7.1 生产值 `EngineParameters.CUSUM.calibrationSimulations` = 10⁴）。
    /// 进快照是为了让「增量 = 全量」在任何预算下都成立，并给测试一个秒级预算入口；线上永远用默认值。
    public let calibrationSimulations: Int
    /// 最近处理的行下标。尚未处理任何行时为 −1（`initial` 的值），使第 0 天满足 t == lastDayIndex + 1。
    public var lastDayIndex: Int
    public var lastCycleID: CycleID?
    /// 第一个 `isScored` 行的下标；`.coldStart` 重置后置 nil，下一个打分日重记（R-13-1）。
    public var firstScoredDay: Int?
    /// 每个 `FeatureKey` 一个滤波器状态；`initial` 建齐 11 个。
    public var filters: [FeatureKey: FeatureFilterState]
    public var acute: AcuteRuleState
    public var cusum: CUSUMState
    /// SWC 带与持续带位置（2.13.0 起含坡度档滞回的 `sustained`，阶段 7 Task 16）。硬件更换与冷启动重置整个换成 `SWCState()`
    ///（持续带回到带内、候选清空）；检测器重置不动它（R-14-1：持续带与带一样是历史统计量，缺失期不可评估、不推进也不清零）。
    public var swc: SWCState
    public var calibration: ARCalibrationResult?
    /// 上次校准发生的行下标；nil = 尚未校准。R-10-2 的重校准节奏（每 28 天、且新增 ≥30 个有效残差）以它为基准。
    public var lastCalibrationDay: Int?
    /// R1 次夜确认与 R3 事后撤销的累积改标（R-8-4）。`EngineRunner` 原样作为 `labelOverrides` 传给基线与 SWC 带。
    public var relabels: [Int: ContextLabel]
    public var lastLongTermEvalDay: Int?
    public var lastBehaviorEvalWeek: Int?
    /// 月经锚点（阶段 3 Task 2）：旧相位规则（`MenstrualTuning.PhaseRule.legacyModulo`）下 `CovariateBuilder.regressors(… anchor:)`
    /// 的相位来源（旋转 Fourier 不读相位，只透传）。可选字段，2.0.0 的 JSON 没有这个键、解出 nil。锚定相位规则下为 nil（用 `cycleModel`）。
    /// 阶段 7 Task 12 起锚点变化由 `EngineService` 找最早受影响的夜、从它之前的检查点续跑（R-P7-21），不再「写进快照、只推进新行」。
    public var anchor: MenstrualAnchor?
    /// 月经周期模型（阶段 7 Task 12，`MenstrualTuning.PhaseRule.anchoredCycle`）：相位、回归 Fourier 的相位角、相位偏移的已完成周期都从它来。
    /// 可选字段：旧 JSON 没有这个键、旧相位规则下不写（nil 时合成编码不写键，2.12.0 的快照 JSON 不变）。`EngineService` 每次运行按最新读数
    /// 换它，变化影响到已处理过的夜时从那一夜之前的检查点续跑（R-P7-21）。
    public var cycleModel: CycleModel?
    /// 确认层次要通道门的记忆（ModelEngine 2.2.0）：最近一夜门证据的行下标——呼吸率基线 z ≥ `EngineParameters.CUSUM.secondaryGateZ`，
    /// 或皮温基线 z ≥ 该值且当夜不是急性层判定的 R4 热夜（2.3.0 起；2.2.0 热夜的皮温也算）。
    /// 门在第 t 天开 ⇔ 它 ≥ t − (`secondaryGateNights` − 1)。每天第 4 步（急性规则）之后记，不看确认层是否激活——与回放实验室
    /// `CUSUMVariant` 读逐日 `baselineZ` 与 `acute` 同一来源（测试钉住两者逐夜一致）。
    /// 是日历上的事实而不是检测器的统计量：两种重置都**不**清它（门只回看 3 夜，自己会过期）。2.1.0 的 JSON 没有这个键，解出 nil。
    /// 2.3.0 只改了「什么算证据」、没改布局：热夜判定当夜定稿，记忆不需要分通道；2.2.0 的快照照样解得开，而引擎版本一变
    /// `EngineService` 即全量重放（检查点也按版本作废），按 2.2.0 口径记下的值不会被 2.3.0 续用。
    public var lastSecondaryElevatedDay: Int?
    /// 最近一次呼吸率或皮温**有**基线 z（不论大小）的行下标。门关且它早于回看窗 → 两个通道都无从判定，记
    /// `cusum.secondaryGateUnassessable` 降级（R-8-8：无基线的通道跳过；两个都跳过时门按「没有正向证据」关着）。
    /// 重置与解码同上。
    public var lastSecondaryAssessedDay: Int?
    /// 按 WHOOP 硬件更换处理过的行下标，升序（ModelEngine 2.5.0，阶段 4 Task 4）：第 0 步见到 `rows[t].hardwareChanged` 时追加 t
    ///（`applyHardwareChange(at:)`）。nil = 从没有过（2.4.0 的 JSON 没有这个键，解出 nil；没有更换的序列一直是 nil，快照与 2.4.0 同形）。
    /// 引擎自己不读它——滞后基线与 SWC 带的下界每天从 `rows` 重算（`HardwareChangeFloor`），不进快照。它是给 `EngineService` 的
    /// 输入核对：用户改了换设备日期，已处理过的行 `rows[0...lastDayIndex]` 上的标记就与这里对不上，那是档案级的变化，必须全量重放
    ///（增量路径只推进新行，看不见旧行的标记变了）。是历史事实而不是检测器状态：两种重置都**不**清它。
    public var hardwareChangeDays: [Int]?
    /// δ_level 第 12 周重选（ModelEngine 2.6.0，阶段 4 Task 5；规格 5.1 / 14）：收集期的影子滤波器与累计的一步预测对数似然，
    /// 选定后是各键选定的 δ。2.5.0 的 JSON 没有这个键，解出 `DiscountSelectionState.initial(filters:)`（引擎版本一变 `EngineService`
    /// 即全量重放，缺省值只为「解得开」）。冷启动重置回初值（`resetColdStart`）；硬件更换同时置影子的倒计时（`applyHardwareChange`）。
    public var discountSelection: DiscountSelectionState
    /// 规格 12「模型状态损坏」兜底（ModelEngine 2.9.0，阶段 4 收口）：每个特征的连续被拒天数、每周一份的健康 DLM 状态、
    /// 重新初始化的日子（`FeatureStateGuard`）。第 6 步每天更新，所以正常序列里 11 个键都在（各至多两份状态）。
    /// 2.8.0 的 JSON 没有这个键，解出空字典（引擎版本一变 `EngineService` 即全量重放，缺省值只为「解得开」）。
    /// 是历史与检测器之外的数值状态：两种重置、硬件更换都**不**清它（重置不动 DLM 状态，这里的记录仍对得上）。
    public var stateGuards: [FeatureKey: FeatureStateGuard]
    /// 长期层专用趋势滤波器（裁定 R-F2，ModelEngine 2.11.0）：`EngineParameters.LongTerm.trendFilterKeys`（ln rMSSD）各一份，
    /// 第 6 步与主滤波器同输入步进、第 8 步长期层从它的斜率后验推 8 周累计变化（`LongTermTrendFilter`）。
    /// 2.10.0 的 JSON 没有这个键，解出按快照档案建的冷启动初值（引擎版本一变 `EngineService` 即全量重放，缺省值只为「解得开」）。
    /// DLM 状态与主滤波器一样不被两种重置清掉；冷启动重置只把打分夜计数归零（与主滤波器同一处理），硬件更换置倒计时。
    public var longTermTrends: [FeatureKey: LongTermTrendFilter]
    /// 未确认 R1 夜的待补残差（阶段 7 Task 10，`AcuteTuning.feedUnconfirmedR1`，裁定 R-P7-15）：R1 判定夜（临时 EXOGENOUS，当夜
    /// 确认层按缺失推进）本该喂的 RHR 基线 z。次夜 R1b 不成立且次夜有 RHR z → 先补喂它再喂次夜（`UnivariateCUSUM.feedLate`）；
    /// 成立、次夜缺观测或检测器重置 → 丢弃。只在变体开启时写：nil 时合成编码不写键，现行快照 JSON 不变。
    public var pendingR1Residual: Double?
    /// 急性激活过的夜（阶段 7 Task 10，`AcuteActivityRecord`）：Qn 干净窗排除它们。只在 `AcuteTuning` 用 Qn 刻度时写；nil 不写键。
    public var acuteActivity: AcuteActivityRecord?
    /// 门变体的逐通道记忆（阶段 7 Task 10，`SecondaryGateMemory`）。只在门变体开启时写；nil 不写键。
    public var gateMemory: SecondaryGateMemory?
    /// The Apple acute-gap candidates' gate memory (`AppleGateMemory`; preregistration
    /// `docs/plans/2026-11-02-apple-acute-gap-preregistration.md`, Stage A, lab only). Written only while one of their gate parts is
    /// on for an Apple Watch profile; nil writes no key, so a production snapshot's JSON is unchanged.
    public var appleGateMemory: AppleGateMemory?

    public init(
        engineVersion: String,
        seed: UInt64,
        profile: UserProfile,
        calibrationSimulations: Int,
        lastDayIndex: Int,
        lastCycleID: CycleID?,
        firstScoredDay: Int?,
        filters: [FeatureKey: FeatureFilterState],
        acute: AcuteRuleState,
        cusum: CUSUMState,
        swc: SWCState,
        calibration: ARCalibrationResult?,
        lastCalibrationDay: Int?,
        relabels: [Int: ContextLabel],
        lastLongTermEvalDay: Int?,
        lastBehaviorEvalWeek: Int?,
        anchor: MenstrualAnchor? = nil,
        lastSecondaryElevatedDay: Int? = nil,
        lastSecondaryAssessedDay: Int? = nil,
        hardwareChangeDays: [Int]? = nil,
        discountSelection: DiscountSelectionState? = nil,
        stateGuards: [FeatureKey: FeatureStateGuard] = [:],
        longTermTrends: [FeatureKey: LongTermTrendFilter]? = nil,
        pendingR1Residual: Double? = nil,
        acuteActivity: AcuteActivityRecord? = nil,
        gateMemory: SecondaryGateMemory? = nil,
        cycleModel: CycleModel? = nil,
        appleGateMemory: AppleGateMemory? = nil
    ) {
        self.engineVersion = engineVersion
        self.seed = seed
        self.profile = profile
        self.calibrationSimulations = calibrationSimulations
        self.lastDayIndex = lastDayIndex
        self.lastCycleID = lastCycleID
        self.firstScoredDay = firstScoredDay
        self.filters = filters
        self.acute = acute
        self.cusum = cusum
        self.swc = swc
        self.calibration = calibration
        self.lastCalibrationDay = lastCalibrationDay
        self.relabels = relabels
        self.lastLongTermEvalDay = lastLongTermEvalDay
        self.lastBehaviorEvalWeek = lastBehaviorEvalWeek
        self.anchor = anchor
        self.lastSecondaryElevatedDay = lastSecondaryElevatedDay
        self.lastSecondaryAssessedDay = lastSecondaryAssessedDay
        self.hardwareChangeDays = hardwareChangeDays
        self.discountSelection = discountSelection ?? .initial(filters: filters)
        self.stateGuards = stateGuards
        self.longTermTrends = longTermTrends ?? LongTermTrendFilter.initial(profile: profile)
        self.pendingR1Residual = pendingR1Residual
        self.acuteActivity = acuteActivity
        self.gateMemory = gateMemory
        self.cycleModel = cycleModel
        self.appleGateMemory = appleGateMemory
    }

    /// 冷启动初值：每个特征用规格 5.6 的先验（warmup 空，R-4-5 的宽先验），确认层阈值取校准前的 iid 起点 3.0（R-9-2），
    /// δ_level 重选处在收集期（影子从同一份先验起步，2.6.0），其余全部为空。`profile` 与 `calibrationSimulations` 从此固定在快照里；`anchor` 可随后由调用方更新。
    /// warmup 空是阶段 4 Task 2 的明文裁定（接受宽先验，不实现规格 5.6 的 RHR / VO2 max / 步速 / 呼吸率窗口中心），
    /// 理由见 `FeatureModelSpecs.prior(for:profile:warmup:)`，测试 `WarmupPriorRulingTests`、`CalibrationGateCoversWarmupTests`。
    public static func initial(
        profile: UserProfile,
        seed: UInt64,
        calibrationSimulations: Int = EngineParameters.CUSUM.calibrationSimulations,
        anchor: MenstrualAnchor? = nil,
        cycleModel: CycleModel? = nil
    ) -> EngineSnapshot {
        var filters: [FeatureKey: FeatureFilterState] = [:]
        for key in FeatureKey.allCases {
            filters[key] = FeatureFilterState(dlm: FeatureModelSpecs.prior(for: key, profile: profile, warmup: []))
        }
        return EngineSnapshot(
            engineVersion: ModelEngine.version,
            seed: seed,
            profile: profile,
            calibrationSimulations: calibrationSimulations,
            lastDayIndex: -1,
            lastCycleID: nil,
            firstScoredDay: nil,
            filters: filters,
            acute: AcuteRuleState(),
            cusum: CUSUMState.initial(),
            swc: SWCState(),
            calibration: nil,
            lastCalibrationDay: nil,
            relabels: [:],
            lastLongTermEvalDay: nil,
            lastBehaviorEvalWeek: nil,
            anchor: anchor,
            cycleModel: cycleModel
        )
    }

    // MARK: - 重置（规格 5.7 / 7.1，由 EngineRunner 在第 0 步调用）

    /// 连续缺失 >14 天：重置检测器统计量。急性状态机回到初值但保留 `lastRedDay`（红色屏蔽窗不因缺失缩短）；
    /// CUSUM 清零统计量与 alarmDay、保留阈值。校准结果、SWC 带、事后改标是历史事实，保留（R-10-2 第 5 条；R-14-1：
    /// SWC 带**不**重置——带是最近 28 行的统计量，建立后由 `SWCBand.maintainBand` 每天重算（R-F1），缺失期后自然更新）。
    /// 滞后基线无状态（每天从 rows 重算），不需要重置。
    mutating func resetDetectors() {
        acute = AcuteRuleState(lastRedDay: acute.lastRedDay)
        cusum.resetDetector()
        pendingR1Residual = nil   // 待补残差跟着 R1 的待定一起作废（阶段 7 Task 10；现行恒为 nil）
    }

    /// WHOOP 硬件更换（规格 5.7；阶段 4 Task 4，ModelEngine 2.5.0）：第 t 行是用户登记的更换后第一行。
    /// - `hardwareChangeFeatureKeys` 的滤波器置 `hardwareChangeDaysRemaining = hardwareChangeDurationDays`（14）：当天起 14 个日历天
    ///   水平过程噪声 ×10（`FeatureFilter.step` 施加并递减），基线快速重估而不丢历史；已在倒计时中的从头再计。
    /// - 在 `resetDetectors()` 之上再把 SWC 带换成 `SWCState()`：设备间的系统偏差是阶跃，带着更换前的统计量继续，CUSUM 与 R2
    ///   会把它读成连续多夜的偏离、SWC 带报「低于 / 高于」数周。`lastRedDay`（行为层屏蔽）、校准结果与阈值、事后改标、DLM 状态保留。
    ///   滞后基线与 SWC 带之后只取 t 及以后的夜（`HardwareChangeFloor`，每天从 rows 算），所以两者要等更换后的夜攒够才恢复。
    /// - 在 `hardwareChangeDays` 记下 t（给 `EngineService` 核对输入用，见该字段）。
    mutating func applyHardwareChange(at t: Int) {
        for key in EngineParameters.hardwareChangeFeatureKeys {
            filters[key]?.hardwareChangeDaysRemaining = EngineParameters.hardwareChangeDurationDays
            // 长期层专用趋势滤波器（R-F2）同一倒计时：×10 只加在水平那一格（R4-4-1），斜率不吸收设备阶跃。
            longTermTrends[key]?.filter.hardwareChangeDaysRemaining = EngineParameters.hardwareChangeDurationDays
        }
        // 收集期的影子与主滤波器同输入步进（2.6.0）：倒计时一起置，否则影子的 ℓ 与「从头用这个 δ」对不上。
        discountSelection.startHardwareChange(
            for: EngineParameters.hardwareChangeFeatureKeys, days: EngineParameters.hardwareChangeDurationDays
        )
        resetDetectors()
        swc = SWCState()
        hardwareChangeDays = (hardwareChangeDays ?? []) + [t]
    }

    /// 连续缺失 >60 天：重新进入冷启动。在 `resetDetectors()` 之上再丢弃校准（阈值回到 iid 起点）、SWC 带、
    /// 首个打分日、长期层与行为层的节拍，各滤波器的打分夜计数归零（R-13-1：`scoredNights` 与 `daysSinceFirstScored` 都归零）。
    /// DLM 状态与 `relabels` 保留：折扣已让协方差随缺失膨胀，先验不必重建；改标是历史事实。
    /// δ_level 重选回到收集期初值（2.6.0）：已选的 δ 清空（主滤波器回到 0.97，`EngineRunContext` 当天重建模型）、影子从此刻的
    /// 主滤波器重新复制，新的首个打分日 + 84 天再选。缺失期间每天命中，与其它重置一样是幂等的。
    mutating func resetColdStart() {
        resetDetectors()
        cusum = CUSUMState.initial()
        swc = SWCState()
        calibration = nil
        lastCalibrationDay = nil
        firstScoredDay = nil
        lastLongTermEvalDay = nil
        lastBehaviorEvalWeek = nil
        for key in FeatureKey.allCases {
            filters[key]?.scoredNightCount = 0
            longTermTrends[key]?.filter.scoredNightCount = 0
        }
        discountSelection = .initial(filters: filters)
    }
}

// MARK: - Codable

/// 编码走合成实现；解码手写，只为后加的非可选字段用 `decodeIfPresent`：2.6.0 的 `discountSelection`（缺键 → 按解出的 `filters` 建初值）、
/// 2.9.0 的 `stateGuards`（缺键 → 空字典）、2.11.0 的 `longTermTrends`（缺键 → 按解出的档案建冷启动初值）。
/// 其余字段与合成解码相同：可选字段缺键解出 nil（阶段 7 Task 10 的三个急性变体字段、Task 12 的 `cycleModel` 同此）。
extension EngineSnapshot {
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        engineVersion = try container.decode(String.self, forKey: .engineVersion)
        seed = try container.decode(UInt64.self, forKey: .seed)
        profile = try container.decode(UserProfile.self, forKey: .profile)
        calibrationSimulations = try container.decode(Int.self, forKey: .calibrationSimulations)
        lastDayIndex = try container.decode(Int.self, forKey: .lastDayIndex)
        lastCycleID = try container.decodeIfPresent(CycleID.self, forKey: .lastCycleID)
        firstScoredDay = try container.decodeIfPresent(Int.self, forKey: .firstScoredDay)
        filters = try container.decode([FeatureKey: FeatureFilterState].self, forKey: .filters)
        acute = try container.decode(AcuteRuleState.self, forKey: .acute)
        cusum = try container.decode(CUSUMState.self, forKey: .cusum)
        swc = try container.decode(SWCState.self, forKey: .swc)
        calibration = try container.decodeIfPresent(ARCalibrationResult.self, forKey: .calibration)
        lastCalibrationDay = try container.decodeIfPresent(Int.self, forKey: .lastCalibrationDay)
        relabels = try container.decode([Int: ContextLabel].self, forKey: .relabels)
        lastLongTermEvalDay = try container.decodeIfPresent(Int.self, forKey: .lastLongTermEvalDay)
        lastBehaviorEvalWeek = try container.decodeIfPresent(Int.self, forKey: .lastBehaviorEvalWeek)
        anchor = try container.decodeIfPresent(MenstrualAnchor.self, forKey: .anchor)
        lastSecondaryElevatedDay = try container.decodeIfPresent(Int.self, forKey: .lastSecondaryElevatedDay)
        lastSecondaryAssessedDay = try container.decodeIfPresent(Int.self, forKey: .lastSecondaryAssessedDay)
        hardwareChangeDays = try container.decodeIfPresent([Int].self, forKey: .hardwareChangeDays)
        discountSelection = try container.decodeIfPresent(DiscountSelectionState.self, forKey: .discountSelection)
            ?? .initial(filters: filters)
        stateGuards = try container.decodeIfPresent([FeatureKey: FeatureStateGuard].self, forKey: .stateGuards) ?? [:]
        longTermTrends = try container.decodeIfPresent([FeatureKey: LongTermTrendFilter].self, forKey: .longTermTrends)
            ?? LongTermTrendFilter.initial(profile: profile)
        pendingR1Residual = try container.decodeIfPresent(Double.self, forKey: .pendingR1Residual)
        acuteActivity = try container.decodeIfPresent(AcuteActivityRecord.self, forKey: .acuteActivity)
        gateMemory = try container.decodeIfPresent(SecondaryGateMemory.self, forKey: .gateMemory)
        cycleModel = try container.decodeIfPresent(CycleModel.self, forKey: .cycleModel)
        appleGateMemory = try container.decodeIfPresent(AppleGateMemory.self, forKey: .appleGateMemory)
    }
}
