import ActionEngine
import Foundation
import Ingestion
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// `ActionService` 的决定、粘性与安全降级、一次性校准（阶段 4b Task 16 规则 A、B）。内存库 + 假外部量，建 `ModelContainer` 的 suite 串行。
@Suite("动作服务：决定、粘性、校准（阶段 4b Task 16）", .serialized)
struct ActionServiceTests {

    /// 第 0…`today` 天的平常日（首个打分日 = 第 0 天 = 下标 0），`configure` 按天改；时钟拨到第 `today` 天 07:30。
    private func harness(today: Int, configure: (Int, inout ActionFixtures.Day) -> Void = { _, _ in }) async throws -> ActionHarness {
        let harness = try ActionHarness(now: Fixture.at(day: today, hour: 7.5))
        try await ActionFixtures.seed(harness.store, days: 0...today, configure: configure)
        return harness
    }

    /// 与服务同一份库数据、同一套上下文的纯函数结果（首个打分日 0、规格阈值、无改标、无投放历史）。
    private func expectedDecision(_ harness: ActionHarness, today: Int) async throws -> DailyActionDecision {
        let store = harness.store
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        let recoveries = try await store.recoveries(forCycles: cycles.map(\.cycleID))
        let outputs = try await store.events(kind: EngineService.engineRunEventKind).map {
            try JSONDecoder().decode(DailyEngineOutput.self, from: $0.detail)
        }
        let days = ActionInputsBuilder.days(
            settlements: try await store.settlements(from: .distantPast, to: .distantFuture), engineRuns: outputs, cycles: cycles,
            sleeps: try await store.sleeps(from: .distantPast, to: .distantFuture), recoveries: recoveries,
            appleDailies: try await store.appleDailies(from: .distantPast, to: .distantFuture), relabels: [:]
        )
        let todayDay = try #require(days.last)
        #expect(todayDay.dayIndex == today)
        return ActionSelector.decideDay(DayDecisionInputs(
            today: todayDay, history: days.filter { $0.dayIndex < today && $0.dayIndex >= today - 60 }, issued: [],
            yesterdayDecision: nil, yesterdayAdoption: nil,
            context: TriggerContext(
                ageYears: 40, daysSinceFirstScored: today, scoredNights: today + 1, hrvNights: today + 1, thresholds: .spec,
                revisedTransientDays: []
            ),
            deviceInconsistent: false, decidedAt: harness.clock.now, calendar: Fixture.calendar
        ))
    }

