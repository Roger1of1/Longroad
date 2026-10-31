import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// Typed forecast labels (SceneEngine 3.7.0, research handoff LP2): each label states which question it answers, only declared
/// energy answers calibrate and score the energy forecast, and payloads written before 3.7.0 keep decoding with their meaning
/// recovered where it is certain.
@Suite("Forecast label outcomes: write path, read path, legacy payloads, energy-only learning (LP2)")
struct ForecastLabelOutcomeTests {

    static let reference = GoldenDay.at(day: 0, hour: 10.5)
    static let inputs = GoldenDay.inputs()

    // MARK: - Write path

    @Test("Check-in with both answers: one energy label with the energy value and one feeling label with the feel value")
    func checkInWithBothAnswers() {
        let labels = ForecastLabel.checkInLabels(feel: 2, energy: 4, referenceTime: Self.reference, inputs: Self.inputs)
        #expect(labels.map(\.outcome) == [.energy, .feeling])
        #expect(labels.map(\.rating) == [4, 2])
        #expect(labels.allSatisfy { $0.referenceTime == Self.reference && $0.inputs == Self.inputs })
        #expect(labels.filter(ForecastCalibrator.trainsEnergyForecast).map(\.rating) == [4])
    }

    @Test("Check-in with energy missing: only a feeling label; the feel answer is never used as energy")
    func checkInWithoutEnergy() {
        let labels = ForecastLabel.checkInLabels(feel: 2, energy: nil, referenceTime: Self.reference, inputs: Self.inputs)
        #expect(labels.map(\.outcome) == [.feeling])
        #expect(labels.map(\.rating) == [2])
        #expect(labels.filter(ForecastCalibrator.trainsEnergyForecast).isEmpty)
    }

