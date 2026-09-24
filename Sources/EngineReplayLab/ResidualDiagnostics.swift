import Foundation
import ModelEngine
import VitalsCore

/// 空跑里确认层残差（RHR 基线 z）的分布诊断：校准假设它是边际方差 1 的 AR(1)，这里量它实际离 1 多远、为什么。
public struct ResidualDiagnostics: Sendable, Equatable {
    /// 有残差的观测夜数（确认层激活期）。
    public var nights = 0
    /// 其中干净夜（校准口径：无 R0 标签、非外源）。
    public var cleanNights = 0
    /// 干净夜 z 的平方和与和（算 SD 用，可相加）。
    public var cleanSum = 0.0
    public var cleanSumOfSquares = 0.0
    /// 全部残差夜里 z ≥ 2 的夜数。
    public var atLeastTwo = 0
    /// RHR 基线 MAD ≤ 1 bpm 的夜数（整数 RHR 的量化让 MAD 落在 0.5 的整倍数上）。
    public var madAtMostOne = 0
    /// 有 MAD 的夜数。
    public var madNights = 0

    public init() {}

    public init(days: [DayTrace]) {
        for day in days where day.layers.acuteCUSUM {
            if let mad = day.rhrMAD {
                madNights += 1
                if mad <= 1 { madAtMostOne += 1 }
            }
            guard let z = day.cusumResidual else { continue }
            nights += 1
            if z >= 2 { atLeastTwo += 1 }
            if day.labels.isDisjoint(with: EngineParameters.Runner.calibrationExcludedLabels) {
                cleanNights += 1
                cleanSum += z
                cleanSumOfSquares += z * z
            }
        }
    }

    /// 干净夜 z 的 SD（总体公式）。
    public var cleanSD: Double? {
        guard cleanNights > 1 else { return nil }
        let mean = cleanSum / Double(cleanNights)
        return max(0, cleanSumOfSquares / Double(cleanNights) - mean * mean).squareRoot()
    }

    public var fractionAtLeastTwo: Double? {
        nights > 0 ? Double(atLeastTwo) / Double(nights) : nil
    }

    public var fractionMADAtMostOne: Double? {
        madNights > 0 ? Double(madAtMostOne) / Double(madNights) : nil
    }

    public static func + (lhs: ResidualDiagnostics, rhs: ResidualDiagnostics) -> ResidualDiagnostics {
        var sum = lhs
        sum.nights += rhs.nights
        sum.cleanNights += rhs.cleanNights
        sum.cleanSum += rhs.cleanSum
        sum.cleanSumOfSquares += rhs.cleanSumOfSquares
        sum.atLeastTwo += rhs.atLeastTwo
        sum.madAtMostOne += rhs.madAtMostOne
        sum.madNights += rhs.madNights
        return sum
    }
}
