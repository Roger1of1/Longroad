import Foundation
import ModelEngine

/// 一个用户的确认层残差自相关 φ（AB 表，阶段 7 Task 2）：真 φ（特质）、生产的拼接估计、相邻对估计（T10 公式的实验室参考版）。
/// 两种序列各估一遍：引擎的基线 z（干净夜）与生成它的 AR(1) 噪声本身（同一组干净夜掩码）——后者只量估计器，前者还含滞后基线带来的相关。
public struct PhiEstimate: Sendable, Equatable {
    public let truePhi: Double
    /// 引擎干净夜 z（按行序拼接，裁到 ±3）上的 Yule–Walker（`ARCalibrator.estimatePhi`，生产口径）；少于 30 个为 nil。
    public let concatenated: Double?
    /// 引擎干净夜 z 上、日历相邻且两夜都干净的对的 r₁（裁到 ±3）；少于 2 对为 nil。
    public let adjacent: Double?
    /// 相邻对的数目。
    public let pairs: Int
    /// 同一掩码下，生成用的 AR(1) 噪声本身的拼接估计与相邻对估计（估计器本身的偏差）。
    public let noiseConcatenated: Double?
    public let noiseAdjacent: Double?

    public init(
        truePhi: Double, concatenated: Double?, adjacent: Double?, pairs: Int, noiseConcatenated: Double?, noiseAdjacent: Double?
    ) {
        self.truePhi = truePhi
        self.concatenated = concatenated
        self.adjacent = adjacent
        self.pairs = pairs
        self.noiseConcatenated = noiseConcatenated
        self.noiseAdjacent = noiseAdjacent
    }

    /// T10 的收缩（计划裁定 R-P7-13）：φ̃ = (n·r₁ + 30·0.4)/(n + 30)，裁到 [0, 0.8]；少于 10 对取 0.4。实验室参考版，引擎未用。
    public var shrunkAdjacent: Double {
        guard pairs >= Self.minimumPairs, let adjacent else { return Self.shrinkageTarget }
        let n = Double(pairs)
        let value = (n * adjacent + Self.shrinkagePairs * Self.shrinkageTarget) / (n + Self.shrinkagePairs)
        return min(max(value, Self.clamp.lowerBound), Self.clamp.upperBound)
    }

    public static let shrinkageTarget = 0.4
    public static let shrinkagePairs = 30.0
    public static let minimumPairs = 10
    public static let clamp: ClosedRange<Double> = 0...0.8

    /// 相邻对的 r₁：把每一对的两个值合起来求均值，r₁ = Σ(a − m)(b − m) / √(Σ(a − m)² · Σ(b − m)²)。
    public static func adjacentPairCorrelation(_ pairs: [(Double, Double)]) -> Double? {
        guard pairs.count >= 2 else { return nil }
        let mean = pairs.reduce(0) { $0 + $1.0 + $1.1 } / Double(2 * pairs.count)
        var cross = 0.0
        var first = 0.0
        var second = 0.0
        for (a, b) in pairs {
            cross += (a - mean) * (b - mean)
            first += (a - mean) * (a - mean)
            second += (b - mean) * (b - mean)
        }
        let denominator = (first * second).squareRoot()
        return denominator > 0 ? cross / denominator : nil
    }
}
