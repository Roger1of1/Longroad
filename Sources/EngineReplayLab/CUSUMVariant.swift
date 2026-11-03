import Foundation
import ModelEngine
import VitalsCore

/// 确认层的反事实变体：在同一份逐日轨迹上离线重算 CUSUM，量「改某个参数会怎样」，不改引擎。
///
/// 重算规则与 `UnivariateCUSUM.step` + `EngineRunner` 第 5 步逐条对应：S = max(0, S + z − k)；越阈 = S > h × R0 倍数
///（the engine's multiplier: 1.5, CLOCK_SHIFT alone 1.25, `DayTrace.contextThresholdMultiplier`; before 3 November 2026 this used 1.5 on
/// every R0 night, the defect the Apple acute-gap diagnosis found）；
/// 连续 `confirmationNights` 个观测夜越阈为确认成立（缺失夜打断连续），再过次要通道门（2.2.0）为红；红色后清零；
/// 门没开不报、不清零；缺失夜不动统计量、连续缺失 >14 夜清零；当天第 0 步重置或 R3 撤销簇在 CUSUM 步之前清零
/// （`DayTrace.resetBeforeStep`）。`current` 与引擎逐位一致（测试钉住），所以其它变体的差别只来自被改的那一项。
/// R3、R1 与确认层无耦合，重算不影响它们。
///
/// 2.2.0 起引擎自带次要通道门（控制者 2026-09-24 采纳本实验的推荐）；2.3.0 起急性层判为 R4 热夜的那一夜皮温不算门证据
///（同日控制者按报告第 9.4 节裁定采纳核验的候选）。`current` 跟着引擎：门 + 热夜皮温不算；2.2.0 的门是 `hotNightSkinCounted`，
/// 采纳门之前（2.1.0）的规则是 `ungated`，都留作对照。门只看逐日 `baselineZ` 与急性判定 `acute`（与确认层无关），
/// 所以任一版引擎的轨迹上都能离线算出另外几种门会怎样。
public struct CUSUMVariant: Sendable, Hashable {
    public let name: String
    /// h 的倍数（校准出的 h × 该值）。
    public let thresholdScale: Double
    /// R0 上下文夜（周末、训练、晚睡、旅行、黄体期）运行时也不喂残差，与校准口径一致。
    public let excludesContextNights: Bool
    /// 连续越阈几个观测夜为红。规格 7.1 = 2。
    public let confirmationNights: Int
    /// 残差除以「截至上次校准的干净残差 SD」再入 CUSUM：校准假设残差边际方差为 1，这一项把它变成真的。
    public let standardizesByCleanResidualSD: Bool
    /// RHR z 的分母下限（bpm）：z = (x − 中位数) / max(1.4826 × MAD, 下限)。整数 RHR 的 MAD 常被量化到 1。
    public let rhrScaleFloor: Double?
    /// 校准的 φ 估不出（残差不足 30，`ARCalibrator.estimatePhi` 返回 nil → 引擎取 0）时，h 不低于这个值。
    /// 首次校准在第 56 个打分夜，此时剔除 R0 夜后的残差常不足 30，φ = 0 给出 h ≈ 3.0，直到下一次重校准。
    public let fallbackThreshold: Double?
    /// 次要通道门：确认成立时，还要当夜或前 `EngineParameters.CUSUM.secondaryGateNights − 1` 夜里呼吸率或皮温的基线 z ≥ 该值才报红；
    /// 不成立则不报、不清零，统计量继续累积，等门打开（规格 7.1：饮酒不升呼吸率、感染必升，是唯一能被动区分的通道）。
    public let secondaryGateZ: Double?
    /// 门的皮温证据要同一夜呼吸率 z 也 ≥ 该值（呼吸率没有 z 时照算）：规格 7.1 R4 的呼吸率判据，不另看 RHR / HRV——
    /// 皮温↑ 而 RR_z < 1 一律当卧室过热。nil = 不加这一条（现行只排除急性层判为热夜的夜）。只在设了门时起作用。
    public let skinTempRequiresRespiratoryZ: Double?
    /// 同一夜被急性层判为 R4 热夜（`AcuteVerdict.hotNight`）时皮温不算门证据——与 R2 的次要通道同一口径（热夜不进 R2）。
    /// 现行（2.3.0）为 true；false = 2.2.0 的门。
    public let excludesHotNightSkinTemp: Bool
    /// 门里呼吸率那一条的阈（阶段 7 车道 I T33d 的网格）；nil = 与 `secondaryGateZ` 相同（现行）。皮温一条照用 `secondaryGateZ`。
    public let respiratoryGateZ: Double?
    /// 门里呼吸率那一条用近 2 夜合并 z = (z_t + z_{t−1}) / √2（前一夜不相邻或没有呼吸率 z 时退回单夜 z）；false = 单夜 z（现行）。
    /// 除以 √2：两夜独立时空跑里合并 z 仍是单位方差；持续两夜、每夜 δ 的上升合并后是 √2·δ（T33d 预注册）。
    public let mergesRespiratoryNights: Bool

