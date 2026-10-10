import Foundation

/// 读数条目右侧小刻度（micro-mark）的值域（调研地图 map-ports-coverage U9）：版式规则，不是算法。纯函数。
///
/// 规则：有「平常范围」时取带的两端各外扩**半个带宽**（样稿 BASE 的 HRV 41–55 → 34–62，恰是批准稿的刻度）；读数点与参照（身体年龄的
/// 实际年龄）落在外面时再外扩到把它们框进来、并各留四分之一带宽的边。没有带时以读数点与参照为准。值域太窄（带宽为 0、只有一个点）
/// 时按 `minimumSpan` 对称撑开。什么都没有 → nil（刻度不画）。
public enum MicroMarkDomain {

    /// 值域最窄的宽度（与值同单位）；缺省 1。
    public static func range(
        band: ClosedRange<Double>?, value: Double?, reference: Double? = nil, minimumSpan: Double = 1
    ) -> ClosedRange<Double>? {
        let points = [value, reference].compactMap { $0 }.filter(\.isFinite)
        var lower: Double
        var upper: Double
        var margin: Double = 0
        if let band, band.lowerBound.isFinite, band.upperBound.isFinite {
            let width = band.upperBound - band.lowerBound
            lower = band.lowerBound - width / 2
            upper = band.upperBound + width / 2
            margin = width / 4
        } else if let first = points.first {
            lower = first
            upper = first
        } else {
            return nil
        }
        for point in points {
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
