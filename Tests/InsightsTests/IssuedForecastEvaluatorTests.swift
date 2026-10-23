import Foundation
import Testing
import VitalsCore
@testable import Insights

/// LP3: matching issued forecasts to later explicit energy responses and scoring them against baselines, as preregistered in
/// docs/plans/2026-10-22-lp3-issued-forecast-evaluation.md.
@Suite("IssuedForecastEvaluator: matching, cleaning, baselines, and scores")
struct IssuedForecastEvaluatorTests {

    /// 2026-03-01 00:00 UTC.
    private static let day0 = Date(timeIntervalSince1970: 1_772_323_200)

    private static func at(_ hour: Double, day: Int = 0) -> Date {
        day0.addingTimeInterval(Double(day) * 86_400 + (hour * 3_600).rounded())
    }

    /// hh:mm as fractional hours; `at` rounds to whole seconds, so the instant is exact.
    private static func hm(_ hour: Int, _ minute: Int) -> Double {
        Double(hour * 60 + minute) / 60
    }

    private static func prediction(
        issuedAt hour: Double, day: Int = 0, band: EnergyBand = .mid, window: TimeInterval = 900, offset: TimeInterval = 0
    ) -> IssuedPrediction {
        let issuedAt = at(hour, day: day)
        return IssuedPrediction(
            issueSlot: Int((issuedAt.timeIntervalSince1970 / 1_800).rounded(.down)), issuedAt: issuedAt,
            targetTime: issuedAt.addingTimeInterval(3_600), responseWindow: window, predicted: band, timezoneOffset: offset
        )
    }

    private static func response(_ hour: Double, day: Int = 0, energy: Int, offset: TimeInterval = 0, id: String? = nil) -> EnergyResponse {
        let time = at(hour, day: day)
        return EnergyResponse(
            id: id ?? "feel.\(Int(time.timeIntervalSince1970))", recordedAt: time, timezoneOffset: offset, energy: energy
        )
    }

    private static func evaluate(
        _ predictions: [IssuedPrediction], _ responses: [EnergyResponse], at cutoff: Date = at(23, day: 5)
    ) -> IssuedForecastEvaluation {
        IssuedForecastEvaluator.evaluate(predictions: predictions, responses: responses, at: cutoff)
    }

    // MARK: - Outcome definition

    @Test("Energy bands follow R-P7-32: 1–2 low, 3 mid, 4–5 high; out of range is not an outcome")
    func bands() {
        #expect([1, 2, 3, 4, 5].map { EnergyBand(energy: $0) } == [.low, .low, .mid, .high, .high])
        #expect(EnergyBand(energy: 0) == nil)
        #expect(EnergyBand(energy: 6) == nil)
        #expect(EnergyBand.low.absoluteError(to: .high) == 2)
        #expect(EnergyBand.high.absoluteError(to: .mid) == 1)
    }

    @Test("Only the explicit energy answer is an outcome: feeling-only check-ins give none, and the feeling never stands in")
    func explicitEnergyOnly() {
        let base = FeelCheckIn(
            id: "feel.1", recordedAt: Self.at(9), timezoneOffset: 3_600, slot: .morning, feel: 5, energy: nil, entry: .app
        )
        #expect(EnergyResponse(checkIn: base) == nil)
        let both = FeelCheckIn(
            id: "feel.2", recordedAt: Self.at(9), timezoneOffset: 3_600, slot: .morning, feel: 5, energy: 1, entry: .widget
        )
        #expect(EnergyResponse(checkIn: both) == EnergyResponse(id: "feel.2", recordedAt: Self.at(9), timezoneOffset: 3_600, energy: 1))

        let forecast = Self.prediction(issuedAt: 8)
        let evaluation = Self.evaluate([forecast], [Self.response(9, energy: 0), Self.response(9.1, energy: 6)])
        #expect(evaluation.responses == 0)
        #expect(evaluation.missing == 1)
    }

    // MARK: - Matching rule

    @Test("A response within ±15 minutes of the target (inclusive) matches; just outside does not")
    func windowBoundaries() {
        let forecast = Self.prediction(issuedAt: 10)   // target 11:00
        for minutes in [-15, -7, 0, 9, 15] {
            let time = Self.at(11).addingTimeInterval(Double(minutes) * 60)
            let evaluation = Self.evaluate([forecast], [EnergyResponse(id: "r", recordedAt: time, timezoneOffset: 0, energy: 4)])
            #expect(evaluation.matched == 1, "offset \(minutes) min")
            #expect(evaluation.matches.first?.observed == .high)
        }
        for seconds in [-901.0, 901] {
            let late = EnergyResponse(id: "r", recordedAt: Self.at(11).addingTimeInterval(seconds), timezoneOffset: 0, energy: 4)
            let evaluation = Self.evaluate([forecast], [late])
            #expect(evaluation.matched == 0)
            #expect(evaluation.missing == 1)
            #expect(evaluation.unmatchedUncovered == 1)
        }
    }

