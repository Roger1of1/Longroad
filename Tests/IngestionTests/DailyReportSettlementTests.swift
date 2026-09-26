import AgeEngine
import Foundation
import Insights
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 给出固定状态项四档的假年龄引擎（只测结算把报告与持续档写到哪里）。
private actor TierAge: AgeSettling {
    let tier: StatusTier?

    init(tier: StatusTier?) { self.tier = tier }

    func settle(
        cycle: CycleRecord, mainSleep: SleepRecord, output: DailyEngineOutput?, row: FeatureRow?,
        previousDaytime: AppleDailyRecord?, at: Date
    ) async throws -> AgeSettlement {
        AgeSettlement(
            daily: DailyMicrolives(value: 0, lower: 0, upper: 0, sleepComponent: 0, stepsComponent: 0, isEvaluable: true, isPartial: false),
            ladder: MicrolifeLadder(sleepMicrolives: 0, sleepMinimum: -1, stepKnots: [0, 4_000, 6_000, 8_000, 10_000], microliveKnots: [-1.6, -1.2, 0, 0.9, 1.5]),
            weekly: BaselineAgeEstimate(
                delta: -2, interval: AgeInterval(systematic: -3.0...(-1.0), statisticalHalfWidth: 1, biasHalfWidth: 0, hypertensionUpperExtension: 0),
                displayedDelta: -2, isCalibrating: false, contributions: [], weekIndex: 350
            ),
            status: StatusAdjustment(years: 0, tier: tier), ageLine: ""
        )
    }
}

/// 结算写当天的报告（阶段 7 Task 19，裁定 R-P7-3…6）：列 = 报告显示档、粘性与修订、失败隔离、按库重建 = 结算时。
/// 时间用 `EngineFixtures` 的天序：「第 d 天清晨」= 第 d+1 天 07:30，这一页 = 进行中的第 d 天周期 + 刚闭合的第 d−1 天周期。
@Suite("结算与每日报告：显示档进列、粘住已上屏的、失败两边一起退回、按库重建与结算时逐位相同", .serialized)
struct DailyReportSettlementTests {

    private let calendar = Calendar.deterministic(offset: 0)
    private func morning(day: Int) -> Date { EngineFixtures.date(day: day + 1, hour: 7.5) }

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func whoop(day: Int, hrv: Double = 61, updatedAt: TimeInterval = 100) async -> FakeWhoopSource {
        let source = FakeWhoopSource(cycles: [EngineFixtures.cycle(day: day, isOpen: true), EngineFixtures.cycle(day: day - 1, updatedAt: 50)])
        await source.setSleeps([EngineFixtures.sleep(day: day - 1), EngineFixtures.sleep(day: day)])
        await source.setRecovery(EngineFixtures.recovery(day: day - 1), for: CycleID("\(day)"))
        await source.setRecovery(EngineFixtures.recovery(day: day, hrv: hrv, updatedAt: updatedAt), for: CycleID("\(day + 1)"))
        return source
    }

    private func ingestHistory(days: Range<Int>, into store: VitalsStore) async throws {
        let fetchedAt = EngineFixtures.date(day: 400)
        for day in days {
            _ = try await store.ingest(cycle: EngineFixtures.cycle(day: day), fetchedAt: fetchedAt)
            _ = try await store.ingest(sleep: EngineFixtures.sleep(day: day), fetchedAt: fetchedAt)
            _ = try await store.ingest(recovery: EngineFixtures.recovery(day: day), fetchedAt: fetchedAt)
        }
    }

    private func coordinator(
        whoop: FakeWhoopSource, store: VitalsStore, engine: any EngineRunning, age: (any AgeSettling)?, now: Date,
        health: FakeHealthSummary = FakeHealthSummary()
    ) -> SettlementCoordinator {
        SettlementCoordinator(whoop: whoop, store: store, health: health, engine: engine, age: age, now: { now }, calendar: calendar)
    }

    private func degradedKeys(_ store: VitalsStore) async throws -> [String] {
        try await store.events(kind: EventLogEntry.degradedKind).compactMap {
            try? JSONDecoder().decode(DegradationDetail.self, from: $0.detail).key
        }
    }

    // MARK: - 列 = 显示档

