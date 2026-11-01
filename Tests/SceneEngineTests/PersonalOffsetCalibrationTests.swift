import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// LP6 candidate C1 (docs/plans/2026-10-22-lp6-calibration-trial-protocol.md sections 3 and 6): the weekly cutoff, the answers that
/// train, the matching rule, the δ grid and objective with its tie rule, and the shadow entries.
@Suite("PersonalOffsetCalibration: C1 matching, estimation and shadow entries")
struct PersonalOffsetCalibrationTests {

    typealias Calibration = PersonalOffsetCalibration
    typealias Trial = SceneConstants.Forecast.PersonalOffset

    static func at(day: Int, hour: Double) -> Date { GoldenDay.at(day: day, hour: hour) }

    /// An answer at `hour` plus `seconds` (whole seconds keep the 5-minute boundary exact).
    static func answer(
        _ id: String, day: Int, hour: Double, plus seconds: TimeInterval = 0, energy: Int, availableAfter delay: TimeInterval = 0
    ) -> Calibration.Response {
        let time = at(day: day, hour: hour).addingTimeInterval(seconds)
        return Calibration.Response(id: id, observedAt: time, availableAt: time.addingTimeInterval(delay), energy: energy)
    }

    /// A record issued at `issuedAt` from GoldenDay-shaped inputs for `day` (issued with `IssuedForecast.issue`, so it carries the
    /// LP6 fields).
    static func record(day: Int, hour: Double, lastNightHours: Double = 8, parameters: ForecastParameters = .initial) throws -> IssuedForecast {
        try #require(IssuedForecastReproducibilityTests.issue(
            at: at(day: day, hour: hour), inputs: IssuedForecastReproducibilityTests.inputs(day: day, lastNightHours: lastNightHours),
            parameters: parameters
        ))
    }

    // MARK: - Schedule

    @Test("The weekly cutoff is the latest Monday 00:00 local, as Calendar.deterministic gives it, for every offset")
    func weekCutoffMatchesCalendar() throws {
        // GoldenDay day 0 is Sunday 2026-03-01 (+08:00): the cutoff is Monday 2026-02-23 00:00 local; day 1 is the next Monday.
        #expect(Calibration.weekCutoff(at: Self.at(day: 0, hour: 10), timezoneOffset: GoldenDay.offset) == Self.at(day: -6, hour: 0))
        #expect(Calibration.weekCutoff(at: Self.at(day: 1, hour: 0), timezoneOffset: GoldenDay.offset) == Self.at(day: 1, hour: 0))
        #expect(Calibration.weekCutoff(at: Self.at(day: 1, hour: 0) - 0.001, timezoneOffset: GoldenDay.offset) == Self.at(day: -6, hour: 0))
        for offsetHours in [-12.0, -8, -3.5, 0, 5.75, 8, 14] {
            let offset = offsetHours * 3_600
            var calendar = Calendar.deterministic(offset: offset)
            calendar.firstWeekday = 2
            for step in 0..<60 {
                let date = Date(timeIntervalSince1970: 1_772_000_000 + Double(step) * 37_013.25)
                let expected = try #require(calendar.dateInterval(of: .weekOfYear, for: date)?.start)
                #expect(Calibration.weekCutoff(at: date, timezoneOffset: offset) == expected, "offset \(offsetHours) h, step \(step)")
            }
        }
        // Before 1970-01-05 (a Monday) the arithmetic still floors.
        #expect(Calibration.weekCutoff(at: Date(timeIntervalSince1970: 86_400), timezoneOffset: 0) == Date(timeIntervalSince1970: -3 * 86_400))
    }

    /// 2026-10-18 00:00 UTC, a Sunday.
    static let sunday18October = Date(timeIntervalSince1970: 1_792_281_600)

    static func october(day: Int, hourUTC: Double) -> Date {
        sunday18October.addingTimeInterval(Double(day - 18) * 86_400 + hourUTC * 3_600)
    }

    @Test("In the device's zone a week with a daylight-saving change has one cutoff; a fixed-offset zone gives the fixed-offset cutoff")
    func weekCutoffInTheZone() throws {
        let berlin = try #require(TimeZone(identifier: "Europe/Berlin"))
        // Berlin leaves summer time on Sunday 25 October 2026 at 01:00 UTC. Monday 19 October 00:00 CEST is 18 October 22:00 UTC.
        let monday = Self.october(day: 18, hourUTC: 22)
        let saturday = Self.october(day: 24, hourUTC: 10)    // 12:00 CEST, +2 h
        let sunday = Self.october(day: 25, hourUTC: 11)      // 12:00 CET, +1 h
        #expect(Calibration.weekCutoff(at: saturday, timeZone: berlin) == monday)
        #expect(Calibration.weekCutoff(at: sunday, timeZone: berlin) == monday)
        #expect(Calibration.weekCutoff(at: sunday, timezoneOffset: 3_600) == monday.addingTimeInterval(3_600), "1.0.0: a second cutoff")
        #expect(Calibration.weekCutoff(at: sunday, timezoneOffset: 3_600, timeZone: berlin) == monday)
        #expect(Calibration.weekCutoff(at: Self.october(day: 25, hourUTC: 23.5), timeZone: berlin) == Self.october(day: 25, hourUTC: 23))
        #expect(Calibration.weekCutoff(at: Self.october(day: 25, hourUTC: 22.5), timeZone: berlin) == monday, "Sunday 23:30 CET")
        // Into summer time (Sunday 29 March 2026, 01:00 UTC): Monday 23 March 00:00 CET is 22 March 23:00 UTC.
        let march = Date(timeIntervalSince1970: 1_774_699_200)   // 2026-03-28 12:00 UTC, Saturday
        #expect(Calibration.weekCutoff(at: march.addingTimeInterval(86_400), timeZone: berlin) == march.addingTimeInterval(-6 * 86_400 + 11 * 3_600))
        #expect(Calibration.weekCutoff(at: march.addingTimeInterval(86_400), timezoneOffset: 7_200) == march.addingTimeInterval(-6 * 86_400 + 10 * 3_600))
        // New York leaves daylight time on Sunday 1 November 2026: Monday 26 October 00:00 EDT is 04:00 UTC.
        let newYork = try #require(TimeZone(identifier: "America/New_York"))
        #expect(Calibration.weekCutoff(at: Self.october(day: 32, hourUTC: 17), timeZone: newYork) == Self.october(day: 26, hourUTC: 4))

        // A zone whose offset at the issue is not the record's falls back to the record's offset.
        #expect(Calibration.weekCutoff(at: sunday, timezoneOffset: 7_200, timeZone: berlin) == Calibration.weekCutoff(at: sunday, timezoneOffset: 7_200))
        #expect(Calibration.weekCutoff(at: sunday, timezoneOffset: 3_600, timeZone: nil) == monday.addingTimeInterval(3_600))
        // A fixed-offset zone is the fixed-offset arithmetic.
        for offsetHours in [-12.0, -8, -3.5, 0, 5.75, 8, 14] {
            let offset = offsetHours * 3_600
            let zone = try #require(TimeZone(secondsFromGMT: Int(offset)))
            for step in 0..<60 {
                let date = Date(timeIntervalSince1970: 1_772_000_000 + Double(step) * 37_013.25)
                #expect(Calibration.weekCutoff(at: date, timeZone: zone) == Calibration.weekCutoff(at: date, timezoneOffset: offset))
            }
        }
    }

    @Test("Offline, a record's week cutoff is the one its entries store when it is that week's Monday 00:00 within a daylight-saving shift")
    func estimationCutoffReadsTheStoredOne() throws {
        let record = try Self.record(day: 0, hour: 14, lastNightHours: 6)
        let inputs = try #require(record.forecastInputs)
        let reference = try #require(record.referenceForecast)
        let fixed = Calibration.weekCutoff(at: record.issuedAt, timezoneOffset: inputs.timezoneOffset)
        #expect(Calibration.estimationCutoff(of: record) == fixed, "no entries: under the issue-time offset")
        func stored(_ cutoff: Date) -> IssuedForecast {
            record.withShadowForecasts(Calibration.fallbackShadowForecasts(reference: reference, cutoff: cutoff, reason: .trainingDataUnavailable))
        }
        #expect(Calibration.estimationCutoff(of: stored(fixed.addingTimeInterval(-3_600))) == fixed.addingTimeInterval(-3_600))
        #expect(Calibration.estimationCutoff(of: stored(fixed.addingTimeInterval(3_600))) == fixed.addingTimeInterval(3_600))
        #expect(Calibration.estimationCutoff(of: stored(fixed.addingTimeInterval(-86_400))) == fixed, "another day is not this week's")
        #expect(Calibration.estimationCutoff(of: stored(record.issuedAt.addingTimeInterval(60))) == fixed, "after the issue")
        #expect(Calibration.estimationCutoff(of: IssuedForecastReproducibilityTests.legacy(record)) == nil)
        // The same rule on plain values (the LP6 analysis reads its stored cutoffs with it).
        for cutoff in [fixed.addingTimeInterval(-3_600), fixed.addingTimeInterval(-86_400), record.issuedAt.addingTimeInterval(60)] {
            #expect(
                Calibration.estimationCutoff(stored: cutoff, issuedAt: record.issuedAt, timezoneOffset: inputs.timezoneOffset)
                    == Calibration.estimationCutoff(of: stored(cutoff))
            )
        }
        #expect(Calibration.estimationCutoff(stored: nil, issuedAt: record.issuedAt, timezoneOffset: inputs.timezoneOffset) == fixed)
    }

    // MARK: - Training answers

    @Test("Training answers: available before the cutoff, energy 1…5, one per id, corrections within 5 minutes dropped (a chain keeps its last)")
    func trainingResponses() {
        let cutoff = Self.at(day: 1, hour: 0)
        let responses: [Calibration.Response] = [
            Self.answer("feel.a", day: 0, hour: 9, energy: 2),
            // Corrected 5 minutes later exactly (inclusive), and that one 4 minutes later again: only the last of the chain stays.
            Self.answer("feel.b", day: 0, hour: 10, energy: 1),
            Self.answer("feel.c", day: 0, hour: 10, plus: 300, energy: 2),
            Self.answer("feel.d", day: 0, hour: 10, plus: 540, energy: 3),
            // 5 minutes and one second later: not a correction.
            Self.answer("feel.e", day: 0, hour: 12, energy: 4),
            Self.answer("feel.f", day: 0, hour: 12, plus: 301, energy: 5),
            // Out of range or not available before the cutoff.
            Self.answer("feel.g", day: 0, hour: 13, energy: 0),
            Self.answer("feel.h", day: 0, hour: 14, energy: 6),
            Self.answer("feel.i", day: 0, hour: 23.9, energy: 3, availableAfter: 3_600),
            Self.answer("feel.j", day: 1, hour: 0, energy: 3),
            // The same id twice: the later answer time wins.
            Self.answer("feel.k", day: 0, hour: 16, energy: 5),
            Self.answer("feel.k", day: 0, hour: 15, energy: 1),
        ]
        let kept = Calibration.trainingResponses(responses, before: cutoff)
        #expect(kept.map(\.id) == ["feel.a", "feel.d", "feel.e", "feel.f", "feel.k"])
        #expect(kept.last?.energy == 5)
        #expect(Calibration.trainingResponses(responses.reversed(), before: cutoff) == kept, "order does not matter")
        // An answer corrected only after the cutoff still trains this week.
        let lateCorrection = [Self.answer("feel.x", day: 0, hour: 23, plus: 3_480, energy: 2), Self.answer("feel.y", day: 1, hour: 0, plus: 60, energy: 4)]
        #expect(Calibration.trainingResponses(lateCorrection, before: cutoff).map(\.id) == ["feel.x"])
        #expect(Calibration.trainingResponses(lateCorrection, before: Self.at(day: 2, hour: 0)).map(\.id) == ["feel.y"])
    }

    // MARK: - Matching

    @Test("Matching: issued 45 to 75 minutes before the answer (inclusive), the latest unmatched one, each used once, horizon 60 minutes")
    func matching() throws {
        let nine = try Self.record(day: 0, hour: 9)
        let nineFifteen = try Self.record(day: 0, hour: 9.25)
        let nineThirty = try Self.record(day: 0, hour: 9.5)
        // 10:15 answer: window [09:00, 09:30] → the latest, 09:30. A second answer at 10:20: window [09:05, 09:35]; 09:30 is taken,
        // so 09:15. A third at 10:21: 09:00 is outside [09:06, 09:36] and the rest are taken → unmatched.
        let answers = [
            Self.answer("feel.a", day: 0, hour: 10.25, energy: 2),
            Self.answer("feel.b", day: 0, hour: 10, plus: 1_200, energy: 3),
            Self.answer("feel.c", day: 0, hour: 10, plus: 1_560, energy: 4),
        ]
        let pairs = Calibration.matchedPairs(responses: answers, records: [nine, nineFifteen, nineThirty])
        #expect(pairs.map(\.response.id) == ["feel.a", "feel.b"])
        #expect(pairs.map(\.record) == [nineThirty, nineFifteen])
        #expect(Calibration.matchedPairs(responses: answers.reversed(), records: [nineThirty, nine, nineFifteen]) == pairs, "order does not matter")

        // Both ends of the window are included.
        let atEarliest = Self.answer("feel.e", day: 0, hour: 10.25, energy: 2)
        #expect(Calibration.candidateWindow(for: atEarliest) == Self.at(day: 0, hour: 9)...Self.at(day: 0, hour: 9.5))
        #expect(Calibration.matchedPairs(responses: [Self.answer("feel.l", day: 0, hour: 9.75, energy: 2)], records: [nine]).count == 1)
        #expect(Calibration.matchedPairs(responses: [Self.answer("feel.u", day: 0, hour: 10.25, energy: 2)], records: [nine]).count == 1)
        let justOutside = Self.answer("feel.o", day: 0, hour: 10.25, plus: 0.001, energy: 2)
        #expect(Calibration.matchedPairs(responses: [justOutside], records: [nine]).isEmpty)

        // A record with another horizon is never a candidate.
        let otherHorizon = IssuedForecast(
            issuedAt: nine.issuedAt, issueSlot: nine.issueSlot, targetTime: nine.issuedAt.addingTimeInterval(7_200), horizon: 7_200,
            responseWindow: 900, outcome: .explicitEnergyResponse, predictedWeather: .clear, predictedBand: .high, shownWeather: .clear,
            resistanceAtIssue: 0.2, resistanceAtTarget: 0.2, sceneVersion: SceneEngine.version, parameters: .initial, inputs: nine.inputs
        )
        #expect(Calibration.matchedPairs(responses: [Self.answer("feel.h", day: 0, hour: 10, energy: 2)], records: [otherHorizon]).isEmpty)
    }

    // MARK: - Grid and objective

    @Test("The δ grid: k = −4…6 gives −0.08…+0.12 as decimal literals and θ on the calibrator's θ grid; k = 0 is the reference itself")
    func grid() {
        #expect(Trial.deltaSteps.map { Calibration.delta(steps: $0) } == [-0.08, -0.06, -0.04, -0.02, 0, 0.02, 0.04, 0.06, 0.08, 0.1, 0.12])
        let thetas = Trial.deltaSteps.map { Calibration.parameters(.initial, steps: $0).theta }
        #expect(thetas == ForecastCalibrator.gridPoints(SceneConstants.Forecast.Calibration.thetaGrid))
        #expect(Calibration.parameters(.initial, steps: 0) == .initial)
        var expected = ForecastParameters.initial
        expected.theta = 0.27
        #expect(Calibration.parameters(.initial, steps: -3) == expected, "only θ moves")
        #expect(Trial.candidates.map(\.id) == ["C1-λ0.25", "C1-λ0.5", "C1-λ1", "C1-λ2", "C1-λ4"])
        #expect(Trial.candidates.map(\.lambda) == [0.25, 0.5, 1, 2, 4])
    }

    @Test("Objective Σ|error| + λk²: ties to the smallest |k|, then the smaller k; no data gives k = 0")
    func bestSteps() {
        let none = [Int](repeating: 0, count: 11)
        for lambda in Trial.candidates.map(\.lambda) {
            #expect(Calibration.bestSteps(errors: none, lambda: lambda) == 0)
        }
        // Errors by k = −4…6. k = −2 saves 4 errors against k = 0; λ = 1 costs 4 there: a tie, so k = 0 stays.
        var errors = [10, 10, 6, 10, 10, 10, 10, 10, 10, 10, 10]
        #expect(Calibration.bestSteps(errors: errors, lambda: 1) == 0)
        #expect(Calibration.bestSteps(errors: errors, lambda: 0.5) == -2)
        // −1 and +1 tie on loss: the smaller k wins.
        errors = [10, 10, 10, 8, 10, 8, 10, 10, 10, 10, 10]
        #expect(Calibration.bestSteps(errors: errors, lambda: 1) == -1)
        // −2 and +2 tie on loss at 6 + 4λ, and both beat ±1: the smaller k wins.
        errors = [10, 10, 6, 10, 10, 10, 6, 10, 10, 10, 10]
        #expect(Calibration.bestSteps(errors: errors, lambda: 0.25) == -2)
        // The edge of the grid is reachable.
        errors = [0, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30]
        #expect(Calibration.bestSteps(errors: errors, lambda: 0.25) == -4)
        errors = [30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 0]
        #expect(Calibration.bestSteps(errors: errors, lambda: 0.25) == 6)
    }

    @Test("Estimation on answers lower than F0-fixed: δ goes negative, |δ| shrinks as λ grows, pairs without stored inputs are counted")
    func estimation() throws {
        var records: [IssuedForecast] = []
        var answers: [Calibration.Response] = []
        for day in -13 ... -7 {
            for (index, hour) in [9.0, 12, 15, 18].enumerated() {
                records.append(try Self.record(day: day, hour: hour, lastNightHours: [8, 6.5, 7][index % 3]))
                answers.append(Self.answer("feel.\(day).\(index)", day: day, hour: hour + 1, energy: 1 + (index % 2)))
            }
        }
        // A pre-LP6 record (no stored inputs) matched to an answer.
        let old = try Self.record(day: -8, hour: 20.5)
        let stripped = IssuedForecast(
            issuedAt: old.issuedAt, issueSlot: old.issueSlot, targetTime: old.targetTime, horizon: old.horizon,
            responseWindow: old.responseWindow, outcome: old.outcome, predictedWeather: old.predictedWeather,
            predictedBand: old.predictedBand, shownWeather: old.shownWeather, resistanceAtIssue: old.resistanceAtIssue,
            resistanceAtTarget: old.resistanceAtTarget, sceneVersion: old.sceneVersion, parameters: old.parameters, inputs: old.inputs
        )
        records.append(stripped)
        answers.append(Self.answer("feel.old", day: -8, hour: 21.5, energy: 1))

        let cutoff = Self.at(day: -6, hour: 0)
        let estimates = Calibration.estimates(records: records, responses: answers, cutoff: cutoff, reference: .initial)
        #expect(estimates.map(\.candidateID) == Trial.candidates.map(\.id))
        #expect(estimates.allSatisfy { $0.trainingCount == 28 && $0.pairsWithoutInputs == 1 && $0.cutoff == cutoff })
        let steps = estimates.map(\.deltaSteps)
        #expect(steps[0] < 0, "low answers pull θ down (more cloud and rain): \(steps)")
        #expect(steps.allSatisfy { $0 <= 0 })
        for index in steps.indices.dropFirst() {
            #expect(abs(steps[index]) <= abs(steps[index - 1]), "a larger λ never moves further: \(steps)")
        }
        // The answers of the following week are not available before this cutoff and change nothing.
        let later = answers + [Self.answer("feel.late", day: -5, hour: 10, energy: 5)]
        #expect(Calibration.estimates(records: records, responses: later, cutoff: cutoff, reference: .initial) == estimates)
        // No answers before the cutoff: every δ is 0 (F0-fixed).
        let empty = Calibration.estimates(records: records, responses: answers, cutoff: Self.at(day: -13, hour: 0), reference: .initial)
        #expect(empty.allSatisfy { $0.deltaSteps == 0 && $0.trainingCount == 0 })
    }

    // MARK: - Shadow entries

    @Test("Shadow entries: one per λ in order; k = 0 is F0-fixed bit for bit; others are the band under θ₀ + δ")
    func shadowEntries() throws {
        let record = try Self.record(day: 0, hour: 14, lastNightHours: 6)
        let inputs = try #require(record.forecastInputs)
        let reference = try #require(record.referenceForecast)
        let cutoff = Calibration.weekCutoff(at: record.issuedAt, timezoneOffset: inputs.timezoneOffset)
        let steps = [-4, -2, 0, 0, 6]
        let estimates = zip(Trial.candidates, steps).map { candidate, k in
            Calibration.Estimate(candidateID: candidate.id, lambda: candidate.lambda, deltaSteps: k, cutoff: cutoff, trainingCount: 9, pairsWithoutInputs: 2)
        }
        let entries = try #require(Calibration.shadowForecasts(
            inputs: inputs, targetTime: record.targetTime, reference: reference.parameters, estimates: estimates
        ))
        #expect(entries.map(\.candidateID) == Trial.candidates.map(\.id))
        #expect(entries.allSatisfy { $0.version == Trial.candidateVersion })
        for (entry, k) in zip(entries, steps) {
            let details = try #require(entry.auxiliary.personalOffset)
            let weather = try #require(IssuedForecast.weather(
                at: record.targetTime, inputs: inputs, parameters: Calibration.parameters(.initial, steps: k)
            ))
            #expect(entry.weather == weather)
            #expect(entry.band == ForecastRatingBand(weather: weather))
            #expect(details.deltaSteps == k)
            #expect(details.delta == Calibration.delta(steps: k))
            #expect(details.theta == Calibration.parameters(.initial, steps: k).theta)
            #expect(details.estimationCutoff == cutoff)
            #expect(details.trainingCount == 9 && details.pairsWithoutInputs == 2 && details.fallback == nil)
            if k == 0 {
                #expect(entry.weather == reference.weather && entry.band == reference.band)
            }
        }
        #expect(entries[0].band.rawValue <= reference.band.rawValue, "a lower θ never raises the band")
        #expect(entries[4].band.rawValue >= reference.band.rawValue, "a higher θ never lowers the band")

        let fallback = Calibration.fallbackShadowForecasts(reference: reference, cutoff: cutoff, reason: .trainingDataUnavailable)
        #expect(fallback.map(\.candidateID) == Trial.candidates.map(\.id))
        #expect(fallback.allSatisfy { $0.band == reference.band && $0.weather == reference.weather })
        #expect(fallback.allSatisfy { $0.auxiliary.personalOffset?.fallback == .trainingDataUnavailable })
        #expect(fallback.allSatisfy { $0.auxiliary.personalOffset?.deltaSteps == 0 && $0.auxiliary.personalOffset?.theta == 0.33 })
    }

    @Test("Shadow entry encoding: [candidateID, version, band, auxiliary] with the C1 values; stable raw values")
    func entryEncoding() throws {
        let details = IssuedForecast.ShadowForecast.PersonalOffset(
            lambda: 0.25, deltaSteps: -3, delta: -0.06, theta: 0.27, estimationCutoff: Date(timeIntervalSince1970: 1_772_380_800),
            trainingCount: 12, pairsWithoutInputs: 1, fallback: nil
        )
        let entry = IssuedForecast.ShadowForecast(
            candidateID: "C1-λ0.25", version: "1.0.0", weather: .rain, band: .low, auxiliary: .init(personalOffset: details)
        )
        let data = try CanonicalJSON.encode(entry)
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(Set(object.keys) == ["candidateID", "version", "weather", "band", "auxiliary"])
        #expect(object["candidateID"] as? String == "C1-λ0.25")
        #expect(object["band"] as? Int == 0)
        #expect(object["weather"] as? String == "rain")
        let auxiliary = try #require(object["auxiliary"] as? [String: Any])
        let c1 = try #require(auxiliary["personalOffset"] as? [String: Any])
        #expect(Set(c1.keys) == [
            "lambda", "deltaSteps", "delta", "theta", "estimationCutoff", "trainingCount", "pairsWithoutInputs",
        ], "a nil fallback is not encoded")
        #expect(try CanonicalJSON.decode(IssuedForecast.ShadowForecast.self, from: data) == entry)
        #expect(IssuedForecast.ShadowForecast.Fallback.allCases.map(\.rawValue) == ["trainingDataUnavailable"])
        // A family added later is ignored by this build; the C1 member still decodes.
        let future = #"{"auxiliary":{"personalOffset":null,"residual":{"beta":1}},"band":2,"candidateID":"F3","version":"1","weather":"clear"}"#
        let decoded = try CanonicalJSON.decode(IssuedForecast.ShadowForecast.self, from: Data(future.utf8))
        #expect(decoded.auxiliary.personalOffset == nil && decoded.band == .high)
    }
}