    @Test("A response must come strictly after the forecast was issued")
    func strictlyAfterIssue() {
        let wide = Self.prediction(issuedAt: 10, window: 3_600)   // window reaches back to the issue time
        #expect(Self.evaluate([wide], [Self.response(10, energy: 2)]).matched == 0)
        #expect(Self.evaluate([wide], [EnergyResponse(id: "r", recordedAt: Self.at(10).addingTimeInterval(1), timezoneOffset: 0, energy: 2)]).matched == 1)
    }

    @Test("One response counts once: the closest target takes it and the other forecast is a missing outcome")
    func responseCountsOnce() {
        let first = Self.prediction(issuedAt: Self.hm(10, 15))    // target 11:15
        let second = Self.prediction(issuedAt: Self.hm(10, 35))   // target 11:35, next slot
        #expect(first.issueSlot != second.issueSlot)
        let evaluation = Self.evaluate([first, second], [Self.response(Self.hm(11, 27), energy: 1)])
        #expect(evaluation.matched == 1)
        #expect(evaluation.missing == 1)
        #expect(evaluation.matches.map(\.issueSlot) == [second.issueSlot])
        #expect(evaluation.unmatchedDisplaced == 0)
    }

    @Test("Equal distance goes to the earlier-issued forecast")
    func equalDistanceTieBreak() {
        let first = Self.prediction(issuedAt: Self.hm(10, 15))
        let second = Self.prediction(issuedAt: Self.hm(10, 35))
        let evaluation = Self.evaluate([second, first], [Self.response(Self.hm(11, 25), energy: 3)])
        #expect(evaluation.matches.map(\.issueSlot) == [first.issueSlot])
    }

    @Test("Each forecast takes at most one response: the closer one; the other is reported as displaced")
    func forecastTakesOneResponse() {
        let forecast = Self.prediction(issuedAt: 10)
        // 15 minutes apart, so neither is a correction of the other.
        let evaluation = Self.evaluate([forecast], [Self.response(Self.hm(10, 50), energy: 1), Self.response(Self.hm(11, 5), energy: 5)])
        #expect(evaluation.matched == 1)
        #expect(evaluation.matches.first?.observed == .high)
        #expect(evaluation.responses == 2)
        #expect(evaluation.unmatchedDisplaced == 1)
        #expect(evaluation.correctedResponses == 0)
    }

    @Test("Greedy by distance: a response displaced from one forecast can still match another")
    func greedyAssignment() {
        let early = Self.prediction(issuedAt: 10)            // target 11:00
        let late = Self.prediction(issuedAt: 10.5)           // target 11:30
        let evaluation = Self.evaluate(
            [early, late], [Self.response(Self.hm(11, 14), energy: 2), Self.response(Self.hm(11, 31), energy: 4)]
        )
        // 11:31 is 1 min from 11:30 (taken first); 11:14 is 14 min from 11:00 (and 16 from 11:30, outside).
        #expect(evaluation.matched == 2)
        #expect(evaluation.matches.map(\.observed) == [.low, .high])
    }

    // MARK: - Cleaning

    @Test("A response followed by another within 15 minutes is a correction; a chain keeps only its last answer")
    func corrections() {
        let forecast = Self.prediction(issuedAt: 10)
        let evaluation = Self.evaluate(
            [forecast],
            [Self.response(Self.hm(10, 50), energy: 1), Self.response(11, energy: 2), Self.response(Self.hm(11, 10), energy: 5)]
        )
        #expect(evaluation.correctedResponses == 2)
        #expect(evaluation.responses == 1)
        #expect(evaluation.matches.first?.observed == .high)
    }

    @Test("Copies of one check-in id count once (the latest recorded)")
    func duplicateIDs() {
        let forecast = Self.prediction(issuedAt: 10)
        let copy = Self.response(11, energy: 1, id: "feel.same")
        let later = EnergyResponse(id: "feel.same", recordedAt: Self.at(11).addingTimeInterval(30), timezoneOffset: 0, energy: 5)
        let evaluation = Self.evaluate([forecast], [later, copy, copy])
        #expect(evaluation.duplicateResponses == 2)
        #expect(evaluation.responses == 1)
        #expect(evaluation.matches.first?.observed == .high)
    }