    @Test("结算写报告：列 = 报告显示档（带上、数据扎实 → Go），同一步落一条 dailyReport（覆盖、基线、置信、版本）")
    func settlementWritesReportAndDisplayTier() async throws {
        let store = try makeStore()
        try await ingestHistory(days: 0..<25, into: store)
        let now = morning(day: 25)
        let engine = FakeEngine(band: .above, swcBand: true, rolling7Mean: 4.2)
        #expect(await coordinator(whoop: await whoop(day: 25), store: store, engine: engine, age: TierAge(tier: .care), now: now)
            .settle(trigger: .foreground) == .settled(CycleID("26")))
        let settlement = try #require(try await store.settlement(forCycle: CycleID("26")))
        let report = try #require(try await DailyReportLog.latest(store: store, cycleID: CycleID("26")))
        #expect(settlement.statusTier == StatusTier.go.rawValue, "列取报告的显示档，不取年龄引擎的状态项（.care）")
        #expect(report.displayTier == .go)
        #expect(report.generatedAt == settlement.settledAt)
        #expect(report.settlementKind == .final)
        #expect(report.haze == .clear && report.confidence == .high)
        #expect(report.baseline == BaselineDepth(validHRVNights: 26, bandEstablished: true))
        #expect(report.coverage.watchWearAdequate && report.coverage.hrvQuality == .good)
        #expect(report.versions == DailyReportAssembler.coreVersions)
        #expect(try await DailyReportLog.current(store: store, settlement: settlement) == report)
        #expect(try await store.events(kind: DailyReport.eventKind).count == 1)
    }

    @Test("临时结算 → 报告 provisional、haze 全（awaitingScore）、没有档；列保持上次；与基线暂定分开")
    func provisionalReport() async throws {
        let store = try makeStore()
        let source = await whoop(day: 9)
        await source.setRecovery(EngineFixtures.recovery(day: 9, scoreState: .pendingScore, updatedAt: 100), for: CycleID("10"))
        let result = await coordinator(
            whoop: source, store: store, engine: FakeEngine(band: .above, swcBand: true, rolling7Mean: 4.2), age: TierAge(tier: nil),
            now: EngineFixtures.date(day: 10, hour: 15)
        ).settle(trigger: .backgroundRefresh)
        #expect(result == .provisional(CycleID("10")))
        let report = try #require(try await DailyReportLog.latest(store: store, cycleID: CycleID("10")))
        #expect(report.settlementKind == .provisional)
        #expect(report.haze == .full([.awaitingScore]))
        #expect(report.readiness == nil && report.confidence == nil)
        #expect(try await store.settlement(forCycle: CycleID("10"))?.statusTier == StatusTier.steady.rawValue)
    }

    // MARK: - 失败隔离

    @Test("报告失败（引擎没有输出）→ 列退回持续档（年龄引擎的状态项）、落 insights.reportFailed、不落 dailyReport；画面找不到这行结算自己的报告")
    func reportFailureFallsBackToSustained() async throws {
        let store = try makeStore()
        let result = await coordinator(
            whoop: await whoop(day: 9), store: store, engine: FakeEngine(error: FakeEngineFailure(message: "boom")),
            age: TierAge(tier: .care), now: morning(day: 9)
        ).settle(trigger: .foreground)
        #expect(result == .settled(CycleID("10")))
        let settlement = try #require(try await store.settlement(forCycle: CycleID("10")))
        #expect(settlement.statusTier == StatusTier.care.rawValue)
        #expect(try await degradedKeys(store).contains(SettlementDegradation.reportFailed))
        #expect(try await store.events(kind: DailyReport.eventKind).isEmpty)
        #expect(try await DailyReportLog.current(store: store, settlement: settlement) == nil)
    }

    // MARK: - 粘性

    @Test("粘性：上屏后 WHOOP 事后重算、档变 → 列与报告都保持首条显示档，报告带 revision（whoopRescored）")
    func correctionAfterShownSticks() async throws {
        let store = try makeStore()
        try await ingestHistory(days: 0..<25, into: store)
        let firstSource = await whoop(day: 25)
        let first = coordinator(
            whoop: firstSource, store: store, engine: FakeEngine(band: .above, swcBand: true, rolling7Mean: 4.2),
            age: TierAge(tier: .go), now: morning(day: 25)
        )
        #expect(await first.settle(trigger: .foreground) == .settled(CycleID("26")))
        let shown = try #require(try await DailyReportLog.latest(store: store, cycleID: CycleID("26")))
        #expect(try await DailyReportLog.markShown(shown, at: morning(day: 25).addingTimeInterval(30), store: store))
        #expect(try await DailyReportLog.markShown(shown, at: morning(day: 25).addingTimeInterval(60), store: store) == false)

        let correctedSource = await whoop(day: 25, hrv: 40, updatedAt: 200)
        let corrected = coordinator(
            whoop: correctedSource, store: store,
            engine: FakeEngine(band: .below, swcBand: true, rolling7Mean: 3.9), age: TierAge(tier: .care),
            now: morning(day: 25).addingTimeInterval(3_600)
        )
        #expect(await corrected.settle(trigger: .foreground) == .corrected(CycleID("26")))
        let settlement = try #require(try await store.settlement(forCycle: CycleID("26")))
        let report = try #require(try await DailyReportLog.latest(store: store, cycleID: CycleID("26")))
        #expect(settlement.statusTier == StatusTier.go.rawValue)
        #expect(report.displayTier == .go)
        #expect(report.readiness?.sustainedTier == .care)
        #expect(report.settlementKind == .corrected)
        #expect(report.revision == ReportRevision(
            shownTier: .go, recomputedTier: .care, reason: .whoopRescored, at: morning(day: 25).addingTimeInterval(3_600)
        ))
        #expect(try await DailyReportLog.reports(store: store, cycleID: CycleID("26")).count == 2)
    }

    @Test("粘性：没上过屏（没有上屏记号）→ 修正直接替换，列也跟着换")
    func correctionBeforeShownReplaces() async throws {
        let store = try makeStore()
        try await ingestHistory(days: 0..<25, into: store)
        _ = await coordinator(
            whoop: await whoop(day: 25), store: store, engine: FakeEngine(band: .above, swcBand: true, rolling7Mean: 4.2),
            age: TierAge(tier: .go), now: morning(day: 25)
        ).settle(trigger: .foreground)
        _ = await coordinator(
            whoop: await whoop(day: 25, hrv: 40, updatedAt: 200), store: store,
            engine: FakeEngine(band: .below, swcBand: true, rolling7Mean: 3.9), age: TierAge(tier: .care),
            now: morning(day: 25).addingTimeInterval(3_600)
        ).settle(trigger: .foreground)
        let report = try #require(try await DailyReportLog.latest(store: store, cycleID: CycleID("26")))
        #expect(report.displayTier == .care && report.revision == nil)
        #expect(try await store.settlement(forCycle: CycleID("26"))?.statusTier == StatusTier.care.rawValue)
    }

    /// 一份周期 "2" 的最小报告（`generatedAt` 可调）。
    private static func bareReport(generatedAt: TimeInterval) -> DailyReport {
        DailyReportBuilder.build(ReportInputs(
            settlementKind: .final, generatedAt: Date(timeIntervalSince1970: generatedAt), versions: DailyReportAssembler.coreVersions,
            row: FeatureRow(cycle: EngineFixtures.cycle(day: 1), mainSleep: nil, recovery: nil, labels: []),
            output: EngineFixtures.output(cycleID: CycleID("2"), dayIndex: 1), mainSleep: nil, apple: nil, isAgeCalibrating: false,
            validHRVNights: 0, validNightsInWeek: 0
        ))
    }

    @Test("最后一条为准的顺序按生成时刻（风险名单审查第 4 条）：同一生成时刻补齐过的在核心之后，不看记录时刻；较新的核心压过记录得更晚的旧补齐；解不开的跳过")
    func lastEventWins() throws {
        let base = Self.bareReport(generatedAt: 1_000)
        let enriched = base.enriched(bodyAge: nil, action: nil, feel: nil, dataNotes: [DataNote(kind: .deviceChanged)], actionVersion: "1.1.0")
        let newer = Self.bareReport(generatedAt: 1_500)
        let at = Date(timeIntervalSince1970: 2_000)
        func event(_ report: DailyReport, _ recordedAt: Date) throws -> EventLogSnapshot {
            EventLogSnapshot(recordedAt: recordedAt, cycleID: "2", kind: DailyReport.eventKind, detail: try CanonicalJSON.encode(report))
        }
        let garbage = EventLogSnapshot(recordedAt: at.addingTimeInterval(5), cycleID: "2", kind: DailyReport.eventKind, detail: Data("{".utf8))
        #expect(DailyReportLog.reports(in: [try event(enriched, at), try event(base, at)]).last == enriched)
        #expect(DailyReportLog.reports(in: [try event(enriched, at), try event(base, at.addingTimeInterval(1)), garbage]).last == enriched)
        #expect(DailyReportLog.reports(in: [try event(newer, at), try event(enriched, at.addingTimeInterval(30))]).last == newer)
        // 生成时刻差在 1 ms 之内算同时（CanonicalJSON 往返丢最后一位）。
        let jittered = Self.bareReport(generatedAt: 1_000.000_4)
            .enriched(bodyAge: nil, action: nil, feel: nil, dataNotes: [], actionVersion: "1.1.0")
        #expect(DailyReportLog.reports(in: [try event(jittered, at), try event(base, at.addingTimeInterval(1))]).last == jittered)
    }

    @Test("补齐与结算交错（风险名单审查第 4 条）：补齐 A 的那一步落在结算 B 之后 → 补齐改的是 B，不会拿 A 覆盖 B；之后再来一条记录得更晚的旧补齐 A 也压不过 B")
    func enrichRacesSettle() async throws {
        let store = try makeStore()
        let coreA = Self.bareReport(generatedAt: 1_000)
        let coreB = Self.bareReport(generatedAt: 1_500)
        try await DailyReportLog.append(coreA, at: Date(timeIntervalSince1970: 1_000), store: store)
        // 补齐 A 读到了 A、正要写；此时结算 B 落下。
        let seen = try #require(try await DailyReportLog.latest(store: store, cycleID: CycleID("2")))
        #expect(seen == coreA)
        try await DailyReportLog.append(coreB, at: Date(timeIntervalSince1970: 1_500), store: store)
        let written = try await DailyReportLog.update(cycleID: CycleID("2"), at: Date(timeIntervalSince1970: 1_600), store: store) { latest in
            latest.enriched(bodyAge: nil, action: nil, feel: nil, dataNotes: [DataNote(kind: .deviceChanged)], actionVersion: "1.1.0")
        }
        #expect(written?.generatedAt == coreB.generatedAt, "补齐落在此刻最新的 B 上")
        let stale = coreA.enriched(bodyAge: nil, action: nil, feel: nil, dataNotes: [], actionVersion: "1.1.0")
        try await DailyReportLog.append(stale, at: Date(timeIntervalSince1970: 1_700), store: store)
        let latest = try #require(try await DailyReportLog.latest(store: store, cycleID: CycleID("2")))
        #expect(latest.generatedAt == coreB.generatedAt && latest.dataNotes == [DataNote(kind: .deviceChanged)])
    }

    // MARK: - 增量 = 全量

    /// 第 d 天的 HRV：慢正弦加一个低谷，让带位置在带上、带内、带下之间走动。
    private static func hrv(day: Int) -> Double {
        let wave = 0.18 * sin(Double(day) / 3.0)
        let dip = (38...41).contains(day) ? -0.45 : 0
        return 60 * exp(wave + dip)
    }

    /// 真实引擎 + 真实年龄服务，逐日结算第 `days` 天；每次结算后按库重建这一周期的报告并与结算写下的比（「按库重建 = 结算时」）。
    /// 返回每天结算写下的报告。
    private func settleDayByDay(days: ClosedRange<Int>) async throws -> [DailyReport] {
        let store = try makeStore()
        try await ingestHistory(days: 0..<days.lowerBound, into: store)
        let clock = SteppingClock(morning(day: days.lowerBound))
        var previousMorning = morning(day: days.lowerBound)
        let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        let health = FakeHealthSummary(heartSampleCount: 150)
        let engine = EngineService(store: store, profile: profile, seed: 11, now: { clock.now })
        let age = AgeService(
            store: store, profile: profile, settings: ProfileSettings(), lifeTable: try LifeTable.bundled(region: "US"), health: health,
            calendar: calendar
        )
        var reports: [DailyReport] = []
        for day in days {
            clock.advance(by: morning(day: day).timeIntervalSince(previousMorning))
            previousMorning = morning(day: day)
            let source = await whoop(day: day, hrv: Self.hrv(day: day))
            await source.setRecovery(EngineFixtures.recovery(day: day - 1, hrv: Self.hrv(day: day - 1)), for: CycleID("\(day)"))
            let coordinator = SettlementCoordinator(
                whoop: source, store: store, health: health, engine: engine, age: age, now: { clock.now }, calendar: calendar
            )
            #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("\(day + 1)")))
            let report = try #require(try await DailyReportLog.latest(store: store, cycleID: CycleID("\(day + 1)")))
            let history = try await ReportHistory.load(store: store)
            let inputs = try #require(DailyReportAssembler.rebuiltInputs(
                cycleID: report.cycleID, history: history, settlementKind: report.settlementKind, generatedAt: report.generatedAt,
                versions: report.versions, relabels: await engine.currentRelabels()
            ))
            #expect(DailyReportBuilder.build(inputs) == report, "第 \(day) 天：按库重建与结算时不同")
            reports.append(report)
        }
        return reports
    }

    @Test("增量 = 全量：同一串结算在两份库里各跑一遍，报告逐位相同（编码字节）；每天按库重建与结算写下的相同；档位真的走动")
    func replayingSettlementsYieldsSameReports() async throws {
        let first = try await settleDayByDay(days: 30...44)
        let second = try await settleDayByDay(days: 30...44)
        #expect(first.count == 15)
        #expect(try first.map(CanonicalJSON.encode) == second.map(CanonicalJSON.encode))
        let tiers = Set(first.compactMap(\.displayTier))
        #expect(tiers.count >= 2, "序列要覆盖不止一种显示档：\(first.map(\.displayTier))")
    }
}
