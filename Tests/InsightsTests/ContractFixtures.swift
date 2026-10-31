import AgeEngine
import Foundation
import ModelEngine
import VitalsCore
@testable import Insights

/// 契约测试的样本值：每个可编码类型一份「满」的（含极值）与一份「空」的（空数组、nil）。
enum ContractFixtures {

    static let day = LocalDay(year: 2026, month: 9, day: 25)
    static let date = Date(timeIntervalSince1970: 1_790_000_000.125)

    static let coverageFull = NightCoverage(
        sleepDetected: true, recoveryScored: true, inBedHours: 8.25, asleepHours: 7.5, hrvQuality: .good,
        channelsPresent: Set(NightChannel.allCases), watchWearHours: 15.5, watchWearAdequate: true
    )
    static let coverageEmpty = NightCoverage(
        sleepDetected: false, recoveryScored: false, inBedHours: nil, asleepHours: nil, hrvQuality: .missing, channelsPresent: [],
        watchWearHours: nil, watchWearAdequate: false
    )

    static let contributor = Contributor(
        signal: .sleepingHeartRate, evidence: .measured, direction: .towardRest, deviation: -1.75, value: 58, range: 52...57,
        unit: .beatsPerMinute
    )
    static let loggedContributor = Contributor(
        signal: .loggedAlcohol, evidence: .logged, direction: .towardRest, deviation: nil, value: nil, range: nil, unit: nil
    )

    static let readiness = ReadinessSummary(
        displayTier: .steady, sustainedTier: .go, rawTier: .go, displayAdjustment: .lowConfidence, bandPosition: 3,
        rolling7LnRMSSD: 4.125, band: 3.9...4.3, contributors: [contributor, loggedContributor], driver: .contributors,
        tierChange: TierChange(from: .care, to: .steady, evaluableDaysHeld: 1)
    )
    static let readinessEmpty = ReadinessSummary(
        displayTier: .recover, sustainedTier: .recover, rawTier: .recover, displayAdjustment: nil, bandPosition: nil,
        rolling7LnRMSSD: nil, band: nil, contributors: [], driver: .noClearDriver, tierChange: nil
    )
    /// Recover set by a likely "something's off" on a night without a band (Insights 1.3.0): sustained Steady stands in.
    static let readinessBandless = ReadinessSummary(
        displayTier: .recover, sustainedTier: .steady, rawTier: .steady, displayAdjustment: .possibleOffSignal, bandPosition: nil,
        rolling7LnRMSSD: nil, band: nil, contributors: [loggedContributor], driver: .contributors, tierChange: nil,
        bandUnavailable: .weekWindowThin
    )

    static let offSignal = OffSignalSummary(
        grade: .possible, channelsOutOfRange: OffSignalChannel.allCases, consecutiveNights: 2, everydayReasons: EverydayReason.allCases,
        showsGenericReasons: true, userMarkedUnwell: true, alignedWithAlert: true
    )

    static let bodyAge = BodyAgeSummary(
        displayDelta: -10, interval: -12.5...(-7.25), presentation: .youngerThanPeers, weekIndex: Int.max,
        lowConfidenceItems: ["activityEquivalentsForWheelchair"]
    )

    static let feel = FeelCheckIn(
        id: "feel.1790000000", recordedAt: date, timezoneOffset: -28_800, slot: .morning, feel: 5, energy: nil, entry: .widget
    )

    static let report = DailyReport(
        cycleID: CycleID("123456789"), day: day, generatedAt: date,
        versions: EngineVersions(model: "2.11.0", age: "3.3.0", scene: "3.3.0", action: "1.1.0", insights: Insights.version),
        settlementKind: .final, coverage: coverageFull, baseline: BaselineDepth(validHRVNights: 1_234, bandEstablished: true),
        confidence: .high, haze: .partial([.watchWearLow, .bodyAgeCalibrating]), readiness: readiness, offSignal: offSignal,
        bodyAge: bodyAge, action: ActionLineFact(actionKey: "A", variant: 1, sourceKey: "stepsBelow", parameter: 20, basisDays: 12),
        feel: FeelSummary(latest: feel, agreement: .feelsBetterThanData),
        dataNotes: DataNoteKind.allCases.map { DataNote(kind: $0, value: 6.5, unit: .beatsPerMinute, since: day) },
        revision: ReportRevision(shownTier: .go, recomputedTier: nil, reason: .engineUpgraded, at: date)
    )
    static let reportEmpty = DailyReport(
        cycleID: CycleID("missing-2026-09-25"), day: day, generatedAt: Date(timeIntervalSince1970: 0),
        versions: EngineVersions(model: "", age: "", scene: "", action: "", insights: ""), settlementKind: .provisional,
        coverage: coverageEmpty, baseline: BaselineDepth(validHRVNights: 0, bandEstablished: false), confidence: nil,
        haze: .full([.awaitingScore]), readiness: nil, offSignal: .none, bodyAge: nil, action: nil, feel: nil, dataNotes: [],
        revision: nil
    )

