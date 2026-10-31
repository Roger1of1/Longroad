import Foundation
import Insights
import Testing
import VitalsCore
@testable import InspectCore

/// Section 6f (31 October 2026, LP4 Step C evidence): the spirit shadow evaluation as lr-inspect prints it. The counts themselves are
/// tested in InsightsTests (`SpiritShadowEvaluationTests`).
@Suite("Section 6f: would the body-predicted spirit have been right?")
struct SpiritShadowLinesTests {

    /// UTC midnight of a Monday (2026-06-22).
    private static let monday = Date(timeIntervalSince1970: 1_782_086_400)

    private static func at(_ hour: Double) -> Date { monday.addingTimeInterval(hour * 3_600) }

    private static func checkIn(
        _ hour: Double, energy: Int, worn: CheckInExposure.Spirit, shadow: CheckInExposure.ShadowSpirit?
    ) -> FeelCheckIn {
        let exposure = CheckInExposure(
            shownAt: at(hour) - 30, sky: .cloudy, spirit: worn, snapshotGeneratedAt: at(hour) - 600, sceneVersion: "3.9.0",
            shadowSpirit: shadow
        )
        return FeelCheckIn(
            id: "feel.\(Int(at(hour).timeIntervalSince1970))", recordedAt: at(hour), timezoneOffset: 0, slot: .morning, feel: 3,
            energy: energy, entry: .app, feelQuestion: InsightsConstants.CheckIn.feelQuestion,
            energyQuestion: InsightsConstants.CheckIn.energyQuestion, exposure: exposure
        )
    }

    private static func predicted(_ band: CheckInExposure.Spirit) -> CheckInExposure.ShadowSpirit {
        CheckInExposure.ShadowSpirit(source: .predicted, band: band, noReport: .notReported, bodyPrediction: band, rulesVersion: 1)
    }

    private static func dataset(_ checkIns: [FeelCheckIn]) -> InspectDataset {
        InspectDataset(
            cycles: [], sleeps: [], recoveries: [:], appleDailies: [], settlements: [], degradedEvents: [], undecodableDegradedEvents: 0,
            eventCount: 0, rawCounts: [:], storedSnapshot: nil, source: .inMemory, feelCheckIns: checkIns
        )
    }

    @Test("Counts, the group table with the comparator, readability and the confusion tables")
    func lines() {
        let checkIns = [
            Self.checkIn(9, energy: 5, worn: .steady, shadow: Self.predicted(.high)),
            Self.checkIn(11, energy: 2, worn: .high, shadow: Self.predicted(.low)),
            Self.checkIn(13, energy: 3, worn: .high, shadow: Self.predicted(.high)),
            Self.checkIn(15, energy: 4, worn: .low, shadow: CheckInExposure.ShadowSpirit(
                source: .reported, band: .low, value: 2, observedAt: Self.at(11), bodyPrediction: .high, rulesVersion: 1
            )),
            Self.checkIn(17, energy: 1, worn: .steady, shadow: nil),
        ]
        let text = SpiritShadowLines.lines(Self.dataset(checkIns)).joined(separator: "\n")
        #expect(text.contains("### 6f. Spirit: would the body-predicted spirit have been right? (LP4 Step C evidence)"))
        #expect(text.contains("Rules lp4-spirit-shadow 1.0.0, fixed before any answer was read"))
        #expect(text.contains("Energy answers: 5 (0 more to another question, not read); paired 4. Not paired: not recorded 1"))
        #expect(text.contains("look-ahead guard 0 (0 expected)") && text.contains("Policy rules version 1."))
        // Predicted: high/high exact, low/low exact, high shown for 3 (−1). Morning tier: steady/high (+1), high/low (−2), high/steady (−1).
        #expect(text.contains("| Predicted from the body (no valid answer) | 3 | 2 (67%) | 0.33 | -0.33 | 0 (0%) | 1.33 | -0.67 |"))
        // Reported: low shown for 4 (+2); body high (exact); worn low (+2).
        #expect(text.contains("| Reported (an earlier answer still valid) | 1 | 0 (0%) | 2.00 | +2.00 | 0 (0%) | 2.00 | +2.00 |"))
        #expect(text.contains("| Unknown (no answer, no prediction: draws Steady) | 0 | — | — | — | — | — | — |"))
        #expect(text.contains("| Body prediction, whatever the source | 4 | 3 (75%) | 0.25 | -0.25 |"))
        #expect(text.contains("Too few to read (fewer than 20 pairs): Reported (an earlier answer still valid); Predicted from the body"))
        #expect(text.contains("#### Predicted from the body (no valid answer): band shown (rows) by band answered (columns)"))
        #expect(text.contains("| Step C: high | 1 | 1 | 0 | 0 |") && text.contains("| Morning tier: steady | 1 | 0 | 0 | 0 |"))
        #expect(!text.contains("#### Unknown"), "no table for a group without pairs")
        #expect(text.contains("| Body prediction: high | 2 | 1 | 0 | 0 |"), "the last group scores the body's prediction")
        #expect(text.contains("| Spirit shown at the opening | Pairs | Shadow: exact | Mean error | Bias | Morning tier: exact |"))

        let empty = SpiritShadowLines.lines(Self.dataset([])).joined(separator: "\n")
        #expect(empty.hasSuffix("No explicit energy answers in the store yet."))
        let unrecorded = SpiritShadowLines.lines(Self.dataset([Self.checkIn(9, energy: 3, worn: .steady, shadow: nil)]))
        #expect(unrecorded.last?.hasPrefix("Energy answers: 1 (0 more to another question, not read); paired 0.") == true)
    }
}
