import Foundation

/// One energy forecast as it was issued, saved before its outcome exists (LP3; preregistration
/// docs/plans/2026-10-22-lp3-issued-forecast-evaluation.md).
///
/// The prediction is the sky category the just-written scene snapshot shows at `targetTime`, exactly as the app, the widget, and the
/// Live Activity would show it, mapped to a three-level band by R-P7-32 (rain = low, cloudy = mid, clear = high). The model gives no
/// probabilities, so none are stored. `resistanceAtIssue` / `resistanceAtTarget` are the model's own continuous values, kept as
/// diagnostics for later candidates; the pilot scores only the band.
///
/// **Immutability:** the app appends one `issuedForecast` event per 30-minute slot and never rewrites it (`EventLogEntry` is
/// append-only). Later imports, recalibration, or engine upgrades issue new records for later slots; they never change this one.
/// **Encoding:** synthesized `Codable`; fields added later must be optional so that old payloads still decode.
public struct IssuedForecast: Sendable, Equatable, Codable {
    /// Event kind (`EventLogEntry.kind`). The detail is `CanonicalJSON` of this type.
    public static let eventKind = "issuedForecast"

    /// What the forecast claims to predict. New cases may be added; existing raw values never change.
    public enum Outcome: String, Sendable, Codable, CaseIterable {
        /// The explicit 1–5 energy answer of a check-in (not the feeling, not a session rating).
        case explicitEnergyResponse
    }

    /// Where the forecast's wake time came from (`ForecastInputs.wakeTime`).
    public enum WakeSource: String, Sendable, Codable, CaseIterable {
        /// This morning's main sleep record.
        case mainSleep
        /// The first Apple Watch heart-rate sample of the day (no main sleep record).
        case firstHeartRate
        /// Neither was available; the scene used the local 06:00 fallback so the sky is not blank.
        case clockFallback
    }

    /// A compact description of the forecast inputs available at issue time. All were read during the refresh that wrote the
    /// snapshot: from the store (sleep episodes, settlement, WHOOP workouts), from live HealthKit queries (heart-rate buckets for
    /// the first-heart-rate wake, Apple workouts), or from the app's saved activity-recognition and calibration state
    /// (preregistration section 2).
    public struct Inputs: Sendable, Equatable, Codable {
        public let wakeTime: Date
        public let wakeSource: WakeSource
        public let usesSteadyStateStart: Bool
        public let habitualWakeSecondsOfDay: TimeInterval
        public let timezoneOffset: TimeInterval
        public let lastWorkoutEnd: Date?
        public let lastWorkoutIntensity: WorkoutIntensity?
        public let travel: CircadianTravel?
        /// S at wake (`TwoProcessModel.homeostaticAtWake`) under the parameters in use.
        public let homeostaticAtWake: Double
        /// Sleep episodes handed to the model (main sleeps and naps, all ages).
        public let sleepEpisodeCount: Int
        /// The latest end among episodes that had ended by the issue time; nil without any.
        public let latestSleepEnd: Date?
        /// The daytime sleeps the forecast used (SceneEngine 3.8.0, LP1): the canonical intervals of `ForecastInputs.daytimeSleep`
        /// (`DaytimeSleep.knownIntervals`), that is nap records that ended after the wake and by the issue time and were available
        /// by then, clipped at the wake, overlapping or touching ones merged. 0 without daytime sleep. The key predates LP1's
        /// integration; it was redefined before any record was stored (LP3 plan amendment of 23 October 2026).
        public let sleepEpisodesAfterWake: Int
        /// The end of the latest of those daytime sleeps; nil without any. Optional and added at LP1's integration, so a payload
        /// without the key decodes nil.
        public let latestDaytimeSleepEnd: Date?

        public init(
            wakeTime: Date, wakeSource: WakeSource, usesSteadyStateStart: Bool, habitualWakeSecondsOfDay: TimeInterval,
            timezoneOffset: TimeInterval, lastWorkoutEnd: Date?, lastWorkoutIntensity: WorkoutIntensity?, travel: CircadianTravel?,
            homeostaticAtWake: Double, sleepEpisodeCount: Int, latestSleepEnd: Date?, sleepEpisodesAfterWake: Int,
            latestDaytimeSleepEnd: Date? = nil
        ) {
            self.wakeTime = wakeTime
            self.wakeSource = wakeSource
            self.usesSteadyStateStart = usesSteadyStateStart
            self.habitualWakeSecondsOfDay = habitualWakeSecondsOfDay
            self.timezoneOffset = timezoneOffset
            self.lastWorkoutEnd = lastWorkoutEnd
            self.lastWorkoutIntensity = lastWorkoutIntensity
            self.travel = travel
            self.homeostaticAtWake = homeostaticAtWake
            self.sleepEpisodeCount = sleepEpisodeCount
            self.latestSleepEnd = latestSleepEnd
            self.sleepEpisodesAfterWake = sleepEpisodesAfterWake
            self.latestDaytimeSleepEnd = latestDaytimeSleepEnd
        }
    }

    /// The scene snapshot's `generatedAt`.
    public let issuedAt: Date
    /// floor(Unix seconds of `issuedAt` / `issueInterval`).
    public let issueSlot: Int
    /// `issuedAt + horizon`.
    public let targetTime: Date
    /// Seconds (pilot: 3,600).
    public let horizon: TimeInterval
    /// Half-width of the response window around `targetTime`, seconds (pilot: 900).
    public let responseWindow: TimeInterval
    public let outcome: Outcome
    /// The sky the snapshot shows at `targetTime`.
    public let predictedWeather: Weather
    /// `ForecastRatingBand(weather: predictedWeather)`, stored so the mapping in use is part of the record.
    public let predictedBand: ForecastRatingBand
    /// The sky shown at `issuedAt` (exposure context: what the person could see when the forecast was issued).
    public let shownWeather: Weather
    public let resistanceAtIssue: Double
    public let resistanceAtTarget: Double
    public let sceneVersion: String
    /// The personal forecast parameters the snapshot used.
    public let parameters: ForecastParameters
    public let inputs: Inputs

    public init(
        issuedAt: Date, issueSlot: Int, targetTime: Date, horizon: TimeInterval, responseWindow: TimeInterval, outcome: Outcome,
        predictedWeather: Weather, predictedBand: ForecastRatingBand, shownWeather: Weather, resistanceAtIssue: Double,
        resistanceAtTarget: Double, sceneVersion: String, parameters: ForecastParameters, inputs: Inputs
    ) {
        self.issuedAt = issuedAt
        self.issueSlot = issueSlot
        self.targetTime = targetTime
        self.horizon = horizon
        self.responseWindow = responseWindow
        self.outcome = outcome
        self.predictedWeather = predictedWeather
        self.predictedBand = predictedBand
        self.shownWeather = shownWeather
        self.resistanceAtIssue = resistanceAtIssue
        self.resistanceAtTarget = resistanceAtTarget
        self.sceneVersion = sceneVersion
        self.parameters = parameters
        self.inputs = inputs
    }
}
