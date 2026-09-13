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

    @Test("校准期的 recovery 可用但需降权")
    func calibratingRecoveryIsUsableButDownweighted() {
        let r = RecoveryRecord(
            cycleID: CycleID("1"), sleepID: SleepID("s"),
            scoreState: .scored, userCalibrating: true,
            restingHeartRate: 52, hrvRMSSD: 61,
            spo2Percentage: 96, skinTempCelsius: 33.2,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        // 规格 5.7：校准期仍入滤波，但观测噪声方差 ×4
        #expect(r.isUsableForModelling)
        #expect(r.observationNoiseMultiplier == 4.0)
    }

    @Test("正常 recovery 不降权")
    func scoredRecoveryFullWeight() {
        let r = RecoveryRecord(
            cycleID: CycleID("1"), sleepID: SleepID("s"),
            scoreState: .scored, userCalibrating: false,
            restingHeartRate: 52, hrvRMSSD: 61,
            spo2Percentage: 96, skinTempCelsius: 33.2,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        #expect(r.observationNoiseMultiplier == 1.0)
    }

    @Test("小睡不计入 TST 统计")
    func napIsFlagged() {
        let nap = SleepRecord(
            sleepID: SleepID("n"), start: Date(timeIntervalSince1970: 3600),
            end: Date(timeIntervalSince1970: 5400), timezoneOffset: 0,
            isNap: true, scoreState: .scored,
            totalSleepTime: 1500, remTime: 0, slowWaveTime: 300,
            awakeTime: 300, respiratoryRate: 14.2, sleepNeeded: nil,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        #expect(!nap.countsTowardNightlyTotal)
    }

    @Test("主睡眠计入 TST 统计")
    func mainSleepCounts() {
        let main = SleepRecord(
            sleepID: SleepID("m"), start: Date(timeIntervalSince1970: 0),
            end: Date(timeIntervalSince1970: 28800), timezoneOffset: 0,
            isNap: false, scoreState: .scored,
            totalSleepTime: 27000, remTime: 5400, slowWaveTime: 4800,
            awakeTime: 1800, respiratoryRate: 14.2, sleepNeeded: 28000,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        #expect(main.countsTowardNightlyTotal)
    }

    @Test("慢波睡眠短于 30 分钟时 HRV 观测噪声放大")
    func shortSlowWaveInflatesHRVNoise() {
        // 规格 5.6：WHOOP HRV 向最后一段慢波睡眠加权，SWS 极短时算法退化
        let short = SleepRecord(
            sleepID: SleepID("m"), start: Date(timeIntervalSince1970: 0),
            end: Date(timeIntervalSince1970: 28800), timezoneOffset: 0,
            isNap: false, scoreState: .scored,
            totalSleepTime: 27000, remTime: 5400, slowWaveTime: 1500,
            awakeTime: 1800, respiratoryRate: 14.2, sleepNeeded: 28000,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        #expect(short.hrvNoiseMultiplier == 4.0)

        let normal = SleepRecord(
            sleepID: SleepID("m"), start: Date(timeIntervalSince1970: 0),
            end: Date(timeIntervalSince1970: 28800), timezoneOffset: 0,
            isNap: false, scoreState: .scored,
            totalSleepTime: 27000, remTime: 5400, slowWaveTime: 4800,
            awakeTime: 1800, respiratoryRate: 14.2, sleepNeeded: 28000,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        #expect(normal.hrvNoiseMultiplier == 1.0)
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
