import AgeEngine
import Foundation
import Insights
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// An age engine that settles every day the same (only the settlement path matters here).
private actor FixedAge: AgeSettling {
    func settle(
        cycle: CycleRecord, mainSleep: SleepRecord, output: DailyEngineOutput?, row: FeatureRow?,
        previousDaytime: AppleDailyRecord?, at: Date
    ) async throws -> AgeSettlement {
        AgeSettlement(
            daily: DailyMicrolives(value: 0, lower: 0, upper: 0, sleepComponent: 0, stepsComponent: 0, isEvaluable: true, isPartial: false),
            ladder: MicrolifeLadder(sleepMicrolives: 0, sleepMinimum: -1, stepKnots: [0, 4_000, 6_000, 8_000, 10_000], microliveKnots: [-1.6, -1.2, 0, 0.9, 1.5]),
            weekly: BaselineAgeEstimate(
                delta: 0, interval: AgeInterval(systematic: -1.0...1.0, statisticalHalfWidth: 1, biasHalfWidth: 0),
                displayedDelta: 0, isCalibrating: false, contributions: [], weekIndex: 350
            ),
            status: StatusAdjustment(years: 0, tier: .steady), ageLine: ""
        )
    }
}

/// The figure's daily-age shadow through a real store (`FigureAgeShadowLog`, phase 1): the first settlement of a cycle with a level
/// records it from the stored outputs before it, and later settlements add nothing (the level never changes after the fact); a
/// morning without a level records nothing; reading keeps the earliest per cycle; the encrypted backup carries the records; the
/// settlement writes it after the row and the report. Builds a `ModelContainer` per test, so the suite runs serially.
@Suite("Figure age shadow log: one record per cycle from its first settlement with a level, in backups", .serialized)
struct FigureAgeShadowLogTests {

