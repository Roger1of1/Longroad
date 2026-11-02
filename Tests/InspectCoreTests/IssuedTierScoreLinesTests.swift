import Foundation
import Insights
import ModelEngine
import Testing
import VitalsCore
@testable import InspectCore

/// Section 12, RD-1: the issued records' tier probabilities counted and scored against tomorrow's issued tier (EV-4 T1), with "not
/// enough data yet" below the declared minimum.
@Suite("Inspect report section 12: RD-1 tier probabilities against tomorrow's tier")
struct IssuedTierScoreLinesTests {

    static let origin = Date(timeIntervalSince1970: 1_790_000_000)

    static let shadow = SWCBandUncertainty.Shadow(
        cycleID: CycleID("c"),
        statistics: SWCBandUncertainty.Statistics(
            dayIndex: 60, bandDay: 60, weekNights: 7, baselineNights: 26, sharedNights: 6, weekMean: 4.1, baselineMean: 4.0,
            baselineSD: 0.12, halfWidthFloor: 0.06, sdMultiplier: 0.5, phi: 0.4, adjacentPairs: 24, differenceVariance: 0.24,
            weekEffectiveNights: 3, baselineEffectiveNights: 11, sdDegreesOfFreedom: 18, sdScale: 0.123
        ),
        previous: .initial, settings: .production,
        daily: SWCBandUncertainty.PositionProbabilities(below: 0.25, within: 0.5, above: 0.25),
        sustained: SWCBandUncertainty.PositionProbabilities(below: 0.25, within: 0.5, above: 0.25), band: .within,
        sustainedBand: .within
    )

    /// A record for local day `day` (October 2026 onwards) showing `tier`, with `probabilities` (or a withheld one, or none).
    static func record(
        day: Int, tier: StatusTier, probabilities: TierProbabilities.Vector?, withheld: TierProbabilities.Withheld? = nil,
        bandPosition: Double? = 0.2
    ) -> IssuedReadiness {
        let localDay = LocalDay(dayNumber: LocalDay(year: 2026, month: 10, day: 1).dayNumber + day)
        let tierProbabilities: TierProbabilities? = probabilities.map {
            TierProbabilities(method: SWCBandUncertainty.method, tiers: $0, withheld: nil, band: shadow)
        } ?? withheld.map { TierProbabilities(method: SWCBandUncertainty.method, tiers: nil, withheld: $0, band: shadow) }
        return IssuedReadiness(
            cycleID: CycleID("c\(day)"), day: localDay, wakeDay: nil,
            issuedAt: origin.addingTimeInterval(Double(day) * 86_400), issueTrigger: "settlement", nightSource: .appleWatch,
            nightHRV: .rmssd, reportGeneratedAt: origin.addingTimeInterval(Double(day) * 86_400 - 60), settlementKind: .final,
            versions: EngineVersions(model: "m", age: "a", scene: "s", action: "", insights: Insights.version), displayTier: tier,
            sustainedTier: tier, rawTier: tier, displayAdjustment: nil, bandUnavailable: nil, confidence: .high, haze: .clear,
            revision: nil, rolling7Mean: 4.1, band: 3.94...4.06, bandPosition: bandPosition,
            baseline: BaselineDepth(validHRVNights: 40, bandEstablished: true),
            coverage: NightCoverage(
                sleepDetected: true, recoveryScored: true, inBedHours: 8, asleepHours: 7, hrvQuality: .good, channelsPresent: [.hrv],
                watchWearHours: nil, watchWearAdequate: false
            ),
            dataNotes: [], offSignal: .none, engine: nil, tierProbabilities: tierProbabilities
        )
    }

    static func dataset(_ records: [IssuedReadiness]) -> InspectDataset {
        InspectDataset(
            cycles: [], sleeps: [], recoveries: [:], appleDailies: [], settlements: [], degradedEvents: [], undecodableDegradedEvents: 0,
            eventCount: 0, rawCounts: [:], storedSnapshot: nil, source: .inMemory, issuedReadiness: records,
            issuedReadinessEventCount: records.count
        )
    }

    static let steadyVector = TierProbabilities.Vector(recover: 0, care: 0.25, steady: 0.5, go: 0.25)

    @Test("Counts by kind and 'not enough data yet' below 28 scored cases")
    func notEnoughData() {
        let records = [
            Self.record(day: 0, tier: .steady, probabilities: Self.steadyVector),
            Self.record(day: 1, tier: .steady, probabilities: nil, withheld: .shownTierDiffers),
            Self.record(day: 2, tier: .care, probabilities: nil, bandPosition: nil),
        ]
        let lines = IssuedTierScoreLines.lines(Self.dataset(records)).joined(separator: "\n")
        #expect(lines.contains("Records 3: with a tier vector 1; withheld 1 (otherEngineOutput 0, noTier 0, shownTierDiffers 1); "
            + "without a band shadow 1 (no band position that day 1, otherwise 0"))
        #expect(lines.contains("Mean probability on the tier shown 0.500; the tier shown is the most probable in 1 of 1."))
        #expect(lines.contains("forecasts 1; without a next-day record 0;"))
        #expect(lines.contains("Not enough data yet: 0 scored cases, 28 needed before any score."))
        #expect(!lines.contains("| RD-1 vector |"))
    }

    @Test("Enough days: the mean RPS table, the skill scores with Weigel's correction, the cumulative events' CORP")
    func scores() {
        let tiers: [StatusTier] = (0..<70).map { [.steady, .steady, .care, .steady, .go][($0 / 3) % 5] }
        let records = tiers.enumerated().map { day, tier in Self.record(day: day, tier: tier, probabilities: Self.steadyVector) }
        let lines = IssuedTierScoreLines.lines(Self.dataset(records)).joined(separator: "\n")
        #expect(lines.contains("forecasts 70; without a next-day record 1; fewer than 14 issues in the 28 days before 14; scored 55."))
        #expect(lines.contains("| RD-1 vector | "))
        #expect(lines.contains("| Same as yesterday | ") && lines.contains("| Personal climatology | "))
        #expect(lines.contains("Same as yesterday against climatology (RPSS_D, Weigel et al. 2007, M = 1)"))
        #expect(lines.contains("| tier ≤ recover | ") && lines.contains("| tier ≤ steady | "))
        #expect(lines.contains(ForecastScoringVersion.text))
    }

    @Test("No records: one line of counts")
    func empty() {
        let lines = IssuedTierScoreLines.lines(Self.dataset([]))
        #expect(lines.count == 3 && lines.last?.hasPrefix("Records 0: ") == true)
    }
}

/// The harness version the lines name (kept here so the test does not import ForecastScoring itself).
enum ForecastScoringVersion {
    static let text = "forecast-scoring 1.1.0"
}
