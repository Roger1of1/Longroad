import Foundation
import ModelEngine
import VitalsCore

/// The readiness (slope) tier as the app first showed it for a cycle, saved once at that moment with the inputs behind it, so that
/// every tier shown can be scored later without being reconstructed from data that arrived after it (EV-1,
/// docs/research/2026-11-01-backend-and-prediction-research.md; the same rule LP3 applies to the energy forecast).
///
/// **When it is issued.** At the moment the tier is first drawn: the scene snapshot that draws the report's display tier has been
/// written, and the cycle's `ReportShown` mark ("shown", R-P7-3 and R-P7-E2) is recorded in the same store call as this record
/// (`IssuedReadinessLog.markShown`). That moment is where the displayed tier is fixed: from then on `ReportStickiness` keeps it on
/// screen, and corrections and engine upgrades only append a `revision` to later reports. Settlement alone does not fix it (a
/// correction before the first drawing replaces the tier without a revision), and a provisional settlement's dashed placeholder has
/// no tier and issues nothing. So the app never revises a shown tier, and there is one record per cycle: what the tier would have
/// been after a later recomputation stays in the report log (`DailyReport.revision`), as it always has.
///
/// **What it holds.** Everything the shown tier was decided from that is known at issue time, compactly: the report that was drawn
/// (its generation time, settlement kind and engine versions), the tier and its display provenance (sustained and daily tiers, the
/// display rule that moved it, the band-unavailable exception, the report's revision, the confidence and haze), the slope's signal
/// (the 7-night ln HRV mean, the SWC band's edges and the position in it, the baseline depth), the night's data quality (coverage,
/// data note kinds), "something's off" and, from the cycle's latest engine output recorded by then, the acute flags. Plus the
/// night source and which HRV the night's reading is (RMSSD, or SDNN on an SDNN-only Watch). Since 2 November 2026 (RD-1, shadow
/// only) also the probability of each tier (`tierProbabilities`), from the band shadow that the same engine run recorded.
///
/// **Immutability:** one append-only `issuedReadiness` event per cycle, never rewritten (`EventLogEntry` is append-only). A store
/// that holds two for a cycle (a backup merged into a store that had its own) keeps the earliest (`uniqueIssues`).
/// **Encoding:** `CanonicalJSON` (sorted keys, seconds since 1970), synthesized `Codable`; nil fields are left out. Fields added
/// later are optional, so older payloads decode, and a missing key means "not recorded", never a default. `recordVersion` changes
/// only when the meaning of an existing field changes. Nothing that draws or tells the person anything reads it
/// (`IssuedReadinessGuardTests` in VitalsCoreTests); it changes no engine output and nothing the app shows.
public struct IssuedReadiness: Sendable, Equatable, Codable {
    /// Event kind (`EventLogEntry.kind`). The detail is `CanonicalJSON` of this type.
    public static let eventKind = "issuedReadiness"
    /// The version this build writes.
    public static let currentRecordVersion = 1

    /// Which HRV the night's own reading is (the rule of `FeatureRow.swcHRV`: the scored recovery's RMSSD when it is positive,
    /// otherwise its SDNN). Raw values are a contract.
    public enum NightHRV: String, Sendable, Codable, CaseIterable {
        case rmssd
        /// An SDNN-only Apple Watch night: the slope reads ln SDNN (lane I T38, ModelEngine 2.16.0).
        case sdnn

        /// The night's HRV from its recovery record; nil without a scored recovery or a positive reading.
        public static func of(_ recovery: RecoveryRecord?) -> NightHRV? {
            guard let recovery, recovery.scoreState.hasScore else { return nil }
            if let rmssd = recovery.hrvRMSSD, rmssd > 0 { return .rmssd }
            if let sdnn = recovery.hrvSDNN, sdnn > 0 { return .sdnn }
            return nil
        }
    }

    /// The acute and band facts of the cycle's latest engine output (`engineRun` event) recorded by the issue time. On the normal
    /// path that is the output the report was built from (the settlement runs the engine just before it builds the report); the
    /// record time is kept so that a reader can check it.
    public struct EngineFacts: Sendable, Equatable, Codable {
        /// When that `engineRun` event was recorded (no later than `IssuedReadiness.issuedAt`).
        public let recordedAt: Date
        public let dayIndex: Int
        public let acute: AcuteVerdict
        public let acuteIsYellow: Bool
        public let cusumIsRed: Bool
        /// The confirmation held without the secondary gate (why a confirmed night was not red).
        public let cusumGateWithheld: Bool
        /// The daily SWC band position (no hysteresis).
        public let band: BandPosition
        /// The sustained band position the tier reads (`StatusItem.tier`); nil in outputs before ModelEngine 2.13.0.
        public let sustainedBand: BandPosition?
        /// The night's effective context labels, in `ContextLabel.allCases` order.
        public let labels: [ContextLabel]

