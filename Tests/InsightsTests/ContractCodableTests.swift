import AgeEngine
import Foundation
import Testing
import VitalsCore
@testable import Insights

/// 数据产品契约（计划第 4 节；地基闸冻结）：合成编码往返相等、枚举 rawValue 是契约、几处结构上的约定。
@Suite("契约：编码往返、rawValue、结构约定")
struct ContractCodableTests {

    private static func roundTrip<Value: Codable & Equatable>(_ value: Value) throws -> Value {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try JSONDecoder().decode(Value.self, from: encoder.encode(value))
    }

    private static func json<Value: Encodable>(_ value: Value) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return String(decoding: try encoder.encode(value), as: UTF8.self)
    }

    @Test("全部 Codable 类型往返相等（含空数组、nil、极值）")
    func everyCodableTypeRoundTrips() throws {
        typealias F = ContractFixtures
        #expect(try Self.roundTrip(F.report) == F.report)
        #expect(try Self.roundTrip(F.reportEmpty) == F.reportEmpty)
        #expect(try Self.roundTrip(F.coverageFull) == F.coverageFull)
        #expect(try Self.roundTrip(F.coverageEmpty) == F.coverageEmpty)
        #expect(try Self.roundTrip(F.readiness) == F.readiness)
        #expect(try Self.roundTrip(F.readinessEmpty) == F.readinessEmpty)
        #expect(try Self.roundTrip(F.readinessBandless) == F.readinessBandless)
        #expect(try Self.roundTrip(F.offSignal) == F.offSignal)
        #expect(try Self.roundTrip(OffSignalSummary.none) == .none)
        #expect(try Self.roundTrip(F.bodyAge) == F.bodyAge)
        #expect(try Self.roundTrip(F.feel) == F.feel)
        #expect(try Self.roundTrip(F.series) == F.series)
        #expect(try Self.roundTrip(F.pointEmpty) == F.pointEmpty)
        #expect(try Self.roundTrip(F.digest) == F.digest)
        #expect(try Self.roundTrip(F.export) == F.export)
        #expect(try Self.roundTrip(F.csvRow) == F.csvRow)
        #expect(try Self.roundTrip(F.association) == F.association)
        #expect(try Self.roundTrip(F.agreement) == F.agreement)
        for haze in [Haze.clear, .partial([]), .partial([.watchWearLow]), .full(HazeReason.allCases)] {
            #expect(try Self.roundTrip(haze) == haze)
        }
        for suggestion in [SuggestionFact.keepGoing, .tryAssociation(.napDay), .weeklyAction(actionKey: "W", variant: Int.min)] {
            #expect(try Self.roundTrip(suggestion) == suggestion)
        }
        for style in MetricStyleCatalog.all {
            #expect(try Self.roundTrip(style) == style)
        }
        let extremes = LocalDay(dayNumber: -719_468)
        #expect(try Self.roundTrip(extremes) == extremes)
        let big = DataNote(kind: .vo2HeatExcluded, value: Double.greatestFiniteMagnitude, unit: .mlPerKgPerMin, since: nil)
        #expect(try Self.roundTrip(big) == big)
        #expect(try Self.roundTrip(BaselineDepth(validHRVNights: Int.max, bandEstablished: true)).validHRVNights == 999)
    }

    @Test("枚举 rawValue 钉住（MetricID、HazeReason、ContributorSignal、OffSignalGrade、BehaviorKey…；不许重排）")
    func enumRawValuesArePinned() {
        #expect(MetricID.allCases.map(\.rawValue) == [
            "hrv", "sleepingHeartRate", "respiratoryRate", "skinTemperature", "bloodOxygen", "sleepDuration", "sleepRegularity",
            "bedtime", "steps", "activityEquivalents", "cardioFitness", "walkingSpeed", "walkingHeartRate", "heartRateRecovery",
            "daytimeRestingHeartRate", "bodyAge",
        ])
        #expect(HazeReason.allCases.map(\.rawValue) == [
            "awaitingScore", "unscorable", "noSleepRecord", "travelNotAssessed", "weekWindowThin", "bandNotEstablished",
            "watchWearLow", "appleDataUnavailable", "bodyAgeCalibrating", "stale",
        ])
        #expect(ContributorSignal.allCases.map(\.rawValue) == [
            "hrvWeek", "sleepingHeartRate", "sleepVersusNeed", "bedtime", "priorDayLoad", "respiratoryRate", "skinTemperature",
            "feelCheckIn", "feelingUnwellTag", "loggedAlcohol", "loggedLateCaffeine", "travel", "altitude", "clockShift",
        ])
        #expect(OffSignalGrade.allCases.map(\.rawValue) == [0, 1, 2])
        #expect(ConfidenceLevel.allCases.map(\.rawValue) == [0, 1, 2])
        #expect(BehaviorKey.allCases.map(\.rawValue) == [
            "highStepDay", "workoutDay", "lateWorkout", "lateBedtime", "shortSleep", "hardTrainingDay", "napDay", "loggedAlcohol",
            "loggedLateCaffeine",
        ])
        #expect(MetricUnit.allCases.map(\.rawValue) == [
            "milliseconds", "beatsPerMinute", "breathsPerMinute", "degreesCelsiusDelta", "percent", "hours", "sriPoints",
            "minuteOfDay", "steps", "stepEquivalents", "mlPerKgPerMin", "metersPerSecond", "years",
            // 阶段 7 Task 25 追加在末尾（感觉打卡的 1–5 分，裁定 R-P7-E33）；前 13 个不变。
            "checkInPoints",
        ])
        #expect(BandKind.allCases.map(\.rawValue) == [
            "swc28", "laggedTypicalRange", "personalNeed", "rollingMedian8Weeks", "rollingMedianIQR28", "circularMedian28", "onParBand", "none",
        ])
        #expect(SourceDevice.allCases.map(\.rawValue) == ["whoop", "appleWatch", "iPhone", "userLogged", "derived"])
        #expect(NightChannel.allCases.map(\.rawValue) == ["restingHeartRate", "hrv", "respiratoryRate", "skinTemperature", "bloodOxygen"])
        #expect(SignalQuality.allCases.map(\.rawValue) == ["good", "reduced", "missing"])
        #expect(SettlementKind.allCases.map(\.rawValue) == ["final", "provisional", "corrected"])
        #expect(RevisionReason.allCases.map(\.rawValue) == ["whoopRescored", "engineUpgraded", "inputsLate", "userTagged"])
        #expect(OffSignalChannel.allCases.map(\.rawValue) == [
            "restingHeartRateUp", "respiratoryRateUp", "skinTemperatureUp", "hrvDown", "daytimeHeartRateUp",
        ])
        #expect(EverydayReason.allCases.map(\.rawValue) == [
            "travel", "altitude", "clockShift", "lateWorkout", "hardTrainingDay", "warmNight", "lateBedtime", "loggedAlcohol", "lutealPhase",
        ])
        #expect(DigestTopic.allCases.map(\.rawValue) == ["weekVersusMonth", "meaningfulTrends", "sleepRegularity", "experiment", "oneSuggestion"])
        #expect(AssociationOutcome.allCases.map(\.rawValue) == [
            "nextNightHRV", "nextNightSleepingHeartRate", "nextNightSleepDuration", "nextMorningFeel",
        ])
        #expect(FeelAgreement.allCases.map(\.rawValue) == ["agrees", "feelsBetterThanData", "feelsWorseThanData", "noData"])
        #expect(CheckInSlot.allCases.map(\.rawValue) == ["morning", "afternoon", "evening"])
        #expect(CheckInEntry.allCases.map(\.rawValue) == ["app", "widget", "notification", "liveActivity"])
        #expect(ChangeVerdict.allCases.map(\.rawValue) == ["higher", "lower", "notEnoughChangeToCall", "insufficientData"])
        #expect(AxisScale.allCases.map(\.rawValue) == ["linear", "logarithmic", "circular24h"])
        #expect(Cadence.allCases.map(\.rawValue) == ["nightly", "daily", "weekly", "sparse"])
        #expect(BodyAgePresentation.allCases.map(\.rawValue) == ["onParWithPeers", "youngerThanPeers", "olderThanPeers"])
        #expect(ExperimentVerdict.allCases.map(\.rawValue) == ["helps", "probablyNoDifference", "possiblyWorse", "observing"])
        #expect(ExportAudience.allCases.map(\.rawValue) == ["doctor", "coach", "self"])
        #expect(AssociationLabel.allCases.map(\.rawValue) == ["associationNotProven"])
    }

    @Test("DailyReport.schema == 1；新建的报告带 schemaVersion 1；Insights 1.4.0 (engines review E1; no member or key changed)")
    func dailyReportSchemaIsOne() {
        #expect(DailyReport.schema == 1)
        #expect(ContractFixtures.report.schemaVersion == 1)
        #expect(Insights.version == "1.4.0")
    }

    @Test("ReadinessSummary.bandUnavailable (1.3.0) is additive: nil is not encoded and a report without the key decodes nil; a value encodes as the haze reason's rawValue")
    func bandUnavailableIsAdditive() throws {
        let plain = try Self.json(ContractFixtures.readiness)
        #expect(!plain.contains("bandUnavailable"))
        #expect(try JSONDecoder().decode(ReadinessSummary.self, from: Data(plain.utf8)).bandUnavailable == nil)
        let bandless = try Self.json(ContractFixtures.readinessBandless)
        #expect(bandless.contains(#""bandUnavailable":"weekWindowThin""#))
        // The same keys as before plus the one new key: nothing renamed or dropped.
        let keys = { (text: String) throws -> Set<String> in
            Set(try (JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any] ?? [:]).keys)
        }
        let full = ReadinessSummary(
            displayTier: .recover, sustainedTier: .steady, rawTier: .steady, displayAdjustment: .possibleOffSignal, bandPosition: 0,
            rolling7LnRMSSD: 4, band: 3.9...4.1, contributors: [], driver: .noClearDriver,
            tierChange: TierChange(from: .care, to: .recover, evaluableDaysHeld: 1), bandUnavailable: .bandNotEstablished
        )
        #expect(try keys(Self.json(full)).subtracting(keys(plain)) == ["bandUnavailable"])
    }

    @Test("DisplayAdjustment 编码：rawValue 字符串（lowConfidence、possibleOffSignal）")
    func displayAdjustmentEncoding() throws {
        #expect(DisplayAdjustment.allCases.map(\.rawValue) == ["lowConfidence", "possibleOffSignal"])
        #expect(try Self.json([DisplayAdjustment.lowConfidence, .possibleOffSignal]) == #"["lowConfidence","possibleOffSignal"]"#)
        #expect(try Self.roundTrip(ContractFixtures.readiness).displayAdjustment == .lowConfidence)
    }

    @Test("ReportRevision 编码：原显示档、新档（可为 nil）、原因与时刻；Haze 编码为 {kind, reasons}")
    func revisionAndHazeEncoding() throws {
        let revision = ReportRevision(shownTier: .go, recomputedTier: nil, reason: .whoopRescored, at: Date(timeIntervalSinceReferenceDate: 0))
        let text = try Self.json(revision)
        #expect(text.contains(#""reason":"whoopRescored""#) && text.contains(#""shownTier""#) && !text.contains("recomputedTier"))
        #expect(try Self.roundTrip(revision) == revision)
        #expect(try Self.json(Haze.full([.stale, .bodyAgeCalibrating])) == #"{"kind":"full","reasons":["stale","bodyAgeCalibrating"]}"#)
        #expect(try Self.json(Haze.clear) == #"{"kind":"clear","reasons":[]}"#)
    }

    @Test("SeriesPoint 的 lnValue 与 value 一致（对数刻度的点由 value 算 ln；缺值两者都 nil）")
    func seriesPointLnValueMatches() {
        #expect(ContractFixtures.point.lnValueMatchesValue && ContractFixtures.point.lnValue == log(42.5))
        #expect(ContractFixtures.pointEmpty.lnValueMatchesValue)
        let missing = SeriesPoint.logarithmic(
            day: ContractFixtures.day, value: nil, rolling7: nil, band: nil, uncertainty: nil, outlier: nil, excludedFromBaseline: false,
            source: .whoop, deviceEpoch: 0, annotationIDs: []
        )
        #expect(missing.lnValue == nil && missing.lnValueMatchesValue)
        let wrong = SeriesPoint(
            day: ContractFixtures.day, value: 42.5, rolling7: nil, lnValue: 3.0, band: nil, uncertainty: nil, outlier: nil,
            excludedFromBaseline: false, source: .whoop, deviceEpoch: 0, annotationIDs: []
        )
        #expect(!wrong.lnValueMatchesValue)
    }
}
