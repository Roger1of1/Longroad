import Foundation
import SQLite3
import SwiftData
import Testing
@testable import Storage

/// The compaction after "Delete All Data" (`VitalsStoreCompaction`): deleted rows must not linger in `default.store` or
/// its `-wal` once the next launch has compacted the file. Serialized: every test builds on-disk containers (see the top
/// of `SchemaTests`).
@Suite("Storage: compaction after a deletion", .serialized)
struct VitalsStoreCompactionTests {

    /// A string that appears in the deleted rows only.
    private static let residue = "LONGROAD-RESIDUE-7f3a9c"
    private static let at = Date(timeIntervalSince1970: 1_790_000_000)

    private func makeStoreURL() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("VitalsStoreCompactionTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent(VitalsStoreLocation.storeFileName)
    }

    private func removeStore(at storeURL: URL) {
        try? FileManager.default.removeItem(at: storeURL.deletingLastPathComponent())
    }

    private func walURL(_ storeURL: URL) -> URL {
        storeURL.deletingLastPathComponent().appendingPathComponent(storeURL.lastPathComponent + "-wal")
    }

    /// The residue's bytes are in the store file or its log.
    private func holdsResidue(_ storeURL: URL) -> Bool {
        let needle = Data(Self.residue.utf8)
        let files = [storeURL, walURL(storeURL)]
        return files.contains { url in
            let bytes = (try? Data(contentsOf: url)) ?? Data()
            return bytes.range(of: needle) != nil
        }
    }

    /// Creates the store file the app's way (empty; the container is released on return: SwiftData has no explicit close).
    private func createStore(at storeURL: URL) throws {
        _ = try VitalsSchema.container(at: storeURL)
    }

