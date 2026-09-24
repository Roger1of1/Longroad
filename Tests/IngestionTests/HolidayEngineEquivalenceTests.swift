import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// 阶段 4 Task 3 的引擎版本纪律（ModelEngine 2.4.0）：无假日表时与 2.3.0 逐位相同；有假日表时数值确实变了（升 minor 的理由）。
/// 用 `SyntheticHistory` 的随机历史（入睡、睡长、RHR、HRV、劳损、步数都在变，偶有缺夜与时区跳变），行为层与急性层都有东西可算。
@Suite("公共假日：引擎对拍")
struct HolidayEngineEquivalenceTests {

    private let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_924
    /// 校准的蒙特卡洛次数只影响 CUSUM 阈值，两边同一个预算即可对拍；取小以免慢。
    private let simulations = 200

    /// 生产顺序建行：按假日表建无标签行 → 序列器打标签 → 贴上去（与 `EngineService.run` 前半段相同）。
    private func rows(days: [SyntheticDay], holidays: HolidayCalendar) -> [FeatureRow] {
        var cycles: [CycleRecord] = []
        var sleeps: [SleepRecord] = []
        var recoveries: [CycleID: RecoveryRecord] = [:]
        var dailies: [CycleID: AppleDailyRecord] = [:]
        let fetchedAt = Date(timeIntervalSince1970: 1_890_000_000)
        for (index, day) in days.enumerated() {
            let end = index + 1 < days.count ? days[index + 1].onset : day.onset.addingTimeInterval(86_400)
            cycles.append(day.closedCycle(end: end))
            sleeps.append(day.sleep())
            recoveries[day.cycleID] = day.recovery()
            dailies[day.cycleID] = day.appleDaily(end: end, fetchedAt: fetchedAt)
        }
        let unlabeled = FeatureRowBuilder.rows(
            cycles: cycles, sleeps: sleeps, recoveries: recoveries, appleDailies: dailies, labels: [:], holidays: holidays
        )
        let labels = ContextLabelSequencer.labels(
            cycles: cycles, sleeps: sleeps, recoveries: recoveries, rows: unlabeled, holidays: holidays
        )
        return unlabeled.map { $0.adding(labels: labels[$0.cycleID] ?? []) }
    }

    @Test("引擎 2.4.0 在 weekdayOnly 行上与 isWorkday == nil 行逐位相同（整段 replay 对拍：逐日输出与快照）")
    func weekdayOnlyRowsMatchLegacyRows() {
        let days = SyntheticHistory.days(200, seed: 7_117)
        let weekdayOnly = rows(days: days, holidays: .weekdayOnly)
        #expect(weekdayOnly.allSatisfy { $0.isWorkday != nil })
        let legacy = weekdayOnly.map { $0.withWorkday(nil) }
        let lhs = EngineRunner.replay(rows: weekdayOnly, profile: profile, seed: seed, calibrationSimulations: simulations)
        let rhs = EngineRunner.replay(rows: legacy, profile: profile, seed: seed, calibrationSimulations: simulations)
        #expect(lhs.outputs.count == weekdayOnly.count)
        #expect(lhs.outputs == rhs.outputs)
        #expect(lhs.snapshot == rhs.snapshot)
    }

    @Test("有假日表时数值确实变了：假日前后的 WEEKEND 进了输出标签，行为特征的逐日输出不同（这就是 2.4.0 升 minor 的原因）")
    func holidayTableChangesNumbers() {
        let days = SyntheticHistory.days(200, seed: 7_117)
        let plain = EngineRunner.replay(
            rows: rows(days: days, holidays: .weekdayOnly), profile: profile, seed: seed, calibrationSimulations: simulations
        )
        let holiday = EngineRunner.replay(
            rows: rows(days: days, holidays: HolidayFixtures.autumn), profile: profile, seed: seed, calibrationSimulations: simulations
        )
        let pairs = zip(plain.outputs, holiday.outputs)
        #expect(pairs.contains { $0.labels.contains(.weekend) != $1.labels.contains(.weekend) })
        #expect(pairs.contains { $0.features != $1.features })
        #expect(plain.snapshot.filters != holiday.snapshot.filters)
    }
}
