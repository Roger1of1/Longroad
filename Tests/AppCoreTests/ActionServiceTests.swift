import ActionEngine
import AgeEngine
import Foundation
import Ingestion
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// `ActionService` 的决定、粘性与安全降级、一次性校准（阶段 4b Task 16 规则 A、B）；收口闸的三处修正：回填窗上的校准（裁定 R-A25）、
/// 上不了屏的决定可替代（裁定 R-A26）、档案重建后新旧两个实例并发（原子追加）。内存库 + 假外部量，建 `ModelContainer` 的 suite 串行。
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

        let reader = ActionLineReader(store: harness.store, calendar: Fixture.calendar, language: .zhHans)
        let lines = await reader.lines(at: Fixture.at(day: 45, hour: 11))
        #expect(lines.now == ActionCopy.render(.easyDay, parameters: .none, variant: 0, language: .zhHans), "字幕读最新一条（替代决定）")
        #expect(lines.fromEvening == "", "D 没有晚窗：20:00 清空")

        // 之后同一周期再重算（急性仍在）：替代决定之后内容相同 → 不再追加。
        harness.clock.set(Fixture.at(day: 45, hour: 12))
        await harness.service.afterSettlement()
        #expect(try await ActionFixtures.decisions(harness.store).count == 2)
    }

    @Test("粘性判定：没有首条落重算的；内容相同不落；非降级的不同不落；急性激活且首条是 A / B / C 才落替代；上不了屏的首条由上得了屏的重算替代（R-A26）")
    func stickinessRule() throws {
        func decision(_ action: ActionID, acute: Bool, at hour: Double, text: String? = "x", masked: Bool = false) -> DailyActionDecision {
            DailyActionDecision(
                cycleID: "c1", dayIndex: 1, decidedAt: Fixture.at(day: 1, hour: hour), action: action, chosenSource: nil,
                parameters: .none, variant: 0, consolidatedAfter: nil, legacyText: text, morning: nil, evening: nil,
                evaluation: TriggerEvaluation(sources: [], notEvaluable: [], acuteActive: acute, countedDay: true, quantities: TriggerQuantities()),
                blocked: [], deviceInconsistent: false, engineVersion: ActionEngine.version, libraryTag: ActionEngine.libraryTag,
                supersedesDecidedAt: nil, maskedBySystemState: masked ? true : nil
            )
        }
        let walk = decision(.walk, acute: false, at: 7)
        #expect(ActionService.recordable(existing: nil, recomputed: walk) == walk)
        #expect(ActionService.recordable(existing: walk, recomputed: decision(.walk, acute: false, at: 9)) == nil, "时刻不同、内容相同")
        // 阶段 5 copy-en（裁定 R-P5-A4）：文字不再参与比较——1.0.0 旧事件存的中文与新决定的 nil 是同一内容，不落。
        #expect(
            ActionService.recordable(existing: decision(.walk, acute: false, at: 7, text: "今天走 25 分钟，够了"), recomputed: decision(.walk, acute: false, at: 9, text: nil)) == nil,
            "旧事件的文字与新决定的 nil 不算不同"
        )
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

        // 裁定 R-A26：上不了屏的首条由下一次上得了屏的重算替代，内容不同、相同都替代；仍上不了屏时照旧（只有安全降级追加）。
        let hidden = decision(.hold, acute: false, at: 14.5, text: nil, masked: true)
        let shown = try #require(ActionService.recordable(existing: hidden, recomputed: decision(.extraSleep, acute: false, at: 15)))
        #expect(shown.action == .extraSleep && shown.supersedesDecidedAt == hidden.decidedAt && !shown.isMasked)
        let same = try #require(ActionService.recordable(existing: hidden, recomputed: decision(.hold, acute: false, at: 15, text: nil)))
        #expect(same.supersedesDecidedAt == hidden.decidedAt && !same.isMasked, "内容相同也替代：替代的这条才是上屏的那条")
        #expect(ActionService.recordable(existing: hidden, recomputed: decision(.extraSleep, acute: false, at: 14.75, masked: true)) == nil)
        let hiddenWalk = decision(.walk, acute: false, at: 14.5, masked: true)
        let maskedDowngrade = try #require(
            ActionService.recordable(existing: hiddenWalk, recomputed: decision(.easyDay, acute: true, at: 14.75, masked: true))
        )
        #expect(maskedDowngrade.isMasked && maskedDowngrade.supersedesDecidedAt == hiddenWalk.decidedAt, "安全降级不变")
        #expect(
            ActionService.recordable(existing: shown, recomputed: decision(.bedtime, acute: false, at: 16)) == nil,
            "替代之后的那条上得了屏：照常受粘性保护"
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

    // MARK: - 收口闸：回填窗上的校准（裁定 R-A25）

    /// 首 60 天里每 10 天两天「昨日 4,400 步」（Y = 1.76 岁）：全结算时 θ₂ 取 2.0（同 `calibrationRunsBeforeTheDecisionOnTheDueDay`）。
    private static let lowStepDays: Set<Int> = Set(stride(from: 4, through: 54, by: 10)).union(stride(from: 5, through: 55, by: 10))

    /// 第 0…90 天、第 90 天 07:30 到期校准；第 `firstSettled` 天之前的日子没有结算（首次装机的 90 天回填只写周期、睡眠、Apple 日聚合与
    /// `engineRun`）。返回唯一的那条校准事件与存下的状态。
    private func calibrate(firstSettled: Int, lifeTable: LifeTable?) async throws -> (run: TriggerCalibrationRun, state: TriggerCalibrationState) {
        let harness = try ActionHarness(now: Fixture.at(day: 90, hour: 7.5), lifeTable: lifeTable)
        try await ActionFixtures.seed(harness.store, days: 0...90) { day, draft in
            if Self.lowStepDays.contains(day) { draft.steps = 4_400 }
            if day < firstSettled { draft.settle = false }
        }
        await harness.service.afterSettlement()
        let runs = try await harness.store.events(kind: AppCoreConstants.Action.calibrationEventKind)
        #expect(runs.count == 1)
        let run = try CanonicalJSON.decode(TriggerCalibrationRun.self, from: try #require(runs.first?.detail))
        return (run, await harness.service.calibrationState())
    }

    @Test("校准（裁定 R-A25）：首 60 天是回填来的（没有结算）→ 照样按引擎行校准：θ₂ 网格与全结算逐点相同，触发 3 用按结算同一纯函数重建的微生命计数")
    func backfilledWindowCalibratesFromEngineRows() async throws {
        let lifeTable = try LifeTable.bundled(region: "US")
        let settled = try await calibrate(firstSettled: 0, lifeTable: lifeTable)
        // 新用户：第 80 天装机，之前 80 天全是回填。
        let backfilled = try await calibrate(firstSettled: 80, lifeTable: lifeTable)
        #expect(backfilled.run.firstScoredDayIndex == 0 && backfilled.run.window == 0...59)
        #expect(backfilled.state.outcomes[.behaviorAge] == .calibrated && backfilled.state.thresholds.behaviorAgeYears == 2.0)
        #expect(
            backfilled.run.grid.filter { $0.source == .behaviorAge } == settled.run.grid.filter { $0.source == .behaviorAge },
            "触发 2 的输入（昨日步数 + 昨夜 TST）回填日都有：与全结算逐点相同"
        )
        let microlife = backfilled.run.grid.filter { $0.source == .microlifeDip }
        #expect(!microlife.isEmpty && microlife.allSatisfy { $0.countedDays >= ActionConstants.Calibration.minimumCountedDays })
        #expect(backfilled.state.outcomes[.microlifeDip] != .insufficientData)

        // 寿命表缺（年龄结算退回骨架）：回填日重建不了微生命，触发 3 保持规格值；触发 2 照样校准。
        let bare = try await calibrate(firstSettled: 80, lifeTable: nil)
        #expect(bare.state.outcomes[.behaviorAge] == .calibrated && bare.state.thresholds.behaviorAgeYears == 2.0)
        #expect(bare.state.outcomes[.microlifeDip] == .insufficientData)
        #expect(bare.state.thresholds.microlifeMargin == TriggerThresholds.spec.microlifeMargin)
    }

    @Test("R-A25 之前在回填窗上空跑过的校准（两个触发都 insufficientData、没有口径标记）不作数：下一次结算按新口径重跑一次、落一条带标记的事件；之后不再跑")
    func burnedCalibrationFromTheOldRuleRerunsOnce() async throws {
        let harness = try ActionHarness(now: Fixture.at(day: 90, hour: 7.5), lifeTable: try LifeTable.bundled(region: "US"))
        try await ActionFixtures.seed(harness.store, days: 0...90) { day, draft in
            if Self.lowStepDays.contains(day) { draft.steps = 4_400 }
            if day < 80 { draft.settle = false }
        }
        // 195d4ed 的那一次：没有一天计数，两个触发都保持规格值；事件与状态都落了。
        let burned = TriggerCalibrationRun(
            firstScoredDayIndex: 0, window: 0...59, grid: [], chosen: .spec,
            outcomes: [.behaviorAge: .insufficientData, .microlifeDip: .insufficientData]
        )
        try await harness.store.appendEvent(
            cycleID: "c80", kind: AppCoreConstants.Action.calibrationEventKind, detail: try CanonicalJSON.encode(burned),
            at: Fixture.at(day: 80, hour: 7.5)
        )
        harness.defaults.set(try CanonicalJSON.encode(burned.state), forKey: AppCoreConstants.Action.calibrationDefaultsKey)

        await harness.service.afterSettlement()
        let runs = try await harness.store.events(kind: AppCoreConstants.Action.calibrationEventKind)
        #expect(runs.count == 2)
        let rerun = try CanonicalJSON.decode(TriggerCalibrationRun.self, from: try #require(runs.last?.detail))
        #expect(rerun.countsUnsettledRows == true && rerun.outcomes[.behaviorAge] == .calibrated && rerun.chosen.behaviorAgeYears == 2.0)
        #expect(await harness.service.calibrationState() == rerun.state)

        harness.clock.advance(by: 3_600)
        await harness.service.afterSettlement()
        #expect(try await harness.store.events(kind: AppCoreConstants.Action.calibrationEventKind).count == 2, "新口径的这一次作数")
    }

    @Test("校准事件即状态的来源：状态键没有（被杀在落事件与存状态之间；或加密备份恢复——状态键不进备份、事件进）→ 照这个首个打分日的事件恢复，不重算、不再落；别的首个打分日的事件不算")
    func recordedCalibrationIsTheSourceOfState() async throws {
        let harness = try await harness(today: 60)
        // 与这份数据重算的结果（平常日：θ₂ = 1.5，calibrated）不同的一条已落事件：恢复只认它。
        let recorded = TriggerCalibrationRun(
            firstScoredDayIndex: 0, window: 0...59, grid: [], chosen: TriggerThresholds(behaviorAgeYears: 3.5, microlifeMargin: 2.0),
            outcomes: [.behaviorAge: .cappedAtStrictest, .microlifeDip: .cappedAtStrictest]
        )
        let elsewhere = TriggerCalibrationRun(
            firstScoredDayIndex: 7, window: 7...66, grid: [], chosen: TriggerThresholds(behaviorAgeYears: 3.0, microlifeMargin: 1.5),
            outcomes: [.behaviorAge: .calibrated, .microlifeDip: .calibrated]
        )
        for run in [elsewhere, recorded] {
            try await harness.store.appendEvent(
                cycleID: "c59", kind: AppCoreConstants.Action.calibrationEventKind, detail: try CanonicalJSON.encode(run),
                at: Fixture.at(day: 59, hour: 7.5)
            )
        }
        #expect(await harness.service.calibrationState() == .initial)

        await harness.service.afterSettlement()
        #expect(await harness.service.calibrationState() == recorded.state)
        #expect(try await harness.store.events(kind: AppCoreConstants.Action.calibrationEventKind).count == 2, "不再落")

        // 首个打分日变了（重新冷启动）且没有它的事件：照常校准、落一条。
        harness.fakes.setFirstScored(-5)
        harness.clock.advance(by: 3_600)
        await harness.service.afterSettlement()
        let runs = try await harness.store.events(kind: AppCoreConstants.Action.calibrationEventKind)
        #expect(runs.count == 3)
        let rerun = try CanonicalJSON.decode(TriggerCalibrationRun.self, from: try #require(runs.last?.detail))
        #expect(rerun.firstScoredDayIndex == -5)
        #expect(await harness.service.calibrationState() == rerun.state)
    }

    // MARK: - 收口闸：上不了屏的决定（裁定 R-A26）

    @Test("临时结算时的决定上不了屏（字幕是「等待 WHOOP 打分」）→ 不受粘性保护：15:00 打分到了（修正），重算的 C 替代它，今晚 20:00 起出 C 的晚间行；之后的修正照常粘住")
    func provisionalDecisionIsReplacedOnceScored() async throws {
        // 第 45 天 14:30 临时结算（睡眠未打分，TST 缺）→ C 判不出 → E。
        let harness = try ActionHarness(now: Fixture.at(day: 45, hour: 14.5))
        try await ActionFixtures.seed(harness.store, days: 0...45) { day, draft in
            if day == 45 {
                draft.tst = nil
                draft.need = 8 * 3_600
                draft.isProvisional = true
                draft.settledHour = 14.5
            }
        }
        await harness.service.afterSettlement()
        let first = try #require(try await ActionFixtures.decisions(harness.store).first)
        #expect(first.action == .hold && first.isMasked)

        // 15:00 打分到了：TST 7 h、需求 8 h → 欠 60 分钟 → C。
        harness.clock.set(Fixture.at(day: 45, hour: 15))
        var scored = ActionFixtures.Day()
        scored.need = 8 * 3_600
        scored.revision = 60
        scored.settledHour = 15
        try await ActionFixtures.seedDay(harness.store, day: 45, dayIndex: 45, draft: scored, isLast: true)
        await harness.service.afterSettlement()
        let decisions = try await ActionFixtures.decisions(harness.store)
        #expect(decisions.count == 2)
        let replacement = try #require(decisions.last)
        #expect(replacement.action == .extraSleep && replacement.parameters.extraSleepMinutes == 60)
        #expect(replacement.supersedesDecidedAt == first.decidedAt && !replacement.isMasked)

        let reader = ActionLineReader(store: harness.store, calendar: Fixture.calendar, language: .zhHans)
        let lines = await reader.lines(at: Fixture.at(day: 45, hour: 20.5))
        #expect(lines.now == replacement.text(.zhHans) && lines.fromEvening == replacement.text(.zhHans), "今晚 20:00 起是 C")

        // 16:00 再修正：需求只剩 7 h 10 min（C 不再成立）→ 重算 E；替代之后的 C 上得了屏，照常粘住。
        harness.clock.set(Fixture.at(day: 45, hour: 16))
        var corrected = ActionFixtures.Day()
        corrected.need = 7 * 3_600 + 600
        corrected.revision = 120
        corrected.settledHour = 16
        try await ActionFixtures.seedDay(harness.store, day: 45, dayIndex: 45, draft: corrected, isLast: true)
        await harness.service.afterSettlement()
        #expect(try await ActionFixtures.decisions(harness.store) == decisions)
    }

    @Test("需要重新连接 WHOOP 时的决定同样上不了屏：连上之后的下一次结算替代它（内容相同也替代，替代的这条不再带「上不了屏」）")
    func decisionUnderReauthIsReplacedAfterReconnect() async throws {
        let harness = try await harness(today: 45) { day, draft in
            if day == 45 { draft.need = 8 * 3_600 }
        }
        try await harness.store.setWhoopReauthorizationNeeded(true)
        await harness.service.afterSettlement()
        let first = try #require(try await ActionFixtures.decisions(harness.store).first)
        #expect(first.action == .extraSleep && first.isMasked)
        harness.clock.advance(by: 1_800)
        await harness.service.afterSettlement()
        #expect(try await ActionFixtures.decisions(harness.store).count == 1, "仍要重连：不替代")

        try await harness.store.setWhoopReauthorizationNeeded(false)
        harness.clock.advance(by: 1_800)
        await harness.service.afterSettlement()
        let decisions = try await ActionFixtures.decisions(harness.store)
        #expect(decisions.count == 2)
        let replacement = try #require(decisions.last)
        #expect(ActionService.sameOutcome(replacement, first) && !replacement.isMasked && replacement.supersedesDecidedAt == first.decidedAt)
        harness.clock.advance(by: 1_800)
        await harness.service.afterSettlement()
        #expect(try await ActionFixtures.decisions(harness.store).count == 2, "上得了屏之后同内容不再追加")
    }

    @Test("R-A26 修订：一整天都上不了屏、从没被替代的决定不算投放——次日的冷却与措辞轮换不数它，也不判采纳")
    func neverReplacedMaskedDecisionIsNotDelivered() async throws {
        // 第 43、44、45 天都欠 60 分钟（C 成立）；第 44 天整天要重连 WHOOP：那天的 C 上不了屏，也没有上得了屏的结算来替代它。
        let harness = try await harness(today: 42)
        func advance(to day: Int, needsReauth: Bool) async throws {
            var draft = ActionFixtures.Day()
            draft.need = 8 * 3_600
            try await ActionFixtures.seedDay(harness.store, day: day, dayIndex: day, draft: draft, isLast: true)
            var previous = ActionFixtures.Day()
            if day - 1 >= 43 { previous.need = 8 * 3_600 }
            try await ActionFixtures.closeCycle(harness.store, day: day - 1, draft: previous)
            try await harness.store.setWhoopReauthorizationNeeded(needsReauth)
            harness.clock.set(Fixture.at(day: day, hour: 7.5))
            await harness.service.afterSettlement()
        }
        try await advance(to: 43, needsReauth: false)
        try await advance(to: 44, needsReauth: true)
        harness.clock.advance(by: 6 * 3_600)
        await harness.service.afterSettlement()   // 当天再结算一次：仍要重连，不替代
        try await advance(to: 45, needsReauth: false)

        let decisions = try await ActionFixtures.decisions(harness.store)
        #expect(decisions.map(\.cycleID) == ["c43", "c44", "c45"], "第 44 天那条从没被替代")
        let delivered = decisions[0]
        let masked = decisions[1]
        let today = decisions[2]
        #expect(delivered.action == .extraSleep && delivered.isIssued && delivered.variant == 0)
        #expect(masked.action == .extraSleep && masked.isMasked && masked.morning != nil && !masked.isIssued && masked.issued == nil)
        // 冷却只数已投放：第 43 天投放了、第 44 天没有 → 不是「连续两天」，C 照出；措辞接第 43 天的轮换（0 → 1），不是再往后一格。
        #expect(today.action == .extraSleep && !today.isMasked)
        #expect(!today.blocked.contains { $0.action == .extraSleep }, "第 44 天那条若算投放，这里被 cooldownConsecutive 挡下")
        #expect(today.variant == 1)
        // 采纳：第 43 天的 C 在第 44 天结算后判；第 44 天那条窗口也已关（第 45 天有了结算）却不判——与 E 一样没有窗口。
        #expect(try await ActionFixtures.adoptions(harness.store).map(\.cycleID) == ["c43"])
        harness.clock.advance(by: 3_600)
        await harness.service.afterSettlement()
        #expect(try await ActionFixtures.adoptions(harness.store).map(\.cycleID) == ["c43"], "重跑也不判")
    }

    // MARK: - 收口闸：两个实例并发（档案重建后新旧服务并存）

    @Test("两个实例并发结算后：同一周期恰好一条决定")
    func twoInstancesWriteOneDecisionPerCycle() async throws {
        let harness = try await harness(today: 45) { day, draft in
            if day == 45 { draft.need = 8 * 3_600 }
        }
        let other = harness.secondInstance()
        async let first: Void = harness.service.afterSettlement()
        async let second: Void = other.afterSettlement()
        _ = await (first, second)
        let decisions = try await ActionFixtures.decisions(harness.store)
        #expect(decisions.count == 1)
        #expect(decisions.first?.action == .extraSleep)
    }

    @Test("两个实例并发：窗口已关的决定恰好一条采纳；到期校准恰好一条事件；今天恰好一条决定")
    func twoInstancesJudgeAndCalibrateOnce() async throws {
        // 第 59 天 C（欠 60 分钟）；第 60 天的主睡眠落库、结算后 C 的窗口已关，同时校准到期（第 60 天 = 首个打分日 + 60）。
        let harness = try await harness(today: 59) { day, draft in
            if day == 59 { draft.need = 8 * 3_600 }
        }
        await harness.service.afterSettlement()
        #expect(try await ActionFixtures.decisions(harness.store).map(\.action) == [.extraSleep])
        try await ActionFixtures.seedDay(harness.store, day: 60, dayIndex: 60, draft: ActionFixtures.Day(), isLast: true)
        var previous = ActionFixtures.Day()
        previous.need = 8 * 3_600
        try await ActionFixtures.closeCycle(harness.store, day: 59, draft: previous)
        harness.clock.set(Fixture.at(day: 60, hour: 7.5))

        let other = harness.secondInstance()
        async let first: Void = harness.service.afterSettlement()
        async let second: Void = other.afterSettlement()
        _ = await (first, second)

        let adoptions = try await ActionFixtures.adoptions(harness.store)
        #expect(adoptions.count == 1 && adoptions.first?.cycleID == "c59")
        #expect(try await harness.store.events(kind: AppCoreConstants.Action.calibrationEventKind).count == 1)
        #expect(await harness.service.calibrationState() == other.calibrationState())
        #expect(try await ActionFixtures.decisions(harness.store).filter { $0.cycleID == "c60" }.count == 1)
    }
}
