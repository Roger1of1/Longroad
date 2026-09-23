import Foundation
import ModelEngine
import VitalsCore

extension AgeParameters {

    // MARK: - 规格 6.5 状态项（只调区间与状态档；核对日期 2026-09-19）

    /// 今晨 HRV / 睡眠 RHR 偏离构成的状态项。不进年龄中心值、不进微生命，只影响区间宽度（单侧）与四档文字。
    /// 规格第 15 节「状态项」：HRV 斜率 2.5 岁/ln，裁剪 ±0.5 ln；RHR +0.55 岁/5 bpm，正交化 ρ 0.5；合并截断 ±1.5 岁；
    /// 权重 0.25；仅区间。来源 UK Biobank HR 1.16；de Geus 2019。置信 中。
    public enum Status {

        // HRV 项：−hrvYearsPerLn × clamp(d_t^{lnRMSSD}, ±hrvClipLn)

        /// 规格 6.5：d_t（ln 尺度）裁剪到 ±0.5 ln。
        public static let hrvClipLn: Double = 0.5
        /// 规格 6.5：斜率 2.5 岁/ln 单位。依据一般人群、校正 RHR 后的 UK Biobank（15 秒 RMSSD 最低五分位全因死亡 HR 1.16 → 1.5–1.75 岁）；
        /// 不用 Jarczok 2022 的 1.56（混合临床人群、未校正 RHR、长期暴露）。
        public static let hrvYearsPerLn: Double = 2.5
        /// 规格 6.5：上限 ±1.25 岁（= hrvClipLn × hrvYearsPerLn；`AgeParametersTests` 钉住这个恒等式）。
        public static let hrvCapYears: Double = 1.25

        // RHR 项：rhrYearsPerBPM × d_t^{sleepRHR} × √(1 − ρ²)

        /// 规格 6.5：偏离每 +5 bpm +0.55 岁（Zhang / Aune 的一半强度）。
        public static let rhrYearsPer5bpm: Double = 0.55
        public static let rhrUnitBPM: Double = 5
        /// 0.11 岁/bpm（简报常量表）。
        public static var rhrYearsPerBPM: Double { rhrYearsPer5bpm / rhrUnitBPM }

        /// 规格 6.5：与 HRV 偏离正交化，第二项乘 √(1 − ρ²)，ρ = 0.5（RHR–rMSSD |r| 0.39–0.67）。
        public static let defaultIntraCorrelation: Double = 0.5
        /// 规格 6.5：冷启动 6 周后用自身日级 d_t 估个体内相关替换 0.5；配对数 < 42（= 6 周 × 7 夜）不估。
        public static let intraCorrelationMinimumPairs: Int = 42
        /// 裁定值，规格未给：估出的 |ρ| 钳制到 [0, 0.9]（上限防止 √(1 − ρ²) 把 RHR 项压到 0；只用 ρ²，符号无关，取绝对值）。
        public static let intraCorrelationClamp: ClosedRange<Double> = 0...0.9

        // 合并、增益、权重

        /// 规格 6.5：合并后硬截断 ±1.5 岁。
        public static let combinedCapYears: Double = 1.5
        /// 规格 6.5：权重 0.25。
        public static let weight: Double = 0.25

        /// 卡尔曼增益 g = P / (P + σ²) 的观测噪声 σ（规格 5.6 观测噪声初值：ln rMSSD 0.15、RHR 2.0 bpm）：
        /// 直接取 ModelEngine 的 `EngineParameters.FeatureModel.observationNoiseSD(for:)`，不另抄一份。
        /// 增益只用 lnRMSSD 的 σ 与其水平后验方差 P；sleepRHR 的 σ 保留为文档常量（方法页）。
        public static let observationNoiseSDLnRMSSD: Double = EngineParameters.FeatureModel.observationNoiseSD(for: .lnRMSSD)
        public static let observationNoiseSDSleepRHR: Double = EngineParameters.FeatureModel.observationNoiseSD(for: .sleepRHR)

        /// 裁定值，规格未给：`FeatureDailyOutput.levelInterval` 是 90% 可信区间（`EngineParameters.Runner.levelIntervalCredibleLevel`），
        /// 半宽 ÷ 1.645（正态 95 分位）≈ 水平后验 SD；P = SD²。Student-t 的 t 分位略大于 1.645，P 因此略偏大、增益略偏高，可接受。
        public static let levelIntervalHalfWidthToSD: Double = 1.645

        /// DLM 水平 90% 可信区间 → 水平后验 SD：(upper − lower) / 2 ÷ `levelIntervalHalfWidthToSD`。
        /// 状态项的增益（`StatusItem.gain`）与年龄输入的 RHR / 步速观测（Ingestion `AgeInputsBuilder`）共用这一个换算。
        public static func levelPosteriorSD(levelInterval: ClosedRange<Double>) -> Double {
            let halfWidth = (levelInterval.upperBound - levelInterval.lowerBound) / 2
            return halfWidth / levelIntervalHalfWidthToSD
        }

        // 标签

        /// 规格 6.5：带 EXOGENOUS / TRAINING / TRANSIENT_IMMUNE 标签的夜状态项置零（四档仍评估）。
        public static let zeroedLabels: Set<ContextLabel> = [.exogenous, .training, .transientImmune]
        /// 规格 6.5：TRAVEL 期间状态项不评估（years 0 且 tier nil）。
        public static let unavailableLabels: Set<ContextLabel> = [.travel]
    }
}
