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

    /// Records the way the device issues them, at most one per 30-minute slot at any time inside it (so consecutive records are 1 to
    /// 59 minutes apart), on the first `days` days of `higher`'s stored inputs; on about one slot in four a second record at the same
    /// instant with another trigger (equal issue times, different bytes: the tie rule).
    static func denseRecords(days: Int, random: inout TrialRandom) -> [IssuedForecast] {
        var records: [IssuedForecast] = []
        var seen = Set<Date>()
        for stored in higher.records where seen.count < days {
            guard let inputs = stored.forecastInputs, seen.insert(inputs.wakeTime).inserted else { continue }
            let timeline = WeatherForecaster.timeline(
                from: inputs.wakeTime, until: inputs.wakeTime.addingTimeInterval(16 * 3_600), step: SceneConstants.Forecast.timelineStep,
                inputs: inputs, parameters: stored.parameters
            )
            // Slots from 08:00 to 21:30; the last target is before the timeline's end (wake + 16 h).
            for slot in 0..<27 {
                let issuedAt = inputs.wakeTime.addingTimeInterval(3_600 + Double(slot) * 1_800 + Double(random.index(below: 1_800)))
                let triggers = random.index(below: 4) == 0 ? ["postureOrPosition", "settlement"] : ["postureOrPosition"]
                for trigger in triggers {
                    if let record = TrialSynthetic.issue(at: issuedAt, inputs: inputs, parameters: stored.parameters, timeline: timeline, trigger: trigger) {
                        records.append(record)
                    }
                }
            }
        }
        return records
    }

    @Test("Matching agrees with the device's C1 training match (PersonalOffsetCalibration.matchedPairs), on records 30 minutes apart")
    func matchingAgreesWithDevice() throws {
        var random = TrialRandom(seed: 99)
        let stored = Self.denseRecords(days: 10, random: &random)
        #expect(stored.count > 10 * 27)
        // Answers that compete for records: one to three near each target, some within 5 minutes of each other (corrections),
        // some at the same time as another (a correction too), and a few of the person's own check-ins.
        var answers = Self.higher.checkIns.compactMap(TrialAdapters.answer)
        for record in stored where random.index(below: 2) == 0 {
            for _ in 0...random.index(below: 3) {
                let time = record.targetTime.addingTimeInterval(Double(random.index(below: 1_800)) - 900)
                answers.append(TrialAnswer(
                    id: "extra.\(answers.count)", observedAt: time, availableAt: time, timezoneOffset: TrialSynthetic.offset,
                    energy: 1 + random.index(below: 5)
                ))
            }
        }
        let cleaned = TrialMatching.clean(answers) { _ in true }.kept
        let records = stored.map { TrialAdapters.record($0, nightSource: "whoop") }
        let matching = TrialMatching.match(answers: cleaned, records: records)
        // Records with equal issue times share an id, so a pair names its record by its canonical encoding (the tie key).
        let ours = Set(matching.answers.indices.compactMap { index in
            matching.recordOfAnswer[index].map { PairKey(answer: matching.answers[index].id, record: matching.records[$0].tieKey) }
        })
        let responses = answers.map {
            PersonalOffsetCalibration.Response(id: $0.id, observedAt: $0.observedAt, availableAt: $0.availableAt, energy: $0.energy)
        }
        let deviceAnswers = PersonalOffsetCalibration.trainingResponses(responses, before: .distantFuture)
        #expect(deviceAnswers.map(\.id) == cleaned.map(\.id), "the same cleaning")
        let device = Set(try PersonalOffsetCalibration.matchedPairs(responses: deviceAnswers, records: stored).map {
            PairKey(answer: $0.response.id, record: Array(try CanonicalJSON.encode($0.record)))
        })
        #expect(ours == device)

        // Premises: every path of the rule is compared. Some answer's latest record in its window was taken, so it took an earlier
        // one; some pair's record has a twin with the same issue time; some answers found every record in their window taken.
        let window = { (answer: TrialAnswer) in
            answer.observedAt.addingTimeInterval(-TrialConstants.matchEarliest)...answer.observedAt.addingTimeInterval(-TrialConstants.matchLatest)
        }
        var tookEarlier = 0
        var tied = 0
        for (index, answer) in matching.answers.enumerated() {
            guard let recordIndex = matching.recordOfAnswer[index] else { continue }
            let record = matching.records[recordIndex]
            if matching.records.contains(where: { window(answer).contains($0.issuedAt) && $0.issuedAt > record.issuedAt }) { tookEarlier += 1 }
            if matching.records.contains(where: { $0.issuedAt == record.issuedAt && $0.tieKey != record.tieKey }) { tied += 1 }
        }
        #expect(tookEarlier > 0 && tied > 0 && !matching.displaced.isEmpty, "earlier \(tookEarlier), tied \(tied), displaced \(matching.displaced.count)")
        #expect(ours.count > stored.count / 4)
    }

    struct PairKey: Hashable {
        let answer: String
        let record: [UInt8]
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
        func observation(_ kind: String, _ externalID: String, daysBefore: Double) -> [String: Any] {
            [
                "kind": kind, "externalID": externalID, "payload": "",
                "observedAt": TrialSynthetic.epoch.timeIntervalSince1970 - daysBefore * 86_400, "fetchedAt": 0, "sourceUpdatedAt": 0,
            ]
        }
        // A WHOOP night, then an Apple Watch night stored as the store stores it: its synthesized `aw-` cycle and, at the same time,
        // its raw `appleNight` observation (the same night, not a second one).
        let observations: [[String: Any]] = [
            observation("cycle", "6f1d2c3b-0000-4000-8000-000000000001", daysBefore: 2),
            observation("cycle", "aw-2026-11-01", daysBefore: 1),
            observation("appleNight", "aw-2026-11-01", daysBefore: 1),
        ]
        let envelope: [String: Any] = [
            "schemaVersion": 4, "engineVersion": "x", "exportedAt": 0, "observations": observations, "settlements": [],
            "events": events, "journalTags": [], "sceneSnapshots": [], "focusSessions": [], "experimentUnits": [],
        ]
        return try JSONSerialization.data(withJSONObject: envelope)
    }

    @Test("A plaintext export reads to the same participant as the adapters; undecodable events are counted; night source from the cycles")
    func exportReader() throws {
        let output = Self.matching
        let data = try Self.plaintext(
            records: output.records, checkIns: output.checkIns, extra: [(IssuedForecast.eventKind, Data("{".utf8)), ("other", Data())]
        )
        let read = try TrialExportReader.participant(plaintext: data, studyID: "M", enrolledAt: output.participant.enrolledAt, source: "x")
        #expect(read.records.count == output.records.count && read.answers == output.participant.answers)
        #expect(read.decodingFailures == 1 && read.decodingFailureTimes == [Date(timeIntervalSince1970: 0)])
        // The latest night before every record is the Apple Watch night: its `aw-` cycle, not a WHOOP night tied with its raw row.
        #expect(read.records.allSatisfy { $0.nightSource == "appleWatch" })
        let direct = output.records.map { TrialAdapters.record($0, nightSource: "appleWatch") }
        #expect(read.records == direct)
        // Without the Apple Watch night's cycle, the WHOOP cycle is in force: an `appleNight` row alone is not a night.
        let events = try output.records.map { (kind: IssuedForecast.eventKind, detail: try CanonicalJSON.encode($0), recordedAt: $0.issuedAt) }
        let whoopOnly = TrialExportReader.participant(
            events: events, observations: [
                ("cycle", "6f1d2c3b-0000-4000-8000-000000000001", TrialSynthetic.epoch.addingTimeInterval(-2 * 86_400)),
                ("appleNight", "aw-2026-11-01", TrialSynthetic.epoch.addingTimeInterval(-86_400)),
            ], studyID: "M", enrolledAt: output.participant.enrolledAt, source: "x"
        )
        #expect(whoopOnly.records == output.records.map { TrialAdapters.record($0, nightSource: "whoop") })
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
