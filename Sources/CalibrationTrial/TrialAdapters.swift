import Foundation
import Insights
import SceneEngine
import VitalsCore

/// The only place that knows the stored payloads: SceneEngine's `IssuedForecast` (LP3 record with the LP6 fields), Insights'
/// `FeelCheckIn` (the energy answer) and `ForecastCalibrationRun`, and how they sit in the event table. Everything else in the
/// analysis reads the neutral `Trial…` types. A change to the stored payloads is made here (`answer(_:)`, `decode(events:)`): the
/// check-in's question and exposure and the records' shared sleep history were taken in on 31 October 2026.
public enum TrialAdapters {

    // MARK: - Records

    public static func band(_ band: ForecastRatingBand) -> TrialBand {
        switch band {
        case .low: .low
        case .mid: .mid
        case .high: .high
        }
    }

    /// A stored record as the analysis reads it. `nightSource` is the night source in effect at its issue time ("whoop" or
    /// "appleWatch"; nil when unknown). Ties between equal issue times go to the smaller canonical encoding, as on the device.
    public static func record(_ forecast: IssuedForecast, nightSource: String?) -> TrialRecord {
        TrialRecord(
            id: forecast.recordID, issuedAt: forecast.issuedAt, targetTime: forecast.targetTime, horizon: forecast.horizon,
            timezoneOffset: forecast.inputs.timezoneOffset, sceneVersion: forecast.sceneVersion, display: band(forecast.predictedBand),
            fixed: forecast.referenceForecast.map { band($0.band) }, hasInputs: forecast.forecastInputs != nil,
            entries: forecast.shadowForecasts.map { $0.compactMap(entry) }, nightSource: nightSource,
            tieKey: Array((try? CanonicalJSON.encode(forecast)) ?? Data())
        )
    }

    /// The cutoff a record's C1 entries were estimated at, from the one they store, by the rule offline recomputation applies on
    /// the device's side (`PersonalOffsetCalibration.estimationCutoff(stored:issuedAt:timezoneOffset:)`): `stored` when it is at or
    /// before the issue and within `storedCutoffSlack` (three hours) of Monday 00:00 under the issue-time offset, else that Monday
    /// 00:00. `TrialRecord.estimationCutoff` reads every stored cutoff through it, so the analysis and the recomputation accept the
    /// same cutoffs.
    static func acceptedCutoff(stored: Date?, issuedAt: Date, timezoneOffset: TimeInterval) -> Date {
        PersonalOffsetCalibration.estimationCutoff(stored: stored, issuedAt: issuedAt, timezoneOffset: timezoneOffset)
    }

    /// A C1 entry of the shadow block; nil for an entry of another candidate family.
    public static func entry(_ shadow: IssuedForecast.ShadowForecast) -> TrialEntry? {
        guard let details = shadow.auxiliary.personalOffset else { return nil }
        return TrialEntry(
            candidateID: shadow.candidateID, lambda: details.lambda, band: band(shadow.band), deltaSteps: details.deltaSteps,
            cutoff: details.estimationCutoff, trainingCount: details.trainingCount, fallback: details.fallback?.rawValue,
            version: shadow.version
        )
    }

    // MARK: - Answers

    /// A check-in's explicit energy answer; nil without one (feeling-only check-ins are not outcomes). A check-in is stored when it
    /// is answered, so it was available at its own time (as `PersonalOffsetShadow` assumes on the device). Its entry surface, the
    /// energy question's id and version (`"checkIn.energy@v1"`) and the sky Home drew when the check-in opened (LP2 items 1 and 3,
    /// recorded since 31 October 2026) come from the payload; older check-ins have none of the last two, so they are nil.
    public static func answer(_ checkIn: FeelCheckIn) -> TrialAnswer? {
        guard let energy = checkIn.energy else { return nil }
        return TrialAnswer(
            id: checkIn.id, observedAt: checkIn.recordedAt, availableAt: checkIn.recordedAt, timezoneOffset: checkIn.timezoneOffset,
            energy: energy, surface: checkIn.entry.rawValue, exposure: checkIn.exposure.map(exposure),
            question: checkIn.energyQuestion.map { "\($0.id)@v\($0.version)" }
        )
    }

    /// The sky a check-in's exposure records, as the forecast band it draws (`ForecastRatingBand(weather:)`); a blank sky is `.noSky`.
    public static func exposure(_ exposure: CheckInExposure) -> TrialExposure {
        guard let sky = exposure.sky, let weather = Weather(rawValue: sky.rawValue) else { return .noSky }
        return .sky(band(ForecastRatingBand(weather: weather)))
    }

