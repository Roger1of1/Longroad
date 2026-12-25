import Foundation
import Testing
import ModelEngine
import VitalsCore
@testable import AgeEngine

/// 计划 Global Constraints「公开类型 Codable 往返后 ==」。
@Suite("AgeEngine Codable 往返")
struct AgeCodableTests {

    private func roundTrip<T: Codable & Equatable>(_ value: T) throws -> T {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(value)
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func json<T: Encodable>(_ value: T) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try #require(String(data: try encoder.encode(value), encoding: .utf8))
    }

    @Test("AgeInputs 往返：含全部可选字段与乱序字典")
    func ageInputsRoundTrip() throws {
        let inputs = AgeInputs(
            profile: UserProfile(sex: .female, ageYears: 47.5, isRegularlyTrained: true, menstrualCycleLengthDays: 29),
            metrics: [
                .walkingSpeed: MetricObservation(value: 1.25, posteriorSD: 0.04),
                .vo2Max: MetricObservation(value: 36.2, posteriorSD: 1.1, isStale: true),
                .sleepRHR: MetricObservation(value: 61, posteriorSD: 0.8),
            ],
            vo2MaxCalibrationOffset: 5.5,
            sleepRHRReferenceOverride: 62
        )
        #expect(try roundTrip(inputs) == inputs)
        let minimal = AgeInputs(profile: makeProfile(), metrics: [:])
        #expect(try roundTrip(minimal) == minimal)
    }

    @Test("metrics 字典以键控 JSON 对象编码（键为指标名），不是交替数组")
    func metricsEncodeAsKeyedObject() throws {
        let inputs = AgeInputs(profile: makeProfile(), metrics: [.sleepRHR: observation(58), .vo2Max: observation(45)])
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let json = try #require(String(data: try encoder.encode(inputs), encoding: .utf8))
        #expect(json.contains("\"metrics\":{\"sleepRHR\":{"))
        #expect(json.contains("\"vo2Max\":{"))
        // 可选字段为 nil 时不写键
        #expect(!json.contains("vo2MaxCalibrationOffset"))
        #expect(!json.contains("sleepRHRReferenceOverride"))
    }

    @Test("MetricContribution 往返，含灰项；AgeMetric / RetentionSet 原始值稳定")
    func contributionRoundTrip() throws {
        let contributions = BaselineAgeCalculator.contributions(
            AgeInputs(profile: makeProfile(ageYears: 66), metrics: [.sleepRHR: observation(70), .walkingSpeed: observation(1.0)]),
            b: 0.09,
            retention: .high
        )
        #expect(try roundTrip(contributions) == contributions)
        #expect(AgeMetric.allCases.map(\.rawValue) == ["vo2Max", "sleepRHR", "sleepRegularity", "walkingSpeed"])
        // AgeEngine 3.7.0: systolic blood pressure no longer enters body age; only stored data from earlier versions carries it.
        #expect(AgeMetric.retiredRawValues == ["systolicBP"])
        #expect(AgeMetric.retiredRawValues.allSatisfy { AgeMetric(rawValue: $0) == nil })
        #expect(RetentionSet.allCases.map(\.rawValue) == ["low", "mid", "high"])
        #expect(try roundTrip(RetentionSet.high) == .high)
        #expect(try roundTrip(MetricObservation(value: 1, posteriorSD: 0, isStale: true)) == MetricObservation(value: 1, posteriorSD: 0, isStale: true))
    }

    // MARK: - Task 4

