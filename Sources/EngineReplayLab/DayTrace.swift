import AgeEngine
import Foundation
import ModelEngine
import VitalsCore

/// 引擎一天的回放记录：`DailyEngineOutput` 里统计要用的部分，加上输出里没有、要从快照前后读的几样
///（当天生效的决策阈 h、当天有无在确认层之前清零、当天有无完成一次校准、RHR 基线的中位数与 MAD）。
public struct DayTrace: Sendable, Equatable {
    /// 行下标（引擎的第 t 天）。
    public let row: Int
    /// 对应的生活计划夜（占位行取前一行的夜 + 1）。
    public let night: Int
    public let isScored: Bool
    /// 本行 Apple 日聚合覆盖了几个白天：生产口径恒为 1（窗只含起床那一天）；旧口径下没戴 WHOOP 的夜让前一周期延长、
    /// 窗内步数按天累加，可以 > 1；占位行为 0。
    public let daytimeSpan: Int
    public let layers: ActiveLayers
    /// 当夜有效标签（行标签 ∪ 急性层追加 ∪ 当时已有的改标）。
    public let labels: Set<ContextLabel>
    public let acute: AcuteVerdict
    public let isYellow: Bool
    public let cusumStatistic: Double
    public let cusumIsRed: Bool
    /// 喂给确认层的残差：基线 RHR z，EXOGENOUS / TRANSIENT_IMMUNE 夜为 nil（`EngineParameters.Runner.cusumExcludedLabels`）。
    public let cusumResidual: Double?
    /// 当夜睡眠 RHR 观测（检测器看到的值；校准夜为 nil）。
    public let rhr: Double?
    /// 当天 RHR 滞后基线的中位数与 MAD（与引擎第 3 步同一输入重算，只算 RHR 通道）。
    public let rhrMedian: Double?
    public let rhrMAD: Double?
    /// 当夜呼吸率与皮温的基线 z（引擎第 3 步；缺基线或缺观测为 nil）。R2 的次要通道，确认层门控反事实用。
    public let respiratoryZ: Double?
    public let skinTempZ: Double?
    /// 当天确认层用的决策阈 h（未乘 R0 倍数）。
    public let threshold: Double
    /// 当夜带 R0 上下文标签（阈值 ×1.5、不单独触发）。
    public let hasContextLabel: Bool
    /// 确认层在当天的 CUSUM 步之前被清零（连续缺失重置或 R3 撤销簇）。
    public let resetBeforeStep: Bool
    public let kiviniemiTrigger: Bool
    /// 逐日带位置（没有滞回；动作 D 的「带下」来源）。
    public let band: BandPosition
    /// 引擎的持续带位置（坡度档滞回，阶段 7 Task 16，`DailyEngineOutput.sustainedBand`）：生产档位读它（`productionTier`）。
    /// 手搭轨迹不给时等于 `band`（(m, n) = (0, 1)）。
    public let sustainedBand: BandPosition
    /// 当天 SWC 带（`SWCBand.step` 重算之后）的中心与半宽、7 日均值：实验室按 `TierPolicyVariant` 离线重算持续带用的三样
    ///（与引擎推进 `SustainedBandState` 的输入逐位相同）。带层未激活、带未建立或均值不可算时为 nil。
    public let swcCenter: Double?
    public let swcHalfWidth: Double?
    public let swcRolling7Mean: Double?
    /// 当天第 0 步把 SWC 状态换成了初值（冷启动重置或硬件更换）：持续带回到带内、候选清空（离线重算在这一天同样清）。
    public let swcStateReset: Bool
    public let longTermFindings: [LongTermFinding]
    public let behaviorFindings: [BehaviorFinding]
    /// 当天完成的校准（首次或重校准）。
    public let calibration: ARCalibrationResult?
    /// 当天确认层所用阈值出自的那次校准的 φ（尚未校准为 nil）。
    public let activePhi: Double?
    /// 当天睡眠 RHR 的 DLM 水平（`features[.sleepRHR].level`；当日无该特征输出为 nil）。冻结上限的反事实用它量急性期的基线污染。
    public let rhrLevel: Double?
    /// 当天 SpO2 的 DLM 水平。SpO2 只有水平块（G = I、无回归）：冻结日水平与前一日逐位相同，不冻结且有观测的日子必然移动——
    /// 引擎当天的冻结信号在输出里的唯一可观测痕迹，用来核对实验室对冻结上限的重算（`LevelFreezeCapVariant.frozenDays`）。
    public let spo2Level: Double?
    /// 当天没有输出的特征：R-2-2 拒掉了该特征的一步（滤波结果或更新后状态含非有限值、水平方差为负），状态回退到步前。
    /// 第 11.3 节的「DLM 数值失效」按它判（某特征至少一天在这里）；布局不符同样没有输出，回放里不会发生。
    public let featuresWithoutOutput: Set<FeatureKey>
    /// 当天 ln rMSSD 的 d_t（`features[.lnRMSSD].deviationFromLevel`；无观测为 nil）。动作 D 的「单夜骤降」来源用（`SlopeTierTally`）。
    public let lnRMSSDDeviation: Double?
    /// 长期层激活的日子里，ln rMSSD 专用趋势滤波器当天的斜率后验与长期层评估的其余输入（裁定 R-F3 的网格离线重评用，`HRVTrendSample`）。
    /// 未激活或状态布局不符为 nil。
    public let hrvTrend: HRVTrendSample?
    /// 当夜睡眠 RHR 与 ln rMSSD 的基线 z（引擎第 3 步，不论标签；阶段 7 Task 2 的急性诊断 AB 表用）。
    public let rhrZ: Double?
    public let lnRMSSDZ: Double?
    /// 当夜协变量的状态（阶段 7 Task 14 的 AF 表，`CovariateBuilder.regressors` 同一输入）：nil = 历史统计量未建立（冷启动，
    /// HRV / 睡眠 RHR 不入滤波）；空 = 三列齐全；非空 = 已建立而当夜缺的列（0 strain、1 TST、2 入睡），新版对它们边缘化。
    public let missingCovariateColumns: [Int]?
    /// 当夜 ln rMSSD / 睡眠 RHR 的观测真的进了主滤波器的更新（`features[key].standardizedInnovation` 非 nil：有观测、掩码不是 `.none`）。
    public let lnRMSSDUpdated: Bool
    public let rhrUpdated: Bool
    /// 当天睡眠 RHR 的 d_t（`features[.sleepRHR].deviationFromLevel`；无观测为 nil）。阶段 7 Task 25 的 AA 表：行为关联的「次夜睡眠 RHR」结局。
    public let rhrDeviation: Double?
    /// 这一步之后引擎的全部事后改标（`EngineSnapshot.relabels`），只在这一步改了它时记（没变为 nil）。车道 I T38 的离线 SWC 重算按它
    /// 复原每一步 SWC 看到的改标（改标只在第 0–1 步变，SWC 是第 7 步，所以步后的就是 SWC 那一刻的）。
    public let relabelsChanged: [Int: ContextLabel]?
    /// Apple 口径的夜：当夜 SDNN（毫秒）的 ln 与样本数（车道 I T38；WHOOP 口径、没戴与占位行为 nil）。引擎不读它。
    public let lnSDNN: Double?
    public let sdnnSampleCount: Int?
    /// 确认成立但次要通道门没开（`DailyEngineOutput.cusumGateWithheld`；阶段 7 Task 21 的 Y 表）。
    public let cusumGateWithheld: Bool
    /// 夜前白天零步心率的辅助 z（`DailyEngineOutput.baselineAuxiliaryZ`；阶段 7 Task 13 的 X 表）。没有白天心率或基线不足时 nil。
    public let daytimeHeartZ: Double?
    /// The reset the engine's step 0 applied before this day (spec 5.7: more than 14 missing days reset the detectors, more
    /// than 60 re-enter the cold start); the TS-6 realism tables count them (metric (b)).
    public let resetKind: ResetKind
    /// The standardized innovations (`FeatureDailyOutput.standardizedInnovation`, clipped ±3) of the night's total sleep time and
    /// sleep onset and of the row's own daytime steps: each against the person's own level and workday pattern. Read only by the
    /// figure's daily-age preview (`DailyAgeEvaluation`, section 43); nil without a reading.
    public let totalSleepInnovation: Double?
    public let sleepOnsetInnovation: Double?
    public let stepsInnovation: Double?

