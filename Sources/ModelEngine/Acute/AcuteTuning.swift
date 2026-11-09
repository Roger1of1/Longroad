import Foundation
import VitalsCore

/// 急性层 A3 的七个部件（阶段 7 Task 10，计划第 4.7 节；裁定 R-P7-12…16）做成可注入的变体。`EngineRunner.replay` / `advance`
/// 的 `tuning:` 缺省 `.production`；别的值只给回放实验室的预注册网格（AE 表）与测试。
///
/// `.production` 是唯一的生产值。Task 10 时它等于 `.legacy`（2.11.0 的急性层）；Task 11 第四轮（裁定 R-P7-C12、C13）按预注册的判定 (ii)
/// 把它换成 `.a3Adopted`（ModelEngine 2.14.0）。`.legacy` 在 2.14.0 上与 2.13.0 逐位相同（`AcuteTuningParityTests`）。
///
/// 同一条快照逐日推进时必须始终传同一个 `tuning`（增量 = 全量只在同一设置下成立，与 `levelFreezeCapDays` 同一约定）。
public struct AcuteTuning: Sendable, Hashable {

    /// z 的分母从哪来（位置恒为 15 夜滞后中位）。
    public enum ScaleSource: Sendable, Hashable {
        /// 15 夜滞后窗的 1.4826 × MAD（2.11.0）。
        case mad15
        /// t−`windowStart`…t−`windowEnd` 的干净夜（有效标签不含基线剔除集、检测器可用、不在急性激活期）的 Qn；
        /// 某通道干净夜 < `minimumNights` 时该通道退回 15 夜 MAD（裁定 R-P7-12）。
        case qnClean(windowStart: Int, windowEnd: Int, minimumNights: Int)
    }

    /// 逐通道的 z 分母绝对下限：z = (x − 中位) / max(刻度, 下限)。nil = 不设。女性皮温下限 0.3 °C 照旧由
    /// `BaselineOptions.skinTempScaleFloor` 给（规格 7.1），`skinTempMale` 只对男性档案生效。
    public struct Floors: Sendable, Hashable {
        public let sleepRHR: Double?
        public let respiratoryRate: Double?
        public let skinTempMale: Double?
        public let lnRMSSD: Double?

        public init(sleepRHR: Double? = nil, respiratoryRate: Double? = nil, skinTempMale: Double? = nil, lnRMSSD: Double? = nil) {
            self.sleepRHR = sleepRHR
            self.respiratoryRate = respiratoryRate
            self.skinTempMale = skinTempMale
            self.lnRMSSD = lnRMSSD
        }

        /// 不设任何下限（2.11.0）。
        public static let none = Floors()

        /// 按档案解析成逐通道的下限（只含设了的通道）。
        public func resolved(for profile: UserProfile) -> [AcuteChannel: Double] {
            var floors: [AcuteChannel: Double] = [:]
            if let sleepRHR { floors[.sleepRHR] = sleepRHR }
            if let respiratoryRate { floors[.respiratoryRate] = respiratoryRate }
            if let skinTempMale, profile.sex != .female { floors[.skinTemp] = skinTempMale }
            if let lnRMSSD { floors[.lnRMSSD] = lnRMSSD }
            return floors
        }

        /// 设了下限的通道数（离 `.none` 的改动数）。
        var count: Int {
            [sleepRHR, respiratoryRate, skinTempMale, lnRMSSD].compactMap { $0 }.count
        }
    }

    /// 校准用的 AR(1) 系数怎么估。
    public enum PhiEstimator: Sendable, Hashable {
        /// 剔除后按天序拼接的残差上做 Yule–Walker，< 30 个估不出取 0（2.11.0；缺陷 4）。
        case splicedYuleWalkerZeroFallback
        /// 日历相邻的干净对估 r₁，按 `priorPairs` 对向 `shrinkTarget` 收缩，裁到 `bounds`；< `minimumPairs` 对取目标值
        ///（`AdjacentPairPhi`，裁定 R-P7-13）。
        case adjacentPairs(shrinkTarget: Double, priorPairs: Double, minimumPairs: Int, bounds: ClosedRange<Double>)
    }