    @Test("估计与滞后状态 Codable 往返")
    func estimateAndLagStateRoundTrip() throws {
        var lag = DisplayLagState()
        let estimate = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), scoredNights: 30, gateIsCalibrating: false, weekIndex: 2934)
        #expect(try roundTrip(estimate) == estimate)
        #expect(try roundTrip(lag) == lag)
        #expect(try roundTrip(DisplayLagState()) == DisplayLagState())
        // 校准中的估计（displayedDelta nil）
        var frozen = DisplayLagState()
        let calibrating = WeeklyAgeUpdater.update(&frozen, inputs: makeTypicalInputs(), scoredNights: 30, gateIsCalibrating: true, weekIndex: 1)
        #expect(try roundTrip(calibrating) == calibrating)
        // AgeEngine 3.7.1: an estimate says what is missing for a number, and only then has the key.
        let waiting = WeeklyAgeUpdater.update(&frozen, inputs: makeTypicalInputs(), scoredNights: 6, gateIsCalibrating: true, weekIndex: 1)
        #expect(waiting.missing == .nights)
        #expect(try roundTrip(waiting) == waiting)
        #expect(try json(waiting).contains("\"missing\":\"nights\""))
        #expect(try !json(estimate).contains("missing") && !json(calibrating).contains("missing"))
        #expect(BaselineAgeEstimate.Missing.allCases.map(\.rawValue) == ["cardioFitness", "nights"], "stored names")
        // 区间字段齐全：往返后派生的 lower / upper 与 halfWidth 相同
        let interval = AgeIntervalPropagator.interval(AgeInputs(profile: makeProfile(), metrics: [.vo2Max: observation(50)]))
        let decoded = try roundTrip(interval)
        #expect(decoded == interval)
        #expect(decoded.halfWidth == interval.halfWidth)
        #expect(decoded.biasHalfWidth == 2.6)
    }

    // MARK: - AgeEngine 3.7.0: data stored by 3.6.0 and earlier

    /// An estimate as AgeEngine 3.6.0 stored it in `_ageWeekly` and the `ageWeekly` events (`JSONEncoder`, `.sortedKeys`): five
    /// contributions, the last one systolic blood pressure, and an interval whose upper end carries a hypertension notification's
    /// 2 years.
    static let estimate360 = """
        {"contributions":[{"deviation":6.85,"isGreyed":false,"metric":"vo2Max","retention":0.9,"weight":0.6,"years":-1.6353},\
        {"deviation":-8,"isGreyed":false,"metric":"sleepRHR","retention":0.75,"weight":0.6,"years":-0.4533},\
        {"deviation":0,"isGreyed":true,"metric":"sleepRegularity","retention":0.85,"weight":0.5,"years":0},\
        {"deviation":0.1,"isGreyed":false,"metric":"walkingSpeed","retention":0.55,"weight":0,"years":0},\
        {"deviation":-8,"isGreyed":false,"metric":"systolicBP","retention":1,"weight":0.5,"years":-0.7477}],\
        "delta":-2.8363,"displayedDelta":-3,"interval":{"biasHalfWidth":0,"hypertensionUpperExtension":2,"lower":-4.5,\
        "statisticalHalfWidth":1.2,"systematic":[-3.3,-2.4],"upper":0.8},"isCalibrating":false,"weekIndex":2934}
        """

    @Test("3.6.0 存下的周更估计照样解得开：血压一项跳过，其余贡献、Δ、显示整数与区间（含当时上端的 2 岁）原样；再编码不写血压")
    func estimateStoredBy360Decodes() throws {
        let estimate = try JSONDecoder().decode(BaselineAgeEstimate.self, from: Data(Self.estimate360.utf8))
        #expect(estimate.contributions.map(\.metric) == AgeMetric.allCases)
        let vo2 = MetricContribution(metric: .vo2Max, deviation: 6.85, years: -1.6353, weight: 0.6, retention: 0.9, isGreyed: false)
        #expect(estimate.contributions[0] == vo2)
        #expect(estimate.contributions[2].isGreyed)
        #expect(estimate.delta == -2.8363 && estimate.displayedDelta == -3 && !estimate.isCalibrating && estimate.weekIndex == 2934)
        #expect(estimate.interval.lower == -4.5 && estimate.interval.upper == 0.8, "the range as it was shown, upper end with the 2 years")
        #expect(estimate.interval.systematic == -3.3 ... -2.4)
        #expect(estimate.interval.statisticalHalfWidth == 1.2 && estimate.interval.biasHalfWidth == 0)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let reencoded = try encoder.encode(estimate)
        let json = try #require(String(data: reencoded, encoding: .utf8))
        #expect(!json.contains("systolicBP") && !json.contains("hypertension"))
        #expect(try JSONDecoder().decode(BaselineAgeEstimate.self, from: reencoded) == estimate)
        // Nothing stored before 3.7.1 says what is missing: it decodes to nil and keeps the number it showed.
        #expect(estimate.missing == nil)
        // A calibrating estimate has no displayedDelta key (the synthesized encoder's encodeIfPresent) and decodes too.
        let calibrating = Self.estimate360.replacingOccurrences(of: "\"displayedDelta\":-3,", with: "")
        #expect(try JSONDecoder().decode(BaselineAgeEstimate.self, from: Data(calibrating.utf8)).displayedDelta == nil)
    }

    @Test("3.6.0 存下的滞后状态照样解得开：血压的水平跳过、其余原样；认不出的指标名仍然解不开")
    func lagStateStoredBy360Decodes() throws {
        let stored = """
            {"displayedDelta":-3,"lastRounded":-3,"levelsAtLastChange":{"sleepRHR":52,"systolicBP":112,"vo2Max":55},"weekIndex":2934}
            """
        let lag = try JSONDecoder().decode(DisplayLagState.self, from: Data(stored.utf8))
        #expect(lag.levelsAtLastChange == [.vo2Max: 55, .sleepRHR: 52])
        #expect(lag.displayedDelta == -3 && lag.lastRounded == -3 && lag.weekIndex == 2934)
        #expect(try JSONDecoder().decode(DisplayLagState.self, from: Data("{\"levelsAtLastChange\":{}}".utf8)) == DisplayLagState())
        let unknownLevel = "{\"levelsAtLastChange\":{\"heartAge\":1}}"
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(DisplayLagState.self, from: Data(unknownLevel.utf8))
        }
        let unknownContribution = Self.estimate360.replacingOccurrences(of: "\"metric\":\"systolicBP\"", with: "\"metric\":\"heartAge\"")
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(BaselineAgeEstimate.self, from: Data(unknownContribution.utf8))
        }
    }

    @Test("滞后状态的 levelsAtLastChange 以键控 JSON 对象编码，键按指标名")
    func lagStateLevelsEncodeAsKeyedObject() throws {
        var lag = DisplayLagState()
        IntegerLag.update(&lag, delta: -2.7, levels: [.sleepRHR: 58.5, .vo2Max: 44], weekIndex: 7)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let json = try #require(String(data: try encoder.encode(lag), encoding: .utf8))
        #expect(json.contains("\"levelsAtLastChange\":{\"sleepRHR\":58.5,\"vo2Max\":44}"))
        #expect(json.contains("\"displayedDelta\":-3"))
        #expect(json.contains("\"lastRounded\":-3"))
        #expect(json.contains("\"weekIndex\":7"))
    }

    @Test("StatusAdjustment 往返：含 tier nil 与四档")
    func statusAdjustmentRoundTrip() throws {
        #expect(try roundTrip(StatusAdjustment.unavailable) == .unavailable)
        for tier in StatusTier.allCases {
            let adjustment = StatusAdjustment(years: -0.3125, tier: tier)
            #expect(try roundTrip(adjustment) == adjustment)
        }
        let evaluated = StatusItem.evaluate(
            output: makeOutput(hrvDeviation: -0.2, hrvLevelInterval: -0.3...0.3, rhrDeviation: 4, band: .below),
            row: makeRow(),
            intraCorrelation: 0.5
        )
        #expect(try roundTrip(evaluated) == evaluated)
    }
}
