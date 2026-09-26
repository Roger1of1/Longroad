import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// T11 第四轮的阈值倍数（裁定 R-P7-C12，`AcuteTuning.thresholdScale`）。
@Suite("AcuteTuning.thresholdScale：确认层阈值倍数（T11 第四轮）")
struct AcuteThresholdScaleTests {

    private let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)

    private func rows() -> [FeatureRow] {
        var rows = makeSyntheticRows(days: 150, seed: 47)
        for day in 120...123 {
            rows = SyntheticRows.injectingIllnessNight(rows, at: day)
        }
        return rows
    }

    @Test("m = 1 与不带倍数逐位相同；m = 1.25 时每次校准后写进确认层的 h = 1.25 × 校准结果（结果本身不乘）")
    func scaleMultipliesCalibratedThreshold() throws {
        #expect(AcuteTuning(thresholdScale: 1) == .legacy)
        let legacy = EngineRunner.replay(rows: rows(), profile: profile, seed: 3, calibrationSimulations: 300, tuning: .legacy)
        let unit = EngineRunner.replay(
            rows: rows(), profile: profile, seed: 3, calibrationSimulations: 300, tuning: AcuteTuning(thresholdScale: 1)
        )
        #expect(unit.outputs == legacy.outputs)
        #expect(unit.snapshot == legacy.snapshot)
        let scaled = EngineRunner.replay(
            rows: rows(), profile: profile, seed: 3, calibrationSimulations: 300, tuning: AcuteTuning(thresholdScale: 1.25)
        )
        let calibration = try #require(scaled.snapshot.calibration)
        #expect(calibration == legacy.snapshot.calibration)
        #expect(scaled.snapshot.cusum.threshold == 1.25 * calibration.threshold)
        #expect(scaled.outputs.filter(\.cusumIsRed).count <= legacy.outputs.filter(\.cusumIsRed).count)
        #expect(AcuteTuning(thresholdScale: 1.25).changesFromLegacy == 1)
        #expect(EngineParameters.AcuteScale.thresholdScaleCandidates == [1.00, 1.05, 1.10, 1.15, 1.20, 1.25])
    }
}
