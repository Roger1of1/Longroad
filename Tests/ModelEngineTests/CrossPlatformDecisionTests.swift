import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// The decision-level cross-platform check of TS-4 (1 November 2026): every replay that a bitwise fingerprint test hashes makes
/// the same discrete decisions on macOS and Linux.
///
/// The fingerprints pin one value per platform (`PlatformFingerprint`), because Darwin's libm and glibc round some results
/// differently in the last place. Those differences are harmless only while no threshold decision flips. This suite pins the
/// decisions (`EngineDecisions`: active layers, labels and relabels, acute verdicts, yellow and red, the withheld gate, band
/// positions and so the status tier, long-term and behaviour findings, the δ reselection, degradations) with one value for both
/// platforms, so a decision that differs between macOS and Linux fails on both.
///
/// The cases are the replays of the fingerprint suites, with the same rows, profile, seed, calibration budget and settings:
/// `EngineVersionFingerprintTests` (production tuning), `AcuteTuningParityTests` (`.legacy`), `LongTermHRVTests` and
/// `LongTermTrendTuningTests` (300 days, long-term layer on), `LevelFreezeCapTests` (no freeze cap) and
/// `CovariateMarginalizationTests` (missing covariate columns, male and female). The 84-row prefixes of
/// `EngineVersionFingerprintTests` are covered by the full sequences (a replay is causal and the reselection happens on day 84).
/// `RegressionOnlyJosephTests` steps a bare DLM: it makes no decision, so only its per-platform fingerprints guard it.
///
/// The pinned lines were computed on Linux from source whose macOS fingerprints are the ones in those suites. When an engine's
/// output changes on purpose, re-pin them from the new source (they change only when a decision changes). A probe on Linux
/// (1 November 2026, `docs/progress.md`) moved every libm result by one ULP: all the fingerprints changed, none of these lines.
@Suite("Cross-platform decisions (TS-4): the fingerprint replays decide the same on macOS and Linux")
struct CrossPlatformDecisionTests {

    private static let male = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private static let female = UserProfile(sex: .female, ageYears: 31, isRegularlyTrained: true, menstrualCycleLengthDays: 28)

    private static func illnessRows() -> [FeatureRow] {
        var rows = makeSyntheticRows(days: 80, seed: 47)
        for day in 70...72 {
            rows = SyntheticRows.injectingIllnessNight(rows, at: day)
        }
        return rows.editing(70) { $0.labels = [.weekend] }
    }

    private static func mixedRows() -> [FeatureRow] {
        var rows = makeSyntheticRows(days: 120, seed: 11)
        rows = SyntheticRows.injectingDrinkingNight(rows, at: 30)
        for day in 80...81 {
            rows = SyntheticRows.injectingIllnessNight(rows, at: day)
        }
        return SyntheticRows.replacingWithMissing(rows, at: 100..<103)
    }

    private static func replay(
        _ rows: [FeatureRow], profile: UserProfile = male, seed: UInt64 = 20_260_918,
        levelFreezeCapDays: Int? = EngineParameters.CUSUM.levelFreezeCapDays,
        longTermTrend: LongTermTrendSettings = .production, tuning: AcuteTuning = .production
    ) -> EngineFingerprint.Result {
        EngineRunner.replay(
            rows: rows, profile: profile, seed: seed, calibrationSimulations: 500, levelFreezeCapDays: levelFreezeCapDays,
            longTermTrend: longTermTrend, tuning: tuning
        )
    }

