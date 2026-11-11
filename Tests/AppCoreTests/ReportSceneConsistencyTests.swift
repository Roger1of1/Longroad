import Foundation
import Ingestion
import Insights
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 画面与报告永不矛盾（阶段 7 Task 19，裁定 R-P7-3 的常驻不变式）：每个周期快照的坡度档 = 报告显示档、线稿态 = 报告 haze 的映射、
/// 显示档为 nil 时虚线坡 + Steady；报告没建成时两边都退回结算的档；旧周期（没有报告）照旧。
@Suite("报告 ↔ 画面一致性（常驻不变式）", .serialized)
struct ReportSceneConsistencyTests {

    // MARK: - 纯函数：SceneInputsBuilder + SceneComposer

    /// 一份报告：haze 按 `facts`，有档时显示档 `tier`（haze 全时没有档）。
    static func report(haze facts: HazeFacts, tier: StatusTier, generatedAt: Date = Fixture.at(day: 0, hour: 7.5)) -> DailyReport {
        let haze = HazeResolver.haze(from: facts)
        let readiness = haze.isFull ? nil : ReadinessSummary(
            displayTier: tier, sustainedTier: tier, rawTier: tier, displayAdjustment: nil, bandPosition: nil, rolling7LnRMSSD: 4.1,
            band: nil, contributors: [], driver: .noClearDriver, tierChange: nil
        )
        return DailyReport(
            cycleID: CycleID("cycle-0"), day: LocalDay(year: 2026, month: 2, day: 28), generatedAt: generatedAt,
            versions: InsightsService.currentVersions, settlementKind: facts.isProvisional ? .provisional : .final,
            coverage: NightCoverage(
                sleepDetected: facts.hasSleepRecord, recoveryScored: facts.isScored, inBedHours: 8, asleepHours: 7, hrvQuality: .good,
                channelsPresent: Set(NightChannel.allCases), watchWearHours: 12, watchWearAdequate: facts.watchWornYesterday
            ),
            baseline: BaselineDepth(validHRVNights: 60, bandEstablished: facts.bandEstablished), confidence: haze.isFull ? nil : .high,
            haze: haze, readiness: readiness, offSignal: .none, bodyAge: nil, action: nil, feel: nil, dataNotes: [], revision: nil
        )
    }

    /// 结算的列故意与报告不同（Recover、临时、没睡眠记录、没戴表、校准中、TRAVEL 全反着来）：有报告时画面不许读它。
    static func contrarySettlement() throws -> DailySettlementSnapshot {
        try Fixture.settlement(
            statusTier: .recover, isProvisional: true, labels: [ContextLabel.travel.rawValue], hasSleepRecord: false,
            watchWornYesterday: false, isCalibrating: true
        )
    }

    static func compose(_ facts: SettlementFacts, spiritPolicy: SpiritPolicy = .morningTier) -> SceneParameters {
        let now = Fixture.at(day: 0, hour: 10)
        return SceneComposer.compose(SceneInputs(
            facts: facts, ladder: Fixture.ladder, stepsNow: 6_000, stepRatePerMinute120: 10,
            activity: ActivityRecognizerState(
                current: .sedentary, candidate: nil, candidateBuckets: 0, exitGraceRemaining: 0, stateSince: now.addingTimeInterval(-1_200),
                lastExerciseEnd: nil, lastHeartRateAt: now
            ),
            exerciseRecovery: 0, weather: .clear, body: BodyShapeState(), session: nil, subtitle: "", now: now,
            habitualBedtime: now.addingTimeInterval(13 * 3_600), spiritPolicy: spiritPolicy
        ))
    }

    /// 规格 10.6 的全部情况（`InsightsHazeParityTests.cases` 的 haze 事实，快照过期除外——它是读报告时的新鲜度，下一条单测）。
    static let hazeCases: [(name: String, facts: HazeFacts)] = InsightsHazeParityTests.cases
        .filter { !$0.haze.isStale }
        .map { ($0.name, $0.haze) }

    @Test("全部 10.6 情况 × 四档：快照档 = 报告显示档、精神头同档、SketchFlags = haze 映射（结算列反着写也不读它）",
          arguments: ReportSceneConsistencyTests.hazeCases.indices)
    func sceneEqualsReport(index: Int) throws {
        let settlement = try Self.contrarySettlement()
        for tier in StatusTier.allCases {
            let report = Self.report(haze: Self.hazeCases[index].facts, tier: tier)
            let facts = SceneInputsBuilder.facts(settlement: settlement, report: report, freshness: .current, language: .zhHans)
            let scene = Self.compose(facts)
            #expect(scene.slopeTier == SlopeTier(tier: report.displayTier), "\(Self.hazeCases[index].name) \(tier)")
            #expect(scene.spirit == SpiritMapper.spirit(for: report.displayTier))
            #expect(scene.sketch == InsightsHazeParityTests.sketch(for: report.haze), "\(Self.hazeCases[index].name) \(tier)")
            if report.displayTier == nil {
                #expect(scene.slopeTier == .gentle && scene.sketch.contains(.dashedGround), "显示档 nil（haze 全）→ 虚线坡、Steady")
            }
        }
    }

