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

    @Test("前两日 Strain 达到 90 分位时也打 TRAINING（规格 5.2：当夜与次夜）")
    func trainingLabelFromTwoCyclesAgo() {
        let prev = cycle(id: "1", startEpoch: 0, offset: 0, strain: 8)
        let cur = cycle(id: "2", startEpoch: 86400, offset: 0, strain: nil)
        let labels = ContextLabeler.labels(LabelInputs(
            cycle: cur, previousCycle: prev, mainSleep: nil,
            strainPercentile90: 16, strainTwoCyclesAgo: 18,
            medianSleepOnsetSecondsOfDay: nil, activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(labels.contains(.training))
    }

    @Test("没有紧挨着的上一周期时，仅凭前两日 Strain 也能打 TRAINING")
    func trainingLabelWithoutPreviousCycle() {
        let cur = cycle(id: "2", startEpoch: 86400, offset: 0, strain: nil)
        let labels = ContextLabeler.labels(LabelInputs(
            cycle: cur, previousCycle: nil, mainSleep: nil,
            strainPercentile90: 16, strainTwoCyclesAgo: 16,
            medianSleepOnsetSecondsOfDay: nil, activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(labels.contains(.training))
    }

    @Test("前一日与前两日都低于 90 分位时不打 TRAINING")
    func noTrainingWhenBothNightsBelowThreshold() {
        let prev = cycle(id: "1", startEpoch: 0, offset: 0, strain: 15.9)
        let cur = cycle(id: "2", startEpoch: 86400, offset: 0, strain: nil)
        let labels = ContextLabeler.labels(LabelInputs(
            cycle: cur, previousCycle: prev, mainSleep: nil,
            strainPercentile90: 16, strainTwoCyclesAgo: 15.9,
            medianSleepOnsetSecondsOfDay: nil, activeTravelDaysRemaining: 0, calendar: utc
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

    /// LATE 读的是注入日历时区下的时钟时间。第二波 D 组把三次 `calendar.component` 换成
    /// `Calendar.localSecondsOfDay`（偏移取日历时区在入睡那一刻的值）；这里对拍旧的三分量换算，
    /// 在「恰好晚 60 分钟」与「差 1 秒」两个中位数上各判一次，时钟时间差 1 秒就会有一侧翻转。
    static let lateCalendars: [String] = [
        "fixed:28800", "fixed:-18000", "fixed:20700", "fixed:3600.5",
        "America/New_York", "Australia/Lord_Howe", "Asia/Kolkata", "Europe/London",
    ]

    @Test("LATE 的时钟时间与日历三分量换算逐秒一致：固定偏移、命名时区（含夏令时与半小时夏令时）、亚秒、1970 前", arguments: lateCalendars)
    func lateMatchesCalendarComponents(calendarSpec: String) throws {
        var calendar = Calendar(identifier: .gregorian)
        if calendarSpec.hasPrefix("fixed:") {
            let offset = try #require(TimeInterval(calendarSpec.dropFirst("fixed:".count)))
            calendar = Calendar.deterministic(offset: offset)
        } else {
            calendar.timeZone = try #require(TimeZone(identifier: calendarSpec))
        }
        // 2026 年里每 3 天 7 小时 13 分 17.25 秒取一个点（覆盖夏令时进出），加上夏令时切换两侧、亚秒与 1970 前的点。
        var instants: [TimeInterval] = Array(stride(from: 1_767_225_600.0, to: 1_798_761_600, by: 285_197.25))
        instants += [
            1_772_953_199, 1_772_953_200, 1_772_953_199.75,   // 2026-03-08 06:59:59–07:00 UTC（纽约进夏令时）
            1_793_512_799, 1_793_512_800,                      // 2026-11-01 05:59:59–06:00 UTC（纽约出夏令时）
            1_775_314_799, 1_775_314_800,                      // 2026-04-04 14:59:59–15:00 UTC（豪勋爵岛出夏令时，半小时）
            -0.5, -86_400.25, -1_000_000_000.75,
        ]
        for instant in instants {
            let onset = Date(timeIntervalSince1970: instant)
            let reference = TimeInterval(
                calendar.component(.hour, from: onset) * 3600
                    + calendar.component(.minute, from: onset) * 60
                    + calendar.component(.second, from: onset)
            )
            for (lag, expectLate) in [(ContextLabeler.lateOnsetThreshold, true), (ContextLabeler.lateOnsetThreshold - 1, false)] {
                var median = (reference - lag).truncatingRemainder(dividingBy: 86_400)
                if median < 0 { median += 86_400 }
                let labels = ContextLabeler.labels(LabelInputs(
                    cycle: cycle(id: "c", startEpoch: instant, offset: 0, strain: nil),
                    previousCycle: nil, mainSleep: sleep(startEpoch: instant),
                    strainPercentile90: nil, medianSleepOnsetSecondsOfDay: median,
                    activeTravelDaysRemaining: 0, calendar: calendar
                ))
                #expect(labels.contains(.late) == expectLate, "\(calendarSpec) instant \(instant) lag \(lag)")
            }
        }
    }

    @Test("周五与周六夜打 WEEKEND")
    func weekendLabel() {
        // cycle.start 是入睡时刻(WHOOP 模型)；22:00 是正常的睡前时刻，减 12 小时锚点仍落在同一天，
        // 1970-01-02(周五) 22:00 UTC
        let friday = cycle(id: "f", startEpoch: 86400 + 22 * 3600, offset: 0, strain: 8)
        let fridayLabels = ContextLabeler.labels(LabelInputs(
            cycle: friday, previousCycle: nil, mainSleep: nil,
            strainPercentile90: 16, medianSleepOnsetSecondsOfDay: nil,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(fridayLabels.contains(.weekend))

        // 1970-01-05(周一) 22:00 UTC
        let monday = cycle(id: "m", startEpoch: 4 * 86400 + 22 * 3600, offset: 0, strain: 8)
        let mondayLabels = ContextLabeler.labels(LabelInputs(
            cycle: monday, previousCycle: nil, mainSleep: nil,
            strainPercentile90: 16, medianSleepOnsetSecondsOfDay: nil,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(!mondayLabels.contains(.weekend))
    }

    @Test("跨午夜(R-1-13):周六 00:30 入睡仍算周五夜、打 WEEKEND；周五 00:30 入睡算周四夜、不打")
    func weekendAnchorCrossesMidnight() {
        // 1970-01-03 00:30 UTC——日历日是周六，但按锚点(onset − 12h)算作"周五夜"，仍应打 WEEKEND
        // （规则本就以 weekday ∈ {周五, 周六} 判定，锚点落在周五同样命中）
        let saturdayEarlyMorning = cycle(id: "sat-am", startEpoch: 2 * 86400 + 1800, offset: 0, strain: 8)
        let labels1 = ContextLabeler.labels(LabelInputs(
            cycle: saturdayEarlyMorning, previousCycle: nil, mainSleep: nil,
            strainPercentile90: 16, medianSleepOnsetSecondsOfDay: nil,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(labels1.contains(.weekend))

        // 1970-01-02 00:30 UTC——日历日是周五，但锚点算作"周四夜"，不应打 WEEKEND
        // （旧实现直接取 cycle.start 的当地日会误判成周五、错误地打上 WEEKEND）
        let fridayEarlyMorning = cycle(id: "fri-am", startEpoch: 86400 + 1800, offset: 0, strain: 8)
        let labels2 = ContextLabeler.labels(LabelInputs(
            cycle: fridayEarlyMorning, previousCycle: nil, mainSleep: nil,
            strainPercentile90: 16, medianSleepOnsetSecondsOfDay: nil,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(!labels2.contains(.weekend))
    }

    @Test("阶段 4 Task 3：给了 nextDayIsRestDay 就只看它（次日休息 ⇔ WEEKEND）；nil 时仍是周五、周六夜")
    func weekendFollowsNextDayIsRestDay() {
        // 1970-01-05（周一）22:00 UTC：次日是假日 → 打；1970-01-02（周五）22:00：次日调休上班 → 不打。
        let monday = cycle(id: "m", startEpoch: 4 * 86400 + 22 * 3600, offset: 0, strain: 8)
        let friday = cycle(id: "f", startEpoch: 86400 + 22 * 3600, offset: 0, strain: 8)
        func weekend(_ cycle: CycleRecord, _ nextDayIsRestDay: Bool?) -> Bool {
            ContextLabeler.labels(LabelInputs(
                cycle: cycle, previousCycle: nil, mainSleep: nil,
                strainPercentile90: 16, medianSleepOnsetSecondsOfDay: nil,
                activeTravelDaysRemaining: 0, calendar: utc, nextDayIsRestDay: nextDayIsRestDay
            )).contains(.weekend)
        }
        #expect(weekend(monday, true))
        #expect(!weekend(friday, false))
        #expect(!weekend(monday, nil))
        #expect(weekend(friday, nil))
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
        // 22:00 是正常睡前时刻，减 12 小时锚点仍落在周五这一天
        let friday = cycle(id: "2", startEpoch: 86400 + 22 * 3600, offset: 0, strain: 8)
        let labels = ContextLabeler.labels(LabelInputs(
            cycle: friday, previousCycle: prev, mainSleep: nil,
            strainPercentile90: 16, medianSleepOnsetSecondsOfDay: nil,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(labels.isSuperset(of: [.travel, .training, .weekend]))
    }

    @Test("LUTEAL（阶段 3 Task 2）：原始值 LUTEAL、不退出水平更新、不暂停动作触发计数；ContextLabeler 不打它（由 Ingestion 的序列器按锚点打）")
    func lutealIsAPassiveDetectorLabel() {
        #expect(ContextLabel.luteal.rawValue == "LUTEAL")
        #expect(ContextLabel(rawValue: "LUTEAL") == .luteal)
        #expect(ContextLabel.luteal.suppressesLevelUpdate == false)
        #expect(ContextLabel.luteal.pausesActionTriggerCounting == false)
        #expect(ContextLabel.allCases.count == 10, "阶段 7 Task 15 加了 ALTITUDE、CLOCK_SHIFT、FEELING_UNWELL")
        let prev = cycle(id: "1", startEpoch: 0, offset: 8 * 3600, strain: 18)
        let friday = cycle(id: "2", startEpoch: 86400 + 22 * 3600, offset: 0, strain: 8)
        let labels = ContextLabeler.labels(LabelInputs(
            cycle: friday, previousCycle: prev, mainSleep: nil,
            strainPercentile90: 16, medianSleepOnsetSecondsOfDay: nil,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(!labels.contains(.luteal))
    }
}