    @Test("结算后落一条 actionDecision，detail 解得开且 == 同输入的纯函数结果")
    func settlementRecordsOneDecisionEqualToPureFunction() async throws {
        // 第 45 天（冷启动已过 42 天）：睡眠需求 8 h、TST 7 h → 欠 60 分钟 → C「多睡 60 分钟」。
        let harness = try await harness(today: 45) { day, draft in
            if day == 45 { draft.need = 8 * 3_600 }
        }
        await harness.service.afterSettlement()

        let events = try await harness.store.events(kind: AppCoreConstants.Action.decisionEventKind)
        #expect(events.count == 1)
        #expect(events.first?.cycleID == "c45")
        let decision = try CanonicalJSON.decode(DailyActionDecision.self, from: try #require(events.first?.detail))
        #expect(decision == (try await expectedDecision(harness, today: 45)))
        #expect(decision.action == .extraSleep && decision.parameters.extraSleepMinutes == 60)
        #expect(decision.morning != nil && decision.evening != nil, "07:30 决定：早窗 + 晚窗")
        #expect(decision.engineVersion == ActionEngine.version && decision.libraryTag == ActionEngine.libraryTag)
    }

    @Test("同周期同输入重结算不追加")
    func resettlingWithSameInputsAppendsNothing() async throws {
        let harness = try await harness(today: 45) { day, draft in
            if day == 45 { draft.need = 8 * 3_600 }
        }
        await harness.service.afterSettlement()
        harness.clock.advance(by: 3_600)
        await harness.service.afterSettlement()
        harness.clock.advance(by: 5 * 3_600)
        await harness.service.afterSettlement()
        #expect(try await ActionFixtures.decisions(harness.store).count == 1)
    }

    @Test("修正后动作变了但不是安全降级 → 保持首条、不追加")
    func correctionThatIsNotADowngradeKeepsFirstDecision() async throws {
        let harness = try await harness(today: 45) { day, draft in
            if day == 45 { draft.need = 8 * 3_600 }
        }
        await harness.service.afterSettlement()
        let first = try #require(try await ActionFixtures.decisions(harness.store).first)
        #expect(first.action == .extraSleep)

        // 09:00 修正：WHOOP 重算后睡眠需求只有 7 h 10 min（欠 10 分钟，C 不再成立）→ 重算得 E。不是急性、首条不回头改。
        harness.clock.set(Fixture.at(day: 45, hour: 9))
        var corrected = ActionFixtures.Day()
        corrected.need = 7 * 3_600 + 600
        corrected.revision = 60
        corrected.settledHour = 9
        try await ActionFixtures.seedDay(harness.store, day: 45, dayIndex: 45, draft: corrected, isLast: true)
        #expect((try await expectedDecision(harness, today: 45)).action == .hold, "前提：修正后的输入单独决定是 E")

        await harness.service.afterSettlement()
        let decisions = try await ActionFixtures.decisions(harness.store)
        #expect(decisions == [first], "保持首条、不追加")
    }

    @Test("修正后急性激活、首条是 A → 追加替代决定（supersedesDecidedAt = 首条时刻），字幕读最新一条")
    func acuteCorrectionSupersedesWalk() async throws {
        // 第 45 天的引擎输出带步数行为下降 → A「走 25 分钟」（打分夜 < 90）。
        let harness = try await harness(today: 45) { day, draft in
            if day == 45 { draft.stepsDecline = true }
        }
        await harness.service.afterSettlement()
        let first = try #require(try await ActionFixtures.decisions(harness.store).first)
        #expect(first.action == .walk && first.parameters.walkMinutes == 25)

        // 10:00 同一周期重跑：当夜转急性黄，SWC 带下（D 自己的来源）。急性激活只留 D → 追加替代决定。
        harness.clock.set(Fixture.at(day: 45, hour: 10))
        var acute = ActionFixtures.Day()
        acute.stepsDecline = true
        acute.yellow = true
        acute.band = .below
        acute.settledHour = 10
        try await ActionFixtures.seedDay(harness.store, day: 45, dayIndex: 45, draft: acute, isLast: true)
        await harness.service.afterSettlement()

        let decisions = try await ActionFixtures.decisions(harness.store)
        #expect(decisions.count == 2)
        let replacement = try #require(decisions.last)
        #expect(replacement.action == .easyDay)
        #expect(replacement.cycleID == "c45")
        #expect(replacement.supersedesDecidedAt == first.decidedAt)
        #expect(replacement.decidedAt == Fixture.at(day: 45, hour: 10))
        #expect(replacement.blocked.contains { $0.action == .walk && $0.reason == .acuteRestriction })

        let reader = ActionLineReader(store: harness.store, calendar: Fixture.calendar)
        let lines = await reader.lines(at: Fixture.at(day: 45, hour: 11))
        #expect(lines.now == ActionCopy.render(.easyDay, parameters: .none, variant: 0), "字幕读最新一条（替代决定）")
        #expect(lines.fromEvening == "", "D 没有晚窗：20:00 清空")

        // 之后同一周期再重算（急性仍在）：替代决定之后内容相同 → 不再追加。
        harness.clock.set(Fixture.at(day: 45, hour: 12))
        await harness.service.afterSettlement()
        #expect(try await ActionFixtures.decisions(harness.store).count == 2)
    }

    @Test("粘性判定：没有首条落重算的；内容相同不落；非降级的不同不落；急性激活且首条是 A / B / C 才落替代")
    func stickinessRule() throws {
        func decision(_ action: ActionID, acute: Bool, at hour: Double, text: String? = "x") -> DailyActionDecision {
            DailyActionDecision(
                cycleID: "c1", dayIndex: 1, decidedAt: Fixture.at(day: 1, hour: hour), action: action, chosenSource: nil,
                parameters: .none, variant: 0, consolidatedAfter: nil, text: text, morning: nil, evening: nil,
                evaluation: TriggerEvaluation(sources: [], notEvaluable: [], acuteActive: acute, countedDay: true, quantities: TriggerQuantities()),
                blocked: [], deviceInconsistent: false, engineVersion: ActionEngine.version, libraryTag: ActionEngine.libraryTag,
                supersedesDecidedAt: nil
            )
        }
        let walk = decision(.walk, acute: false, at: 7)
        #expect(ActionService.recordable(existing: nil, recomputed: walk) == walk)
        #expect(ActionService.recordable(existing: walk, recomputed: decision(.walk, acute: false, at: 9)) == nil, "时刻不同、内容相同")
        #expect(ActionService.recordable(existing: walk, recomputed: decision(.bedtime, acute: false, at: 9)) == nil, "非降级的不同")
        let downgrade = try #require(ActionService.recordable(existing: walk, recomputed: decision(.hold, acute: true, at: 9, text: nil)))
        #expect(downgrade.action == .hold && downgrade.supersedesDecidedAt == walk.decidedAt)
        for action in [ActionID.bedtime, .extraSleep] {
            #expect(ActionService.recordable(existing: decision(action, acute: false, at: 7), recomputed: decision(.easyDay, acute: true, at: 9)) != nil)
        }
        #expect(
            ActionService.recordable(existing: decision(.easyDay, acute: false, at: 7), recomputed: decision(.hold, acute: true, at: 9, text: nil)) == nil,
            "首条 D 本来就在急性允许的集合里"
        )
    }