    @Test("LP4 Step C (.currentEnergy, no answer, no forecast): slope and sketch as the report, spirit unknown whatever the tier; a Recover sustained tier marks a strain day",
          arguments: ReportSceneConsistencyTests.hazeCases.indices)
    func currentEnergyKeepsTheReportInvariant(index: Int) throws {
        let settlement = try Self.contrarySettlement()
        for tier in StatusTier.allCases {
            let report = Self.report(haze: Self.hazeCases[index].facts, tier: tier)
            let facts = SceneInputsBuilder.facts(settlement: settlement, report: report, freshness: .current, language: .zhHans)
            let scene = Self.compose(facts, spiritPolicy: .currentEnergy)
            #expect(scene.slopeTier == SlopeTier(tier: report.displayTier), "\(Self.hazeCases[index].name) \(tier)")
            #expect(scene.sketch == InsightsHazeParityTests.sketch(for: report.haze), "\(Self.hazeCases[index].name) \(tier)")
            #expect(scene.spirit == SceneConstants.Scene.SpiritByTier.steady)
            #expect(scene.spiritReading == SpiritReading(source: .unknown, noReport: .notReported))
            #expect(facts.isAcuteStrain == (report.readiness?.sustainedTier == .recover))
            let stale = SceneInputsBuilder.facts(settlement: settlement, report: report, freshness: .stale, language: .zhHans)
            #expect(!stale.isAcuteStrain, "a stale settlement is no strain day")
        }
    }

    @Test("读报告时才知道的新鲜度：结算过期 → 与 haze 并上 stale 的映射相同；今晨待打分 → 虚线坡（报告的部分原因照画）")
    func freshnessOverridesOnTopOfReport() throws {
        let settlement = try Self.contrarySettlement()
        for facts in [HazeFacts.complete, Self.facts(watch: false, calibrating: true)] {
            let report = Self.report(haze: facts, tier: .go)
            let stale = Self.compose(SceneInputsBuilder.facts(settlement: settlement, report: report, freshness: .stale, language: .zhHans))
            let staleHaze = Haze.full(Array(Set(report.haze.reasons).union([.stale])))
            #expect(stale.sketch == InsightsHazeParityTests.sketch(for: staleHaze))
            #expect(stale.slopeTier == .gentle)
            let pending = Self.compose(SceneInputsBuilder.facts(
                settlement: settlement, report: report, freshness: .pendingNewerCycle(hasSleepRecord: true), language: .zhHans
            ))
            #expect(pending.sketch.contains(.dashedGround) && pending.slopeTier == .gentle)
        }
    }

    /// LP5 (docs/research/2026-10-22-lp5-quality-freshness-audit.md, stale row S3): the `.stale` rewrite changes only the daily
    /// facts; the chronic body-age facts come from the last settlement unchanged, in both `facts` overloads.
    @Test("LP5: the stale rewrite keeps the chronic body-age facts (age line, delta, interval) in both overloads")
    func staleRewriteKeepsChronicFacts() throws {
        let settlement = try Fixture.settlement(statusTier: .care)
        let report = Self.report(haze: .complete, tier: .care)
        let plainCurrent = SceneInputsBuilder.facts(settlement: settlement, freshness: .current, language: .en)
        let plainStale = SceneInputsBuilder.facts(settlement: settlement, freshness: .stale, language: .en)
        let reportCurrent = SceneInputsBuilder.facts(settlement: settlement, report: report, freshness: .current, language: .en)
        let reportStale = SceneInputsBuilder.facts(settlement: settlement, report: report, freshness: .stale, language: .en)
        let pairs: [(current: SettlementFacts, stale: SettlementFacts)] = [(plainCurrent, plainStale), (reportCurrent, reportStale)]
        for pair in pairs {
            #expect(!pair.stale.ageLine.isEmpty && pair.stale.ageLine == pair.current.ageLine)
            #expect(pair.stale.ageDisplayDelta != nil && pair.stale.ageDisplayDelta == pair.current.ageDisplayDelta)
            #expect(pair.stale.ageHalfWidth > 0 && pair.stale.ageHalfWidth == pair.current.ageHalfWidth)
            #expect(pair.stale.isAgeCalibrating == pair.current.isAgeCalibrating)
            let current: SceneParameters = Self.compose(pair.current)
            let stale: SceneParameters = Self.compose(pair.stale)
            #expect(stale.ageLine == current.ageLine)
            #expect(stale.body == current.body)
            #expect(stale.figureOpacity == current.figureOpacity)
            #expect(stale.sketch.isSuperset(of: [.dashedGround, .emptySky]))
        }
    }