        public init(
            recordedAt: Date, dayIndex: Int, acute: AcuteVerdict, acuteIsYellow: Bool, cusumIsRed: Bool, cusumGateWithheld: Bool,
            band: BandPosition, sustainedBand: BandPosition?, labels: [ContextLabel]
        ) {
            self.recordedAt = recordedAt
            self.dayIndex = dayIndex
            self.acute = acute
            self.acuteIsYellow = acuteIsYellow
            self.cusumIsRed = cusumIsRed
            self.cusumGateWithheld = cusumGateWithheld
            self.band = band
            self.sustainedBand = sustainedBand
            self.labels = labels
        }

        /// The facts of `output`, recorded at `recordedAt`.
        public init(output: DailyEngineOutput, recordedAt: Date) {
            self.init(
                recordedAt: recordedAt, dayIndex: output.dayIndex, acute: output.acute, acuteIsYellow: output.acuteIsYellow,
                cusumIsRed: output.cusumIsRed, cusumGateWithheld: output.cusumGateWithheld, band: output.band,
                sustainedBand: output.sustainedBand, labels: ContextLabel.allCases.filter(output.labels.contains)
            )
        }
    }

    // MARK: - The issue

    public let recordVersion: Int
    public let cycleID: CycleID
    /// The report's night-anchor local day and wake day (`DailyReport.day`, `DailyReport.wakeDay`).
    public let day: LocalDay
    public let wakeDay: LocalDay?
    /// When the tier was first drawn: the scene snapshot's `generatedAt`, which is also the event's record time and the mark's.
    public let issuedAt: Date
    /// The snapshot row's `reason` ("settlement", "postureOrPosition", "session", "exerciseEnd", "ageLine"); nil when not given.
    public let issueTrigger: String?
    /// Where the night came from (`NightSourceTimeline.source(of:)`: an `aw-` cycle is the Apple Watch's).
    public let nightSource: NightSource
    /// Which HRV the night's own reading is (read from the cycle's recovery at issue time); nil without a scored reading.
    public let nightHRV: NightHRV?

    // MARK: - The report that was drawn

    /// `DailyReport.generatedAt` of the report drawn (the mark's `reportGeneratedAt`).
    public let reportGeneratedAt: Date
    public let settlementKind: SettlementKind
    /// The report's engine versions (`versions.action` is empty for a report drawn before its enrichment).
    public let versions: EngineVersions

    // MARK: - The tier shown and its display provenance

    /// The tier drawn (`ReadinessSummary.displayTier`).
    public let displayTier: StatusTier
    /// The engine's sustained tier with the acute rule, before the display rules.
    public let sustainedTier: StatusTier
    /// The daily tier without hysteresis (audit).
    public let rawTier: StatusTier
    /// The display rule that moved the shown tier from the sustained one; nil when it did not.
    public let displayAdjustment: DisplayAdjustment?
    /// Set when the tier was shown without a band position (Insights 1.3.0's exception; `ReadinessSummary.bandUnavailable`).
    public let bandUnavailable: HazeReason?
    public let confidence: ConfidenceLevel?
    public let haze: Haze
    /// The drawn report's own revision (for example an engine upgrade before the first drawing); nil without one.
    public let revision: ReportRevision?

    // MARK: - The slope's signal

    /// The 7-night mean of ln HRV (RMSSD, or SDNN on SDNN-only nights) the band compares.
    public let rolling7Mean: Double?
    /// The SWC band, ln HRV: centre ± SWC (`swc`, `bandCenter`); nil in a report drawn before its explanation (`ReadinessInputs`).
    public let band: ClosedRange<Double>?
    /// (7-night mean − centre) / SWC, clipped to ±3.
    public let bandPosition: Double?
    public let baseline: BaselineDepth

    // MARK: - Data quality and the acute layer

    public let coverage: NightCoverage
    /// The report's data note kinds, in its order.
    public let dataNotes: [DataNoteKind]
    public let offSignal: OffSignalSummary
    /// nil when the store held no decodable `engineRun` for the cycle by the issue time, or it could not be read.
    public let engine: EngineFacts?

    // MARK: - RD-1 (shadow only)

    /// P(tier = k) for the tier shown (`TierProbabilities`), from the `bandUncertainty` event of the engine run behind `engine`.
    /// nil when not recorded: no engine facts, a run that recorded no band shadow (no band position that day, or a run before
    /// RD-1), or a failed read. Added 2 November 2026 as an optional field: records without it encode and decode as before
    /// (`recordVersion` stays 1).
    public let tierProbabilities: TierProbabilities?

