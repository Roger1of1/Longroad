import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Insights

/// RD-1 in the issued-readiness record: the band shadow's sustained-position probabilities pushed through the rules the report
/// applies (the acute rule, then the display rules), the reasons a vector is withheld, the collapse to the tier shown, and the
/// record's additive field (absent → the record's bytes as before).
@Suite("RD-1 tier probabilities: the report's rules on the band shadow, withheld cases, the record's optional field")
struct TierProbabilitiesTests {

    typealias F = ReportFixtures
    typealias U = SWCBandUncertainty

    static let statistics = U.Statistics(
        dayIndex: 90, bandDay: 90, weekNights: 7, baselineNights: 26, sharedNights: 6, weekMean: 4.1, baselineMean: 4.0,
        baselineSD: 0.12, halfWidthFloor: 0.06, sdMultiplier: 0.5, phi: 0.42, adjacentPairs: 24, differenceVariance: 0.24,
        weekEffectiveNights: 3.1, baselineEffectiveNights: 11.2, sdDegreesOfFreedom: 17.5, sdScale: 0.123
    )

    static func shadow(
        // Dyadic probabilities: every sum below is exact.
        sustained: U.PositionProbabilities = U.PositionProbabilities(below: 0.25, within: 0.5, above: 0.25),
        engineSustained: BandPosition = .within, cycle: String = "c1", statistics: U.Statistics = statistics
    ) -> U.Shadow {
        U.Shadow(
            cycleID: CycleID(cycle), statistics: statistics, previous: .initial, settings: .production,
            daily: U.PositionProbabilities(below: 0.25, within: 0.6, above: 0.15), sustained: sustained, band: engineSustained,
            sustainedBand: engineSustained
        )
    }

    static func make(
        _ shadow: U.Shadow, output: DailyEngineOutput, confidence: ConfidenceLevel? = .high, offSignal: OffSignalGrade = .none,
        shown: StatusTier
    ) -> TierProbabilities {
        TierProbabilities.make(band: shadow, output: output, confidence: confidence, offSignal: offSignal, shown: shown)
    }

    @Test("Plain night: below → Care, within → Steady, above → Go, nothing on Recover")
    func plainMapping() throws {
        let result = Self.make(Self.shadow(), output: F.output(band: .within, sustainedBand: .within), shown: .steady)
        let tiers = try #require(result.tiers)
        #expect(result.withheld == nil && result.method == U.method)
        #expect(tiers == TierProbabilities.Vector(recover: 0, care: 0.25, steady: 0.5, go: 0.25))
        #expect(tiers.ordered == [0, 0.25, 0.5, 0.25], "StatusTier order, lowest first")
    }

    @Test("Acute yellow or confirmed red: every position is Recover, so the vector is all Recover")
    func acuteNightIsAllRecover() throws {
        for output in [F.output(band: .within, sustainedBand: .within, yellow: true), F.output(band: .within, sustainedBand: .within, red: true)] {
            let tiers = try #require(Self.make(Self.shadow(), output: output, shown: .recover).tiers)
            #expect(tiers == TierProbabilities.Vector(recover: 1, care: 0, steady: 0, go: 0))
        }
    }

    @Test("Display rules: low confidence pulls Care and Go to Steady; 'possible' caps at Steady; 'likely' is Recover")
    func displayRules() throws {
        let output = F.output(band: .above, sustainedBand: .above)
        let above = Self.shadow(engineSustained: .above)
        let low = try #require(Self.make(above, output: output, confidence: .low, shown: .steady).tiers)
        #expect(low == TierProbabilities.Vector(recover: 0, care: 0, steady: 1, go: 0))
        let possible = try #require(Self.make(above, output: output, offSignal: .possible, shown: .steady).tiers)
        #expect(possible == TierProbabilities.Vector(recover: 0, care: 0.25, steady: 0.75, go: 0))
        let likely = try #require(Self.make(above, output: output, offSignal: .likely, shown: .recover).tiers)
        #expect(likely == TierProbabilities.Vector(recover: 1, care: 0, steady: 0, go: 0))
    }

    @Test("Withheld: another cycle's or day's shadow, a TRAVEL night, and a shown tier the rules do not give")
    func withheld() {
        let output = F.output(band: .within, sustainedBand: .within)
        #expect(Self.make(Self.shadow(cycle: "c2"), output: output, shown: .steady).withheld == .otherEngineOutput)
        let otherDay = U.Statistics(
            dayIndex: 91, bandDay: 91, weekNights: 7, baselineNights: 26, sharedNights: 6, weekMean: 4.1, baselineMean: 4.0,
            baselineSD: 0.12, halfWidthFloor: 0.06, sdMultiplier: 0.5, phi: 0.42, adjacentPairs: 24, differenceVariance: 0.24,
            weekEffectiveNights: 3.1, baselineEffectiveNights: 11.2, sdDegreesOfFreedom: 17.5, sdScale: 0.123
        )
        #expect(Self.make(Self.shadow(statistics: otherDay), output: output, shown: .steady).withheld == .otherEngineOutput)
        let travel = F.output(band: .within, sustainedBand: .within, labels: [.travel])
        #expect(Self.make(Self.shadow(), output: travel, shown: .steady).withheld == .noTier)
        let differs = Self.make(Self.shadow(), output: output, shown: .go)
        #expect(differs.withheld == .shownTierDiffers && differs.tiers == nil)
        #expect(TierProbabilities.Withheld.allCases.map(\.rawValue) == ["otherEngineOutput", "noTier", "shownTierDiffers"])
    }