    /// `fallbackPhi`：φ 估不出时改用的 φ；阈值按生产预算（10⁴ 条、480 天、k 0.5、ARL0 120）校准一次，种子固定 1。
    public init(
        name: String, thresholdScale: Double = 1, excludesContextNights: Bool = false,
        confirmationNights: Int = EngineParameters.CUSUM.redConfirmationNights,
        standardizesByCleanResidualSD: Bool = false, rhrScaleFloor: Double? = nil, fallbackPhi: Double? = nil,
        secondaryGateZ: Double? = nil, skinTempRequiresRespiratoryZ: Double? = nil, excludesHotNightSkinTemp: Bool = false,
        respiratoryGateZ: Double? = nil, mergesRespiratoryNights: Bool = false
    ) {
        self.name = name
        self.thresholdScale = thresholdScale
        self.excludesContextNights = excludesContextNights
        self.confirmationNights = confirmationNights
        self.standardizesByCleanResidualSD = standardizesByCleanResidualSD
        self.rhrScaleFloor = rhrScaleFloor
        self.secondaryGateZ = secondaryGateZ
        self.skinTempRequiresRespiratoryZ = skinTempRequiresRespiratoryZ
        self.excludesHotNightSkinTemp = excludesHotNightSkinTemp
        self.respiratoryGateZ = respiratoryGateZ
        self.mergesRespiratoryNights = mergesRespiratoryNights
        fallbackThreshold = fallbackPhi.map { phi in
            ARCalibrator.calibrate(
                phi: phi,
                targetARL0: EngineParameters.CUSUM.targetARL0Days,
                k: EngineParameters.CUSUM.k,
                simulations: EngineParameters.CUSUM.calibrationSimulations,
                maxLength: EngineParameters.Calibration.productionSimulationLength,
                seed: 1
            ).threshold
        }
    }

    /// 现行规则（规格 7.1 + R-14-3 + 次要通道门，阈与窗取引擎常量）：2.2.0 的门 + 2.3.0 的「R4 热夜的皮温不算」。
    public static let current = CUSUMVariant(
        name: "现行（门 z ≥ 2，热夜皮温不算）", secondaryGateZ: EngineParameters.CUSUM.secondaryGateZ, excludesHotNightSkinTemp: true
    )

    /// 2.2.0 的门（控制者 2026-09-24 采纳、同日被 2.3.0 取代）：热夜的皮温也算门证据。原名「现行（门 z ≥ 2）」，留作对照。
    public static let hotNightSkinCounted = CUSUMVariant(
        name: "门 z ≥ 2，热夜皮温也算（2.2.0）", secondaryGateZ: EngineParameters.CUSUM.secondaryGateZ
    )