    /// Writes rows holding the residue: an observation with a 64 KB payload (overflow pages) and its external ID, and a
    /// journal tag's notes.
    private func writeResidue(at storeURL: URL) async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(at: storeURL))
        let payload = Data(String(repeating: "{\"note\":\"\(Self.residue)\"}", count: 2_500).utf8)
        let observation = ExportEnvelope.Observation(
            kind: ObservationKind.appleNight.rawValue, externalID: "\(Self.residue)-night", payload: payload,
            observedAt: Self.at, fetchedAt: Self.at, sourceUpdatedAt: Self.at
        )
        let tag = ExportEnvelope.JournalTag(
            cycleStart: Self.at, cycleEnd: Self.at.addingTimeInterval(86_400), question: "Alcohol?", answeredYes: true,
            notes: Self.residue
        )
        let envelope = ExportEnvelope(
            schemaVersion: VitalsSchema.schema.version.major, engineVersion: "", exportedAt: Self.at,
            observations: [observation], settlements: [], events: [], journalTags: [tag]
        )
        _ = try await store.importEnvelope(envelope)
        #expect(try await store.rowCounts()["RawObservation"] == 1)
    }

    /// "Delete All Data" as the erasure service does it (delete every row, schedule the compaction), then one scene
    /// snapshot written after the deletion: a live row the compaction must keep and the widget must still read.
    private func deleteEverything(at storeURL: URL) async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(at: storeURL))
        #expect(try await store.deleteAllRows() > 0)
        try await store.scheduleCompaction()
        try await store.saveSceneSnapshot(SceneSnapshotSnapshot(
            cycleID: "93845", generatedAt: Self.at, reason: "settlement", payload: Data("after".utf8)
        ))
    }

    /// Until no other connection's read keeps the store's log from being emptied (at most 5 s): a checkpoint of our own
    /// that empties it.
    private func waitUntilQuiet(_ storeURL: URL) async throws {
        let connection = try RawConnection(storeURL)
        for _ in 0..<100 {
            if try connection.checkpoint() { return }
            try await Task.sleep(for: .milliseconds(50))
        }
        Issue.record("another connection kept the store busy for 5 s")
    }

    private func pending(_ storeURL: URL) -> Bool {
        VitalsStoreCompaction.isPending(inStoreDirectory: storeURL.deletingLastPathComponent())
    }

    // MARK: - The deleted bytes are gone

    @Test("After Delete All Data and the compaction, the deleted rows' bytes are in neither default.store nor -wal, and the files shrank")
    func compactionRemovesDeletedBytes() async throws {
        let storeURL = try makeStoreURL()
        defer { removeStore(at: storeURL) }
        try createStore(at: storeURL)
        // An idle connection, as the widget's container can be. While it is open, closing the app's containers does not
        // checkpoint the log away, so the deleted rows are surely on disk before the compaction, in the log if not in
        // free pages, whatever SQLite's secure_delete default is.
        let idle = try RawConnection(storeURL)
        try idle.read()
        try await writeResidue(at: storeURL)
        try await deleteEverything(at: storeURL)
        #expect(holdsResidue(storeURL), "precondition: the deleted rows are still on disk before the compaction")
        #expect(pending(storeURL), "the deletion left the marker")
        let before = VitalsStoreCompaction.footprint(of: storeURL)

        let attempt = try #require(VitalsStoreCompaction.compactIfPending(storeURL: storeURL))

        guard case .compacted(let bytesBefore, let bytesAfter) = attempt.outcome else {
            Issue.record("expected compacted, got \(attempt.outcome)")
            return
        }
        #expect(!attempt.stillPending && !pending(storeURL))
        #expect(!holdsResidue(storeURL), "the deleted rows' bytes are gone from default.store and -wal")
        #expect(bytesAfter < bytesBefore)
        #expect(VitalsStoreCompaction.footprint(of: storeURL) < before)
        #expect(((try? Data(contentsOf: walURL(storeURL))) ?? Data()).isEmpty, "the log is empty")
        // The live row survives, and the idle connection still reads the compacted file.
        #expect(try idle.count("SELECT count(*) FROM sqlite_master") > 0)
        let store = VitalsStore(modelContainer: try VitalsSchema.container(at: storeURL))
        #expect(try await store.latestSceneSnapshot()?.payload == Data("after".utf8))
        #expect(try await store.rowCounts()["RawObservation"] == 0)
    }

    // MARK: - Busy, and the launch path

    @Test("A compaction while the widget's read-only container is open does not crash; mid-read it reports busy and keeps the marker")
    func busyWithReadOnlyContainerOpen() async throws {
        let storeURL = try makeStoreURL()
        defer { removeStore(at: storeURL) }
        try await writeResidue(at: storeURL)
        try await deleteEverything(at: storeURL)
        // A read-only connection cannot create `-wal` / `-shm`, which the last close removed (`InspectStoreLoader`): the
        // widget opens while another connection holds them, here the stand-in below (on a phone, the app's process).
        let widgetRead = try RawConnection(storeURL)
        try widgetRead.read()
        let readOnly = ReadOnlyVitalsStore(container: try VitalsSchema.readOnlyContainer(at: storeURL))
        #expect(try await readOnly.latestSceneSnapshot() != nil)
        // The widget in the middle of a fetch: a read transaction held open (Core Data's own reads are too short to catch).
        try widgetRead.beginRead()

        let started = ContinuousClock.now
        let busy = try #require(VitalsStoreCompaction.compactIfPending(storeURL: storeURL, budget: 0.2))
        let elapsed = ContinuousClock.now - started

        guard case .busy = busy.outcome else {
            Issue.record("expected busy, got \(busy.outcome)")
            return
        }
        #expect(busy.stillPending && pending(storeURL), "the marker stays for the next launch")
        #expect(elapsed < .seconds(2), "bounded by the budget")
        #expect(try await readOnly.latestSceneSnapshot() != nil, "the widget still reads")

        // The read ends; the read-only container stays open (idle): the next attempt compacts, and the widget still reads.
        try widgetRead.endRead()
        let retry = try #require(VitalsStoreCompaction.compactIfPending(storeURL: storeURL))
        #expect(retry.outcome.isDone && !retry.stillPending)
        #expect(!holdsResidue(storeURL))
        #expect(try await readOnly.latestSceneSnapshot()?.payload == Data("after".utf8))
    }

    /// One launch while the widget is mid-read: the compaction is busy, the container opens anyway. Released on return.
    private func launchWhileBusy(at storeURL: URL) async throws {
        let widgetRead = try RawConnection(storeURL)
        try widgetRead.beginRead()
        let container = try VitalsSchema.container(at: storeURL)
        #expect(pending(storeURL), "the failed compaction leaves the marker")
        let store = VitalsStore(modelContainer: container)
        #expect(try await store.latestSceneSnapshot()?.payload == Data("after".utf8), "the store opened normally")
        try await store.saveSceneSnapshot(SceneSnapshotSnapshot(
            cycleID: "93846", generatedAt: Self.at.addingTimeInterval(60), reason: "settlement", payload: Data("later".utf8)
        ))
        try widgetRead.endRead()
    }

    @Test("Launch path: when the compaction fails, container(at:) opens the store normally; the next launch compacts and clears the marker")
    func launchOpensStoreWhenCompactionFails() async throws {
        let storeURL = try makeStoreURL()
        defer { removeStore(at: storeURL) }
        try await writeResidue(at: storeURL)
        try await deleteEverything(at: storeURL)
        #expect(pending(storeURL))

        try await launchWhileBusy(at: storeURL)

        let container = try VitalsSchema.container(at: storeURL)
        #expect(!pending(storeURL), "the next launch compacted before opening")
        #expect(!holdsResidue(storeURL))
        let store = VitalsStore(modelContainer: container)
        #expect(try await store.latestSceneSnapshot()?.payload == Data("later".utf8))
    }

    @Test("A VACUUM that runs out of time is rolled back (the store keeps its rows); the marker is given up after maxTimedOutAttempts launches")
    func timedOutVacuumIsRolledBackThenGivenUp() async throws {
        let storeURL = try makeStoreURL()
        defer { removeStore(at: storeURL) }
        try await writeResidue(at: storeURL)
        try await deleteEverything(at: storeURL)
        // With no budget an attempt does not wait for locks, so wait here until the containers above have let go of the
        // store: under Xcode 27.1 SwiftData closes it a little after the container goes, and all three attempts came back
        // busy at the first checkpoint (Xcode Cloud build 4, 1 November 2026). The VACUUM still has the deleted pages to drop.
        try await waitUntilQuiet(storeURL)

        var attempts: [VitalsStoreCompaction.Attempt] = []
        for _ in 0..<VitalsStoreCompaction.maxTimedOutAttempts {
            let attempt = try #require(VitalsStoreCompaction.compactIfPending(storeURL: storeURL, budget: 0, progressInterval: 1))
            attempts.append(attempt)
        }

        let outcomes: String = attempts.map { "\($0.outcome) pending \($0.stillPending)" }.joined(separator: "; ")
        #expect(attempts.allSatisfy { $0.outcome == .timedOut(.vacuum) }, "\(outcomes)")
        #expect(attempts.dropLast().allSatisfy { $0.stillPending }, "\(outcomes)")
        #expect(attempts.last?.stillPending == false && !pending(storeURL), "\(outcomes)")
        let store = VitalsStore(modelContainer: try VitalsSchema.container(at: storeURL))
        #expect(try await store.latestSceneSnapshot()?.payload == Data("after".utf8))
    }

    // MARK: - The marker

    @Test("Marker round trip: absent → pending (idempotent) → cleared; with no store file the attempt clears it and creates nothing")
    func markerRoundTrip() throws {
        let storeURL = try makeStoreURL()
        defer { removeStore(at: storeURL) }
        let directory = storeURL.deletingLastPathComponent()
        #expect(!VitalsStoreCompaction.isPending(inStoreDirectory: directory))
        #expect(VitalsStoreCompaction.compactIfPending(storeURL: storeURL) == nil, "no marker: nothing done")

        try VitalsStoreCompaction.markPending(inStoreDirectory: directory)
        try VitalsStoreCompaction.markPending(inStoreDirectory: directory)
        #expect(VitalsStoreCompaction.isPending(inStoreDirectory: directory))
        #expect(VitalsStoreCompaction.timedOutAttempts(inStoreDirectory: directory) == 0)
        try VitalsStoreCompaction.clearPending(inStoreDirectory: directory)
        try VitalsStoreCompaction.clearPending(inStoreDirectory: directory)
        #expect(!VitalsStoreCompaction.isPending(inStoreDirectory: directory))

        try VitalsStoreCompaction.markPending(inStoreDirectory: directory)
        let attempt = VitalsStoreCompaction.compactIfPending(storeURL: storeURL)
        #expect(attempt == VitalsStoreCompaction.Attempt(outcome: .noStore, stillPending: false))
        #expect(!FileManager.default.fileExists(atPath: storeURL.path), "the compaction never creates the store")
    }

    @Test("scheduleCompaction: writes the marker beside an on-disk store; does nothing for an in-memory store")
    func scheduleCompactionWritesMarker() async throws {
        let storeURL = try makeStoreURL()
        defer { removeStore(at: storeURL) }
        let store = VitalsStore(modelContainer: try VitalsSchema.container(at: storeURL))
        #expect(!pending(storeURL))
        try await store.scheduleCompaction()
        #expect(pending(storeURL))
        #expect(FileManager.default.fileExists(
            atPath: storeURL.deletingLastPathComponent().appendingPathComponent(VitalsStoreCompaction.markerFileName).path
        ))

        let inMemory = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        try await inMemory.scheduleCompaction()
    }
}

