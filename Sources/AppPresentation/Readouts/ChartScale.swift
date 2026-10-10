import Foundation

/// 详情页小图与首页微缩图的坐标换算（版式规则，不是算法；D-UI-9「微缩图就是详情页图表的缩影」）。纯函数，只用 `Double`：
/// 视图在画之前换成 `CGFloat`（Canvas / Path 的小结构里），这里在云端的探测包里测。
public enum ChartScale {

    /// 线性映射：值域 `domain` → 画布上的区间 `range`（可以反向，例如纵轴向下）。值域退化（上下界相等、非有限）时一律落在区间正中。
    public struct Linear: Sendable, Equatable {
        public let domain: ClosedRange<Double>
        public let range: ClosedRange<Double>
        /// 为真时值越大越靠 `range.lowerBound`（纵轴：上小下大的画布坐标里，大的值画在上面）。
        public let flipped: Bool

        public init(domain: ClosedRange<Double>, range: ClosedRange<Double>, flipped: Bool = false) {
            self.domain = domain
            self.range = range
            self.flipped = flipped
        }

        public func position(of value: Double) -> Double {
            let span = domain.upperBound - domain.lowerBound
            guard span > 0, span.isFinite, value.isFinite else { return (range.lowerBound + range.upperBound) / 2 }
            let fraction = (value - domain.lowerBound) / span
            let directed = flipped ? 1 - fraction : fraction
            return range.lowerBound + directed * (range.upperBound - range.lowerBound)
        }
    }

    /// 一组值（含带的两端）的值域：最小到最大，各外扩 `padding`（值域宽度的比例），宽度不足 `minimumSpan` 时对称撑开。
    /// 非有限的值不算；一个值都没有为 nil。
    public static func paddedDomain(_ values: [Double], padding: Double = 0.08, minimumSpan: Double = 1) -> ClosedRange<Double>? {
        let finite = values.filter(\.isFinite)
        guard var lower = finite.min(), var upper = finite.max() else { return nil }
        let span = max(minimumSpan, 0)
        if upper - lower < span {
            let middle = (lower + upper) / 2
            lower = middle - span / 2
            upper = middle + span / 2
        }
        let pad = (upper - lower) * max(padding, 0)
        return (lower - pad)...(upper + pad)
    }

    /// 横格线落在哪些值上：步长取 1、2、5 × 10ⁿ 里让格数最接近 `count` 的那一个，只给严格落在值域里的。值域退化或 `count` < 1 为空。
    public static func ticks(in domain: ClosedRange<Double>, count: Int) -> [Double] {
        let span = domain.upperBound - domain.lowerBound
        guard count >= 1, span > 0, span.isFinite else { return [] }
        let raw = span / Double(count)
        let magnitude = pow(10, floor(log10(raw)))
        let candidates = [1.0, 2.0, 5.0, 10.0].map { $0 * magnitude }
        let step = candidates.min { abs(span / $0 - Double(count)) < abs(span / $1 - Double(count)) } ?? magnitude
        guard step > 0 else { return [] }
        var tick = (domain.lowerBound / step).rounded(.up) * step
        var ticks: [Double] = []
        while tick < domain.upperBound, ticks.count < 50 {
            if tick > domain.lowerBound { ticks.append(tick) }
            tick += step
        }
        return ticks
    }
}
