import Foundation
import Ingestion
import ModelEngine
import Testing
import VitalsCore
@testable import InspectCore

/// Section 14, "Apple night quality in shadow (DQ-1)": the counts per rule, the differences in feature units, the nights not
/// judged, the counterfactual tiers from a second replay, and no physiological value anywhere (as in section 13).
///
/// Times are hours from 1970-01-01 00:00 UTC; night k starts at 23:00 + 24k and lasts 8 hours.
@Suite("Inspect report section 14: Apple night quality in shadow (DQ-1)")
struct AppleNightShadowSectionTests {

    typealias Coverage = AppleNightQuality.HeartRateCoverage
    typealias Asleep = AppleNightQuality.AsleepRMSSD

    private static func h(_ hours: Double) -> Date { Date(timeIntervalSince1970: hours * 3600) }

    private static func night(
        _ k: Int, sleepRHR: Double = 51.3, rmssd: Double = 47.3, coverage: Coverage? = nil, asleep: Asleep? = nil
    ) -> AppleNightRecord {
        let start = 23 + 24 * Double(k)
        let anchor = SleepSessionBuilder.anchorDay(start: h(start), offset: 0)
        let main = SleepSession(
            start: h(start), end: h(start + 8), timezoneOffset: 0, asleepTime: 7.5 * 3600,
            remTime: 5400, deepTime: 3600, awakeTime: 1800, anchorDay: anchor
        )
        let quality = coverage == nil && asleep == nil
            ? nil : AppleNightQuality(watchOSVersion: "26.1.0", heartRateCoverage: coverage, asleepRMSSD: asleep)
        return AppleNightRecord(
            cycleID: AppleNightRecord.cycleID(anchorDay: anchor), main: main, naps: [],
            sleepRHR: sleepRHR, heartBucketCount: 90, hrvRMSSD: rmssd, rmssdSampleCount: 20, hrvSDNN: 61.7, sdnnSampleCount: 3,
            respiratoryRate: 14.5, wristTemperatureCelsius: 34.2, spo2Percentage: 96, watchProductType: "Watch7,1",
            isSyncedAfterWake: true, fetchedAt: h(start + 9), quality: quality
        )
    }

    /// Five nights: full coverage, partial, two failing the gate, one stored before HK-4; their asleep-stage RMSSD replaced,
    /// replaced and thin, all awake, the same, and none.
    private static let fiveNights = [
        night(0, sleepRHR: 51.3, coverage: Coverage(whole: 1, firstHalf: 1, secondHalf: 1), asleep: Asleep(median: 44.1, sampleCount: 20)),
        night(1, sleepRHR: 53.7, coverage: Coverage(whole: 0.7, firstHalf: 0.7, secondHalf: 0.7), asleep: Asleep(median: 39.6, sampleCount: 6)),
        night(2, sleepRHR: 57.9, coverage: Coverage(whole: 0.4, firstHalf: 0.8, secondHalf: 0), asleep: Asleep(median: nil, sampleCount: 0)),
        night(3, sleepRHR: 61.1, coverage: Coverage(whole: 0.9, firstHalf: 0, secondHalf: 1), asleep: Asleep(median: 47.3, sampleCount: 30)),
        night(4, sleepRHR: 49.2),
    ]

    @Test("No Apple nights: the section says so, without a table or a replay")
    func noNights() {
        let text = AppleNightShadowSection.render(nights: [])
        #expect(text.hasPrefix(AppleNightShadowSection.title + "\n"))
        #expect(text.contains("No Apple nights in the store"))
        #expect(!text.contains("| Rule |"))
        #expect(InspectReport.sectionTitles.contains(String(AppleNightShadowSection.title.dropFirst(3))))
    }

