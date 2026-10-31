import Foundation
import Insights
import SceneEngine
import Testing
import VitalsCore
@testable import CalibrationTrial

/// Through the real data path: records issued by `IssuedForecast.issue` with the five C1 entries `PersonalOffsetCalibration`
/// computes on the device (`TrialSynthetic`), the adapters, a plaintext export, the command, and the analysis.
@Suite("CalibrationTrial end to end: SceneEngine records, adapters, exports, command")
struct TrialEndToEndTests {

    static let higher = TrialSynthetic.generate(.init(studyID: "H", days: 35, bandShift: 1, seed: 7))
    static let matching = TrialSynthetic.generate(.init(studyID: "M", days: 35, bandShift: 0, seed: 7))

    @Test("A person whose answers sit one band above F0-fixed: C1 learns δ > 0 and errs less than F0-display")
    func higherBand() throws {
        let output = Self.higher
        let last = try #require(output.records.last?.shadowForecasts)
        let steps = last.compactMap { $0.auxiliary.personalOffset?.deltaSteps }
        #expect(steps.count == 5 && steps.allSatisfy { $0 > 0 }, "δ > 0 for every λ by the fifth week: \(steps)")
        #expect(steps == steps.sorted(by: >), "a larger λ never moves further: \(steps)")

        let plan = TrialSynthetic.plan()
        let trial = PreparedTrial.prepare(plan: plan, participants: [output.participant])
        let pairs = try #require(trial.participants.first?.pairs)
        #expect(pairs.count == output.checkIns.count, "every answer is matched once")
        let late = pairs.filter { $0.rank > 30 }
        for index in TrialConstants.candidates.indices {
            let c1 = TrialDevelopmentAnalysis.meanError(late) { $0.candidates[index] }
            let display = TrialDevelopmentAnalysis.meanError(late) { $0.display }
            #expect(c1 < display, "C1-λ\(TrialConstants.candidates[index].lambda): \(c1) vs F0-display \(display)")
        }
    }

    @Test("A person whose answers match F0: δ stays 0 for every λ and C1 equals F0-fixed on every pair")
    func matchingF0() throws {
        let output = Self.matching
        let steps = output.records.flatMap { $0.shadowForecasts ?? [] }.compactMap { $0.auxiliary.personalOffset?.deltaSteps }
        #expect(!steps.isEmpty && steps.allSatisfy { $0 == 0 })
        let trial = PreparedTrial.prepare(plan: TrialSynthetic.plan(), participants: [output.participant])
        let pairs = try #require(trial.participants.first?.pairs)
        #expect(pairs.allSatisfy { pair in pair.candidates.allSatisfy { $0 == pair.fixed } && pair.observed == pair.fixed })
    }

    @Test("Matching agrees with the device's C1 training match (PersonalOffsetCalibration.matchedPairs)")
    func matchingAgreesWithDevice() throws {
        // Extra answers that compete for records: two per target, some within 5 minutes of each other (corrections).
        var random = TrialRandom(seed: 99)
        var answers = Self.higher.checkIns.compactMap(TrialAdapters.answer)
        for record in Self.higher.records where random.index(below: 3) == 0 {
            let time = record.targetTime.addingTimeInterval(Double(random.index(below: 1_800)) - 900)
            answers.append(TrialAnswer(
                id: "extra.\(Int(time.timeIntervalSince1970))", observedAt: time, availableAt: time, timezoneOffset: TrialSynthetic.offset,
                energy: 1 + random.index(below: 5)
            ))
        }
        let cleaned = TrialMatching.clean(answers) { _ in true }.kept
        let records = Self.higher.participant.records
        let matching = TrialMatching.match(answers: cleaned, records: records)
        let ours = Set(matching.answers.indices.compactMap { index in
            matching.recordOfAnswer[index].map { "\(matching.answers[index].id)→\(matching.records[$0].id)" }
        })
        let responses = answers.map {
            PersonalOffsetCalibration.Response(id: $0.id, observedAt: $0.observedAt, availableAt: $0.availableAt, energy: $0.energy)
        }
        let deviceAnswers = PersonalOffsetCalibration.trainingResponses(responses, before: .distantFuture)
        #expect(deviceAnswers.map(\.id) == cleaned.map(\.id), "the same cleaning")
        let device = Set(PersonalOffsetCalibration.matchedPairs(responses: deviceAnswers, records: Self.higher.records).map {
            "\($0.response.id)→\($0.record.recordID)"
        })
        #expect(ours == device)
        #expect(ours.count > Self.higher.checkIns.count / 2)
    }

