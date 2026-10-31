import ActionEngine
import AgeEngine
import Foundation
import Ingestion
import Insights
import ModelEngine
import SceneEngine
import Storage
import Synchronization
import Testing
import VitalsCore
@testable import AppCore

/// `InsightsService`（阶段 7 Task 19）：补齐当天的报告（动作行、数据说明）、升版后按库重算历史报告并标注、详情读口，以及触发中枢里的顺序与时限。
@Suite("InsightsService：补齐、升版重算、读口与触发中枢里的位置", .serialized)
struct InsightsServiceTests {

    /// 可拨的外部量：跨源状态、换设备时刻；`crossSource` 被调时顺手记下「那一刻库里有没有动作决定 / 场景快照」（触发中枢的顺序测试用）。
    final class Sources: Sendable {
        struct Observation: Equatable {
            let decisions: Int
            let snapshots: Bool
        }

        private let state = Mutex<(inconsistent: Bool, changes: [Date], hang: Bool, observations: [Observation])>((false, [], false, []))
        private let store: VitalsStore

        init(store: VitalsStore) { self.store = store }

        func set(inconsistent: Bool = false, changes: [Date] = [], hang: Bool = false) {
            state.withLock { $0 = (inconsistent, changes, hang, $0.observations) }
        }

        var observations: [Observation] { state.withLock { $0.observations } }

        var sources: InsightsSources {
            InsightsSources(
                relabels: { [:] },
                crossSource: {
                    let decisions = (try? await self.store.events(kind: AppCoreConstants.Action.decisionEventKind).count) ?? -1
                    let snapshots = ((try? await self.store.latestSceneSnapshot()) ?? nil) != nil
                    let (inconsistent, hang) = self.state.withLock { state in
                        state.observations.append(Observation(decisions: decisions, snapshots: snapshots))
                        return (state.inconsistent, state.hang)
                    }
                    if hang { try? await Task.sleep(for: .seconds(30)) }
                    let state: CrossSourceRHRState = inconsistent
                        ? .shifted(since: "2026-02-20", offset: 4, band: -1...9, recentMedian: 12)
                        : .consistent(offset: 4, band: -1...9)
                    return CrossSourceRHRStatus(latestDate: nil, recentDifferences: [], state: state, unusualOffset: false)
                },
                hardwareChanges: { self.state.withLock { $0.changes } }
            )
        }
    }

    private static let oldVersions = EngineVersions(
        model: "0.0.1", age: AgeEngine.version, scene: SceneEngine.version, action: "1.0.0", insights: Insights.version
    )