    public init(
        row: Int, night: Int, isScored: Bool, daytimeSpan: Int, layers: ActiveLayers, labels: Set<ContextLabel>,
        acute: AcuteVerdict, isYellow: Bool, cusumStatistic: Double, cusumIsRed: Bool, cusumResidual: Double?,
        rhr: Double?, rhrMedian: Double?, rhrMAD: Double?, respiratoryZ: Double?, skinTempZ: Double?,
        threshold: Double, hasContextLabel: Bool, resetBeforeStep: Bool, kiviniemiTrigger: Bool, band: BandPosition,
        longTermFindings: [LongTermFinding], behaviorFindings: [BehaviorFinding], calibration: ARCalibrationResult?,
        activePhi: Double?, rhrLevel: Double? = nil, spo2Level: Double? = nil, featuresWithoutOutput: Set<FeatureKey> = [],
        lnRMSSDDeviation: Double? = nil, hrvTrend: HRVTrendSample? = nil, rhrZ: Double? = nil, lnRMSSDZ: Double? = nil,
        missingCovariateColumns: [Int]? = [], lnRMSSDUpdated: Bool = false, rhrUpdated: Bool = false,
        sustainedBand: BandPosition? = nil, swcCenter: Double? = nil, swcHalfWidth: Double? = nil, swcRolling7Mean: Double? = nil,
        swcStateReset: Bool = false,
        rhrDeviation: Double? = nil,
        relabelsChanged: [Int: ContextLabel]? = nil, lnSDNN: Double? = nil, sdnnSampleCount: Int? = nil,
        cusumGateWithheld: Bool = false, daytimeHeartZ: Double? = nil, resetKind: ResetKind = .none,
        totalSleepInnovation: Double? = nil, sleepOnsetInnovation: Double? = nil, stepsInnovation: Double? = nil
    ) {
        self.row = row
        self.night = night
        self.isScored = isScored
        self.daytimeSpan = daytimeSpan
        self.layers = layers
        self.labels = labels
        self.acute = acute
        self.isYellow = isYellow
        self.cusumStatistic = cusumStatistic
        self.cusumIsRed = cusumIsRed
        self.cusumResidual = cusumResidual
        self.rhr = rhr
        self.rhrMedian = rhrMedian
        self.rhrMAD = rhrMAD
        self.respiratoryZ = respiratoryZ
        self.skinTempZ = skinTempZ
        self.threshold = threshold
        self.hasContextLabel = hasContextLabel
        self.resetBeforeStep = resetBeforeStep
        self.kiviniemiTrigger = kiviniemiTrigger
        self.band = band
        self.sustainedBand = sustainedBand ?? band
        self.swcCenter = swcCenter
        self.swcHalfWidth = swcHalfWidth
        self.swcRolling7Mean = swcRolling7Mean
        self.swcStateReset = swcStateReset
        self.longTermFindings = longTermFindings
        self.behaviorFindings = behaviorFindings
        self.calibration = calibration
        self.activePhi = activePhi
        self.rhrLevel = rhrLevel
        self.spo2Level = spo2Level
        self.featuresWithoutOutput = featuresWithoutOutput
        self.lnRMSSDDeviation = lnRMSSDDeviation
        self.hrvTrend = hrvTrend
        self.rhrZ = rhrZ
        self.lnRMSSDZ = lnRMSSDZ
        self.missingCovariateColumns = missingCovariateColumns
        self.lnRMSSDUpdated = lnRMSSDUpdated
        self.rhrUpdated = rhrUpdated
        self.rhrDeviation = rhrDeviation
        self.relabelsChanged = relabelsChanged
        self.lnSDNN = lnSDNN
        self.sdnnSampleCount = sdnnSampleCount
        self.cusumGateWithheld = cusumGateWithheld
        self.daytimeHeartZ = daytimeHeartZ
        self.resetKind = resetKind
        self.totalSleepInnovation = totalSleepInnovation
        self.sleepOnsetInnovation = sleepOnsetInnovation
        self.stepsInnovation = stepsInnovation
    }