    /// 阈值 h 怎么校准（目标 ARL0、k、模拟条数、路径长度、二分与截断不变）。
    public enum Calibration: Sendable, Hashable {
        /// AR(1) 模拟、边际方差 1（2.11.0）。
        case unitVarianceAR1
        /// AR(1) 模拟、边际 SD = 校准残差的 Qn（≥ 30 个，否则 1）（裁定 R-P7-14 主方案）。
        case empiricalVarianceAR1
        /// 平稳块自助法重采用户自己的残差（R0 夜除以 `r0Scale` 后纳入；≥ 60 个才用，否则退回经验方差）（R-P7-14 变体）。
        case blockBootstrap(meanBlockLength: Double, r0Scale: Double)
    }

    /// R1「睡眠结构较前一夜变差」的判据。
    public enum SleepWorsenedCriteria: Sendable, Hashable {
        /// REM −15 分、TST −30 分、SpO₂ −0.5 点三选一，与前一夜比（2.11.0）。
        case fixedDeltas
        /// REM 或 SpO₂ 的滞后基线 z ≤ `threshold` 之一（辅助通道，同一窗与刻度来源），或 TST 比前夜短 ≥ 30 分（裁定 R-P7-16）。
        case zBased(threshold: Double)
    }

    /// 确认层次要通道门。
    public enum GateVariant: Sendable, Hashable {
        /// 当夜或前 2 夜呼吸率 z ≥ 2，或非 R4 热夜的皮温 z ≥ 2（2.3.0 起）。
        case current
        /// 同上，但窗里只有皮温证据时，还要窗里（当夜或前 2 夜）有一夜呼吸率 z ≥ `z`（第 14.H / 16.H 表「门 + 皮温夜要 RR z ≥ 1」）。
        case skinNightsNeedRespiratory(z: Double)
        /// 现行门 OR 白天零步心率（阶段 7 Task 13，裁定 R-P7-38）：行 t 或行 t − 1 的夜前白天零步心率辅助 z ≥ `z`（只确认：不进 R2、R1、
        /// CUSUM 残差、黄，不单独报红）。手表不记白天心率时与 `.current` 逐位相同。
        case withDaytimeHeartRate(z: Double)
    }

    public let scale: ScaleSource
    public let floors: Floors
    public let phi: PhiEstimator
    public let calibration: Calibration
    /// 未确认的 R1 夜补喂（裁定 R-P7-15）：R1 夜的残差暂存进快照，次夜 R1b 不成立 → 先喂昨夜再喂今夜；成立 → 丢弃。
    public let feedUnconfirmedR1: Bool
    public let sleepWorsened: SleepWorsenedCriteria
    public let gate: GateVariant
    /// 确认层决策阈的倍数 m（T11 第四轮，裁定 R-P7-C12）：每次校准后写进确认层的阈值 = m × 校准出的 h（`ARCalibrationResult` 仍记未乘的 h；
    /// R0 夜的 ×1.5 照旧乘在它上面）。校准之前的 iid 起点不乘：确认层第 9 周才激活，首次校准就在激活的前一天，起点在激活期内用不上。
    /// 1 = 不乘，与不带这个标量逐位相同（x × 1.0 在 IEEE 754 下精确）。
    public let thresholdScale: Double
    /// The Apple acute-gap candidates' parts (preregistration `docs/plans/2026-11-02-apple-acute-gap-preregistration.md`, Stage A,
    /// lab only), read only on a profile whose night source is Apple Watch (`AppleAcuteParts.applying(to:)`). `.production` (every
    /// part off) is the default of every tuning here, so every existing tuning's outputs are unchanged bit for bit.
    public let apple: AppleAcuteParts

    public init(
        scale: ScaleSource = .mad15,
        floors: Floors = .none,
        phi: PhiEstimator = .splicedYuleWalkerZeroFallback,
        calibration: Calibration = .unitVarianceAR1,
        feedUnconfirmedR1: Bool = false,
        sleepWorsened: SleepWorsenedCriteria = .fixedDeltas,
        gate: GateVariant = .current,
        thresholdScale: Double = 1,
        apple: AppleAcuteParts = .production
    ) {
        precondition(thresholdScale.isFinite && thresholdScale > 0, "thresholdScale 必须是正有限数，收到 \(thresholdScale)")
        self.scale = scale
        self.floors = floors
        self.phi = phi
        self.calibration = calibration
        self.feedUnconfirmedR1 = feedUnconfirmedR1
        self.sleepWorsened = sleepWorsened
        self.gate = gate
        self.thresholdScale = thresholdScale
        self.apple = apple
    }

