import Experiment
import Foundation
import Ingestion
import Insights
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 周报 v2 与导出的服务侧（阶段 7 Task 24）：周报与周日推送同一个周序号、推送那条在第二句、事件幂等、跨夏令时、实验的映射、周任务、
/// 加密导出只走现有的加密路径、导出文件不能当备份导入。真实的内存库与通知协调器、串行。
@Suite("InsightsService：周报 v2 与导出", .serialized)
struct InsightsWeeklyTests {

    /// day 5（2026-03-06，星期五）09:00 +08:00；这一周的周报推送在 day 7（星期日）20:00。
    static let friday = Fixture.at(day: 5, hour: 9)
    static let sunday = Fixture.at(day: 7, hour: 20)
    static let weekIndex = WeekIndex.index(of: sunday, calendar: Fixture.calendar)
    static let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)

    /// 周期 c<d>（day d − 1 的 23:00 入睡，夜锚点日 = day d − 1）的一夜与白天：RHR `rhr(d)`、HRV 60、睡 7 小时、7,000 步。
    private static func seed(_ store: VitalsStore, days: ClosedRange<Int>, rhr: (Int) -> Double = { _ in 52 }) async throws {
        for day in days {
            let cycle = Fixture.cycle(startDay: day, id: "c\(day)")
            let start = cycle.start
            let sleep = SleepRecord(
                sleepID: SleepID("s\(day)"), start: start, end: start.addingTimeInterval(8 * 3_600), timezoneOffset: Fixture.offset,
                isNap: false, scoreState: .scored, totalSleepTime: 7 * 3_600, remTime: 5_400, slowWaveTime: 5_400, awakeTime: 1_800,
                respiratoryRate: 14, sleepNeeded: 7.5 * 3_600, updatedAt: start
            )
            let fetched = start.addingTimeInterval(9 * 3_600)
            _ = try await store.ingest(cycle: cycle, fetchedAt: fetched)
            _ = try await store.ingest(sleep: sleep, fetchedAt: fetched)
            _ = try await store.ingest(recovery: RecoveryRecord(
                cycleID: cycle.cycleID, sleepID: sleep.sleepID, scoreState: .scored, userCalibrating: false, restingHeartRate: rhr(day),
                hrvRMSSD: 60, spo2Percentage: 96, skinTempCelsius: 33.4, updatedAt: fetched
            ), fetchedAt: fetched)
            _ = try await store.ingest(appleDaily: AppleDailyRecord(
                cycleID: cycle.cycleID, windowStart: sleep.end, windowEnd: sleep.end.addingTimeInterval(16 * 3_600), steps: 7_000,
                walkingSpeed: 1.25, vo2Max: nil, standHours: 10, heartSampleCount: 150, fetchedAt: fetched
            ), fetchedAt: fetched)
        }
    }

    private static func service(store: VitalsStore, defaults: SharedDefaults, clock: TestClock) -> InsightsService {
        InsightsService(
            store: store, sources: InsightsSources(relabels: { [:] }, crossSource: { nil }, hardwareChanges: { [] }),
            preferences: defaults, now: clock.closure
        )
    }

    private static func finding(_ key: FeatureKey, change: Double, improving: Bool) -> EngineFindingEvent {
        EngineFindingEvent(dayIndex: 0, layer: .longTerm, longTerm: LongTermFinding(
            key: key, cumulativeChange: change, credibleInterval: min(change, 0)...max(change, 0), isImprovement: improving,
            exceedsMDC: true, exceedsMCID: true, evaluatedAtDay: 0
        ), behavior: nil, cycleStart: Fixture.at(day: 3, hour: -1))
    }

    @Test("周报与周日推送同一个周序号与周界；推送选中的那条（真实协调器排的、确认送达的）就是第二句；同一周重跑不重复落事件，内容变了才追加、读口取最后一条")
    func pushedFindingAndIdempotence() async throws {
        let store = try Fixture.makeStore()
        let defaults = makeDefaults()
        let clock = TestClock(Self.friday)
        try await Self.seed(store, days: -60...7, rhr: { $0 >= 2 ? 56 : 52 })
        // 两条长期层发现：睡眠 RHR 恶化（幅度比 1.6）与步速好转——推送按「恶化 > 好转」选前者。
        for event in [Self.finding(.sleepRHR, change: 3.2, improving: false), Self.finding(.walkingSpeed, change: 0.08, improving: true)] {
            try await store.appendEvent(
                cycleID: "c3", kind: EngineService.findingEventKind, detail: try JSONEncoder().encode(event), at: clock.now
            )
        }
        let engine = EngineService(store: store, profile: Self.profile, seed: 1, now: clock.closure)
        let coordinator = NotificationCoordinator(
            store: store, engine: engine, scheduler: FakeNotificationScheduler(), gate: AcuteNotificationGate(
                defaults: defaults, now: clock.closure, calendar: Fixture.calendar
            ), defaults: defaults, now: clock.closure, calendar: Fixture.calendar, isForeground: { false }, language: .en
        )
        await coordinator.appBecameActive()
        clock.set(Fixture.at(day: 8, hour: 8))
        await coordinator.appBecameActive()
        let sent = try await NotificationCoordinator.sentRecords(store: store)
        let pushed = try #require(sent.first { $0.kind == .weekly })
        #expect(pushed.id == "weekly.\(Self.weekIndex)" && pushed.facts.featureKey == FeatureKey.sleepRHR.rawValue)

        let service = Self.service(store: store, defaults: defaults, clock: clock)
        let digest = try await service.assembleWeeklyDigest(weekIndex: Self.weekIndex, calendar: Fixture.calendar)
        // 周界：周一（day 1）… 周日（day 7），与推送同一个周序号。
        #expect(digest.weekIndex == WeekIndex.index(of: pushed.deliverAt, calendar: Fixture.calendar))
        #expect(digest.days == LocalDay(date: Fixture.at(day: 1, hour: 12), calendar: Fixture.calendar)
            ... LocalDay(date: Fixture.at(day: 7, hour: 12), calendar: Fixture.calendar))
        let rhrKey = DigestFinding.key(layer: "longTerm", feature: .sleepRHR, worsening: true)
        #expect(digest.pushedFindingKey == rhrKey)
        #expect(digest.sentences[1] == DigestSentence(topic: .meaningfulTrends, verdict: .changed(
            metric: .sleepingHeartRate, direction: .higher, magnitude: 3.2, unit: .beatsPerMinute, weeks: 8
        )))
        #expect(digest.sentences[2].topic == .meaningfulTrends, "同窗的另一条（步速好转）也在")
        // 第一句：本周睡眠 RHR 比前四周高 4 bpm（周期 c2 起 56：它的夜锚点日是 day 1，本周一）。
        #expect(digest.sentences[0].verdict == .changed(metric: .sleepingHeartRate, direction: .higher, magnitude: 4, unit: .beatsPerMinute, weeks: 1))
        #expect(ReportRenderer.lines(for: digest, language: .en).first
            == "This week your sleeping heart rate averaged 4 bpm higher than over the previous four weeks")

        // 幂等：同一周重跑不落第二条。
        _ = try await service.assembleWeeklyDigest(weekIndex: Self.weekIndex, calendar: Fixture.calendar)
        #expect(try await store.events(kind: WeeklyDigest.eventKind).count == 1)
        #expect(await service.weeklyDigest(weekIndex: Self.weekIndex) == digest)
        // 内容变了（实验开始有了周分析）→ 追加一条，读口取最后一条。
        let analysis = ExperimentAnalysis(
            asOf: try #require(ExperimentAnalysisJob.weekStart(Self.weekIndex + 1, calendar: Fixture.calendar)), totalUnits: 30,
            eligibleUnits: 30, rating: OutcomeAnalysis(
                outcome: .rating, n: 30, main: [:], interaction: nil,
                states: [.walkLength: .observing(n: 30, needed: 60), .readingInterval: .observing(n: 30, needed: 60)],
                directions: [:], recent: [:], decaying: [:], droppedColumns: [], status: .fitted
            ), heartRate: nil, distal: nil, moderators: []
        )
        try await store.appendEvent(
            cycleID: "", kind: AppCoreConstants.ExperimentData.analysisEventKind, detail: try ExperimentCodec.encode(analysis), at: clock.now
        )
        let updated = try await service.assembleWeeklyDigest(weekIndex: Self.weekIndex, calendar: Fixture.calendar)
        #expect(updated.sentences.contains { $0.topic == .experiment })
        #expect(try await store.events(kind: WeeklyDigest.eventKind).count == 2)
        #expect(await service.weeklyDigest(weekIndex: Self.weekIndex) == updated)
        #expect(await service.weeklyDigest(weekIndex: Self.weekIndex + 1) == nil)
    }

    @Test("跨夏令时：纽约 2026-03-08（周日）拨快的那一周，周界仍是周一…周日 7 天，推送与周报同一个周序号；没有任何数据 → 只有「数据还不够」一句")
    func daylightSaving() async throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        let sundayEvening = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 20)))
        let week = WeekIndex.index(of: sundayEvening, calendar: calendar)
        let deliverAt = WeeklyDigestPolicy.nextDelivery(after: try #require(ExperimentAnalysisJob.weekStart(week, calendar: calendar)), calendar: calendar)
        #expect(deliverAt == sundayEvening)
        let clock = TestClock(sundayEvening)
        let service = Self.service(store: try Fixture.makeStore(), defaults: makeDefaults(), clock: clock)
        let digest = try await service.assembleWeeklyDigest(weekIndex: week, calendar: calendar)
        #expect(digest.days == LocalDay(year: 2026, month: 3, day: 2)...LocalDay(year: 2026, month: 3, day: 8))
        #expect(digest.weekIndex == WeekIndex.index(of: deliverAt, calendar: calendar))
        #expect(digest.sentences == [DigestSentence(topic: .weekVersusMonth, verdict: .insufficientData(metric: .hrv))])
    }

    @Test("周任务：组装上一周（与推送同一个周序号）；这一代还没有数据产品服务时抛错（运行器不记、下次补跑）")
    func weeklyJob() async throws {
        let store = try Fixture.makeStore()
        let clock = TestClock(Fixture.at(day: 8, hour: 8))
        let slot = InsightsServiceSlot()
        let job = WeeklyDigestJob(insights: { slot.current }, calendar: Fixture.calendar)
        await #expect(throws: WeeklyDigestJob.ServiceUnavailable.self) { try await job.run(weekIndex: Self.weekIndex + 1) }
        slot.set(Self.service(store: store, defaults: makeDefaults(), clock: clock))
        try await job.run(weekIndex: Self.weekIndex + 1)
        let digests = try await InsightsService.digests(store: store)
        #expect(digests.map(\.weekIndex) == [Self.weekIndex])
        #expect(job.id == "weeklyDigest" && job.everyWeeks == 1)
    }

    @Test("实验的映射：关闭或没有周分析 → 省略；还在随机化的报四态与读段数（还在观察的给所需读段）；本周刚定案的报一次；回表的不报")
    func experimentFacts() throws {
        let cutoff = Fixture.at(day: 8, hour: 0)
        let estimate = FactorEstimate(
            factor: .walkLength, n: 90, estimate: 0.1, standardError: 0.13, csLower: -0.3, csUpper: 0.5, fixedNLower: -0.15,
            fixedNUpper: 0.35
        )
        let rating = OutcomeAnalysis(
            outcome: .rating, n: 120, main: [.walkLength: estimate], interaction: nil,
            states: [.walkLength: .observing(n: 90, needed: 60), .readingInterval: .probablyNoDifference],
            directions: [:], recent: [:], decaying: [:], droppedColumns: [], status: .fitted
        )
        let analysis = ExperimentAnalysis(asOf: cutoff, totalUnits: 120, eligibleUnits: 120, rating: rating, heartRate: nil, distal: nil, moderators: [])
        #expect(DigestExperimentFacts.facts(analysis: analysis, lifecycle: .initial, enabled: false, cutoff: cutoff).isEmpty)
        #expect(DigestExperimentFacts.facts(analysis: nil, lifecycle: .initial, enabled: true, cutoff: cutoff).isEmpty)
        let running = DigestExperimentFacts.facts(analysis: analysis, lifecycle: .initial, enabled: true, cutoff: cutoff)
        #expect(running.map(\.factorKey) == ["walkLength", "readingInterval"])
        #expect(running[0].verdict == .observing && running[0].units == 90)
        #expect((running[0].estimatedUnitsNeeded ?? 0) > 90)
        #expect(running[1] == ExperimentStatusFact(factorKey: "readingInterval", verdict: .probablyNoDifference, units: 0, estimatedUnitsNeeded: nil))
        // 读段定案在本周（concludedAt = 截止）→ 报一次；定案在更早 → 不报；走动回表 → 不报。
        let concluded = ExperimentLifecycleState(
            modes: [.walkLength: .tableDefault, .readingInterval: .fixedLow], concludedAt: [.readingInterval: cutoff]
        )
        #expect(DigestExperimentFacts.facts(analysis: analysis, lifecycle: concluded, enabled: true, cutoff: cutoff).map(\.verdict)
            == [.probablyNoDifference])
        let earlier = ExperimentLifecycleState(modes: [.readingInterval: .fixedHigh], concludedAt: [.readingInterval: cutoff.addingTimeInterval(-7 * 86_400)])
        #expect(DigestExperimentFacts.facts(analysis: analysis, lifecycle: earlier, enabled: true, cutoff: cutoff).map(\.factorKey) == ["walkLength"])
    }

    @Test("加密导出：只经加密备份同一个函数（AES-GCM + PBKDF2）；口令解开得到同一份导出与 CSV；按受众裁剪；导出文件不能当备份导入，什么都不写")
    func encryptedExport() async throws {
        let store = try Fixture.makeStore()
        let defaults = makeDefaults()
        try await Self.seed(store, days: -40...0)
        let clock = TestClock(Fixture.at(day: 1, hour: 9))
        let service = Self.service(store: store, defaults: defaults, clock: clock)
        let days = LocalDay(date: Fixture.at(day: -30, hour: 12), calendar: Fixture.calendar)
            ... LocalDay(date: Fixture.at(day: 0, hour: 12), calendar: Fixture.calendar)
        let data = try await service.encryptedExport(audience: .doctor, days: days, passphrase: "correct horse", iterations: 1_000)
        #expect(!String(decoding: data, as: UTF8.self).contains("sleepingHeartRate"), "密文里看不到明文")
        let envelope = try VitalsExport.decrypt(data, passphrase: "correct horse")
        let file = try #require(WellnessExportFile.decode(envelope))
        #expect(file.export.audience == .doctor && file.export.excludesBodyAge && file.export.monthly[.bodyAge] == nil)
        #expect(file.export == (await service.wellnessExport(audience: .doctor, days: days)))
        #expect(file.csv.hasPrefix("date,hrv,sleepingHeartRate,") && !file.csv.contains("bodyAge"))
        #expect(envelope.observations.isEmpty && envelope.settlements.isEmpty && envelope.journalTags.isEmpty)
        #expect(throws: ExportError.wrongPassphrase) { _ = try VitalsExport.decrypt(data, passphrase: "wrong") }
        // 关闭身体年龄 → 给自己的导出也不含。
        var preferences = AppPreferences.load(from: defaults)
        preferences.bodyAgeOptOut = true
        preferences.save(to: defaults)
        #expect(await service.wellnessExport(audience: .personal, days: days)?.excludesBodyAge == true)

        // 拿导出文件当备份导入：拒绝、库里一条也没多。
        let before = try await store.eventCount()
        await #expect(throws: WellnessExportFile.NotABackup.self) {
            _ = try await BackupImport.run(
                envelope, store: store, defaults: defaults, gate: PipelineGate(), adoptRestoredState: { _ in }, engine: { nil }
            )
        }
        #expect(try await store.eventCount() == before)
    }

    @Test("对拍：导出的免责句与方法页逐字相同；周报发现的层名 = NotificationLayer 的 rawValue；rankedEligible 的第一条就是 select 选的")
    func parity() {
        #expect(ReportCopy.exportDisclaimer == MethodsContent.disclaimer)
        #expect(DigestFinding.layerLongTerm == NotificationLayer.longTerm.rawValue)
        #expect(DigestFinding.layerBehavior == NotificationLayer.behavior.rawValue)
        let at = Self.friday
        let candidates = [
            DigestCandidate(layer: .longTerm, featureKey: "sleepRHR", worsening: false, magnitudeRatio: 1.2, probability: nil, recordedAt: at),
            DigestCandidate(layer: .longTerm, featureKey: "vo2Max", worsening: true, magnitudeRatio: 1.1, probability: nil, recordedAt: at),
            DigestCandidate(layer: .behavior, featureKey: "steps", worsening: true, magnitudeRatio: 3, probability: 0.99, recordedAt: at),
        ]
        let ranked = WeeklyDigestPolicy.rankedEligible(
            candidates: candidates, delivered: [], guards: NotificationGuards(), since: .distantPast, deliverAt: Self.sunday
        )
        #expect(ranked.map(\.featureKey) == ["vo2Max", "sleepRHR", "steps"])
        let record = WeeklyDigestPolicy.select(
            candidates: candidates, delivered: [], guards: NotificationGuards(), since: .distantPast, weeklyAction: nil,
            deliverAt: Self.sunday, weekIndex: Self.weekIndex
        )
        #expect(record?.facts.featureKey == ranked.first?.featureKey)
    }
}