    @Test("Counts per rule, the differences in feature units and the nights not judged; no physiological value")
    func countsAndDifferences() {
        let text = AppleNightShadowSection.render(nights: AppleNightQualityShadow.evaluate(Self.fiveNights))
        #expect(text.contains("`dq1-apple-night-shadow 1.0.0`"))
        #expect(text.contains("Apple nights 5. The rules:"))
        #expect(text.contains(
            "- Rule 1, heart-rate coverage gate: Watch heart rate over less than 50% of the main sleep, or none in one half → no "
                + "sleeping RHR; under 80% → variance ×2."
        ))
        #expect(text.contains("- Rule 2, SDNN sample count: under 2 samples → no SDNN; otherwise variance ×(1 + 1/n) under 12 samples."))
        #expect(text.contains("| 1. Coverage gate (sleeping RHR) | 5 | 4 | 2 | — | 1 | 3 (60%) |"))
        #expect(text.contains("| 2. SDNN sample count (ln SDNN) | 0 | 0 | 0 | — | 0 | 0 |"), "this Watch writes RMSSD")
        #expect(text.contains("| 3. RMSSD over asleep stages (ln RMSSD) | 5 | 4 | 1 | 2 | 1 | 3 (60%) |"))
        // Kept 51.3 and 53.7 (median 52.5); dropped 57.9 and 61.1.
        #expect(text.contains(
            "- Rule 1: dropped nights' sleeping RHR minus the kept nights' median: median +7.0 bpm, range +5.4 … +8.6 bpm (2 nights); "
                + "variance multiplier median ×2.00, range ×2.00 … ×2.00 (1 night)."
        ))
        #expect(text.contains("- Rule 2: no night changed."))
        // ln(39.6 / 47.3) = −0.178, ln(44.1 / 47.3) = −0.070.
        #expect(text.contains(
            "- Rule 3: dropped nights' ln RMSSD minus the kept nights' median: median 0.000, range 0.000 … 0.000 (1 night); "
                + "replaced nights' ln RMSSD, shadow minus production: median -0.124, range -0.178 … -0.070 (2 nights); "
                + "variance multiplier median ×1.17, range ×1.17 … ×1.17 (1 night)."
        ))
        #expect(text.contains(
            "- Not judged, so production's value is kept: nights with a sleeping RHR but no heart-rate coverage (stored before HK-4, "
                + "1 November 2026) 1; nights with an RMSSD but no asleep-stage RMSSD (read before DQ-1, 2 November 2026) 1."
        ))
        for value in ["51.3", "53.7", "57.9", "61.1", "49.2", "47.3", "44.1", "39.6", "61.7"] {
            #expect(!text.contains(value), "a physiological value in the report: \(value)")
        }
    }

    @Test("Counterfactual tiers: section 3's replay against one per rule set, skipped without a profile; a rule that changes no row replays nothing")
    func counterfactualTiers() throws {
        let nights = (0..<60).map { k -> AppleNightRecord in
            let wave = Double(k)
            let coverage = k % 5 == 0 ? Coverage(whole: 0.4, firstHalf: 0.8, secondHalf: 0) : Coverage(whole: 1, firstHalf: 1, secondHalf: 1)
            return Self.night(
                k, sleepRHR: 52 + 2 * sin(wave * 0.7), rmssd: 48 * exp(0.12 * cos(wave * 1.3)), coverage: coverage,
                asleep: Asleep(median: 48 * exp(0.12 * cos(wave * 1.3)) * (k % 3 == 0 ? 0.92 : 1), sampleCount: 20)
            )
        }
        let assembled = AppleNightAssembler.assemble(nights)
        let dataset = InspectDataset(
            cycles: assembled.cycles, sleeps: assembled.sleeps, recoveries: assembled.recoveries, appleDailies: [], settlements: [],
            degradedEvents: [], undecodableDegradedEvents: 0, eventCount: 0, rawCounts: [:], storedSnapshot: nil, source: .inMemory,
            appleNights: nights
        )
        let options = InspectOptions(sex: .male, ageYears: 35, seed: 1, calibrationSimulations: 100, includesForecastSweep: false)
        let analysis = InspectAnalysis(dataset: dataset, options: options)
        let evaluated = AppleNightQualityShadow.evaluate(nights)
        let tiers = try #require(AppleNightShadowSection.tiers(analysis, nights: evaluated))
        #expect(tiers.map { $0.rules } == AppleNightShadowSection.replayedRules)
        #expect(tiers.map { $0.comparison.changedRows } == [12, 0, 20, 28], "rule 1 every fifth night, rule 3 every third, both together")
        #expect(tiers.allSatisfy { $0.comparison.days == 60 })
        // Each comparison is the one a fresh replay of the shadow rows gives: the shared memo changes no result.
        let outputs = try #require(analysis.outputs)
        for (rules, comparison) in tiers where comparison.changedRows > 0 {
            let shadowRows = AppleNightQualityShadow.rows(analysis.rows, nights: evaluated, rules: rules)
            var memo = CalibrationMemo()
            let shadow = try #require(analysis.replay(shadowRows, memo: &memo))
            #expect(comparison == AppleNightQualityShadow.TierComparison(
                rows: analysis.rows, production: outputs, shadowRows: shadowRows, shadow: shadow
            ))
        }
        let text = AppleNightShadowSection.tierLines(tiers)
        #expect(text.hasPrefix("Counterfactual tier: the sustained tier of section 3's replay"))
        #expect(text.contains("- Rule 1 alone: 12 rows changed; "))
        #expect(text.contains("- Rule 2 alone: no row changed, no replay."))
        #expect(text.contains("- All three: 28 rows changed; "))
        #expect(AppleNightShadowSection.render(analysis).contains(text))
        // The pairs of tiers: three days made unscored lose their tier.
        var unscored = analysis.rows
        for day in 40..<43 {
            unscored[day] = FeatureRow.missing(cycleID: unscored[day].cycleID, cycleStart: unscored[day].cycleStart, timezoneOffset: 0)
        }
        let lost = AppleNightQualityShadow.TierComparison(rows: analysis.rows, production: outputs, shadowRows: unscored, shadow: outputs)
        #expect(lost.changedDays > 0)
        let lostLine = AppleNightShadowSection.tierLines([(rules: [.heartRateCoverage, .asleepRMSSD], comparison: lost)])
        #expect(lostLine.contains("- Rule 1 and 3: 3 rows changed; \(lost.changedDays) of 60 days change tier ("))
        #expect(lostLine.contains(" → no tier "))

        let unprofiled = InspectAnalysis(
            dataset: dataset, options: InspectOptions(calibrationSimulations: 100, includesForecastSweep: false)
        )
        #expect(AppleNightShadowSection.tiers(unprofiled, nights: evaluated) == nil)
        #expect(AppleNightShadowSection.render(unprofiled).contains("- Counterfactual tier: skipped (no profile or no rows, as in section 3)."))
    }

    @Test("A tier line names each change of tier with its count, a day without a tier as such")
    func tierLine() {
        typealias Change = AppleNightQualityShadow.TierComparison.Change
        let line = AppleNightShadowSection.tierLines([
            (rules: [.heartRateCoverage], comparison: .init(rows: [], production: [], shadowRows: [], shadow: [])),
        ])
        #expect(line.contains("- Rule 1 alone: no row changed, no replay."))
        #expect(AppleNightShadowSection.tierName(nil) == "no tier" && AppleNightShadowSection.tierName(.care) == "Care")
        #expect(AppleNightShadowSection.nights(1) == "1 night" && AppleNightShadowSection.nights(3) == "3 nights")
        #expect(Change(production: .steady, shadow: .care) < Change(production: .go, shadow: nil))
    }
}
