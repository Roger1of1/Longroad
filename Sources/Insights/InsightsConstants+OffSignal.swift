import Foundation

extension InsightsConstants {
    /// 「有点不对劲」三级（裁定 R-P7-28；T21 往里加判据的其余常量，校准清单第 68 条）。
    public enum OffSignal {
        /// 「超出典型范围」= 基线 z 过 ±2。
        public static let outOfRangeZ = 2.0
        /// possible：当夜 ≥ 2 个通道超出，或同一通道连续 2 夜超出。
        public static let minimumChannelsOutOfRange = 2
        public static let consecutiveNightsOutOfRange = 2
        /// likely ⇔ 未被 R3 撤销的红事件期：红夜及其后 6 天（与 R-A16 同口径）。
        public static let redEventPeriodDays = 7
    }
}