    @Test("Session and reading-stretch ratings are session ratings, not energy")
    func sessionRatingLabel() {
        let label = ForecastLabel.sessionRating(5, referenceTime: Self.reference, inputs: Self.inputs)
        #expect(label.outcome == .sessionRating && label.rating == 5)
        #expect(!ForecastCalibrator.trainsEnergyForecast(label))
        #expect(ForecastLabelOutcome.allCases.filter { ForecastCalibrator.trainsEnergyForecast(ForecastLabel(
            outcome: $0, referenceTime: Self.reference, rating: 3, inputs: Self.inputs
        )) } == [.energy])
    }

    @Test("Check-in labels link to their check-in (31 October 2026): both carry its id; recovery keeps it; nil writes no key")
    func checkInLink() throws {
        let labels = ForecastLabel.checkInLabels(
            feel: 2, energy: 4, referenceTime: Self.reference, inputs: Self.inputs, checkInID: "feel.1772332200"
        )
        #expect(labels.map(\.checkInID) == ["feel.1772332200", "feel.1772332200"])
        for label in labels {
            let data = try CanonicalJSON.encode(label)
            #expect(String(decoding: data, as: UTF8.self).contains(#""checkInID":"feel.1772332200""#))
            #expect(try CanonicalJSON.decode(ForecastLabel.self, from: data) == label)
            #expect(label.with(outcome: .legacyUnknown).checkInID == label.checkInID)
        }
        // Without an id (session ratings, labels written before then) the key is absent and the bytes are the old ones.
        let unlinked = ForecastLabel.checkInLabels(feel: 2, energy: 4, referenceTime: Self.reference, inputs: Self.inputs)
        #expect(unlinked.allSatisfy { $0.checkInID == nil })
        let session = ForecastLabel.sessionRating(4, referenceTime: Self.reference, inputs: Self.inputs)
        for label in unlinked + [session] {
            let text = String(decoding: try CanonicalJSON.encode(label), as: UTF8.self)
            #expect(!text.contains("checkInID"))
            #expect(try CanonicalJSON.decode(ForecastLabel.self, from: Data(text.utf8)).checkInID == nil)
        }
        #expect(zip(labels, unlinked).allSatisfy { $0.outcome == $1.outcome && $0.rating == $1.rating && $0.inputs == $1.inputs })
    }

    // MARK: - Encoding

    @Test("New payloads carry the outcome and round-trip; the key is always written")
    func newPayloadsRoundTrip() throws {
        for outcome in ForecastLabelOutcome.allCases {
            let label = ForecastLabel(outcome: outcome, referenceTime: Self.reference, rating: 3, inputs: Self.inputs)
            let data = try CanonicalJSON.encode(label)
            #expect(String(decoding: data, as: UTF8.self).contains(#""outcome":"\#(outcome.rawValue)""#))
            #expect(try CanonicalJSON.decode(ForecastLabel.self, from: data) == label)
        }
        #expect(ForecastLabelOutcome.allCases.map(\.rawValue) == ["energy", "feeling", "sessionRating", "legacyUnknown", "unrecognized"])
    }

    @Test("Old payloads (no outcome key, as written by 3.6.0) still decode, as legacy unknown; unknown values are unrecognized and never recovered")
    func oldPayloadsDecode() throws {
        let label = ForecastLabel(outcome: .energy, referenceTime: Self.reference, rating: 4, inputs: Self.inputs)
        let new = String(decoding: try CanonicalJSON.encode(label), as: UTF8.self)
        let old = new.replacingOccurrences(of: #""outcome":"energy","#, with: "")
        #expect(!old.contains("outcome"), "precondition: the 3.6.0 byte shape")
        let decoded = try CanonicalJSON.decode(ForecastLabel.self, from: Data(old.utf8))
        #expect(decoded == label.with(outcome: .legacyUnknown))
        #expect(!ForecastCalibrator.trainsEnergyForecast(decoded))
        // A value this build does not know (a newer build's outcome) is not a pre-3.7.0 payload: recovery leaves it alone even when
        // its rating equals the same-instant check-in's energy answer, and it never trains or scores the forecast.
        let future = new.replacingOccurrences(of: #""outcome":"energy""#, with: #""outcome":"somethingNew""#)
        let unknown = try CanonicalJSON.decode(ForecastLabel.self, from: Data(future.utf8))
        #expect(unknown == label.with(outcome: .unrecognized))
        let sameInstant = ForecastLabelRecovery.CheckInAnswers(recordedAt: Self.reference, feel: 2, energy: 4)
        #expect(ForecastLabelRecovery.checkInLabel(unknown, checkIns: [sameInstant]) == unknown)
        #expect(ForecastLabelRecovery.sessionLabel(unknown) == unknown)
        #expect(!ForecastCalibrator.trainsEnergyForecast(unknown))
    }

    // MARK: - Read path: recovering legacy meaning

    static func legacy(rating: Int, at time: Date = reference) -> ForecastLabel {
        ForecastLabel(outcome: .legacyUnknown, referenceTime: time, rating: rating, inputs: inputs)
    }

    @Test("Legacy session-kind labels are session ratings; declared outcomes are kept")
    func recoversSessionKind() {
        #expect(ForecastLabelRecovery.sessionLabel(Self.legacy(rating: 4)).outcome == .sessionRating)
        let declared = ForecastLabel.sessionRating(2, referenceTime: Self.reference, inputs: Self.inputs)
        #expect(ForecastLabelRecovery.sessionLabel(declared) == declared)
    }

    @Test("Legacy check-in labels: recovered from the retained check-in only when certain")
    func recoversCheckInKind() {
        typealias Answers = ForecastLabelRecovery.CheckInAnswers
        let other = Answers(recordedAt: Self.reference.addingTimeInterval(3_600), feel: 4, energy: 4)
        // Both answers present: the old value was the energy answer.
        let both = Answers(recordedAt: Self.reference, feel: 2, energy: 4)
        #expect(ForecastLabelRecovery.checkInLabel(Self.legacy(rating: 4), checkIns: [other, both]).outcome == .energy)
        #expect(ForecastLabelRecovery.checkInLabel(Self.legacy(rating: 4), checkIns: [both]).rating == 4)
        // Energy missing: the old value was the feel answer — feeling, not energy.
        let feelOnly = Answers(recordedAt: Self.reference, feel: 2, energy: nil)
        #expect(ForecastLabelRecovery.checkInLabel(Self.legacy(rating: 2), checkIns: [feelOnly]).outcome == .feeling)
        // Unrecoverable: no check-in at that instant, a value matching neither rule, or disagreeing matches.
        #expect(ForecastLabelRecovery.checkInLabel(Self.legacy(rating: 4), checkIns: [other]).outcome == .legacyUnknown)
        #expect(ForecastLabelRecovery.checkInLabel(Self.legacy(rating: 4), checkIns: []).outcome == .legacyUnknown)
        #expect(ForecastLabelRecovery.checkInLabel(Self.legacy(rating: 2), checkIns: [both]).outcome == .legacyUnknown)
        #expect(ForecastLabelRecovery.checkInLabel(Self.legacy(rating: 3), checkIns: [feelOnly]).outcome == .legacyUnknown)
        let sameInstantFeel = Answers(recordedAt: Self.reference, feel: 4, energy: nil)
        #expect(ForecastLabelRecovery.checkInLabel(Self.legacy(rating: 4), checkIns: [both, sameInstantFeel]).outcome == .legacyUnknown)
        // Duplicates that agree are fine.
        #expect(ForecastLabelRecovery.checkInLabel(Self.legacy(rating: 4), checkIns: [both, both]).outcome == .energy)
        // A declared outcome is never rewritten.
        let declared = ForecastLabel(outcome: .feeling, referenceTime: Self.reference, rating: 4, inputs: Self.inputs)
        #expect(ForecastLabelRecovery.checkInLabel(declared, checkIns: [both]) == declared)
    }

    // MARK: - Energy-only learning and scoring

    static let now = GoldenDay.at(day: 28, hour: 0)

    static func energyLabels() -> [ForecastLabel] {
        var truth = ForecastParameters.initial
        truth.theta = 0.39
        truth.a12 = 0.14
        var user = SyntheticForecastUser(truth: truth, seed: 3)
        return user.labels(days: 0..<28)
    }

    /// The same instants and inputs relabelled with every non-energy outcome and an inverted rating, so they would pull the
    /// calibration the other way if they were used.
    static func distractors(_ energy: [ForecastLabel]) -> [ForecastLabel] {
        energy.flatMap { label in
            [ForecastLabelOutcome.feeling, .sessionRating, .legacyUnknown, .unrecognized].map {
                ForecastLabel(outcome: $0, referenceTime: label.referenceTime, rating: 6 - label.rating, inputs: label.inputs)
            }
        }
    }

    @Test("Calibration learns only from energy labels: other outcomes change nothing, and alone they never run it")
    func calibrationUsesEnergyOnly() throws {
        let energy = Self.energyLabels()
        try #require(energy.count >= 30)
        let reference = ForecastCalibrator.step(state: .initial, labels: energy, now: Self.now)
        let referenceRun = try #require(reference.run)
        let mixed = ForecastCalibrator.step(state: .initial, labels: Self.distractors(energy) + energy, now: Self.now)
        #expect(mixed.state == reference.state)
        #expect(mixed.run == referenceRun)
        #expect(referenceRun.labels == energy.count)
        // Session-only ratings (and feeling-only check-ins, and legacy unknowns): no usable labels, no run, state unchanged.
        let others = ForecastCalibrator.step(state: .initial, labels: Self.distractors(energy), now: Self.now)
        #expect(others.run == nil && others.state == .initial)
    }

    @Test("The scorecard scores only energy labels; with session-only ratings there is no scorecard")
    func scorecardUsesEnergyOnly() throws {
        let energy = Self.energyLabels()
        let reference = try #require(ForecastScorecard.evaluate(labels: energy, runs: [], now: Self.now))
        #expect(ForecastScorecard.evaluate(labels: Self.distractors(energy) + energy, runs: [], now: Self.now) == reference)
        #expect(ForecastScorecard.evaluate(labels: Self.distractors(energy), runs: [], now: Self.now) == nil)
    }
}
