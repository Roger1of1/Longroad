import Foundation
import ModelEngine
import VitalsCore

/// 状态项（规格 6.5）：今晨 HRV / 睡眠 RHR 相对各自 DLM 水平的偏离 d_t 折成年数（只调区间）与四档。
///
/// years = weight × g × clamp( −hrvYearsPerLn × clamp(d^{lnRMSSD}, ±0.5) + rhrYearsPerBPM × d^{sleepRHR} × √(1 − ρ²) , ±1.5 )
/// g = P / (P + σ²)，P = (lnRMSSD 水平 90% 可信区间半宽 / 1.645)²，σ = 0.15 —— 水平越确定（P 小），单夜偏离越像观测噪声，增益越小。
///
/// d_t 取 `DailyEngineOutput.features[key]?.deviationFromLevel`（ModelEngine 已算好），本包不重算 DLM。
public enum StatusItem {

    // MARK: - 四档

    /// 持续档（阶段 7 Task 16，AgeEngine 3.6.0，裁定 R-P7-26）：带位置取引擎的持续带 `output.sustainedBand`（坡度档滞回），
    /// nil（ModelEngine 2.13.0 之前的输出、不设它的替身）退回逐日的 `output.band`。急性黄或确认红照旧直接 Recover，不经滞回。
    /// 结算的 `statusTier`（`evaluate`）、数据产品的持续档与回放实验室的档位都走这里。
    public static func tier(output: DailyEngineOutput, isScored: Bool) -> StatusTier? {
        tier(
            band: output.sustainedBand ?? output.band, acuteIsYellow: output.acuteIsYellow, cusumIsRed: output.cusumIsRed,
            labels: output.labels, isScored: isScored
        )
    }

    /// 逐日档（没有滞回，AgeEngine 3.5.0 的档位）：带位置取 `output.band`。只给审计与对照（`ReadinessSummary.rawTier`、lr-inspect 第 3 节）。
    public static func rawTier(output: DailyEngineOutput, isScored: Bool) -> StatusTier? {
        tier(
            band: output.band, acuteIsYellow: output.acuteIsYellow, cusumIsRed: output.cusumIsRed, labels: output.labels,
            isScored: isScored
        )
    }

    /// 档位的规则本体：TRAVEL、未打分、带位置不可用 → nil；急性黄或确认红 → recover；带下 → care；带上 → go；带内 → steady。
    /// `band` 由调用方选（持续带或逐日带）；上面两个入口是常用的两种。
    public static func tier(
        band: BandPosition,
        acuteIsYellow: Bool,
        cusumIsRed: Bool,
        labels: Set<ContextLabel>,
        isScored: Bool
    ) -> StatusTier? {
        guard isScored, labels.isDisjoint(with: AgeParameters.Status.unavailableLabels), band != .unavailable else {
            return nil
        }
        if acuteIsYellow || cusumIsRed { return .recover }
        switch band {
        case .below: return .care
        case .above: return .go
        case .within: return .steady
        case .unavailable: return nil
        }
    }

    // MARK: - 年数

    /// 完整状态项：TRAVEL 或未打分 → `unavailable`；否则 years 与 tier 各自评估
    ///（带 zeroedLabels 或校准夜的 years 为 0，但四档照评）。四档是持续档（`tier(output:isScored:)`，3.6.0 起）。
    public static func evaluate(output: DailyEngineOutput, row: FeatureRow, intraCorrelation rho: Double) -> StatusAdjustment {
        guard row.isScored, output.labels.isDisjoint(with: AgeParameters.Status.unavailableLabels) else {
            return .unavailable
        }
        return StatusAdjustment(
            years: adjustmentYears(output: output, row: row, intraCorrelation: rho),
            tier: tier(output: output, isScored: row.isScored)
        )
    }

    /// 年数（见类型注释）。带 zeroedLabels / unavailableLabels、`!row.isDetectorEligible`、或 lnRMSSD 当日无输出 → 0。
    public static func adjustmentYears(output: DailyEngineOutput, row: FeatureRow, intraCorrelation rho: Double) -> Double {
        typealias S = AgeParameters.Status
        guard row.isDetectorEligible,
              output.labels.isDisjoint(with: S.zeroedLabels),
              output.labels.isDisjoint(with: S.unavailableLabels),
              let hrv = output.features[.lnRMSSD]
        else { return 0 }
        let hrvTerm = hrvTermYears(deviation: hrv.deviationFromLevel ?? 0)
        let rhrTerm = rhrTermYears(deviation: output.features[.sleepRHR]?.deviationFromLevel ?? 0, intraCorrelation: rho)
        let combined = combinedYears(hrvTerm: hrvTerm, rhrTerm: rhrTerm)
        return S.weight * gain(levelInterval: hrv.levelInterval) * combined
    }