    /// 采纳门之前（ModelEngine 2.1.0）的确认层：没有次要通道门，确认成立即红。
    public static let ungated = CUSUMVariant(name: "无门（2.1.0）")

    /// 核验（2026-09-24）提出的另一个候选，未采纳：门的皮温证据要同一夜 RR_z ≥ 1（规格 7.1 R4 的呼吸率判据，不另看 RHR / HRV）。
    /// 以现行为基准（热夜皮温本来就不算），多出的只是「没被判热夜、但 RR_z < 1」的夜。
    public static let skinRequiresRespiratory = CUSUMVariant(
        name: "门 + 皮温夜要 RR z ≥ 1", secondaryGateZ: EngineParameters.CUSUM.secondaryGateZ,
        skinTempRequiresRespiratoryZ: EngineParameters.AcuteRules.hotNightRespiratoryZCeiling, excludesHotNightSkinTemp: true
    )

    /// 报告里评估的变体：以现行（门 + 热夜皮温不算）为基准，每行只改一项；「2.2.0 的门」「无门」给出历次采纳前的对照。
    public static let catalog: [CUSUMVariant] = {
        let gate = EngineParameters.CUSUM.secondaryGateZ
        return [
            .current,
            .hotNightSkinCounted,
            .ungated,
            CUSUMVariant(name: "门 z ≥ 1.5", secondaryGateZ: 1.5, excludesHotNightSkinTemp: true),
            .skinRequiresRespiratory,
            CUSUMVariant(name: "门 + h × 1.25", thresholdScale: 1.25, secondaryGateZ: gate, excludesHotNightSkinTemp: true),
            CUSUMVariant(name: "门 + h × 1.5", thresholdScale: 1.5, secondaryGateZ: gate, excludesHotNightSkinTemp: true),
            CUSUMVariant(name: "门 + 三夜确认", confirmationNights: 3, secondaryGateZ: gate, excludesHotNightSkinTemp: true),
            CUSUMVariant(
                name: "门 + φ 估不出时取 0.35", fallbackPhi: 0.35, secondaryGateZ: gate, excludesHotNightSkinTemp: true
            ),
            CUSUMVariant(
                name: "门 + RHR 分母下限 2 bpm", rhrScaleFloor: 2, secondaryGateZ: gate, excludesHotNightSkinTemp: true
            ),
            CUSUMVariant(
                name: "门 + 按干净残差 SD 标准化", standardizesByCleanResidualSD: true, secondaryGateZ: gate,
                excludesHotNightSkinTemp: true
            ),
            CUSUMVariant(
                name: "门 + SD 标准化 + φ 取 0.35", standardizesByCleanResidualSD: true, fallbackPhi: 0.35, secondaryGateZ: gate,
                excludesHotNightSkinTemp: true
            ),
        ]
    }()

    /// 干净残差 SD 的最少样本数；不足时不标准化（除以 1）。
    static let minimumCleanResiduals = 20
    /// 算 SD 前把残差裁到 ±5：单个 z ≈ 20 的夜不该决定整段的尺度。
    static let cleanResidualClip = 5.0