    public init(
        recordVersion: Int = IssuedReadiness.currentRecordVersion, cycleID: CycleID, day: LocalDay, wakeDay: LocalDay?,
        issuedAt: Date, issueTrigger: String?, nightSource: NightSource, nightHRV: NightHRV?, reportGeneratedAt: Date,
        settlementKind: SettlementKind, versions: EngineVersions, displayTier: StatusTier, sustainedTier: StatusTier,
        rawTier: StatusTier, displayAdjustment: DisplayAdjustment?, bandUnavailable: HazeReason?, confidence: ConfidenceLevel?,
        haze: Haze, revision: ReportRevision?, rolling7Mean: Double?, band: ClosedRange<Double>?, bandPosition: Double?,
        baseline: BaselineDepth, coverage: NightCoverage, dataNotes: [DataNoteKind], offSignal: OffSignalSummary,
        engine: EngineFacts?, tierProbabilities: TierProbabilities? = nil
    ) {
        self.recordVersion = recordVersion
        self.cycleID = cycleID
        self.day = day
        self.wakeDay = wakeDay
        self.issuedAt = issuedAt
        self.issueTrigger = issueTrigger
        self.nightSource = nightSource
        self.nightHRV = nightHRV
        self.reportGeneratedAt = reportGeneratedAt
        self.settlementKind = settlementKind
        self.versions = versions
        self.displayTier = displayTier
        self.sustainedTier = sustainedTier
        self.rawTier = rawTier
        self.displayAdjustment = displayAdjustment
        self.bandUnavailable = bandUnavailable
        self.confidence = confidence
        self.haze = haze
        self.revision = revision
        self.rolling7Mean = rolling7Mean
        self.band = band
        self.bandPosition = bandPosition
        self.baseline = baseline
        self.coverage = coverage
        self.dataNotes = dataNotes
        self.offSignal = offSignal
        self.engine = engine
        self.tierProbabilities = tierProbabilities
    }

    /// The smallest worthwhile change: half the band's width (ln HRV); nil without a band.
    public var swc: Double? { band.map { ($0.upperBound - $0.lowerBound) / 2 } }

    /// The band's centre (the baseline mean, ln HRV); nil without a band.
    public var bandCenter: Double? { band.map { ($0.lowerBound + $0.upperBound) / 2 } }
}

extension IssuedReadiness {

    /// The record for `report` drawn at `issuedAt`: every report field copied as it is, so the record says exactly what the report
    /// showed. nil when the report has no tier (a full haze: the slope was dashed, nothing was shown). `engine` is the cycle's
    /// latest engine output and its record time; an output of another cycle is not used (no engine facts). `band` is the band
    /// shadow that the same engine run recorded (RD-1); it gives `tierProbabilities` only with engine facts. Pure: the caller reads
    /// the engine output, the band shadow and the night's HRV from the store at issue time.
    public static func issue(
        report: DailyReport, issuedAt: Date, trigger: String?, engine: (output: DailyEngineOutput, recordedAt: Date)?,
        nightHRV: NightHRV?, band: SWCBandUncertainty.Shadow? = nil
    ) -> IssuedReadiness? {
        guard let readiness = report.readiness else { return nil }
        let facts: EngineFacts? = engine.flatMap { engine in
            engine.output.cycleID == report.cycleID ? EngineFacts(output: engine.output, recordedAt: engine.recordedAt) : nil
        }
        let probabilities: TierProbabilities? = band.flatMap { band in
            guard let engine, facts != nil else { return nil }
            return TierProbabilities.make(
                band: band, output: engine.output, confidence: report.confidence, offSignal: report.offSignal.grade,
                shown: readiness.displayTier
            )
        }
        return IssuedReadiness(
            cycleID: report.cycleID, day: report.day, wakeDay: report.wakeDay, issuedAt: issuedAt, issueTrigger: trigger,
            nightSource: NightSourceTimeline.source(of: report.cycleID), nightHRV: nightHRV,
            reportGeneratedAt: report.generatedAt, settlementKind: report.settlementKind, versions: report.versions,
            displayTier: readiness.displayTier, sustainedTier: readiness.sustainedTier, rawTier: readiness.rawTier,
            displayAdjustment: readiness.displayAdjustment, bandUnavailable: readiness.bandUnavailable,
            confidence: report.confidence, haze: report.haze, revision: report.revision,
            rolling7Mean: readiness.rolling7LnRMSSD, band: readiness.band, bandPosition: readiness.bandPosition,
            baseline: report.baseline, coverage: report.coverage, dataNotes: report.dataNotes.map(\.kind),
            offSignal: report.offSignal, engine: facts, tierProbabilities: probabilities
        )
    }

    /// One record per cycle, the earliest issue (ties: the first given), in issue order. A store holds two for a cycle only after a
    /// backup from another store was merged into it; the earlier one is what was shown first.
    public static func uniqueIssues(_ records: [IssuedReadiness]) -> [IssuedReadiness] {
        var seen: Set<CycleID> = []
        return records.enumerated()
            .sorted { ($0.element.issuedAt, $0.offset) < ($1.element.issuedAt, $1.offset) }
            .map(\.element)
            .filter { seen.insert($0.cycleID).inserted }
    }
}