/// A plain SQLite connection to the store file, standing in for the widget's process (its connection, or a fetch it is in
/// the middle of). Closed on deinit.
private final class RawConnection {
    private let handle: OpaquePointer

    struct Failure: Error {
        let code: Int32
    }

    init(_ storeURL: URL) throws {
        var handle: OpaquePointer?
        let code = storeURL.withUnsafeFileSystemRepresentation { path in
            sqlite3_open_v2(path, &handle, SQLITE_OPEN_READWRITE, nil)
        }
        guard code == SQLITE_OK, let handle else {
            sqlite3_close(handle)
            throw Failure(code: code)
        }
        // Wait for locks as the widget's Core Data connection does, rather than failing at once: SwiftData 27 closes a store
        // a little after its container goes, and the close's own checkpoint briefly locks the file (Xcode Cloud build 5,
        // 1 November 2026: the first read here came back SQLITE_BUSY).
        sqlite3_busy_timeout(handle, 5_000)
        self.handle = handle
    }

    deinit {
        sqlite3_close(handle)
    }

    /// One read: the connection then holds the file in WAL mode (idle, no transaction).
    func read() throws {
        _ = try count("SELECT count(*) FROM sqlite_master")
    }

    /// A read transaction that stays open until `endRead()`.
    func beginRead() throws {
        try exec("BEGIN")
        try read()
    }