    @Test("关闭身体年龄（阶段 7 Task 7）：有报告时与按结算画同一处理——年龄行空、事实位带上关闭；档与线稿态仍按报告")
    func bodyAgeOptOutWithReport() throws {
        let settlement = try Fixture.settlement(statusTier: .recover)
        let report = Self.report(haze: .complete, tier: .go)
        let facts = SceneInputsBuilder.facts(settlement: settlement, report: report, freshness: .current, language: .zhHans, bodyAgeOptOut: true)
        #expect(facts.bodyAgeOptOut && facts.ageLine.isEmpty && facts.statusTier == .go)
        let plain = SceneInputsBuilder.facts(settlement: settlement, freshness: .current, language: .zhHans, bodyAgeOptOut: true)
        #expect(SceneInputsBuilder.facts(settlement: settlement, report: nil, freshness: .current, language: .zhHans, bodyAgeOptOut: true) == plain)
        #expect(Self.compose(facts).ageLine.isEmpty)
    }

    /// 一切正常改几位。
    static func facts(band: Bool = true, week: Bool = true, watch: Bool = true, calibrating: Bool = false) -> HazeFacts {
        HazeFacts(
            isProvisional: false, isScored: true, hasSleepRecord: true, isTravel: false, bandEstablished: band, weekWindowEvaluable: week,
            watchWornYesterday: watch, appleDataAvailable: true, isAgeCalibrating: calibrating, isStale: false
        )
    }

    @Test("报告失败 / 旧周期（没有报告）→ 与只按结算画完全相同：两边都是结算写的那一档（报告核心没建成时结算写持续档）")
    func noReportFallsBackToSettlement() throws {
        for tier in StatusTier.allCases {
            let settlement = try Fixture.settlement(statusTier: tier)
            for freshness in [SettlementFreshness.current, .stale, .pendingNewerCycle(hasSleepRecord: false)] {
                let withNil = SceneInputsBuilder.facts(settlement: settlement, report: nil, freshness: freshness, language: .zhHans)
                #expect(withNil == SceneInputsBuilder.facts(settlement: settlement, freshness: freshness, language: .zhHans))
            }
            let scene = Self.compose(SceneInputsBuilder.facts(settlement: settlement, report: nil, freshness: .current, language: .zhHans))
            #expect(scene.slopeTier == SlopeTier(tier: tier))
        }
    }

    // MARK: - 场景服务端到端

    private func appendReport(_ report: DailyReport, store: VitalsStore, at: Date) async throws {
        try await DailyReportLog.append(report, at: at, store: store)
    }

    @Test("场景服务：按这行结算自己的报告画（结算列是 Steady、报告是 Go → 平地）；画出档即记一次上屏，之后的刷新不再记")
    func sceneServiceDrawsReportAndMarksShown() async throws {
        let harness = try await SceneServiceTests.Harness()
        try await harness.seedNormalDay(settlement: try Fixture.settlement(statusTier: .steady))
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        let report = Self.report(haze: .complete, tier: .go)
        try await appendReport(report, store: harness.store, at: Fixture.at(day: 0, hour: 7.5))

        try await harness.service.refreshAfterSettlement()
        #expect(try await harness.latestSnapshot().snapshot.base.slopeTier == .flat)
        #expect(try await harness.service.currentFacts()?.statusTier == .go, "会话节奏与实验协变量读的也是报告的显示档")
        harness.clock.advance(by: 600)
        try await harness.service.refreshPosition(reason: .postureOrPosition)
        let marks = try await harness.store.events(kind: ReportShown.eventKind)
        #expect(marks.count == 1)
        #expect(try CanonicalJSON.decode(ReportShown.self, from: marks[0].detail) == ReportShown(reportGeneratedAt: report.generatedAt, displayTier: .go))
        #expect(marks[0].recordedAt == Fixture.at(day: 0, hour: 10))
        #expect(try await DailyReportLog.shownMark(store: harness.store, cycleID: CycleID("cycle-0"))?.displayTier == .go)
    }