    @Test("One forecast per issue slot: the earliest issued is kept, whatever the input order or a later band")
    func slotDeduplication() {
        let first = Self.prediction(issuedAt: 10, band: .low)
        let later = IssuedPrediction(
            issueSlot: first.issueSlot, issuedAt: Self.at(10).addingTimeInterval(600),
            targetTime: Self.at(11).addingTimeInterval(600), responseWindow: 900, predicted: .high, timezoneOffset: 0
        )
        let evaluation = Self.evaluate([later, first], [Self.response(11, energy: 1)])
        #expect(evaluation.issued == 1)
        #expect(evaluation.duplicateIssues == 1)
        #expect(evaluation.matches.first?.forecast == .low)
        #expect(evaluation.forecast.exactAgreements == 1)
    }

    // MARK: - Cutoff, pending, and missing

    @Test("Open windows are pending and take no part in matching; responses inside them await; nothing after the cutoff counts")
    func cutoff() {
        let forecast = Self.prediction(issuedAt: 10)   // window 10:45–11:15
        let answer = Self.response(11, energy: 4)
        let open = Self.evaluate([forecast], [answer], at: Self.at(11.1))
        #expect(open.pending == 1)
        #expect(open.matched == 0)
        #expect(open.missing == 0)
        #expect(open.unmatchedAwaiting == 1)

        let closed = Self.evaluate([forecast], [answer], at: Self.at(11.5))
        #expect(closed.pending == 0)
        #expect(closed.matched == 1)

        // Issued at or after the cutoff, or answered at or after it: not considered.
        let early = Self.evaluate([forecast, Self.prediction(issuedAt: 12)], [answer, Self.response(12.5, energy: 1)], at: Self.at(12))
        #expect(early.issued == 1)
        #expect(early.responses == 1)
        #expect(early.matched == 1)
    }

    @Test("Missing outcomes are counted, and unmatched responses with no window are reported as uncovered")
    func missingAndUncovered() {
        let evaluation = Self.evaluate(
            [Self.prediction(issuedAt: 8), Self.prediction(issuedAt: 12), Self.prediction(issuedAt: 15)],
            [Self.response(13, energy: 3), Self.response(18, energy: 2)]
        )
        #expect(evaluation.issued == 3)
        #expect(evaluation.matched == 1)
        #expect(evaluation.missing == 2)
        #expect(evaluation.unmatchedUncovered == 1)
    }

    // MARK: - Baselines

    @Test("Baselines read only responses strictly before issue; without history they fall back to mid and are counted")
    func baselineHistoryAndFallbacks() throws {
        let forecast = Self.prediction(issuedAt: 10, band: .low)
        // The answer at exactly the issue time is not history; the matched answer is not history either.
        let evaluation = Self.evaluate([forecast], [Self.response(10, energy: 5), Self.response(11, energy: 1)])
        let match = try #require(evaluation.matches.first)
        #expect(match.persistence == .mid)
        #expect(match.personalFrequency == .mid)
        #expect(match.clockTime == .mid)
        #expect(evaluation.persistenceFallbacks == 1)
        #expect(evaluation.personalFrequencyFallbacks == 1)
        #expect(evaluation.clockTimeFallbacks == 1)
    }

    @Test("Persistence uses the latest earlier answer as known at issue, even if it is corrected after issue")
    func persistenceUsesIssueTimeKnowledge() throws {
        let forecast = Self.prediction(issuedAt: 10)
        let evaluation = Self.evaluate(
            [forecast],
            [Self.response(8, energy: 5), Self.response(Self.hm(9, 55), energy: 1), Self.response(Self.hm(10, 5), energy: 3),
             Self.response(11, energy: 3)]
        )
        let match = try #require(evaluation.matches.first)
        // At 10:00 the latest answer was 09:55 (low); the 10:05 correction came later.
        #expect(match.persistence == .low)
        #expect(evaluation.persistenceFallbacks == 0)
    }

    @Test("Personal frequency is the most frequent earlier band, ties broken mid, low, high")
    func personalFrequency() throws {
        func frequency(_ energies: [Int]) throws -> EnergyBand {
            let history = energies.enumerated().map { index, energy in Self.response(Double(index), day: -2, energy: energy) }
            let evaluation = Self.evaluate([Self.prediction(issuedAt: 10)], history + [Self.response(11, energy: 3)])
            return try #require(evaluation.matches.first).personalFrequency
        }
        #expect(try frequency([1, 2, 5]) == .low)
        #expect(try frequency([1, 5, 4]) == .high)
        #expect(try frequency([1, 5]) == .low)
        #expect(try frequency([1, 3, 5]) == .mid)
        #expect(try frequency([3, 3, 1, 1]) == .mid)
    }

