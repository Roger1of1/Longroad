import AgeEngine
import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// DQ-1 in shadow (research report of 1 November 2026, lane b; `AppleNightQualityShadow`): each rule and its thresholds, the
/// evaluation's agreement with the assembler, the summary lr-inspect section 14 prints, the rows of the counterfactual replay and
/// the tier comparison, and that nothing production computes moves with the shadow's inputs present.
///
/// Times are hours from 1970-01-01 00:00 UTC; night k starts at 23:00 + 24k and lasts 8 hours.
@Suite("DQ-1: Apple night quality in shadow")
struct AppleNightQualityShadowTests {

    typealias Shadow = AppleNightQualityShadow
    typealias Channel = AppleNightQualityShadow.Channel
    typealias Coverage = AppleNightQuality.HeartRateCoverage
    typealias Asleep = AppleNightQuality.AsleepRMSSD

    private static func h(_ hours: Double) -> Date { Date(timeIntervalSince1970: hours * 3600) }

    /// A night with the given quality inputs; no quality record when neither is given (a night stored before HK-4).
    static func night(
        _ k: Int, sleepRHR: Double? = 52, rmssd: Double? = 48, rmssdSamples: Int = 20, sdnn: Double? = 60, sdnnSamples: Int = 4,
        product: String? = "Watch7,1", synced: Bool = true, fetchedAt: Double? = nil, coverage: Coverage? = nil,
        asleep: Asleep? = nil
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
            sleepRHR: sleepRHR, heartBucketCount: 90,
            hrvRMSSD: rmssd, rmssdSampleCount: rmssd == nil ? 0 : rmssdSamples,
            hrvSDNN: sdnn, sdnnSampleCount: sdnn == nil ? 0 : sdnnSamples,
            respiratoryRate: 14.5, wristTemperatureCelsius: 34.2, spo2Percentage: 96, watchProductType: product,
            isSyncedAfterWake: synced, fetchedAt: h(fetchedAt ?? (start + 9)), quality: quality
        )
    }

    static func coverage(_ whole: Double, _ first: Double, _ second: Double) -> Coverage {
        Coverage(whole: whole, firstHalf: first, secondHalf: second)
    }

    static func judged(_ production: Double?, _ shadow: Double?, times multiplier: Double = 1) -> Channel {
        Channel(production: production, shadow: shadow, varianceMultiplier: multiplier, isJudged: true)
    }

    static func unjudged(_ production: Double?) -> Channel {
        Channel(production: production, shadow: production, varianceMultiplier: 1, isJudged: false)
    }

    // MARK: - The rules

    @Test("Rule 1: under 50% coverage or a half without heart rate drops the sleeping RHR; under 80% doubles its variance; 80% and more keeps it; no coverage or no RHR is not judged")
    func coverageGate() {
        func rule(_ coverage: Coverage?, production: Double? = 52) -> Channel {
            Shadow.sleepRHR(Self.night(0, coverage: coverage), production: production)
        }
        #expect(rule(Self.coverage(0.375, 0.75, 0)) == Self.judged(52, nil), "the Watch died at 03:00")
        #expect(rule(Self.coverage(0.75, 0, 1)) == Self.judged(52, nil), "nothing in the first half")
        #expect(rule(Self.coverage(0.49, 0.5, 0.48)) == Self.judged(52, nil))
        #expect(rule(Self.coverage(0.5, 0.5, 0.5)) == Self.judged(52, 52, times:2), "50% passes the gate")
        #expect(rule(Self.coverage(0.79, 0.8, 0.78)) == Self.judged(52, 52, times:2))
        #expect(rule(Self.coverage(0.8, 0.8, 0.8)) == Self.judged(52, 52), "80% is full coverage")
        #expect(rule(Self.coverage(1, 1, 1)) == Self.judged(52, 52))
        #expect(rule(nil) == Self.unjudged(52), "stored before HK-4")
        #expect(rule(Self.coverage(0, 0, 0), production: nil) == Self.unjudged(nil), "production feeds no RHR")
        #expect(Shadow.failsCoverageGate(Self.coverage(0.6, 1, 0.01)) == false)
        #expect(Shadow.failsCoverageGate(Self.coverage(0.6, 1, 0)))

        let dropped = Self.judged(52, nil)
        #expect(dropped.isDropped && dropped.isChanged && !dropped.isReplaced && !dropped.isWeighted)
        let weighted = Self.judged(52, 52, times:2)
        #expect(weighted.isWeighted && weighted.isChanged && !weighted.isDropped && !weighted.isReplaced)
        #expect(!Self.judged(52, 52).isChanged && !Self.unjudged(52).isChanged)
    }

    @Test("Rules 2 and 3 weight a night by V·(1 + c/n) under 12 samples, c = 1; none from 12 samples on")
    func sampleCountWeighting() {
        #expect(Shadow.sampleCountVarianceConstant == 1 && Shadow.wellSampledNight == 12)
        #expect(Shadow.sampleCountVarianceMultiplier(1) == 2)
        #expect(Shadow.sampleCountVarianceMultiplier(2) == 1.5)
        #expect(Shadow.sampleCountVarianceMultiplier(4) == 1.25)
        #expect(Shadow.sampleCountVarianceMultiplier(11) == 1 + 1.0 / 11)
        #expect(Shadow.sampleCountVarianceMultiplier(12) == 1)
        #expect(Shadow.sampleCountVarianceMultiplier(88) == 1)
        #expect(Shadow.sampleCountVarianceMultiplier(0) == 2, "a count under 1 is taken as 1")
    }

    @Test("Rule 2: an SDNN night with one sample feeds no SDNN (production's floor is one); the others are weighted by their count; nights without production SDNN are not judged")
    func sdnnSampleCount() {
        #expect(EngineParameters.SWC.sdnnMinimumSamples == 1 && Shadow.minimumSDNNSamples == 2)
        func rule(_ count: Int, production: Double? = 60) -> Channel {
            Shadow.sdnn(Self.night(0, rmssd: nil, sdnnSamples: count), production: production)
        }
        #expect(rule(1) == Self.judged(60, nil))
        #expect(rule(2) == Self.judged(60, 60, times:1.5))
        #expect(rule(4) == Self.judged(60, 60, times:1.25))
        #expect(rule(12) == Self.judged(60, 60))
        #expect(rule(1, production: nil) == Self.unjudged(nil), "a Watch that writes RMSSD, or a night not scored")
    }

    @Test("Rule 3: RMSSD over asleep stages replaces production's whole-night median, weights a night under 12 such samples, drops one with none; a night read before DQ-1 is not judged")
    func asleepRMSSD() {
        func rule(_ asleep: Asleep?, production: Double? = 48) -> Channel {
            Shadow.rmssd(Self.night(0, asleep: asleep), production: production)
        }
        #expect(rule(Asleep(median: 45, sampleCount: 70)) == Self.judged(48, 45))
        #expect(rule(Asleep(median: 48, sampleCount: 70)) == Self.judged(48, 48), "the same median: unchanged")
        #expect(rule(Asleep(median: 40, sampleCount: 6)) == Self.judged(48, 40, times:(1 + 1.0 / 6)))
        #expect(rule(Asleep(median: nil, sampleCount: 0)) == Self.judged(48, nil), "every sample in an awake stage")
        #expect(rule(nil) == Self.unjudged(48), "read before DQ-1")
        #expect(rule(Asleep(median: 45, sampleCount: 70), production: nil) == Self.unjudged(nil))
        let both = Self.judged(48, 40, times:(1 + 1.0 / 6))
        #expect(both.isReplaced && both.isWeighted && both.isChanged && !both.isDropped)
    }

    @Test("The evaluation reads the assembler's own production values, in its order and with its de-duplication; RMSSD and SDNN Watches split as there")
    func evaluationFollowsTheAssembler() throws {
        let nights = [
            Self.night(2, coverage: Self.coverage(0.4, 0.8, 0)),
            Self.night(0, sleepRHR: 51, coverage: Self.coverage(1, 1, 1)),
            Self.night(1, synced: false, coverage: Self.coverage(1, 1, 1)),                           // pending: no values
            Self.night(0, sleepRHR: 53, fetchedAt: 40, coverage: Self.coverage(0.6, 0.6, 0.6)),       // the later read wins
            Self.night(3, rmssd: nil, sdnnSamples: 1, product: "Watch6,1"),                           // an SDNN-only Watch
        ]
        let evaluated = Shadow.evaluate(nights)
        #expect(evaluated.map(\.cycleID.rawValue) == ["aw-1970-01-01", "aw-1970-01-02", "aw-1970-01-03", "aw-1970-01-04"])
        let recoveries = AppleNightAssembler.assemble(nights).recoveries
        for night in evaluated {
            let recovery = try #require(recoveries[night.cycleID])
            #expect(night.sleepRHR.production == recovery.restingHeartRate)
            #expect(night.rmssd.production == recovery.hrvRMSSD)
            #expect(night.sdnn.production == recovery.hrvSDNN)
        }
        #expect(evaluated[0].sleepRHR == Self.judged(53, 53, times:2))
        #expect(evaluated[1].sleepRHR == Self.unjudged(nil))
        #expect(evaluated[2].sleepRHR == Self.judged(52, nil))
        #expect(evaluated[2].rmssd == Self.unjudged(48), "rule 1 gates the RHR only: the night keeps its HRV")
        #expect(evaluated[3].sdnn == Self.judged(60, nil))
        #expect(evaluated[0].sdnn == Self.unjudged(nil), "this Watch writes RMSSD: no SDNN in production")
        #expect(Shadow.evaluate(Array(nights.reversed())) == evaluated, "independent of input order")
    }

    // MARK: - Summary

    @Test("Summary: nights with a value, judged, dropped, replaced, weighted and changed; dropped nights against the kept median, replacements and multipliers in feature units")
    func summary() throws {
        let nights = Shadow.evaluate([
            Self.night(0, sleepRHR: 52, coverage: Self.coverage(1, 1, 1), asleep: Asleep(median: 45, sampleCount: 20)),
            Self.night(1, sleepRHR: 54, coverage: Self.coverage(0.7, 0.7, 0.7), asleep: Asleep(median: 40, sampleCount: 6)),
            Self.night(2, sleepRHR: 58, coverage: Self.coverage(0.4, 0.8, 0), asleep: Asleep(median: nil, sampleCount: 0)),
            Self.night(3, sleepRHR: 60, coverage: Self.coverage(0.9, 0, 1), asleep: Asleep(median: 48, sampleCount: 30)),
            Self.night(4, sleepRHR: 50),                                                               // before HK-4 and DQ-1
        ])
        let rhr = Shadow.RuleSummary(rule: .heartRateCoverage, nights: nights)
        #expect((rhr.withValue, rhr.judged, rhr.dropped, rhr.replaced, rhr.weighted, rhr.changed) == (5, 4, 2, 0, 1, 3))
        // Kept: 52 and 54, median 53; dropped: 58 and 60.
        #expect(rhr.droppedOffset == Shadow.Spread(count: 2, median: 6, minimum: 5, maximum: 7))
        #expect(rhr.replacement == nil)
        #expect(rhr.multiplier == Shadow.Spread(count: 1, median: 2, minimum: 2, maximum: 2))

        let rmssd = Shadow.RuleSummary(rule: .asleepRMSSD, nights: nights)
        #expect((rmssd.withValue, rmssd.judged, rmssd.dropped, rmssd.replaced, rmssd.weighted, rmssd.changed) == (5, 4, 1, 2, 1, 3))
        #expect(rmssd.droppedOffset == Shadow.Spread(count: 1, median: 0, minimum: 0, maximum: 0), "every night's production RMSSD is 48")
        let replacement = try #require(rmssd.replacement)
        #expect(replacement.count == 2 && replacement.minimum == log(40.0) - log(48.0) && replacement.maximum == log(45.0) - log(48.0))
        #expect(rmssd.multiplier == Shadow.Spread(count: 1, median: 1 + 1.0 / 6, minimum: 1 + 1.0 / 6, maximum: 1 + 1.0 / 6))

        let sdnn = Shadow.RuleSummary(rule: .sdnnSampleCount, nights: nights)
        #expect(sdnn.withValue == 0 && sdnn.changed == 0 && sdnn.droppedOffset == nil && sdnn.multiplier == nil, "an RMSSD Watch")
        #expect(Shadow.Spread([]) == nil)
    }

    // MARK: - Rows for the counterfactual replay

    @Test("Shadow rows: each rule changes only its own value on the nights it drops or replaces; noise multipliers, unscored rows and placeholders are left alone; no rule is the identity")
    func shadowRows() throws {
        let nights = [
            Self.night(0, coverage: Self.coverage(0.4, 0.8, 0), asleep: Asleep(median: 45, sampleCount: 20)),
            Self.night(1, coverage: Self.coverage(0.7, 0.7, 0.7), asleep: Asleep(median: nil, sampleCount: 0)),
            Self.night(3, synced: false, coverage: Self.coverage(0.1, 0.1, 0), asleep: Asleep(median: 30, sampleCount: 20)),
        ]
        let assembled = AppleNightAssembler.assemble(nights)
        let rows = FeatureRowBuilder.rows(
            cycles: assembled.cycles, sleeps: assembled.sleeps, recoveries: assembled.recoveries, appleDailies: [:], labels: [:]
        )
        #expect(rows.count == 4, "night 2 is a placeholder")
        let evaluated = Shadow.evaluate(nights)
        #expect(Shadow.rows(rows, nights: evaluated, rules: []) == rows)

        let gated = Shadow.rows(rows, nights: evaluated, rules: [.heartRateCoverage])
        #expect(gated.map(\.sleepRHR) == [nil, 52, nil, nil], "night 1's partial coverage only raises noise, not replayed")
        #expect(gated.map(\.lnRMSSD) == rows.map(\.lnRMSSD) && gated.map(\.isScored) == rows.map(\.isScored))
        #expect(Array(gated[1...]) == Array(rows[1...]))

        let asleep = Shadow.rows(rows, nights: evaluated, rules: [.asleepRMSSD])
        #expect(asleep.map(\.lnRMSSD) == [log(45.0), nil, nil, nil])
        #expect(asleep.map(\.sleepRHR) == rows.map(\.sleepRHR))
        #expect(asleep[3] == rows[3], "a night not scored keeps its row")

        let all = Shadow.rows(rows, nights: evaluated, rules: Set(Shadow.Rule.allCases))
        #expect(all.map(\.sleepRHR) == [nil, 52, nil, nil] && all.map(\.lnRMSSD) == [log(45.0), nil, nil, nil])

        // An SDNN-only Watch: rule 2 drops the one-sample night's ln SDNN and nothing else.
        let old = [Self.night(0, rmssd: nil, sdnnSamples: 1, product: "Watch6,1"), Self.night(1, rmssd: nil, sdnnSamples: 3, product: "Watch6,1")]
        let oldAssembled = AppleNightAssembler.assemble(old)
        let oldRows = FeatureRowBuilder.rows(
            cycles: oldAssembled.cycles, sleeps: oldAssembled.sleeps, recoveries: oldAssembled.recoveries, appleDailies: [:], labels: [:]
        )
        let sdnn = Shadow.rows(oldRows, nights: Shadow.evaluate(old), rules: [.sdnnSampleCount])
        #expect(oldRows.map(\.lnSDNN) == [log(60.0), log(60.0)])
        #expect(sdnn.map(\.lnSDNN) == [nil, log(60.0)])
        #expect(sdnn[1] == oldRows[1])
    }

    @Test("Replacing the night values keeps every other field of the row")
    func replacingKeepsEveryField() {
        let row = FeatureRow(
            cycleID: CycleID("aw-1970-01-01"), cycleStart: Self.h(23), timezoneOffset: 3_600, labels: [.travel, .late],
            lnRMSSD: 3.9, sleepRHR: 52, spo2: 96, skinTemp: 34.2, isCalibrating: true, isScored: true,
            totalSleepTime: 27_000, remTime: 5_400, slowWaveTime: 3_600, respiratoryRate: 14.5,
            sleepOnset: Self.h(23), sleepEnd: Self.h(31), strain: 410, steps: 9_000, walkingSpeed: 1.3, vo2Max: 44, standHours: 11,
            isWorkday: true, hardwareChanged: true, lnSDNN: 4.1, precedingDaytimeZeroStepHR: 61, walkingHeartRate: 98,
            heartRateRecovery: 24
        )
        #expect(Shadow.replacingNightValues(row, sleepRHR: 52, lnRMSSD: 3.9, lnSDNN: 4.1) == row)
        let replaced = Shadow.replacingNightValues(row, sleepRHR: nil, lnRMSSD: 3.8, lnSDNN: nil)
        #expect(replaced.sleepRHR == nil && replaced.lnRMSSD == 3.8 && replaced.lnSDNN == nil)
        #expect(Shadow.replacingNightValues(replaced, sleepRHR: 52, lnRMSSD: 3.9, lnSDNN: 4.1) == row)
    }

    // MARK: - Production is unchanged

    /// 70 nights with varying values; quality inputs that the shadow judges, or none.
    static func season(withShadowInputs: Bool) -> [AppleNightRecord] {
        (0..<70).map { k in
            let wave = Double(k)
            let coverage: Coverage? = switch k % 5 {
            case 0: Self.coverage(0.4, 0.8, 0)
            case 1: Self.coverage(0.65, 0.6, 0.7)
            default: Self.coverage(0.95, 1, 0.9)
            }
            let asleepMedian = 48 * exp(0.12 * cos(wave * 1.3)) * (k % 3 == 0 ? 0.92 : 1)
            return Self.night(
                k, sleepRHR: 52 + 2 * sin(wave * 0.7), rmssd: 48 * exp(0.12 * cos(wave * 1.3)),
                coverage: withShadowInputs ? coverage : nil,
                asleep: withShadowInputs ? Asleep(median: asleepMedian, sampleCount: k % 4 == 0 ? 6 : 20) : nil
            )
        }
    }

    static let profile = UserProfile(
        sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil, nightSource: .appleWatch,
        appleLoad: EngineParameters.Covariates.appleLoadProduction
    )
    static let seed: UInt64 = 20_261_102
    /// The Monte Carlo budget only sets the CUSUM thresholds; small to keep the test quick.
    static let simulations = 200

    static func rows(_ nights: [AppleNightRecord]) -> [FeatureRow] {
        let assembled = AppleNightAssembler.assemble(nights)
        return FeatureRowBuilder.rows(
            cycles: assembled.cycles, sleeps: assembled.sleeps, recoveries: assembled.recoveries, appleDailies: [:], labels: [:]
        )
    }

    static func replay(_ rows: [FeatureRow]) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations)
    }

    @Test("Production is unchanged with the shadow on: nights carrying every shadow input assemble, build rows and replay the engine bit for bit as without them, while the shadow itself sees them")
    func productionUnchanged() {
        let plain = Self.season(withShadowInputs: false)
        let annotated = Self.season(withShadowInputs: true)
        let assembledPlain = AppleNightAssembler.assemble(plain, calibrationRestarts: [Self.h(40)])
        let assembledAnnotated = AppleNightAssembler.assemble(annotated, calibrationRestarts: [Self.h(40)])
        #expect(assembledAnnotated == assembledPlain)
        let rows = Self.rows(plain)
        #expect(Self.rows(annotated) == rows)
        let shadow = Shadow.evaluate(annotated)
        // The shadow sees the inputs: rule 1 gates every fifth night, rule 3 replaces every third.
        #expect(Shadow.RuleSummary(rule: .heartRateCoverage, nights: shadow).dropped == 14)
        #expect(Shadow.RuleSummary(rule: .asleepRMSSD, nights: shadow).replaced == 24)
        #expect(Shadow.evaluate(plain).allSatisfy { !$0.sleepRHR.isChanged && !$0.rmssd.isChanged })
        // Evaluating the shadow changes neither the nights nor their assembly, and the engine replays as before.
        #expect(AppleNightAssembler.assemble(annotated, calibrationRestarts: [Self.h(40)]) == assembledPlain)
        let before = Self.replay(rows)
        let after = Self.replay(Self.rows(annotated))
        #expect(after.outputs == before.outputs)
        #expect(after.snapshot == before.snapshot)
    }

    // MARK: - Tier comparison

    @Test("Tier comparison: rules that change no row need no replay and change nothing; changed rows are counted; each differing day counts once under its pair of tiers; the replay is deterministic")
    func tierComparison() throws {
        let nights = Self.season(withShadowInputs: true)
        let rows = Self.rows(nights)
        let production = Self.replay(rows).outputs
        let evaluated = Shadow.evaluate(nights)
        #expect(production.compactMap { StatusItem.tier(output: $0, isScored: true) }.count > 20, "the band forms within 70 nights")

        var replays = 0
        let none = Shadow.tierComparison(rows: rows, production: production, nights: evaluated, rules: [.sdnnSampleCount]) { rows in
            replays += 1
            return Self.replay(rows).outputs
        }
        #expect(replays == 0 && none.changedRows == 0 && none.changedDays == 0 && none.days == 70, "an RMSSD Watch: rule 2 changes nothing")

        let gated = Shadow.tierComparison(rows: rows, production: production, nights: evaluated, rules: [.heartRateCoverage]) { rows in
            replays += 1
            return Self.replay(rows).outputs
        }
        #expect(replays == 1 && gated.changedRows == 14)
        let again = Shadow.tierComparison(rows: rows, production: production, nights: evaluated, rules: [.heartRateCoverage]) {
            Self.replay($0).outputs
        }
        #expect(again == gated, "deterministic")

        // Counting: the same outputs, five rows made unscored, so each of those days loses its tier.
        var unscored = rows
        for day in 50..<55 {
            unscored[day] = FeatureRow.missing(cycleID: rows[day].cycleID, cycleStart: rows[day].cycleStart, timezoneOffset: 0)
        }
        let counted = Shadow.TierComparison(rows: rows, production: production, shadowRows: unscored, shadow: production)
        var expected: [Shadow.TierComparison.Change: Int] = [:]
        for day in 50..<55 {
            if let tier = StatusItem.tier(output: production[day], isScored: true) {
                expected[Shadow.TierComparison.Change(production: tier, shadow: nil), default: 0] += 1
            }
        }
        #expect(!expected.isEmpty && counted.changes == expected && counted.changedRows == 5)
        #expect(counted.changedDays == expected.values.reduce(0, +))
        let order = [
            Shadow.TierComparison.Change(production: nil, shadow: .care), Shadow.TierComparison.Change(production: .recover, shadow: nil),
            Shadow.TierComparison.Change(production: .care, shadow: .steady), Shadow.TierComparison.Change(production: .go, shadow: .steady),
        ]
        #expect(Array(order.reversed()).sorted() == order && [order[2], order[0], order[3], order[1]].sorted() == order)
    }
}
