import Foundation
import Testing
import ModelEngine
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
}