    @Test("Clock time uses earlier answers in the target's local 3-hour bin, each answer in its own time zone")
    func clockTime() throws {
        // Target 11:00 UTC with an issue-time offset of +2 h → local 13:00, bin [12, 15).
        let forecast = Self.prediction(issuedAt: 10, offset: 7_200)
        let history = [
            Self.response(10.5, day: -1, energy: 1, offset: 7_200),   // local 12:30, same bin
            Self.response(13.5, day: -1, energy: 1, offset: 0),       // local 13:30 in its own zone, same bin
            Self.response(7, day: -1, energy: 5, offset: 0),          // local 07:00, other bin
            Self.response(8, day: -1, energy: 5, offset: 0),
            Self.response(9, day: -1, energy: 5, offset: 0),
        ]
        let evaluation = Self.evaluate([forecast], history + [Self.response(11, energy: 3)])
        let match = try #require(evaluation.matches.first)
        #expect(match.clockTime == .low)
        #expect(match.personalFrequency == .high)
        #expect(match.persistence == .low)

        #expect(IssuedForecastEvaluator.clockBin(Self.at(0), offset: 0) == 0)
        #expect(IssuedForecastEvaluator.clockBin(Self.at(23.99), offset: 0) == 7)
        #expect(IssuedForecastEvaluator.clockBin(Self.at(1), offset: -7_200) == 7)
    }

    // MARK: - Scores

    @Test("Scores and paired comparisons are computed on the same matched set")
    func scores() {
        // Three days: forecast low/high/mid; answers low/low/high; history makes persistence = previous day's answer.
        let predictions = [
            Self.prediction(issuedAt: 10, day: 0, band: .low),
            Self.prediction(issuedAt: 10, day: 1, band: .high),
            Self.prediction(issuedAt: 10, day: 2, band: .mid),
        ]
        let responses = [Self.response(11, day: 0, energy: 1), Self.response(11, day: 1, energy: 2), Self.response(11, day: 2, energy: 5)]
        let evaluation = Self.evaluate(predictions, responses)
        #expect(evaluation.matched == 3)
        #expect(evaluation.matchedDays == 3)
        #expect(evaluation.matches.map(\.persistence) == [.mid, .low, .low])
        // Forecast errors 0, 2, 1 → total 3, one exact.
        #expect(evaluation.forecast == OrdinalScore(count: 3, totalAbsoluteError: 3, exactAgreements: 1))
        #expect(evaluation.forecast.meanAbsoluteError == 1)
        // Persistence errors 1, 0, 2 → total 3, one exact.
        #expect(evaluation.persistence == OrdinalScore(count: 3, totalAbsoluteError: 3, exactAgreements: 1))
        #expect(evaluation.versusPersistence == PairedOrdinalComparison(forecastBetter: 2, baselineBetter: 1, ties: 0, errorDifferenceSum: 0))
        // Always mid errors 1, 1, 1.
        #expect(evaluation.alwaysMid == OrdinalScore(count: 3, totalAbsoluteError: 3, exactAgreements: 0))
        #expect(evaluation.versusAlwaysMid == PairedOrdinalComparison(forecastBetter: 1, baselineBetter: 1, ties: 1, errorDifferenceSum: 0))
        #expect(evaluation.versusAlwaysMid.meanErrorDifference == 0)
    }

    @Test("No matches: scores are empty and means are nil")
    func emptyScores() {
        let evaluation = Self.evaluate([], [])
        #expect(evaluation.forecast == OrdinalScore(count: 0, totalAbsoluteError: 0, exactAgreements: 0))
        #expect(evaluation.forecast.meanAbsoluteError == nil)
        #expect(evaluation.forecast.agreementRate == nil)
        #expect(evaluation.versusClockTime.meanErrorDifference == nil)
        #expect(evaluation.matches.isEmpty)
    }

    // MARK: - Determinism and encoding

    @Test("The result does not depend on input order and round-trips through CanonicalJSON")
    func orderIndependenceAndCoding() throws {
        var predictions: [IssuedPrediction] = []
        var responses: [EnergyResponse] = []
        for day in 0..<4 {
            for half in 0..<20 {
                let hour = 8 + Double(half) / 2
                let band = EnergyBand.allCases[(day + half) % 3]
                predictions.append(Self.prediction(issuedAt: hour, day: day, band: band))
                if (day * 7 + half) % 3 == 0 {
                    responses.append(Self.response(hour + 1 + Double((half % 5) - 2) / 12, day: day, energy: 1 + (day + half) % 5))
                }
            }
        }
        let forward = Self.evaluate(predictions, responses)
        let backward = Self.evaluate(predictions.reversed(), responses.reversed())
        #expect(forward == backward)
        #expect(forward.matched > 0)
        #expect(forward.matched + forward.missing + forward.pending == forward.issued)
        #expect(forward.matched + forward.unmatchedUncovered + forward.unmatchedDisplaced + forward.unmatchedAwaiting == forward.responses)
        #expect(Set(forward.matches.map(\.responseID)).count == forward.matched)
        let decoded = try CanonicalJSON.decode(IssuedForecastEvaluation.self, from: try CanonicalJSON.encode(forward))
        #expect(decoded == forward)
    }
}
