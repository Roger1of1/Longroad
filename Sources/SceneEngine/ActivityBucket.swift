import Foundation

/// 5 分钟桶：Apple Watch 心率桶均值 + 步数桶求和（规格 10.4「输入」，桶粒度沿用第 4.2 节）。
///
/// `steps` / `heartRate` 为 nil 表示桶内没有对应类型的样本（不是 0）；`ActivityRecognizer` 与 `baseline(buckets:)`
/// 据此区分「静止」（`steps == 0`）与「没同步 / 没戴表」（`steps == nil`）。
public struct ActivityBucket: Sendable, Equatable, Codable {
    /// 桶起点（5 分钟桶，含左不含右）。
    public let start: Date
    /// 桶内步数和；nil = 无步数样本。
    public let steps: Double?
    /// 桶内心率均值；nil = 无心率样本。
    public let heartRate: Double?

    public init(start: Date, steps: Double?, heartRate: Double?) {
        self.start = start
        self.steps = steps
        self.heartRate = heartRate
    }
}
