import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 阶段 7 Task 13（计划 T13，裁定 R-P7-38；执行口径 R-P7-H10）：夜前白天零步心率作只确认的辅助通道——行字段、辅助基线（下限 1.5 bpm）、
/// 只输出的辅助 z、门变体的第三通道；R1 的 z 基判据不看它；没有白天值时一切与 2.16.0 逐位相同。
@Suite("白天零步心率的辅助通道（计划 Task 13）")
struct DaytimeHeartRateTests {

    private let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_918

    /// 每行加上夜前白天零步心率：约 62 bpm 上下 ±1 的确定性起伏；`elevated` 里的行另加 `bump`。
    private func withDaytime(_ rows: [FeatureRow], elevated: Set<Int> = [], bump: Double = 8) -> [FeatureRow] {
        rows.enumerated().map { index, row in
            let base = 62 + Double(index % 5) * 0.5 - 1
            return row.withPrecedingDaytimeZeroStepHR(base + (elevated.contains(index) ? bump : 0))
        }
    }

    @Test("行字段：缺省 nil、编码缺键、旧 JSON 解出 nil；有值往返相等；副本都带着它")
    func rowField() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let plain = makeSyntheticRows(days: 3, seed: 7)[2]
        #expect(plain.precedingDaytimeZeroStepHR == nil)
        #expect(!String(decoding: try encoder.encode(plain), as: UTF8.self).contains("precedingDaytimeZeroStepHR"))
        let marked = plain.withPrecedingDaytimeZeroStepHR(63.5)
        #expect(try JSONDecoder().decode(FeatureRow.self, from: encoder.encode(marked)) == marked)
        #expect(marked.adding(labels: [.weekend]).precedingDaytimeZeroStepHR == 63.5)
        #expect(marked.withWorkday(true).precedingDaytimeZeroStepHR == 63.5)
        #expect(marked.withHardwareChanged(true).precedingDaytimeZeroStepHR == 63.5)
        #expect(marked.detectorRow.precedingDaytimeZeroStepHR == 63.5, "白天字段不是清晨字段，检测器视图照留")
        #expect(marked.withPrecedingDaytimeZeroStepHR(nil) == plain)
    }

    @Test("辅助通道：读夜前白天值；R1 的 z 基睡眠变差只看 SpO₂ 与 REM；白天通道的分母下限 1.5 bpm，另两个没有下限")
    func auxiliaryChannel() {
        let row = makeSyntheticRows(days: 3, seed: 7)[2].withPrecedingDaytimeZeroStepHR(70)
        #expect(AuxiliaryChannel.daytimeRestingHeartRate.value(in: row) == 70)
        #expect(AuxiliaryChannel.sleepWorsenedChannels == [.bloodOxygen, .remMinutes])
        #expect(!AuxiliaryChannel.sleepWorsenedChannels.contains(.daytimeRestingHeartRate))
        #expect(AuxiliaryChannel.daytimeRestingHeartRate.scaleFloor == 1.5)
        #expect(AuxiliaryChannel.bloodOxygen.scaleFloor == nil && AuxiliaryChannel.remMinutes.scaleFloor == nil)
    }

    @Test("辅助基线：白天值的起伏很小时分母取下限 1.5 bpm——当夜高 6 bpm 的 z ≈ 4，不会因 MAD 小而爆大")
    func baselineFloor() throws {
        var rows = withDaytime(makeSyntheticRows(days: 60, seed: 7))
        let t = 59
        rows[t] = rows[t].withPrecedingDaytimeZeroStepHR(62 + 6)
        let scale = BaselineScale(source: .mad15, floors: [:], acuteActiveDays: [], auxiliary: [.daytimeRestingHeartRate])
        let assessment = try #require(RobustBaseline.assess(rows: rows, at: t, options: .standard, scale: scale))
        let median = try #require(assessment.auxiliaryMedian[.daytimeRestingHeartRate])
        let z = try #require(assessment.auxiliaryZ[.daytimeRestingHeartRate])
        // 窗里的值只在 61–63 之间：1.4826 × MAD < 1.5，分母是下限。
        #expect(abs(z - (68 - median) / 1.5) < 1e-12)
    }

    @Test("生产：有白天值时输出带白天辅助 z、急性与确认层逐夜不变（R1 不看它）；没有白天值时输出与 2.16.0 同形（没有这个键）")
    func productionOnlyOutputs() throws {
        let rows = makeSyntheticRows(days: 160, seed: 7)
        let plain = EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: 200)
        #expect(plain.outputs.allSatisfy { $0.baselineAuxiliaryZ == nil })
        let daytime = EngineRunner.replay(rows: withDaytime(rows, elevated: [100, 101]), profile: profile, seed: seed, calibrationSimulations: 200)
        #expect(daytime.outputs.contains { $0.baselineAuxiliaryZ?[.daytimeRestingHeartRate] != nil })
        for (mine, reference) in zip(daytime.outputs, plain.outputs) {
            #expect(mine.acute == reference.acute && mine.acuteIsYellow == reference.acuteIsYellow)
            #expect(mine.cusumIsRed == reference.cusumIsRed && mine.cusumStatistic == reference.cusumStatistic)
            #expect(mine.labels == reference.labels && mine.band == reference.band)
        }
        let elevated = try #require(daytime.outputs[100].baselineAuxiliaryZ?[.daytimeRestingHeartRate])
        #expect(elevated > 2)
    }

    @Test("门变体：没有白天值时与生产逐位相同；有白天值时只改确认层的门，急性层逐夜不变")
    func gateVariant() {
        let rows = makeSyntheticRows(days: 160, seed: 7)
        let variant = AcuteTuning.daytimeHeartRateGateVariant
        #expect(variant.gate == .withDaytimeHeartRate(z: 2))
        #expect(variant.auxiliaryChannels.contains(.daytimeRestingHeartRate))
        let production = EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: 200)
        let same = EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: 200, tuning: variant)
        #expect(production.outputs == same.outputs)
        let daytimeRows = withDaytime(rows, elevated: Set(90...140))
        let base = EngineRunner.replay(rows: daytimeRows, profile: profile, seed: seed, calibrationSimulations: 200)
        let gated = EngineRunner.replay(rows: daytimeRows, profile: profile, seed: seed, calibrationSimulations: 200, tuning: variant)
        for (mine, reference) in zip(gated.outputs, base.outputs) {
            #expect(mine.acute == reference.acute && mine.acuteIsYellow == reference.acuteIsYellow)
        }
        // 门的白天一路记在快照的门记忆里（生产快照没有它）。
        #expect(base.snapshot.gateMemory == nil)
        #expect(gated.snapshot.gateMemory?.lastDaytimeHeartElevatedDay != nil)
    }

    @Test("门记忆：白天一路只看行 t 与 t − 1")
    func gateMemoryWindow() {
        let memory = SecondaryGateMemory(lastDaytimeHeartElevatedDay: 10)
        #expect(memory.daytimeHeartOpen(at: 10, rows: 2))
        #expect(memory.daytimeHeartOpen(at: 11, rows: 2))
        #expect(!memory.daytimeHeartOpen(at: 12, rows: 2))
        #expect(!SecondaryGateMemory().daytimeHeartOpen(at: 10, rows: 2))
    }
}
