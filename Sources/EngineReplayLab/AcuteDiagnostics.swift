import Foundation
import ModelEngine
import VitalsCore

/// 急性诊断（AB 表，阶段 7 Task 2；A3 = T10、T11 的现行基线）。可相加。
///
/// - φ：逐人真 φ、生产的拼接估计、相邻对估计（`PhiEstimate`），在生产口径空跑的**干净夜**（有效标签与 `calibrationExcludedLabels`
///   不相交、有 RHR 基线 z——与校准残差同一口径）上算；另在同一掩码下对生成用的 AR(1) 噪声本身估一遍，把估计器的偏差与滞后基线
///   带来的相关分开。
/// - 各通道干净夜 z 的 SD 与恶化方向越过 2 的占比：生产口径空跑与「只有噪声」空跑（配置里有时）。
/// - 每次校准后的实际 ARL0：空跑里从校准日次日起到第一次越阈（`DayTrace.isOverThreshold`）的行数，截尾到下一次校准；
///   ARL0 的估计 = 总暴露行数 ÷ 越阈次数（右删失指数模型的极大似然）。
public struct AcuteDiagnostics: Sendable, Equatable {
    public var phi: [PhiEstimate] = []
    public var channels: [ReplayScenario.DataVariant: [AcuteChannel: ZMoments]] = [:]
    public var calibrations = 0
    public var atRiskRows = 0
    public var crossings = 0

    public init() {}

    public init(user: SyntheticUser, traces: [ReplayScenario: UserRunTrace]) {
        if let null = traces[.null] {
            phi = [Self.phiEstimate(user: user, days: null.days)]
            (calibrations, atRiskRows, crossings) = Self.arl(days: null.days)
        }
        for data in [ReplayScenario.DataVariant.production, .noiseOnly] {
            guard let trace = traces[ReplayScenario(effects: .none, data: data)] else { continue }
            channels[data] = Self.channelMoments(days: trace.days)
        }
    }

    /// 实际 ARL0 的估计（行）；没有越阈为 nil。
    public var arl0: Double? {
        crossings > 0 ? Double(atRiskRows) / Double(crossings) : nil
    }

    public static func + (lhs: AcuteDiagnostics, rhs: AcuteDiagnostics) -> AcuteDiagnostics {
        var sum = lhs
        sum.phi += rhs.phi
        for (data, channels) in rhs.channels {
            sum.channels[data, default: [:]].merge(channels, uniquingKeysWith: +)
        }
        sum.calibrations += rhs.calibrations
        sum.atRiskRows += rhs.atRiskRows
        sum.crossings += rhs.crossings
        return sum
    }

    // MARK: - 计算

    /// 干净夜：与校准残差同一口径（有效标签不含 R0 / EXOGENOUS / TRANSIENT_IMMUNE）。
    static func isClean(_ day: DayTrace) -> Bool {
        day.labels.isDisjoint(with: EngineParameters.Runner.calibrationExcludedLabels)
    }

    static func clipped(_ z: Double) -> Double {
        let clip = EngineParameters.FeatureModel.residualClip
        return min(max(z, -clip), clip)
    }

    static func phiEstimate(user: SyntheticUser, days: [DayTrace]) -> PhiEstimate {
        let clean = days.filter { isClean($0) && $0.rhrZ != nil }
        func noise(_ day: DayTrace) -> Double {
            user.nights.indices.contains(day.night) ? user.nights[day.night].noise.rhr : 0
        }
        let engine = estimates(clean.map { (night: $0.night, value: clipped($0.rhrZ ?? 0)) })
        let generating = estimates(clean.map { (night: $0.night, value: noise($0)) })
        return PhiEstimate(
            truePhi: user.traits.physiology.rhrPhi,
            concatenated: engine.concatenated,
            adjacent: engine.adjacent,
            pairs: engine.pairs,
            noiseConcatenated: generating.concatenated,
            noiseAdjacent: generating.adjacent
        )
    }

    /// 一串按夜序的干净值 → 生产的拼接估计（`ARCalibrator.estimatePhi`，把相隔多夜的两个值也当滞后 1）与相邻对估计（只用日历上
    /// 相邻、两夜都在的对；T10 公式的实验室参考版）以及对数。
    static func estimates(_ series: [(night: Int, value: Double)]) -> (concatenated: Double?, adjacent: Double?, pairs: Int) {
        var pairs: [(Double, Double)] = []
        for (a, b) in zip(series, series.dropFirst()) where b.night == a.night + 1 {
            pairs.append((a.value, b.value))
        }
        return (ARCalibrator.estimatePhi(residuals: series.map(\.value)), PhiEstimate.adjacentPairCorrelation(pairs), pairs.count)
    }

    static func channelMoments(days: [DayTrace]) -> [AcuteChannel: ZMoments] {
        var result: [AcuteChannel: ZMoments] = [:]
        for day in days where isClean(day) {
            let values: [(AcuteChannel, Double?)] = [
                (.sleepRHR, day.rhrZ), (.respiratoryRate, day.respiratoryZ), (.skinTemp, day.skinTempZ), (.lnRMSSD, day.lnRMSSDZ),
            ]
            for (channel, z) in values {
                guard let z else { continue }
                result[channel, default: ZMoments()].add(z, worseningIsNegative: channel == .lnRMSSD)
            }
        }
        return result
    }

    /// (校准次数, 暴露行数, 越阈次数)。
    static func arl(days: [DayTrace]) -> (Int, Int, Int) {
        var calibrations = 0
        var atRisk = 0
        var crossings = 0
        var watching = false
        for day in days {
            if day.calibration != nil {
                calibrations += 1
                watching = true
                continue
            }
            guard watching, day.layers.acuteCUSUM else { continue }
            atRisk += 1
            if day.isOverThreshold {
                crossings += 1
                watching = false
            }
        }
        return (calibrations, atRisk, crossings)
    }
}
