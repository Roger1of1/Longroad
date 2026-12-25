import Foundation

/// 读数条目右侧小刻度（micro-mark）的值域（调研地图 map-ports-coverage U9）：版式规则，不是算法。纯函数。
///
/// 规则：有「平常范围」时取带的两端各外扩**半个带宽**（样稿 BASE 的 HRV 41–55 → 34–62，恰是批准稿的刻度）；读数点落在外面时再外扩到把它
/// 框进来、并留四分之一带宽的边。没有带时以读数点为准。值域太窄（带宽为 0、只有一个点）时按 `minimumSpan` 对称撑开。什么都没有 → nil
///（刻度不画）。
public enum MicroMarkDomain {

    /// 值域最窄的宽度（与值同单位）；缺省 1。
    public static func range(
        band: ClosedRange<Double>?, value: Double?, minimumSpan: Double = 1
    ) -> ClosedRange<Double>? {
        let point: Double? = value.flatMap { $0.isFinite ? $0 : nil }
        var lower: Double
        var upper: Double
        var margin: Double = 0
        if let band, band.lowerBound.isFinite, band.upperBound.isFinite {
            let width = band.upperBound - band.lowerBound
            lower = band.lowerBound - width / 2
            upper = band.upperBound + width / 2
            margin = width / 4
        } else if let point {
            lower = point
            upper = point
        } else {
            return nil
        }
        if let point {
            lower = min(lower, point - margin)
            upper = max(upper, point + margin)
        }
        let span = max(minimumSpan, 0)
        if upper - lower < span {
            let middle = (lower + upper) / 2
            lower = middle - span / 2
            upper = middle + span / 2
        }
        return lower...upper
    }
}