    @Test("Adapters: bands, F0-fixed, the five entries with δ and cutoff, the canonical tie key; check-ins give energy and surface")
    func adapters() throws {
        let stored = try #require(Self.higher.records.last)
        let record = TrialAdapters.record(stored, nightSource: "whoop")
        #expect(record.id == stored.recordID && record.issuedAt == stored.issuedAt && record.sceneVersion == SceneEngine.version)
        #expect(record.display == TrialAdapters.band(stored.predictedBand))
        #expect(record.fixed == stored.referenceForecast.map { TrialAdapters.band($0.band) })
        #expect(record.entries?.map(\.candidateID) == TrialConstants.candidates.map(\.id))
        #expect(TrialConstants.candidates.map(\.id) == SceneConstants.Forecast.PersonalOffset.candidates.map(\.id))
        #expect(TrialConstants.candidates.map(\.lambda) == SceneConstants.Forecast.PersonalOffset.candidates.map(\.lambda))
        #expect(TrialConstants.deltaSteps == SceneConstants.Forecast.PersonalOffset.deltaSteps)
        #expect(TrialConstants.matchEarliest == SceneConstants.Forecast.PersonalOffset.matchEarliest)
        #expect(TrialConstants.matchLatest == SceneConstants.Forecast.PersonalOffset.matchLatest)
        #expect(TrialConstants.correctionGap == SceneConstants.Forecast.PersonalOffset.correctionGap)
        let entry = try #require(record.entries?.first)
        let details = try #require(stored.shadowForecasts?.first?.auxiliary.personalOffset)
        #expect(entry.deltaSteps == details.deltaSteps && entry.cutoff == details.estimationCutoff && entry.fallback == nil)
        #expect(entry.cutoff == TrialCalendar.weekCutoff(stored.issuedAt, offset: TrialSynthetic.offset))
        #expect(record.tieKey == Array(try CanonicalJSON.encode(stored)))
        let checkIn = try #require(Self.higher.checkIns.first)
        let answer = try #require(TrialAdapters.answer(checkIn))
        #expect(answer.energy == checkIn.energy && answer.surface == "app" && answer.exposure == nil && answer.availableAt == checkIn.recordedAt)
        let feelingOnly = FeelCheckIn(
            id: "feel.1", recordedAt: checkIn.recordedAt, timezoneOffset: 0, slot: .morning, feel: 3, energy: nil, entry: .widget
        )
        #expect(TrialAdapters.answer(feelingOnly) == nil)
    }

    /// An export's plaintext with these records and check-ins, as `VitalsExport` encodes the envelope.
    static func plaintext(records: [IssuedForecast], checkIns: [FeelCheckIn], extra: [(String, Data)] = []) throws -> Data {
        var events: [[String: Any]] = []
        func event(_ kind: String, _ detail: Data, at date: Date) {
            events.append(["recordedAt": date.timeIntervalSince1970, "cycleID": "", "kind": kind, "detail": detail.base64EncodedString()])
        }
        for record in records { event(IssuedForecast.eventKind, try CanonicalJSON.encode(record), at: record.issuedAt) }
        for checkIn in checkIns { event(FeelCheckIn.eventKind, try CanonicalJSON.encode(checkIn), at: checkIn.recordedAt) }
        for (kind, detail) in extra { event(kind, detail, at: Date(timeIntervalSince1970: 0)) }
        let observations: [[String: Any]] = [[
            "kind": "appleNight", "externalID": "aw-1", "payload": "", "observedAt": TrialSynthetic.epoch.timeIntervalSince1970 - 86_400,
            "fetchedAt": 0, "sourceUpdatedAt": 0,
        ]]
        let envelope: [String: Any] = [
            "schemaVersion": 4, "engineVersion": "x", "exportedAt": 0, "observations": observations, "settlements": [],
            "events": events, "journalTags": [], "sceneSnapshots": [], "focusSessions": [], "experimentUnits": [],
        ]
        return try JSONSerialization.data(withJSONObject: envelope)
    }