    @Test("数据删除之后同一个周期号重新连上：上屏记号再记一次（场景服务不在本实例里记「记过了」，风险名单审查第 3 条）")
    func shownMarkAfterErasure() async throws {
        let harness = try await SceneServiceTests.Harness()
        try await harness.seedNormalDay(settlement: try Fixture.settlement(statusTier: .steady))
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        try await appendReport(Self.report(haze: .complete, tier: .go), store: harness.store, at: Fixture.at(day: 0, hour: 7.5))
        try await harness.service.refreshAfterSettlement()
        #expect(try await harness.store.events(kind: ReportShown.eventKind).count == 1)

        try await harness.store.deleteAllRows()
        #expect(try await harness.store.events(kind: ReportShown.eventKind).isEmpty)
        try await harness.seedNormalDay(settlement: try Fixture.settlement(statusTier: .steady))
        try await appendReport(Self.report(haze: .complete, tier: .care), store: harness.store, at: Fixture.at(day: 0, hour: 7.5))
        harness.clock.advance(by: 600)
        try await harness.service.refreshAfterSettlement()
        let marks = try await harness.store.events(kind: ReportShown.eventKind)
        #expect(marks.count == 1)
        #expect(try await DailyReportLog.shownMark(store: harness.store, cycleID: CycleID("cycle-0"))?.displayTier == .care)
    }

    @Test("场景服务：报告 haze 全 → 虚线坡、不记上屏；早于这行结算的报告（上一次结算的）不读，按结算画")
    func sceneServiceIgnoresStaleReportsAndPlaceholders() async throws {
        let harness = try await SceneServiceTests.Harness()
        try await harness.seedNormalDay(settlement: try Fixture.settlement(statusTier: .care))
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        try await appendReport(Self.report(haze: Self.facts(band: false, week: false), tier: .go), store: harness.store, at: Fixture.at(day: 0, hour: 7.5))
        try await harness.service.refreshAfterSettlement()
        let dashed = try await harness.latestSnapshot().snapshot.base
        #expect(dashed.slopeTier == .gentle && dashed.sketch.contains(.dashedGround))
        #expect(try await harness.store.events(kind: ReportShown.eventKind).isEmpty)

        // 结算在 09:00 重写（修正），报告核心没建成：库里只有 07:30 那份 → 不读它，按结算的 Care 画。
        try await harness.store.upsertSettlement(try Fixture.settlement(settledAt: Fixture.at(day: 0, hour: 9), statusTier: .care))
        harness.clock.advance(by: 600)
        try await harness.service.refreshAfterSettlement()
        let fallback = try await harness.latestSnapshot().snapshot.base
        #expect(fallback.slopeTier == .uphill && !fallback.sketch.contains(.dashedGround))
    }

    @Test("常驻不变式：连续 40 天（每天随机的档与 haze、偶有报告缺失），每天快照的坡度档 = 报告显示档、线稿态 = 映射；缺报告的天 = 结算的档")
    func invariantAcrossDays() async throws {
        let harness = try await SceneServiceTests.Harness()
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        var generator = SplitMix64(seed: 20260925)
        let cases = InsightsHazeParityTests.cases.filter { !$0.haze.isStale }
        for day in 0..<40 {
            let settledAt = Fixture.at(day: 0, hour: 7.5).addingTimeInterval(Double(day) * 60)
            let columnTier = StatusTier.allCases[Int(generator.next() % 4)]
            try await harness.store.upsertSettlement(try Fixture.settlement(settledAt: settledAt, statusTier: columnTier))
            let hasReport = generator.next() % 6 != 0
            let facts = cases[Int(generator.next() % UInt64(cases.count))].haze
            let report = Self.report(haze: facts, tier: StatusTier.allCases[Int(generator.next() % 4)], generatedAt: settledAt)
            if hasReport { try await appendReport(report, store: harness.store, at: settledAt) }
            harness.clock.set(settledAt.addingTimeInterval(30))
            try await harness.service.refreshAfterSettlement()
            let base = try await harness.latestSnapshot().snapshot.base
            if hasReport {
                #expect(base.slopeTier == SlopeTier(tier: report.displayTier), "第 \(day) 天")
                // 快照的线稿态还取决于步数是否读到、天气：这里步数与天气都在，恰是 haze 的映射（天空空白另有天气缺失一因，不比）。
                let expected = InsightsHazeParityTests.sketch(for: report.haze)
                #expect(base.sketch.subtracting(.emptySky) == expected.subtracting(.emptySky), "第 \(day) 天 \(report.haze)")
            } else {
                #expect(base.slopeTier == SlopeTier(tier: columnTier), "第 \(day) 天（无报告）")
            }
        }
    }
}

/// 测试用的确定性伪随机（SplitMix64）。
struct SplitMix64 {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
