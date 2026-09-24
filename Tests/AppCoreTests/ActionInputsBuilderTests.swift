import ActionEngine
import Foundation
import Ingestion
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// `ActionInputsBuilder`（阶段 4b Task 16）：库里的结算、引擎输出与原始观测 → `ActionDay`。纯函数，直接给数组。
@Suite("动作输入组装（阶段 4b Task 16）")
struct ActionInputsBuilderTests {

    /// 第 `days` 天的原始记录（`ActionFixtures` 的同一形状），`configure` 按天改；`engineOn` 里的天写引擎输出（下标 = 行号 + `indexBase`）。
    private struct Records {
        var cycles: [CycleRecord] = []
        var sleeps: [SleepRecord] = []
        var recoveries: [CycleID: RecoveryRecord] = [:]
        var dailies: [AppleDailyRecord] = []
        var settlements: [DailySettlementSnapshot] = []
        var outputs: [DailyEngineOutput] = []
    }

    private func records(
        days: [Int], engineOn: Set<Int>, dayIndex: (Int) -> Int, configure: (Int, inout ActionFixtures.Day) -> Void = { _, _ in }
    ) throws -> Records {
        var result = Records()
        for day in days {
            var draft = ActionFixtures.Day()
            configure(day, &draft)
            let cycle = ActionFixtures.cycle(day, draft: draft, isOpen: day == days.last)
            let sleep = ActionFixtures.sleep(day, draft: draft)
            result.cycles.append(cycle)
            result.sleeps.append(sleep)
            result.recoveries[cycle.cycleID] = RecoveryRecord(
                cycleID: cycle.cycleID, sleepID: sleep.sleepID, scoreState: .scored, userCalibrating: false, restingHeartRate: 50,
                hrvRMSSD: 60, spo2Percentage: nil, skinTempCelsius: nil, updatedAt: sleep.end
            )
            result.dailies.append(AppleDailyRecord(
                cycleID: cycle.cycleID, windowStart: sleep.end, windowEnd: sleep.end.addingTimeInterval(16 * 3_600), steps: draft.steps,
                walkingSpeed: nil, vo2Max: nil, standHours: nil, heartSampleCount: 150, fetchedAt: sleep.end
            ))
            result.settlements.append(try Fixture.settlement(
                cycleID: cycle.cycleID.rawValue, sleepID: sleep.sleepID.rawValue, settledAt: Fixture.at(day: day, hour: 7.5),
                labels: draft.labels.map(\.rawValue).sorted()
            ))
            if engineOn.contains(day) {
                result.outputs.append(ActionFixtures.output(day, dayIndex: dayIndex(day), draft: draft))
            }
        }
        return result
    }

    private func days(_ records: Records, relabels: [Int: ContextLabel] = [:]) -> [ActionDay] {
        ActionInputsBuilder.days(
            settlements: records.settlements, engineRuns: records.outputs, cycles: records.cycles, sleeps: records.sleeps,
            recoveries: records.recoveries, appleDailies: records.dailies, relabels: relabels
        )
    }