    static func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    /// An engine output for `EngineFixtures`' day `day` (cycle "day + 1", day index `day`) with a sleeping heart rate z.
    static func output(day: Int, rhrZ: Double?, labels: Set<ContextLabel> = []) -> DailyEngineOutput {
        var baseline: [AcuteChannel: Double] = [:]
        baseline[.sleepRHR] = rhrZ
        return DailyEngineOutput(
            cycleID: CycleID("\(day + 1)"), dayIndex: day,
            activeLayers: ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: false, behavior: false, swcBand: true),
            labels: labels, features: [:], baselineZ: baseline, acute: .none, acuteIsYellow: false, cusumStatistic: 0,
            cusumIsRed: false, band: .within, longTermFindings: [], behaviorFindings: [], degradations: []
        )
    }

    /// Days 0..<days stored as cycles with an `engineRun` each (a spread of heart readings), as the settlements left them.
    static func storeHistory(days: Int, into store: VitalsStore) async throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        for day in 0..<days {
            _ = try await store.ingest(cycle: EngineFixtures.cycle(day: day), fetchedAt: EngineFixtures.date(day: day + 1, hour: 8))
            let output = output(day: day, rhrZ: Double((day * 7) % 13 - 6) / 4)
            try await store.appendEvent(
                cycleID: output.cycleID.rawValue, kind: EngineService.engineRunEventKind, detail: try encoder.encode(output),
                at: EngineFixtures.date(day: day + 1, hour: 7.5)
            )
        }
    }

    static func record(day: Int, output: DailyEngineOutput, kind: SettlementKind = .final, at hour: Double = 7.5, store: VitalsStore) async -> FigureAgeShadow? {
        let cycle = EngineFixtures.cycle(day: day, isOpen: true)
        let row = FeatureRow(cycle: cycle, mainSleep: EngineFixtures.sleep(day: day), recovery: nil, labels: output.labels)
        return await FigureAgeShadowLog.record(
            cycle: cycle, row: row, output: output, kind: kind, at: EngineFixtures.date(day: day + 1, hour: hour), store: store
        )
    }

    @Test("The first settlement with a level records it from the stored outputs before it; later settlements add nothing")
    func firstSettlementPins() async throws {
        let store = try Self.makeStore()
        try await Self.storeHistory(days: 40, into: store)
        _ = try await store.ingest(cycle: EngineFixtures.cycle(day: 40, isOpen: true), fetchedAt: EngineFixtures.date(day: 41, hour: 8))
        let first = try #require(await Self.record(day: 40, output: Self.output(day: 40, rhrZ: -2), store: store))
        #expect(first.level == .child && first.basis == .history && first.historyDays == 40 && first.percentile == 1)
        #expect(first.cycleID == CycleID("41") && first.dayIndex == 40 && first.settlementKind == .final)
        // A correction an hour later, with a strained night: nothing new, the record stays the child's day.
        #expect(await Self.record(day: 40, output: Self.output(day: 40, rhrZ: 3), kind: .corrected, at: 8.5, store: store) == nil)
        let records = try await FigureAgeShadowLog.records(store: store)
        #expect(records == [first])
        #expect(try await store.events(kind: FigureAgeShadow.eventKind).count == 1)
    }

    @Test("A morning without a level records nothing; the cycle's next settlement with a level records it")
    func noLevelThenLevel() async throws {
        let store = try Self.makeStore()
        #expect(await Self.record(day: 3, output: Self.output(day: 3, rhrZ: nil), kind: .provisional, store: store) == nil)
        #expect(try await store.events(kind: FigureAgeShadow.eventKind).isEmpty)
        let travel = try #require(await Self.record(day: 3, output: Self.output(day: 3, rhrZ: nil, labels: [.travel]), at: 9, store: store))
        #expect(travel.level == .middle && travel.reason == .travel && travel.basis == .override)
        #expect(try await FigureAgeShadowLog.records(store: store).map(\.level) == [.middle])
    }

    @Test("Reading keeps the earliest record per cycle in recording order and skips undecodable ones")
    func readingKeepsEarliest() async throws {
        let store = try Self.makeStore()
        func detail(_ day: Int, level: FigureAgeLevel, at: Date) throws -> Data {
            try CanonicalJSON.encode(FigureAgeShadow(
                engineVersion: ModelEngine.version, cycleID: CycleID("\(day + 1)"), day: LocalDay(year: 2026, month: 11, day: 1),
                dayIndex: day, recordedAt: at, settlementKind: .final, level: level, basis: .fallback, reason: .usual, score: 0,
                night: 0, sleepLength: nil, bedtime: nil, movement: nil, cycleShift: nil, percentile: nil, historyDays: 0
            ))
        }
        let early = EngineFixtures.date(day: 10, hour: 7)
        let late = early.addingTimeInterval(600)
        let kind = FigureAgeShadow.eventKind
        try await store.appendEvent(cycleID: "10", kind: kind, detail: try detail(9, level: .old, at: late), at: late)
        try await store.appendEvent(cycleID: "10", kind: kind, detail: try detail(9, level: .child, at: early), at: early)
        try await store.appendEvent(cycleID: "11", kind: kind, detail: try detail(10, level: .middle, at: early.addingTimeInterval(5)), at: early)
        try await store.appendEvent(cycleID: "12", kind: kind, detail: Data("{\"recordVersion\":1}".utf8), at: early)
        let records = try await FigureAgeShadowLog.records(store: store)
        #expect(records.map(\.cycleID.rawValue) == ["10", "11"] && records.map(\.level) == [.child, .middle])
    }

    @Test("The encrypted backup carries the records byte for byte; the restored store reads the same; a second import adds nothing")
    func backupRoundTrip() async throws {
        let store = try Self.makeStore()
        for day in 0..<3 {
            _ = await Self.record(day: day, output: Self.output(day: day, rhrZ: Double(day) - 1), store: store)
        }
        let original = try await store.events(kind: FigureAgeShadow.eventKind)
        let originalRecords = try await FigureAgeShadowLog.records(store: store)
        // No stored outputs before them, so each is the fixed cut alone: a calm, an ordinary and a strained night.
        #expect(original.count == 3 && originalRecords.map(\.level) == [.child, .middle, .old])

        let sealed = try VitalsExport.encrypt(try await store.exportEnvelope(), passphrase: "age", iterations: 1_000)
        let restored = try Self.makeStore()
        _ = try await restored.importEnvelope(try VitalsExport.decrypt(sealed, passphrase: "age"))
        let restoredEvents = try await restored.events(kind: FigureAgeShadow.eventKind)
        #expect(restoredEvents.map(\.detail) == original.map(\.detail) && restoredEvents.map(\.cycleID) == original.map(\.cycleID))
        #expect(try await FigureAgeShadowLog.records(store: restored) == originalRecords)
        _ = try await restored.importEnvelope(try VitalsExport.decrypt(sealed, passphrase: "age"))
        #expect(try await restored.events(kind: FigureAgeShadow.eventKind).count == 3)
        // A restored cycle has its record: a settlement after the restore adds nothing.
        #expect(await Self.record(day: 0, output: Self.output(day: 0, rhrZ: 3), at: 12, store: restored) == nil)
    }

    @Test("The settlement records it after the row and the report; a correction keeps the first record")
    func settlementWritesOnce() async throws {
        let store = try Self.makeStore()
        let calendar = Calendar.deterministic(offset: 0)
        func source(hrv: Double, updatedAt: TimeInterval) async -> FakeWhoopSource {
            let source = FakeWhoopSource(cycles: [EngineFixtures.cycle(day: 9, isOpen: true), EngineFixtures.cycle(day: 8, updatedAt: 50)])
            await source.setSleeps([EngineFixtures.sleep(day: 8), EngineFixtures.sleep(day: 9)])
            await source.setRecovery(EngineFixtures.recovery(day: 8), for: CycleID("9"))
            await source.setRecovery(EngineFixtures.recovery(day: 9, hrv: hrv, updatedAt: updatedAt), for: CycleID("10"))
            return source
        }
        let morning = EngineFixtures.date(day: 10, hour: 7.5)
        let first = SettlementCoordinator(
            whoop: await source(hrv: 61, updatedAt: 100), store: store, health: FakeHealthSummary(),
            engine: FakeEngine(labels: [.travel]), age: FixedAge(), now: { morning }, calendar: calendar
        )
        #expect(await first.settle(trigger: .foreground) == .settled(CycleID("10")))
        let records = try await FigureAgeShadowLog.records(store: store)
        #expect(records.map(\.level) == [.middle] && records.first?.reason == .travel && records.first?.settlementKind == .final)
        let settledAt = try #require(try await store.settlement(forCycle: CycleID("10"))).settledAt
        #expect(abs((records.first?.recordedAt.timeIntervalSince1970 ?? 0) - settledAt.timeIntervalSince1970) < 0.001)

        let corrected = SettlementCoordinator(
            whoop: await source(hrv: 40, updatedAt: 200), store: store, health: FakeHealthSummary(),
            engine: FakeEngine(labels: [.feelingUnwell]), age: FixedAge(), now: { morning.addingTimeInterval(3_600) }, calendar: calendar
        )
        #expect(await corrected.settle(trigger: .foreground) == .corrected(CycleID("10")))
        #expect(try await FigureAgeShadowLog.records(store: store) == records)
        #expect(try await store.events(kind: FigureAgeShadow.eventKind).count == 1)
    }

    @Test("The week strip's backfill records a settled cycle that has none, once, marked backfilled; it never touches a record")
    func backfillFillsOnceAndNeverOverwrites() async throws {
        let store = try Self.makeStore()
        let calendar = Calendar.deterministic(offset: 0)
        let source = FakeWhoopSource(cycles: [EngineFixtures.cycle(day: 9, isOpen: true), EngineFixtures.cycle(day: 8, updatedAt: 50)])
        await source.setSleeps([EngineFixtures.sleep(day: 8), EngineFixtures.sleep(day: 9)])
        await source.setRecovery(EngineFixtures.recovery(day: 8), for: CycleID("9"))
        await source.setRecovery(EngineFixtures.recovery(day: 9, hrv: 61, updatedAt: 100), for: CycleID("10"))
        let morning = EngineFixtures.date(day: 10, hour: 7.5)
        // A morning without a level: the settlement records nothing.
        let coordinator = SettlementCoordinator(
            whoop: source, store: store, health: FakeHealthSummary(), engine: FakeEngine(labels: []), age: FixedAge(),
            now: { morning }, calendar: calendar
        )
        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("10")))
        #expect(try await FigureAgeShadowLog.records(store: store).isEmpty)
        // Its stored output now gives a level (a travel night): the strip's first need records it once, dated then, marked.
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try await store.appendEvent(
            cycleID: "10", kind: EngineService.engineRunEventKind,
            detail: try encoder.encode(Self.output(day: 9, rhrZ: nil, labels: [.travel])), at: morning.addingTimeInterval(60)
        )
        let later = morning.addingTimeInterval(3_600)
        let filled = await FigureAgeShadowLog.backfill(before: later, store: store)
        #expect(filled.map(\.cycleID) == [CycleID("10")] && filled.allSatisfy(\.isBackfilled))
        #expect(filled.first?.level == .middle && filled.first?.recordedAt == later)
        let records = try await FigureAgeShadowLog.records(store: store)
        #expect(records == filled)
        // Again: nothing missing, nothing written; the record stays the one the backfill wrote.
        #expect(await FigureAgeShadowLog.backfill(before: later.addingTimeInterval(600), store: store).isEmpty)
        #expect(try await store.events(kind: FigureAgeShadow.eventKind).count == 1)
        // A later settlement of the cycle adds nothing either.
        #expect(await Self.record(day: 9, output: Self.output(day: 9, rhrZ: 3), kind: .corrected, at: 12, store: store) == nil)
        #expect(try await FigureAgeShadowLog.records(store: store) == records)
    }
}
