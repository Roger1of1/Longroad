import Foundation
import Testing
@testable import VitalsCore

/// 阶段 7 Task 15（裁定 R-P7-24、R-P7-25）：三个新标签的原始值与谓词、CLOCK_SHIFT 的判定、用户状态标签的覆盖。
@Suite("标签：高原、时钟拨动、身体不适（阶段 7 Task 15）")
struct ContextLabelT15Tests {

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }

    private func cycle(_ id: String, day: Double, offset: TimeInterval) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID(id), start: Date(timeIntervalSince1970: day * 86_400 + 22 * 3_600), end: nil, timezoneOffset: offset,
            strain: 8, scoreState: .scored, updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    private func labels(_ current: CycleRecord, previous: CycleRecord?, clockShift: Int?, travel: Double = 0) -> Set<ContextLabel> {
        ContextLabeler.labels(LabelInputs(
            cycle: current, previousCycle: previous, mainSleep: nil, strainPercentile90: nil, medianSleepOnsetSecondsOfDay: nil,
            activeTravelDaysRemaining: travel, calendar: utc, nextDayIsRestDay: false, activeClockShiftNightsRemaining: clockShift
        ))
    }

    @Test("原始值与谓词：ALTITUDE、FEELING_UNWELL 退出水平更新并暂停动作触发计数，CLOCK_SHIFT 都不（轻度）；原始值不含禁用词")
    func rawValuesAndPredicates() {
        #expect(ContextLabel.altitude.rawValue == "ALTITUDE")
        #expect(ContextLabel.clockShift.rawValue == "CLOCK_SHIFT")
        #expect(ContextLabel.feelingUnwell.rawValue == "FEELING_UNWELL")
        #expect(ContextLabel.altitude.suppressesLevelUpdate && ContextLabel.altitude.pausesActionTriggerCounting)
        #expect(ContextLabel.feelingUnwell.suppressesLevelUpdate && ContextLabel.feelingUnwell.pausesActionTriggerCounting)
        #expect(!ContextLabel.clockShift.suppressesLevelUpdate && !ContextLabel.clockShift.pausesActionTriggerCounting)
        for label in [ContextLabel.altitude, .clockShift, .feelingUnwell] {
            #expect(CopyRules.forbiddenHits(in: label.rawValue, language: .en, lists: [.wellness]).isEmpty)
        }
    }

    @Test("CLOCK_SHIFT：偏移恰好变 ±1 小时 → 打；+2 小时是 TRAVEL 不是 CLOCK_SHIFT；倒计时里的夜照打；不判（nil）时不打")
    func clockShiftRule() {
        let previous = cycle("1", day: 0, offset: 0)
        #expect(labels(cycle("2", day: 1, offset: 3_600), previous: previous, clockShift: 3).contains(.clockShift))
        #expect(labels(cycle("2", day: 1, offset: -3_600), previous: previous, clockShift: 3).contains(.clockShift))
        let travel = labels(cycle("2", day: 1, offset: 7_200), previous: previous, clockShift: 0)
        #expect(travel.contains(.travel) && !travel.contains(.clockShift))
        #expect(labels(cycle("3", day: 2, offset: 3_600), previous: cycle("2", day: 1, offset: 3_600), clockShift: 2).contains(.clockShift))
        #expect(!labels(cycle("3", day: 2, offset: 3_600), previous: cycle("2", day: 1, offset: 3_600), clockShift: 0).contains(.clockShift))
        #expect(!labels(cycle("2", day: 1, offset: 3_600), previous: previous, clockShift: nil).contains(.clockShift), "T15 之前的口径不判")
        #expect(ContextLabeler.isClockShift(offsetChangeSeconds: 3_600) && !ContextLabeler.isClockShift(offsetChangeSeconds: 1_800))
        #expect(ContextLabeler.clockShiftNights == 3)
    }

    @Test("身体不适标签：填了结束日按结束日；没填最多 14 天、也不越过今天；覆盖两端都含")
    func userStateTagCoverage() {
        let day: (Int) -> Date = { Date(timeIntervalSince1970: TimeInterval($0) * 86_400) }
        let closed = UserStateTag(id: "a", kind: .feelingUnwell, firstDay: day(10), lastDay: day(12), createdAt: day(10), source: .userTag)
        #expect(closed.effectiveLastDay(today: day(40), calendar: utc) == day(12))
        #expect(closed.covers(day(10), today: day(40), calendar: utc) && closed.covers(day(12), today: day(40), calendar: utc))
        #expect(!closed.covers(day(13), today: day(40), calendar: utc) && !closed.covers(day(9), today: day(40), calendar: utc))
        let open = UserStateTag(id: "b", kind: .feelingUnwell, firstDay: day(10), lastDay: nil, createdAt: day(10), source: .importedJournal)
        #expect(open.effectiveLastDay(today: day(40), calendar: utc) == day(23), "最多 14 天")
        #expect(open.effectiveLastDay(today: day(15), calendar: utc) == day(15), "不越过今天")
        let reversed = UserStateTag(id: "c", kind: .feelingUnwell, firstDay: day(10), lastDay: day(8), createdAt: day(10), source: .userTag)
        #expect(reversed.effectiveLastDay(today: day(40), calendar: utc) == day(10))
    }
}
