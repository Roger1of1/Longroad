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
        // 观测：四种 kind 各一条。observedAt 分别是 cycle.start=1_000、whoopWorkout.start=30_000、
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
            whoopWorkout: WhoopWorkoutRecord(
                workoutID: WorkoutID("w1"), start: Date(timeIntervalSince1970: 30_000),
                end: Date(timeIntervalSince1970: 33_600), timezoneOffset: 28_800,
                sportName: "running", sportID: 0, scoreState: .scored, strain: 10.1,
                averageHeartRate: 140, maxHeartRate: 172, kilojoule: 1_800, percentRecorded: 98,
                distanceMeter: 10_000, altitudeGainMeter: 50, altitudeChangeMeter: 5,
                zoneDurations: [100, 200, 300, 400, 500, 600], updatedAt: Date(timeIntervalSince1970: 33_700)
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
        sceneSnapshots: [ExportEnvelope.SceneSnapshot] = [],
        focusSessions: [ExportEnvelope.FocusSession] = [],
        experimentUnits: [ExportEnvelope.ExperimentUnit] = [],
        schemaVersion: Int = VitalsSchema.schema.version.major
    ) -> ExportEnvelope {
        ExportEnvelope(
            schemaVersion: schemaVersion, engineVersion: "",
            exportedAt: Date(timeIntervalSince1970: 1_757_000_000),
            observations: observations, settlements: settlements,
            events: events, journalTags: journalTags,
            sceneSnapshots: sceneSnapshots, focusSessions: focusSessions,
            experimentUnits: experimentUnits
        )
    }

    /// 载荷侧的实验单元行（会话 `session` 的第 `k` 个读段）。
    private func experimentUnit(
        _ session: String, _ k: Int, start: TimeInterval, payload: String = "planned", updatedAt: TimeInterval
    ) -> ExportEnvelope.ExperimentUnit {
        ExportEnvelope.ExperimentUnit(
            unitID: "\(session)#\(k)", sessionID: session, readingIndex: k, cycleID: "c1",
            plannedStart: Date(timeIntervalSince1970: start), payload: Data(payload.utf8),
            updatedAt: Date(timeIntervalSince1970: updatedAt)
        )
    }

    /// 全表版的「除 exportedAt 外」：`stripTimestamps` 只带阶段 2 的四张表，这里七张表都带上。
    private func withoutExportedAt(_ envelope: ExportEnvelope) -> ExportEnvelope {
        ExportEnvelope(
            schemaVersion: envelope.schemaVersion, engineVersion: envelope.engineVersion,
            exportedAt: Date(timeIntervalSince1970: 0),
            observations: envelope.observations, settlements: envelope.settlements,
            events: envelope.events, journalTags: envelope.journalTags,
            sceneSnapshots: envelope.sceneSnapshots, focusSessions: envelope.focusSessions,
            experimentUnits: envelope.experimentUnits, appState: envelope.appState
        )
    }

    /// `populate` 之外再写一场专注会话与它的三个实验单元（V4 的表），七张表里六张有数据（场景快照不写）。
    private func populateWithExperiment(_ store: VitalsStore, container: ModelContainer) async throws {
        try await populate(store, container: container)
        try await store.upsertFocusSession(FocusSessionSnapshot(
            sessionID: "S", kind: "reading", start: Date(timeIntervalSince1970: 96_000),
            end: Date(timeIntervalSince1970: 101_000), endReason: "user", statusTier: 2,
            readingMinutes: 25, walkingMinutes: 10, segmentsPayload: Data("segments-S".utf8),
            costPayload: Data("cost-S".utf8), selfRating: 3, experimentArm: "rhythm-2x2-v1", hrCoverage: 0.7
        ))
        try await store.upsertExperimentUnits([
            ExperimentUnitSnapshot(
                unitID: "S#2", sessionID: "S", readingIndex: 2, cycleID: "c1", plannedStart: Date(timeIntervalSince1970: 100_200),
                payload: Data("unit-2".utf8), updatedAt: Date(timeIntervalSince1970: 101_100)
            ),
            ExperimentUnitSnapshot(
                unitID: "S#0", sessionID: "S", readingIndex: 0, cycleID: "c1", plannedStart: Date(timeIntervalSince1970: 96_000),
                payload: Data("unit-0".utf8), updatedAt: Date(timeIntervalSince1970: 101_100)
            ),
            ExperimentUnitSnapshot(
                unitID: "S#1", sessionID: "S", readingIndex: 1, cycleID: "c1", plannedStart: Date(timeIntervalSince1970: 98_100),
                payload: Data("unit-1".utf8), updatedAt: Date(timeIntervalSince1970: 101_200)
            ),
        ])
    }

    private func sceneSnapshot(
        cycle: String, generatedAt: TimeInterval, reason: String = "settlement"
    ) -> ExportEnvelope.SceneSnapshot {
        ExportEnvelope.SceneSnapshot(
            cycleID: cycle, generatedAt: Date(timeIntervalSince1970: generatedAt),
            reason: reason, payload: Data("payload-\(cycle)".utf8)
        )
    }

    private func focusSession(
        id: String, start: TimeInterval, end: TimeInterval?
    ) -> ExportEnvelope.FocusSession {
        ExportEnvelope.FocusSession(
            sessionID: id, kind: "reading", start: Date(timeIntervalSince1970: start),
            end: end.map { Date(timeIntervalSince1970: $0) },
            endReason: end == nil ? nil : "user", statusTier: 2,
            readingMinutes: 25, walkingMinutes: 5,
            segmentsPayload: Data("segments-\(id)".utf8),
            costPayload: end == nil ? nil : Data("cost-\(id)".utf8),
            selfRating: nil, experimentArm: nil, hrCoverage: 0.8
        )
    }

    /// A settlement with every field set. `settledAt` drives only the 15 fields every backup carries, `age` only the 13 age and
    /// microlife columns, so two rows of a cycle with the same `settledAt` and different `age` differ in the 13 columns alone.
    /// A negative `age` gives a row with all 28 fields off their defaults; a positive one flips the four flags to their defaults,
    /// so rows of opposite sign differ in each of the 13 columns (a merge that drops any one of them shows).
    private func fullSettlement(cycle: String, settledAt: TimeInterval, age: Double) -> DailySettlementSnapshot {
        let negative = age < 0
        return DailySettlementSnapshot(
            cycleID: cycle, sleepID: "sleep-\(cycle)",
            sourceUpdatedAt: Date(timeIntervalSince1970: settledAt - 100),
            settledAt: Date(timeIntervalSince1970: settledAt),
            microlives: settledAt / 10_000, microlivesLower: settledAt / 10_000 - 1, microlivesUpper: settledAt / 10_000 + 1,
            baselineAgeLower: settledAt / 3_000 - 1, baselineAgeUpper: settledAt / 3_000 + 1,
            statusTier: 3, contextLabels: ["TRAVEL", "WEEKEND"],
            headline: "标题-\(cycle)-\(Int(settledAt))", advice: "建议-\(cycle)",
            dataQuality: .unavailable, isProvisional: true,
            ageDelta: age, ageDisplayDelta: Int(age.rounded()), ageIsCalibrating: !negative,
            ageLine: "比实际 \(age) 岁", ageWeekIndex: 140 + Int(age.rounded()),
            statusAdjustmentYears: age / 10, microlivesSleepComponent: age / 4,
            microlivesStepsComponent: age / 5, microlivesIsEvaluable: !negative,
            ladderPayload: Data(#"{"stepKnots":[0,4000],"age":\#(age)}"#.utf8),
            hasSleepRecord: negative, watchWornYesterday: negative, ageEngineVersion: negative ? "3.6.0" : "3.5.0"
        )
    }

    /// `envelope` as an app from before 29 October 2026 wrote it: the same JSON without the settlements' `ageColumns` key
    /// (the archive's date and data strategies, as in `experimentUnitsRoundTripAndOldExportsDecodeEmpty`).
    private func withoutAgeColumns(_ envelope: ExportEnvelope) throws -> ExportEnvelope {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.dataEncodingStrategy = .base64
        var object = try #require(try JSONSerialization.jsonObject(with: encoder.encode(envelope)) as? [String: Any])
        let settlements = try #require(object["settlements"] as? [[String: Any]])
        object["settlements"] = settlements.map { row -> [String: Any] in
            var stripped = row
            stripped.removeValue(forKey: "ageColumns")
            return stripped
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        decoder.dataDecodingStrategy = .base64
        return try decoder.decode(ExportEnvelope.self, from: JSONSerialization.data(withJSONObject: object))
    }

    /// A focus session row at a step of its life, started at 96_000: `end` nil = running; a cost and a rating come after the end.
    private func session(
        _ id: String, end: TimeInterval?, costed: Bool = false, rating: Int? = nil, hrCoverage: Double = 0
    ) -> FocusSessionSnapshot {
        FocusSessionSnapshot(
            sessionID: id, kind: "reading", start: Date(timeIntervalSince1970: 96_000),
            end: end.map { Date(timeIntervalSince1970: $0) }, endReason: end == nil ? nil : "user", statusTier: 2,
            readingMinutes: 25, walkingMinutes: 10, segmentsPayload: Data("segments-\(id)".utf8),
            costPayload: costed ? Data("cost-\(id)".utf8) : nil, selfRating: rating,
            experimentArm: "rhythm-2x2-v1", hrCoverage: hrCoverage
        )
    }

    /// The backup's copy of a focus session row.
    private func exported(_ session: FocusSessionSnapshot) -> ExportEnvelope.FocusSession {
        ExportEnvelope.FocusSession(
            sessionID: session.sessionID, kind: session.kind, start: session.start, end: session.end,
            endReason: session.endReason, statusTier: session.statusTier,
            readingMinutes: session.readingMinutes, walkingMinutes: session.walkingMinutes,
            segmentsPayload: session.segmentsPayload, costPayload: session.costPayload,
            selfRating: session.selfRating, experimentArm: session.experimentArm, hrCoverage: session.hrCoverage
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

    @Test("A backup made by a 4.0.0 build (schemaVersion 4) imports into the current store: the context labels arrive in their order, through the Data column, and a new backup carries them as before with the current schemaVersion (6)")
    func v4BackupImportsIntoV5() async throws {
        let target = try makeStore()
        var labelled = exportSettlement(cycle: "c9", settledAt: 9_000, microlives: 1.5, quality: "partial", provisional: false)
        labelled = ExportEnvelope.Settlement(
            cycleID: labelled.cycleID, sleepID: labelled.sleepID,
            sourceUpdatedAt: labelled.sourceUpdatedAt, settledAt: labelled.settledAt,
            microlives: labelled.microlives, microlivesLower: labelled.microlivesLower, microlivesUpper: labelled.microlivesUpper,
            baselineAgeLower: labelled.baselineAgeLower, baselineAgeUpper: labelled.baselineAgeUpper,
            statusTier: labelled.statusTier, contextLabels: ["WEEKEND", "TRAVEL", "LUTEAL"],
            headline: labelled.headline, advice: labelled.advice,
            dataQuality: labelled.dataQuality, isProvisional: labelled.isProvisional
        )
        let unlabelled = exportSettlement(cycle: "c10", settledAt: 10_000, microlives: 0.5, quality: "complete", provisional: false)
        let backup = envelope(settlements: [labelled, unlabelled], schemaVersion: 4)

        let summary = try await target.store.importEnvelope(backup)
        #expect(summary.inserted == 2)
        #expect(try await target.store.settlement(forCycle: CycleID("c9"))?.contextLabels == ["WEEKEND", "TRAVEL", "LUTEAL"])
        #expect(try await target.store.settlement(forCycle: CycleID("c10"))?.contextLabels == ["TRAVEL", "WEEKEND"])

        let exported = try await target.store.exportEnvelope()
        #expect(exported.schemaVersion == 6)
        #expect(exported.settlements.map(\.contextLabels) == [["WEEKEND", "TRAVEL", "LUTEAL"], ["TRAVEL", "WEEKEND"]])
    }

    @Test("A backup made by a 5.0.0 build (schemaVersion 5) imports into the 6.0.0 store row for row (the JSON shape did not change), and exporting it again gives the same tables with schemaVersion 6")
    func v5BackupImportsIntoV6() async throws {
        let source = try makeStore()
        try await populate(source.store, container: source.container)
        let current = try await source.store.exportEnvelope()
        let five = ExportEnvelope(
            schemaVersion: 5, engineVersion: current.engineVersion, exportedAt: current.exportedAt,
            observations: current.observations, settlements: current.settlements, events: current.events,
            journalTags: current.journalTags
        )
        let target = try makeStore()
        #expect(try await target.store.importEnvelope(five) == ImportSummary(inserted: populatedRowCount, updated: 0, unchanged: 0, skipped: 0))
        let exported = try await target.store.exportEnvelope()
        #expect(exported.schemaVersion == 6)
        #expect(stripTimestamps(exported) == stripTimestamps(ExportEnvelope(
            schemaVersion: 6, engineVersion: five.engineVersion, exportedAt: five.exportedAt,
            observations: five.observations, settlements: five.settlements, events: five.events, journalTags: five.journalTags
        )))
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

    @Test("同一载荷里同键观测出现两次：第一条 inserted，第二条合并到刚插入的那行（新则 updated、旧则 skipped），始终只有一行")
    func duplicateKeyWithinPayloadMergesIntoTheInsertedRow() async throws {
        let target = try makeStore()
        let first = try recoveryObservation(cycle: "1", hrv: 58, sourceUpdatedAt: 100)
        let newer = try recoveryObservation(cycle: "1", hrv: 61, sourceUpdatedAt: 200)
        let older = try recoveryObservation(cycle: "1", hrv: 40, sourceUpdatedAt: 50)
        let summary = try await target.store.importEnvelope(envelope(observations: [first, newer, older]))
        #expect(summary == ImportSummary(inserted: 1, updated: 1, unchanged: 0, skipped: 1))
        #expect(try await target.store.exportEnvelope().observations.count == 1)
        #expect(try await target.store.recovery(forCycle: CycleID("1"))?.hrvRMSSD == 61)

        // 同键的结算、标签、场景快照、会话同理：第二条落到第一条插入的行上。
        let tagA = journalTag(cycleStart: 1_000, question: "Feel sick?", answeredYes: true, notes: "a")
        let tagB = journalTag(cycleStart: 1_000, question: "Feel sick?", answeredYes: false, notes: "b")
        let tags = try await target.store.importEnvelope(envelope(journalTags: [tagA, tagB, tagB]))
        #expect(tags == ImportSummary(inserted: 1, updated: 1, unchanged: 1, skipped: 0))
        #expect(try await target.store.exportEnvelope().journalTags.map(\.notes) == ["b"])

        let settlements = try await target.store.importEnvelope(envelope(settlements: [
            exportSettlement(cycle: "c1", settledAt: 95_000, microlives: 1.0, quality: "complete", provisional: true),
            exportSettlement(cycle: "c1", settledAt: 95_000, microlives: 2.0, quality: "complete", provisional: true),
        ]))
        #expect(settlements == ImportSummary(inserted: 1, updated: 1, unchanged: 0, skipped: 0))
        #expect(try await target.store.rowCounts()["DailySettlement"] == 1)
        #expect(try await target.store.settlement(forCycle: CycleID("c1"))?.microlives == 2.0)

        let sessionsAndScenes = try await target.store.importEnvelope(envelope(
            sceneSnapshots: [sceneSnapshot(cycle: "x", generatedAt: 1), sceneSnapshot(cycle: "y", generatedAt: 1)],
            focusSessions: [focusSession(id: "s1", start: 0, end: nil), focusSession(id: "s1", start: 0, end: 60)]
        ))
        #expect(sessionsAndScenes == ImportSummary(inserted: 2, updated: 2, unchanged: 0, skipped: 0))
        let exported = try await target.store.exportEnvelope()
        #expect(exported.sceneSnapshots.map(\.cycleID) == ["y"])
        #expect(exported.focusSessions.map(\.end) == [Date(timeIntervalSince1970: 60)])
    }

    @Test("导入带来的 degraded 事件让 latestDegradationReason 的记忆失效：导入前读到 nil，导入后读到备份里的 reason")
    func importInvalidatesDegradationReasonMemo() async throws {
        let target = try makeStore()
        #expect(try await target.store.latestDegradationReason(key: EventLogEntry.whoopReauthKey) == nil)
        let detail = try JSONEncoder().encode(DegradationDetail(key: EventLogEntry.whoopReauthKey, reason: "需要"))
        let degraded = ExportEnvelope.Event(
            recordedAt: Date(timeIntervalSince1970: 100), cycleID: "", kind: EventLogEntry.degradedKind, detail: detail
        )
        _ = try await target.store.importEnvelope(envelope(events: [degraded]))
        #expect(try await target.store.latestDegradationReason(key: EventLogEntry.whoopReauthKey) == "需要")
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
        #expect(try await target.store.rowCounts()["DailySettlement"] == 1)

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
        #expect(try await target.store.rowCounts()["DailySettlement"] == 1)
        #expect(try await target.store.settlement(forCycle: CycleID("c9")) == nil)
        #expect(try await target.store.settlement(forCycle: CycleID("c1"))?.dataQuality == .partial)
    }

    @Test("Settlements keep all 28 fields through a backup: into an empty store each row is inserted as it was, into its own store each is unchanged")
    func settlementsKeepAllTwentyEightFields() async throws {
        var calibrating = fullSettlement(cycle: "c2", settledAt: 96_000, age: -2.6)
        calibrating.ageDisplayDelta = nil   // calibrating: the one optional among the 13 travels as an absent key
        calibrating.ageIsCalibrating = true
        let rows = [
            fullSettlement(cycle: "c0", settledAt: 94_000, age: -3.2),
            fullSettlement(cycle: "c1", settledAt: 95_000, age: -1.4),
            calibrating,
        ]
        let source = try makeStore()
        for row in rows {
            try await source.store.upsertSettlement(row)
        }
        let exported = try await source.store.exportEnvelope()
        #expect(exported.settlements.count == 3)
        #expect(exported.settlements.allSatisfy { $0.ageColumns != nil })
        // Through the encrypted file: the keys, the Data and the nested optional are part of what is checked.
        let file = try VitalsExport.encrypt(exported, passphrase: "pw", iterations: 1_000)
        let decrypted = try VitalsExport.decrypt(file, passphrase: "pw")

        let fresh = try makeStore()
        #expect(try await fresh.store.importEnvelope(decrypted) == ImportSummary(inserted: 3, updated: 0, unchanged: 0, skipped: 0))
        for row in rows {
            #expect(try await fresh.store.settlement(forCycle: CycleID(row.cycleID)) == row)
        }

        #expect(try await source.store.importEnvelope(decrypted) == ImportSummary(inserted: 0, updated: 0, unchanged: 3, skipped: 0))
        for row in rows {
            #expect(try await source.store.settlement(forCycle: CycleID(row.cycleID)) == row)
        }
    }

    @Test("A backup from before the age columns merges its 15 fields into a local row and keeps the row's 13; a new row gets the defaults and exports without them; the same backup with the columns restores all 28")
    func olderBackupKeepsLocalAgeColumns() async throws {
        // The backup: two days as an app from before 29 October 2026 exported them, without the age columns.
        let source = try makeStore()
        let backedUp = [
            fullSettlement(cycle: "c1", settledAt: 95_000, age: -3.2),
            fullSettlement(cycle: "c2", settledAt: 95_500, age: -1.4),
        ]
        for row in backedUp {
            try await source.store.upsertSettlement(row)
        }
        let current = try await source.store.exportEnvelope()
        let old = try withoutAgeColumns(current)
        #expect(current.settlements.allSatisfy { $0.ageColumns != nil })
        #expect(old.settlements.count == 2 && old.settlements.allSatisfy { $0.ageColumns == nil })

        // The store: c1 settled again since, with different age columns; no c2.
        let target = try makeStore()
        try await target.store.upsertSettlement(fullSettlement(cycle: "c1", settledAt: 96_000, age: 1.7))

        #expect(try await target.store.importEnvelope(old) == ImportSummary(inserted: 1, updated: 1, unchanged: 0, skipped: 0))
        // c1: the backup's 15 fields with the local row's 13 columns.
        let merged = fullSettlement(cycle: "c1", settledAt: 95_000, age: 1.7)
        #expect(try await target.store.settlement(forCycle: CycleID("c1")) == merged)
        // c2: no local row to keep, so the 15 fields and the defaults, as before.
        let inserted = try #require(try await target.store.settlement(forCycle: CycleID("c2")))
        #expect(inserted.settledAt == Date(timeIntervalSince1970: 95_500))
        #expect(inserted.ageColumns == ExportEnvelope.Settlement.AgeColumns.unset)
        #expect(inserted.ladderPayload.isEmpty && inserted.ageIsCalibrating && inserted.ageEngineVersion.isEmpty)
        // Exported again, the defaults stay out of the backup; the merged row carries its columns.
        let reexported = try await target.store.exportEnvelope()
        let reexportedC1 = try #require(reexported.settlements.first { $0.cycleID == "c1" })
        let reexportedC2 = try #require(reexported.settlements.first { $0.cycleID == "c2" })
        #expect(reexportedC1.ageColumns == merged.ageColumns)
        #expect(reexportedC2.ageColumns == nil)

        // Imported again: nothing changes.
        #expect(try await target.store.importEnvelope(old) == ImportSummary(inserted: 0, updated: 0, unchanged: 2, skipped: 0))
        #expect(try await target.store.settlement(forCycle: CycleID("c1")) == merged)

        // The same backup with the columns restores all 28 fields of both rows.
        #expect(try await target.store.importEnvelope(current) == ImportSummary(inserted: 0, updated: 2, unchanged: 0, skipped: 0))
        for row in backedUp {
            #expect(try await target.store.settlement(forCycle: CycleID(row.cycleID)) == row)
        }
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

    @Test("Events are matched kind by kind, by their detail's digest (D3, 9 November 2026): a row equal to a local one is unchanged; one that differs only in its detail, or only in its kind, is new; the multiset rule holds within each kind")
    func eventsMatchPerKindByDigest() async throws {
        let target = try makeStore()
        try await target.store.appendEvents([
            (cycleID: "c1", kind: "engineRun", detail: Data("run".utf8), at: Date(timeIntervalSince1970: 100)),
            (cycleID: "c1", kind: "finding", detail: Data("run".utf8), at: Date(timeIntervalSince1970: 100)),
            (cycleID: "c1", kind: "finding", detail: Data("run".utf8), at: Date(timeIntervalSince1970: 100)),
        ])
        let summary = try await target.store.importEnvelope(envelope(events: [
            event(recordedAt: 100, kind: "engineRun", detail: "run"),
            event(recordedAt: 100, kind: "engineRun", detail: "rum"),
            event(recordedAt: 100, kind: "degraded", detail: "run"),
            event(recordedAt: 100, kind: "finding", detail: "run"),
            event(recordedAt: 100, kind: "finding", detail: "run"),
            event(recordedAt: 100, kind: "finding", detail: "run"),
        ]))
        // engineRun: one matched, one new detail; degraded: new; finding: two matched, the third inserted.
        #expect(summary == ImportSummary(inserted: 3, updated: 0, unchanged: 3, skipped: 0))
        #expect(try await target.store.eventCount() == 6)
        let again = try await target.store.importEnvelope(envelope(events: [
            event(recordedAt: 100, kind: "engineRun", detail: "rum"),
            event(recordedAt: 100, kind: "degraded", detail: "run"),
        ]))
        #expect(again == ImportSummary(inserted: 0, updated: 0, unchanged: 2, skipped: 0))
        #expect(try await target.store.eventCountsByKind() == ["engineRun": 2, "finding": 3, "degraded": 1])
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
        // The snapshot's updatedAt (50_000) is later than the imported cycles' start (1_000): an importer that also
        // deleted derived state from the earliest imported cycle on would remove it, and this test would fail.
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

    // MARK: - 阶段 3 Task 10：场景快照与专注会话

    @Test("场景快照按 generatedAt、专注会话按 sessionID 幂等导入；同一份载荷导两次第二次全 unchanged")
    func sceneSnapshotsAndFocusSessionsImportIdempotently() async throws {
        let target = try makeStore()
        let payload = envelope(
            sceneSnapshots: [
                sceneSnapshot(cycle: "c1", generatedAt: 1_000),
                sceneSnapshot(cycle: "c2", generatedAt: 2_000),
            ],
            focusSessions: [
                focusSession(id: "s1", start: 500, end: 1_500),
            ]
        )
        let first = try await target.store.importEnvelope(payload)
        #expect(first == ImportSummary(inserted: 3, updated: 0, unchanged: 0, skipped: 0))

        let second = try await target.store.importEnvelope(payload)
        #expect(second == ImportSummary(inserted: 0, updated: 0, unchanged: 3, skipped: 0))

        let reexported = try await target.store.exportEnvelope()
        #expect(reexported.sceneSnapshots.count == 2)
        #expect(reexported.focusSessions.count == 1)
        #expect(reexported.focusSessions.first?.sessionID == "s1")

        // 同一 sessionID、不同内容的第二份载荷：按 sessionID 合并覆盖，不新增一行。
        let updatedPayload = envelope(focusSessions: [focusSession(id: "s1", start: 500, end: 1_800)])
        let third = try await target.store.importEnvelope(updatedPayload)
        #expect(third == ImportSummary(inserted: 0, updated: 1, unchanged: 0, skipped: 0))
        #expect(try await target.store.exportEnvelope().focusSessions.count == 1)
    }

    @Test("An older backup does not move a focus session back: a local session that has ended, been costed or been rated stays (skipped); a backup at the same step or further along still overwrites")
    func olderBackupKeepsLocalFocusSessionProgress() async throws {
        let target = try makeStore()
        let finished = session("S", end: 101_000, costed: true, rating: 4, hrCoverage: 0.7)
        try await target.store.upsertFocusSession(finished)

        // The backup's copy from each earlier step: running at export, ended before its cost, costed before its rating.
        let earlier = [
            session("S", end: nil),
            session("S", end: 101_000),
            session("S", end: 101_000, costed: true, hrCoverage: 0.7),
        ]
        for copy in earlier {
            let summary = try await target.store.importEnvelope(envelope(focusSessions: [exported(copy)]))
            #expect(summary == ImportSummary(inserted: 0, updated: 0, unchanged: 0, skipped: 1))
        }
        #expect(try await target.store.activeFocusSession() == nil)
        #expect(try await target.store.focusSessions(from: .distantPast, to: .distantFuture) == [finished])

        // A copy at the same step with other content still wins (no version stamp; content as for the other tables) ...
        let sameStep = session("S", end: 101_000, costed: true, rating: 2, hrCoverage: 0.9)
        let replaced = try await target.store.importEnvelope(envelope(focusSessions: [exported(sameStep)]))
        #expect(replaced == ImportSummary(inserted: 0, updated: 1, unchanged: 0, skipped: 0))
        #expect(try await target.store.focusSessions(from: .distantPast, to: .distantFuture) == [sameStep])

        // ... and a copy further along than the local row brings its steps: running here, finished in the backup.
        let other = try makeStore()
        try await other.store.upsertFocusSession(session("T", end: nil))
        #expect(try await other.store.activeFocusSession()?.sessionID == "T")
        let finishedT = session("T", end: 101_500, costed: true, rating: 5, hrCoverage: 0.6)
        let advanced = try await other.store.importEnvelope(envelope(focusSessions: [exported(finishedT)]))
        #expect(advanced == ImportSummary(inserted: 0, updated: 1, unchanged: 0, skipped: 0))
        #expect(try await other.store.activeFocusSession() == nil)
        #expect(try await other.store.focusSessions(from: .distantPast, to: .distantFuture) == [finishedT])
    }

    @Test("导入场景快照后仍然只保留最近 keepSceneSnapshots 行——导入路径与实时写入路径共用同一条不变式")
    func importedSceneSnapshotsAreStillTrimmed() async throws {
        let target = try makeStore()
        // 本地已经写了 10 行实时快照。
        for index in 0..<10 {
            try await target.store.saveSceneSnapshot(SceneSnapshotSnapshot(
                cycleID: "local-\(index)", generatedAt: Date(timeIntervalSince1970: TimeInterval(index)),
                reason: "settlement", payload: Data()
            ))
        }
        // 备份带来 keepSceneSnapshots 行，generatedAt 全部晚于本地已有的 10 行。
        let backupSnapshots = (0..<VitalsStore.keepSceneSnapshots).map {
            sceneSnapshot(cycle: "backup-\($0)", generatedAt: TimeInterval(100 + $0))
        }
        _ = try await target.store.importEnvelope(envelope(sceneSnapshots: backupSnapshots))

        let reexported = try await target.store.exportEnvelope()
        #expect(reexported.sceneSnapshots.count == VitalsStore.keepSceneSnapshots)
        // 本地那 10 行全部比备份的旧，应该被裁掉，只剩备份带来的行。
        #expect(reexported.sceneSnapshots.allSatisfy { $0.cycleID.hasPrefix("backup-") })
    }

    @Test("导入中途失败会 rollback，不留半份写入——用只读容器（allowsSave: false）制造一个真实的 save() 失败点")
    func importRollsBackOnSaveFailureAndLeavesNoPartialWrite() async throws {
        // 只读配置：内部的 insert 会正常挂到 modelContext 的待写队列里，但最后的
        // modelContext.save() 会因为 allowsSave: false 抛错——这是一个真实可复现的失败点，
        // 不是假设出来的（ReadOnlyStoreTests.readOnlyContainerOpensV4StoreAndRejectsWrites
        // 已经证明了这个行为）。`allowsSave: false` 只在真实落盘的存储上表现良好——
        // 内存容器配上 allowsSave: false 会在建容器这一步就失败（跟本测试想验的东西无关），
        // 所以这里用临时目录落一个真实文件，与 ReadOnlyStoreTests 同款做法。
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ImportRollbackTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent(VitalsStoreLocation.storeFileName)
        _ = try VitalsSchema.container(at: storeURL)

        let configuration = ModelConfiguration(
            schema: VitalsSchema.schema, url: storeURL, allowsSave: false, cloudKitDatabase: .none
        )
        let container = try ModelContainer(for: VitalsSchema.schema, configurations: [configuration])
        let store = VitalsStore(modelContainer: container)

        let payload = envelope(
            journalTags: [journalTag(cycleStart: 1_000, question: "Feel sick?", answeredYes: true, notes: "x")]
        )
        await #expect(throws: (any Error).self) {
            _ = try await store.importEnvelope(payload)
        }

        // rollback() 真的丢弃了那条待写的 JournalTag：同一个 store（同一个 modelContext）
        // 再查一次，一行都不该看到——不是"磁盘上没有"（allowsSave: false 本来就写不进磁盘），
        // 而是"这个 actor 自己的上下文里也不再有一条悬着的、可能被下一次无关 save() 顺手提交的脏数据"。
        let reexported = try await store.exportEnvelope()
        #expect(reexported.journalTags.isEmpty)
    }

    // MARK: - 阶段 4 Task 8：实验单元（V4）

    @Test("导出导入往返含 experimentUnits；旧导出无该键解出空表")
    func experimentUnitsRoundTripAndOldExportsDecodeEmpty() async throws {
        let source = try makeStore()
        try await populateWithExperiment(source.store, container: source.container)
        let exported = try await source.store.exportEnvelope()
        // 全量导出、按 plannedStart 升序（写入顺序是 2、0、1）。
        #expect(exported.experimentUnits.map(\.unitID) == ["S#0", "S#1", "S#2"])
        #expect(exported.experimentUnits[1] == ExportEnvelope.ExperimentUnit(
            unitID: "S#1", sessionID: "S", readingIndex: 1, cycleID: "c1", plannedStart: Date(timeIntervalSince1970: 98_100),
            payload: Data("unit-1".utf8), updatedAt: Date(timeIntervalSince1970: 101_200)
        ))

        // 经加密文件往返（Codable 键与日期、Data 编码），再导进新库：各表逐字段相同，首次全 inserted。
        let file = try VitalsExport.encrypt(exported, passphrase: "pw", iterations: 1_000)
        let decrypted = try VitalsExport.decrypt(file, passphrase: "pw")
        #expect(withoutExportedAt(decrypted) == withoutExportedAt(exported))   // exportedAt 是带小数的 Date()，秒数往返不保证逐位
        let target = try makeStore()
        let summary = try await target.store.importEnvelope(decrypted)
        #expect(summary == ImportSummary(inserted: populatedRowCount + 1 + 3, updated: 0, unchanged: 0, skipped: 0))
        #expect(withoutExportedAt(try await target.store.exportEnvelope()) == withoutExportedAt(exported))
        #expect(try await target.store.experimentUnits(sessionID: "S").map(\.payload) == ["unit-0", "unit-1", "unit-2"].map { Data($0.utf8) })
        // 再导一次全 unchanged。
        #expect(try await target.store.importEnvelope(decrypted)
            == ImportSummary(inserted: 0, updated: 0, unchanged: populatedRowCount + 1 + 3, skipped: 0))

        // 旧导出（阶段 3 及更早，JSON 里没有 experimentUnits 键）解出空表：去掉键后按归档口径解码。
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.dataEncodingStrategy = .base64
        var object = try #require(try JSONSerialization.jsonObject(with: encoder.encode(exported)) as? [String: Any])
        #expect(object["experimentUnits"] != nil)
        object.removeValue(forKey: "experimentUnits")
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        decoder.dataDecodingStrategy = .base64
        let old = try decoder.decode(ExportEnvelope.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(old.experimentUnits.isEmpty)
        #expect(old.focusSessions == exported.focusSessions)
        // 黄金向量（阶段 1 的文件）照样解得开，新表为空。
        let golden = try VitalsExport.decrypt(GoldenVector.ciphertext, passphrase: GoldenVector.passphrase)
        #expect(golden.experimentUnits.isEmpty)
        #expect(golden == GoldenVector.envelope())
    }

    @Test("实验单元按 unitID 合并：备份更新则覆盖（updated），备份更旧以本地为准（skipped），同内容 unchanged")
    func experimentUnitsMergeByUpdatedAt() async throws {
        let target = try makeStore()
        _ = try await target.store.importEnvelope(envelope(experimentUnits: [
            experimentUnit("S", 0, start: 1_000, payload: "ended", updatedAt: 500),
        ]))
        // 备份里的同一单元更旧（只有计划、没有结局）：不把本地已写的结局退回去。
        let stale = try await target.store.importEnvelope(envelope(experimentUnits: [
            experimentUnit("S", 0, start: 1_000, payload: "planned", updatedAt: 100),
        ]))
        #expect(stale == ImportSummary(inserted: 0, updated: 0, unchanged: 0, skipped: 1))
        #expect(try await target.store.experimentUnits(sessionID: "S").map(\.payload) == [Data("ended".utf8)])
        // 同内容：unchanged。
        let same = try await target.store.importEnvelope(envelope(experimentUnits: [
            experimentUnit("S", 0, start: 1_000, payload: "ended", updatedAt: 500),
        ]))
        #expect(same == ImportSummary(inserted: 0, updated: 0, unchanged: 1, skipped: 0))
        // 备份更新（多了自评）：覆盖，仍一行；另一个读段新插。
        let newer = try await target.store.importEnvelope(envelope(experimentUnits: [
            experimentUnit("S", 0, start: 1_000, payload: "rated", updatedAt: 900),
            experimentUnit("S", 1, start: 2_000, payload: "planned", updatedAt: 100),
        ]))
        #expect(newer == ImportSummary(inserted: 1, updated: 1, unchanged: 0, skipped: 0))
        #expect(try await target.store.experimentUnits(sessionID: "S").map(\.payload) == ["rated", "planned"].map { Data($0.utf8) })
    }

    /// 承接清单第三节「`importEnvelope` 的 rollback 分支无独立测试」：原有的只读容器测试只导了一条新标签、库本来是空的，
    /// 验不到「改过的既有行也要退回」。这里库里各表都有数据，载荷在每张按键合并的表上都既改既有行、又插新行，
    /// 最后的 `save()` 因 `allowsSave: false` 抛错——同一个 actor 的上下文里各表必须与导入前逐字段相同。
    @Test("importEnvelope 中途失败回滚，库不变")
    func failedImportLeavesStoreUnchanged() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ImportRollbackV4Tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent(VitalsStoreLocation.storeFileName)
        do {
            let writer = try VitalsSchema.container(at: storeURL)
            try await populateWithExperiment(VitalsStore(modelContainer: writer), container: writer)
        }

        let readOnly = try ModelContainer(
            for: VitalsSchema.schema,
            configurations: [ModelConfiguration(schema: VitalsSchema.schema, url: storeURL, allowsSave: false, cloudKitDatabase: .none)]
        )
        let store = VitalsStore(modelContainer: readOnly)
        let before = try await store.exportEnvelope()
        #expect(before.experimentUnits.count == 3 && before.focusSessions.count == 1 && before.observations.count == 4)

        let payload = envelope(
            observations: [
                try recoveryObservation(cycle: "c1", hrv: 99, sourceUpdatedAt: 99_999),    // 改既有行（备份更新）
                try recoveryObservation(cycle: "c9", hrv: 70, sourceUpdatedAt: 99_000),    // 新行
            ],
            settlements: [
                exportSettlement(cycle: "c0", settledAt: 94_000, microlives: -1, quality: "complete", provisional: false),
                exportSettlement(cycle: "c9", settledAt: 99_000, microlives: 3, quality: "complete", provisional: false),
            ],
            events: [event(recordedAt: 99_100, kind: "settlement", detail: "new")],
            journalTags: [
                journalTag(cycleStart: 1_000, question: "Have any alcoholic drinks?", answeredYes: false, notes: "改了"),
                journalTag(cycleStart: 200_000, question: "Feel sick?", answeredYes: true, notes: "新"),
            ],
            sceneSnapshots: [sceneSnapshot(cycle: "c9", generatedAt: 99_200)],
            // S is rated, so it is not behind the local row (ended, costed, rated) and rewrites it.
            focusSessions: [exported(session("S", end: 102_000, costed: true, rating: 1)), focusSession(id: "T", start: 110_000, end: nil)],
            experimentUnits: [
                experimentUnit("S", 1, start: 98_100, payload: "rated", updatedAt: 200_000),
                experimentUnit("T", 0, start: 110_000, updatedAt: 110_000),
            ]
        )
        await #expect(throws: (any Error).self) {
            _ = try await store.importEnvelope(payload)
        }

        let after = try await store.exportEnvelope()
        #expect(withoutExportedAt(after) == withoutExportedAt(before))
        #expect(try await store.experimentUnits(sessionID: "S").map(\.payload) == ["unit-0", "unit-1", "unit-2"].map { Data($0.utf8) })
        #expect(try await store.experimentUnits(sessionID: "T").isEmpty)
    }

    // MARK: - 阶段 4 收口：App Group 段

    @Test("新格式黄金向量导入：七张表各 1 行全部 inserted、逐字段一致，再导全 unchanged；App Group 段不经 Storage 落进库")
    func appStateGoldenVectorImports() async throws {
        let golden = try VitalsExport.decrypt(GoldenVectorAppState.ciphertext, passphrase: GoldenVectorAppState.passphrase)
        #expect(golden.appState != nil)

        let target = try makeStore()
        #expect(try await target.store.importEnvelope(golden) == ImportSummary(inserted: 7, updated: 0, unchanged: 0, skipped: 0))
        let exported = try await target.store.exportEnvelope()
        let expected = GoldenVectorAppState.envelope()
        #expect(exported.observations == expected.observations)
        #expect(exported.settlements == expected.settlements)
        #expect(exported.events == expected.events)
        #expect(exported.journalTags == expected.journalTags)
        #expect(exported.sceneSnapshots == expected.sceneSnapshots)
        #expect(exported.focusSessions == expected.focusSessions)
        #expect(exported.experimentUnits == expected.experimentUnits)
        // 段是 App Group 的，由 AppCore 写回；库里没有它的落点，不传就导不出来。
        #expect(exported.appState == nil)
        // appState 不计进导入摘要：再导一次七行全 unchanged。
        #expect(try await target.store.importEnvelope(golden) == ImportSummary(inserted: 0, updated: 0, unchanged: 7, skipped: 0))
    }
}
