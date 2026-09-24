import Foundation
import ModelEngine
import VitalsCore

/// 确认层的反事实变体：在同一份逐日轨迹上离线重算 CUSUM，量「改某个参数会怎样」，不改引擎。
///
/// 重算规则与 `UnivariateCUSUM.step` + `EngineRunner` 第 5 步逐条对应：S = max(0, S + z − k)；越阈 = S > h × R0 倍数；
/// 连续 `confirmationNights` 个观测夜越阈为红（缺失夜打断连续）；红色后清零；缺失夜不动统计量、连续缺失 >14 夜清零；
/// 当天第 0 步重置或 R3 撤销簇在 CUSUM 步之前清零（`DayTrace.resetBeforeStep`）。`current` 与引擎逐位一致（测试钉住），
/// 所以其它变体的差别只来自被改的那一项。R3、R1 与确认层无耦合，重算不影响它们。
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
    /// 次要通道门：确认成立时，还要当夜或前 `secondaryGateNights − 1` 夜里呼吸率或皮温的基线 z ≥ 该值才报红；
    /// 不成立则不报、不清零，统计量继续累积，等门打开（规格 7.1：饮酒不升呼吸率、感染必升，是唯一能被动区分的通道）。
    public let secondaryGateZ: Double?

    /// `fallbackPhi`：φ 估不出时改用的 φ；阈值按生产预算（10⁴ 条、480 天、k 0.5、ARL0 120）校准一次，种子固定 1。
    public init(
        name: String, thresholdScale: Double = 1, excludesContextNights: Bool = false,
        confirmationNights: Int = EngineParameters.CUSUM.redConfirmationNights,
        standardizesByCleanResidualSD: Bool = false, rhrScaleFloor: Double? = nil, fallbackPhi: Double? = nil,
        secondaryGateZ: Double? = nil
    ) {
        self.name = name
        self.thresholdScale = thresholdScale
        self.excludesContextNights = excludesContextNights
        self.confirmationNights = confirmationNights
        self.standardizesByCleanResidualSD = standardizesByCleanResidualSD
        self.rhrScaleFloor = rhrScaleFloor
        self.secondaryGateZ = secondaryGateZ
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

    /// 现行规则（规格 7.1 + R-14-3）。
    public static let current = CUSUMVariant(name: "现行")

    /// 报告里评估的变体。
    public static let catalog: [CUSUMVariant] = [
        .current,
        CUSUMVariant(name: "h × 1.25", thresholdScale: 1.25),
        CUSUMVariant(name: "h × 1.5", thresholdScale: 1.5),
        CUSUMVariant(name: "R0 夜不喂", excludesContextNights: true),
        CUSUMVariant(name: "三夜确认", confirmationNights: 3),
        CUSUMVariant(name: "φ 估不出时取 0.35", fallbackPhi: 0.35),
        CUSUMVariant(name: "RHR 分母下限 2 bpm", rhrScaleFloor: 2),
        CUSUMVariant(name: "按干净残差 SD 标准化", standardizesByCleanResidualSD: true),
        CUSUMVariant(name: "SD 标准化 + 分母下限 2", standardizesByCleanResidualSD: true, rhrScaleFloor: 2),
        CUSUMVariant(name: "次要通道门 z ≥ 1.5", secondaryGateZ: 1.5),
        CUSUMVariant(name: "次要通道门 z ≥ 2", secondaryGateZ: 2),
        CUSUMVariant(name: "门 z ≥ 2 + h × 1.25", thresholdScale: 1.25, secondaryGateZ: 2),
        CUSUMVariant(name: "门 z ≥ 2 + SD 标准化", standardizesByCleanResidualSD: true, secondaryGateZ: 2),
        CUSUMVariant(
            name: "门 z ≥ 2 + SD 标准化 + φ 取 0.35", standardizesByCleanResidualSD: true, fallbackPhi: 0.35, secondaryGateZ: 2
        ),
    ]

    /// 次要通道门回看的夜数（含当夜）。
    static let secondaryGateNights = 3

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
                    let multiplier = day.hasContextLabel ? EngineParameters.AcuteRules.contextThresholdMultiplier : 1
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

    /// 次要通道门：没设门恒为开；设了就看当夜与前几夜呼吸率、皮温的 z。
    func secondaryGateOpen(_ days: [DayTrace], at index: Int) -> Bool {
        guard let gate = secondaryGateZ else { return true }
        let window = days[max(0, index - Self.secondaryGateNights + 1)...index]
        return window.contains { day in
            (day.respiratoryZ.map { $0 >= gate } ?? false) || (day.skinTempZ.map { $0 >= gate } ?? false)
        }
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
