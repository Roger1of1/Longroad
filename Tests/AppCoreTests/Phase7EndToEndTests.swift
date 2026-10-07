import AgeEngine
import Experiment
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

/// 阶段 7 收口的十二周端到端（计划 Task 28 测试清单 6 条）：真实的内存库、真实引擎（`EngineRunnerDriver`，校准 200 次）、真实的结算编排器、
/// 年龄服务、`InsightsService` 与场景服务串成一条链，只在边界用替身（WHOOP 的页、HealthKit 的日汇总与心率桶）。
///
/// 十二周合成库 = 第 −83…−28 天的周期、主睡眠与打分的 recovery 直接落库（8 周，带与基线都建立得起来），第 −27…0 天（4 个完整的周一…周日）
/// 每天清晨走一遍「结算 → 补齐报告 → 刷新场景」。HRV 带慢正弦与一段低谷（第 −20…−17 天），让显示档真的走动。
@Suite("阶段 7 十二周端到端（T28）", .serialized)
struct Phase7EndToEndTests {

    // MARK: - 十二周合成库

    struct World {
        static let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        static let seed: UInt64 = 28
        /// 直接落库的第一天（周期 `cycle-<d>`，行下标 = d − firstDay）。
        static let firstDay = -83
        /// 逐日结算的第一天（周一）与最后一天（周日）。
        static let firstSettled = -27
        static let lastDay = 0

        let scene: SceneServiceTests.Harness
        let whoop = ScriptedWhoop()
        let engine: EngineService
        let age: AgeService
        let insights: InsightsService
        let profile: UserProfile
        let menstrual: MenstrualTuning
        let cycleProvider: EngineService.CycleProvider?

        var store: VitalsStore { scene.store }

        init(
            profile: UserProfile = World.profile, menstrual: MenstrualTuning = .production,
            cycleProvider: EngineService.CycleProvider? = nil
        ) async throws {
            self.profile = profile
            self.menstrual = menstrual
            self.cycleProvider = cycleProvider
            scene = try await SceneServiceTests.Harness(now: World.morning(day: World.firstSettled))
            engine = EngineService(
                store: scene.store, profile: profile, seed: World.seed, now: scene.clock.closure,
                engine: EngineRunnerDriver(calibrationSimulations: 200, menstrual: menstrual), cycleProvider: cycleProvider
            )
            age = AgeService(
                store: scene.store, profile: profile, settings: ProfileSettings(), lifeTable: try LifeTable.bundled(region: "US"),
                health: WornWatchSummary(), calendar: Fixture.calendar
            )
            insights = InsightsService(store: scene.store, engine: engine, preferences: scene.defaults, now: scene.clock.closure)
            let fetchedAt = Fixture.at(day: World.firstSettled - 1, hour: 12)
            for day in World.firstDay..<World.firstSettled {
                _ = try await scene.store.ingest(cycle: Fixture.cycle(startDay: day), fetchedAt: fetchedAt)
                _ = try await scene.store.ingest(sleep: Fixture.sleep(endDay: day), fetchedAt: fetchedAt)
                _ = try await scene.store.ingest(recovery: World.recovery(day: day), fetchedAt: fetchedAt)
            }
        }

        static func morning(day: Int) -> Date { Fixture.at(day: day, hour: 7.5) }

        /// 第 d 天的 HRV：慢正弦加第 −20…−17 天的低谷（与 `DailyReportSettlementTests` 同一形状）。
        static func hrv(day: Int) -> Double {
            let wave = 0.18 * sin(Double(day) / 3.0)
            let dip = (-20 ... -17).contains(day) ? -0.45 : 0
            return 60 * exp(wave + dip)
        }

        /// 周期 `cycle-<d>` 的 recovery（打过分）：RHR、SpO₂、皮温带确定性的起伏。
        static func recovery(day: Int, hrv: Double? = nil, updatedAt: Date? = nil) -> RecoveryRecord {
            RecoveryRecord(
                cycleID: CycleID("cycle-\(day)"), sleepID: SleepID("sleep-\(day)"), scoreState: .scored, userCalibrating: false,
                restingHeartRate: 52 + 1.5 * sin(Double(day) * 0.7), hrvRMSSD: hrv ?? Self.hrv(day: day),
                spo2Percentage: 96 + 0.3 * sin(Double(day)), skinTempCelsius: 33.4 + 0.1 * sin(Double(day) * 0.5),
                updatedAt: updatedAt ?? Fixture.at(day: day, hour: 7.2)
            )
        }

