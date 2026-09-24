import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// 阶段 4 Task 3：WEEKEND(夜 D) ⇔ D + 1 是休息日；工作日二值项(行 t) = D 是工作日 ? 1 : 0；D = `FeatureRow.nightAnchorDate`。
/// 走生产的建行（`FeatureRowBuilder`）与打标签（`ContextLabelSequencer`）；假日表是手工夹具 `HolidayFixtures.autumn`。
@Suite("公共假日：WEEKEND 与工作日二值项")
struct HolidayLabelingTests {

    private func weekend(_ labels: [CycleID: Set<ContextLabel>], day: Int) -> Bool {
        labels[HolidayFixtures.id(day)]?.contains(.weekend) == true
    }

    @Test("假期前夜打 WEEKEND：周三假日的前一夜（周二）、中秋前一夜（周四）、国庆前一夜（周三）与国庆中的周日夜；只判星期时这四夜都不打")
    func eveOfHolidayIsWeekend() {
        let set = EngineFixtures.consecutiveDays(45)
        let holiday = HolidayFixtures.labelled(set, holidays: HolidayFixtures.autumn).labels
        let plain = HolidayFixtures.labelled(set, holidays: .weekdayOnly).labels
        for day in [7, 23, 29, 33] {
            #expect(weekend(holiday, day: day), "第 \(day) 天")
            #expect(!weekend(plain, day: day), "第 \(day) 天（只判星期）")
        }
        // 普通周五、周六夜照打。
        #expect(weekend(holiday, day: 3))
        #expect(weekend(holiday, day: 4))
    }

    @Test("假期最后一夜不打 WEEKEND：周三假日当夜、中秋最后一夜（周日）、国庆最后一夜（周三）——次日上班，与周日夜一致")
    func lastNightOfHolidayIsNotWeekend() {
        let set = EngineFixtures.consecutiveDays(45)
        let labels = HolidayFixtures.labelled(set, holidays: HolidayFixtures.autumn).labels
        for day in [8, 26, 36] {
            #expect(!weekend(labels, day: day), "第 \(day) 天")
        }
        // 假期中间的夜（次日仍放假）打。
        for day in [24, 25, 30, 31, 32, 34, 35] {
            #expect(weekend(labels, day: day), "第 \(day) 天")
        }
    }

    @Test("调休上班日前夜不打 WEEKEND：调休周日之前的周六夜、调休周六之前的周五夜；调休周六当夜（次日周日）照打")
    func eveOfMakeUpWorkdayIsNotWeekend() {
        let set = EngineFixtures.consecutiveDays(45)
        let holiday = HolidayFixtures.labelled(set, holidays: HolidayFixtures.autumn).labels
        let plain = HolidayFixtures.labelled(set, holidays: .weekdayOnly).labels
        for day in [18, 38] {
            #expect(!weekend(holiday, day: day), "第 \(day) 天")
            #expect(weekend(plain, day: day), "第 \(day) 天（只判星期）")
        }
        #expect(weekend(holiday, day: 39))
        #expect(!weekend(holiday, day: 19))
    }

    @Test("凌晨 00:30 入睡归前一夜判定：09-09（假日）00:30 入睡是周二夜——打 WEEKEND、二值项 1；10-07 00:30 入睡是 10-06 夜——打、二值项 0")
    func earlyMorningOnsetBelongsToPreviousNight() throws {
        // 第 7 天、第 35 天的周期在次日 00:30（UTC）才开始：cycleStart 的日历日是 09-09 / 10-07，锚点日是 09-08 / 10-06。
        let set = EngineFixtures.consecutiveDays(45, onsetHour: { [7, 35].contains($0) ? 24.5 : 23 })
        let (rows, labels) = HolidayFixtures.labelled(set, holidays: HolidayFixtures.autumn)
        #expect(weekend(labels, day: 7))
        #expect(weekend(labels, day: 35))
        let tuesday = try #require(rows.first { $0.cycleID == HolidayFixtures.id(7) })
        let october6 = try #require(rows.first { $0.cycleID == HolidayFixtures.id(35) })
        #expect(tuesday.isWorkday == true)
        #expect(CovariateBuilder.workdayIndicator(row: tuesday) == 1)
        #expect(october6.isWorkday == false)
        // 下一夜 23:00 入睡：锚点日 = 当天（假日 09-09 / 10-07），次日上班 → 不打。
        #expect(!weekend(labels, day: 8))
        #expect(!weekend(labels, day: 36))
    }

