import Foundation
import SceneEngine
import Testing
@testable import InspectCore

/// lr-inspect section 6c reads the latest energy-only scorecard (research handoff LP2), the rule the app's `latestScorecard` uses:
/// cards scored before SceneEngine 3.7.0 on mixed targets never feed the comparison table or the two warnings, and the history
/// table lists every card with its SceneEngine version.
@Suite("lr-inspect 6c: the latest card is energy-only; pre-3.7.0 cards are listed with their version (LP2)")
struct ForecastScorecardSectionTests {

    static func card(
        _ version: String, day: Double, versusAlwaysCloudy: ForecastBaselineComparison = .better,
        versusPersistence: ForecastBaselineComparison = .better
    ) -> ForecastScorecard {
        ForecastScorecard(
            evaluatedAt: Date(timeIntervalSince1970: 1_774_000_000 + day * 86_400), sceneVersion: version, labels: 40,
            forecast: ForecastHitRate(hits: 26, total: 40), alwaysCloudy: ForecastHitRate(hits: 12, total: 40),
            persistence: ForecastHitRate(hits: 14, total: 40),
            versusAlwaysCloudy: versusAlwaysCloudy, versusPersistence: versusPersistence, parameters: .initial
        )
    }

    static func text(_ cards: [ForecastScorecard]) -> String {
        let dataset = InspectDataset(
            cycles: [], sleeps: [], recoveries: [:], appleDailies: [], settlements: [], degradedEvents: [],
            undecodableDegradedEvents: 0, eventCount: 0, rawCounts: [:], storedSnapshot: nil, source: .inMemory,
            forecastScorecards: cards
        )
        return ForecastSection.scorecardLines(dataset: dataset, offset: 0).joined(separator: "\n")
    }

    @Test("Only a pre-3.7.0 card: no latest card and no warning, even when it lost to both baselines; it is listed with its version")
    func onlyPreLP2Card() {
        let text = Self.text([Self.card("3.6.0", day: 0, versusAlwaysCloudy: .notBetter, versusPersistence: .notBetter)])
        #expect(text.contains("No scorecard yet"))
        #expect(!text.contains("⚠") && !text.contains("最新一张"))
        #expect(text.contains("1 card(s) scored before SceneEngine 3.7.0"))
        #expect(text.contains("| 评分截止 | SceneEngine | n |"))
        #expect(text.contains("3.6.0 (pre-LP2, not shown in the app)"))
    }

    @Test("A later pre-3.7.0 card does not replace the latest energy-only card")
    func latestIsEnergyOnly() {
        let text = Self.text([
            Self.card("3.7.0", day: 0),
            Self.card("3.6.0", day: 28, versusAlwaysCloudy: .notBetter, versusPersistence: .notBetter),
        ])
        #expect(text.contains("SceneEngine 3.7.0 重算"))
        #expect(!text.contains("SceneEngine 3.6.0 重算"))
        #expect(!text.contains("⚠"))
        #expect(text.contains("3.6.0 (pre-LP2, not shown in the app)"))
        #expect(!text.contains("3.7.0 (pre-LP2"))
    }

    @Test("An energy-only card that loses to both baselines raises both warnings; a single card needs no history table")
    func warningsForEnergyOnlyCard() {
        let text = Self.text([Self.card("3.7.0", day: 0, versusAlwaysCloudy: .notBetter, versusPersistence: .notBetter)])
        #expect(text.contains("校准清单第 73 条") && text.contains("实机第 32 项"))
        #expect(!text.contains("| 评分截止 |") && !text.contains("pre-LP2"))
    }
}
