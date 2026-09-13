import Foundation
import Testing
@testable import VitalsCore

@Suite("生理日边界")
struct DayBoundaryTests {

    /// 构造一个从 t0 开始、时长 h 小时的周期。
    private func cycle(_ id: String, startHour: Double, endHour: Double?,
                       offset: TimeInterval = 0) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID(id),
            start: Date(timeIntervalSince1970: startHour * 3600),
            end: endHour.map { Date(timeIntervalSince1970: $0 * 3600) },
            timezoneOffset: offset, strain: 10,
            scoreState: .scored, updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    private func sleep(_ id: String, startHour: Double, endHour: Double,
                       isNap: Bool = false) -> SleepRecord {
        SleepRecord(
            sleepID: SleepID(id),
            start: Date(timeIntervalSince1970: startHour * 3600),
            end: Date(timeIntervalSince1970: endHour * 3600),
            timezoneOffset: 0, isNap: isNap, scoreState: .scored,
            totalSleepTime: (endHour - startHour) * 3600 * 0.9,
            remTime: 3600, slowWaveTime: 3600, awakeTime: 600,
            respiratoryRate: 14, sleepNeeded: 28800,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    @Test("行为窗口从周期开始到下一次主睡眠入睡")
    func windowEndsAtNextMainSleepOnset() throws {
        // 周期 8:00 开始，当晚 23:00 上床
        let c = cycle("1", startHour: 8, endHour: 31)
        let sleeps = [sleep("s1", startHour: 23, endHour: 31)]
        let window = try #require(DayBoundary.behaviorWindow(for: c, sleeps: sleeps))
        #expect(window.lowerBound == Date(timeIntervalSince1970: 8 * 3600))
        #expect(window.upperBound == Date(timeIntervalSince1970: 23 * 3600))
    }

    @Test("小睡不结束行为窗口")
    func napDoesNotCloseWindow() throws {
        let c = cycle("1", startHour: 8, endHour: 31)
        let sleeps = [
            sleep("nap", startHour: 14, endHour: 14.5, isNap: true),
            sleep("s1", startHour: 23, endHour: 31),
        ]
        let window = try #require(DayBoundary.behaviorWindow(for: c, sleeps: sleeps))
        #expect(window.upperBound == Date(timeIntervalSince1970: 23 * 3600))
    }

    @Test("当前周期尚无主睡眠时不构成窗口")
    func openCycleYieldsNoWindow() throws {
        let c = cycle("1", startHour: 8, endHour: nil)
        let window = DayBoundary.behaviorWindow(for: c, sleeps: [])
        #expect(window == nil)
    }

    @Test("主睡眠早于周期开始时不构成窗口")
    func sleepBeforeCycleStartIsIgnored() throws {
        let c = cycle("2", startHour: 8, endHour: 31)
        // 这条睡眠属于上一个周期
        let sleeps = [sleep("prev", startHour: 0, endHour: 8)]
        #expect(DayBoundary.behaviorWindow(for: c, sleeps: sleeps) == nil)
    }

    @Test("组装时把 recovery 按 cycleID 挂到对应的日")
    func assembleAttachesRecovery() throws {
        let c1 = cycle("1", startHour: 8, endHour: 31)
        let c2 = cycle("2", startHour: 31, endHour: 55)
        let s1 = sleep("s1", startHour: 23, endHour: 31)
        let s2 = sleep("s2", startHour: 47, endHour: 55)
        let r1 = RecoveryRecord(
            cycleID: CycleID("1"), sleepID: SleepID("s1"),
            scoreState: .scored, userCalibrating: false,
            restingHeartRate: 52, hrvRMSSD: 61, spo2Percentage: 96,
            skinTempCelsius: 33.1, updatedAt: Date(timeIntervalSince1970: 0)
        )
        let days = DayBoundary.assemble(cycles: [c1, c2], sleeps: [s1, s2], recoveries: [r1])
        #expect(days.count == 2)
        #expect(days[0].cycleID == CycleID("1"))
        #expect(days[0].morningRecovery?.hrvRMSSD == 61)
        #expect(days[1].morningRecovery == nil)
    }

    @Test("时区偏移随周期携带，跨时区日归属不变")
    func timezoneOffsetTravelsWithCycle() throws {
        // 东八区飞到零时区：周期的 offset 从 +8h 变成 0
        let c1 = cycle("1", startHour: 8, endHour: 31, offset: 8 * 3600)
        let c2 = cycle("2", startHour: 31, endHour: 55, offset: 0)
        let s1 = sleep("s1", startHour: 23, endHour: 31)
        let s2 = sleep("s2", startHour: 47, endHour: 55)
        let days = DayBoundary.assemble(cycles: [c1, c2], sleeps: [s1, s2], recoveries: [])
        #expect(days[0].timezoneOffset == 8 * 3600)
        #expect(days[1].timezoneOffset == 0)
    }

    @Test("组装结果按周期开始时间升序")
    func assembleIsSorted() throws {
        let c1 = cycle("1", startHour: 8, endHour: 31)
        let c2 = cycle("2", startHour: 31, endHour: 55)
        let s1 = sleep("s1", startHour: 23, endHour: 31)
        let s2 = sleep("s2", startHour: 47, endHour: 55)
        // 故意逆序传入
        let days = DayBoundary.assemble(cycles: [c2, c1], sleeps: [s2, s1], recoveries: [])
        #expect(days.map(\.cycleID) == [CycleID("1"), CycleID("2")])
    }

    @Test("同一周期的重复 recovery 保留较新的一条")
    func assembleKeepsNewerRecovery() throws {
        let c1 = cycle("1", startHour: 8, endHour: 31)
        let s1 = sleep("s1", startHour: 23, endHour: 31)
        // 创建两条同一 cycleID 的 recovery，updatedAt 一旧一新，hrvRMSSD 可区分
        let rOld = RecoveryRecord(
            cycleID: CycleID("1"), sleepID: SleepID("s1"),
            scoreState: .scored, userCalibrating: false,
            restingHeartRate: 52, hrvRMSSD: 50, spo2Percentage: 96,
            skinTempCelsius: 33.1, updatedAt: Date(timeIntervalSince1970: 0)
        )
        let rNew = RecoveryRecord(
            cycleID: CycleID("1"), sleepID: SleepID("s1"),
            scoreState: .scored, userCalibrating: false,
            restingHeartRate: 52, hrvRMSSD: 65, spo2Percentage: 96,
            skinTempCelsius: 33.1, updatedAt: Date(timeIntervalSince1970: 100)
        )
        // 测试 1：旧在前、新在后
        let days1 = DayBoundary.assemble(cycles: [c1], sleeps: [s1], recoveries: [rOld, rNew])
        #expect(days1.count == 1)
        #expect(days1[0].morningRecovery?.hrvRMSSD == 65)

        // 测试 2：新在前、旧在后，结果必须相同
        let days2 = DayBoundary.assemble(cycles: [c1], sleeps: [s1], recoveries: [rNew, rOld])
        #expect(days2.count == 1)
        #expect(days2[0].morningRecovery?.hrvRMSSD == 65)
    }
}