    static let point = SeriesPoint.logarithmic(
        day: day, value: 42.5, rolling7: 44, band: 38...52, uncertainty: 40...45, outlier: .extremeInnovation, excludedFromBaseline: true,
        source: .whoop, deviceEpoch: 2, annotationIDs: ["travel-1"]
    )
    static let pointEmpty = SeriesPoint(
        day: day, value: nil, rolling7: nil, lnValue: nil, band: nil, uncertainty: nil, outlier: nil, excludedFromBaseline: false,
        source: nil, deviceEpoch: 0, annotationIDs: []
    )
    static let series = MetricSeries(
        metric: .hrv, style: MetricStyleCatalog.style(for: .hrv), days: day.adding(days: -364)...day, points: [point, pointEmpty],
        annotations: [SeriesAnnotation(id: "travel-1", kind: .travel, days: day...day.adding(days: 3), detailKey: nil)],
        summary: SeriesSummary(
            latestWeekMean: 43, previousFourWeekMean: 45.5, change: -2.5, verdict: .notEnoughChangeToCall, validDays: 25, coverage: 0.89
        )
    )

    static let experiment = ExperimentStatusFact(factorKey: "walkBreak", verdict: .probablyNoDifference, units: 150, estimatedUnitsNeeded: nil)
    static let digest = WeeklyDigest(
        weekIndex: 2_950, days: day.adding(days: -6)...day,
        sentences: [
            DigestSentence(topic: .weekVersusMonth, verdict: .changed(metric: .hrv, direction: .lower, magnitude: -0.08, unit: .milliseconds, weeks: 1)),
            DigestSentence(topic: .meaningfulTrends, verdict: .notEnoughChangeToCall(metric: .sleepingHeartRate)),
            DigestSentence(topic: .sleepRegularity, verdict: .insufficientData(metric: .sleepRegularity)),
            DigestSentence(topic: .experiment, verdict: .experiment(experiment)),
            DigestSentence(topic: .oneSuggestion, verdict: .suggestion(.weeklyAction(actionKey: "W", variant: 0))),
        ],
        pushedFindingKey: "longTerm.sleepRHR", charts: [.hrv, .sleepingHeartRate]
    )
    static let export = WellnessExport(
        generatedAt: date, days: day.adding(days: -365)...day, audience: .doctor,
        monthly: [.hrv: [MonthSummary(year: 2026, month: 9, median: 45, lowerQuartile: 40, upperQuartile: 50, validDays: 28, sources: [.whoop])]],
        trends: [TrendStatement(metric: .sleepingHeartRate, kind: .yearOverYear, direction: .higher, change: 2.4, interval90: 1.1...3.7, unit: .beatsPerMinute, weeks: 8)],
        episodes: EpisodeKind.allCases.map { EpisodeSummary(kind: $0, count: 1, days: 3) },
        coverage: [.hrv: 0.92, .steps: 1], methodNotes: ["export.method.swc"], excludesBodyAge: true
    )
    static let csvRow = ExportCSVRow(day: day, values: [.hrv: 42.5, .steps: nil])

    static let association = BehaviorAssociation(
        behavior: .loggedAlcohol, outcome: .nextNightHRV, daysWith: 21, daysWithout: 99, effect: -0.11, interval95: -0.18...(-0.04),
        unit: .milliseconds, qValue: 0.03, strength: .clear, coOccursWith: [.lateBedtime],
        proposal: SelfExperimentProposal(
            behavior: .loggedAlcohol, outcome: .nextNightHRV, blockLengthDays: 3, estimatedDaysNeeded: 42,
            schedule: [ExperimentBlock(days: day...day.adding(days: 2), withBehavior: false)]
        )
    )
    static let agreement = FeelAgreementStats(count: 60, agreeRate: 0.7, betterRate: 0.2, worseRate: 0.1, agreeInterval95: 0.57...0.8)
}
