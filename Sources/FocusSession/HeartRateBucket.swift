import Foundation

/// 5 分钟心率桶（规格 10.5 成本四量的输入；桶粒度沿用规格 4.2）。
///
/// 调用方（Task 12）按会话区间逐槽给桶：`meanHR` 为 nil 表示桶内没有心率样本（手表尚未同步是常态，规格第 18 节），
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
