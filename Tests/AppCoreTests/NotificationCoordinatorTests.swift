import Foundation
import Ingestion
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 通知协调器（阶段 4 Task 12）：真实的内存库与引擎服务（不跑引擎，只读库里的事件与快照）+ 假调度器。
/// 事件表是唯一真相：急性决定读 `engineRun`、周报读 `finding`、抑制读 `crossSourceRHR` 与 App Group，送达与反馈都落事件。
@Suite("通知协调器（阶段 4 Task 12）", .serialized)
struct NotificationCoordinatorTests {
    /// day 5（2026-03-06，星期五）09:00 +08:00；本周周报在 day 7（星期日）20:00。
    static let friday = Fixture.at(day: 5, hour: 9)
    static let sunday = Fixture.at(day: 7, hour: 20)
    static let weekIndex = WeekIndex.index(of: sunday, calendar: Fixture.calendar)
    static let weeklyID = "weekly.\(weekIndex)"
    static let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)

    struct Harness {
        let store: VitalsStore
        let engine: EngineService
        let scheduler: FakeNotificationScheduler
        let gate: AcuteNotificationGate
        let defaults: SharedDefaults
        let clock: TestClock
        let foreground: TestFlag
        let coordinator: NotificationCoordinator

        init(now: Date = NotificationCoordinatorTests.friday, store: VitalsStore? = nil, defaults: SharedDefaults? = nil,
             clock: TestClock? = nil, weeklyAction: (@Sendable (Date, Int) async -> WeeklyActionCandidate?)? = nil) throws {
            let store = try store ?? Fixture.makeStore()
            let defaults = defaults ?? makeDefaults()
            let clock = clock ?? TestClock(now)
            let foreground = TestFlag(false)
            self.store = store
            self.defaults = defaults
            self.clock = clock
            self.foreground = foreground
            engine = EngineService(store: store, profile: NotificationCoordinatorTests.profile, seed: 1, now: clock.closure)
            scheduler = FakeNotificationScheduler()
            gate = AcuteNotificationGate(defaults: defaults, now: clock.closure, calendar: Fixture.calendar)
            coordinator = NotificationCoordinator(
                store: store, engine: engine, scheduler: scheduler, gate: gate, defaults: defaults,
                now: clock.closure, calendar: Fixture.calendar, isForeground: { foreground.isOn }, weeklyAction: weeklyAction,
                language: .zhHans
            )
        }

        /// 周期 `c<day>`（行下标 = day）的引擎输出落 engineRun 事件，并写这个周期的结算（`latestSettlement()` 就是它）。
        /// `baselineZ` and `acute` are the night's baseline z and acute verdict (the secondary channel, decision 12 F4).
        func settle(
            day: Int, red: Bool, statistic: Double = 5, threshold: Double? = 4, labels: Set<ContextLabel> = [],
            baselineZ: [AcuteChannel: Double] = [:], acute: AcuteVerdict = .none
        ) async throws {
            let output = DailyEngineOutput(
                cycleID: CycleID("c\(day)"), dayIndex: day,
                activeLayers: ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: true, behavior: true, swcBand: true),
                labels: labels, features: [:], baselineZ: baselineZ, acute: acute, acuteIsYellow: false,
                cusumStatistic: statistic, cusumIsRed: red, cusumThreshold: threshold, band: .unavailable,
                longTermFindings: [], behaviorFindings: [], degradations: []
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            try await store.appendEvent(
                cycleID: "c\(day)", kind: EngineService.engineRunEventKind, detail: try encoder.encode(output), at: clock.now
            )
            try await store.upsertSettlement(try Fixture.settlement(cycleID: "c\(day)", sleepID: "s\(day)", settledAt: clock.now))
        }

        /// 一条长期层发现事件（记录时刻 = 此刻）。`cycleStart` 为 nil 时与这一版之前落的事件同形（没有这个键）。
        func addLongTermFinding(
            _ key: FeatureKey, change: Double, improving: Bool, cycleID: String = "", cycleStart: Date? = nil
        ) async throws {
            let event = EngineFindingEvent(dayIndex: 0, layer: .longTerm, longTerm: LongTermFinding(
                key: key, cumulativeChange: change, credibleInterval: min(change, 0)...max(change, 0), isImprovement: improving,
                exceedsMDC: true, exceedsMCID: true, evaluatedAtDay: 0
            ), behavior: nil, cycleStart: cycleStart)
            try await store.appendEvent(
                cycleID: cycleID, kind: EngineService.findingEventKind, detail: try JSONEncoder().encode(event), at: clock.now
            )
        }

        /// 「设备不一致」= 阶段 7 的 `shifted`（唯一抑制的状态）；一致 = 学完的 `consistent`。
        func setCrossSource(inconsistent: Bool) async throws {
            try await setCrossSource(
                inconsistent
                    ? .shifted(since: "2026-03-01", offset: 9, band: 4...14, recentMedian: 1.5)
                    : .consistent(offset: 9, band: 4...14)
            )
        }

        func setCrossSource(_ state: CrossSourceRHRState, unusualOffset: Bool = false) async throws {
            let status = CrossSourceRHRStatus(latestDate: "2026-03-06", recentDifferences: [], state: state, unusualOffset: unusualOffset)
            try await setCrossSource(detail: try JSONEncoder().encode(status))
        }

        func setCrossSource(detail: Data) async throws {
            try await store.appendEvent(cycleID: "", kind: CrossSourceRHRCheck.eventKind, detail: detail, at: clock.now)
        }

        func records(_ kind: String) async throws -> [NotificationRecord] {
            try await store.events(kind: kind).map { try CanonicalJSON.decode(NotificationRecord.self, from: $0.detail) }
        }

        func feedback() async throws -> [NotificationFeedback] {
            try await store.events(kind: AppCoreConstants.Notification.feedbackEventKind)
                .map { try CanonicalJSON.decode(NotificationFeedback.self, from: $0.detail) }
        }

        func revisions() async throws -> [NotificationRevision] {
            try await store.events(kind: AppCoreConstants.Notification.revisedEventKind)
                .map { try CanonicalJSON.decode(NotificationRevision.self, from: $0.detail) }
        }

        func updates() async throws -> [NotificationUpdate] {
            try await store.events(kind: AppCoreConstants.Notification.updatedEventKind)
                .map { try CanonicalJSON.decode(NotificationUpdate.self, from: $0.detail) }
        }

        func scheduledIDs() async -> [String] {
            await scheduler.scheduled.map(\.id)
        }
    }

    static let sent = AppCoreConstants.Notification.sentEventKind
    static let scheduled = AppCoreConstants.Notification.scheduledEventKind

    @Test("协调器：结算后急性决定落 notificationSent 并调度；周报落 notificationScheduled；同一周期重结算不重推")
    func settlementDecidesAcuteAndSchedulesWeekly() async throws {
        let harness = try Harness()
        try await harness.addLongTermFinding(.sleepRHR, change: 3, improving: false)
        try await harness.settle(day: 100, red: true, labels: [.training])
        await harness.coordinator.afterSettlement()

        let sent = try await harness.records(Self.sent)
        #expect(sent.map(\.id) == ["acute.c100"])
        #expect(sent.first?.kind == .acuteInitial)
        #expect(sent.first?.facts.cause == .label("TRAINING"))
        let specs = await harness.scheduler.scheduled
        let acute = try #require(specs.first { $0.id == "acute.c100" })
        #expect(acute.at == Self.friday && acute.isTimeSensitive)
        #expect(acute.categoryID == AppCoreConstants.Notification.feedbackCategoryID)
        #expect(acute.body == NotificationCopy.render(try #require(sent.first), language: .zhHans).body)

        let weekly = try #require(specs.first { $0.id == Self.weeklyID })
        #expect(weekly.at == Self.sunday && !weekly.isTimeSensitive)
        #expect(weekly.categoryID == AppCoreConstants.Notification.feedbackCategoryID)
        let scheduledRecords = try await harness.records(Self.scheduled)
        #expect(scheduledRecords.count == 1)
        #expect(scheduledRecords.first?.facts.featureKey == "sleepRHR")
        #expect(await harness.gate.countToday() == 1)

        // 临时 → 正式：同一周期再结算一次（统计量变了），不重推；周报内容没变，不再落 notificationScheduled。
        harness.clock.advance(by: 3_600)
        try await harness.settle(day: 100, red: true, statistic: 6)
        await harness.coordinator.afterSettlement()
        #expect(try await harness.records(Self.sent).count == 1)
        #expect(await harness.scheduledIDs().filter { $0.hasPrefix("acute.") } == ["acute.c100"])
        #expect(try await harness.records(Self.scheduled).count == 1)
    }

    @Test("当日已推一条 → 第二条被日闸拒绝（不落 notificationSent、不调度）")
    func dailyGateRejectsSecondPushSameDay() async throws {
        let harness = try Harness(now: Fixture.at(day: 5, hour: 8))
        try await harness.settle(day: 100, red: true)
        await harness.coordinator.afterSettlement()
        // 同一当地日的晚些时候，另一个事件（相隔 > 7 天的新红夜）也想首推。
        harness.clock.set(Fixture.at(day: 5, hour: 20))
        try await harness.settle(day: 108, red: true)
        await harness.coordinator.afterSettlement()
        #expect(try await harness.records(Self.sent).map(\.id) == ["acute.c100"])
        #expect(await harness.scheduledIDs().filter { $0.hasPrefix("acute.") } == ["acute.c100"])

        // 次日另一个新事件照常。
        harness.clock.set(Fixture.at(day: 6, hour: 8))
        try await harness.settle(day: 116, red: true)
        await harness.coordinator.afterSettlement()
        #expect(try await harness.records(Self.sent).map(\.id) == ["acute.c100", "acute.c116"])
    }

    @Test("已推的夜改标 TRANSIENT_IMMUNE → 追加 notificationRevised、不推；只追加一次")
    func transientImmuneRelabelRevisesHistory() async throws {
        let harness = try Harness()
        try await harness.settle(day: 100, red: true)
        await harness.coordinator.afterSettlement()
        #expect(try await harness.revisions().isEmpty)

        // 第 3–4 夜回到带内，引擎把簇（含第 100 夜）改标 TRANSIENT_IMMUNE；快照落库（本引擎实例没跑过，读库）。
        var snapshot = EngineSnapshot.initial(profile: Self.profile, seed: 1, calibrationSimulations: 10)
        snapshot.relabels = [99: .transientImmune, 100: .transientImmune, 101: .exogenous]
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try await harness.store.saveEngineSnapshot(try encoder.encode(snapshot), engineVersion: ModelEngine.version, at: Self.friday)
        harness.clock.set(Fixture.at(day: 6, hour: 8))
        try await harness.settle(day: 103, red: false, statistic: 0)
        await harness.coordinator.afterSettlement()
        #expect(try await harness.revisions() == [
            NotificationRevision(notificationID: "acute.c100", dayIndex: 100, label: "TRANSIENT_IMMUNE", revisedAt: Fixture.at(day: 6, hour: 8)),
        ])
        #expect(await harness.scheduledIDs().filter { $0.hasPrefix("acute.") } == ["acute.c100"], "改写不推送")

        harness.clock.advance(by: 3_600)
        await harness.coordinator.afterSettlement()
        #expect(try await harness.revisions().count == 1)
    }

    @Test("送达确认：过了送达时刻的周报在下次运行落 notificationSent；之前不落；确认后下周从这条之后选题")
    func pastWeeklyIsConfirmedOnNextRun() async throws {
        let harness = try Harness()
        try await harness.addLongTermFinding(.vo2Max, change: -1.5, improving: false)
        await harness.coordinator.appBecameActive()
        #expect(await harness.scheduledIDs() == [Self.weeklyID])

        harness.clock.set(Self.sunday.addingTimeInterval(-60))
        await harness.coordinator.appBecameActive()
        #expect(try await harness.records(Self.sent).isEmpty, "还没到送达时刻")

        harness.clock.set(Self.sunday.addingTimeInterval(3_600))
        await harness.coordinator.appBecameActive()
        let sent = try await harness.records(Self.sent)
        #expect(sent.map(\.id) == [Self.weeklyID])
        #expect(sent.first?.deliverAt == Self.sunday && sent.first?.facts.featureKey == "vo2Max")
        // 下一周：同一条发现已在上次周报之前，不再选；没有候选 → 取消下周的 id。
        #expect(await harness.scheduler.cancelled.last == "weekly.\(Self.weekIndex + 1)")

        await harness.coordinator.appBecameActive()
        #expect(try await harness.records(Self.sent).count == 1, "确认只落一次")
    }

    @Test("没有候选时取消本周 id；已预约的周报候选消失（设备不一致）→ 取消且不再确认送达")
    func noCandidateCancelsThisWeek() async throws {
        let harness = try Harness()
        await harness.coordinator.appBecameActive()
        #expect(await harness.scheduler.cancelled == [Self.weeklyID])
        #expect(await harness.scheduler.scheduled.isEmpty)

        try await harness.addLongTermFinding(.sleepRHR, change: 3, improving: false)
        await harness.coordinator.appBecameActive()
        #expect(await harness.scheduledIDs() == [Self.weeklyID])

        try await harness.setCrossSource(inconsistent: true)
        await harness.coordinator.appBecameActive()
        #expect(await harness.scheduler.cancelled == [Self.weeklyID, Self.weeklyID])
        harness.clock.set(Self.sunday.addingTimeInterval(3_600))
        await harness.coordinator.appBecameActive()
        #expect(try await harness.records(Self.sent).isEmpty, "取消了的周报不算送达")
    }

    @Test("首次回填：此刻才记下的 9 周前周期的发现不进周报（按发现所在周期判龄）；带 cycleStart 的事件直接用它，旧事件按周期号查库")
    func backfilledOldFindingsDoNotReachWeekly() async throws {
        let harness = try Harness()
        let fetchedAt = Self.friday
        _ = try await harness.store.ingest(cycle: Fixture.cycle(startDay: -55, id: "old"), fetchedAt: fetchedAt)
        _ = try await harness.store.ingest(cycle: Fixture.cycle(startDay: 1, id: "recent"), fetchedAt: fetchedAt)

        // 新事件：cycleStart 在 9 周前 → 作废。
        try await harness.addLongTermFinding(
            .sleepRHR, change: 4, improving: false, cycleID: "old", cycleStart: Fixture.at(day: -56, hour: 23)
        )
        // 旧事件（没有 cycleStart 键）：按周期号 "old" 查到 9 周前 → 作废。
        try await harness.addLongTermFinding(.vo2Max, change: -2, improving: false, cycleID: "old")
        await harness.coordinator.appBecameActive()
        #expect(await harness.scheduler.cancelled == [Self.weeklyID])
        #expect(await harness.scheduledIDs().isEmpty)

        // 旧事件、周期在 5 天前 → 有效；查不到周期号（占位行、空串）的旧事件退回记录时刻，照旧有效。
        try await harness.addLongTermFinding(.walkingSpeed, change: -0.2, improving: false, cycleID: "recent")
        await harness.coordinator.appBecameActive()
        #expect(try await harness.records(Self.scheduled).map { $0.facts.featureKey } == ["walkingSpeed"])
        try await harness.addLongTermFinding(.sleepRHR, change: 9, improving: false, cycleID: "missing-2026-03-04")
        await harness.coordinator.appBecameActive()
        #expect(try await harness.records(Self.scheduled).map { $0.facts.featureKey } == ["walkingSpeed", "sleepRHR"])
    }

    @Test("同一周期的发现被细化（恶化 → 改善）：周报只看最后一版，不再按旧版的「恶化」挑（R-P5-C6）")
    func refinedFindingSupersedesEarlierVersion() async throws {
        let harness = try Harness()
        try await harness.addLongTermFinding(.sleepRHR, change: 4, improving: false, cycleID: "c1")
        await harness.coordinator.appBecameActive()
        #expect(try await harness.records(Self.scheduled).last?.facts.worsening == true)

        harness.clock.advance(by: 3_600)
        try await harness.addLongTermFinding(.sleepRHR, change: -2, improving: true, cycleID: "c1")
        await harness.coordinator.appBecameActive()
        let last = try #require(try await harness.records(Self.scheduled).last)
        #expect(last.facts.featureKey == "sleepRHR")
        #expect(last.facts.worsening == false, "两版都当候选时排序会挑恶化的旧版")
    }

    @Test("每次重算覆盖同一 id：更强的发现到来 → 同一 id 改约；内容不变不重复落审计事件")
    func recomputeOverwritesSameID() async throws {
        let harness = try Harness()
        try await harness.addLongTermFinding(.vo2Max, change: -1.2, improving: false)
        await harness.coordinator.appBecameActive()
        harness.clock.advance(by: 86_400)
        try await harness.addLongTermFinding(.sleepRHR, change: 4, improving: false)
        await harness.coordinator.appBecameActive()
        await harness.coordinator.afterSettlement()

        #expect(Set(await harness.scheduledIDs()) == [Self.weeklyID])
        let specs = await harness.scheduler.scheduled
        #expect(specs.count == 3)
        #expect(specs[0].body != specs[1].body)
        #expect(specs[1] == specs[2])
        #expect(try await harness.records(Self.scheduled).map { $0.facts.featureKey } == ["vo2Max", "sleepRHR"])
    }

    @Test("反馈事件落库并进入收紧计算：6 条急性「无关」→ 一级，统计量不到 1.25 h 的红夜不再推；未知 id 不落")
    func feedbackIsLoggedAndTightens() async throws {
        let harness = try Harness(now: Fixture.at(day: 1, hour: 9))
        // 6 个事件，各首推一次（相隔 > 7 天、每天一条），每条都反馈「无关」。
        for index in 0..<6 {
            harness.clock.set(Fixture.at(day: 1 + index, hour: 9))
            try await harness.settle(day: 100 + 10 * index, red: true)
            await harness.coordinator.afterSettlement()
            await harness.coordinator.recordFeedback(notificationID: "acute.c\(100 + 10 * index)", useful: false)
        }
        let feedback = try await harness.feedback()
        #expect(feedback.count == 6)
        #expect(feedback.allSatisfy { $0.layer == .acute && !$0.useful })
        #expect(feedback.first == NotificationFeedback(notificationID: "acute.c100", layer: .acute, useful: false, at: Fixture.at(day: 1, hour: 9)))
        #expect(DetectorTightening.levels(feedback: feedback)[.acute] == 1)

        await harness.coordinator.recordFeedback(notificationID: "acute.unknown", useful: true)
        #expect(try await harness.feedback().count == 6)

        harness.clock.set(Fixture.at(day: 8, hour: 9))
        try await harness.settle(day: 200, red: true, statistic: 4.9, threshold: 4)
        await harness.coordinator.afterSettlement()
        #expect(try await harness.records(Self.sent).count == 6, "4.9 < 1.25 × 4：收紧后不推")
        harness.clock.set(Fixture.at(day: 9, hour: 9))
        try await harness.settle(day: 210, red: true, statistic: 5.1, threshold: 4)
        await harness.coordinator.afterSettlement()
        #expect(try await harness.records(Self.sent).last?.id == "acute.c210")
    }

    @Test("周报的反馈：还没确认送达的周报被点了反馈 → 先确认送达，再按它的层记")
    func weeklyFeedbackConfirmsDelivery() async throws {
        let harness = try Harness()
        try await harness.addLongTermFinding(.vo2Max, change: -1.5, improving: false)
        await harness.coordinator.appBecameActive()
        harness.clock.set(Self.sunday.addingTimeInterval(600))
        await harness.coordinator.recordFeedback(notificationID: Self.weeklyID, useful: true)
        #expect(try await harness.records(Self.sent).map(\.id) == [Self.weeklyID])
        #expect(try await harness.feedback() == [
            NotificationFeedback(notificationID: Self.weeklyID, layer: .longTerm, useful: true, at: Self.sunday.addingTimeInterval(600)),
        ])
    }

    @Test("抑制链：跨源不一致（库里的 crossSourceRHR 事件）、交给 WHOOP（偏好）、readiness（App Group）逐一接进决定")
    func guardsAreReadFromStoreAndDefaults() async throws {
        let harness = try Harness(now: Fixture.at(day: 1, hour: 9))
        try await harness.setCrossSource(inconsistent: true)
        try await harness.settle(day: 100, red: true)
        await harness.coordinator.afterSettlement()
        #expect(try await harness.records(Self.sent).isEmpty, "设备不一致")

        harness.clock.set(Fixture.at(day: 2, hour: 9))
        try await harness.setCrossSource(inconsistent: false)
        AppPreferences(defersAcuteAlertsToWhoop: true).save(to: harness.defaults)
        try await harness.settle(day: 110, red: true)
        await harness.coordinator.afterSettlement()
        #expect(try await harness.records(Self.sent).isEmpty, "交给 WHOOP")

        harness.clock.set(Fixture.at(day: 3, hour: 9))
        AppPreferences().save(to: harness.defaults)
        NotificationReadiness.save([.longTerm, .behavior], to: harness.defaults)
        try await harness.settle(day: 120, red: true)
        await harness.coordinator.afterSettlement()
        #expect(try await harness.records(Self.sent).isEmpty, "急性层 readiness 关")

        harness.clock.set(Fixture.at(day: 4, hour: 9))
        NotificationReadiness.save(Set(NotificationLayer.allCases), to: harness.defaults)
        harness.foreground.set(true)
        try await harness.settle(day: 124, red: true)
        await harness.coordinator.afterSettlement()
        let sent = try await harness.records(Self.sent)
        #expect(sent.map(\.id) == ["acute.c124"])
        #expect(sent.first?.kind == .acuteInitial, "此前 100 / 110 / 120 都没送出：同一事件里第一个实际送出的是首推")
        #expect(sent.first?.channel == .banner, "前台")
    }

    @Test("抑制读 suppressesRHRAlerts（阶段 7 Task 5）：只有 shifted 挡急性红色；学习、重学、异常偏移的 consistent 与阶段 7 之前的旧事件都不挡")
    func onlyShiftedSuppressesAcute() async throws {
        let harness = try Harness(now: Fixture.at(day: 1, hour: 9))
        let cases: [(label: String, set: () async throws -> Void, suppressed: Bool)] = [
            ("learning", { try await harness.setCrossSource(.learning(daysWithDifference: 20)) }, false),
            ("shifted", { try await harness.setCrossSource(.shifted(since: "2026-03-01", offset: 9, band: 4...14, recentMedian: 1.5)) }, true),
            ("relearning", { try await harness.setCrossSource(.relearning(since: "2026-03-02")) }, false),
            ("unusual offset", { try await harness.setCrossSource(.consistent(offset: -8, band: -13 ... -3), unusualOffset: true) }, false),
            // 阶段 7 之前的事件：固定带判的「不一致」不再抑制（裁定 R-P7-G11）。
            ("legacy", {
                try await harness.setCrossSource(detail: Data(#"{"isInconsistent":true,"latestDate":"2026-03-06","recentDifferences":[]}"#.utf8))
            }, false),
        ]
        var expectedSent = 0
        for (index, item) in cases.enumerated() {
            // 相邻两例隔 8 天以上的红色夜：各自是新事件的首推（不被 7 天内的升级合并）。
            harness.clock.set(Fixture.at(day: 1 + index, hour: 9))
            try await item.set()
            try await harness.settle(day: 100 + 10 * index, red: true)
            await harness.coordinator.afterSettlement()
            if !item.suppressed { expectedSent += 1 }
            #expect(try await harness.records(Self.sent).count == expectedSent, "\(item.label)")
        }
    }

    @Test("readiness：没存过是三层全开；存的内容解不开也按全开；往返相等")
    func readinessDefaultsToAllLayers() {
        let defaults = makeDefaults()
        #expect(NotificationReadiness.load(from: defaults) == Set(NotificationLayer.allCases))
        NotificationReadiness.save([.acute], to: defaults)
        #expect(NotificationReadiness.load(from: defaults) == [.acute])
        defaults.defaults.set(Data("not json".utf8), forKey: AppCoreConstants.Notification.readinessDefaultsKey)
        #expect(NotificationReadiness.load(from: defaults) == Set(NotificationLayer.allCases))
    }

    @Test("触发中枢：结算成功后调协调器（急性推送）；进前台没有新结算时确认周报")
    func triggerHubCallsCoordinator() async throws {
        let scene = try await SceneServiceTests.Harness(now: Self.friday)
        try await scene.seedNormalDay()
        await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        let harness = try Harness(store: scene.store, defaults: scene.defaults, clock: scene.clock)
        try await harness.settle(day: 100, red: true)
        try await harness.addLongTermFinding(.vo2Max, change: -1.5, improving: false)
        let settlement = FakeSettlementPerformer(result: .settled(CycleID("c100")))
        let hub = TriggerHub(
            coordinator: settlement, scene: scene.service, health: scene.health, now: scene.clock.closure,
            notifications: harness.coordinator
        )
        await hub.appBecameActive()
        #expect(try await harness.records(Self.sent).map(\.id) == ["acute.c100"])
        #expect(await harness.scheduledIDs().contains(Self.weeklyID))

        await settlement.setResult(.alreadySettled(CycleID("c100")))
        scene.clock.set(Self.sunday.addingTimeInterval(3_600))
        await hub.appBecameActive()
        #expect(try await harness.records(Self.sent).map(\.id) == ["acute.c100", Self.weeklyID])
    }

    @Test("One push per red cluster (decision 12, F3): a later red night logs notificationUpdated and schedules nothing; the card shows it")
    func laterRedNightUpdatesTheCardWithoutAPush() async throws {
        let harness = try Harness(now: Fixture.at(day: 5, hour: 8))
        try await harness.settle(day: 100, red: true)
        await harness.coordinator.afterSettlement()
        #expect(try await harness.records(Self.sent).map(\.id) == ["acute.c100"])

        // Two days later the cluster is red again, with breathing rate above range: no push, a card update.
        // (`latestSettlement()` orders by settlement time, so each night settles at its own moment.)
        harness.clock.set(Fixture.at(day: 7, hour: 7.5))
        try await harness.settle(day: 101, red: false, statistic: 4.5)
        harness.clock.set(Fixture.at(day: 7, hour: 8))
        try await harness.settle(day: 102, red: true, labels: [.late], baselineZ: [.respiratoryRate: 2.4])
        await harness.coordinator.afterSettlement()
        #expect(try await harness.records(Self.sent).map(\.id) == ["acute.c100"], "no second push")
        #expect(await harness.scheduledIDs().filter { $0.hasPrefix("acute.") } == ["acute.c100"])
        #expect(await harness.gate.countToday() == 0, "the update spends no daily push")
        let updates = try await harness.updates()
        #expect(updates.map(\.notificationID) == ["acute.c100"])
        let update = try #require(updates.first)
        #expect(update.cycleID == "c102" && update.dayIndex == 102 && update.updatedAt == Fixture.at(day: 7, hour: 8))
        #expect(update.facts.consecutiveNights == 3)
        #expect(update.facts.cause == .label("LATE"))
        #expect(update.facts.secondaryChannel == "respiratoryRate")

        // The same night settled again with the same facts: not logged twice. With new facts: logged, the card shows the newer.
        harness.clock.advance(by: 3_600)
        await harness.coordinator.afterSettlement()
        #expect(try await harness.updates().count == 1)
        try await harness.settle(day: 102, red: true, labels: [.late, .training], baselineZ: [.respiratoryRate: 2.4])
        await harness.coordinator.afterSettlement()
        let causes = try await harness.updates().compactMap(\.facts.cause)
        #expect(causes == [CauseHint.label("LATE"), CauseHint.label("TRAINING")])

        // Opening the push: the card shows the latest night, without the first push's health-professional line (F13).
        let landing = try #require(NotificationLandingResolver.landing(
            notificationID: "acute.c100",
            records: try await NotificationCoordinator.landingRecords(store: harness.store, defaults: harness.defaults, at: harness.clock.now),
            updates: try await NotificationCoordinator.landingUpdates(store: harness.store),
            language: .en
        ))
        let latest = try #require(try await harness.updates().last)
        #expect(landing.body == NotificationCopy.render(latest.facts, language: .en).body)
        #expect(landing.body.contains("Your breathing rate was also above your usual range."))
        #expect(!landing.body.contains("health professional"))
    }

    @Test("The first push names the gate's secondary channel (F4) and ends with the health-professional line (F13); no blood pressure prompt (F1)")
    func firstPushNamesTheChannelAndOffersHelp() async throws {
        let harness = try Harness(now: Fixture.at(day: 5, hour: 8))
        try await harness.settle(day: 99, red: false, statistic: 4.5, baselineZ: [.skinTemp: 2.6])
        harness.clock.set(Self.friday)
        try await harness.settle(day: 100, red: true, baselineZ: [.respiratoryRate: 1.2, .skinTemp: 1.0])
        await harness.coordinator.afterSettlement()
        let record = try #require(try await harness.records(Self.sent).first)
        #expect(record.facts.secondaryChannel == "skinTemp", "the night before tonight opened the gate")
        let spec = try #require(await harness.scheduler.scheduled.first { $0.id == "acute.c100" })
        #expect(spec.title == "这几晚显示身体负荷偏大")
        #expect(spec.body.hasPrefix("睡眠静息心率连续 2 晚高于你平常的范围。皮温也高于你平常的范围。"))
        #expect(spec.body.hasSuffix("今天放轻松，好好休息。如果你觉得不舒服，或这种情况持续，可以找医生或其他健康专业人员聊聊。"))
        // Every request the coordinator made is a strain alert or the weekly summary: there is no third kind.
        let prefixes = [AppCoreConstants.Notification.acuteIDPrefix, AppCoreConstants.Notification.weeklyIDPrefix]
        let ids = await harness.scheduledIDs()
        #expect(!ids.isEmpty && ids.allSatisfy { id in prefixes.contains { id.hasPrefix($0) } })

        // A hot night's skin temperature is no gate evidence: a new cluster whose only evidence it is names no channel.
        harness.clock.set(Fixture.at(day: 6, hour: 9))
        try await harness.settle(day: 110, red: true, baselineZ: [.skinTemp: 3.0, .respiratoryRate: 0.4], acute: .hotNight)
        await harness.coordinator.afterSettlement()
        let second = try #require(try await harness.records(Self.sent).last)
        #expect(second.id == "acute.c110")
        #expect(second.facts.secondaryChannel == nil)
    }

    @Test("两个协调器（档案重建后新旧并存）并发：过了送达时刻的周报只落一条 notificationSent；已推红夜的 R3 改写只落一条")
    func twoCoordinatorsRecordEachEventOnce() async throws {
        let harness = try Harness()
        try await harness.settle(day: 100, red: true)
        try await harness.addLongTermFinding(.vo2Max, change: -1.5, improving: false)
        await harness.coordinator.afterSettlement()
        #expect(await harness.scheduledIDs().contains(Self.weeklyID))

        var snapshot = EngineSnapshot.initial(profile: Self.profile, seed: 1, calibrationSimulations: 10)
        snapshot.relabels = [100: .transientImmune]
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try await harness.store.saveEngineSnapshot(try encoder.encode(snapshot), engineVersion: ModelEngine.version, at: Self.friday)
        harness.clock.set(Self.sunday.addingTimeInterval(3_600))
        try await harness.settle(day: 103, red: false, statistic: 0)

        let other = NotificationCoordinator(
            store: harness.store, engine: EngineService(store: harness.store, profile: Self.profile, seed: 1, now: harness.clock.closure),
            scheduler: harness.scheduler, gate: harness.gate, defaults: harness.defaults, now: harness.clock.closure,
            calendar: Fixture.calendar, isForeground: { false },
            language: .zhHans
        )
        async let first: Void = harness.coordinator.afterSettlement()
        async let second: Void = other.afterSettlement()
        _ = await (first, second)

        #expect(try await harness.records(Self.sent).filter { $0.id == Self.weeklyID }.count == 1)
        #expect(try await harness.revisions().map(\.notificationID) == ["acute.c100"])
    }
}
