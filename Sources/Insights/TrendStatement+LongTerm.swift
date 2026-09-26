import Foundation
import ModelEngine

extension TrendStatement {
    /// 长期层的一条发现 → 导出的趋势陈述（自然单位与 90% 区间）：夜间 HRV 的 ln 差与区间两端各自换成百分比 100 · (e^x − 1)
    ///（单调，区间照样是区间；与周报同一口径，裁定 R-P7-E22）；方向按变化的符号。特征不是数据产品的指标、或数非有限时 nil。
    /// T17 的推断方法换掉的只是 `LongTermFinding` 的 Δ 与区间，这里不用改；满 52 周的同比由 T17 另加 `.yearOverYear` 的构造。
    public static func longTerm(_ finding: LongTermFinding) -> TrendStatement? {
        let interval = finding.credibleInterval
        guard finding.cumulativeChange.isFinite, interval.lowerBound.isFinite, interval.upperBound.isFinite,
              let (metric, _, unit) = DigestFinding.natural(feature: finding.key, change: finding.cumulativeChange) else { return nil }
        let convert: (Double) -> Double
        switch finding.key {
        case .lnRMSSD: convert = { (exp($0) - 1) * 100 }
        case .sleepOnsetShift, .totalSleepTime: convert = { $0 / 3_600 }
        default: convert = { $0 }
        }
        let change = convert(finding.cumulativeChange)
        let (lower, upper) = (convert(interval.lowerBound), convert(interval.upperBound))
        return TrendStatement(
            metric: metric, kind: .longTerm, direction: DigestFinding.direction(feature: finding.key, change: finding.cumulativeChange),
            change: change, interval90: min(lower, upper)...max(lower, upper), unit: unit,
            weeks: EngineParameters.LongTerm.cumulativeWindowDays / 7
        )
    }
}