    /// 生产档位（与结算同一条链：`StatusItem.tier`，带位置取引擎的持续带；AgeEngine 3.6.0）。TRAVEL、未打分、不可评估 → nil。
    public var productionTier: StatusTier? {
        tier(band: sustainedBand)
    }

    /// 以给定的带位置取档（急性黄 / 确认红 → Recover，TRAVEL / 未打分 / 不可用 → nil；`StatusItem.tier` 的规则本体）。
    public func tier(band position: BandPosition) -> StatusTier? {
        StatusItem.tier(band: position, acuteIsYellow: isYellow, cusumIsRed: cusumIsRed, labels: labels, isScored: isScored)
    }

    /// 当夜确认层越阈（有残差、层已激活、统计量 > h × R0 倍数）。与 `UnivariateCUSUM.step` 的 `isOverThreshold` 同一判据。
    public var isOverThreshold: Bool {
        guard layers.acuteCUSUM, cusumResidual != nil else { return false }
        return cusumStatistic > threshold * contextThresholdMultiplier
    }

    /// The R0 multiplier the engine applied to the night's threshold (`AcuteRuleEngine.step`): the largest of its R0 labels'
    /// multipliers (`EngineParameters.Labels.thresholdMultiplier`: 1.5, CLOCK_SHIFT 1.25 since phase 7 Task 15), 1 without an R0
    /// label. A night marked R0 whose labels name none of the R0 labels (hand-built traces) takes 1.5.
    ///
    /// Until 3 November 2026 this and `CUSUMVariant` used 1.5 on every R0 night, so on a night whose only R0 label is CLOCK_SHIFT they
    /// differed from the engine (found by the Apple acute-gap diagnosis; the preregistration's question 5, fixed as Roger approved
    /// on 3 November 2026). Sections of `docs/replay-results.md` recorded before then stay as recorded.
    public var contextThresholdMultiplier: Double {
        guard hasContextLabel else { return 1 }
        return EngineParameters.Labels.thresholdMultiplier(labels: labels, r0Labels: EngineParameters.AcuteRules.contextLabels)
            ?? EngineParameters.AcuteRules.contextThresholdMultiplier
    }
}
