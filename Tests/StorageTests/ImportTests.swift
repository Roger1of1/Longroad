import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// 串行执行。SwiftData 内存容器并发创建会段错误，见阶段 1 Task 8 的结论。
@Suite("导入与黄金向量往返", .serialized)
struct ImportTests {

    private func makeStore() throws -> (store: VitalsStore, container: ModelContainer) {
        let container = try VitalsSchema.container(inMemory: true)
        return (VitalsStore(modelContainer: container), container)
    }

    /// `populate` 写入的总行数：4 观测 + 2 结算 + 2 事件 + 2 标签。
    private let populatedRowCount = 10

    /// 四张表都写、每张至少两行、每个字段都取非默认值（`@Model` 的默认值是 0 / "" / false /
    /// 纪元零点）：导入器漏掉任何一个字段的赋值，往返比对就会红。
    /// 各表的导出排序键（observedAt / settledAt / recordedAt / cycleStart）全部互不相同——
    /// 相同键的行在两次导出里顺序未定义，会让逐字段比对偶发失败。
    /// 故意**不写引擎快照**：R-18-1 起 `engineVersion` 来自快照行、不随备份走，夹具无快照时
    /// 两边都是空串，「除 exportedAt 外逐字段相等」才能严格成立
    /// （有快照时的行为由 `envelopeEngineVersionIsProvenanceOnly` 单独钉）。
    private func populate(_ store: VitalsStore, container: ModelContainer) async throws {
        // 观测：四种 kind 各一条。observedAt 分别是 cycle.start=1_000、workout.start=30_000、
        // sleep.start=60_000、recovery.updatedAt=90_200。
        _ = try await store.ingest(
            cycle: CycleRecord(
                cycleID: CycleID("c1"), start: Date(timeIntervalSince1970: 1_000),
                end: Date(timeIntervalSince1970: 87_400), timezoneOffset: 28_800,
                strain: 12.5, scoreState: .scored, updatedAt: Date(timeIntervalSince1970: 90_000)
            ),
            fetchedAt: Date(timeIntervalSince1970: 90_050)
        )
        _ = try await store.ingest(
            workout: WorkoutRecord(
                workoutID: WorkoutID("w1"), start: Date(timeIntervalSince1970: 30_000),
                end: Date(timeIntervalSince1970: 33_600), sport: "running", strain: 10.1,
                zoneDurations: [100, 200, 300, 400, 500, 600], source: .whoop
            ),
            fetchedAt: Date(timeIntervalSince1970: 90_060)
        )
        _ = try await store.ingest(
            sleep: SleepRecord(
                sleepID: SleepID("s1"), start: Date(timeIntervalSince1970: 60_000),
                end: Date(timeIntervalSince1970: 88_000), timezoneOffset: 28_800,
                isNap: false, scoreState: .scored, totalSleepTime: 25_000,
                remTime: 6_000, slowWaveTime: 5_000, awakeTime: 2_000,
                respiratoryRate: 14.2, sleepNeeded: 27_000,
                updatedAt: Date(timeIntervalSince1970: 90_100)
            ),
            fetchedAt: Date(timeIntervalSince1970: 90_070)
        )
        _ = try await store.ingest(
            recovery: RecoveryRecord(
                cycleID: CycleID("c1"), sleepID: SleepID("s1"), scoreState: .scored,
                userCalibrating: true, restingHeartRate: 52, hrvRMSSD: 61,
                spo2Percentage: 96.5, skinTempCelsius: 33.2,
                updatedAt: Date(timeIntervalSince1970: 90_200)
            ),
            fetchedAt: Date(timeIntervalSince1970: 90_080)
        )

        // 结算：两个周期，settledAt 94_000 / 95_000；一条 complete，一条 partial + 临时。
        try await store.upsertSettlement(
            snapshot(cycle: "c0", settledAt: 94_000, microlives: 8.25, quality: .complete, provisional: false)
        )
        try await store.upsertSettlement(
            snapshot(cycle: "c1", settledAt: 95_000, microlives: 12.5, quality: .partial, provisional: true)
        )

        // 事件：两条，recordedAt 95_100 / 95_200，kind 不同。
        try await store.appendEvent(
            cycleID: "c1", kind: "settlement", detail: Data(#"{"x":1}"#.utf8),
            at: Date(timeIntervalSince1970: 95_100)
        )
        try await store.appendEvent(
            cycleID: "c1", kind: "degraded", detail: Data("hr-missing".utf8),
            at: Date(timeIntervalSince1970: 95_200)
        )

        // Journal 标签：VitalsStore 没有写入方法（CSV 导入是后续任务），直接开一个
        // ModelContext 写进同一个容器，与 ExportTests.exportFromStoreMapsFieldsCorrectly 做法一致。
        let context = ModelContext(container)
        context.insert(JournalTag(
            cycleStart: Date(timeIntervalSince1970: 1_000), cycleEnd: Date(timeIntervalSince1970: 87_400),
            question: "Have any alcoholic drinks?", answeredYes: true, notes: "一杯红酒"
        ))
        context.insert(JournalTag(
            cycleStart: Date(timeIntervalSince1970: 87_400), cycleEnd: Date(timeIntervalSince1970: 173_800),
            question: "Feel sick?", answeredYes: false, notes: "略有鼻塞"
        ))
        try context.save()
    }

    private func snapshot(
        cycle: String, settledAt: TimeInterval, microlives: Double,
        quality: DataQuality, provisional: Bool
    ) -> DailySettlementSnapshot {
        DailySettlementSnapshot(
            cycleID: cycle, sleepID: "sleep-\(cycle)",
            sourceUpdatedAt: Date(timeIntervalSince1970: settledAt - 100),
            settledAt: Date(timeIntervalSince1970: settledAt),
            microlives: microlives, microlivesLower: microlives - 2, microlivesUpper: microlives + 2,
            baselineAgeLower: 30.5, baselineAgeUpper: 32.5,
            statusTier: 2, contextLabels: ["TRAVEL", "WEEKEND"],
            headline: "标题-\(cycle)", advice: "建议-\(cycle)",
            dataQuality: quality, isProvisional: provisional
        )
    }

    /// 载荷侧的结算行。`quality` 是字符串，故意能填非法值。
    private func exportSettlement(
        cycle: String, settledAt: TimeInterval, microlives: Double,
        quality: String, provisional: Bool
    ) -> ExportEnvelope.Settlement {
        ExportEnvelope.Settlement(
            cycleID: cycle, sleepID: "sleep-\(cycle)",
            sourceUpdatedAt: Date(timeIntervalSince1970: settledAt - 100),
            settledAt: Date(timeIntervalSince1970: settledAt),
            microlives: microlives, microlivesLower: microlives - 2, microlivesUpper: microlives + 2,
            baselineAgeLower: 30.5, baselineAgeUpper: 32.5,
            statusTier: 2, contextLabels: ["TRAVEL", "WEEKEND"],
            headline: "标题-\(cycle)", advice: "建议-\(cycle)",
            dataQuality: quality, isProvisional: provisional
        )
    }

    private func recovery(cycle: String, hrv: Double, updatedAt: TimeInterval) -> RecoveryRecord {
        RecoveryRecord(
            cycleID: CycleID(cycle), sleepID: SleepID("s-\(cycle)"), scoreState: .scored,
            userCalibrating: false, restingHeartRate: 52, hrvRMSSD: hrv,
            spo2Percentage: 96, skinTempCelsius: 33.2,
            updatedAt: Date(timeIntervalSince1970: updatedAt)
        )
    }

    /// 载荷侧的 recovery 观测。payload 用默认 `JSONEncoder()` 编，与 `VitalsStore` 自己的 encoder 一致，
    /// 导入后 `recovery(forCycle:)` 能解回来。
    private func recoveryObservation(
        cycle: String, hrv: Double, sourceUpdatedAt: TimeInterval
    ) throws -> ExportEnvelope.Observation {
        let payload = try JSONEncoder().encode(recovery(cycle: cycle, hrv: hrv, updatedAt: sourceUpdatedAt))
        return ExportEnvelope.Observation(
            kind: "recovery", externalID: cycle,
            payload: payload,
            observedAt: Date(timeIntervalSince1970: sourceUpdatedAt),
            fetchedAt: Date(timeIntervalSince1970: sourceUpdatedAt + 50),
            sourceUpdatedAt: Date(timeIntervalSince1970: sourceUpdatedAt)
        )
    }

    private func journalTag(
        cycleStart: TimeInterval, question: String, answeredYes: Bool, notes: String
    ) -> ExportEnvelope.JournalTag {
        ExportEnvelope.JournalTag(
            cycleStart: Date(timeIntervalSince1970: cycleStart),
            cycleEnd: Date(timeIntervalSince1970: cycleStart + 86_400),
            question: question, answeredYes: answeredYes, notes: notes
        )
    }

    private func event(recordedAt: TimeInterval, kind: String, detail: String) -> ExportEnvelope.Event {
        ExportEnvelope.Event(
            recordedAt: Date(timeIntervalSince1970: recordedAt),
            cycleID: "c1", kind: kind, detail: Data(detail.utf8)
        )
    }

    /// 手工拼一份载荷。`schemaVersion` 默认取当前 major（与 `exportEnvelope()` 写的是同一个表达式）。
    private func envelope(
        observations: [ExportEnvelope.Observation] = [],
        settlements: [ExportEnvelope.Settlement] = [],
        events: [ExportEnvelope.Event] = [],
        journalTags: [ExportEnvelope.JournalTag] = [],
        schemaVersion: Int = VitalsSchema.schema.version.major
    ) -> ExportEnvelope {
        ExportEnvelope(
            schemaVersion: schemaVersion, engineVersion: "",
            exportedAt: Date(timeIntervalSince1970: 1_757_000_000),
            observations: observations, settlements: settlements,
            events: events, journalTags: journalTags
        )
    }

    /// 两次导出的 `exportedAt` 必然不同（它是导出那一刻的 `Date()`），比对前统一钉成纪元零点。
    /// 其它字段一个都不动——这正是「除 exportedAt 外逐字段相等」要守的东西。
    private func stripTimestamps(_ envelope: ExportEnvelope) -> ExportEnvelope {
        ExportEnvelope(
            schemaVersion: envelope.schemaVersion, engineVersion: envelope.engineVersion,
            exportedAt: Date(timeIntervalSince1970: 0),
            observations: envelope.observations, settlements: envelope.settlements,
            events: envelope.events, journalTags: envelope.journalTags
        )
    }

    // MARK: - 往返

    @Test("导出 → 新容器导入 → 再导出：除 exportedAt 外逐字段相等，首次导入全部计入 inserted")
    func roundTripThroughFreshContainer() async throws {
        let source = try makeStore()
        try await populate(source.store, container: source.container)
        let exported = try await source.store.exportEnvelope()
        // 护住 populate 本身：四张表都真的有数据，否则下面的相等是空对空。
        #expect(exported.observations.count == 4)
        #expect(exported.settlements.count == 2)
        #expect(exported.events.count == 2)
        #expect(exported.journalTags.count == 2)

        let target = try makeStore()
        let summary = try await target.store.importEnvelope(exported)
        #expect(summary == ImportSummary(inserted: populatedRowCount, updated: 0, unchanged: 0, skipped: 0))

        let reexported = try await target.store.exportEnvelope()
        #expect(stripTimestamps(reexported) == stripTimestamps(exported))
    }

    @Test("同一份载荷导两次：第二次全部 unchanged，再导出仍与原件逐字段相等（没有任何表被翻倍）")
    func secondImportIsAllUnchanged() async throws {
        let source = try makeStore()
        try await populate(source.store, container: source.container)
        let exported = try await source.store.exportEnvelope()

        let target = try makeStore()
        _ = try await target.store.importEnvelope(exported)
        let second = try await target.store.importEnvelope(exported)
        #expect(second == ImportSummary(inserted: 0, updated: 0, unchanged: populatedRowCount, skipped: 0))

        let reexported = try await target.store.exportEnvelope()
        #expect(stripTimestamps(reexported) == stripTimestamps(exported))
    }

    @Test("黄金向量解密后导入：四张表的条数与内容与向量逐字段一致，摘要 4 行全部 inserted")
    func goldenVectorImports() async throws {
        let golden = try VitalsExport.decrypt(GoldenVector.ciphertext, passphrase: GoldenVector.passphrase)

        let target = try makeStore()
        let summary = try await target.store.importEnvelope(golden)
        #expect(summary == ImportSummary(inserted: 4, updated: 0, unchanged: 0, skipped: 0))

        // 逐表比对数组（含条数与每个字段），不比 schemaVersion / engineVersion / exportedAt——
        // 那三个是导出时写的当前值，向量里是当年的值（schemaVersion 1 < 当前 2，正好验证老备份能导）。
        let exported = try await target.store.exportEnvelope()
        let expected = GoldenVector.envelope()
        #expect(exported.observations == expected.observations)
        #expect(exported.settlements == expected.settlements)
        #expect(exported.events == expected.events)
        #expect(exported.journalTags == expected.journalTags)
    }

    // MARK: - 版本门槛

    @Test("schemaVersion 99（来自更新的 app）抛 unsupportedVersion(99)，且一行都不写")
    func schemaVersion99IsRejected() async throws {
        let target = try makeStore()
        let future = envelope(
            journalTags: [journalTag(cycleStart: 1_000, question: "Feel sick?", answeredYes: true, notes: "x")],
            schemaVersion: 99
        )
        await #expect(throws: ExportError.unsupportedVersion(99)) {
            _ = try await target.store.importEnvelope(future)
        }
        let exported = try await target.store.exportEnvelope()
        #expect(exported.journalTags.isEmpty)
    }

