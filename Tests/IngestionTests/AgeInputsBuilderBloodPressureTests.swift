import AgeEngine
import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// 血压进身体年龄（2026-10-08，规格 4.2「仅当用户有袖带且 30 日内 ≥3 次读数」、6.3 血压行与高血压提示事件）。
@Suite("AgeInputsBuilder：血压读数与血压提示事件")
struct AgeInputsBuilderBloodPressureTests {

    private static let now = Date(timeIntervalSince1970: 1_790_000_000)
    private static let calendar = Calendar.deterministic(offset: 0)
    private static let profile = UserProfile(sex: .male, ageYears: 45, isRegularlyTrained: false, menstrualCycleLengthDays: nil)

    private static func day(_ offset: Double) -> Date { now.addingTimeInterval(offset * 86_400) }

    private static func readings(_ values: [Double], startingDay: Double = -20) -> [(date: Date, value: Double)] {
        var result: [(date: Date, value: Double)] = []
        for (index, value) in values.enumerated() {
            result.append((date: day(startingDay + Double(index)), value: value))
        }
        return result
    }

    private static func inputs(
        systolic: [(date: Date, value: Double)] = [], events: [Date] = []
    ) -> AgeInputs {
        AgeInputsBuilder.inputs(
            profile: profile, settings: ProfileSettings(), outputs: [], scoredNights: 0, firstScoredCycleStart: nil,
            appleDailies: [], vo2MaxSamples: [], sleeps: [], systolicSamples: systolic, hypertensionEvents: events,
            now: now, calendar: calendar
        ).inputs
    }

    @Test("近 30 天 ≥ 3 次读数 → 均值进年龄，posteriorSD = 样本 SD ÷ √n；2 次、或都在 30 天之前 → 不出现")
    func systolicObservationNeedsThreeRecentReadings() throws {
        let three = Self.readings([128, 132, 136])
        let observation = try #require(AgeInputsBuilder.systolicObservation(three, now: Self.now))
        #expect(observation.value == 132)
        #expect(abs(observation.posteriorSD - 5 / Double(3).squareRoot()) < 1e-12, "样本 SD 4 低于下限 5 → 取 5")
        #expect(!observation.isStale)

        let spread = Self.readings([120, 140, 160])
        let wide = try #require(AgeInputsBuilder.systolicObservation(spread, now: Self.now))
        #expect(abs(wide.posteriorSD - 20 / Double(3).squareRoot()) < 1e-12)

        #expect(AgeInputsBuilder.systolicObservation(Self.readings([130, 131]), now: Self.now) == nil)
        #expect(AgeInputsBuilder.systolicObservation(Self.readings([130, 131, 132], startingDay: -40), now: Self.now) == nil)
        // 窗外的读数不进均值；晚于此刻的不算。
        var mixed = Self.readings([180], startingDay: -45)
        mixed += three
        mixed.append((date: Self.day(1), value: 200))
        #expect(AgeInputsBuilder.systolicObservation(mixed, now: Self.now)?.value == 132)
        #expect(AgeInputsBuilder.systolicObservation(Self.readings([130, .nan, 132, 134]), now: Self.now)?.value == 132)
    }

    @Test("血压提示事件：近 90 天内有一次 → hasRecentHypertensionEvent；更早或晚于此刻的不算")
    func recentHypertensionEvent() {
        #expect(AgeInputsBuilder.hasRecentHypertensionEvent([Self.day(-89)], now: Self.now))
        #expect(AgeInputsBuilder.hasRecentHypertensionEvent([Self.day(-90)], now: Self.now))
        #expect(!AgeInputsBuilder.hasRecentHypertensionEvent([Self.day(-91)], now: Self.now))
        #expect(!AgeInputsBuilder.hasRecentHypertensionEvent([Self.day(1)], now: Self.now))
        #expect(!AgeInputsBuilder.hasRecentHypertensionEvent([], now: Self.now))
    }

    @Test("接进 AgeInputs：有读数时多一个血压指标、提示事件只加宽区间上界 2 岁、不改中心值；都没有时与接上之前相同")
    func wiredIntoAgeInputs() {
        let none = Self.inputs()
        #expect(none.metrics[.systolicBP] == nil)
        #expect(!none.hasRecentHypertensionEvent)

        let measured = Self.inputs(systolic: Self.readings([140, 142, 144]))
        #expect(measured.metrics[.systolicBP]?.value == 142)

        let flagged = Self.inputs(systolic: Self.readings([140, 142, 144]), events: [Self.day(-10)])
        #expect(flagged.hasRecentHypertensionEvent)
        #expect(BaselineAgeCalculator.center(flagged) == BaselineAgeCalculator.center(measured), "提示事件不改中心值")
        let plain = AgeIntervalPropagator.interval(measured)
        let widened = AgeIntervalPropagator.interval(flagged)
        #expect(abs((widened.upper - plain.upper) - AgeParameters.Hypertension.upperExtensionYears) < 1e-9)
        #expect(widened.lower == plain.lower)
        // 血压高于参照 120 mmHg：中心值比没有血压时老。
        #expect(BaselineAgeCalculator.center(measured) > BaselineAgeCalculator.center(none))
    }
}