    /// 按库重建第 `day` 天的报告输入（`ActionFixtures` 的库）；`output` 给了就换掉引擎输出（行的标签随之）。
    private func inputs(
        _ store: VitalsStore, day: Int, generatedAt: Date, versions: EngineVersions, output: DailyEngineOutput? = nil
    ) async throws -> ReportInputs {
        let history = try await ReportHistory.load(store: store)
        let base = try #require(DailyReportAssembler.rebuiltInputs(
            cycleID: CycleID(ActionFixtures.cycleID(day)), history: history, settlementKind: .final, generatedAt: generatedAt,
            versions: versions, relabels: [:]
        ))
        guard let output else { return base }
        return ReportInputs(
            settlementKind: base.settlementKind, generatedAt: base.generatedAt, versions: base.versions,
            row: FeatureRow(
                cycle: ActionFixtures.cycle(day, draft: ActionFixtures.Day(), isOpen: day == 0), mainSleep: base.mainSleep,
                recovery: RecoveryRecord(
                    cycleID: output.cycleID, sleepID: SleepID("s\(day)"), scoreState: .scored, userCalibrating: false, restingHeartRate: 50,
                    hrvRMSSD: 60, spo2Percentage: nil, skinTempCelsius: nil, updatedAt: generatedAt
                ),
                labels: output.labels
            ),
            output: output, mainSleep: base.mainSleep, apple: base.apple, isAgeCalibrating: base.isAgeCalibrating,
            validHRVNights: base.validHRVNights, validNightsInWeek: base.validNightsInWeek
        )
    }

    private static func output(day: Int, dayIndex: Int, band: BandPosition, rolling: Double?) -> DailyEngineOutput {
        DailyEngineOutput(
            cycleID: CycleID(ActionFixtures.cycleID(day)), dayIndex: dayIndex, activeLayers: ActionFixtures.allLayers, labels: [],
            features: [:], baselineZ: [:], acute: .none, acuteIsYellow: false, cusumStatistic: 0, cusumIsRed: false, band: band,
            swcRolling7Mean: rolling, longTermFindings: [], behaviorFindings: [], degradations: []
        )
    }

    // MARK: - 补齐

    @Test("补齐：今天的动作行（最后一条决定）、数据说明（跨源偏了、28 天内换过设备）、动作版本；决定画面的字段不动；同内容不再落")
    func enrichmentAddsActionAndNotes() async throws {
        let store = try Fixture.makeStore()
        try await ActionFixtures.seed(store, days: -29...0) { day, draft in
            if day == 0 { draft.band = .below }
        }
        let now = Fixture.at(day: 0, hour: 8)
        let actions = ActionService(
            store: store, sources: FakeActionSources().sources, defaults: makeDefaults(), profile: ActionFixtures.profile, now: { now },
            calendar: Fixture.calendar
        )
        await actions.afterSettlement()
        let decision = try #require(try await ActionFixtures.decisions(store).last)
        let core = DailyReportBuilder.build(
            try await inputs(store, day: 0, generatedAt: Fixture.at(day: 0, hour: 7.5), versions: DailyReportAssembler.coreVersions)
        )
        try await DailyReportLog.append(core, at: Fixture.at(day: 0, hour: 7.5), store: store)

        let sources = Sources(store: store)
        sources.set(inconsistent: true, changes: [Fixture.at(day: -3, hour: 12), Fixture.at(day: -40, hour: 12)])
        let service = InsightsService(store: store, sources: sources.sources, preferences: makeDefaults(), now: { now })
        let report = try #require(await service.afterSettlement(cycleID: CycleID("c0")))
        #expect(report.action == InsightsInputsBuilder.actionLine(decision))
        #expect(report.action?.actionKey == ActionID.easyDay.rawValue && report.action?.parameter == nil)
        #expect(report.dataNotes == [
            DataNote(kind: .crossSourceShifted, value: 8, unit: .beatsPerMinute, since: LocalDay(year: 2026, month: 2, day: 20)),
            DataNote(kind: .deviceChanged, since: LocalDay(date: Fixture.at(day: -3, hour: 12), calendar: Fixture.calendar)),
        ])
        #expect(report.versions == InsightsService.currentVersions)
        #expect(report.haze == core.haze && report.confidence == core.confidence)
        #expect(report.readiness?.displayTier == core.readiness?.displayTier && report.readiness?.sustainedTier == core.readiness?.sustainedTier
            && report.readiness?.rawTier == core.readiness?.rawTier && report.readiness?.displayAdjustment == core.readiness?.displayAdjustment
            && report.readiness?.rolling7LnRMSSD == core.readiness?.rolling7LnRMSSD, "决定画面的字段不动（解释是补齐时换上的，T20）")
        #expect(report.generatedAt == core.generatedAt && report.revision == nil)
        #expect(await service.report(for: CycleID("c0")) == report)

        #expect(await service.afterSettlement(cycleID: CycleID("c0")) == report)
        #expect(try await store.events(kind: DailyReport.eventKind).count == 2, "核心一条 + 补齐一条；同内容不再落")
    }

    @Test("身体年龄的摘要（R-P7-E21）：结算行的显示整数 Δ 按 T7 的呈现类别分（|Δ| ≤ 4 持平、≤ −5 更年轻、≥ +5 偏老），区间与周序号照抄；校准中或没有显示整数 → nil；低置信项为空")
    func bodyAgeSummaryFromSettlement() throws {
        var settlement = try Fixture.settlement()
        #expect(InsightsInputsBuilder.bodyAge(settlement: settlement) == BodyAgeSummary(
            displayDelta: -3, interval: -4.5...(-1.5), presentation: .onParWithPeers, weekIndex: 320, lowConfidenceItems: []
        ))
        for (delta, presentation) in [(-4, BodyAgePresentation.onParWithPeers), (4, .onParWithPeers), (-5, .youngerThanPeers), (5, .olderThanPeers)] {
            settlement.ageDisplayDelta = delta
            #expect(InsightsInputsBuilder.bodyAge(settlement: settlement)?.presentation == presentation, "Δ \(delta)")
        }
        settlement.ageDisplayDelta = nil
        #expect(InsightsInputsBuilder.bodyAge(settlement: settlement) == nil)
        #expect(InsightsInputsBuilder.bodyAge(settlement: try Fixture.settlement(isCalibrating: true)) == nil)
    }

    @Test("身体年龄进报告、关闭时没有：补齐按这个周期的结算行填 bodyAge；关闭身体年龄 → 读口立刻不给、下一次补齐落一份 bodyAge 为 nil 的；再打开 → 又有（事件原样留着）")
    func bodyAgeFollowsOptOut() async throws {
        let store = try Fixture.makeStore()
        try await ActionFixtures.seed(store, days: -29...0)
        let core = DailyReportBuilder.build(
            try await inputs(store, day: 0, generatedAt: Fixture.at(day: 0, hour: 7.5), versions: DailyReportAssembler.coreVersions)
        )
        #expect(core.bodyAge == nil, "报告核心不带身体年龄（补齐才有）")
        try await DailyReportLog.append(core, at: Fixture.at(day: 0, hour: 7.5), store: store)
        let defaults = makeDefaults()
        let service = InsightsService(store: store, sources: Sources(store: store).sources, preferences: defaults, now: { Fixture.at(day: 0, hour: 8) })
        let expected = InsightsInputsBuilder.bodyAge(settlement: try #require(try await store.settlement(forCycle: CycleID("c0"))))
        #expect(expected?.presentation == .onParWithPeers)

        let enriched = try #require(await service.afterSettlement(cycleID: CycleID("c0")))
        #expect(enriched.bodyAge == expected)
        #expect(await service.report(for: CycleID("c0"))?.bodyAge == expected)

        AppPreferences(bodyAgeOptOut: true).save(to: defaults)
        #expect(await service.report(for: CycleID("c0"))?.bodyAge == nil, "关了读口立刻不给")
        let range = LocalDay(date: Fixture.at(day: -1, hour: 12), calendar: Fixture.calendar)...LocalDay(date: Fixture.at(day: 1, hour: 12), calendar: Fixture.calendar)
        #expect(await service.reports(days: range).allSatisfy { $0.bodyAge == nil })
        let events = try await store.events(kind: DailyReport.eventKind).count
        let optedOut = try #require(await service.afterSettlement(cycleID: CycleID("c0")))
        #expect(optedOut.bodyAge == nil)
        #expect(try await DailyReportLog.latest(store: store, cycleID: CycleID("c0"))?.bodyAge == nil, "补齐落下的那份也没有")
        #expect(try await store.events(kind: DailyReport.eventKind).count == events + 1)
        #expect(optedOut.readiness == enriched.readiness && optedOut.action == enriched.action, "只去掉身体年龄")

        AppPreferences(bodyAgeOptOut: false).save(to: defaults)
        #expect(await service.afterSettlement(cycleID: CycleID("c0"))?.bodyAge == expected, "再打开，下一次补齐又有")
    }

    @Test("补齐：这个周期没有报告（旧周期、报告核心没建成）→ nil、什么都不落")
    func noReportNoEnrichment() async throws {
        let store = try Fixture.makeStore()
        let service = InsightsService(store: store, sources: Sources(store: store).sources, preferences: makeDefaults(), now: { Date() })
        #expect(await service.afterSettlement(cycleID: CycleID("c0")) == nil)
        #expect(try await store.events(kind: DailyReport.eventKind).isEmpty)
    }

    /// 跨源状态（阶段 7 Task 5）。
    private static func crossSource(_ state: CrossSourceRHRState, unusual: Bool = false) -> CrossSourceRHRStatus {
        CrossSourceRHRStatus(latestDate: "2026-03-01", recentDifferences: [], state: state, unusualOffset: unusual)
    }

    private static func notes(_ status: CrossSourceRHRStatus?) -> [DataNote] {
        InsightsInputsBuilder.dataNotes(
            crossSource: status, hardwareChanges: [], day: LocalDay(year: 2026, month: 3, day: 1), calendar: Calendar.deterministic(offset: 0)
        )
    }

    @Test("数据说明 · 跨源学习期：learning → crossSourceLearning（不填日子）")
    func crossSourceLearning() {
        #expect(Self.notes(Self.crossSource(.learning(daysWithDifference: 12))) == [DataNote(kind: .crossSourceLearning)])
    }

    @Test("数据说明 · 跨源重学：relearning 按学习期说，since = 重学的第一天；日期解不开不填")
    func crossSourceRelearning() {
        #expect(Self.notes(Self.crossSource(.relearning(since: "2026-02-10")))
            == [DataNote(kind: .crossSourceLearning, since: LocalDay(year: 2026, month: 2, day: 10))])
        #expect(Self.notes(Self.crossSource(.relearning(since: "2026-02-30"))) == [DataNote(kind: .crossSourceLearning)])
    }

    @Test("数据说明 · 跨源偏了：shifted → crossSourceShifted，value = 近 14 天中位差 − 学到的偏移（bpm），since = 成立的第一天")
    func crossSourceShifted() {
        let status = Self.crossSource(.shifted(since: "2026-02-15", offset: 5, band: 0...10, recentMedian: 13.5))
        #expect(Self.notes(status) == [
            DataNote(kind: .crossSourceShifted, value: 8.5, unit: .beatsPerMinute, since: LocalDay(year: 2026, month: 2, day: 15)),
        ])
        #expect(status.suppressesRHRAlerts)
    }

    @Test("数据说明 · 跨源一致 → 不说；偏移不寻常 → 另加 crossSourceUnusualOffset（value = 学到的偏移），与偏了可以同时出现")
    func crossSourceUnusualOffset() {
        #expect(Self.notes(Self.crossSource(.consistent(offset: 4, band: -1...9))).isEmpty)
        #expect(Self.notes(Self.crossSource(.consistent(offset: 28, band: 23...33), unusual: true))
            == [DataNote(kind: .crossSourceUnusualOffset, value: 28, unit: .beatsPerMinute)])
        #expect(Self.notes(Self.crossSource(.shifted(since: "2026-02-15", offset: 28, band: 23...33, recentMedian: 40), unusual: true)) == [
            DataNote(kind: .crossSourceShifted, value: 12, unit: .beatsPerMinute, since: LocalDay(year: 2026, month: 2, day: 15)),
            DataNote(kind: .crossSourceUnusualOffset, value: 28, unit: .beatsPerMinute),
        ])
        #expect(Self.notes(nil).isEmpty, "读不到跨源状态 → 不说")
    }

    @Test("数据说明：跨源一致、没换设备 → 空；换设备早于 28 天 → 不说；恰在第 28 天 → 说")
    func dataNotesWindow() {
        let day = LocalDay(year: 2026, month: 3, day: 1)
        let calendar = Calendar.deterministic(offset: 0)
        func at(_ local: LocalDay) -> Date { Date(timeIntervalSince1970: TimeInterval(local.dayNumber) * 86_400 + 3_600) }
        #expect(InsightsInputsBuilder.dataNotes(crossSource: nil, hardwareChanges: [], day: day, calendar: calendar).isEmpty)
        #expect(InsightsInputsBuilder.dataNotes(
            crossSource: CrossSourceRHRStatus(
                latestDate: nil, recentDifferences: [], state: .consistent(offset: 4, band: -1...9), unusualOffset: false
            ),
            hardwareChanges: [at(day.adding(days: -28))], day: day, calendar: calendar
        ).isEmpty)
        #expect(InsightsInputsBuilder.dataNotes(crossSource: nil, hardwareChanges: [at(day.adding(days: -27))], day: day, calendar: calendar)
            == [DataNote(kind: .deviceChanged, since: day.adding(days: -27))])
    }

    // MARK: - 升版重算

    @Test("解释（T20）：补齐按此刻的显示档换上解释——没导入 journal 时 Care 日没有明显原因；前一周期 journal 答了饮酒 → 「记下了饮酒」；打卡 1、2 经 refreshExplanation 进来且排在饮酒前面；档不动")
    func enrichmentExplainsReadiness() async throws {
        let store = try Fixture.makeStore()
        try await ActionFixtures.seed(store, days: -29...0)
        let built = DailyReportBuilder.build(try await inputs(
            store, day: 0, generatedAt: Fixture.at(day: 0, hour: 7.5), versions: DailyReportAssembler.coreVersions,
            output: Self.output(day: 0, dayIndex: 29, band: .below, rolling: 4.0)
        ))
        let base = try #require(built.readiness)
        let care = ReadinessSummary(
            displayTier: .care, sustainedTier: .care, rawTier: .care, displayAdjustment: nil, bandPosition: nil,
            rolling7LnRMSSD: base.rolling7LnRMSSD, band: nil, contributors: [], driver: .noClearDriver, tierChange: nil
        )
        let core = built.revised(readiness: care, haze: built.haze, confidence: built.confidence, revision: nil)
        try await DailyReportLog.append(core, at: Fixture.at(day: 0, hour: 7.5), store: store)
        let service = InsightsService(
            store: store, sources: Sources(store: store).sources, preferences: makeDefaults(), now: { Fixture.at(day: 0, hour: 8) }
        )

        // 每夜都一样的库：测到的信号没有一个偏离 ≥ 1。
        let plain = try #require(await service.afterSettlement(cycleID: CycleID("c0")))
        #expect(plain.displayTier == .care)
        #expect(plain.readiness?.contributors == [] && plain.readiness?.driver == .noClearDriver, "没导入 journal：饮酒永不出现")

        let yesterday = ActionFixtures.cycle(-1, draft: ActionFixtures.Day(), isOpen: false)
        _ = try await store.importEnvelope(ExportEnvelope(
            schemaVersion: VitalsSchema.schema.version.major, engineVersion: "", exportedAt: Fixture.day0,
            observations: [], settlements: [], events: [],
            journalTags: [ExportEnvelope.JournalTag(
                cycleStart: yesterday.start, cycleEnd: yesterday.start.addingTimeInterval(86_400), question: "Have any alcoholic drinks?",
                answeredYes: true, notes: ""
            )]
        ))
        let drank = try #require(await service.afterSettlement(cycleID: CycleID("c0")))
        #expect(drank.displayTier == .care)
        #expect(drank.readiness?.contributors.map(\.signal) == [.loggedAlcohol])
        #expect(drank.readiness?.contributors.first?.evidence == .logged && drank.readiness?.driver == .contributors)

        let feel = FeelCheckInService(store: store, labels: nil, calendar: Fixture.calendar, insights: service)
        _ = try await feel.record(feel: 2, energy: nil, entry: .app, exposure: nil, at: Fixture.at(day: 0, hour: 9))
        let latest = try #require(try await DailyReportLog.latest(store: store, cycleID: CycleID("c0")))
        #expect(latest.feel?.latest.feel == 2)
        #expect(latest.readiness?.contributors.map(\.signal) == [.feelCheckIn], "记下的至多一条，按声明顺序打卡在前")
        #expect(latest.displayTier == .care)
    }

    /// 旧引擎算的第 `day` 天报告（带上 → Go），带着旧的补齐字段。
    private func oldReport(_ store: VitalsStore, day: Int) async throws -> DailyReport {
        DailyReportBuilder.build(try await inputs(
            store, day: day, generatedAt: Fixture.at(day: day, hour: 7.5), versions: Self.oldVersions,
            output: Self.output(day: day, dayIndex: day + 29, band: .above, rolling: 4.3)
        )).enriched(bodyAge: nil, action: ActionLineFact(actionKey: "E", variant: 0, sourceKey: nil, parameter: nil, basisDays: nil),
                    feel: nil, dataNotes: [DataNote(kind: .deviceChanged)], actionVersion: "1.0.0")
    }

    @Test("升版：旧版本的历史报告按库重算、全部带 engineUpgraded；上过屏的档粘住，没上过屏的换成新档；同一进程只查一次；查完在 App Group 记下版本，之后的进程不再整表读（风险名单审查第 7 条）")
    func engineUpgradeRecomputesHistory() async throws {
        let store = try Fixture.makeStore()
        try await ActionFixtures.seed(store, days: -29...0)
        // 旧引擎：第 −3…−1 天带上（Go），第 −2 天上过屏。
        for day in -3 ... -1 {
            let settledAt = Fixture.at(day: day, hour: 7.5)
            let old = try await oldReport(store, day: day)
            #expect(old.displayTier == .go)
            try await DailyReportLog.append(old, at: settledAt, store: store)
            if day == -2 { try await DailyReportLog.markShown(old, at: settledAt.addingTimeInterval(60), store: store) }
        }
        // 新引擎的全量重放：每天的 engineRun 重写（带下）。
        let upgradeAt = Fixture.at(day: 0, hour: 7.4)
        for day in -29...0 {
            try await store.appendEvent(
                cycleID: ActionFixtures.cycleID(day), kind: EngineService.engineRunEventKind,
                detail: try JSONEncoder().encode(Self.output(day: day, dayIndex: day + 29, band: .below, rolling: 4.0)), at: upgradeAt
            )
        }
        let today = DailyReportBuilder.build(
            try await inputs(store, day: 0, generatedAt: Fixture.at(day: 0, hour: 7.5), versions: DailyReportAssembler.coreVersions)
        )
        try await DailyReportLog.append(today, at: Fixture.at(day: 0, hour: 7.5), store: store)

        let now = Fixture.at(day: 0, hour: 8)
        let defaults = makeDefaults()
        #expect(defaults.data(forKey: AppCoreConstants.Reports.historyCheckedDefaultsKey) == nil)
        let service = InsightsService(store: store, sources: Sources(store: store).sources, preferences: defaults, now: { now })
        _ = await service.afterSettlement(cycleID: CycleID("c0"))
        #expect(
            defaults.data(forKey: AppCoreConstants.Reports.historyCheckedDefaultsKey) == InsightsService.historyMarker(InsightsService.currentVersions),
            "查完记下当前的三个版本"
        )

        for day in -3 ... -1 {
            let report = try #require(try await DailyReportLog.latest(store: store, cycleID: CycleID(ActionFixtures.cycleID(day))))
            #expect(report.versions == InsightsService.currentVersions)
            #expect(report.readiness?.sustainedTier == .care)
            #expect(report.action?.actionKey == "E" && report.dataNotes == [DataNote(kind: .deviceChanged)], "补齐的字段沿用旧报告")
            if day == -2 {
                #expect(report.displayTier == .go)
                #expect(report.revision == ReportRevision(shownTier: .go, recomputedTier: .care, reason: .engineUpgraded, at: now))
            } else {
                #expect(report.displayTier == .care)
                #expect(report.revision == ReportRevision(shownTier: nil, recomputedTier: .care, reason: .engineUpgraded, at: now))
            }
            // 解释（T20）按日升序重给：之前的显示档用刚写下的（第 −3 天已是 Care），不是旧报告的 Go。
            let expectedChange: TierChange? = switch day {
            case -2: TierChange(from: .care, to: .go, evaluableDaysHeld: 1)
            case -1: TierChange(from: .go, to: .care, evaluableDaysHeld: 1)
            default: nil
            }
            #expect(report.readiness?.tierChange == expectedChange, "第 \(day) 天")
        }
        let count = try await store.events(kind: DailyReport.eventKind).count
        #expect(count == 3 + 1 + 3 + 1, "旧 3 + 今天核心 1 + 重算 3 + 今天补齐 1（今天是进行中的周期、没有档，重算后的重给解释不落）")
        _ = await service.afterSettlement(cycleID: CycleID("c0"))
        let fresh = InsightsService(store: store, sources: Sources(store: store).sources, preferences: makeDefaults(), now: { now })
        _ = await fresh.afterSettlement(cycleID: CycleID("c0"))
        #expect(try await store.events(kind: DailyReport.eventKind).count == count, "重算过的已是当前版本，不再重算")

        // 记号是当前版本 → 下一个进程不查：此后才出现的旧版本报告（第 −4 天）不动；记号没了（导入备份清掉）→ 再查一次、重算它。
        let straggler = try await oldReport(store, day: -4)
        try await DailyReportLog.append(straggler, at: Fixture.at(day: -4, hour: 7.5), store: store)
        let nextLaunch = InsightsService(store: store, sources: Sources(store: store).sources, preferences: defaults, now: { now })
        _ = await nextLaunch.afterSettlement(cycleID: CycleID("c0"))
        #expect(try await DailyReportLog.latest(store: store, cycleID: CycleID(ActionFixtures.cycleID(-4)))?.versions == Self.oldVersions)
        defaults.set(nil, forKey: AppCoreConstants.Reports.historyCheckedDefaultsKey)
        let afterImport = InsightsService(store: store, sources: Sources(store: store).sources, preferences: defaults, now: { now })
        _ = await afterImport.afterSettlement(cycleID: CycleID("c0"))
        let recomputed = try #require(try await DailyReportLog.latest(store: store, cycleID: CycleID(ActionFixtures.cycleID(-4))))
        #expect(recomputed.versions == InsightsService.currentVersions && recomputed.revision?.reason == .engineUpgraded)
        #expect(defaults.data(forKey: AppCoreConstants.Reports.historyCheckedDefaultsKey) == InsightsService.historyMarker(InsightsService.currentVersions))

        let range = LocalDay(date: Fixture.at(day: -3, hour: 0), calendar: Fixture.calendar)...LocalDay(date: Fixture.at(day: -2, hour: 0), calendar: Fixture.calendar)
        #expect(await service.reports(days: range).map(\.cycleID) == [CycleID("c-2"), CycleID("c-1")])
    }

    // MARK: - 触发中枢

    @Test("TriggerHub 调用顺序：报告一步在动作决定之后、场景刷新之前；非成功结算不调")
    func triggerHubOrder() async throws {
        let store = try Fixture.makeStore()
        try await ActionFixtures.seed(store, days: -19...0) { day, draft in
            if day == 0 { draft.band = .below }
        }
        let core = DailyReportBuilder.build(
            try await inputs(store, day: 0, generatedAt: Fixture.at(day: 0, hour: 7.5), versions: DailyReportAssembler.coreVersions)
        )
        try await DailyReportLog.append(core, at: Fixture.at(day: 0, hour: 7.5), store: store)
        let scene = try await SceneServiceTests.Harness(store: store)
        await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        let actions = ActionService(
            store: store, sources: FakeActionSources().sources, defaults: scene.defaults, profile: ActionFixtures.profile,
            now: scene.clock.closure, calendar: Fixture.calendar
        )
        let sources = Sources(store: store)
        let insights = InsightsService(store: store, sources: sources.sources, preferences: scene.defaults, now: scene.clock.closure)
        let coordinator = FakeSettlementPerformer(result: .settled(CycleID("c0")))
        let hub = TriggerHub(
            coordinator: coordinator, scene: scene.service, health: scene.health, now: scene.clock.closure, actions: actions,
            insights: insights
        )
        await hub.appBecameActive()
        #expect(sources.observations == [Sources.Observation(decisions: 1, snapshots: false)], "动作已决定、场景还没刷")
        #expect(try await store.latestSceneSnapshot() != nil)
        #expect(try await DailyReportLog.latest(store: store, cycleID: CycleID("c0"))?.action?.actionKey == ActionID.easyDay.rawValue)

        for result in [SettlementResult.alreadySettled(CycleID("c0")), .pending(nextAttempt: nil), .noData, .needsReauthorization] {
            await coordinator.setResult(result)
            await hub.protectedDataAvailable()
        }
        #expect(sources.observations.count == 1, "非成功结算不调报告一步")
    }

    @Test("TriggerHub：报告一步超时不挡场景（在飞的那次不等）", .timeLimit(.minutes(1)))
    func triggerHubTimeout() async throws {
        let store = try Fixture.makeStore()
        let scene = try await SceneServiceTests.Harness(store: store)
        try await scene.seedNormalDay()
        await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        try await DailyReportLog.append(
            ReportSceneConsistencyTests.report(haze: .complete, tier: .go), at: Fixture.at(day: 0, hour: 7.5), store: store
        )
        let sources = Sources(store: store)
        sources.set(hang: true)
        let insights = InsightsService(store: store, sources: sources.sources, preferences: scene.defaults, now: scene.clock.closure)
        let hub = TriggerHub(
            coordinator: FakeSettlementPerformer(result: .settled(CycleID("cycle-0"))), scene: scene.service, health: scene.health,
            now: scene.clock.closure, insights: insights, insightsTimeout: 0.2
        )
        let started = Date()
        await hub.appBecameActive()
        #expect(Date().timeIntervalSince(started) < 10)
        #expect(sources.observations.count == 1)
        #expect(try await scene.latestSnapshot().snapshot.base.slopeTier == .flat, "场景照刷，按结算写下的报告画")
    }
}