        /// 在 `at`（缺省第 d 天 07:30）结算第 d 天：WHOOP 这一页 = `cycle-d`（进行中）+ `cycle-(d−1)`（刚闭合）；场景的心率与步数桶从当天 07:00 起。
        @discardableResult
        func settle(day: Int, recovery: RecoveryRecord? = nil, at: Date? = nil) async -> SettlementResult {
            let instant = at ?? World.morning(day: day)
            scene.clock.set(instant)
            await scene.setBuckets(from: Fixture.at(day: day, hour: 7), count: 36, steps: 100, heartRate: 60)
            await whoop.setPage(
                [Fixture.cycle(startDay: day, isOpen: true), Fixture.cycle(startDay: day - 1)],
                sleeps: [Fixture.sleep(endDay: day - 1), Fixture.sleep(endDay: day)]
            )
            await whoop.setRecovery(World.recovery(day: day - 1))
            await whoop.setRecovery(recovery ?? World.recovery(day: day))
            let coordinator = SettlementCoordinator(
                whoop: whoop, store: scene.store, health: WornWatchSummary(), engine: engine, age: age,
                now: scene.clock.closure, calendar: Fixture.calendar
            )
            return await coordinator.settle(trigger: .foreground)
        }

        /// 一天的清晨：结算 → 补齐报告 → 刷新场景，取这一周期最新的报告与此刻的快照。
        func live(day: Int) async throws -> Day {
            let result = await settle(day: day)
            let cycleID = CycleID("cycle-\(day)")
            _ = await insights.afterSettlement(cycleID: cycleID)
            try await scene.service.refreshAfterSettlement()
            let report = try await DailyReportLog.latest(store: scene.store, cycleID: cycleID)
            let snapshot = try await scene.latestSnapshot().snapshot
            return Day(day: day, result: result, report: report, scene: snapshot.base)
        }

        /// 第 −27…0 天逐日过一遍，再在第 1 天 08:00 组装 4 周的周报、取 28 天的全部序列与给医生的导出。
        func runFourWeeks() async throws -> Trace {
            var days: [Day] = []
            for day in World.firstSettled...World.lastDay {
                days.append(try await live(day: day))
            }
            let snapshot = try await scene.store.loadEngineSnapshot()?.data
            scene.clock.set(Fixture.at(day: 1, hour: 8))
            var digests: [WeeklyDigest] = []
            for week in World.weeks {
                digests.append(try await insights.assembleWeeklyDigest(weekIndex: week, calendar: Fixture.calendar))
            }
            var series: [MetricSeries] = []
            for metric in MetricID.allCases {
                if let one = await insights.series(metric, days: World.settledDays) { series.append(one) }
            }
            let export = await insights.wellnessExport(audience: .doctor, days: World.settledDays)
            return Trace(days: days, engineSnapshot: snapshot, digests: digests, series: series, export: export)
        }

        /// 逐日结算段里的 4 个完整周（周一 = 第 −27、−20、−13、−6 天）。
        static var weeks: [Int] {
            [-27, -20, -13, -6].map { WeekIndex.index(of: Fixture.at(day: $0, hour: 12), calendar: Fixture.calendar) }
        }

        static var settledDays: ClosedRange<LocalDay> {
            LocalDay(date: Fixture.at(day: firstSettled, hour: 12), calendar: Fixture.calendar)
                ... LocalDay(date: Fixture.at(day: lastDay, hour: 12), calendar: Fixture.calendar)
        }

        /// 同一份库的内容导进一个新库，用同一档案、种子、引擎设置从头整段重放（没有快照 → `noSnapshot`），返回重放后的快照字节。
        func fullReplaySnapshot(upTo cycleID: CycleID, now: Date) async throws -> Data? {
            let fresh = try Fixture.makeStore()
            _ = try await fresh.importEnvelope(try await scene.store.exportEnvelope())
            let engine = EngineService(
                store: fresh, profile: profile, seed: World.seed, now: { now },
                engine: EngineRunnerDriver(calibrationSimulations: 200, menstrual: menstrual), cycleProvider: cycleProvider
            )
            _ = try await engine.run(upTo: cycleID, forceReplay: false)
            return try await fresh.loadEngineSnapshot()?.data
        }

