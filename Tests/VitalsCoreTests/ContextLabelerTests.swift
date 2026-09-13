import Foundation
import Testing
@testable import VitalsCore

@Suite("被动上下文标签")
struct ContextLabelerTests {

    private var utc: Calendar {
        var c = Calendar(identifier: .gregorian)
        // swiftlint:disable:next force_unwrapping — TimeZone(identifier: "UTC") 是编译期常量
        c.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return c
    }

    private func cycle(id: String, startEpoch: TimeInterval, offset: TimeInterval,
                       strain: Double?) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID(id), start: Date(timeIntervalSince1970: startEpoch),
            end: nil, timezoneOffset: offset, strain: strain,
            scoreState: .scored, updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    private func sleep(startEpoch: TimeInterval) -> SleepRecord {
        SleepRecord(
            sleepID: SleepID("s"), start: Date(timeIntervalSince1970: startEpoch),
            end: Date(timeIntervalSince1970: startEpoch + 28800), timezoneOffset: 0,
            isNap: false, scoreState: .scored, totalSleepTime: 27000,
            remTime: 5400, slowWaveTime: 4800, awakeTime: 1800,
            respiratoryRate: 14, sleepNeeded: 28800,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    @Test("东向跨 3 时区标 TRAVEL，持续 3 天")
    func eastwardTravel() {
        // 规格 5.2：东向每时区 1 天
        #expect(ContextLabeler.travelDurationDays(offsetChangeSeconds: 3 * 3600) == 3.0)
    }

    @Test("西向跨 6 时区持续 3 天")
    func westwardTravel() {
        // 规格 5.2：西向每时区 0.5 天
        #expect(ContextLabeler.travelDurationDays(offsetChangeSeconds: -6 * 3600) == 3.0)
    }

    @Test("跨 10 时区也封顶在 7 天")
    func travelCappedAtSevenDays() {
        #expect(ContextLabeler.travelDurationDays(offsetChangeSeconds: 10 * 3600) == 7.0)
    }

    @Test("时区变化不足 2 小时不算旅行")
    func smallOffsetChangeIsNotTravel() {
        // 夏令时切换是 1 小时，不应触发
        #expect(ContextLabeler.travelDurationDays(offsetChangeSeconds: 3600) == 0)
    }

    @Test("时区偏移变化 ≥2 小时时打 TRAVEL")
    func travelLabelFromOffsetChange() {
        let prev = cycle(id: "1", startEpoch: 0, offset: 8 * 3600, strain: 10)
        let cur = cycle(id: "2", startEpoch: 86400, offset: 0, strain: 10)
        let labels = ContextLabeler.labels(LabelInputs(
            cycle: cur, previousCycle: prev, mainSleep: nil,
            strainPercentile90: 16, medianSleepOnsetSecondsOfDay: nil,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(labels.contains(.travel))
    }

    @Test("旅行余日未耗尽时继续带 TRAVEL")
    func travelCarryover() {
        let cur = cycle(id: "3", startEpoch: 172800, offset: 0, strain: 10)
        let labels = ContextLabeler.labels(LabelInputs(
            cycle: cur, previousCycle: nil, mainSleep: nil,
            strainPercentile90: 16, medianSleepOnsetSecondsOfDay: nil,
            activeTravelDaysRemaining: 1.5, calendar: utc
        ))
        #expect(labels.contains(.travel))
    }

    @Test("前一日 Strain 达到个人 90 分位时打 TRAINING")
    func trainingLabel() {
        let prev = cycle(id: "1", startEpoch: 0, offset: 0, strain: 17.2)
        let cur = cycle(id: "2", startEpoch: 86400, offset: 0, strain: 8)
        let labels = ContextLabeler.labels(LabelInputs(
            cycle: cur, previousCycle: prev, mainSleep: nil,
            strainPercentile90: 16.0, medianSleepOnsetSecondsOfDay: nil,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(labels.contains(.training))
    }

    @Test("前一日 Strain 低于 90 分位不打 TRAINING")
    func noTrainingLabelBelowThreshold() {
        let prev = cycle(id: "1", startEpoch: 0, offset: 0, strain: 12.0)
        let cur = cycle(id: "2", startEpoch: 86400, offset: 0, strain: 8)
        let labels = ContextLabeler.labels(LabelInputs(
            cycle: cur, previousCycle: prev, mainSleep: nil,
            strainPercentile90: 16.0, medianSleepOnsetSecondsOfDay: nil,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(!labels.contains(.training))
    }

    @Test("入睡晚于 28 日中位数 60 分钟时打 LATE")
    func lateLabel() {
        // 中位入睡 23:00 = 82800 秒；本夜 00:30 次日 = 1800 秒（跨午夜）
        let onset = Date(timeIntervalSince1970: 86400 + 1800)
        let labels = ContextLabeler.labels(LabelInputs(
            cycle: cycle(id: "2", startEpoch: 86400, offset: 0, strain: 8),
            previousCycle: nil, mainSleep: sleep(startEpoch: onset.timeIntervalSince1970),
            strainPercentile90: 16, medianSleepOnsetSecondsOfDay: 82800,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(labels.contains(.late))
    }

    @Test("入睡只晚 20 分钟不打 LATE")
    func notLateWithinTolerance() {
        let onset = Date(timeIntervalSince1970: 82800 + 1200)
        let labels = ContextLabeler.labels(LabelInputs(
            cycle: cycle(id: "2", startEpoch: 0, offset: 0, strain: 8),
            previousCycle: nil, mainSleep: sleep(startEpoch: onset.timeIntervalSince1970),
            strainPercentile90: 16, medianSleepOnsetSecondsOfDay: 82800,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(!labels.contains(.late))
    }

    @Test("周五与周六夜打 WEEKEND")
    func weekendLabel() {
        // 1970-01-02 是周五
        let friday = cycle(id: "f", startEpoch: 86400 + 8 * 3600, offset: 0, strain: 8)
        let fridayLabels = ContextLabeler.labels(LabelInputs(
            cycle: friday, previousCycle: nil, mainSleep: nil,
            strainPercentile90: 16, medianSleepOnsetSecondsOfDay: nil,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(fridayLabels.contains(.weekend))

        // 1970-01-05 是周一
        let monday = cycle(id: "m", startEpoch: 4 * 86400 + 8 * 3600, offset: 0, strain: 8)
        let mondayLabels = ContextLabeler.labels(LabelInputs(
            cycle: monday, previousCycle: nil, mainSleep: nil,
            strainPercentile90: 16, medianSleepOnsetSecondsOfDay: nil,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(!mondayLabels.contains(.weekend))
    }

    @Test("中位入睡在午夜后、当晚更早入睡时不打 LATE")
    func notLateWhenEarlyBeforeMidnightMedian() {
        // 环形折返的第二行触发条件：中位入睡在凌晨，当晚提早入睡（前一晚深夜）
        // 中位入睡 01:00 = 3600 秒；当晚 23:00 = 82800 秒
        // 原始差值 79200 > 43200，需要 delta -= 86400 → -7200 秒（即提早 2 小时）
        let onset = Date(timeIntervalSince1970: 82800)
        let labels = ContextLabeler.labels(LabelInputs(
            cycle: cycle(id: "2", startEpoch: 86400 + 8 * 3600, offset: 0, strain: 8),
            previousCycle: nil, mainSleep: sleep(startEpoch: onset.timeIntervalSince1970),
            strainPercentile90: 16, medianSleepOnsetSecondsOfDay: 3600,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(!labels.contains(.late))
    }

    @Test("标签可以叠加")
    func labelsCompose() {
        let prev = cycle(id: "1", startEpoch: 0, offset: 8 * 3600, strain: 18)
        let friday = cycle(id: "2", startEpoch: 86400 + 8 * 3600, offset: 0, strain: 8)
        let labels = ContextLabeler.labels(LabelInputs(
            cycle: friday, previousCycle: prev, mainSleep: nil,
            strainPercentile90: 16, medianSleepOnsetSecondsOfDay: nil,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(labels.isSuperset(of: [.travel, .training, .weekend]))
    }
}