    func endRead() throws {
        try exec("COMMIT")
    }

    /// `PRAGMA main.wal_checkpoint(TRUNCATE)`; true when the log was emptied (no other connection's read in the way).
    func checkpoint() throws -> Bool {
        var statement: OpaquePointer?
        let prepared = sqlite3_prepare_v2(handle, "PRAGMA main.wal_checkpoint(TRUNCATE)", -1, &statement, nil)
        defer { sqlite3_finalize(statement) }
        guard prepared == SQLITE_OK else { throw Failure(code: prepared) }
        let stepped = sqlite3_step(statement)
        guard stepped == SQLITE_ROW else { throw Failure(code: stepped) }
        return sqlite3_column_int(statement, 0) == 0
    }

    func count(_ sql: String) throws -> Int {
        var statement: OpaquePointer?
        let prepared = sqlite3_prepare_v2(handle, sql, -1, &statement, nil)
        defer { sqlite3_finalize(statement) }
        guard prepared == SQLITE_OK else { throw Failure(code: prepared) }
        let stepped = sqlite3_step(statement)
        guard stepped == SQLITE_ROW else { throw Failure(code: stepped) }
        return Int(sqlite3_column_int64(statement, 0))
    }

    private func exec(_ sql: String) throws {
        let code = sqlite3_exec(handle, sql, nil, nil, nil)
        guard code == SQLITE_OK else { throw Failure(code: code) }
    }
}
