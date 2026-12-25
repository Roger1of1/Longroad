import Foundation
import Insights
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import InspectCore

/// Section 6e (LP4 Step B): the stored energy answers reach `CurrentEnergyFreshness` as the scene reads them, and the section states
/// whether the table is readable.
@Suite("Section 6e: freshness of explicit energy answers (LP4 Step B)")
struct SpiritFreshnessLinesTests {

    /// UTC midnight (1,782,000,000 s = 20,625 days), offset 0.
    private static let day = Date(timeIntervalSince1970: 1_782_000_000)

    private static func at(_ hour: Double, day index: Int = 0) -> Date {
        day.addingTimeInterval(Double(index) * 86_400 + hour * 3_600)
    }

    private static func dataset(_ responses: [EnergyResponse]) -> InspectDataset {
        InspectDataset(
            cycles: [], sleeps: [], recoveries: [:], appleDailies: [], settlements: [], degradedEvents: [],
            undecodableDegradedEvents: 0, eventCount: 0, rawCounts: [:], storedSnapshot: nil, source: .inMemory,
            energyResponses: responses
        )
    }

    @Test("Answers map to reports one to one (value, time, id, the current question version)")
    func reports() {
        let response = EnergyResponse(id: "feel.1", recordedAt: Self.at(9), timezoneOffset: 0, energy: 4)
        #expect(SpiritFreshnessLines.reports([response]) == [CurrentEnergyReport(
            value: 4, observedAt: Self.at(9), availableAt: Self.at(9), surface: "",
            questionVersion: SceneConstants.Scene.CurrentEnergy.questionVersions.lowerBound, recordID: "feel.1"
        )])
    }

    @Test("No answers: the defaults stand; a few answers: counts, the table and 'too few pairs'")
    func lines() {
        let empty = SpiritFreshnessLines.lines(Self.dataset([]), offset: 0)
        #expect(empty.first == "### 6e. Spirit: how long an energy answer stays true (LP4 Step B)")
        #expect(empty.last?.hasPrefix("No explicit energy answers") == true)

        let responses = [
            EnergyResponse(id: "feel.a", recordedAt: Self.at(9), timezoneOffset: 0, energy: 2),
            EnergyResponse(id: "feel.b", recordedAt: Self.at(10), timezoneOffset: 0, energy: 4),
            EnergyResponse(id: "feel.c", recordedAt: Self.at(12.5), timezoneOffset: 0, energy: 4),
        ]
        let text = SpiritFreshnessLines.lines(Self.dataset(responses), offset: 0).joined(separator: "\n")
        #expect(text.contains("3 answers (0 dropped as corrections) on 1 of 1 scene days"))
        #expect(text.contains("2 same-day pairs without sleep between them, 0 of them over 6 h"))
        #expect(text.contains("Too few pairs to read"))
        #expect(text.contains("| ≤ 90 min | 1 | 0% | 2.00 | 0% | 2.00 |"))
        #expect(text.contains("| 90 min – 3 h | 1 | 100% | 0.00 | 0% | 1.00 |"))
        #expect(text.contains("| 3 – 6 h | 0 | — | — | — | — |"))
    }
}
