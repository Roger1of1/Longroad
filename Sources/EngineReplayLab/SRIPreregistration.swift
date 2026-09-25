import Foundation

/// 阶段 7 Task 6 的预注册判据（计划 Task 6「回放实验室验证」，写死再跑、未改动）：覆盖感知的 SRI（AgeEngine 3.4.0）在调参种子上选、在留出种子上确认。
///
/// 1. 4 周平滑值按平滑窗漏戴率分四箱（0、0–5%、5–10%、> 10%，裁定 R-P7-44 的平滑窗口径），每箱 |观测 − 真值| 的均值 < 1 分；
/// 2. 身体年龄 SRI 项的年数偏差（收缩之前，3.4.0 的剂量）在 5–10% 箱 |·| < 0.1 岁；
/// 3. 作息不规律注入（中等、大幅度各自）的观测周 SRI 响应 ≥ 真值响应的 90%（覆盖修正不许钝化真实变化）。
/// 均值与第 16 节 U 表同一口径：箱内全部周的合并均值（Σ偏差 / 周数）。不达标 → 不采纳、停在收口闸（计划第 6.2 节第 1 条）。
public struct SRIPreregistration: Sendable, Equatable {
    public static let maximumSmoothedBias: Double = 1
    public static let maximumYearsBiasIn5To10: Double = 0.1
    public static let minimumIrregularityResponse: Double = 0.9
    /// 年数判据所在的平滑箱（5–10%，`SRITally.smoothingBin` = 2）。
    public static let yearsBin = 2

    /// 四箱各自的平滑 SRI 偏差（箱里没有周为 nil）。
    public let smoothedBias: [Double?]
    /// 5–10% 箱的年数偏差。
    public let yearsBias: Double?
    /// 各幅度的观测响应 / 真值响应（真值响应为 0 或没有周时不列）。
    public let irregularityResponse: [ReplayScenario.SlowMagnitude: Double]

    public init(tally: SRITally, variant: SRIVariant = .coverageAware) {
        let rows = tally.users(variant).flatMap { $0 }
        smoothedBias = SRITally.smoothingBinTitles.indices.map { bin in
            Self.pooledMean(rows.filter { SRITally.smoothingBin($0) == bin }.compactMap(\.smoothedBias))
        }
        yearsBias = Self.pooledMean(rows.filter { SRITally.smoothingBin($0) == Self.yearsBin }.compactMap(\.yearsBias))
        var response: [ReplayScenario.SlowMagnitude: Double] = [:]
        for magnitude in ReplayScenario.SlowMagnitude.allCases {
            guard let truth = Self.pooledMean(tally.irregularityTruthDeltasByVariant[variant]?[magnitude] ?? []), truth != 0,
                  let observed = Self.pooledMean(tally.irregularityObservedDeltasByVariant[variant]?[magnitude] ?? []) else { continue }
            response[magnitude] = observed / truth
        }
        irregularityResponse = response
    }

    public var biasPasses: Bool {
        smoothedBias.allSatisfy { value in value.map { abs($0) < Self.maximumSmoothedBias } ?? true }
    }

    public var yearsPasses: Bool {
        yearsBias.map { abs($0) < Self.maximumYearsBiasIn5To10 } ?? true
    }

    public var responsePasses: Bool {
        irregularityResponse.values.allSatisfy { $0 >= Self.minimumIrregularityResponse }
    }

    public var passes: Bool { biasPasses && yearsPasses && responsePasses }

    static func pooledMean(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }
}