        func lastReplay() async throws -> EngineReplayEvent? {
            try await scene.store.events(kind: EngineService.replayEventKind).last
                .map { try JSONDecoder().decode(EngineReplayEvent.self, from: $0.detail) }
        }
    }

    /// 一天清晨看到的东西。
    struct Day: Equatable {
        let day: Int
        let result: SettlementResult
        let report: DailyReport?
        let scene: SceneParameters
    }

    /// 一次四周跑下来的全部产出。
    struct Trace: Equatable {
        let days: [Day]
        let engineSnapshot: Data?
        let digests: [WeeklyDigest]
        let series: [MetricSeries]
        let export: WellnessExport?
    }

    // MARK: - 1. 确定性

    @Test("十二周合成库：结算 → 报告 → 快照 → 周报 → 序列 → 导出，每一步确定——两份库各跑一遍逐位相同；每天都结算、都有报告，显示档真的走动")
    func twelveWeeksAreDeterministic() async throws {
        let first = try await World().runFourWeeks()
        let second = try await World().runFourWeeks()

        #expect(first.days.count == 28)
        for day in first.days {
            #expect(day.result == .settled(CycleID("cycle-\(day.day)")), "第 \(day.day) 天：\(day.result)")
            #expect(day.report != nil, "第 \(day.day) 天没有报告")
        }
        #expect(Set(first.days.compactMap { $0.report?.displayTier }).count >= 2, "显示档要走动：\(first.days.map { $0.report?.displayTier })")
        #expect(first.digests.count == 4 && first.digests.map(\.weekIndex) == World.weeks)
        #expect(first.series.contains { $0.metric == .hrv && $0.points.contains { $0.value != nil } })
        #expect(first.export != nil)
        #expect(first.engineSnapshot != nil)

        #expect(first.days == second.days)
        #expect(first.engineSnapshot == second.engineSnapshot)
        #expect(first.digests == second.digests)
        #expect(first.series == second.series)
        #expect(first.export == second.export)
    }

    // MARK: - 2. 报告 ↔ 画面，修正只追加修订

    @Test("四周里每天的快照坡度档 = 报告显示档、线稿态 = haze 的映射；WHOOP 事后重算只给那个周期追加报告，上屏的档粘住、修订写明原因，别的周期不动")
    func reportAndSceneAgreeAndCorrectionsOnlyAppend() async throws {
        let world = try await World()
        let trace = try await world.runFourWeeks()
        for day in trace.days {
            let report = try #require(day.report, "第 \(day.day) 天没有报告")
            #expect(day.scene.slopeTier == SlopeTier(tier: report.displayTier), "第 \(day.day) 天")
            // 天空空白另有天气缺失一因（`ReportSceneConsistencyTests.invariantAcrossDays` 同一比法）。
            #expect(
                day.scene.sketch.subtracting(.emptySky) == InsightsHazeParityTests.sketch(for: report.haze).subtracting(.emptySky),
                "第 \(day.day) 天 \(report.haze)"
            )
        }

        let cycleID = CycleID("cycle-0")
        let shown = try #require(trace.days.last?.report)
        let before = try await DailyReportLog.reports(store: world.store, cycleID: cycleID).count
        let corrected = await world.settle(
            day: 0, recovery: World.recovery(day: 0, hrv: 30, updatedAt: Fixture.at(day: 0, hour: 9)), at: Fixture.at(day: 0, hour: 9.5)
        )
        #expect(corrected == .corrected(cycleID))
        _ = await world.insights.afterSettlement(cycleID: cycleID)
        try await world.scene.service.refreshAfterSettlement()

