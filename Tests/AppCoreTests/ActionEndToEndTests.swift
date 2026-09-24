import ActionEngine
import AgeEngine
import Foundation
import HealthKitSource
import Ingestion
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 收口闸第 1 条的数据链（阶段 4b Task 16 最后一条）：逐日结算 → `ActionDay` 组装 → 决定 → 事件，120 天合成序列走生产装配
/// `ActionWiring.service`（真的 `EngineService` 读库、`HealthKitSource` 接假查询层）。字幕与 20:00 条目那一段由 `ActionWiringTests` 走通。
@Suite("动作端到端：120 天（阶段 4b Task 16）", .serialized)
struct ActionEndToEndTests {

    private static let days = 0...119

    /// 第 20 天欠觉（C 的来源，冷启动挡）、第 30 天晚睡（B 的来源，冷启动挡）；第 45 天欠觉 → C；第 50–52 天连着晚睡 → B、B、
    /// 第三天冷却挡；第 68–69、78–79 天白天 4,400 步 → 第 70、80 天触发 2 → A（措辞轮换）。首 60 天没有触发 2 → 校准取 1.5。
    private static func scenario(_ day: Int, _ draft: inout ActionFixtures.Day) {
        if [20, 45].contains(day) { draft.need = 8 * 3_600 }
        if [30, 50, 51, 52].contains(day) { draft.bedHour = 24.5 }
        if [68, 69, 78, 79].contains(day) { draft.steps = 4_400 }
    }

    /// 逐日推进一遍：写当天（开放周期）、闭合前一天、拨到当天 07:30、结算后调服务。返回库。
    ///
    /// 服务走生产装配 `ActionWiring.service`：真的 `EngineService`（只读库里的 `_snapshot`：首个打分日第 0 天、没有改标）与
    /// `HealthKitSource`（假查询层：没有锻炼、没有步数样本、没有 VO2 max）。
    private func run() async throws -> VitalsStore {
        let store = try Fixture.makeStore()
        var snapshot = EngineSnapshot.initial(profile: ActionFixtures.profile, seed: 1)
        snapshot.firstScoredDay = 0
        try await store.saveEngineSnapshot(
            try JSONEncoder().encode(snapshot), engineVersion: ModelEngine.version, at: Fixture.at(day: Self.days.lowerBound, hour: 0)
        )
        let clock = TestClock(Fixture.at(day: Self.days.lowerBound, hour: 7.5))
        let health = HealthKitSource(querying: FakeHealthQuerying(), calendar: Fixture.calendar)
        try await health.refreshSourceCache()
        let engine = EngineService(store: store, profile: ActionFixtures.profile, seed: 1, now: clock.closure)
        let service = ActionWiring.service(
            store: store, engine: engine, health: health, defaults: makeDefaults(), profile: ActionFixtures.profile,
            lifeTable: try LifeTable.bundled(region: "US"), now: clock.closure, calendar: Fixture.calendar
        )
        for day in Self.days {
            var draft = ActionFixtures.Day()
            Self.scenario(day, &draft)
            try await ActionFixtures.seedDay(store, day: day, dayIndex: day, draft: draft, isLast: true)
            if day > Self.days.lowerBound {
                var previous = ActionFixtures.Day()
                Self.scenario(day - 1, &previous)
                try await ActionFixtures.closeCycle(store, day: day - 1, draft: previous)
            }
            clock.set(Fixture.at(day: day, hour: draft.settledHour))
            await service.afterSettlement()
        }
        return store
    }

