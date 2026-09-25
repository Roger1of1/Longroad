import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// `AcuteTuning.production`（阶段 7 Task 10）不得改动现行引擎：`.legacy`（2.11.0 的急性层）在三条指纹序列上的整份指纹等于
/// `EngineVersionFingerprintTests` 钉住的 2.11.0 常量；快照与校准结果的 JSON 不多出任何新键。
/// 变异验证（计划 Task 10 第 1 条）：把 `.legacy` 的刻度误设为 Qn，这里与指纹测试一起翻红。
@Suite("AcuteTuning：现行急性层逐位不变（阶段 7 Task 10）")
struct AcuteTuningParityTests {

    private let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_918
    private let simulations = 500

    /// `EngineVersionFingerprintTests` 的三个整序列常量（2.10.0 起）。
    private static let calm: UInt64 = 13_340_903_636_682_895_095
    private static let illness: UInt64 = 6_882_573_618_201_695_775
    private static let mixed: UInt64 = 3_426_165_825_820_578_265

    private func illnessRows() -> [FeatureRow] {
        var rows = makeSyntheticRows(days: 80, seed: 47)
        for day in 70...72 {
            rows = SyntheticRows.injectingIllnessNight(rows, at: day)
        }
        return rows.editing(70) { $0.labels = [.weekend] }
    }

    private func mixedRows() -> [FeatureRow] {
        var rows = makeSyntheticRows(days: 120, seed: 11)
        rows = SyntheticRows.injectingDrinkingNight(rows, at: 30)
        for day in 80...81 {
            rows = SyntheticRows.injectingIllnessNight(rows, at: day)
        }
        return SyntheticRows.replacingWithMissing(rows, at: 100..<103)
    }

    @Test("AcuteTuning.legacy / .production：V₀ 在三条序列上的输出与快照逐位相同（指纹等于 2.11.0 常量）")
    func legacyMatchesTwoPointEleven() throws {
        #expect(AcuteTuning.production == AcuteTuning.legacy)
        let cases: [([FeatureRow], UInt64)] = [
            (makeSyntheticRows(days: 120, seed: 7), Self.calm), (illnessRows(), Self.illness), (mixedRows(), Self.mixed),
        ]
        for (rows, expected) in cases {
            for tuning in [AcuteTuning.legacy, .production] {
                let result = EngineRunner.replay(
                    rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations, tuning: tuning
                )
                #expect(try EngineFingerprint.of(result) == expected)
            }
        }
    }

    @Test("AcuteTuning.production：快照 JSON 没有 Task 10 的新键（待补残差、急性激活、门记忆、σ、自助法）")
    func productionSnapshotHasNoNewKeys() throws {
        let result = EngineRunner.replay(rows: mixedRows(), profile: profile, seed: seed, calibrationSimulations: simulations)
        let json = try #require(String(data: JSONEncoder().encode(result.snapshot), encoding: .utf8))
        for key in ["pendingR1Residual", "acuteActivity", "gateMemory", "marginalSD", "bootstrapResidualCount"] {
            #expect(!json.contains(key), "\(key)")
        }
        #expect(result.snapshot.calibration != nil)
    }

    @Test("RobustBaseline：`scale: .mad15` 与不带刻度参数的调用逐位相同（全部天、女性档案含分层与皮温下限）")
    func mad15ScaleIsTheOldPath() {
        let rows = mixedRows()
        let female = BaselineOptions.forProfile(
            UserProfile(sex: .female, ageYears: 30, isRegularlyTrained: false, menstrualCycleLengthDays: 28)
        )
        for options in [BaselineOptions.standard, female] {
            for t in rows.indices {
                #expect(
                    RobustBaseline.assess(rows: rows, at: t, options: options, scale: .mad15)
                        == RobustBaseline.assess(rows: rows, at: t, options: options)
                )
            }
        }
    }
}
