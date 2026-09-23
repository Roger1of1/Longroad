import Foundation

/// 5 分钟心率桶（`HealthBuckets.length`；规格 10.5 成本四量的输入，桶粒度沿用规格 4.2）。
///
/// `HealthKitSource.heartRateBuckets` 产出（只查心率一列，按区间起点铺完整栅格），`FocusSession.FocusCostCalculator` 消费——
/// 两个包都只依赖 VitalsCore，所以放在这里。`meanHR` 为 nil 表示桶内没有心率样本（手表尚未同步是常态，规格第 18 节），
/// 不是 0；`FocusCostCalculator` 据此算 `hrCoverage`。
public struct HeartRateBucket: Sendable, Equatable, Codable, Hashable {
    /// 桶起点（含左不含右）。
    public let start: Date
    /// 桶内心率均值；nil = 无心率样本。
    public let meanHR: Double?

    public init(start: Date, meanHR: Double?) {
        self.start = start
        self.meanHR = meanHR
    }
}
