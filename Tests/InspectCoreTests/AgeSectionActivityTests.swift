import AgeEngine
import Foundation
import Ingestion
import ModelEngine
import SceneEngine
import Testing
import VitalsCore
@testable import InspectCore

/// 第 5 节的活动与 VO2 max 一行（阶段 7 Task 7；实机清单第 33 项只记比例）。
@Suite("lr-inspect 第 5 节：VO2 剔除比例、个体 SD、非步数当量天数占比")
struct AgeSectionActivityTests {

    @Test("InspectCore 第 5 节加 VO2 剔除比例与个体 SD、非步数当量天数占比（只写比例与 SD，不列样本值）")
    func activityAndVO2Line() throws {
        let history = SyntheticWhoop.documented(days: 30)
        let latest = try #require(history.appleDailies.last).windowEnd
        let evidence = AgeInputsBuilder.VO2Evidence(
            exclusions: [AgeInputsBuilder.VO2Exclusion(reason: .heat, sampleDate: latest, workoutEnd: latest, temperatureCelsius: 32)],
            consideredSamples: 4, sampleSD: 1.2, sdSamples: 3
        )
        let weekly = AgeWeeklyEvent(
            ageEngineVersion: AgeEngine.version, weekIndex: 1,
            estimate: BaselineAgeEstimate(
                delta: 0, interval: AgeInterval(systematic: 0...0, statisticalHalfWidth: 0, biasHalfWidth: 0, hypertensionUpperExtension: 0),
                displayedDelta: nil, isCalibrating: true, contributions: [], weekIndex: 1
            ),
            gate: CalibrationGateInputs(
                vo2MaxSamples: 0, vo2MaxSamplesTotal: 0, scoredNights: 0, sriValidWeeks: 0, walkingSpeedWeeks: 0, daysSinceFirstScored: 0
            ),
            bodyShape: BodyShapeState(), vo2: evidence
        )
        let credited = history.appleDailies.prefix(3).map { daily in
            ActivityEquivalentsEvent(
                ageEngineVersion: AgeEngine.version, daytimeCycleID: daily.cycleID, windowStart: daily.windowStart, windowEnd: daily.windowEnd,
                equivalents: ActivityEquivalents(steps: daily.steps, workoutEquivalents: 3_000, pushEquivalents: nil,
                                                 total: daily.steps.map { $0 + 3_000 }, lowConfidence: false),
                creditedWorkouts: 1
            )
        }
        let dataset = InspectDataset(
            cycles: history.cycles, sleeps: history.sleeps,
            recoveries: Dictionary(uniqueKeysWithValues: history.recoveries.map { ($0.cycleID, $0) }),
            appleDailies: history.appleDailies, settlements: [], degradedEvents: [], undecodableDegradedEvents: 0,
            eventCount: 0, rawCounts: [:], storedSnapshot: nil, source: .inMemory,
            ageWeeklyEvents: [weekly], activityEvents: Array(credited)
        )
        let analysis = InspectAnalysis(
            dataset: dataset,
            options: InspectOptions(sex: .male, ageYears: 35, seed: 1, calibrationSimulations: 100, includesForecastSweep: false)
        )
        let line = try #require(AgeSection.activityAndVO2Lines(analysis, latest: latest).first)
        #expect(line.contains("高温剔除（手机最近一次周更）：25%（1 / 4）"))
        #expect(line.contains("VO2 max 单样本 SD："))
        let days = history.appleDailies.filter { $0.steps != nil }.count
        #expect(line.contains("非步数当量的天：\(InspectFormat.percent(3.0 / Double(days)))"))
        #expect(!line.contains("44"), "不列 VO2 样本值")
        #expect(AgeSection.render(analysis).contains("活动与 VO2 max（阶段 7 Task 7"))
    }
}
