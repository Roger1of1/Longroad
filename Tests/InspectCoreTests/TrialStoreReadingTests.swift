import CalibrationTrial
import Foundation
import Insights
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import InspectCore

/// `lr-inspect lp6`: a loaded store and an encrypted export become the participant the trial analysis reads (the analysis itself
/// is tested on Linux in CalibrationTrialTests).
@Suite("lr-inspect lp6: copied stores and encrypted exports to the LP6 trial analysis")
struct TrialStoreReadingTests {

    static let output = TrialSynthetic.generate(.init(studyID: "S", days: 10, bandShift: 1, seed: 3))

    static func cycle(_ id: String, start: Date) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID(id), start: start, end: nil, timezoneOffset: TrialSynthetic.offset, strain: nil, scoreState: .scored,
            updatedAt: start
        )
    }

    @Test("A loaded store: its records, check-ins and runs as the adapters map them; the night source from the cycle in force")
    func store() {
        let switchDay = TrialSynthetic.at(day: 5, hour: 0)
        let cycles = [Self.cycle("whoop-1", start: TrialSynthetic.at(day: -1, hour: 23)), Self.cycle("aw-2026-11-07", start: switchDay)]
        let dataset = InspectDataset(
            cycles: cycles, sleeps: [], recoveries: [:], appleDailies: [], settlements: [], degradedEvents: [], undecodableDegradedEvents: 0,
            eventCount: 0, rawCounts: [:], storedSnapshot: nil, source: .inMemory, issuedForecasts: Self.output.records,
            feelCheckIns: Self.output.checkIns, undecodableTrialEventTimes: [TrialSynthetic.at(day: 1, hour: 9), TrialSynthetic.at(day: 2, hour: 9)]
        )
        let participant = TrialStoreReading.participant(dataset, studyID: "S", enrolledAt: Self.output.participant.enrolledAt, source: "store x")
        let expected = Self.output.records.map { record in
            TrialAdapters.record(record, nightSource: record.issuedAt < switchDay ? "whoop" : "appleWatch")
        }
        #expect(participant.records == expected)
        #expect(participant.answers == Self.output.participant.answers)
        #expect(participant.decodingFailures == 2 && participant.studyID == "S" && participant.source == "store x")
        #expect(participant.decodingFailureTimes == [TrialSynthetic.at(day: 1, hour: 9), TrialSynthetic.at(day: 2, hour: 9)])
    }

    static func observation(_ kind: String, _ externalID: String, at date: Date) -> ExportEnvelope.Observation {
        ExportEnvelope.Observation(kind: kind, externalID: externalID, payload: Data(), observedAt: date, fetchedAt: date, sourceUpdatedAt: date)
    }

    @Test("An encrypted export decrypts with the passphrase from the environment variable the manifest names; none is refused; nights as in a store")
    func encryptedExport() async throws {
        var events: [ExportEnvelope.Event] = []
        for record in Self.output.records {
            events.append(.init(recordedAt: record.issuedAt, cycleID: "", kind: IssuedForecast.eventKind, detail: try CanonicalJSON.encode(record)))
        }
        for checkIn in Self.output.checkIns {
            events.append(.init(recordedAt: checkIn.recordedAt, cycleID: "", kind: FeelCheckIn.eventKind, detail: try CanonicalJSON.encode(checkIn)))
        }
        let undecodable = TrialSynthetic.at(day: 3, hour: 9)
        events.append(.init(recordedAt: undecodable, cycleID: "", kind: IssuedForecast.eventKind, detail: Data("{".utf8)))
        // A WHOOP night, then from day 5 an Apple Watch night, stored as the store stores it: its synthesized `aw-` cycle and its raw
        // `appleNight` observation at the same time.
        let switchDay = TrialSynthetic.at(day: 5, hour: 0)
        let observations = [
            Self.observation("cycle", "8a4c5f1e-whoop", at: TrialSynthetic.at(day: -1, hour: 23)),
            Self.observation("cycle", "aw-2026-11-07", at: switchDay),
            Self.observation("appleNight", "aw-2026-11-07", at: switchDay),
        ]
        let envelope = ExportEnvelope(
            schemaVersion: 4, engineVersion: "test", exportedAt: TrialSynthetic.epoch, observations: observations, settlements: [],
            events: events, journalTags: []
        )
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("lp6-export-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try VitalsExport.encrypt(envelope, passphrase: "pw", iterations: 1_000).write(to: folder.appendingPathComponent("s.lrbackup"))
        let entry = try JSONDecoder().decode(TrialManifest.Participant.self, from: Data("""
        {"studyID": "S", "enrolledAt": "2026-11-02T07:30:00+08:00", "encryptedExport": "s.lrbackup", "passphraseEnvironment": "LP6_S"}
        """.utf8))
        let enrolledAt = Self.output.participant.enrolledAt
        let read = try await TrialStoreReading.loader(environment: ["LP6_S": "pw"])(entry, enrolledAt, folder)
        #expect(read?.records == Self.output.records.map { record in
            TrialAdapters.record(record, nightSource: record.issuedAt < switchDay ? "whoop" : "appleWatch")
        })
        #expect(read?.answers == Self.output.participant.answers)
        #expect(read?.decodingFailureTimes == [undecodable])
        await #expect(throws: TrialStoreReading.Failure.self) {
            _ = try await TrialStoreReading.loader(environment: [:])(entry, enrolledAt, folder)
        }
    }
}