        let reports = try await DailyReportLog.reports(store: world.store, cycleID: cycleID)
        let latest = try #require(reports.last)
        #expect(reports.count > before, "修正追加报告，不改旧的")
        if shown.displayTier != nil {
            #expect(latest.displayTier == shown.displayTier, "上屏的档粘住")
        }
        if let revision = latest.revision {
            #expect(revision.shownTier == shown.displayTier && revision.reason == .whoopRescored)
        }
        #expect(try await world.scene.latestSnapshot().snapshot.base.slopeTier == SlopeTier(tier: latest.displayTier))
        let others = try await DailyReportLog.latestReports(store: world.store).filter { $0.cycleID != cycleID }
        #expect(others.allSatisfy { $0.revision == nil }, "没修正的周期没有修订")
    }

    // MARK: - 3. 身体不适事后补标

    @Test("身体不适事后补标（第 −10…−8 天）→ 次日结算时引擎从检查点续跑、与整段重放逐字节相同；那几夜的输出带 FEELING_UNWELL，HRV 序列把它们标成离群")
    func retroactiveUnwellTagResumesEqualToFullReplay() async throws {
        let world = try await World()
        for day in World.firstSettled...(-1) {
            _ = try await world.live(day: day)
        }
        let tags = UserStateTagService(store: world.store, calendar: Fixture.calendar, now: world.scene.clock.closure)
        let tag = try await tags.begin(kind: .feelingUnwell, on: Fixture.at(day: -10, hour: 12))
        _ = try await tags.end(id: tag.id, on: Fixture.at(day: -8, hour: 12))

        let today = try await world.live(day: 0)
        #expect(today.result == .settled(CycleID("cycle-0")))
        let replay = try #require(try await world.lastReplay())
        #expect(replay.reason == .userStateTagsChanged)
        // 标签夜 = 夜锚点日 −10、−9、−8 → 周期 cycle-(−9)、(−8)、(−7)；最早一夜的行下标。
        let taggedRow = -9 - World.firstDay
        #expect(replay.resumedFromCheckpoint.map { $0 < taggedRow } == true, "从标签夜之前的检查点续跑：\(String(describing: replay.resumedFromCheckpoint))")
        let full = try await world.fullReplaySnapshot(upTo: CycleID("cycle-0"), now: world.scene.clock.now)
        #expect(full != nil)
        #expect(try await world.store.loadEngineSnapshot()?.data == full, "续跑 = 整段重放（逐字节）")

        let runs = try await world.store.events(kind: EngineService.engineRunEventKind)
        func labels(_ day: Int) throws -> Set<ContextLabel>? {
            try runs.last { $0.cycleID == "cycle-\(day)" }.map { try JSONDecoder().decode(DailyEngineOutput.self, from: $0.detail).labels }
        }
        for day in [-9, -8, -7] {
            #expect(try labels(day)?.contains(.feelingUnwell) == true, "cycle-\(day)")
        }
        #expect(try labels(-6)?.contains(.feelingUnwell) == false)
        #expect(try labels(-10)?.contains(.feelingUnwell) == false)

        let hrv = try #require(await world.insights.series(.hrv, days: World.settledDays))
        for anchor in [-10, -9, -8] {
            let day = LocalDay(date: Fixture.at(day: anchor, hour: 12), calendar: Fixture.calendar)
            let point = hrv.points.first { $0.day == day }
            #expect(point?.value != nil && point?.outlier != nil, "夜锚点日 \(anchor)：\(String(describing: point?.outlier))")
        }
    }

    // MARK: - 4. 晚登记月经

    /// 引擎读周期模型的那个闭包背后的可拨值（生产从 HealthKit 读，经期起点不落库）。
    final class CycleBox: Sendable {
        private let model: Mutex<CycleModel?>

        init(_ model: CycleModel?) { self.model = Mutex(model) }

        func read() -> CycleModel? { model.withLock { $0 } }

        func set(_ new: CycleModel?) { model.withLock { $0 = new } }
    }

    @Test("晚登记月经（锚定相位口径）：第 −3 夜的经期第 0 天才登记 → 次日结算时引擎从检查点续跑、与整段重放逐字节相同")
    func lateLoggedPeriodResumesEqualToFullReplay() async throws {
        // 生产仍是旧口径（`.legacy`，T12 两次都没采纳）；锚定相位才按最早受影响的夜续跑——这里钉住采纳那一天端到端照样成立。
        let menstrual = MenstrualTuning(phaseRule: .anchoredCycle, handling: .offsetNoR0)
        let female = UserProfile(sex: .female, ageYears: 31, isRegularlyTrained: false, menstrualCycleLengthDays: 28)
        func model(_ days: [Int]) -> CycleModel {
            CycleModel(periodStarts: days.map { Fixture.at(day: $0, hour: 0) }, fallbackCycleLengthDays: 28)
        }
        // 三个 28 天的周期（宫内节育器规则：已登记 ≥ 3 个、CV < 20% 才建周期）。
        let box = CycleBox(model([-111, -83, -55, -27]))
        let world = try await World(profile: female, menstrual: menstrual, cycleProvider: { box.read() })
        for day in World.firstSettled...(-1) {
            _ = try await world.live(day: day)
        }
        box.set(model([-111, -83, -55, -27, -3]))

        let today = try await world.live(day: 0)
        #expect(today.result == .settled(CycleID("cycle-0")))
        let replay = try #require(try await world.lastReplay())
        #expect(replay.reason == .menstrualAnchorChanged)
        #expect(replay.resumedFromCheckpoint != nil, "从检查点续跑，不是整段重放")
        let full = try await world.fullReplaySnapshot(upTo: CycleID("cycle-0"), now: world.scene.clock.now)
        #expect(full != nil)
        #expect(try await world.store.loadEngineSnapshot()?.data == full, "续跑 = 整段重放（逐字节）")
    }

    // MARK: - 5. 跨源偏了

    /// 周期 c0 是确认红夜（阈值 4、统计量 6）的一份库：前 29 天按 `ActionFixtures` 平静，跨源状态按 `state` 落一条事件；
    /// 报告核心在结算时刻建好，补齐与通知协调器都用一个从没跑过的引擎服务（它的跨源状态就是库里最新的那条事件）。
    static func redNight(crossSource state: CrossSourceRHRState) async throws -> (core: DailyReport, enriched: DailyReport, sent: [NotificationRecord]) {
        let store = try Fixture.makeStore()
        try await ActionFixtures.seed(store, days: -29...0) { day, draft in
            if day == 0 { draft.engine = false }
        }
        let settledAt = Fixture.at(day: 0, hour: 7.5)
        let red = DailyEngineOutput(
            cycleID: CycleID("c0"), dayIndex: 29, activeLayers: ActionFixtures.allLayers, labels: [], features: [:], baselineZ: [:],
            acute: .none, acuteIsYellow: false, cusumStatistic: 6, cusumIsRed: true, cusumThreshold: 4, band: .within,
            longTermFindings: [], behaviorFindings: [], degradations: []
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try await store.appendEvent(cycleID: "c0", kind: EngineService.engineRunEventKind, detail: try encoder.encode(red), at: settledAt)
        let status = CrossSourceRHRStatus(latestDate: "2026-02-28", recentDifferences: [], state: state, unusualOffset: false)
        try await store.appendEvent(cycleID: "", kind: CrossSourceRHRCheck.eventKind, detail: try JSONEncoder().encode(status), at: settledAt)

        let history = try await ReportHistory.load(store: store)
        let inputs = try #require(DailyReportAssembler.rebuiltInputs(
            cycleID: CycleID("c0"), history: history, settlementKind: .final, generatedAt: settledAt,
            versions: DailyReportAssembler.coreVersions, relabels: [:]
        ))
        let core = DailyReportBuilder.build(inputs)
        try await DailyReportLog.append(core, at: settledAt, store: store)

        let clock = TestClock(Fixture.at(day: 0, hour: 9))
        let defaults = makeDefaults()
        let engine = EngineService(store: store, profile: ActionFixtures.profile, seed: 1, now: clock.closure)
        let insights = InsightsService(store: store, engine: engine, preferences: defaults, now: clock.closure)
        let enriched = try #require(await insights.afterSettlement(cycleID: CycleID("c0")))
        let coordinator = NotificationCoordinator(
            store: store, engine: engine, scheduler: FakeNotificationScheduler(),
            gate: AcuteNotificationGate(defaults: defaults, now: clock.closure, calendar: Fixture.calendar), defaults: defaults,
            now: clock.closure, calendar: Fixture.calendar, isForeground: { false }, language: .zhHans
        )
        await coordinator.afterSettlement()
        return (core, enriched, try await NotificationCoordinator.sentRecords(store: store))
    }

    @Test("跨源偏了（shifted）的红夜：报告仍是 likely（「有点不对劲」与红事件期一致，不看跨源）、急性推送被挡、数据说明写着跨源偏了；一致时同一夜照推")
    func shiftedCrossSourceKeepsLikelyBlocksPushAndShowsReason() async throws {
        let shifted = try await Self.redNight(
            crossSource: .shifted(since: "2026-02-20", offset: 4, band: -1...9, recentMedian: 12)
        )
        #expect(shifted.core.offSignal.grade == .likely)
        #expect(shifted.enriched.offSignal.grade == .likely)
        #expect(ReportRenderer.lines(for: shifted.enriched, language: .zhHans).contains(ReportCopy.offSignalLikely.text(.zhHans)))
        #expect(shifted.enriched.dataNotes.contains { $0.kind == .crossSourceShifted }, "原因可见：\(shifted.enriched.dataNotes)")
        #expect(!shifted.sent.contains { $0.kind == .acuteInitial }, "急性推送被挡：\(shifted.sent.map(\.id))")

        let consistent = try await Self.redNight(crossSource: .consistent(offset: 4, band: -1...9))
        #expect(consistent.enriched.offSignal.grade == .likely)
        #expect(!consistent.enriched.dataNotes.contains { $0.kind == .crossSourceShifted })
        #expect(consistent.sent.contains { $0.id == "acute.c0" && $0.kind == .acuteInitial }, "一致时照推：\(consistent.sent.map(\.id))")
    }

    // MARK: - 6. 实验

    @Test("实验：读段的提示 → 一键应答 → 周分析的四态 → 周报的实验句（与分析事件逐项一致；走动有效应 → 「看起来有帮助」）")
    func experimentFlowsIntoWeeklyDigest() async throws {
        let store = try Fixture.makeStore()
        let defaults = makeDefaults()
        AppPreferences().save(to: defaults)
        // 第 0…69 天每天一场读书会话：生产计划器随机化两因子，前 3 个读段读满、走动段开始时被提示并在 1 分钟后应答（走动 10 分钟的效应 1.5 分）。
        let units = ExperimentAnalysisJobTests.units(days: 0..<70)
        try await store.upsertExperimentUnits(try units.map { try ExperimentUnitService.snapshot($0, at: Fixture.day0) })
        // 周报要有这一周的夜（没有数据的周只有「数据还不够」一句）。
        try await ActionFixtures.seed(store, days: 30...75)
        let clock = TestClock(Fixture.at(day: 75, hour: 8))
        let week = WeekIndex.index(of: Fixture.at(day: 75, hour: 8), calendar: Fixture.calendar)
        let job = ExperimentAnalysisJob(store: store, defaults: defaults, calendar: Fixture.calendar, now: clock.closure)
        try await job.run(weekIndex: week)

        let analysis = try #require(try await store.events(kind: AppCoreConstants.ExperimentData.analysisEventKind).last.map {
            try ExperimentCodec.decode(ExperimentAnalysis.self, from: $0.detail)
        })
        let cutoff = try #require(ExperimentAnalysisJob.weekStart(week, calendar: Fixture.calendar))
        #expect(analysis.asOf == cutoff)
        let facts = DigestExperimentFacts.facts(
            analysis: analysis, lifecycle: ExperimentLifecycleState.load(from: defaults), enabled: true, cutoff: cutoff
        )
        let walk = try #require(facts.first { $0.factorKey == ExperimentFactor.walkLength.rawValue })
        #expect(walk.verdict == .helps, "\(walk)")

        let insights = InsightsService(
            store: store, sources: InsightsSources(relabels: { [:] }, crossSource: { nil }, hardwareChanges: { [] }),
            preferences: defaults, now: clock.closure
        )
        let digest = try await insights.assembleWeeklyDigest(weekIndex: week - 1, calendar: Fixture.calendar)
        let sentences = digest.sentences.filter { $0.topic == .experiment }
        #expect(!sentences.isEmpty, "\(digest.sentences.map(\.topic))")
        for sentence in sentences {
            guard case .experiment(let fact) = sentence.verdict else {
                Issue.record("实验句的判定不是 .experiment：\(sentence.verdict)")
                continue
            }
            #expect(facts.contains(fact), "\(fact)")
        }
        // 话题按固定顺序：实验句排在本周 / 趋势 / 规律性之后、建议之前。
        let topics = digest.sentences.map(\.topic)
        if let experiment = topics.firstIndex(of: .experiment), let suggestion = topics.firstIndex(of: .oneSuggestion) {
            #expect(experiment < suggestion)
        }
    }
}