    @Test("A plaintext export reads to the same participant as the adapters; undecodable events are counted; night source from the nights")
    func exportReader() throws {
        let output = Self.matching
        let data = try Self.plaintext(
            records: output.records, checkIns: output.checkIns, extra: [(IssuedForecast.eventKind, Data("{".utf8)), ("other", Data())]
        )
        let read = try TrialExportReader.participant(plaintext: data, studyID: "M", enrolledAt: output.participant.enrolledAt, source: "x")
        #expect(read.records.count == output.records.count && read.answers == output.participant.answers)
        #expect(read.decodingFailures == 1)
        #expect(read.records.allSatisfy { $0.nightSource == "appleWatch" })
        let direct = output.records.map { TrialAdapters.record($0, nightSource: "appleWatch") }
        #expect(read.records == direct)
    }

    @Test("The command: parsing, a manifest with exports, the final refusal without a lock, the synthetic run's determinism")
    func command() async throws {
        #expect(throws: TrialCommand.Failure.help) { try TrialCommand.parse(["--help"]) }
        #expect(throws: TrialCommand.Failure.self) { try TrialCommand.parse(["final"]) }
        #expect(throws: TrialCommand.Failure.self) { try TrialCommand.parse(["synthetic", "x.json"]) }
        #expect(try TrialCommand.parse(["synthetic", "--participants", "3", "--days", "30"]) == .init(mode: .synthetic, participants: 3, days: 30))

        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("lp6-command-\(UInt64(TrialSynthetic.epoch.timeIntervalSince1970))-\(#line)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        for output in [Self.higher, Self.matching] {
            try Self.plaintext(records: output.records, checkIns: output.checkIns)
                .write(to: folder.appendingPathComponent("\(output.participant.studyID).json"))
        }
        let manifest = """
        {"allocationSeed": "4c50362d73796e746865746963", "block": {"id": "B1", "sceneVersions": ["\(SceneEngine.version)"]},
         "participants": [
           {"studyID": "H", "enrolledAt": "2026-11-02T07:30:00+08:00", "export": "H.json"},
           {"studyID": "M", "enrolledAt": "2026-11-02T07:30:00+08:00", "export": "M.json"}]}
        """
        let manifestURL = folder.appendingPathComponent("manifest.json")
        try Data(manifest.utf8).write(to: manifestURL)
        let development = try await TrialCommand.run(.init(mode: .development, manifest: manifestURL.path))
        #expect(development.contains("# LP6 development analysis") && development.contains("Selected: C1-λ"))
        await #expect(throws: TrialCommand.Failure.self) {
            _ = try await TrialCommand.run(.init(mode: .final, manifest: manifestURL.path))
        }
        // A store needs the Mac's loader.
        let storeManifest = manifest.replacingOccurrences(of: "\"export\": \"M.json\"", with: "\"store\": \"M\"")
        try Data(storeManifest.utf8).write(to: manifestURL)
        await #expect(throws: TrialCommand.Failure.self) {
            _ = try await TrialCommand.run(.init(mode: .development, manifest: manifestURL.path))
        }

        let first = TrialCommand.synthetic(participants: 3, days: 36)
        #expect(first == TrialCommand.synthetic(participants: 3, days: 36))
        #expect(first.contains("# LP6 final analysis") && first.contains("## Decision (section 13)"))
    }
}