    @Test("Collapse: a near-certain band shadow gives all the mass to the tier shown, for each position and display rule")
    func collapsesToTheTierShown() throws {
        for position in [BandPosition.below, .within, .above] {
            for (confidence, offSignal) in [(ConfidenceLevel.high, OffSignalGrade.none), (.low, .none), (.high, .possible)] {
                let report = DailyReportBuilder.build(F.inputs(
                    output: F.output(band: position, sustainedBand: position), hrvNights: confidence == .low ? 15 : 60,
                    offSignal: offSignal == .possible ? Self.possibleOffSignal : .none
                ))
                let shown = try #require(report.displayTier)
                let certain = try #require(U.PositionProbabilities.certain(position))
                let result = Self.make(
                    Self.shadow(sustained: certain, engineSustained: position), output: F.output(band: position, sustainedBand: position),
                    confidence: report.confidence, offSignal: report.offSignal.grade, shown: shown
                )
                let tiers = try #require(result.tiers, "\(position), \(confidence), \(offSignal)")
                #expect(tiers.probability(of: shown) == 1, "\(position), \(confidence), \(offSignal): \(tiers)")
            }
        }
    }

    static let possibleOffSignal = OffSignalSummary(
        grade: .possible, channelsOutOfRange: [.restingHeartRateUp], consecutiveNights: 1, everydayReasons: [],
        showsGenericReasons: true, userMarkedUnwell: false, alignedWithAlert: false
    )

    // MARK: - In the issued-readiness record

    static func drawnReport() -> DailyReport {
        DailyReportBuilder.build(F.inputs(output: F.output(band: .within, sustainedBand: .within)))
            .explained(by: ReadinessInputs(hrvBand: 3.94...4.06, measured: [], logged: [], previousDisplayTiers: [.steady]))
    }

    static let issuedAt = F.settledAt.addingTimeInterval(90)

    @Test("The record carries the vector of the same engine run; without engine facts it carries none")
    func recordCarriesTheVector() throws {
        let report = Self.drawnReport()
        let output = F.output(band: .within, sustainedBand: .within)
        let record = try #require(IssuedReadiness.issue(
            report: report, issuedAt: Self.issuedAt, trigger: "settlement", engine: (output, F.settledAt), nightHRV: .rmssd,
            band: Self.shadow()
        ))
        let probabilities = try #require(record.tierProbabilities)
        #expect(probabilities == TierProbabilities.make(
            band: Self.shadow(), output: output, confidence: report.confidence, offSignal: report.offSignal.grade, shown: .steady
        ))
        #expect(probabilities.tiers?.steady == 0.5)
        let noEngine = try #require(IssuedReadiness.issue(
            report: report, issuedAt: Self.issuedAt, trigger: "settlement", engine: nil, nightHRV: .rmssd, band: Self.shadow()
        ))
        #expect(noEngine.tierProbabilities == nil)
        let elsewhere = try #require(IssuedReadiness.issue(
            report: report, issuedAt: Self.issuedAt, trigger: "settlement", engine: (F.output(band: .within, id: "c9"), F.settledAt),
            nightHRV: .rmssd, band: Self.shadow()
        ))
        #expect(elsewhere.engine == nil && elsewhere.tierProbabilities == nil, "another cycle's output: no facts, no vector")
    }

    @Test("Additive field: absent, the record encodes without its key (older bytes kept); present, it round-trips canonically")
    func additiveEncoding() throws {
        let report = Self.drawnReport()
        let output = F.output(band: .within, sustainedBand: .within)
        let without = try #require(IssuedReadiness.issue(
            report: report, issuedAt: Self.issuedAt, trigger: "settlement", engine: (output, F.settledAt), nightHRV: .rmssd
        ))
        let withoutBytes = try CanonicalJSON.encode(without)
        #expect(!String(decoding: withoutBytes, as: UTF8.self).contains("tierProbabilities"))
        let payload = Data(IssuedReadinessTests.versionOnePayload.utf8)
        let old = try CanonicalJSON.decode(IssuedReadiness.self, from: payload)
        let reencoded = try CanonicalJSON.encode(old)
        #expect(old.tierProbabilities == nil && reencoded == payload)

        let with = try #require(IssuedReadiness.issue(
            report: report, issuedAt: Self.issuedAt, trigger: "settlement", engine: (output, F.settledAt), nightHRV: .rmssd,
            band: Self.shadow()
        ))
        let bytes = try CanonicalJSON.encode(with)
        #expect(try CanonicalJSON.decode(IssuedReadiness.self, from: bytes) == with)
        #expect(try CanonicalJSON.encode(CanonicalJSON.decode(IssuedReadiness.self, from: bytes)) == bytes)
        #expect(String(decoding: bytes, as: UTF8.self).contains("\"tierProbabilities\":{\"band\":{"))
        #expect(with.recordVersion == 1, "an optional field added: the record version stays")
    }
}
