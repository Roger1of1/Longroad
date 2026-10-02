import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 阶段 7 Task 18（审计第 12 项，ModelEngine 2.18.0）：步行平均心率与心率恢复作长期层对象——只进长期层、方向、样本门、先验与噪声、
/// 行字段的编码；没有这两个值的行与加上它们的行，其余一切逐位相同。
@Suite("心肺适能长期通道（计划 Task 18）")
struct CardioChannelsEngineTests {

    private let profile = UserProfile(sex: .male, ageYears: 42, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_261_002

    /// 每行加上步行心率（约 100 bpm、确定性起伏 ±2；`rise` 从 `riseFrom` 起每天加）与隔天一个的心率恢复（约 28）。
    private func withCardio(_ rows: [FeatureRow], riseFrom: Int = .max, risePerDay: Double = 0) -> [FeatureRow] {
        var result = rows
        for index in rows.indices {
            result = result.editing(index) { row in
                let wobble = Double(index % 5) - 2
                row.walkingHeartRate = 100 + wobble + (index >= riseFrom ? Double(index - riseFrom + 1) * risePerDay : 0)
                row.heartRateRecovery = index % 2 == 0 ? 28 + wobble / 2 : nil
            }
        }
        return result
    }

    @Test("两键追加在 FeatureKey 末尾；只有长期层消费：加上两个值之后，急性、确认层、SWC、标签与其余十一个特征的逐日输出逐位相同")
    func onlyTheLongTermLayerReadsThem() {
        #expect(Array(FeatureKey.allCases.suffix(2)) == [.walkingHeartRate, .heartRateRecovery])
        #expect(EngineParameters.Cardio.keys == [.walkingHeartRate, .heartRateRecovery])
        let rows = makeSyntheticRows(days: 240, seed: 7)
        let plain = EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: 200)
        let cardio = EngineRunner.replay(rows: withCardio(rows), profile: profile, seed: seed, calibrationSimulations: 200)
        let cardioKeys = Set(EngineParameters.Cardio.keys)
        for (mine, reference) in zip(cardio.outputs, plain.outputs) {
            #expect(mine.acute == reference.acute && mine.acuteIsYellow == reference.acuteIsYellow)
            #expect(mine.cusumStatistic == reference.cusumStatistic && mine.cusumIsRed == reference.cusumIsRed)
            #expect(mine.band == reference.band && mine.labels == reference.labels && mine.baselineZ == reference.baselineZ)
            #expect(mine.features.filter { !cardioKeys.contains($0.key) } == reference.features.filter { !cardioKeys.contains($0.key) })
            #expect(mine.longTermFindings.filter { !cardioKeys.contains($0.key) } == reference.longTermFindings.filter { !cardioKeys.contains($0.key) })
            #expect(mine.behaviorFindings == reference.behaviorFindings)
        }
        #expect(cardio.snapshot.filters.filter { !cardioKeys.contains($0.key) } == plain.snapshot.filters.filter { !cardioKeys.contains($0.key) })
        // 有值时两键都有逐日输出（观测进了滤波器）。
        let last = cardio.outputs[cardio.outputs.count - 1]
        #expect(last.features[.walkingHeartRate] != nil && last.features[.heartRateRecovery] != nil)
    }

    @Test("观测值原样取（不看打分与标签）；先验与噪声：步行心率 (105, 15)、心率恢复 (25, 10)，噪声 = MDC95 单次 / 2.77；趋势块、不进任何共享集合")
    func priorsNoiseAndSpecs() {
        let row = makeSyntheticRows(days: 3, seed: 7)[2].editing { $0.walkingHeartRate = 104; $0.heartRateRecovery = 31; $0.labels = [.exogenous] }
        #expect(FeatureFilter.observationValue(key: .walkingHeartRate, row: row) == 104)
        #expect(FeatureFilter.observationValue(key: .heartRateRecovery, row: row) == 31)
        for key in EngineParameters.Cardio.keys {
            #expect(FeatureModelSpecs.spec(for: key, profile: profile).blocks.count == 1)
            #expect(!EngineParameters.FeatureModel.covariateFeatureKeys.contains(key))
            #expect(!EngineParameters.hardwareChangeFeatureKeys.contains(key))
            #expect(!EngineParameters.LongTerm.trendFilterKeys.contains(key))
            #expect(!EngineParameters.FeatureModel.reselectedFeatureKeys.contains(key))
            #expect(!EngineParameters.Runner.missingDegradationKeys.contains(key))
        }
        #expect(abs(EngineParameters.FeatureModel.observationNoiseSD(for: .walkingHeartRate) - 6 / 2.77) < 1e-12)
        #expect(abs(EngineParameters.FeatureModel.observationNoiseSD(for: .heartRateRecovery) - 10 / 2.77) < 1e-12)
        let walking = FeatureModelSpecs.prior(for: .walkingHeartRate, profile: profile, warmup: [])
        #expect(walking.mean[0] == 105)
    }

