import Foundation

/// 一组 z 的矩与越界计数（可相加）：干净夜 z 的 SD、z 越过恶化方向 2 的占比（AB 表，阶段 7 Task 2）。
public struct ZMoments: Sendable, Equatable {
    public var count = 0
    public var sum = 0.0
    public var sumOfSquares = 0.0
    /// 恶化方向越过 2（RHR / 呼吸率 / 皮温 z ≥ 2，ln rMSSD z ≤ −2）的个数。
    public var beyondTwo = 0

    public init() {}

    public mutating func add(_ z: Double, worseningIsNegative: Bool) {
        count += 1
        sum += z
        sumOfSquares += z * z
        if worseningIsNegative ? z <= -2 : z >= 2 { beyondTwo += 1 }
    }

    /// 总体 SD。
    public var sd: Double? {
        guard count > 1 else { return nil }
        let mean = sum / Double(count)
        return max(0, sumOfSquares / Double(count) - mean * mean).squareRoot()
    }

    public var beyondTwoShare: Double? {
        count > 0 ? Double(beyondTwo) / Double(count) : nil
    }

    public static func + (lhs: ZMoments, rhs: ZMoments) -> ZMoments {
        var sum = lhs
        sum.count += rhs.count
        sum.sum += rhs.sum
        sum.sumOfSquares += rhs.sumOfSquares
        sum.beyondTwo += rhs.beyondTwo
        return sum
    }
}
