import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Insights

/// EV-1: the issued-readiness record says exactly what the drawn report showed, keeps the display provenance, encodes canonically
/// and decodes version-1 payloads. The store side (at most one per cycle, the write fence, the backup) is in IngestionTests
/// (`IssuedReadinessLogTests`), the scene side in AppCoreTests (`IssuedReadinessSceneTests`).
@Suite("Issued readiness (EV-1): the record says what the report showed, canonical bytes, version-1 payloads decode")
struct IssuedReadinessTests {

    typealias F = ReportFixtures

    static let issuedAt = F.settledAt.addingTimeInterval(90)
    static let engineRecordedAt = F.settledAt.addingTimeInterval(-2)

    /// A drawn Go: explained (band 3.75...4.25, so the 7-night mean 4.1 sits at +0.4), enriched (action version, a data note).
    static func drawnReport(output: DailyEngineOutput = F.output(band: .above, sustainedBand: .above)) -> DailyReport {
        DailyReportBuilder.build(F.inputs(output: output))
            .explained(by: ReadinessInputs(hrvBand: 3.75...4.25, measured: [], logged: [], previousDisplayTiers: [.steady, .steady]))
            .enriched(bodyAge: nil, action: nil, feel: nil, dataNotes: [DataNote(kind: .deviceChanged)], actionVersion: "1.2.0")
    }

    static func issued(
        _ report: DailyReport, output: DailyEngineOutput? = F.output(band: .above, sustainedBand: .above),
        nightHRV: IssuedReadiness.NightHRV? = .rmssd
    ) -> IssuedReadiness? {
        IssuedReadiness.issue(
            report: report, issuedAt: issuedAt, trigger: "settlement", engine: output.map { ($0, engineRecordedAt) },
            nightHRV: nightHRV
        )
    }

