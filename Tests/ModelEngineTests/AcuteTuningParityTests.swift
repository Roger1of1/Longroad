import Foundation
import Testing
import TestSupport
import VitalsCore
@testable import ModelEngine

/// `AcuteTuning`（阶段 7 Task 10、11）与上一版的关系：
/// - `.legacy`（A3 之前的急性层）在当前源码上与上一版引擎逐位相同——三条指纹序列的整份指纹等于上一版钉住的常量。这是 2.15.0（T11）
///   「只改了急性层的设置」的证据：同一份源码换回 `.legacy`，就是上一版。上一版 = 2.14.0（车道 I T33a），它对这里的 WHOOP 档案逐位不变，
///   所以常量与 2.13.0 钉住的相同。
/// - `.production` 是 T11 第四轮采纳的 `.a3Adopted`（回放第 20.4 节的 4-01）；它的快照不写 Task 10 的任何可选键。
/// 变异验证（计划 Task 11）：生产的呼吸率下限改为 0 → 实验室的「生产 = 采纳变体」对拍与这里的组合断言翻红。
@Suite("AcuteTuning：A3 之前的急性层逐位不变、生产 = 采纳组合（阶段 7 Task 10、11）")
struct AcuteTuningParityTests {

    private let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_918
    private let simulations = 500

    /// 上一版引擎在三条序列上的整份指纹（`EngineVersionFingerprintTests` 在上一版源码上钉住的常量）。
    /// TS-4 (1 November 2026): the macOS values stay the authority; the glibc values beside them (`PlatformFingerprint`) were
    /// computed on Linux from the ModelEngine 2.19.0 source and only guard the Linux check.
    private static let calm: UInt64 = PlatformFingerprint.expected(macOS: 13_340_903_636_682_895_095, linux: 5_846_473_179_958_192_448)
    private static let illness: UInt64 = PlatformFingerprint.expected(macOS: 6_882_573_618_201_695_775, linux: 10_795_905_651_672_761_639)
    // 2.12.0 起（T14 的边缘化；T16 未动）；2.11.0 是 3_426_165_825_820_578_265
    private static let mixed: UInt64 = PlatformFingerprint.expected(macOS: 8_454_866_643_008_992_265, linux: 281_753_137_384_950_174)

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

    @Test("AcuteTuning.legacy：当前源码上三条序列的输出与快照与上一版逐位相同（指纹等于上一版的常量）")
    func legacyMatchesPreviousVersion() throws {
        let cases: [([FeatureRow], UInt64)] = [
            (makeSyntheticRows(days: 120, seed: 7), Self.calm), (illnessRows(), Self.illness), (mixedRows(), Self.mixed),
        ]
        for (rows, expected) in cases {
            let result = EngineRunner.replay(
                rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations, tuning: .legacy
            )
            let value = try EngineFingerprint.of(result)
            #expect(value == expected)
        }
    }

    @Test("AcuteTuning.production = .a3Adopted：MAD 刻度、RR 下限 0.3、男皮温 0.2、ln rMSSD 0.05、z 基 R1（−1.5），其余现行")
    func productionIsAdoptedCell() {
        let production = AcuteTuning.production
        #expect(production == .a3Adopted)
        #expect(production != .legacy)
        #expect(production.scale == .mad15)
        #expect(production.floors == AcuteTuning.Floors(respiratoryRate: 0.3, skinTempMale: 0.2, lnRMSSD: 0.05))
        #expect(production.phi == .splicedYuleWalkerZeroFallback)
        #expect(production.calibration == .unitVarianceAR1)
        #expect(!production.feedUnconfirmedR1)
        #expect(production.sleepWorsened == .zBased(threshold: -1.5))
        #expect(production.gate == .current)
        #expect(production.thresholdScale == 1)
        #expect(production.changesFromLegacy == 4)
    }

    @Test("生产快照 JSON 没有 Task 10 的可选键（待补残差、急性激活、门记忆、σ、自助法）：快照布局与上一版相同")
    func productionSnapshotHasNoNewKeys() throws {
        let result = EngineRunner.replay(rows: mixedRows(), profile: profile, seed: seed, calibrationSimulations: simulations)
        let json = try #require(String(data: JSONEncoder().encode(result.snapshot), encoding: .utf8))
        for key in ["pendingR1Residual", "acuteActivity", "gateMemory", "marginalSD", "bootstrapResidualCount", "appleGateMemory"] {
            #expect(!json.contains(key), "\(key)")
        }
        #expect(result.snapshot.calibration != nil)
    }

    @Test("平静序列：生产与 .legacy 的 DLM 输出（features、band）、标签、急性判定与确认层逐日相同，RHR z 相同；差别只在被下限托住的 RR / 皮温 / ln rMSSD z")
    func calmSequenceDiffersOnlyInFlooredZ() throws {
        let rows = makeSyntheticRows(days: 120, seed: 7)
        let production = EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations)
        let legacy = EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations, tuning: .legacy)
        var flooredDays = 0
        for (new, old) in zip(production.outputs, legacy.outputs) {
            #expect(new.features == old.features)
            #expect(new.band == old.band)
            #expect(new.labels == old.labels)
            #expect(new.acute == old.acute)
            #expect(new.cusumStatistic == old.cusumStatistic)
            #expect(new.cusumIsRed == old.cusumIsRed)
            #expect(new.baselineZ[.sleepRHR] == old.baselineZ[.sleepRHR])
            for channel in [AcuteChannel.respiratoryRate, .skinTemp, .lnRMSSD] {
                guard let z = new.baselineZ[channel], let zOld = old.baselineZ[channel] else { continue }
                #expect(abs(z) <= abs(zOld) + 1e-12)
                if z != zOld { flooredDays += 1 }
            }
        }
        #expect(flooredDays > 0)
        #expect(production.snapshot.calibration == legacy.snapshot.calibration)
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
