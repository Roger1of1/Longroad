import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// The stored form of issued forecasts (31 October 2026, `IssuedForecast+SleepHistory`): the sleep episodes go once into a
/// content-addressed history, the record names them, and reading gives back the record as issued, bit for bit. Also the digest
/// itself (FIPS 180-4 vectors) and the bytes saved on a realistic 30-day history.
@Suite("IssuedForecast stored form: sleep histories stored once, records whole again")
struct IssuedForecastSleepHistoryTests {

    typealias Reproducibility = IssuedForecastReproducibilityTests
    typealias Calibration = PersonalOffsetCalibration

    static func at(day: Int, hour: Double) -> Date { GoldenDay.at(day: day, hour: hour) }

    static func roundTrip<Value: Codable>(_ value: Value) throws -> Value {
        try CanonicalJSON.decode(Value.self, from: CanonicalJSON.encode(value))
    }

    /// Stores `record` the way the recorder does and reads it back from the two payloads.
    static func storedAndRead(_ record: IssuedForecast) throws -> IssuedForecast {
        let split = try #require(record.storageForm())
        let storedRecord = try roundTrip(split.record)
        let storedHistory = try roundTrip(split.sleepHistory)
        return storedRecord.resolvingSleepHistory(IssuedForecast.sleepHistoriesByDigest([storedHistory]))
    }

    /// Inputs with every field set: a workout with its class, travel, a nap known at issue, the steady-state flag.
    static func everyField(day: Int, issuedAt: Date) -> ForecastInputs {
        let nap = ObservedDaytimeSleep(issuedAt: issuedAt, episodes: [
            ObservedSleepEpisode(start: at(day: day, hour: 12.5), end: at(day: day, hour: 13.25), availableAt: issuedAt),
        ])
        let base = Reproducibility.inputs(day: day, lastNightHours: 6.5, workoutEnd: at(day: day, hour: 9), daytimeSleep: nap)
        return ForecastInputs(
            episodes: base.episodes, wakeTime: base.wakeTime, habitualWakeSecondsOfDay: 6.75 * 3_600, lastWorkoutEnd: base.lastWorkoutEnd,
            lastWorkoutIntensity: .longOrHard, timezoneOffset: base.timezoneOffset, usesSteadyStateStart: true,
            travel: CircadianTravel(start: at(day: day - 1, hour: 7), initialLag: 3 * 3_600, transitionDays: 3), daytimeSleep: nap
        )
    }

    // MARK: - Digest

    @Test("SHA-256 matches the FIPS 180-4 test vectors (empty, one block, two blocks, the 896-bit message, a million a's)")
    func digestVectors() {
        let vectors: [(String, String)] = [
            ("", "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"),
            ("abc", "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"),
            ("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq", "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"),
            (
                "abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu",
                "cf5b16a778af8380036ce59e7b0492370b249b11e8f07a51afac45037afee9d1"
            ),
        ]
        for (message, digest) in vectors {
            #expect(ContentDigest.sha256Hex(Data(message.utf8)) == digest, "\(message.prefix(8))")
        }
        let million = Data(repeating: UInt8(ascii: "a"), count: 1_000_000)
        #expect(ContentDigest.sha256Hex(million) == "cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0")
        // Padding edges: 55, 56 and 64 bytes need one, two and two blocks.
        let lengths = [55, 56, 63, 64, 65]
        let digests = Set(lengths.map { ContentDigest.sha256Hex(Data(repeating: 0x61, count: $0)) })
        #expect(digests.count == lengths.count && digests.allSatisfy { $0.count == 64 })
    }

    // MARK: - Split and rejoin

