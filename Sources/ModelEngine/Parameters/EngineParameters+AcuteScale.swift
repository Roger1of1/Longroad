import Foundation

// 急性刻度与确认层校准的 A3 候选常量（阶段 7 Task 10，计划裁定 R-P7-12…16；审计第 2、4、7 项，缺陷 4、5、7、8）。
// 这里只收候选值与预注册网格用到的数；生产用哪一组由 `AcuteTuning.production` 决定（T10 = 现行，逐位不变）。
extension EngineParameters {

    public enum AcuteScale {
        /// 阶段 7 Task 13（裁定 R-P7-38）：门的第三通道——白天零步心率辅助 z ≥ 2（与门的另两个通道同阈）。
        public static let daytimeHeartRateGateZ: Double = 2.0
        /// 同上：门在夜 t 查行 t 与行 t − 1 的白天值（夜前的 t − 1、t − 2 白天），即 2 行。
        public static let daytimeHeartRateGateRows: Int = 2


        // MARK: - 刻度（R-P7-12）

        /// 干净窗起点 t−67 夜（含）。裁定 R-P7-12：位置仍用 15 夜滞后中位；刻度改在 t−67…t−7（61 夜）的干净夜上估，
        /// 窗长约 9 周 = 冷启动第 5–9 周之后即可用（≥ 30 个干净夜），终点与滞后基线同为 t−7（不吸收发病早期的抬升，Miller 2020）。
        public static let cleanWindowStartDays: Int = 67
        /// 干净窗终点 t−7 夜（含），与 `Baseline.lagEndDays` 同一个滞后。
        public static let cleanWindowEndDays: Int = Baseline.lagEndDays
        /// 干净夜 ≥ 30 才用 Qn，否则退回 15 夜 MAD（冷启动第 5–9 周）。30 个点时 Qn 的相对标准误约 0.16（高斯效率 82%），
        /// 与 15 夜 MAD（效率 37%）约 0.30 相比已减半。裁定 R-P7-12。
        public static let cleanMinimumNights: Int = 30
        /// 「急性激活」的红色事件期：红夜及其后 6 夜（共 7 夜），与 R-P7-28「红事件期」同口径；R3 撤销的红（红夜被改标
        /// TRANSIENT_IMMUNE）不算。裁定 R-P7-12 的「不在未撤销红事件的 7 天内」。
        public static let redActivityNights: Int = 7

        // MARK: - 逐通道下限（预注册网格，T10 阶段 1）

        /// 睡眠 RHR 分母下限候选（bpm）：{无, 1.0, 1.5}。审计第 2 项「RHR 约 1–1.5 bpm」；整数 RHR 的 MAD 常被量化到 0.5 / 1
        ///（回放 16.F：基线 MAD ≤ 1 bpm 的夜占 27%）。
        public static let sleepRHRFloorCandidates: [Double?] = [nil, 1.0, 1.5]
        /// 呼吸率分母下限候选（rpm）：{无, 0.3, 0.5}。审计第 2 项：实测夜间 RR 噪声约 0.17 rpm，z ≥ 2 仅 +0.35 rpm。
        public static let respiratoryRateFloorCandidates: [Double?] = [nil, 0.3, 0.5]
        /// 生产的呼吸率分母下限（rpm，ModelEngine 2.14.0，裁定 R-P7-C13）：预注册网格阶段 1 的赢家 1-02 起一路带到第四轮采纳的 4-01。
        /// 回放第 20 节：干净夜 RR z 的 SD 1.50 → 1.26、z ≥ 2 的夜 7% → 5%（z ≥ 2 至少要 +0.6 rpm，审计第 2 项「仅 +0.35 rpm」）。
        public static let productionRespiratoryRateFloor: Double = 0.3
        /// 男性皮温分母下限（°C），网格里固定：女性下限 0.3（`Baseline.femaleSkinTempScaleFloor`，规格 7.1）的 2/3——
        /// 男性没有文献值，取女性值的 2/3（计划 Task 10 阶段 1 的固定项）。
        public static let skinTempMaleFloor: Double = 0.2
        /// ln rMSSD 分母下限（ln ms），网格里固定：WHOOP 对 ECG 的一致性界 ln 0.057（规格 5.5 带宽下限 0.06 的来源）取整到 0.05。
        public static let lnRMSSDFloor: Double = 0.05

        // MARK: - φ（R-P7-13）

        /// 相邻对 φ 的收缩目标：规格 7.1「健康人 0.3–0.6」的中点。
        public static let phiShrinkTarget: Double = 0.4
        /// 收缩的先验对数 n₀。审计模拟：拼接 φ̂ 0.28（真 0.45），相邻对无偏 0.44；n₀ = 30 让首次校准（约 20–40 对）的 φ̃
        /// 一半来自先验。裁定 R-P7-13（证据中）。
        public static let phiPriorPairs: Double = 30
        /// 少于 10 对取目标值（不再取 0，缺陷 4）。
        public static let phiMinimumPairs: Int = 10
        /// φ̃ 的界 [0, 0.8]：负 φ 在夜间 RHR 残差上没有生理依据；0.8 以上 AR(1) 模拟的 h 对 φ 过于敏感。
        public static let phiBounds: ClosedRange<Double> = 0...0.8

        // MARK: - 校准（R-P7-14）

        /// 经验方差：校准残差的 Qn 至少要 30 个残差，不足取 1（与 `Calibration.minimumResidualCount` 同一门槛）。
        public static let empiricalVarianceMinimumResiduals: Int = Calibration.minimumResidualCount
        /// 块自助法的平均块长 7 夜（Politis & Romano 1994 的平稳自助法；一周的周末 / 训练节律在块内）。
        public static let bootstrapMeanBlockLength: Double = 7
        /// 块自助法里 R0 夜残差的缩放：除以 1.5（运行时 R0 夜阈值 ×1.5，`AcuteRules.contextThresholdMultiplier`）。
        public static let bootstrapR0Scale: Double = AcuteRules.contextThresholdMultiplier
        /// 块自助法至少 60 个残差，否则退回经验方差（块长 7 时约 8 个独立块）。
        public static let bootstrapMinimumResiduals: Int = 60

        // MARK: - R1 z 基判据（R-P7-16）

        /// REM、SpO₂ 的滞后基线 z ≤ −1.5 之一算「睡眠变差」（TST 比前夜短 ≥ 30 分保留）。SpO₂ 实测噪声约 2.3 点，
        /// 旧判据「−0.5 点」约 44% 的夜偶然满足（审计第 7 项、缺陷 8）。
        public static let sleepWorsenedZThreshold: Double = -1.5

        // MARK: - 阈值倍数（T11 第四轮，裁定 R-P7-C12）

        /// 第四轮预注册的确认层决策阈倍数 m：{1.00, 1.05, 1.10, 1.15, 1.20, 1.25}（控制者 2026-09-25 裁定，原文见回放第 20.3 节）。
        public static let thresholdScaleCandidates: [Double] = [1.00, 1.05, 1.10, 1.15, 1.20, 1.25]

        // MARK: - 门变体

        /// 「仅由皮温开门」的夜，还要当夜或前 2 夜呼吸率 z ≥ 1（R4 的呼吸率判据 `AcuteRules.hotNightRespiratoryZCeiling`；
        /// 第 14.H / 16.H 表「门 + 皮温夜要 RR z ≥ 1」）。
        public static let gateSkinRespiratorySupportZ: Double = AcuteRules.hotNightRespiratoryZCeiling
    }
}
