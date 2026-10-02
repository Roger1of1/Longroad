import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Insights

/// 阶段 7 Task 18：两个心肺通道的长期发现进周报 v2 时的指标、单位与方向（`DigestFinding.longTerm`）。
@Suite("心肺通道的周报发现（计划 Task 18）")
struct CardioDigestFindingTests {

    private func finding(_ key: FeatureKey, _ change: Double, improving: Bool) -> LongTermFinding {
        LongTermFinding(
            key: key, cumulativeChange: change, credibleInterval: min(change, 0)...max(change, 0), isImprovement: improving,
            exceedsMDC: true, exceedsMCID: true, evaluatedAtDay: 200
        )
    }

    @Test("步行心率升 6 bpm → 指标 walkingHeartRate、bpm、幅度 6、方向 higher；心率恢复降 5 → heartRateRecovery、bpm、lower")
    func mapsToMetrics() throws {
        let walking = try #require(DigestFinding.longTerm(finding(.walkingHeartRate, 6, improving: false)))
        #expect(walking.metric == .walkingHeartRate && walking.unit == .beatsPerMinute && walking.magnitude == 6 && walking.direction == .higher)
        let recovery = try #require(DigestFinding.longTerm(finding(.heartRateRecovery, -5, improving: false)))
        #expect(recovery.metric == .heartRateRecovery && recovery.unit == .beatsPerMinute && recovery.magnitude == 5 && recovery.direction == .lower)
    }
}