    /// The fingerprint suites' replays, by name.
    static func replay(named name: String) -> EngineFingerprint.Result? {
        let long = LongTermHRVTests.fingerprintSequences()
        switch name {
        case "calm": return replay(makeSyntheticRows(days: 120, seed: 7))
        case "illness": return replay(illnessRows())
        case "mixed": return replay(mixedRows())
        case "calm.legacy": return replay(makeSyntheticRows(days: 120, seed: 7), tuning: .legacy)
        case "illness.legacy": return replay(illnessRows(), tuning: .legacy)
        case "mixed.legacy": return replay(mixedRows(), tuning: .legacy)
        case "calm300": return replay(long[0])
        case "drifting300": return replay(long[1])
        case "calm300.legacy": return replay(long[0], tuning: .legacy)
        case "drifting300.legacy": return replay(long[1], tuning: .legacy)
        case "calm300.rulingF2.legacy": return replay(long[0], longTermTrend: .rulingF2, tuning: .legacy)
        case "drifting300.rulingF2.legacy": return replay(long[1], longTermTrend: .rulingF2, tuning: .legacy)
        case "slowRise.unbounded.legacy":
            let rows = SyntheticRows.rampingRHR(makeSyntheticRows(days: 330, seed: 7), from: 214, perDay: 0.1)
            return replay(rows, seed: 20_260_924, levelFreezeCapDays: nil, tuning: .legacy)
        case "covariateGaps.legacy": return replay(SyntheticRows.covariateGaps(), tuning: .legacy)
        case "covariateGaps.female.legacy": return replay(SyntheticRows.covariateGaps(), profile: female, tuning: .legacy)
        default: return nil
        }
    }

    static let names = [
        "calm", "illness", "mixed", "calm.legacy", "illness.legacy", "mixed.legacy", "calm300", "drifting300", "calm300.legacy",
        "drifting300.legacy", "calm300.rulingF2.legacy", "drifting300.rulingF2.legacy", "slowRise.unbounded.legacy",
        "covariateGaps.legacy", "covariateGaps.female.legacy",
    ]

    @Test("The decisions of each fingerprint replay equal one pinned value on every platform", arguments: names)
    func decisionsArePlatformIndependent(name: String) throws {
        let result = try #require(Self.replay(named: name))
        let pinned = try #require(Self.pinned.first { $0.cases.contains(name) }, "no pinned decisions for \(name)")
        #expect(EngineDecisions.summary(result) == pinned.decisions, "\(name)")
    }

    @Test("Every case is pinned once, and the pinned lines have teeth: verdicts, yellow, red, the withheld gate, a band below, relabels, long-term findings and a reselection")
    func casesArePinnedAndInformative() {
        let pinnedCases = Self.pinned.flatMap(\.cases)
        #expect(pinnedCases.sorted() == Self.names.sorted())
        let lines = Self.pinned.flatMap(\.decisions)
        for prefix in ["acute.exogenousSingleNight:", "acute.illnessCandidate:", "yellow:", "red:", "gateWithheld:", "band.below:",
                       "sustained.below:", "kiviniemi:", "longTerm.", "reselection@", "degradation.regressors.marginalized:"] {
            #expect(lines.contains { $0.hasPrefix(prefix) }, "no pinned line starts with \(prefix)")
        }
        #expect(lines.contains { $0.hasPrefix("snapshot.relabels:") && !$0.hasSuffix("-") }, "no pinned relabel")
        #expect(EngineDecisions.runs([3, 4, 5, 9, 11, 12]) == "3-5,9,11-12")
        #expect(EngineDecisions.runs([]) == "")
    }

    /// Cases whose decisions are the same share one entry: on these rows the `.legacy` acute layer and `.rulingF2` decide exactly
    /// as production does, and the female profile (no anchor) as the male one on `covariateGaps`.
    struct Pinned {
        let cases: [String]
        let decisions: [String]
    }

