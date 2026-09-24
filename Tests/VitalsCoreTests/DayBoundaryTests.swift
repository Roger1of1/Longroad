import Foundation
import Testing
@testable import VitalsCore

/// WHOOP 周期模型（规格 4.3，阶段 2 计划 R-1-1）：周期 N = [主睡眠 N 入睡, 主睡眠 N+1 入睡)，
/// recovery_N 由主睡眠 N 算出，白天 N = [主睡眠 N 起床, 周期 N 结束)。
///
/// 本文件的时间用「距 1970 的秒数」构造，`hours(23)` = 第一天 23:00，`hours(31)` = 次日 07:00。
@Suite("生理日边界")
struct DayBoundaryTests {

    private func hours(_ h: Double) -> TimeInterval { h * 3600 }
    private func minutes(_ m: Double) -> TimeInterval { m * 60 }
    private func date(_ seconds: TimeInterval) -> Date { Date(timeIntervalSince1970: seconds) }

    private func cycle(_ id: String, start: TimeInterval, end: TimeInterval?) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID(id),
            start: date(start),
            end: end.map(date),
            timezoneOffset: 0, strain: 10,
            scoreState: .scored, updatedAt: date(0)
        )
    }

    private func sleep(_ id: String, start: TimeInterval, end: TimeInterval,
                       isNap: Bool = false, scoreState: ScoreState = .scored) -> SleepRecord {
        SleepRecord(
            sleepID: SleepID(id),
            start: date(start),
            end: date(end),
            timezoneOffset: 0, isNap: isNap, scoreState: scoreState,
            totalSleepTime: (end - start) * 0.9,
            remTime: 3600, slowWaveTime: 3600, awakeTime: 600,
            respiratoryRate: 14, sleepNeeded: 28800,
            updatedAt: date(0)
        )
    }

    /// `scoreState` 为 PENDING_SCORE 时还没有分数，四个指标为 nil；`sleepID` 照常存在
    /// （WHOOP 先把 recovery 挂到睡眠上，再打分）。
    private func recovery(cycle: String, sleep: String, hrv: Double = 61,
                          scoreState: ScoreState = .scored) -> RecoveryRecord {
        let scored = scoreState.hasScore
        return RecoveryRecord(
            cycleID: CycleID(cycle), sleepID: SleepID(sleep),
            scoreState: scoreState, userCalibrating: false,
            restingHeartRate: scored ? 52 : nil, hrvRMSSD: scored ? hrv : nil,
            spo2Percentage: scored ? 96 : nil,
            skinTempCelsius: scored ? 33.1 : nil, updatedAt: date(0)
        )
    }

    // MARK: - mainSleep

    @Test("有 recovery 时按 sleepID 配对，即使另一条睡眠的入睡时刻更接近周期开始；recovery 尚未打分也一样")
    func mainSleepPrefersRecoverySleepID() throws {
        let c = cycle("O", start: hours(23), end: nil)
        // 分段睡眠：第一段与 cycle.start 完全重合，第二段离 cycle.start 3.5 小时。
        // WHOOP 把 recovery 挂在第二段，那第二段就是主睡眠。
        let first = sleep("s1", start: hours(23), end: hours(26))
        let second = sleep("s2", start: hours(26.5), end: hours(30.5))
        let r = recovery(cycle: "O", sleep: "s2")
        let chosen = try #require(DayBoundary.mainSleep(for: c, recovery: r, in: [first, second]))
        #expect(chosen.sleepID == SleepID("s2"))

        // recovery 还是 PENDING_SCORE 时 sleepID 同样可信：配对不要求 recovery 已打分。
        // 若只信任已打分的 recovery，分段睡眠叠加 PENDING 时会退回到 s1，重试节奏按
        // 第一段的 end 算（编排器侧对应 `pendingSchedulesRetry`）。
        let pending = recovery(cycle: "O", sleep: "s2", scoreState: .pendingScore)
        let chosenPending = try #require(DayBoundary.mainSleep(for: c, recovery: pending, in: [first, second]))
        #expect(chosenPending.sleepID == SleepID("s2"))
    }

    @Test("recovery 的 sleepID 不在候选里时退回按入睡时刻配对")
    func mainSleepFallsBackWhenRecoverySleepIsAbsent() throws {
        let c = cycle("O", start: hours(23), end: nil)
        let s1 = sleep("s1", start: hours(23) + minutes(12), end: hours(30.5))
        let r = recovery(cycle: "O", sleep: "not-in-lookback-window")
        let chosen = try #require(DayBoundary.mainSleep(for: c, recovery: r, in: [s1]))
        #expect(chosen.sleepID == SleepID("s1"))
    }

    @Test("无 recovery 时取 30 分钟内入睡时刻最接近周期开始的非小睡，早于周期开始也算，比的是绝对距离")
    func mainSleepPicksClosestOnsetWithoutRecovery() throws {
        let c = cycle("O", start: hours(23), end: nil)
        // 布局一：最接近的在负侧（−6 分钟），较远的在正侧（+24 分钟）。
        let farther = sleep("far", start: hours(23) + minutes(24), end: hours(30))
        let closer = sleep("near", start: hours(23) - minutes(6), end: hours(30.5))
        let chosen = try #require(DayBoundary.mainSleep(for: c, recovery: nil, in: [farther, closer]))
        #expect(chosen.sleepID == SleepID("near"))
        // 与数组顺序无关
        #expect(DayBoundary.mainSleep(for: c, recovery: nil, in: [closer, farther])?.sleepID == SleepID("near"))

        // 布局二（镜像）：最接近的在正侧（+6 分钟），较远的在负侧（−24 分钟）。
        // 比较若用有符号差而不是绝对值，这里会选中 far2 —— WHOOP 事后把入睡边界修订到
        // cycle.start 之前 24 分钟的那段会压过之后 6 分钟的真正主睡眠。
        let fartherBefore = sleep("far2", start: hours(23) - minutes(24), end: hours(30))
        let closerAfter = sleep("near2", start: hours(23) + minutes(6), end: hours(30.5))
        #expect(DayBoundary.mainSleep(for: c, recovery: nil, in: [fartherBefore, closerAfter])?.sleepID == SleepID("near2"))
        #expect(DayBoundary.mainSleep(for: c, recovery: nil, in: [closerAfter, fartherBefore])?.sleepID == SleepID("near2"))
    }

    @Test("小睡不作主睡眠，即使它的入睡时刻正好等于周期开始")
    func mainSleepSkipsNaps() throws {
        let c = cycle("O", start: hours(23), end: nil)
        let nap = sleep("nap", start: hours(23), end: hours(23.5), isNap: true)
        let main = sleep("s1", start: hours(23) + minutes(18), end: hours(30.5))
        let chosen = try #require(DayBoundary.mainSleep(for: c, recovery: nil, in: [nap, main]))
        #expect(chosen.sleepID == SleepID("s1"))
        #expect(DayBoundary.mainSleep(for: c, recovery: nil, in: [nap]) == nil)
    }

    @Test("入睡时刻偏离周期开始超过 30 分钟时返回 nil，正好 30 分钟仍配对")
    func mainSleepRespectsOnsetTolerance() {
        let c = cycle("O", start: hours(23), end: nil)
        let tooLate = sleep("late", start: hours(23) + minutes(31), end: hours(30.5))
        #expect(DayBoundary.mainSleep(for: c, recovery: nil, in: [tooLate]) == nil)
        let onEdge = sleep("edge", start: hours(23) + minutes(30), end: hours(30.5))
        #expect(DayBoundary.mainSleep(for: c, recovery: nil, in: [onEdge])?.sleepID == SleepID("edge"))
        #expect(DayBoundary.onsetTolerance == 1800)
    }

    @Test("主睡眠尚未打分也能按入睡时刻认出")
    func mainSleepAcceptsUnscoredSleep() throws {
        // 真机上 recovery 404 时，那一觉本身多半也还是 PENDING_SCORE。
        // 若这里要求 hasScore（例如沿用 `countsTowardNightlyTotal`），编排器会 noData 而不是排重试。
        let c = cycle("O", start: hours(23), end: nil)
        let unscored = sleep("s1", start: hours(23), end: hours(30.5), scoreState: .pendingScore)
        let chosen = try #require(DayBoundary.mainSleep(for: c, recovery: nil, in: [unscored]))
        #expect(chosen.sleepID == SleepID("s1"))
    }

    @Test("距离并列时按 sleepID 字典序取，与数组顺序无关")
    func mainSleepBreaksTiesBySleepID() {
        let c = cycle("O", start: hours(23), end: nil)
        // 两条都离 cycle.start 正好 10 分钟，一前一后；`min(by:)` 对相等元素保留先出现的那条，
        // 所以没有并列规则时结果会随数组顺序变。
        let b = sleep("b", start: hours(23) - minutes(10), end: hours(30))
        let a = sleep("a", start: hours(23) + minutes(10), end: hours(30.5))
        #expect(DayBoundary.mainSleep(for: c, recovery: nil, in: [b, a])?.sleepID == SleepID("a"))
        #expect(DayBoundary.mainSleep(for: c, recovery: nil, in: [a, b])?.sleepID == SleepID("a"))
    }

    // MARK: - daytimeWindow

    @Test("闭合周期的白天窗口 = [主睡眠 end, cycle.end)")
    func daytimeWindowSpansWakeToCycleEnd() throws {
        // 23:00 入睡、07:00 起床、次日 23:00 再入睡闭合周期
        let c = cycle("1", start: hours(23), end: hours(47))
        let s = sleep("s1", start: hours(23), end: hours(31))
        let window = try #require(DayBoundary.daytimeWindow(for: c, mainSleep: s))
        #expect(window.lowerBound == date(hours(31)))
        #expect(window.upperBound == date(hours(47)))
    }

    @Test("没戴 WHOOP 的夜让周期延长到第三天晚上：白天窗截到起床后 18 h，只含起床那一个清醒日（2026-09-24 口径）")
    func extendedCycleDaytimeIsCapped() throws {
        // 23:00 入睡、07:00 起床；次夜没戴 WHOOP，周期到第三天 23:00 才闭合（48 h）。
        // 旧口径 [07:00, 第三天 23:00) 跨两个白天，步数按窗累加进一行（翻倍）。
        let c = cycle("1", start: hours(23), end: hours(71))
        let s = sleep("s1", start: hours(23), end: hours(31))
        let window = try #require(DayBoundary.daytimeWindow(for: c, mainSleep: s))
        #expect(window == date(hours(31))..<date(hours(49)))       // 07:00 → 次日 01:00
        #expect(DayBoundary.maximumDaytimeLength == hours(18))
    }

    @Test("清醒不到 18 h 的日子不截（窗止于下一次入睡）；恰好 18 h 等于上限；更长的只截掉起床 18 h 之后的尾巴")
    func daytimeCapOnlyTrimsBeyondEighteenHours() throws {
        let s = sleep("s1", start: hours(23), end: hours(31))
        let lateNight = cycle("1", start: hours(23), end: hours(48.5))     // 次日 00:30 入睡：清醒 17.5 h
        #expect(DayBoundary.daytimeWindow(for: lateNight, mainSleep: s) == date(hours(31))..<date(hours(48.5)))
        let exact = cycle("2", start: hours(23), end: hours(49))
        #expect(DayBoundary.daytimeWindow(for: exact, mainSleep: s) == date(hours(31))..<date(hours(49)))
        let allNighter = cycle("3", start: hours(23), end: hours(53))      // 次日 05:00 才睡：清醒 22 h
        #expect(DayBoundary.daytimeWindow(for: allNighter, mainSleep: s) == date(hours(31))..<date(hours(49)))
    }

    @Test("进行中周期没有白天窗口：白天还没结束，不能聚合")
    func openCycleHasNoDaytimeWindow() {
        let c = cycle("O", start: hours(23), end: nil)
        let s = sleep("s1", start: hours(23), end: hours(31))
        #expect(DayBoundary.daytimeWindow(for: c, mainSleep: s) == nil)
    }

    @Test("主睡眠结束不早于周期结束时没有白天窗口")
    func daytimeWindowRequiresWakeBeforeCycleEnd() {
        let c = cycle("1", start: hours(23), end: hours(31))
        let s = sleep("s1", start: hours(23), end: hours(31))
        #expect(DayBoundary.daytimeWindow(for: c, mainSleep: s) == nil)
    }

    // MARK: - mainSleep + daytimeWindow（编排器的用法：先配主睡眠，再取它的白天）
    //
    // 第二波 D 组删了无人调用的 `DayBoundary.assemble` 与 `PhysiologicalDay`；原先经 `assemble` 验的两条
    // 改成直接验 `mainSleep` → `daytimeWindow` 这条组合。只属于 `assemble` 自己的行为（结果排序、
    // 重复 recovery 取较新、时区偏移随生理日携带）随它一起删。

    @Test("按 recovery.sleepID 配主睡眠后，白天窗口从配中的那一段的 end 起算；没有 recovery 的周期按入睡时刻配")
    func daytimeWindowFollowsRecoveryPairedSleep() throws {
        let c1 = cycle("1", start: hours(23), end: hours(47))
        let c2 = cycle("2", start: hours(47), end: hours(71))
        // 第一夜分段：s1a 与 c1.start 重合（入睡时刻回退会选它），recovery 挂在 s1b。
        // 白天窗口必须从 s1b.end（31）起算而不是 s1a.end（26）——这一条只有把 recovery
        // 真的传进 `mainSleep` 才能过。
        let s1a = sleep("s1a", start: hours(23), end: hours(26))
        let s1b = sleep("s1b", start: hours(26.5), end: hours(31))
        let s2 = sleep("s2", start: hours(47), end: hours(55))
        let r1 = recovery(cycle: "1", sleep: "s1b", hrv: 61)
        let sleeps = [s1a, s1b, s2]

        let main1 = try #require(DayBoundary.mainSleep(for: c1, recovery: r1, in: sleeps))
        #expect(DayBoundary.daytimeWindow(for: c1, mainSleep: main1) == date(hours(31))..<date(hours(47)))
        let main2 = try #require(DayBoundary.mainSleep(for: c2, recovery: nil, in: sleeps))
        #expect(DayBoundary.daytimeWindow(for: c2, mainSleep: main2) == date(hours(55))..<date(hours(71)))
    }

    @Test("找不到主睡眠的周期没有可聚合的白天；进行中周期即使配到主睡眠也没有白天窗口")
    func unmatchedAndOpenCyclesYieldNoDaytime() throws {
        let orphan = cycle("2", start: hours(47), end: hours(71))   // 没有入睡时刻相符的睡眠
        let open = cycle("3", start: hours(71), end: nil)
        let s1 = sleep("s1", start: hours(23), end: hours(31))
        let s3 = sleep("s3", start: hours(71), end: hours(79))
        #expect(DayBoundary.mainSleep(for: orphan, recovery: nil, in: [s1, s3]) == nil)
        let openMain = try #require(DayBoundary.mainSleep(for: open, recovery: nil, in: [s1, s3]))
        #expect(openMain.sleepID == SleepID("s3"))
        #expect(DayBoundary.daytimeWindow(for: open, mainSleep: openMain) == nil)
    }
}