    @Test("版本门槛是严格大于：恰比当前 major 大 1 抛，比当前小的老备份照常导入")
    func versionGateIsStrictlyGreater() async throws {
        let target = try makeStore()
        let tag = journalTag(cycleStart: 1_000, question: "Feel sick?", answeredYes: true, notes: "x")
        let current = VitalsSchema.schema.version.major

        let justAbove = envelope(journalTags: [tag], schemaVersion: current + 1)
        await #expect(throws: ExportError.unsupportedVersion(current + 1)) {
            _ = try await target.store.importEnvelope(justAbove)
        }

        let older = envelope(journalTags: [tag], schemaVersion: current - 1)
        let summary = try await target.store.importEnvelope(older)
        #expect(summary == ImportSummary(inserted: 1, updated: 0, unchanged: 0, skipped: 0))
    }

    // MARK: - 观测：按 sourceUpdatedAt 判新旧

    @Test("备份里的观测比本地旧：不覆盖、计 skipped")
    func staleObservationIsSkipped() async throws {
        let target = try makeStore()
        _ = try await target.store.ingest(
            recovery: recovery(cycle: "1", hrv: 58, updatedAt: 500),
            fetchedAt: Date(timeIntervalSince1970: 600)
        )

        let older = try recoveryObservation(cycle: "1", hrv: 61, sourceUpdatedAt: 100)
        let summary = try await target.store.importEnvelope(envelope(observations: [older]))
        #expect(summary == ImportSummary(inserted: 0, updated: 0, unchanged: 0, skipped: 1))
        #expect(try await target.store.recovery(forCycle: CycleID("1"))?.hrvRMSSD == 58)
    }

    @Test("备份里的观测比本地新：覆盖 payload 与三个时刻、计 updated，仍只有一行")
    func newerObservationOverwrites() async throws {
        let target = try makeStore()
        _ = try await target.store.ingest(
            recovery: recovery(cycle: "1", hrv: 58, updatedAt: 100),
            fetchedAt: Date(timeIntervalSince1970: 200)
        )

        let newer = try recoveryObservation(cycle: "1", hrv: 55, sourceUpdatedAt: 900)
        let summary = try await target.store.importEnvelope(envelope(observations: [newer]))
        #expect(summary == ImportSummary(inserted: 0, updated: 1, unchanged: 0, skipped: 0))
        #expect(try await target.store.recovery(forCycle: CycleID("1"))?.hrvRMSSD == 55)

        let exported = try await target.store.exportEnvelope()
        #expect(exported.observations.count == 1)
        let stored = try #require(exported.observations.first)
        #expect(stored.sourceUpdatedAt == Date(timeIntervalSince1970: 900))
        #expect(stored.observedAt == Date(timeIntervalSince1970: 900))
        #expect(stored.fetchedAt == Date(timeIntervalSince1970: 950))
    }

    @Test("观测的 kind 不在 ObservationKind 里也原样入库、原样导出——备份通道不裁剪它不认识的行")
    func unknownKindRoundTrips() async throws {
        let target = try makeStore()
        let alien = ExportEnvelope.Observation(
            kind: "futureKind", externalID: "x1", payload: Data([0x7F]),
            observedAt: Date(timeIntervalSince1970: 1), fetchedAt: Date(timeIntervalSince1970: 2),
            sourceUpdatedAt: Date(timeIntervalSince1970: 3)
        )
        let summary = try await target.store.importEnvelope(envelope(observations: [alien]))
        #expect(summary == ImportSummary(inserted: 1, updated: 0, unchanged: 0, skipped: 0))

        let exported = try await target.store.exportEnvelope()
        #expect(exported.observations == [alien])
    }

    // MARK: - 结算

    @Test("结算按 cycleID 合并：同周期内容不同计 updated 并覆盖，仍只有一行")
    func settlementSameCycleIsOverwritten() async throws {
        let target = try makeStore()
        try await target.store.upsertSettlement(
            snapshot(cycle: "c1", settledAt: 95_000, microlives: 1.0, quality: .complete, provisional: true)
        )

        let summary = try await target.store.importEnvelope(envelope(settlements: [
            exportSettlement(cycle: "c1", settledAt: 96_000, microlives: 2.0, quality: "complete", provisional: false),
        ]))
        #expect(summary == ImportSummary(inserted: 0, updated: 1, unchanged: 0, skipped: 0))
        #expect(try await target.store.settlementCount() == 1)

        let stored = try #require(try await target.store.settlement(forCycle: CycleID("c1")))
        #expect(stored.microlives == 2.0)
        #expect(stored.isProvisional == false)
        #expect(stored.settledAt == Date(timeIntervalSince1970: 96_000))
    }

    @Test("结算的 dataQuality 不是已知取值：那一行 skipped，同载荷其余行照常导入")
    func unknownDataQualityIsSkipped() async throws {
        let target = try makeStore()
        let summary = try await target.store.importEnvelope(envelope(settlements: [
            exportSettlement(cycle: "c9", settledAt: 90_000, microlives: 1.0, quality: "bogus", provisional: false),
            exportSettlement(cycle: "c1", settledAt: 95_000, microlives: 2.0, quality: "partial", provisional: false),
        ]))
        #expect(summary == ImportSummary(inserted: 1, updated: 0, unchanged: 0, skipped: 1))
        #expect(try await target.store.settlementCount() == 1)
        #expect(try await target.store.settlement(forCycle: CycleID("c9")) == nil)
        #expect(try await target.store.settlement(forCycle: CycleID("c1"))?.dataQuality == .partial)
    }

    // MARK: - 事件：追加写

    @Test("事件追加写：四个键字段（recordedAt, cycleID, kind, detail）任一漏比都会把对应那条错判成 unchanged")
    func eventsAppendWithoutDuplicating() async throws {
        let target = try makeStore()
        try await target.store.appendEvent(
            cycleID: "c1", kind: "settlement", detail: Data("a".utf8),
            at: Date(timeIntervalSince1970: 100)
        )

        // 五条里只有第一条（100, c1, settlement, "a"）与本地重复；其余四条各只差一个键字段：
        // detail / recordedAt / kind / cycleID，逐一守住四个字段都参与比较。
        let summary = try await target.store.importEnvelope(envelope(events: [
            event(recordedAt: 100, kind: "settlement", detail: "a"),
            event(recordedAt: 100, kind: "settlement", detail: "b"),
            event(recordedAt: 101, kind: "settlement", detail: "a"),
            event(recordedAt: 100, kind: "degraded", detail: "a"),
            ExportEnvelope.Event(
                recordedAt: Date(timeIntervalSince1970: 100),
                cycleID: "c2", kind: "settlement", detail: Data("a".utf8)
            ),
        ]))
        #expect(summary == ImportSummary(inserted: 4, updated: 0, unchanged: 1, skipped: 0))
        #expect(try await target.store.eventCount() == 5)
    }

    @Test("事件表允许重复行：载荷里两条逐字节相同的事件都入库；再导一次两条都 unchanged、条数仍是 2；本地已有一条时按多重集合补插差额")
    func duplicateEventsInEnvelopeArePreserved() async throws {
        let target = try makeStore()
        let twin = event(recordedAt: 100, kind: "degraded", detail: "hr-missing")
        let twice = envelope(events: [twin, twin])

        let first = try await target.store.importEnvelope(twice)
        #expect(first == ImportSummary(inserted: 2, updated: 0, unchanged: 0, skipped: 0))
        #expect(try await target.store.eventCount() == 2)

        let second = try await target.store.importEnvelope(twice)
        #expect(second == ImportSummary(inserted: 0, updated: 0, unchanged: 2, skipped: 0))
        #expect(try await target.store.eventCount() == 2)

        // 第三阶段：本地已有一条 twin（j=1），载荷里两条 twin（k=2）——按多重集合做差应补插
        // max(0, k-j)=1 条、抵消 1 条 unchanged。把 `remaining` 换成循环前建好的不递减集合
        // （等价于「存在即跳过」的朴素去重）会让两条都判 unchanged（条数停在 1，不是 2）。
        let third = try makeStore()
        try await third.store.appendEvent(
            cycleID: "c1", kind: "degraded", detail: Data("hr-missing".utf8),
            at: Date(timeIntervalSince1970: 100)
        )
        let topUp = try await third.store.importEnvelope(envelope(events: [twin, twin]))
        #expect(topUp == ImportSummary(inserted: 1, updated: 0, unchanged: 1, skipped: 0))
        #expect(try await third.store.eventCount() == 2)
    }

    // MARK: - Journal 标签

    @Test("Journal 标签按 (cycleStart, question) 合并：同键不同 notes/cycleEnd 计 updated 并覆盖，不同 question 另起一行")
    func journalTagsMergeByCycleStartAndQuestion() async throws {
        let target = try makeStore()
        _ = try await target.store.importEnvelope(envelope(journalTags: [
            journalTag(cycleStart: 1_000, question: "Have any alcoholic drinks?", answeredYes: true, notes: "一杯"),
        ]))

        // 同一 cycleStart：一条同问题改了答案、备注与 cycleEnd，一条不同问题。
        // cycleEnd 故意不用 journalTag() 助手的默认值（cycleStart + 86_400 = 87_400），
        // 直接改成 91_000——同时漏比与漏写 cycleEnd 的实现会让这一断言变红。
        let summary = try await target.store.importEnvelope(envelope(journalTags: [
            ExportEnvelope.JournalTag(
                cycleStart: Date(timeIntervalSince1970: 1_000),
                cycleEnd: Date(timeIntervalSince1970: 91_000),
                question: "Have any alcoholic drinks?", answeredYes: false, notes: "其实两杯"
            ),
            journalTag(cycleStart: 1_000, question: "Feel sick?", answeredYes: false, notes: ""),
        ]))
        #expect(summary == ImportSummary(inserted: 1, updated: 1, unchanged: 0, skipped: 0))

        // 两条 cycleStart 相同，导出顺序未定义，按 question 找而不是按下标。
        let exported = try await target.store.exportEnvelope()
        #expect(exported.journalTags.count == 2)
        let alcohol = try #require(exported.journalTags.first { $0.question == "Have any alcoholic drinks?" })
        #expect(alcohol.answeredYes == false)
        #expect(alcohol.notes == "其实两杯")
        #expect(alcohol.cycleEnd == Date(timeIntervalSince1970: 91_000))
    }

    // MARK: - 派生状态

    @Test("导入不碰引擎状态：导入前存的快照导入后原样还在——整段重放是调用方的事，不是导入器的")
    func importLeavesEngineStateAlone() async throws {
        let target = try makeStore()
        // 快照的 updatedAt（50_000）晚于下面导入的周期起点（1_000）：导入器若「顺手」
        // invalidateDerivedState(fromCycleStart: 最早导入周期) 会把它删掉，这条就红。
        try await target.store.saveEngineSnapshot(
            Data([0xAA, 0xBB]), engineVersion: "2.0.0", at: Date(timeIntervalSince1970: 50_000)
        )

        let source = try makeStore()
        try await populate(source.store, container: source.container)
        let exported = try await source.store.exportEnvelope()
        _ = try await target.store.importEnvelope(exported)

        let loaded = try #require(try await target.store.loadEngineSnapshot())
        #expect(loaded.data == Data([0xAA, 0xBB]))
        #expect(loaded.engineVersion == "2.0.0")
    }

    @Test("备份里的 engineVersion 只是溯源信息：源库有快照时它随导出带上，但导入不据此建快照，目标库再导出是空串")
    func envelopeEngineVersionIsProvenanceOnly() async throws {
        let source = try makeStore()
        try await populate(source.store, container: source.container)
        try await source.store.saveEngineSnapshot(
            Data([0x01]), engineVersion: "2.0.0", at: Date(timeIntervalSince1970: 87_400)
        )
        let exported = try await source.store.exportEnvelope()
        // 护住夹具：源库确实带着版本导出（R-18-1），否则下面的「空串」是空对空。
        #expect(exported.engineVersion == "2.0.0")

        let target = try makeStore()
        let summary = try await target.store.importEnvelope(exported)
        #expect(summary == ImportSummary(inserted: populatedRowCount, updated: 0, unchanged: 0, skipped: 0))
        #expect(try await target.store.loadEngineSnapshot() == nil)
        #expect(try await target.store.exportEnvelope().engineVersion == "")
    }
}
