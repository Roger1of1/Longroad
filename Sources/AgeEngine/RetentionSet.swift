import Foundation

/// 保留比 r 的三个集合（规格 6.3「r（区间）」列、6.4 区间传播）。
///
/// `mid` 是中心值，`low` / `high` 是区间两端；Task 4 把三集合与 HR 置信区间、b 区间一起传播成年龄区间。
public enum RetentionSet: String, Sendable, Equatable, Codable, CaseIterable {
    case low
    case mid
    case high
}

/// 一个指标在三个集合下的保留比（`AgeParameters.Metric` 常量表的伴生类型）。
public struct RetentionTriple: Sendable, Equatable {
    public let low: Double
    public let mid: Double
    public let high: Double

    public init(low: Double, mid: Double, high: Double) {
        precondition(low <= mid && mid <= high, "保留比必须 low ≤ mid ≤ high")
        precondition(low >= 0 && high <= 1, "保留比必须在 [0, 1]")
        self.low = low
        self.mid = mid
        self.high = high
    }

    public subscript(set: RetentionSet) -> Double {
        switch set {
        case .low: low
        case .mid: mid
        case .high: high
        }
    }
}
