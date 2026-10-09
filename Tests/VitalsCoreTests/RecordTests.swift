import Foundation
import Testing
@testable import VitalsCore

@Suite("观测记录值类型")
struct RecordTests {

    @Test("PENDING 的 recovery 没有任何生理读数")
    func pendingRecoveryHasNoReadings() {
        let r = RecoveryRecord(
            cycleID: CycleID("1"), sleepID: SleepID("s"),
            scoreState: .pendingScore, userCalibrating: false,
            restingHeartRate: nil, hrvRMSSD: nil,
            spo2Percentage: nil, skinTempCelsius: nil,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        #expect(!r.isUsableForModelling)
    }

    @Test("校准期的 recovery 仍可入模")
    func calibratingRecoveryIsUsable() {
        let r = RecoveryRecord(
            cycleID: CycleID("1"), sleepID: SleepID("s"),
            scoreState: .scored, userCalibrating: true,
            restingHeartRate: 52, hrvRMSSD: 61,
            spo2Percentage: 96, skinTempCelsius: 33.2,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        // 规格 5.7：校准期仍入滤波（降权由引擎的 `FeatureRow` 噪声倍数管）
        #expect(r.isUsableForModelling)
        #expect(!r.isUsableForDetection)
    }

    @Test("当前周期的 end 为 nil")
    func openCycle() {
        let c = CycleRecord(
            cycleID: CycleID("1"), start: Date(timeIntervalSince1970: 0),
            end: nil, timezoneOffset: 28800, strain: nil,
            scoreState: .pendingScore, updatedAt: Date(timeIntervalSince1970: 0)
        )
        #expect(c.isOpen)
    }

    @Test("锻炼区间时长按 zone 索引访问")
    func zoneDurations() {
        let w = WorkoutRecord(
            workoutID: WorkoutID("w1"), start: Date(timeIntervalSince1970: 0),
            end: Date(timeIntervalSince1970: 3600), sport: "running",
            strain: 12.4, zoneDurations: [600, 900, 1200, 600, 240, 60],
            source: .whoop
        )
        #expect(w.duration(inZone: 2) == 1200)
        #expect(w.duration(inZone: 9) == 0)
        // 动作 D 的采纳判据：zone 1-2 占比 ≥70% 且 zone 4-5 <5 分钟
        #expect(abs(w.lowIntensityFraction - (900 + 1200) / 3600.0) < 0.0001)
        #expect(w.highIntensitySeconds == 300)
    }
}
