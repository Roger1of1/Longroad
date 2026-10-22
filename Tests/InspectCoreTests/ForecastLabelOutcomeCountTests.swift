import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import InspectCore

/// lr-inspect reads forecast labels by outcome (research handoff LP2): new payloads by their declared outcome, pre-3.7.0 payloads
/// recovered from the event kind and the retained check-ins, never counted as energy by guessing.
@Suite("lr-inspect: forecast labels by outcome (LP2)")
struct ForecastLabelOutcomeCountTests {

    static let at = Date(timeIntervalSince1970: 1_774_000_000)
    static let inputs = ForecastInputs(
        episodes: [SleepEpisode(start: at.addingTimeInterval(-11 * 3_600), end: at.addingTimeInterval(-3 * 3_600))],
        wakeTime: at.addingTimeInterval(-3 * 3_600), habitualWakeSecondsOfDay: 7 * 3_600,
        lastWorkoutEnd: nil, timezoneOffset: 0, usesSteadyStateStart: false
    )

    static func payload(_ outcome: ForecastLabelOutcome, rating: Int, at time: Date = at, legacy: Bool = false) throws -> Data {
        let label = ForecastLabel(outcome: outcome, referenceTime: time, rating: rating, inputs: inputs)
        let text = String(decoding: try CanonicalJSON.encode(label), as: UTF8.self)
        guard legacy else { return Data(text.utf8) }
        return Data(text.replacingOccurrences(of: #""outcome":"\#(outcome.rawValue)","#, with: "").utf8)
    }

    @Test("Declared outcomes are counted as declared; legacy payloads are recovered or marked unknown")
    func countsByOutcome() throws {
        let later = Self.at.addingTimeInterval(3_600)
        let checkIns = [ForecastLabelRecovery.CheckInAnswers(recordedAt: Self.at, feel: 2, energy: 4)]
        let counts = InspectStoreLoader.forecastLabelOutcomeCounts(
            sessionPayloads: [
                try Self.payload(.sessionRating, rating: 4),
                try Self.payload(.sessionRating, rating: 3, legacy: true),
                Data("{}".utf8),
            ],
            checkInPayloads: [
                try Self.payload(.energy, rating: 4),
                try Self.payload(.feeling, rating: 2),
                try Self.payload(.energy, rating: 4, legacy: true),
                try Self.payload(.energy, rating: 5, at: later, legacy: true),
            ],
            checkIns: checkIns
        )
        #expect(counts == [.sessionRating: 2, .energy: 2, .feeling: 1, .legacyUnknown: 1])
        #expect(ForecastSection.outcomeLine(counts)
            == "Labels by outcome (only energy calibrates and is scored): energy 2, feeling 1, sessionRating 2, legacyUnknown 1.")
        #expect(ForecastSection.outcomeLine([:]).hasSuffix("energy 0, feeling 0, sessionRating 0, legacyUnknown 0."))
    }
}
