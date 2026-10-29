import Foundation
import Storage
import Testing
import VitalsCore
@testable import Ingestion

/// `EngineRunWindow` (29 October 2026): a window's `engineRun` events by its rows. In normal operation the same events as the
/// recording-time filter the readers used; after a full replay, which records every day's event anew, only the window's rows.
@Suite("engineRun events by the window's rows", .serialized)
struct EngineRunWindowTests {

    private static func h(_ hours: Double) -> Date { Date(timeIntervalSince1970: hours * 3_600) }
    /// Cycle k starts at 23:00 on day k; day 15 is missing (the engine inserts a placeholder row there).
    private static func start(_ k: Int) -> Date { h(23 + 24 * Double(k)) }
    private static let days = (0..<20).filter { $0 != 15 }
    private static let placeholderID = FeatureRowBuilder.missingCycleID(
        at: start(14).addingTimeInterval(FeatureRowBuilder.nominalCycleLength), timezoneOffset: 0
    ).rawValue

    private func makeStore() async throws -> VitalsStore {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        for k in Self.days {
            let cycle = CycleRecord(
                cycleID: CycleID("c\(k)"), start: Self.start(k), end: nil, timezoneOffset: 0,
                strain: nil, scoreState: .scored, updatedAt: Self.start(k)
            )
            _ = try await store.ingest(cycle: cycle, fetchedAt: Self.start(k))
        }
        // Daily runs: each row on its own morning, and again the next morning (the previous cycle closes); the placeholder
        // row in the run after the next real cycle arrived.
        var entries: [(cycleID: String, kind: String, detail: Data, at: Date)] = []
        for k in Self.days {
            entries.append((cycleID: "c\(k)", kind: EngineService.engineRunEventKind, detail: Data("first".utf8), at: Self.start(k) + 8 * 3_600))
            entries.append((cycleID: "c\(k)", kind: EngineService.engineRunEventKind, detail: Data("closed".utf8), at: Self.start(k) + 32 * 3_600))
        }
        entries.append((cycleID: Self.placeholderID, kind: EngineService.engineRunEventKind, detail: Data("gap".utf8), at: Self.start(16) + 8 * 3_600))
        try await store.appendEvents(entries)
        return store
    }

    private static func keys(_ events: [EventLogSnapshot]) -> [String] {
        events.map { "\($0.cycleID)|\($0.recordedAt.timeIntervalSince1970)|\(String(decoding: $0.detail, as: UTF8.self))" }.sorted()
    }

    @Test("Normal operation: the same events as every engineRun recorded since the window start")
    func sameEventsAsTheRecordingTimeFilter() async throws {
        let store = try await makeStore()
        for from in [Self.start(12) + 2 * 3_600, Self.start(15) + 12 * 3_600, Self.start(16) + 9 * 3_600, Self.h(0)] {
            let byRecording = try await store.events(kind: EngineService.engineRunEventKind, from: from, to: .distantFuture)
            let byRows = try await EngineRunWindow.events(in: store, since: from)
            #expect(Self.keys(byRows) == Self.keys(byRecording), "window from \(from)")
            #expect(byRows.map(\.recordedAt) == byRows.map(\.recordedAt).sorted())
        }
    }

    @Test("After a full replay: only the window's rows (the placeholder row included), each with its replayed event last")
    func fullReplayStaysInTheWindow() async throws {
        let store = try await makeStore()
        let replay = Self.start(20) + 20 * 3_600
        var rows = Self.days.map { "c\($0)" }
        rows.append(Self.placeholderID)
        try await store.appendEvents(rows.map { (cycleID: $0, kind: EngineService.engineRunEventKind, detail: Data("replay".utf8), at: replay) })

        let from = Self.start(12) + 2 * 3_600
        let byRows = try await EngineRunWindow.events(in: store, since: from)
        // Rows from the one containing `from − rowMargin` (cycle 10) on.
        var expected = Set((10..<20).filter { $0 != 15 }.map { "c\($0)" })
        expected.insert(Self.placeholderID)
        #expect(Set(byRows.map(\.cycleID)) == expected)
        var latest: [String: Data] = [:]
        for event in byRows { latest[event.cycleID] = event.detail }
        #expect(latest.values.allSatisfy { $0 == Data("replay".utf8) })
        // The recording-time filter returned every row ever.
        let byRecording = try await store.events(kind: EngineService.engineRunEventKind, from: from, to: .distantFuture)
        #expect(Set(byRecording.map(\.cycleID)).count == rows.count)
        // The variant with the caller's cycles gives the same.
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        #expect(Self.keys(try await EngineRunWindow.events(in: store, cycles: cycles, since: from)) == Self.keys(byRows))
    }
}