    @Test("Split and rejoin give back the record as issued: equal, every input field kept, the same canonical bytes as stored whole")
    func splitRejoinIdentity() throws {
        let issuedAt = Self.at(day: 0, hour: 15)
        let inputs = Self.everyField(day: 0, issuedAt: issuedAt)
        let issued = try #require(Reproducibility.issue(at: issuedAt, inputs: inputs, parameters: Reproducibility.calibrated))
        let reference = try #require(issued.referenceForecast)
        let cutoff = Calibration.weekCutoff(at: issuedAt, timezoneOffset: inputs.timezoneOffset)
        let estimates = SceneConstants.Forecast.PersonalOffset.candidates.map { candidate in
            Calibration.Estimate(candidateID: candidate.id, lambda: candidate.lambda, deltaSteps: 2, cutoff: cutoff, trainingCount: 12, pairsWithoutInputs: 1)
        }
        let record = issued.withShadowForecasts(Calibration.shadowForecasts(
            inputs: inputs, targetTime: issued.targetTime, reference: reference.parameters, estimates: estimates
        ))

        let split = try #require(record.storageForm())
        #expect(split.record.forecastInputs == nil && split.record.awaitsSleepHistory)
        let shared = try #require(split.record.sharedSleepInputs)
        #expect(shared.inputs == inputs.replacingEpisodes([]) && shared.inputs.episodes.isEmpty)
        #expect(shared.sleepEpisodeCount == inputs.episodes.count && split.sleepHistory.episodes == inputs.episodes)
        #expect(shared.sleepHistoryDigest == split.sleepHistory.digest && split.sleepHistory.isIntact)
        #expect(split.sleepHistory.digest == ContentDigest.sha256Hex(try CanonicalJSON.encode(inputs.episodes)))
        // Everything but the inputs is untouched.
        #expect(split.record.replacingInputs(forecastInputs: inputs, sharedSleepInputs: nil) == record)

        // In memory and through storage.
        #expect(split.record.resolvingSleepHistory([split.sleepHistory.digest: split.sleepHistory]) == record)
        let read = try Self.storedAndRead(record)
        #expect(read == (try Self.roundTrip(record)))
        #expect(read.forecastInputs == inputs, "travel, workout class, steady state and the nap all come back")
        #expect(try CanonicalJSON.encode(read) == CanonicalJSON.encode(record), "the bytes of the record stored whole")
        #expect(!String(decoding: try CanonicalJSON.encode(split.record), as: UTF8.self).contains("\"forecastInputs\""))
        // Its bands recompute as before.
        #expect(read.recomputedWeather == read.predictedWeather)
        #expect(read.recomputedReferenceForecast == read.referenceForecast)
        #expect(Calibration.shadowForecasts(
            inputs: try #require(read.forecastInputs), targetTime: read.targetTime, reference: reference.parameters, estimates: estimates
        ) == read.shadowForecasts)
        // `withShadowForecasts` keeps the stored form.
        #expect(split.record.withShadowForecasts(nil).sharedSleepInputs == shared)
    }

    @Test("Nothing to split without inputs; records stored whole, or without inputs, read unchanged; the key is absent from both")
    func oldFormsUnchanged() throws {
        let issuedAt = Self.at(day: 0, hour: 11)
        let whole = try #require(Reproducibility.issue(at: issuedAt, inputs: Reproducibility.inputs(day: 0), parameters: .initial))
        let legacy = Reproducibility.legacy(whole)
        #expect(legacy.storageForm() == nil)
        for record in [whole, legacy] {
            let text = String(decoding: try CanonicalJSON.encode(record), as: UTF8.self)
            #expect(!text.contains("\"sharedSleepInputs\""), "absent, so older payloads keep their bytes")
            let decoded = try Self.roundTrip(record)
            #expect(decoded.sharedSleepInputs == nil && !decoded.awaitsSleepHistory)
            #expect(decoded.resolvingSleepHistory([:]) == decoded)
            #expect(IssuedForecast.resolvingSleepHistories([decoded], histories: []) == [decoded])
        }
        // A record stored whole before this change decodes from its exact old bytes and recomputes.
        let oldBytes = try CanonicalJSON.encode(whole)
        let old = try CanonicalJSON.decode(IssuedForecast.self, from: oldBytes)
        #expect(old.recomputedWeather == old.predictedWeather && old.recomputedReferenceForecast == old.referenceForecast)
        #expect(try CanonicalJSON.encode(old) == oldBytes)
    }

    @Test("A missing, damaged or wrong-length history leaves the record awaiting it: no inputs, nothing recomputed, never guessed")
    func unresolvedStaysWithoutInputs() throws {
        let issuedAt = Self.at(day: 0, hour: 12)
        let record = try #require(Reproducibility.issue(at: issuedAt, inputs: Reproducibility.inputs(day: 0), parameters: .initial))
        let split = try #require(record.storageForm())
        let digest = split.sleepHistory.digest
        let shorter = Array(split.sleepHistory.episodes.dropFirst())
        let damaged = IssuedForecast.SleepHistory(digest: digest, episodes: shorter)
        #expect(!damaged.isIntact)
        let cases: [[String: IssuedForecast.SleepHistory]] = [
            [:],
            [digest: damaged],
            ["another digest": split.sleepHistory],
        ]
        for histories in cases {
            let unresolved = split.record.resolvingSleepHistory(histories)
            #expect(unresolved == split.record && unresolved.awaitsSleepHistory)
            #expect(unresolved.recomputedWeather == nil && unresolved.recomputedReferenceForecast == nil)
            #expect(Calibration.recomputedShadowForecasts(for: unresolved, records: [], responses: []) == nil)
        }
        // Damaged copies are left out of the lookup; an intact copy beside them is used.
        #expect(IssuedForecast.sleepHistoriesByDigest([damaged]).isEmpty)
        #expect(IssuedForecast.resolvingSleepHistories([split.record], histories: [damaged, split.sleepHistory]) == [record])
        // A pair with an unresolved record counts as a pair without inputs (as a pre-LP6 one).
        let response = Calibration.Response(id: "feel.1", observedAt: record.issuedAt + 3_600, availableAt: record.issuedAt + 3_600, energy: 2)
        let pairs = Calibration.matchedPairs(responses: [response], records: [split.record])
        let estimates = Calibration.estimates(pairs: pairs, reference: .initial, cutoff: record.issuedAt + 86_400 * 7)
        #expect(pairs.count == 1 && estimates.allSatisfy { $0.pairsWithoutInputs == 1 && $0.trainingCount == 0 })
    }

    // MARK: - C1 through the stored form

    @Test("Every C1 entry and F0 band recomputes bit for bit from the stored form (split records, histories, one record stored whole)")
    func c1ReproducibleFromStoredForm() throws {
        // The device of `IssuedForecastReproducibilityTests.c1Reproducible`, storing records the new way: histories once, records
        // without episodes. One record stays whole (stored before the change) and one has no inputs (before LP6).
        var storedRecords: [Data] = []
        var storedHistories: [String: Data] = [:]
        var answers: [Calibration.Response] = []
        var weekly: (cutoff: Date, estimates: [Calibration.Estimate])?
        var issuedCount = 0
        func readAll() throws -> [IssuedForecast] {
            let histories = try storedHistories.values.map { try CanonicalJSON.decode(IssuedForecast.SleepHistory.self, from: $0) }
            let records = try storedRecords.map { try CanonicalJSON.decode(IssuedForecast.self, from: $0) }
            return IssuedForecast.resolvingSleepHistories(records, histories: histories)
        }
        for event in Reproducibility.history() {
            switch event {
            case .answer(let response):
                answers.append(response)
            case .issue(let time, let inputs, let isLegacy):
                let issued = try #require(Reproducibility.issue(at: time, inputs: inputs, parameters: Reproducibility.calibrated))
                issuedCount += 1
                if isLegacy {
                    storedRecords.append(try CanonicalJSON.encode(Reproducibility.legacy(issued)))
                    continue
                }
                let reference = try #require(issued.referenceForecast)
                let cutoff = Calibration.weekCutoff(at: time, timezoneOffset: inputs.timezoneOffset)
                if weekly?.cutoff != cutoff {
                    let known = try readAll()
                    weekly = (cutoff, Calibration.estimates(records: known, responses: answers, cutoff: cutoff, reference: reference.parameters))
                }
                let entries = try #require(Calibration.shadowForecasts(
                    inputs: inputs, targetTime: issued.targetTime, reference: reference.parameters, estimates: weekly?.estimates ?? []
                ))
                let complete = issued.withShadowForecasts(entries)
                if issuedCount == 5 {
                    storedRecords.append(try CanonicalJSON.encode(complete))
                    continue
                }
                let split = try #require(complete.storageForm())
                storedHistories[split.sleepHistory.digest] = try CanonicalJSON.encode(split.sleepHistory)
                storedRecords.append(try CanonicalJSON.encode(split.record))
            }
        }
        #expect(storedHistories.count == 16, "one history per distinct seven-night set (one a day), not one per record")

        let records = try readAll()
        #expect(records.count == 64)
        #expect(records.filter(\.awaitsSleepHistory).isEmpty)
        var checked = 0
        for record in records {
            guard let entries = record.shadowForecasts else { continue }
            #expect(record.recomputedWeather == record.predictedWeather)
            #expect(record.recomputedReferenceForecast == record.referenceForecast)
            #expect(Calibration.recomputedShadowForecasts(for: record, records: records, responses: answers) == entries)
            checked += 1
        }
        #expect(checked == 63)
        let last = try #require(records.last?.shadowForecasts)
        #expect(last.contains { ($0.auxiliary.personalOffset?.deltaSteps ?? 0) != 0 }, "premise: δ moves")
    }

    // MARK: - Bytes on a realistic history

    /// Sub-second parts of recorded sleep times: WHOOP's API gives milliseconds, HealthKit samples carry microseconds.
    enum TimeGrain: String, CaseIterable {
        case milliseconds
        case microseconds

        func fraction(_ seed: Int) -> TimeInterval {
            switch self {
            case .milliseconds: Double((seed * 7_919) % 1_000) / 1_000
            case .microseconds: Double((seed * 7_919_093) % 1_000_000) / 1_000_000
            }
        }
    }

    /// A realistic month: 35 nights before day 0 and 30 after, bedtimes and wakes with jitter and sub-second times, a nap every
    /// fifth day, 20 records a day between 07:30 and 21:45 (each with its 35-day sleep window as the scene reads it, the nap once it
    /// ended, a workout every third day, and five C1 entries). One cycle per day.
    static func realisticMonth(_ grain: TimeGrain) throws -> [(cycle: Int, record: IssuedForecast)] {
        var sleeps: [SleepEpisode] = []
        var naps: [SleepEpisode] = []
        for night in -36...30 {
            let seed = night + 100
            let jitter = Double((night * 37 + 101) % 53) - 26
            let bed = at(day: night - 1, hour: 23.2).addingTimeInterval(jitter * 60 + grain.fraction(seed))
            let wake = at(day: night, hour: 7.05).addingTimeInterval(jitter * 41 + grain.fraction(seed + 1_000))
            sleeps.append(SleepEpisode(start: bed, end: wake))
            if (night + 40) % 5 == 0 {
                let napStart = at(day: night, hour: 13.4).addingTimeInterval(grain.fraction(seed + 2_000))
                let nap = SleepEpisode(start: napStart, end: at(day: night, hour: 13.95).addingTimeInterval(grain.fraction(seed + 3_000)))
                naps.append(nap)
                sleeps.append(nap)
            }
        }
        sleeps.sort { $0.start < $1.start }
        var output: [(cycle: Int, record: IssuedForecast)] = []
        for day in 0..<30 {
            for slot in 0..<20 {
                let issuedAt = at(day: day, hour: 7.5 + Double(slot) * 0.75).addingTimeInterval(Double(slot % 3) * 17.25)
                let window = sleeps.filter { $0.start >= issuedAt.addingTimeInterval(-35 * 86_400) && $0.end <= issuedAt }
                let wake = try #require(window.last { $0.end.timeIntervalSince($0.start) > 4 * 3_600 }).end
                let napsToday = naps.filter { $0.end > wake && $0.end <= issuedAt }
                let observed: ObservedDaytimeSleep? = napsToday.isEmpty ? nil : ObservedDaytimeSleep(
                    issuedAt: issuedAt, episodes: napsToday.map { ObservedSleepEpisode(start: $0.start, end: $0.end, availableAt: issuedAt) }
                )
                let workout: Date? = day % 3 == 0 ? at(day: day, hour: 7.9).addingTimeInterval(grain.fraction(day + 4_000)) : nil
                let inputs = ForecastInputs(
                    episodes: window, wakeTime: wake, habitualWakeSecondsOfDay: 25_380, lastWorkoutEnd: workout,
                    lastWorkoutIntensity: workout == nil ? nil : .general, timezoneOffset: GoldenDay.offset, usesSteadyStateStart: false,
                    daytimeSleep: observed
                )
                guard let issued = Reproducibility.issue(at: issuedAt, inputs: inputs, parameters: Reproducibility.calibrated),
                      let reference = issued.referenceForecast
                else { continue }
                let cutoff = Calibration.weekCutoff(at: issuedAt, timezoneOffset: inputs.timezoneOffset)
                let estimates = SceneConstants.Forecast.PersonalOffset.candidates.enumerated().map { index, candidate in
                    Calibration.Estimate(
                        candidateID: candidate.id, lambda: candidate.lambda, deltaSteps: index - 2, cutoff: cutoff, trainingCount: 40 + day,
                        pairsWithoutInputs: 0
                    )
                }
                let entries = try #require(Calibration.shadowForecasts(
                    inputs: inputs, targetTime: issued.targetTime, reference: reference.parameters, estimates: estimates
                ))
                output.append((day, issued.withShadowForecasts(entries)))
            }
        }
        return output
    }

    /// Bytes of one month stored whole and split (per record means), and where the split record's bytes go.
    struct MonthBytes {
        var records = 0
        var whole = 0
        var split = 0
        var histories = 0
        var historyCount = 0
        var episodes = 0
        var parts: [String: Int] = [:]

        func mean(_ bytes: Int) -> Double { Double(bytes) / Double(records) }
        var together: Double { mean(split + histories) }
    }

    static func measure(_ month: [(cycle: Int, record: IssuedForecast)]) throws -> MonthBytes {
        var bytes = MonthBytes()
        var cycleHistories: [Int: Set<Data>] = [:]
        for (cycle, record) in month {
            bytes.records += 1
            let whole = try CanonicalJSON.encode(record)
            let split = try #require(record.storageForm())
            let splitRecord = try CanonicalJSON.encode(split.record)
            let history = try CanonicalJSON.encode(split.sleepHistory)
            bytes.whole += whole.count
            bytes.split += splitRecord.count
            bytes.episodes += split.sleepHistory.episodes.count
            // The record without its episodes: the history's bytes moved out, a digest and a count came in.
            #expect(abs(splitRecord.count + history.count - whole.count) < 300)
            // The recorder stores a history once per cycle (no copy while the cycle holds the same bytes).
            if cycleHistories[cycle, default: []].insert(history).inserted {
                bytes.histories += history.count
                bytes.historyCount += 1
            }
            bytes.parts["C1 entries", default: 0] += try CanonicalJSON.encode(record.shadowForecasts).count
            bytes.parts["F0-fixed with its parameters", default: 0] += try CanonicalJSON.encode(record.referenceForecast).count
            bytes.parts["production parameters", default: 0] += try CanonicalJSON.encode(record.parameters).count
            bytes.parts["inputs without episodes", default: 0] += try CanonicalJSON.encode(split.record.sharedSleepInputs).count
            #expect(try Self.storedAndRead(record) == (try Self.roundTrip(record)))
        }
        return bytes
    }

    @Test("Realistic 30 days at 20 records a day: storing the sleep histories once takes about 40 % off each record, bit for bit")
    func bytesPerRecord() throws {
        for grain in TimeGrain.allCases {
            let bytes = try Self.measure(try Self.realisticMonth(grain))
            func rounded(_ value: Double, _ digits: Int = 0) -> String { String(format: "%.\(digits)f", value) }
            let before = bytes.mean(bytes.whole)
            let after = bytes.together
            let parts = bytes.parts.sorted { $0.key < $1.key }.map { "\($0.key) \(rounded(bytes.mean($0.value)))" }
            print(
                "[bytes] \(grain.rawValue): records \(bytes.records), mean episodes \(rounded(Double(bytes.episodes) / Double(bytes.records), 1)), "
                    + "histories \(bytes.historyCount) (\(rounded(Double(bytes.historyCount) / 30, 2)) a day); whole \(rounded(before)) B, "
                    + "split record \(rounded(bytes.mean(bytes.split))) B + histories \(rounded(bytes.mean(bytes.histories))) B = \(rounded(after)) B "
                    + "(\(rounded(after / before * 100))%); a year at 20 a day: \(rounded(before * 20 * 365 / 1_000_000, 1)) MB → "
                    + "\(rounded(after * 20 * 365 / 1_000_000, 1)) MB; split record parts: " + parts.joined(separator: ", ")
            )
            #expect(bytes.records > 500)
            #expect(before > 4_400, "premise: the embedded form is the 4.4–6 KB the LP6 groundwork measured")
            #expect(after < before * 0.65, "\(grain)")
            #expect(bytes.historyCount < 3 * 30, "about one or two histories a day, not one per record")
        }
    }
}
