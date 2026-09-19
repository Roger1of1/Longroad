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

    @Test("AgeInputs 往返：含全部可选字段与乱序字典")
    func ageInputsRoundTrip() throws {
        let inputs = AgeInputs(
            profile: UserProfile(sex: .female, ageYears: 47.5, isRegularlyTrained: true, menstrualCycleLengthDays: 29),
            metrics: [
                .systolicBP: MetricObservation(value: 128, posteriorSD: 2.5, sampleCount: 12),
                .vo2Max: MetricObservation(value: 36.2, posteriorSD: 1.1, sampleCount: 40, isStale: true),
                .sleepRHR: MetricObservation(value: 61, posteriorSD: 0.8, sampleCount: 60),
            ],
            vo2MaxCalibrationOffset: 5.5,
            sleepRHRReferenceOverride: 62,
            hasRecentHypertensionEvent: true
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
        #expect(AgeMetric.allCases.map(\.rawValue) == ["vo2Max", "sleepRHR", "sleepRegularity", "walkingSpeed", "systolicBP"])
        #expect(RetentionSet.allCases.map(\.rawValue) == ["low", "mid", "high"])
        #expect(try roundTrip(RetentionSet.high) == .high)
        #expect(try roundTrip(MetricObservation(value: 1, posteriorSD: 0, sampleCount: 0, isStale: true)) == MetricObservation(value: 1, posteriorSD: 0, sampleCount: 0, isStale: true))
    }

    // MARK: - Task 4

    @Test("估计与滞后状态 Codable 往返")
    func estimateAndLagStateRoundTrip() throws {
        var lag = DisplayLagState()
        let estimate = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), isCalibrating: false, weekIndex: 2934)
        #expect(try roundTrip(estimate) == estimate)
        #expect(try roundTrip(lag) == lag)
        #expect(try roundTrip(DisplayLagState()) == DisplayLagState())
        // 校准中的估计（displayedDelta nil）
        var frozen = DisplayLagState()
        let calibrating = WeeklyAgeUpdater.update(&frozen, inputs: makeTypicalInputs(), isCalibrating: true, weekIndex: 1)
        #expect(try roundTrip(calibrating) == calibrating)
        // 区间字段齐全：往返后派生的 lower / upper 与 halfWidth 相同
        let interval = AgeIntervalPropagator.interval(
            AgeInputs(profile: makeProfile(), metrics: [.vo2Max: observation(50)], hasRecentHypertensionEvent: true)
        )
        let decoded = try roundTrip(interval)
        #expect(decoded == interval)
        #expect(decoded.halfWidth == interval.halfWidth)
        #expect(decoded.hypertensionUpperExtension == 2 && decoded.biasHalfWidth == 2.6)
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