    @Test("校准：到期那次结算先校准再决定（当天就用新阈值）；状态存 App Group、落一条事件")
    func calibrationRunsBeforeTheDecisionOnTheDueDay() async throws {
        // 首 60 天里每 10 天有两天「昨日 4,400 步」（Y = 1.76 岁 ≥ 1.5）：θ₂ = 1.5 时 6 次 / 59 计数日超目标，2.0 时 0 次 → 取 2.0。
        // 第 59、60 天连着两天 Y = 1.76：规格值下今天触发 2 成立（A），校准后不成立（E）。
        let lowStepDays: Set<Int> = Set(stride(from: 4, through: 54, by: 10)).union(stride(from: 5, through: 55, by: 10)).union([58, 59])
        let harness = try await harness(today: 60) { day, draft in
            if lowStepDays.contains(day) { draft.steps = 4_400 }
        }
        #expect(await harness.service.calibrationState() == .initial)

        await harness.service.afterSettlement()

        let runs = try await harness.store.events(kind: AppCoreConstants.Action.calibrationEventKind)
        #expect(runs.count == 1)
        let run = try CanonicalJSON.decode(TriggerCalibrationRun.self, from: try #require(runs.first?.detail))
        #expect(run.firstScoredDayIndex == 0 && run.window == 0...59)
        #expect(run.chosen.behaviorAgeYears == 2.0)
        #expect(run.outcomes[.behaviorAge] == .calibrated)
        let state = await harness.service.calibrationState()
        #expect(state.firstScoredDayIndex == 0 && state.thresholds == run.chosen, "状态存 App Group")

        let decision = try #require(try await ActionFixtures.decisions(harness.store).first)
        #expect(isApproximatelyEqual(decision.evaluation.quantities.behaviorTableYears ?? 0, 1.76, tolerance: 1e-9))
        #expect(!decision.evaluation.sources.contains(.behaviorAge), "当天就用校准后的 θ₂ = 2.0")
        #expect(decision.action == .hold)

        // 同一首个打分日不重跑。
        harness.clock.advance(by: 3_600)
        await harness.service.afterSettlement()
        #expect(try await harness.store.events(kind: AppCoreConstants.Action.calibrationEventKind).count == 1)
    }

    @Test("校准前（同一份数据只到第 59 天）：规格阈值下同样的 Y 连续两天即触发 2 → A（对照上一条）")
    func specThresholdFiresBeforeCalibration() async throws {
        let harness = try await harness(today: 59) { day, draft in
            if [57, 58].contains(day) { draft.steps = 4_400 }
        }
        await harness.service.afterSettlement()
        let decision = try #require(try await ActionFixtures.decisions(harness.store).first)
        #expect(decision.evaluation.sources.contains(.behaviorAge))
        #expect(decision.action == .walk)
        #expect(try await harness.store.events(kind: AppCoreConstants.Action.calibrationEventKind).isEmpty, "第 59 天不到期")
    }

    @Test("冷启动：首个打分日未知时按第 0 天（A / B / C 都不开放），只出 E")
    func unknownFirstScoredDayKeepsColdStartClosed() async throws {
        let harness = try await harness(today: 45) { day, draft in
            if day == 45 { draft.need = 8 * 3_600 }
        }
        harness.fakes.setFirstScored(nil)
        await harness.service.afterSettlement()
        let decision = try #require(try await ActionFixtures.decisions(harness.store).first)
        #expect(decision.action == .hold)
        #expect(decision.blocked.contains { $0.action == .extraSleep && $0.reason == .coldStart })
    }
}