    @Test("端到端（ActionWiring）：合成 120 天——前 41 天只有 E、第 42 天起出 A/B/C、第 60 天校准、冷却与轮换生效、每个周期恰好一条有效决定、事件逐位可复现")
    func oneHundredTwentyDays() async throws {
        let store = try await run()
        let decisions = try await ActionFixtures.decisions(store)

        // 每个周期恰好一条（没有安全降级，事件数 = 周期数），按日序。
        #expect(decisions.count == Self.days.count)
        #expect(decisions.map(\.cycleID) == Self.days.map { ActionFixtures.cycleID($0) })
        #expect(decisions.map(\.dayIndex) == Array(Self.days))

        // 前 41 天只有 E；来源在，但被冷启动挡下。
        #expect(decisions.prefix(42).allSatisfy { $0.action == .hold })
        #expect(decisions[20].blocked.contains { $0.action == .extraSleep && $0.reason == .coldStart })
        #expect(decisions[30].blocked.contains { $0.action == .bedtime && $0.reason == .coldStart })

        // 第 42 天起出 A / B / C。
        #expect(decisions[45].action == .extraSleep)
        #expect(decisions[50].action == .bedtime && decisions[51].action == .bedtime)
        #expect(decisions[52].action == .hold)
        #expect(decisions[52].blocked.contains { $0.action == .bedtime && $0.reason == .cooldownConsecutive }, "同一动作连续第 3 天被挡")
        #expect(decisions[70].action == .walk && decisions[80].action == .walk)
        #expect(decisions[70].variant != decisions[80].variant, "措辞轮换")
        #expect(decisions[51].variant != decisions[50].variant)
        let visible = Set(decisions.map(\.action)).subtracting([.hold])
        #expect(visible == [.walk, .bedtime, .extraSleep])

        // 第 60 天校准（只一次），首 60 天没有触发 2 的片段 → θ₂ 取规格值 1.5。
        let runs = try await store.events(kind: AppCoreConstants.Action.calibrationEventKind)
        #expect(runs.map(\.cycleID) == ["c60"])
        let calibration = try CanonicalJSON.decode(TriggerCalibrationRun.self, from: try #require(runs.first?.detail))
        #expect(calibration.window == 0...59)
        #expect(calibration.chosen == .spec && calibration.outcomes[.behaviorAge] == .calibrated)

        // 采纳：C、B、B、A、A 各一条（E 不落），窗口都已关。A：没有会话、HealthKit 里没有步数样本 → 不可判（不是读失败，不顺延）。
        let adoptions = try await ActionFixtures.adoptions(store)
        #expect(adoptions.map(\.cycleID) == ["c45", "c50", "c51", "c70", "c80"])
        #expect(adoptions.filter { $0.action == .walk }.allSatisfy { $0.outcome == .unassessable && $0.evidence["deferralExpired"] == nil })

        // 与从头回放逐位相同（输入在首条之后没再变）：同一组 ActionDay、同一决定时刻、同一上下文、按事件里的采纳。
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        let recoveries = try await store.recoveries(forCycles: cycles.map(\.cycleID))
        let outputs = try await store.events(kind: EngineService.engineRunEventKind).map {
            try JSONDecoder().decode(DailyEngineOutput.self, from: $0.detail)
        }
        let actionDays = ActionInputsBuilder.days(
            settlements: try await store.settlements(from: .distantPast, to: .distantFuture), engineRuns: outputs, cycles: cycles,
            sleeps: try await store.sleeps(from: .distantPast, to: .distantFuture), recoveries: recoveries,
            appleDailies: try await store.appleDailies(from: .distantPast, to: .distantFuture), relabels: [:]
        )
        let lookback = AppCoreConstants.Action.historyLookbackDays
        let replayed = ActionSelector.replay(
            days: actionDays,
            decidedAt: { Fixture.at(day: $0.dayIndex, hour: 7.5) },
            context: { day in
                TriggerContext(
                    ageYears: 40, daysSinceFirstScored: day.dayIndex, scoredNights: day.dayIndex + 1,
                    hrvNights: min(day.dayIndex, lookback) + 1, thresholds: .spec, revisedTransientDays: []
                )
            },
            adoption: { decision in adoptions.last { $0.cycleID == decision.cycleID }?.outcome },
            deviceInconsistent: { _ in false },
            calendar: Fixture.calendar
        )
        #expect(replayed == decisions)

        // 事件逐位可复现：从同一份输入回放出的决定，按事件的编码（CanonicalJSON）逐字节等于库里落下的 detail。
        let details = try await store.events(kind: AppCoreConstants.Action.decisionEventKind).map(\.detail)
        #expect(details == (try replayed.map { try CanonicalJSON.encode($0) }))
        // 校准事件同理：在同一份输入的首 60 天上重算（每天都有结算，全行与结算日是同一组 `ActionDay`），带上 R-A25 的口径标记，逐字节相同。
        let recalibrated = TriggerCalibrator.calibrate(
            days: actionDays, firstScoredDayIndex: 0, ageYears: ActionFixtures.profile.ageYears, revised: []
        )
        #expect(runs.first?.detail == (try CanonicalJSON.encode(recalibrated.run.countingUnsettledRows())))
    }
}