    /// The same tuning with the Apple acute-gap parts `apple` (the lab's `--apple-acute-gap` cells start from `.production`).
    public func with(apple: AppleAcuteParts) -> AcuteTuning {
        AcuteTuning(
            scale: scale, floors: floors, phi: phi, calibration: calibration, feedUnconfirmedR1: feedUnconfirmedR1,
            sleepWorsened: sleepWorsened, gate: gate, thresholdScale: thresholdScale, apple: apple
        )
    }

    /// ModelEngine 2.11.0 的急性层（A3 之前）。
    public static let legacy = AcuteTuning()

    /// T11 第四轮采纳的组合（4-01 = 3-03 × h 1.00；回放第 20.4 节、裁定 R-P7-C13）：15 夜 MAD 刻度不变，呼吸率分母下限 0.3 rpm、
    /// 男性皮温下限 0.2 °C、ln rMSSD 下限 0.05，R1 的「睡眠变差」改 z 基（REM / SpO₂ 的滞后基线 z ≤ −1.5，或总睡眠比前夜短 ≥ 30 分）；
    /// φ、校准、R1 补喂、门与阈值倍数都是现行。
    public static let a3Adopted = AcuteTuning(
        floors: Floors(
            respiratoryRate: EngineParameters.AcuteScale.productionRespiratoryRateFloor,
            skinTempMale: EngineParameters.AcuteScale.skinTempMaleFloor,
            lnRMSSD: EngineParameters.AcuteScale.lnRMSSDFloor
        ),
        sleepWorsened: zBasedSleepWorsened
    )

    /// 唯一的生产值：ModelEngine 2.14.0 起 = `.a3Adopted`（Task 10 时 = `.legacy`）。
    public static let production = a3Adopted

    // MARK: - 预注册网格的候选部件（计划 Task 10；常量在 `EngineParameters.AcuteScale`）

    /// 刻度候选 `qnClean(67, 7, 30)`。
    public static let qnCleanScale = ScaleSource.qnClean(
        windowStart: EngineParameters.AcuteScale.cleanWindowStartDays,
        windowEnd: EngineParameters.AcuteScale.cleanWindowEndDays,
        minimumNights: EngineParameters.AcuteScale.cleanMinimumNights
    )

    /// φ 候选：相邻对（0.4, 30, 10, [0, 0.8]）。
    public static let adjacentPairPhi = PhiEstimator.adjacentPairs(
        shrinkTarget: EngineParameters.AcuteScale.phiShrinkTarget,
        priorPairs: EngineParameters.AcuteScale.phiPriorPairs,
        minimumPairs: EngineParameters.AcuteScale.phiMinimumPairs,
        bounds: EngineParameters.AcuteScale.phiBounds
    )

    /// 校准候选：块自助法（均块长 7、R0 ÷ 1.5）。
    public static let blockBootstrapCalibration = Calibration.blockBootstrap(
        meanBlockLength: EngineParameters.AcuteScale.bootstrapMeanBlockLength,
        r0Scale: EngineParameters.AcuteScale.bootstrapR0Scale
    )

    /// R1 判据候选：z ≤ −1.5。
    public static let zBasedSleepWorsened = SleepWorsenedCriteria.zBased(
        threshold: EngineParameters.AcuteScale.sleepWorsenedZThreshold
    )

    /// 门候选：皮温夜要 RR z ≥ 1。
    public static let skinNeedsRespiratoryGate = GateVariant.skinNightsNeedRespiratory(
        z: EngineParameters.AcuteScale.gateSkinRespiratorySupportZ
    )

    /// T13 的门变体（计划 T13，X 表）：现行生产 + 白天零步心率作门的第三通道（z ≥ 2）。采纳条件见计划 T13「预注册采纳条件」。
    public static let daytimeHeartRateGateVariant = AcuteTuning(
        scale: production.scale, floors: production.floors, phi: production.phi, calibration: production.calibration,
        feedUnconfirmedR1: production.feedUnconfirmedR1, sleepWorsened: production.sleepWorsened,
        gate: .withDaytimeHeartRate(z: EngineParameters.AcuteScale.daytimeHeartRateGateZ), thresholdScale: production.thresholdScale
    )

    // MARK: - 派生