    @Test("方向：步行心率低为好、心率恢复高为好；样本门：心率恢复同 VO2 max 的稀疏口径（总数 ≥ 4），步行心率同步速（n / 8 ≥ 4）")
    func directionAndSampleGates() {
        #expect(EngineParameters.LongTerm.higherIsBetter(for: .walkingHeartRate) == false)
        #expect(EngineParameters.LongTerm.higherIsBetter(for: .heartRateRecovery) == true)
        #expect(!BehaviorTrendTest.isDeclineAdverse(for: .walkingHeartRate))
        #expect(BehaviorTrendTest.isDeclineAdverse(for: .heartRateRecovery))
        #expect(LongTermChangeTest.effectiveWeeklySampleCount(key: .heartRateRecovery, sampleCount56Days: 3) == nil)
        #expect(LongTermChangeTest.effectiveWeeklySampleCount(key: .heartRateRecovery, sampleCount56Days: 4) == 1)
        #expect(LongTermChangeTest.effectiveWeeklySampleCount(key: .heartRateRecovery, sampleCount56Days: 24) == 3)
        #expect(LongTermChangeTest.effectiveWeeklySampleCount(key: .walkingHeartRate, sampleCount56Days: 31) == nil)
        #expect(LongTermChangeTest.effectiveWeeklySampleCount(key: .walkingHeartRate, sampleCount56Days: 32) == 4)
        #expect(EngineParameters.Runner.longTermKeys.suffix(2) == [.walkingHeartRate, .heartRateRecovery])
    }

    @Test("长期层报得出：步行心率 8 周里稳步升 ≥ 10 bpm → 一条步行心率的变差发现（isImprovement == false）；平稳时没有")
    func longTermFindsAWalkingHeartRateRise() {
        let rows = makeSyntheticRows(days: 330, seed: 11)
        let flat = EngineRunner.replay(rows: withCardio(rows), profile: profile, seed: seed, calibrationSimulations: 200)
        let flatFindings = flat.outputs.flatMap(\.longTermFindings).filter { $0.key == .walkingHeartRate }
        #expect(flatFindings.isEmpty)
        let rising = EngineRunner.replay(
            rows: withCardio(rows, riseFrom: 240, risePerDay: 0.2), profile: profile, seed: seed, calibrationSimulations: 200
        )
        let findings = rising.outputs.flatMap(\.longTermFindings).filter { $0.key == .walkingHeartRate }
        #expect(!findings.isEmpty)
        #expect(findings.allSatisfy { !$0.isImprovement && $0.cumulativeChange > 0 })
    }

    @Test("行字段：缺省 nil、编码缺键、旧 JSON 解出 nil；有值往返相等；副本都带着它们")
    func rowFields() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let plain = makeSyntheticRows(days: 3, seed: 7)[2]
        #expect(plain.walkingHeartRate == nil && plain.heartRateRecovery == nil)
        let json = String(decoding: try encoder.encode(plain), as: UTF8.self)
        #expect(!json.contains("walkingHeartRate") && !json.contains("heartRateRecovery"))
        let marked = plain.editing { $0.walkingHeartRate = 101; $0.heartRateRecovery = 29 }
        #expect(try JSONDecoder().decode(FeatureRow.self, from: encoder.encode(marked)) == marked)
        #expect(marked.adding(labels: [.weekend]).walkingHeartRate == 101)
        #expect(marked.withWorkday(true).heartRateRecovery == 29)
        #expect(marked.withHardwareChanged(true).walkingHeartRate == 101)
        #expect(marked.withPrecedingDaytimeZeroStepHR(60).heartRateRecovery == 29)
        #expect(marked.detectorRow.walkingHeartRate == 101)
    }
}

private extension FeatureRow {
    func editing(_ edit: (inout MutableRow) -> Void) -> FeatureRow {
        var mutable = MutableRow(self)
        edit(&mutable)
        return mutable.row
    }
}
