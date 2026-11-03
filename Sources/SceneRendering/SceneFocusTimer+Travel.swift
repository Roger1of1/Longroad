import Foundation

extension SceneFocusTimer {

    /// 走动段小人沿坡线的位移：`interval` 内按时间线性地从 `from` 走到 `to`（路径参数 u）。
    public struct Travel: Sendable, Equatable {
        public let interval: ClosedRange<Date>
        public let from: Double
        public let to: Double

        public init(interval: ClosedRange<Date>, from: Double, to: Double) {
            self.interval = interval
            self.from = from
            self.to = to
        }

        /// 已走过的比例 ∈ [0, 1]：区间前 0、区间后 1；零长区间一律 1（到了就是到了）。
        public func fraction(at date: Date) -> Double {
            let length = interval.upperBound.timeIntervalSince(interval.lowerBound)
            guard length > 0 else { return 1 }
            let elapsed = date.timeIntervalSince(interval.lowerBound) / length
            return min(max(elapsed, 0), 1)
        }

        /// 时刻 `date` 的路径参数 u。
        public func position(at date: Date) -> Double {
            from + (to - from) * fraction(at: date)
        }

        /// Whether the position still changes at or after `date`: the segment goes somewhere and has not ended. Before it starts
        /// it counts as moving, so the app screen's clock keeps drawing and the figure sets off on time (`SceneAnimationHold`).
        public func moves(after date: Date) -> Bool {
            from != to && date < interval.upperBound
        }
    }
}