    @Test("输入组装：周期 N 的昨日步数取 N−1 的 Apple 日聚合、昨夜取 N 的主睡眠（MainSleepIndex 同口径）、strain 取 N−1 的周期")
    func pairsYesterdayStepsLastNightAndPrecedingStrain() throws {
        // 第 0…3 天；第 5 天前一晚没戴 WHOOP（第 4 天那一夜缺）→ 第 3 与第 5 天之间插一条占位行。只有最后一天有引擎输出（下标 40）。
        var input = try records(days: [0, 1, 2, 3, 5], engineOn: [5], dayIndex: { _ in 40 }) { day, draft in
            draft.steps = Double(1_000 * (day + 1))
            draft.strain = Double(day + 5)
            if day == 3 { draft.need = 8 * 3_600 }
        }
        // 第 3 天午后的小睡与另一条离入睡很远的记录：不当主睡眠。
        input.sleeps.append(SleepRecord(
            sleepID: SleepID("nap-3"), start: Fixture.at(day: 2, hour: 23.2), end: Fixture.at(day: 3, hour: 0), timezoneOffset: Fixture.offset,
            isNap: true, scoreState: .scored, totalSleepTime: 2_400, remTime: nil, slowWaveTime: nil, awakeTime: nil, respiratoryRate: nil,
            sleepNeeded: nil, updatedAt: Fixture.at(day: 3, hour: 0)
        ))
        let result = days(input)
        #expect(result.map(\.cycleID) == ["c0", "c1", "c2", "c3", "c5"])
        // 行：c0 c1 c2 c3 占位 c5 → c5 在第 5 行 = 下标 40，其余按行号平移。
        #expect(result.map(\.dayIndex) == [35, 36, 37, 38, 40])

        let day3 = try #require(result.first { $0.cycleID == "c3" })
        #expect(day3.yesterdaySteps == 3_000, "周期 N − 1（c2）自己白天的步数")
        #expect(day3.precedingDayStrain == 7, "周期 N − 1（c2）自己白天的 strain")
        let night = try #require(day3.lastNight)
        #expect(night.onset == Fixture.at(day: 2, hour: 23), "周期 N 的主睡眠（recovery 指向的那一夜），不是小睡")
        #expect(night.totalSleepTime == 7 * 3_600 && night.sleepNeeded == 8 * 3_600)
        #expect(night.timezoneOffset == Fixture.offset)
        #expect(day3.engine == nil, "这一天没有引擎输出")

        let day5 = try #require(result.last)
        #expect(day5.yesterdaySteps == nil && day5.precedingDayStrain == nil, "上一行是占位行：没有白天")
        #expect(day5.engine == EngineSlice(output: try #require(input.outputs.last)))
        #expect(result.first?.yesterdaySteps == nil, "第一行没有上一行")

        // 一条能对齐的引擎输出都没有：不编下标。
        input.outputs = []
        #expect(days(input).isEmpty)
    }

    @Test("输入组装：历史标签并入 currentRelabels（次夜改标 EXOGENOUS 后那天变成暂停日）")
    func mergesRelabelsIntoHistoricalLabels() throws {
        let input = try records(days: Array(0...3), engineOn: [0, 1, 2, 3], dayIndex: { $0 }) { day, draft in
            if day == 1 { draft.labels = [.late] }
        }
        let plain = days(input)
        let before = try #require(plain.first { $0.dayIndex == 1 })
        #expect(before.labels == [.late])
        #expect(TriggerEvaluator.isCountedDay(before), "LATE 不暂停")

        let relabelled = days(input, relabels: [1: .exogenous, 3: .transientImmune])
        let after = try #require(relabelled.first { $0.dayIndex == 1 })
        #expect(after.labels == [.late, .exogenous])
        #expect(!TriggerEvaluator.isCountedDay(after), "次夜改标 EXOGENOUS：那天成了暂停日")
        #expect(relabelled.first { $0.dayIndex == 3 }?.labels == [.transientImmune])

        // 引擎输出缺的那天：标签退回结算行的 contextLabels，照样并入改标。
        let noEngine = try records(days: Array(0...3), engineOn: [3], dayIndex: { $0 }) { day, draft in
            if day == 1 { draft.labels = [.travel] }
        }
        #expect(days(noEngine, relabels: [1: .exogenous]).first { $0.dayIndex == 1 }?.labels == [.travel, .exogenous])
    }

    @Test("HRV 有效夜：同一周期多条取最后一条；没有 ln rMSSD 偏离的夜不算")
    func hrvNightsCountLatestOutputPerCycle() {
        var draft = ActionFixtures.Day()
        let first = ActionFixtures.output(0, dayIndex: 0, draft: draft)
        draft.deviation = nil
        let rerun = ActionFixtures.output(0, dayIndex: 0, draft: draft)
        let second = ActionFixtures.output(1, dayIndex: 1, draft: ActionFixtures.Day())
        #expect(ActionInputsBuilder.hrvNights(engineRuns: [first, second]) == 2)
        #expect(ActionInputsBuilder.hrvNights(engineRuns: [first, rerun, second]) == 1, "周期 c0 的重跑没有观测，以它为准")
    }
}
