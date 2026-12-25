import Foundation

/// 一次周更的基准年龄估计（规格 6.4）：中心 Δ、区间、带滞后的显示整数、各项贡献。
/// Task 11 把它写进结算并落 `"ageWeekly"` 事件；`AgeLineFormatter` 用它出年龄行。
///
/// Decoding skips contributions of retired metrics (`AgeMetric.retiredRawValues`): an estimate stored by AgeEngine 3.6.0 or
/// earlier also lists systolic blood pressure, and still decodes, with the other contributions and its `delta` and `interval` as
/// they were computed then. Any other unknown metric still fails. Encoding is synthesized.
///
/// Three kinds of estimate (AgeEngine 3.7.1, D-UI-25), the same for every reader:
/// - `missing` says what a person still needs: **no number**. `delta` and `interval` are what the counted signals alone would give;
///   without cardio fitness that is close to the real age for everybody, so nothing shows them;
/// - calibrating with nothing missing: an **early** number, `delta` rounded (`earlyDelta(ageYears:)`), until `CalibrationGate` opens;
/// - not calibrating: the number, `displayedDelta`.
public struct BaselineAgeEstimate: Sendable, Equatable, Codable {

    /// What stands in the way of a body age.
    public enum Missing: String, Sendable, Equatable, Codable, CaseIterable {
        /// Cardio fitness is not counted: no reading, or none recent enough.
        case cardioFitness
        /// The nights: fewer than `CalibrationExit.firstNumberScoredNights` scored ones, or no sleeping heart rate counted.
        case nights
    }

    /// 中心值 Δ_base（b 0.09、r mid、已 ±10 截断；until 3.7.1 also 已收缩）。
    public let delta: Double
    public let interval: AgeInterval
    /// 滞后后的显示整数；nil = 校准中。Since 3.8.0 never one that makes a body age under 18 (`BodyAgeFloor`).
    public let displayedDelta: Int?
    public let isCalibrating: Bool
    /// What is missing for a number; nil when nothing is. Estimates stored by 3.7.0 and earlier did not say: they decode to nil and
    /// keep what they showed. Not written when nil, so an estimate with a number has the same bytes as before.
    public let missing: Missing?
    /// 固定 `AgeMetric.allCases` 顺序；灰项（缺失 / stale）`isGreyed`。
    public let contributions: [MetricContribution]
    /// 本次周更的 ISO 周序号（由调用方传入）。
    public let weekIndex: Int

    public init(
        delta: Double,
        interval: AgeInterval,
        displayedDelta: Int?,
        isCalibrating: Bool,
        missing: Missing? = nil,
        contributions: [MetricContribution],
        weekIndex: Int
    ) {
        precondition(delta.isFinite, "delta 必须是有限数")
        precondition(missing == nil || (isCalibrating && displayedDelta == nil), "an estimate with something missing has no number")
        self.delta = delta
        self.interval = interval
        self.displayedDelta = displayedDelta
        self.isCalibrating = isCalibrating
        self.missing = missing
        self.contributions = contributions
        self.weekIndex = weekIndex
    }

    private enum CodingKeys: String, CodingKey {
        case delta, interval, displayedDelta, isCalibrating, missing, contributions, weekIndex
    }

    /// The synthesized decoder's behaviour (no precondition runs, `displayedDelta` and `missing` may be absent), except that
    /// contributions of retired metrics are left out (type doc).
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        delta = try container.decode(Double.self, forKey: .delta)
        interval = try container.decode(AgeInterval.self, forKey: .interval)
        displayedDelta = try container.decodeIfPresent(Int.self, forKey: .displayedDelta)
        isCalibrating = try container.decode(Bool.self, forKey: .isCalibrating)
        missing = try container.decodeIfPresent(Missing.self, forKey: .missing)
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

extension BaselineAgeEstimate {

    /// What the person still needs for a number, whichever version stored the estimate: `missing`; and for one of 3.7.0 or earlier, which
    /// did not say, cardio fitness while it calibrates without a counted reading. One of theirs that shows a number keeps it until the
    /// next settlement works it out again.
    public var stillNeeds: Missing? {
        if let missing { return missing }
        let fitnessCounts = contributions.contains { $0.metric == .vo2Max && !$0.isGreyed }
        return isCalibrating && !fitnessCounts ? .cardioFitness : nil
    }

    /// The early number of a person of `ageYears`: the centre rounded as the lag rounds it, with the same floor as the number that follows it
    /// (`BodyAgeFloor`). nil when there is no number, or already a regular one. `ageYears` nil: the birthday is not known, and nothing is
    /// raised.
    public func earlyDelta(ageYears: Double?) -> Int? {
        guard isCalibrating, stillNeeds == nil else { return nil }
        let rounded = IntegerLag.roundedCandidate(delta)
        guard let ageYears else { return rounded }
        return BodyAgeFloor.raised(rounded, ageYears: ageYears)
    }
}

extension BaselineAgeEstimate.Missing {

    /// The first thing in the way of a number, nil when nothing is. The one place this is decided.
    ///
    /// Cardio fitness comes first when both are missing: the sentence for the nights promises a body age after a week, which is true
    /// only for someone whose fitness is there.
    static func first(in contributions: [MetricContribution], scoredNights: Int) -> Self? {
        func counts(_ metric: AgeMetric) -> Bool {
            contributions.contains { $0.metric == metric && !$0.isGreyed }
        }
        guard counts(.vo2Max) else { return .cardioFitness }
        guard scoredNights >= AgeParameters.Display.CalibrationExit.firstNumberScoredNights, counts(.sleepRHR) else { return .nights }
        return nil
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