    /// `EngineDecisions.summary` of each case (see the type comment for where they come from).
    static let pinned: [Pinned] = [
        Pinned(
            cases: ["calm", "calm.legacy"],
            decisions: [
                "layer.acuteRules: 28-119",
                "layer.acuteCUSUM: 56-119",
                "layer.behavior: 56-119",
                "layer.swcBand: 28-119",
                "band.unavailable: 0-27",
                "sustained.unavailable: 0-27",
                "kiviniemi: 32,36,38,47,51,53,62,66,68,77,81,83,92,96,98,107,111,113",
                "degradation.baseline.insufficient: 0-20",
                "degradation.regressors.missing: 0-13",
                "reselection@84 (day 84): lnRMSSD=0.97 notDecisive, respiratoryRate=0.97 notDecisive, skinTemp=0.97 notDecisive, sleepOnsetShift=0.97 notDecisive, spo2=0.97 notDecisive, standHours=0.97 notDecisive, steps=0.97 notDecisive, totalSleepTime=0.97 notDecisive",
                "snapshot.relabels: -",
                "snapshot.days: firstScored 0, lastCalibration 115, lastLongTermEval -, lastBehaviorEvalWeek 202619, hardwareChanges -",
            ]
        ),
        Pinned(
            cases: ["illness", "illness.legacy"],
            decisions: [
                "layer.acuteRules: 28-79",
                "layer.acuteCUSUM: 56-79",
                "layer.behavior: 56-79",
                "layer.swcBand: 28-79",
                "label.WEEKEND: 70",
                "acute.illnessCandidate: 71-72",
                "yellow: 71-72",
                "red: 71",
                "band.below: 70-72",
                "band.unavailable: 0-27",
                "sustained.below: 70-72",
                "sustained.unavailable: 0-27",
                "kiviniemi: 32,36,38,47,51,53,62,66,68,70-72,77",
                "degradation.baseline.insufficient: 0-20",
                "degradation.regressors.missing: 0-13",
                "snapshot.relabels: 70=TRANSIENT_IMMUNE, 71=TRANSIENT_IMMUNE, 72=TRANSIENT_IMMUNE",
                "snapshot.days: firstScored 0, lastCalibration 55, lastLongTermEval -, lastBehaviorEvalWeek 202613, hardwareChanges -",
            ]
        ),
        Pinned(
            cases: ["mixed", "mixed.legacy"],
            decisions: [
                "layer.acuteRules: 28-119",
                "layer.acuteCUSUM: 57-119",
                "layer.behavior: 56-119",
                "layer.swcBand: 28-119",
                "label.EXOGENOUS: 30",
                "acute.exogenousSingleNight: 30",
                "acute.illnessCandidate: 81",
                "yellow: 81",
                "red: 81",
                "band.below: 80-81",
                "band.unavailable: 0-27",
                "sustained.below: 80-81",
                "sustained.unavailable: 0-27",
                "kiviniemi: 32,36,38,47,51,53,62,66,68,77,80-81,83,92,96,98,107,111,113",
                "degradation.baseline.insufficient: 0-20",
                "degradation.lnRMSSD.missing: 30",
                "degradation.night.unscored: 100-102",
                "degradation.regressors.marginalized: 100-103",
                "degradation.regressors.missing: 0-13",
                "degradation.sleepRHR.missing: 30",
                "reselection@84 (day 84): lnRMSSD=0.97 notDecisive, respiratoryRate=0.97 notDecisive, skinTemp=0.97 notDecisive, sleepOnsetShift=0.97 notDecisive, spo2=0.97 notDecisive, standHours=0.97 notDecisive, steps=0.97 notDecisive, totalSleepTime=0.97 notDecisive",
                "snapshot.relabels: 30=EXOGENOUS, 80=TRANSIENT_IMMUNE, 81=TRANSIENT_IMMUNE",
                "snapshot.days: firstScored 0, lastCalibration 88, lastLongTermEval -, lastBehaviorEvalWeek 202619, hardwareChanges -",
            ]
        ),
        Pinned(
            cases: ["calm300", "calm300.legacy", "calm300.rulingF2.legacy"],
            decisions: [
                "layer.acuteRules: 28-299",
                "layer.acuteCUSUM: 56-299",
                "layer.longTerm: 182-299",
                "layer.behavior: 56-299",
                "layer.swcBand: 28-299",
                "band.unavailable: 0-27",
                "sustained.unavailable: 0-27",
                "kiviniemi: 32,36,38,47,51,53,62,66,68,77,81,83,92,96,98,107,111,113,122,126,128,137,141,143,152,156,158,167,171,173,182,186,188,197,201,203,212,216,218,227,231,233,242,246,248,257,261,263,272,276,278,287,291,293",
                "degradation.baseline.insufficient: 0-20",
                "degradation.regressors.missing: 0-13",
                "reselection@84 (day 84): lnRMSSD=0.97 notDecisive, respiratoryRate=0.97 notDecisive, skinTemp=0.97 notDecisive, sleepOnsetShift=0.97 notDecisive, spo2=0.97 notDecisive, standHours=0.97 notDecisive, steps=0.97 notDecisive, totalSleepTime=0.97 notDecisive",
                "snapshot.relabels: -",
                "snapshot.days: firstScored 0, lastCalibration 295, lastLongTermEval 294, lastBehaviorEvalWeek 202644, hardwareChanges -",
            ]
        ),
        Pinned(
            cases: ["drifting300", "drifting300.legacy", "drifting300.rulingF2.legacy"],
            decisions: [
                "layer.acuteRules: 28-299",
                "layer.acuteCUSUM: 56-299",
                "layer.longTerm: 182-299",
                "layer.behavior: 56-299",
                "layer.swcBand: 28-299",
                "label.EXOGENOUS: 215,219,230,232,234,245,247,249,260,264",
                "acute.exogenousSingleNight: 215,219,230,232,234,245,247,249,260,264",
                "gateWithheld: 212-214,217-218,221-229,236-244,251-259,262-263,266-299",
                "band.below: 218,220,222,233-237,248-252",
                "band.unavailable: 0-27",
                "sustained.below: 218-222,233-237,248-252",
                "sustained.unavailable: 0-27",
                "kiviniemi: 32,36,38,47,51,53,62,66,68,77,81,83,92,96,98,107,111,113,122,126,128,137,141,143,152,156,158,167,171,173,182,186,188,197,201,203,207,209,212,214,216,218,222,227,229,231,233,237,242,244,246,248,252,257,261,263,272,276,278,287,291,293",
                "degradation.baseline.insufficient: 0-20",
                "degradation.lnRMSSD.missing: 215,219,230,232,234,245,247,249,260,264",
                "degradation.regressors.missing: 0-13",
                "degradation.sleepRHR.missing: 215,219,230,232,234,245,247,249,260,264",
                "longTerm.lnRMSSD@266: evaluated 266, decline, MDC true, MCID true, method -, kind -",
                "longTerm.sleepRHR@266: evaluated 266, decline, MDC true, MCID true, method -, kind -",
                "reselection@84 (day 84): lnRMSSD=0.97 notDecisive, respiratoryRate=0.97 notDecisive, skinTemp=0.97 notDecisive, sleepOnsetShift=0.97 notDecisive, spo2=0.97 notDecisive, standHours=0.97 notDecisive, steps=0.97 notDecisive, totalSleepTime=0.97 notDecisive",
                "snapshot.relabels: 215=EXOGENOUS, 219=EXOGENOUS, 230=EXOGENOUS, 232=EXOGENOUS, 234=EXOGENOUS, 245=EXOGENOUS, 247=EXOGENOUS, 249=EXOGENOUS, 260=EXOGENOUS, 264=EXOGENOUS",
                "snapshot.days: firstScored 0, lastCalibration 275, lastLongTermEval 294, lastBehaviorEvalWeek 202644, hardwareChanges -",
            ]
        ),
        Pinned(
            cases: ["slowRise.unbounded.legacy"],
            decisions: [
                "layer.acuteRules: 28-329",
                "layer.acuteCUSUM: 56-329",
                "layer.longTerm: 182-329",
                "layer.behavior: 56-329",
                "layer.swcBand: 28-329",
                "label.EXOGENOUS: 230,234,245,247,249,255,258,260,262,264,277,279,290,292,294,303,305,307,309,322,324",
                "acute.exogenousSingleNight: 230,234,245,247,249,255,258,260,262,264,277,279,290,292,294,303,305,307,309,322,324",
                "gateWithheld: 223-229,232-233,236-244,251-254,257,266-276,281-289,296-302,311-321,326-329",
                "band.unavailable: 0-27",
                "sustained.unavailable: 0-27",
                "kiviniemi: 32,36,38,47,51,53,62,66,68,77,81,83,92,96,98,107,111,113,122,126,128,137,141,143,152,156,158,167,171,173,182,186,188,197,201,203,212,216,218,227,231,233,242,246,248,257,263,272,276,278,287,291,293,302,308,317,321,323",
                "degradation.baseline.insufficient: 0-20",
                "degradation.lnRMSSD.missing: 230,234,245,247,249,255,258,260,262,264,277,279,290,292,294,303,305,307,309,322,324",
                "degradation.regressors.missing: 0-13",
                "degradation.sleepRHR.missing: 230,234,245,247,249,255,258,260,262,264,277,279,290,292,294,303,305,307,309,322,324",
                "reselection@84 (day 84): lnRMSSD=0.97 notDecisive, respiratoryRate=0.97 notDecisive, skinTemp=0.97 notDecisive, sleepOnsetShift=0.97 notDecisive, spo2=0.97 notDecisive, standHours=0.97 notDecisive, steps=0.97 notDecisive, totalSleepTime=0.97 notDecisive",
                "snapshot.relabels: 230=EXOGENOUS, 234=EXOGENOUS, 245=EXOGENOUS, 247=EXOGENOUS, 249=EXOGENOUS, 258=EXOGENOUS, 260=EXOGENOUS, 262=EXOGENOUS, 264=EXOGENOUS, 277=EXOGENOUS, 279=EXOGENOUS, 290=EXOGENOUS, 292=EXOGENOUS, 294=EXOGENOUS, 303=EXOGENOUS, 305=EXOGENOUS, 307=EXOGENOUS, 309=EXOGENOUS, 322=EXOGENOUS, 324=EXOGENOUS",
                "snapshot.days: firstScored 0, lastCalibration 313, lastLongTermEval 322, lastBehaviorEvalWeek 202649, hardwareChanges -",
            ]
        ),
        Pinned(
            cases: ["covariateGaps.legacy", "covariateGaps.female.legacy"],
            decisions: [
                "layer.acuteRules: 28-239",
                "layer.acuteCUSUM: 57-239",
                "layer.longTerm: 182-239",
                "layer.behavior: 56-239",
                "layer.swcBand: 28-239",
                "label.EXOGENOUS: 45",
                "acute.exogenousSingleNight: 45",
                "acute.illnessCandidate: 151-152",
                "yellow: 151-152",
                "red: 151",
                "band.below: 150-152",
                "band.unavailable: 0-27",
                "sustained.below: 151-152",
                "sustained.unavailable: 0-27",
                "kiviniemi: 32,36,38,47,51,53,62,66,68,77,81,83,92,96,98,107,113,122,126,128,137,141,143,150-152,156,158,162,167,171,173,182,186,188,197,201,203,212,216,218,227,231,233",
                "degradation.baseline.insufficient: 0-20",
                "degradation.lnRMSSD.missing: 45",
                "degradation.night.unscored: 110-112",
                "degradation.regressors.marginalized: 41,60,75,91,110-113,130,151,170,180,220",
                "degradation.regressors.missing: 0-13",
                "degradation.sleepRHR.missing: 45",
                "reselection@84 (day 84): lnRMSSD=0.97 notDecisive, respiratoryRate=0.97 notDecisive, skinTemp=0.97 notDecisive, sleepOnsetShift=0.97 notDecisive, spo2=0.97 notDecisive, standHours=0.97 notDecisive, steps=0.97 notDecisive, totalSleepTime=0.97 notDecisive",
                "snapshot.relabels: 45=EXOGENOUS, 150=TRANSIENT_IMMUNE, 151=TRANSIENT_IMMUNE, 152=TRANSIENT_IMMUNE",
                "snapshot.days: firstScored 0, lastCalibration 212, lastLongTermEval 238, lastBehaviorEvalWeek 202636, hardwareChanges -",
            ]
        ),
    ]
}
