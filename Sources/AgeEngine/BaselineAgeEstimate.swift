import Foundation

/// 一次周更的基准年龄估计（规格 6.4）：中心 Δ、区间、带滞后的显示整数、各项贡献。
/// Task 11 把它写进结算并落 `"ageWeekly"` 事件；`AgeLineFormatter` 用它出年龄行。
///
/// Decoding skips contributions of retired metrics (`AgeMetric.retiredRawValues`): an estimate stored by AgeEngine 3.6.0 or
/// earlier also lists systolic blood pressure, and still decodes, with the other contributions and its `delta` and `interval` as
/// they were computed then. Any other unknown metric still fails. Encoding is synthesized.
public struct BaselineAgeEstimate: Sendable, Equatable, Codable {
    /// 中心值 Δ_base（b 0.09、r mid、已收缩与 ±10 截断）。
    public let delta: Double
    public let interval: AgeInterval
    /// 滞后后的显示整数；nil = 校准中。
    public let displayedDelta: Int?
    public let isCalibrating: Bool
    /// 固定 `AgeMetric.allCases` 顺序；灰项（缺失 / stale）`isGreyed`。
    public let contributions: [MetricContribution]
    /// 本次周更的 ISO 周序号（由调用方传入）。
    public let weekIndex: Int

    public init(
        delta: Double,
        interval: AgeInterval,
        displayedDelta: Int?,
        isCalibrating: Bool,
        contributions: [MetricContribution],
        weekIndex: Int
    ) {
        precondition(delta.isFinite, "delta 必须是有限数")
        self.delta = delta
        self.interval = interval
        self.displayedDelta = displayedDelta
        self.isCalibrating = isCalibrating
        self.contributions = contributions
        self.weekIndex = weekIndex
    }

    private enum CodingKeys: String, CodingKey {
        case delta, interval, displayedDelta, isCalibrating, contributions, weekIndex
    }

    /// The synthesized decoder's behaviour (no precondition runs, `displayedDelta` may be absent), except that contributions of
    /// retired metrics are left out (type doc).
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        delta = try container.decode(Double.self, forKey: .delta)
        interval = try container.decode(AgeInterval.self, forKey: .interval)
        displayedDelta = try container.decodeIfPresent(Int.self, forKey: .displayedDelta)
        isCalibrating = try container.decode(Bool.self, forKey: .isCalibrating)
        var entries = try container.nestedUnkeyedContainer(forKey: .contributions)
        var contributions: [MetricContribution] = []
        while !entries.isAtEnd {
            if let contribution = try entries.decode(StoredContribution.self).contribution {
                contributions.append(contribution)
            }
        }
        self.contributions = contributions
        weekIndex = try container.decode(Int.self, forKey: .weekIndex)
    }
}

/// One stored contribution: nil when its metric is retired (`AgeMetric.retiredRawValues`), otherwise decoded as usual.
private struct StoredContribution: Decodable {
    let contribution: MetricContribution?

    private enum CodingKeys: String, CodingKey {
        case metric
    }

    init(from decoder: any Decoder) throws {
        let metric = try decoder.container(keyedBy: CodingKeys.self).decode(String.self, forKey: .metric)
        contribution = AgeMetric.retiredRawValues.contains(metric) ? nil : try MetricContribution(from: decoder)
    }
}