    public static func calibratorRun(_ run: ForecastCalibrationRun) -> TrialCalibratorRun {
        TrialCalibratorRun(ranAt: run.ranAt, moved: run.from != run.to)
    }

    // MARK: - Event table

    /// The decoded payloads of an event table (a store's or an export's).
    public struct Payloads: Sendable {
        public var forecasts: [IssuedForecast] = []
        public var checkIns: [FeelCheckIn] = []
        public var calibratorRuns: [ForecastCalibrationRun] = []
        public var nightSourceSwitches: [NightSourceSwitch] = []
        /// When each issued-forecast record and check-in that could not be decoded was recorded (the event table's time).
        public var decodingFailureTimes: [Date] = []

        public var decodingFailures: Int { decodingFailureTimes.count }

        public init() {}
    }

    /// The event kind of the night-source switches (`EventLogEntry.nightSourceSwitchKind`; Storage is not a dependency).
    public static let nightSourceSwitchKind = "nightSourceSwitch"

    /// Decodes the events the analysis needs, in the given order: issued forecasts and check-ins (`CanonicalJSON`), calibrator runs
    /// (`CanonicalJSON`) and night-source switches (plain `JSONDecoder`, as `VitalsStore` writes them). Records stored with a shared
    /// sleep history (`IssuedForecast.SleepHistory`, 31 October 2026) are made whole first, as the device reads them, so their inputs
    /// and their tie key are the record as issued. `recordedAt` is the event table's time; it is kept for the events that cannot be
    /// decoded, which the development report counts by period.
    public static func decode(events: [(kind: String, detail: Data, recordedAt: Date)]) -> Payloads {
        var payloads = Payloads()
        var histories: [IssuedForecast.SleepHistory] = []
        for event in events {
            switch event.kind {
            case IssuedForecast.SleepHistory.eventKind:
                if let history = try? CanonicalJSON.decode(IssuedForecast.SleepHistory.self, from: event.detail) { histories.append(history) }
            case IssuedForecast.eventKind:
                if let forecast = try? CanonicalJSON.decode(IssuedForecast.self, from: event.detail) {
                    payloads.forecasts.append(forecast)
                } else {
                    payloads.decodingFailureTimes.append(event.recordedAt)
                }
            case FeelCheckIn.eventKind:
                if let checkIn = try? CanonicalJSON.decode(FeelCheckIn.self, from: event.detail) {
                    payloads.checkIns.append(checkIn)
                } else {
                    payloads.decodingFailureTimes.append(event.recordedAt)
                }
            case ForecastCalibrationRun.eventKind:
                if let run = try? CanonicalJSON.decode(ForecastCalibrationRun.self, from: event.detail) { payloads.calibratorRuns.append(run) }
            case nightSourceSwitchKind:
                if let change = try? JSONDecoder().decode(NightSourceSwitch.self, from: event.detail) { payloads.nightSourceSwitches.append(change) }
            default:
                continue
            }
        }
        payloads.forecasts = IssuedForecast.resolvingSleepHistories(payloads.forecasts, histories: histories)
        return payloads
    }

    /// The night source in effect at an instant: the switch timeline when the person ever switched (`NightSourceTimeline`), else the
    /// source of the latest night that started at or before it (`nights`: start and source, any order); nil before the first night.
    public static func nightSource(
        timeline: NightSourceTimeline, nights: [(start: Date, source: NightSource)]
    ) -> @Sendable (Date) -> NightSource? {
        let sorted = nights.sorted { ($0.start, $0.source.rawValue) < ($1.start, $1.source.rawValue) }
        return { date in
            if let switched = timeline.source(at: date) { return switched }
            return sorted.last { $0.start <= date }?.source
        }
    }

    /// One participant from decoded payloads. `nightSource` gives the source in effect at a record's issue time.
    public static func participant(
        studyID: String, enrolledAt: Date, payloads: Payloads, source: String, nightSource: (Date) -> NightSource?
    ) -> TrialParticipantData {
        TrialParticipantData(
            studyID: studyID, enrolledAt: enrolledAt,
            records: payloads.forecasts.map { record($0, nightSource: nightSource($0.issuedAt)?.rawValue) },
            answers: payloads.checkIns.compactMap(answer), calibratorRuns: payloads.calibratorRuns.map(calibratorRun),
            decodingFailureTimes: payloads.decodingFailureTimes, source: source
        )
    }
}