    /// 相对 `.legacy` 改了几处（预注册平局规则「取改动更少的」：刻度、每个设了的下限、φ、校准、R1 补喂、R1 判据、门、阈值倍数各算一处）。
    public var changesFromLegacy: Int {
        var changes = floors.count
        if scale != .mad15 { changes += 1 }
        if phi != .splicedYuleWalkerZeroFallback { changes += 1 }
        if calibration != .unitVarianceAR1 { changes += 1 }
        if feedUnconfirmedR1 { changes += 1 }
        if sleepWorsened != .fixedDeltas { changes += 1 }
        if gate != .current { changes += 1 }
        if thresholdScale != 1 { changes += 1 }
        return changes
    }

    /// 干净窗要排除急性激活夜：只有 Qn 刻度用它，快照只在这时记黄夜与红夜（`EngineSnapshot.acuteActivity`）。
    var recordsAcuteActivity: Bool {
        if case .qnClean = scale { return true }
        return false
    }

    /// z 基 R1 判据要的辅助通道。
    var auxiliaryChannels: Set<AuxiliaryChannel> {
        if case .zBased = sleepWorsened { return Set(AuxiliaryChannel.allCases) }
        if case .withDaytimeHeartRate = gate { return [.daytimeRestingHeartRate] }
        return []
    }

    /// `RobustBaseline.assess` 从 t 往回读到的最远的滞后夜（不含皮温 60 日趋势）：Qn 干净窗的起点、或分层窗 49 / 标准窗 21。
    /// 急性激活的红事件期还要再往前 6 夜（红夜在窗前、事件期伸进窗里）。校准残差备忘按它作废（`EngineRunContext`）。
    /// The Apple acute-gap candidates' C5 fallback window reads rows t−s…t−7 (`AppleAcuteParts.baselineFallbackWindowStart`, lab
    /// only), so s counts too (engines review E4, 8 November 2026): an s above 49 would otherwise leave cached calibration z stale
    /// after a relabel and break "incremental = full replay". The same 49 for production (no fallback) and for today's s = 35.
    var baselineReach: Int {
        let standard = max(
            EngineParameters.Baseline.lutealWindowStartDays, EngineParameters.Baseline.lagStartDays,
            apple.baselineFallbackWindowStart ?? 0
        )
        guard case .qnClean(let windowStart, _, _) = scale else { return standard }
        return max(standard, windowStart + EngineParameters.AcuteScale.redActivityNights - 1)
    }

    /// 某通道 z 分母的有效下限：皮温取女性下限（`options.skinTempScaleFloor`，只有女性档案非 0）或男性下限，其余通道取本设置的逐通道下限；
    /// 没有为 0。与 `RobustBaseline.assess` 里分母的取法相同（按 `BaselineOptions.forProfile` 建的选项），供数据产品画「个人典型范围」时
    /// 与引擎的 z 同一个刻度（`Insights.BandCalculator`，裁定 R-P7-C14）。
    public func denominatorFloor(for channel: AcuteChannel, options: BaselineOptions) -> Double {
        switch channel {
        case .skinTemp:
            return options.skinTempScaleFloor > 0 ? options.skinTempScaleFloor : (floors.skinTempMale ?? 0)
        case .sleepRHR:
            return floors.sleepRHR ?? 0
        case .respiratoryRate:
            return floors.respiratoryRate ?? 0
        case .lnRMSSD:
            return floors.lnRMSSD ?? 0
        }
    }

    /// 本设置下 `RobustBaseline.assess` 的刻度参数：`acuteActiveDays` 由调用方按快照的记录与改标算出（只在 Qn 刻度时有用）。
    /// 公开给 `lr-inspect` 第 9 节按同一口径重算诊断。
    /// The Apple acute-gap candidates' C5 (`AppleAcuteParts.baselineFallbackWindowStart`) rides along on an Apple Watch profile;
    /// `.production` leaves it nil, the existing path.
    public func baselineScale(profile: UserProfile, acuteActiveDays: Set<Int>) -> BaselineScale {
        BaselineScale(
            source: scale,
            floors: floors.resolved(for: profile),
            acuteActiveDays: recordsAcuteActivity ? acuteActiveDays : [],
            auxiliary: auxiliaryChannels,
            fallbackWindowStart: apple.applying(to: profile).baselineFallbackWindowStart
        )
    }
}