    @Test("The record copies the tier, its provenance, its signal and its data quality from the report drawn, field by field")
    func matchesReport() throws {
        let report = Self.drawnReport()
        let readiness = try #require(report.readiness)
        let record = try #require(Self.issued(report))
        // The tier shown and its provenance.
        #expect(record.displayTier == report.displayTier && record.displayTier == .go)
        #expect(record.sustainedTier == readiness.sustainedTier && record.rawTier == readiness.rawTier)
        #expect(record.displayAdjustment == readiness.displayAdjustment && record.bandUnavailable == readiness.bandUnavailable)
        #expect(record.confidence == report.confidence && record.haze == report.haze && record.revision == report.revision)
        #expect(record.reportGeneratedAt == report.generatedAt && record.settlementKind == report.settlementKind)
        #expect(record.versions == report.versions && record.versions.action == "1.2.0")
        // The signal.
        #expect(record.rolling7Mean == readiness.rolling7LnRMSSD && record.rolling7Mean == 4.1)
        #expect(record.band == readiness.band && record.bandPosition == readiness.bandPosition && record.bandPosition != nil)
        #expect(record.swc == 0.25 && record.bandCenter == 4.0)
        #expect(record.baseline == report.baseline)
        // Data quality and the acute layer.
        #expect(record.coverage == report.coverage && record.offSignal == report.offSignal)
        #expect(record.dataNotes == [.deviceChanged])
        // The issue.
        #expect(record.cycleID == report.cycleID && record.day == report.day && record.wakeDay == report.wakeDay)
        #expect(record.issuedAt == Self.issuedAt && record.issueTrigger == "settlement")
        #expect(record.recordVersion == IssuedReadiness.currentRecordVersion && record.recordVersion == 1)
        #expect(record.nightSource == .whoop && record.nightHRV == .rmssd)
        let engine = try #require(record.engine)
        #expect(engine == IssuedReadiness.EngineFacts(
            recordedAt: Self.engineRecordedAt, dayIndex: 90, acute: .none, acuteIsYellow: false, cusumIsRed: false,
            cusumGateWithheld: false, band: .above, sustainedBand: .above, labels: []
        ))
    }

    @Test("A report without a tier issues nothing; another cycle's engine output or none gives no engine facts")
    func noTierNoRecord() throws {
        let unscorable = DailyReportBuilder.build(F.inputs(recovery: F.recovery(scored: false)))
        #expect(unscorable.displayTier == nil)
        #expect(Self.issued(unscorable) == nil)
        let provisional = DailyReportBuilder.build(F.inputs(kind: .provisional, recovery: F.recovery(scored: false)))
        #expect(Self.issued(provisional) == nil, "the provisional settlement's dashed placeholder issues nothing")
        let report = Self.drawnReport()
        #expect(try #require(Self.issued(report, output: F.output(band: .above, id: "elsewhere"))).engine == nil)
        #expect(try #require(Self.issued(report, output: nil)).engine == nil)
    }

    @Test("Display provenance: a low-confidence Go shows Steady, a likely 'something's off' Recover, a bandless night its reason")
    func provenance() throws {
        // Tentative baseline (15 valid nights) → low confidence → Go is shown as Steady.
        let thin = DailyReportBuilder.build(F.inputs(output: F.output(band: .above), hrvNights: 15))
        let low = try #require(Self.issued(thin, output: F.output(band: .above)))
        #expect(low.displayTier == .steady && low.sustainedTier == .go && low.displayAdjustment == .lowConfidence)
        #expect(low.confidence == .low && low.baseline.isTentative)
        // "Something's off" likely → Recover by the display rule.
        let offSignal = OffSignalSummary(
            grade: .likely, channelsOutOfRange: [.restingHeartRateUp, .hrvDown], consecutiveNights: 2, everydayReasons: [.lateBedtime],
            showsGenericReasons: false, userMarkedUnwell: true, alignedWithAlert: true
        )
        let likely = try #require(Self.issued(DailyReportBuilder.build(F.inputs(output: F.output(band: .above), offSignal: offSignal))))
        #expect(likely.displayTier == .recover && likely.sustainedTier == .go && likely.displayAdjustment == .possibleOffSignal)
        #expect(likely.offSignal == offSignal)
        // Band position unavailable while the acute layer is yellow (Insights 1.3.0): Recover, with the band reason.
        let yellow = F.output(band: .unavailable, rolling: nil, labels: [.feelingUnwell], yellow: true)
        let bandless = try #require(Self.issued(DailyReportBuilder.build(F.inputs(output: yellow, weekNights: 2)), output: yellow))
        #expect(bandless.displayTier == .recover && bandless.bandUnavailable == .weekWindowThin && bandless.band == nil)
        #expect(bandless.rolling7Mean == nil && bandless.swc == nil && bandless.bandCenter == nil)
        #expect(bandless.engine?.acuteIsYellow == true && bandless.engine?.acute == .illnessCandidate)
        #expect(bandless.engine?.labels == [.feelingUnwell] && bandless.engine?.band == .unavailable)
        // The drawn report's own revision travels with it (an engine upgrade before the first drawing).
        let upgraded = ReportStickiness.resolve(
            new: F.report(tier: .above, generatedAt: F.settledAt.addingTimeInterval(60)),
            previous: [F.report(
                tier: .within, versions: EngineVersions(model: "2.10.0", age: "3.3.0", scene: "3.3.0", action: "", insights: "1.2.0")
            )],
            shown: nil
        )
        let revised = try #require(Self.issued(upgraded))
        #expect(revised.revision == upgraded.revision && revised.revision?.reason == .engineUpgraded && revised.displayTier == .go)
    }

    @Test("Night source from the cycle ID; night HRV from the recovery: RMSSD, SDNN on an SDNN-only night, none unscored")
    func sourceAndHRV() throws {
        #expect(IssuedReadiness.NightHRV.of(F.recovery()) == .rmssd)
        #expect(IssuedReadiness.NightHRV.of(F.recovery(hrv: nil, sdnn: 45)) == .sdnn)
        #expect(IssuedReadiness.NightHRV.of(F.recovery(hrv: 0, sdnn: 45)) == .sdnn, "a non-positive RMSSD is no reading (FeatureRow)")
        #expect(IssuedReadiness.NightHRV.of(F.recovery(hrv: nil, sdnn: nil)) == nil)
        #expect(IssuedReadiness.NightHRV.of(F.recovery(scored: false)) == nil)
        #expect(IssuedReadiness.NightHRV.of(nil) == nil)
        let apple = DailyReportBuilder.build(F.inputs(output: F.output(band: .above, id: "aw-2026-10-31")))
        #expect(apple.cycleID == CycleID("aw-2026-10-31"))
        let record = try #require(Self.issued(apple, output: nil, nightHRV: .sdnn))
        #expect(record.nightSource == .appleWatch && record.nightHRV == .sdnn)
    }

    @Test("Canonical bytes: the same record encodes the same twice, keys sorted, nil fields left out; the round trip is equal")
    func canonical() throws {
        let record = try #require(Self.issued(Self.drawnReport()))
        let bytes = try CanonicalJSON.encode(record)
        #expect(try CanonicalJSON.encode(record) == bytes)
        #expect(try CanonicalJSON.decode(IssuedReadiness.self, from: bytes) == record)
        #expect(try CanonicalJSON.encode(CanonicalJSON.decode(IssuedReadiness.self, from: bytes)) == bytes)
        // Sorted keys: the same record built field by field, its channel set filled in another order, gives the same bytes.
        let channels = Set(NightChannel.allCases.reversed().filter(record.coverage.channelsPresent.contains))
        let rebuilt = IssuedReadiness(
            recordVersion: record.recordVersion, cycleID: record.cycleID, day: record.day, wakeDay: record.wakeDay,
            issuedAt: record.issuedAt, issueTrigger: record.issueTrigger, nightSource: record.nightSource, nightHRV: record.nightHRV,
            reportGeneratedAt: record.reportGeneratedAt, settlementKind: record.settlementKind, versions: record.versions,
            displayTier: record.displayTier, sustainedTier: record.sustainedTier, rawTier: record.rawTier,
            displayAdjustment: record.displayAdjustment, bandUnavailable: record.bandUnavailable, confidence: record.confidence,
            haze: record.haze, revision: record.revision, rolling7Mean: record.rolling7Mean, band: record.band,
            bandPosition: record.bandPosition, baseline: record.baseline,
            coverage: NightCoverage(
                sleepDetected: record.coverage.sleepDetected, recoveryScored: record.coverage.recoveryScored,
                inBedHours: record.coverage.inBedHours, asleepHours: record.coverage.asleepHours,
                hrvQuality: record.coverage.hrvQuality, channelsPresent: channels,
                watchWearHours: record.coverage.watchWearHours, watchWearAdequate: record.coverage.watchWearAdequate
            ),
            dataNotes: record.dataNotes, offSignal: record.offSignal, engine: record.engine
        )
        #expect(try CanonicalJSON.encode(rebuilt) == bytes)
        let text = String(decoding: bytes, as: UTF8.self)
        #expect(text.hasPrefix("{\"band\":[3.75,4.25],"), "keys sorted: `band` first")
        #expect(!text.contains("\"displayAdjustment\"") && !text.contains("\"revision\"") && !text.contains("\"bandUnavailable\""))
    }

    /// A version-1 payload as this build writes it (a Recover from a yellow night without a band, on an Apple Watch cycle; no
    /// trigger, so that no two keys differ only by letter case where they first differ). Kept byte for byte: a change to the
    /// record's encoding shows up here.
    static let versionOnePayload = #"{"bandUnavailable":"bandNotEstablished","baseline":{"bandEstablished":false,"isTentative":true,"validHRVNights":12},"confidence":0,"coverage":{"asleepHours":7.5,"channelsPresent":["restingHeartRate","hrv"],"hrvQuality":"reduced","inBedHours":8,"recoveryScored":true,"sleepDetected":true,"watchWearAdequate":true,"watchWearHours":12.5},"cycleID":"aw-2026-10-31","dataNotes":["zeroStepHeartRateUnavailable"],"day":{"day":31,"month":10,"year":2026},"displayTier":0,"engine":{"acute":"illnessCandidate","acuteIsYellow":true,"band":"unavailable","cusumGateWithheld":false,"cusumIsRed":false,"dayIndex":40,"labels":["FEELING_UNWELL"],"recordedAt":1793430000.5,"sustainedBand":"unavailable"},"haze":{"kind":"clear","reasons":[]},"issuedAt":1793430600.25,"nightHRV":"sdnn","nightSource":"appleWatch","offSignal":{"alignedWithAlert":true,"channelsOutOfRange":["restingHeartRateUp"],"consecutiveNights":1,"everydayReasons":[],"grade":0,"showsGenericReasons":true,"userMarkedUnwell":true},"rawTier":0,"recordVersion":1,"reportGeneratedAt":1793430000.75,"settlementKind":"final","sustainedTier":0,"versions":{"action":"1.2.0","age":"3.6.0","insights":"1.3.0","model":"2.19.0","scene":"3.9.0"},"wakeDay":{"day":31,"month":10,"year":2026}}"#

    static var versionOneRecord: IssuedReadiness {
        IssuedReadiness(
            cycleID: CycleID("aw-2026-10-31"), day: LocalDay(year: 2026, month: 10, day: 31),
            wakeDay: LocalDay(year: 2026, month: 10, day: 31),
            issuedAt: Date(timeIntervalSince1970: 1_793_430_600.25), issueTrigger: nil, nightSource: .appleWatch, nightHRV: .sdnn,
            reportGeneratedAt: Date(timeIntervalSince1970: 1_793_430_000.75), settlementKind: .final,
            versions: EngineVersions(model: "2.19.0", age: "3.6.0", scene: "3.9.0", action: "1.2.0", insights: "1.3.0"),
            displayTier: .recover, sustainedTier: .recover, rawTier: .recover, displayAdjustment: nil,
            bandUnavailable: .bandNotEstablished, confidence: .low, haze: .clear, revision: nil, rolling7Mean: nil, band: nil,
            bandPosition: nil, baseline: BaselineDepth(validHRVNights: 12, bandEstablished: false),
            coverage: NightCoverage(
                sleepDetected: true, recoveryScored: true, inBedHours: 8, asleepHours: 7.5, hrvQuality: .reduced,
                channelsPresent: [.hrv, .restingHeartRate], watchWearHours: 12.5, watchWearAdequate: true
            ),
            dataNotes: [.zeroStepHeartRateUnavailable],
            offSignal: OffSignalSummary(
                grade: .none, channelsOutOfRange: [.restingHeartRateUp], consecutiveNights: 1, everydayReasons: [],
                showsGenericReasons: true, userMarkedUnwell: true, alignedWithAlert: true
            ),
            engine: IssuedReadiness.EngineFacts(
                recordedAt: Date(timeIntervalSince1970: 1_793_430_000.5), dayIndex: 40, acute: .illnessCandidate, acuteIsYellow: true,
                cusumIsRed: false, cusumGateWithheld: false, band: .unavailable, sustainedBand: .unavailable, labels: [.feelingUnwell]
            )
        )
    }

    @Test("A version-1 payload decodes and re-encodes byte for byte; missing optional keys decode nil; unknown keys are ignored")
    func decodesVersionOne() throws {
        let payload = Data(Self.versionOnePayload.utf8)
        let decoded = try CanonicalJSON.decode(IssuedReadiness.self, from: payload)
        #expect(decoded == Self.versionOneRecord)
        #expect(try CanonicalJSON.encode(decoded) == payload, "the payload is this build's canonical form")

        // A smaller record: every optional key left out decodes as nil ("not recorded").
        var object = try #require(try JSONSerialization.jsonObject(with: payload) as? [String: Any])
        for key in ["wakeDay", "issueTrigger", "nightHRV", "displayAdjustment", "bandUnavailable", "confidence", "revision",
                    "rolling7Mean", "band", "bandPosition", "engine"] {
            object.removeValue(forKey: key)
        }
        object["futureField"] = ["anything": 1]
        let sparse = try CanonicalJSON.decode(IssuedReadiness.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(sparse.wakeDay == nil && sparse.issueTrigger == nil && sparse.nightHRV == nil && sparse.engine == nil)
        #expect(sparse.confidence == nil && sparse.bandUnavailable == nil && sparse.band == nil && sparse.revision == nil)
        #expect(sparse.displayTier == .recover && sparse.cycleID == CycleID("aw-2026-10-31"))
        #expect(IssuedReadiness.eventKind == "issuedReadiness")
        #expect(IssuedReadiness.NightHRV.allCases.map(\.rawValue) == ["rmssd", "sdnn"])
    }

    @Test("One record per cycle: the earliest issue is kept (ties: the first given), the rest in issue order")
    func uniqueIssues() throws {
        let report = Self.drawnReport()
        func record(cycle: String, at offset: TimeInterval, trigger: String) throws -> IssuedReadiness {
            let issued = try #require(IssuedReadiness.issue(
                report: report, issuedAt: Self.issuedAt.addingTimeInterval(offset), trigger: trigger, engine: nil, nightHRV: nil
            ))
            return IssuedReadiness(
                cycleID: CycleID(cycle), day: issued.day, wakeDay: issued.wakeDay, issuedAt: issued.issuedAt, issueTrigger: trigger,
                nightSource: issued.nightSource, nightHRV: nil, reportGeneratedAt: issued.reportGeneratedAt,
                settlementKind: issued.settlementKind, versions: issued.versions, displayTier: issued.displayTier,
                sustainedTier: issued.sustainedTier, rawTier: issued.rawTier, displayAdjustment: nil, bandUnavailable: nil,
                confidence: issued.confidence, haze: issued.haze, revision: nil, rolling7Mean: issued.rolling7Mean, band: issued.band,
                bandPosition: issued.bandPosition, baseline: issued.baseline, coverage: issued.coverage, dataNotes: issued.dataNotes,
                offSignal: issued.offSignal, engine: nil
            )
        }
        let laterA = try record(cycle: "a", at: 600, trigger: "backup")
        let firstB = try record(cycle: "b", at: 0, trigger: "first")
        let earlierA = try record(cycle: "a", at: 300, trigger: "kept")
        let tieB = try record(cycle: "b", at: 0, trigger: "tie")
        #expect(IssuedReadiness.uniqueIssues([laterA, firstB, earlierA, tieB]).map(\.issueTrigger) == ["first", "kept"])
        #expect(IssuedReadiness.uniqueIssues([]).isEmpty)
    }
}