    @Test("工作日二值项：假日为 0、调休周六为 1（调休周日也为 1）；普通周二 1、普通周六 0；占位行同一口径")
    func workdayIndicatorFollowsHolidayTable() throws {
        var set = EngineFixtures.consecutiveDays(45)
        // 拿掉第 30 天（10-01，假日）：建行在那里插占位行，占位行也要按锚点日查表。
        set.cycles.removeAll { $0.cycleID == HolidayFixtures.id(30) }
        set.sleeps.removeAll { $0.sleepID == SleepID("s31") }
        set.recoveries[HolidayFixtures.id(30)] = nil
        let rows = HolidayFixtures.labelled(set, holidays: HolidayFixtures.autumn).rows
        func indicator(_ day: Int) throws -> Double {
            CovariateBuilder.workdayIndicator(row: try #require(rows.first { $0.cycleID == HolidayFixtures.id(day) }))
        }
        #expect(try indicator(8) == 0)
        #expect(try indicator(39) == 1)
        #expect(try indicator(19) == 1)
        #expect(try indicator(7) == 1)
        #expect(try indicator(4) == 0)
        let placeholder = try #require(rows.first { $0.cycleID.rawValue.hasPrefix(FeatureRowBuilder.missingCycleIDPrefix) })
        #expect(placeholder.isWorkday == false)
        #expect(rows.allSatisfy { $0.isWorkday != nil })
    }

    @Test("weekdayOnly 与旧规则逐日一致（连续两年的每一天：WEEKEND 与二值项；三种入睡时刻，三个时区）", arguments: [0, 8 * 3600, -7 * 3600] as [TimeInterval])
    func weekdayOnlyMatchesLegacyRule(offset: TimeInterval) {
        // 入睡 21:00 / 23:30 / 次日 00:30（UTC），偏移再把当地时刻挪开：锚点日落在各种星期与跨午夜的组合上。
        let set = EngineFixtures.consecutiveDays(731, offset: { _ in offset }, onsetHour: { [21, 23.5, 24.5][$0 % 3] })
        let (rows, labels) = HolidayFixtures.labelled(set, holidays: .weekdayOnly)
        let cycles = Dictionary(uniqueKeysWithValues: set.cycles.map { ($0.cycleID, $0) })
        var weekendNights = 0
        for row in rows {
            guard let cycle = cycles[row.cycleID] else { continue }
            // 2.3.0 的 WEEKEND：`ContextLabeler` 的 nil 分支（锚点日为周五、周六）。
            let legacyWeekend = ContextLabeler.labels(LabelInputs(
                cycle: cycle, previousCycle: nil, mainSleep: nil, strainPercentile90: nil,
                medianSleepOnsetSecondsOfDay: nil, activeTravelDaysRemaining: 0,
                calendar: .deterministic(offset: cycle.timezoneOffset)
            )).contains(.weekend)
            let weekend = labels[row.cycleID]?.contains(.weekend) == true
            if weekend != legacyWeekend { Issue.record("\(row.cycleID.rawValue)：WEEKEND \(weekend) ≠ 旧规则 \(legacyWeekend)") }
            if weekend { weekendNights += 1 }
            // 2.3.0 的二值项：`isWorkday == nil` 的分支。
            #expect(row.isWorkday != nil)
            if CovariateBuilder.workdayIndicator(row: row) != CovariateBuilder.workdayIndicator(row: row.withWorkday(nil)) {
                Issue.record("\(row.cycleID.rawValue)：二值项与旧规则不同")
            }
        }
        // 731 夜里周五、周六夜约 2/7。
        #expect((206...212).contains(weekendNights))
    }
}