    /// HRV 项：−2.5 × clamp(d, ±0.5)，再以 ±1.25 岁封顶（恒等式，显式写出防常量被改）。d > 0（HRV 高于水平）→ 负年数（偏年轻）。
    public static func hrvTermYears(deviation: Double) -> Double {
        typealias S = AgeParameters.Status
        let clipped = clamp(deviation, to: -S.hrvClipLn...S.hrvClipLn)
        return clamp(-S.hrvYearsPerLn * clipped, to: -S.hrvCapYears...S.hrvCapYears)
    }

    /// RHR 项：0.11 × d × √(1 − ρ²)。d > 0（RHR 高于水平）→ 正年数（偏老）。ρ 先钳到 `intraCorrelationClamp`。
    public static func rhrTermYears(deviation: Double, intraCorrelation rho: Double) -> Double {
        typealias S = AgeParameters.Status
        let clampedRho = clamp(abs(rho), to: S.intraCorrelationClamp)
        return S.rhrYearsPerBPM * deviation * (1 - clampedRho * clampedRho).squareRoot()
    }

    /// 合并后硬截断 ±1.5 岁。
    public static func combinedYears(hrvTerm: Double, rhrTerm: Double) -> Double {
        clamp(hrvTerm + rhrTerm, to: -AgeParameters.Status.combinedCapYears...AgeParameters.Status.combinedCapYears)
    }

    /// 卡尔曼增益 g = P / (P + σ²)，P 由 lnRMSSD 水平的 90% 可信区间半宽换算。区间退化为点（P = 0）→ 0。
    public static func gain(levelInterval: ClosedRange<Double>) -> Double {
        typealias S = AgeParameters.Status
        let sd = S.levelPosteriorSD(levelInterval: levelInterval)
        let p = sd * sd
        let sigmaSquared = S.observationNoiseSDLnRMSSD * S.observationNoiseSDLnRMSSD
        return p / (p + sigmaSquared)
    }

    // MARK: - 个体内相关

    /// 冷启动 6 周后，用自身日级 d_t 估 RHR–HRV 个体内相关（规格 6.5 末条）：对两者都有 d_t 的日子做 Pearson r，
    /// 取 |r|（正交化只用 ρ²，符号无关；生理上 RHR↑ 与 HRV↓ 同向，r 本身为负）后钳到 [0, 0.9]。
    /// 配对 < 42 或结果非有限（任一方差为 0）→ nil，调用方回退 `defaultIntraCorrelation`。
    /// 不按标签剔除：外源夜的同向偏离正是个体耦合的一部分。
    public static func intraIndividualCorrelation(outputs: [DailyEngineOutput]) -> Double? {
        typealias S = AgeParameters.Status
        var pairs: [(hrv: Double, rhr: Double)] = []
        for output in outputs {
            guard let hrv = output.features[.lnRMSSD]?.deviationFromLevel,
                  let rhr = output.features[.sleepRHR]?.deviationFromLevel
            else { continue }
            pairs.append((hrv, rhr))
        }
        guard pairs.count >= S.intraCorrelationMinimumPairs,
              let meanHRV = DeterministicStats.mean(pairs.map(\.hrv)),
              let meanRHR = DeterministicStats.mean(pairs.map(\.rhr))
        else { return nil }
        var covariance = 0.0
        var varianceHRV = 0.0
        var varianceRHR = 0.0
        for pair in pairs {
            let dh = pair.hrv - meanHRV
            let dr = pair.rhr - meanRHR
            covariance += dh * dr
            varianceHRV += dh * dh
            varianceRHR += dr * dr
        }
        let r = covariance / (varianceHRV * varianceRHR).squareRoot()
        guard r.isFinite else { return nil }
        return clamp(abs(r), to: S.intraCorrelationClamp)
    }

    private static func clamp(_ value: Double, to range: ClosedRange<Double>) -> Double {
        min(max(value, range.lowerBound), range.upperBound)
    }
}