    /// 在轨迹上重算，返回红色的行下标。
    public func redRows(in days: [DayTrace]) -> [Int] {
        var statistic = 0.0
        var run = 0
        var missing = 0
        var reds: [Int] = []
        var clean: [Double] = []
        var scale = 1.0
        let k = EngineParameters.CUSUM.k
        for (index, day) in days.enumerated() {
            if day.resetBeforeStep {
                statistic = 0
                run = 0
            }
            if day.layers.acuteCUSUM {
                if let z = residual(day, scale: scale) {
                    missing = 0
                    statistic = max(0, statistic + z - k)
                    // The engine's R0 multiplier (CLOCK_SHIFT alone 1.25; `DayTrace.contextThresholdMultiplier`, since 3 November 2026).
                    let multiplier = day.contextThresholdMultiplier
                    var threshold = day.threshold
                    if let floor = fallbackThreshold, day.activePhi == 0 {
                        threshold = max(threshold, floor)
                    }
                    if statistic > threshold * thresholdScale * multiplier {
                        run += 1
                        if run >= confirmationNights, secondaryGateOpen(days, at: index) {
                            reds.append(day.row)
                            statistic = 0
                            run = 0
                        }
                    } else {
                        run = 0
                    }
                } else {
                    missing += 1
                    run = 0
                    if missing > EngineParameters.ColdStart.detectorResetMissingDays {
                        statistic = 0
                    }
                }
            }
            // 校准在当天流水线的最后一步（第 10 步）：新尺度从次日起生效。干净残差 = 校准口径（剔除 R0 与外源夜）。
            if let z = day.cusumResidual, day.labels.isDisjoint(with: EngineParameters.Runner.calibrationExcludedLabels) {
                clean.append(min(max(z, -Self.cleanResidualClip), Self.cleanResidualClip))
            }
            if standardizesByCleanResidualSD, day.calibration != nil, clean.count >= Self.minimumCleanResiduals,
               let sd = DeterministicStats.sampleSD(clean), sd > 0 {
                scale = sd
            }
        }
        return reds
    }

    /// 次要通道门：没设门恒为开；设了就看当夜与前几夜（`EngineParameters.CUSUM.secondaryGateNights`，含当夜）呼吸率、皮温的 z
    ///（皮温按 `skinTempCounts` 排除热夜）。没有 z 的通道不参与（R-8-8 的「跳过」）；窗里一个 z 都没有时门关（与引擎同一口径，
    /// 注释见 `EngineRunner.secondaryGateOpen`）。呼吸率一条的阈与统计量见 `respiratoryGateZ`、`mergesRespiratoryNights`。
    func secondaryGateOpen(_ days: [DayTrace], at index: Int) -> Bool {
        guard let gate = secondaryGateZ else { return true }
        let respiratoryGate = respiratoryGateZ ?? gate
        let start = max(0, index - EngineParameters.CUSUM.secondaryGateNights + 1)
        return (start...index).contains { position in
            let day = days[position]
            return (respiratoryStatistic(days, at: position).map { $0 >= respiratoryGate } ?? false)
                || (skinTempCounts(day) && (day.skinTempZ.map { $0 >= gate } ?? false))
        }
    }

    /// 门看的呼吸率统计量：单夜 z；合并时与前一行（夜号相邻）的 z 合并，前一夜没有 z 退回单夜。
    func respiratoryStatistic(_ days: [DayTrace], at position: Int) -> Double? {
        guard let z = days[position].respiratoryZ else { return nil }
        guard mergesRespiratoryNights, position > 0 else { return z }
        let previous = days[position - 1]
        guard previous.night == days[position].night - 1, let earlier = previous.respiratoryZ else { return z }
        return (z + earlier) / 2.0.squareRoot()
    }

    /// 这一夜的皮温能不能当门证据：现行排除急性层判为 R4 热夜的夜（2.2.0 的门恒能）；「皮温夜要 RR z ≥ 1」再按同夜呼吸率排除。
    func skinTempCounts(_ day: DayTrace) -> Bool {
        if excludesHotNightSkinTemp, day.acute == .hotNight { return false }
        if let floor = skinTempRequiresRespiratoryZ, let respiratory = day.respiratoryZ, respiratory < floor { return false }
        return true
    }

    /// 变体下当夜喂给确认层的残差；nil = 缺失或剔除。
    func residual(_ day: DayTrace, scale: Double) -> Double? {
        guard var z = day.cusumResidual else { return nil }
        if excludesContextNights, day.hasContextLabel { return nil }
        if let floor = rhrScaleFloor, let x = day.rhr, let median = day.rhrMedian, let mad = day.rhrMAD {
            z = (x - median) / max(EngineParameters.Baseline.madToSigma * mad, floor)
        }
        return standardizesByCleanResidualSD ? z / scale : z
    }
}
