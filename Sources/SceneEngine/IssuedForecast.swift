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
///
/// **LP6 fields** (30 October 2026; docs/plans/2026-10-22-lp6-calibration-trial-protocol.md section 11, "LP3 must provide"): the full
/// issue-time `forecastInputs` and when they were available, the F0-fixed forecast under the reference parameters
/// (`referenceForecast`), the issue trigger, and the shadow block (`shadowForecasts`, five C1 entries per record). All are optional
/// and absent from records written before them: a missing key means "not recorded", never a default. Nothing that draws reads them:
/// the app, the widget, the Live Activity, the readouts and notifications draw from the scene snapshot, which is written before the
/// record and does not depend on it (`ShadowForecastGuardTests` in VitalsCoreTests checks the sources).
///
/// **Stored form** (31 October 2026): a record holds `forecastInputs` in memory, but the recorder stores the sleep episodes of those
/// inputs once per distinct set, as an `IssuedForecast.SleepHistory` event, and the record names them by digest
/// (`sharedSleepInputs`, `storageForm()`). Readers make the record whole again before using it (`resolvingSleepHistory`), which gives
/// back the record as issued, equal and with the same canonical bytes. Records written before that keep their inputs embedded and
/// are read as they are.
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
    /// The personal forecast parameters the snapshot used (the production parameter snapshot behind F0-display).
    public let parameters: ForecastParameters
    public let inputs: Inputs
    /// LP6: the complete `ForecastInputs` the snapshot's timeline was computed with, so every band in this record can be recomputed
    /// bit for bit (`weather(at:inputs:parameters:)`). nil in records written before LP6.
    public let forecastInputs: ForecastInputs?
    /// LP6: an upper bound on when every input in `forecastInputs` was available. The refresh that wrote the snapshot read them all
    /// (store, live HealthKit queries, saved app state; LP3 plan section 2), so on the data path this is `issuedAt`, the read time;
    /// daytime-sleep episodes also carry their own `availableAt` (LP1). nil in records written before LP6.
    public let inputsAvailableAt: Date?
    /// LP6 F0-fixed: the same trajectory and classifier under the reference parameters (protocol section 5). nil in records written
    /// before LP6.
    public let referenceForecast: ReferenceForecast?
    /// LP6: what made the app write the snapshot that issued this record: the snapshot row's `reason` ("settlement",
    /// "postureOrPosition", "session", "exerciseEnd", "ageLine"; protocol section 11, LP3 item 3). nil in records written before LP6.
    public let issueTrigger: String?
    /// LP6 shadow block: predictions of candidates that are never shown, saved at issue time (protocol sections 6 and 10). Several
    /// entries per record; in this trial the five C1 entries, in `SceneConstants.Forecast.PersonalOffset.candidates` order. nil when
    /// none was computed: records written before LP6, or a record without `forecastInputs`.
    public let shadowForecasts: [ShadowForecast]?
    /// Stored form only (31 October 2026): `forecastInputs` without its sleep episodes, which are stored once in the
    /// `IssuedForecast.SleepHistory` this names by digest. Set exactly when `forecastInputs` is nil in a record that had inputs at
    /// issue; nil in memory (`resolvingSleepHistory`) and in records that embed their inputs (written before 31 October 2026, or
    /// when the history could not be stored).
    public let sharedSleepInputs: SharedSleepInputs?

    public init(
        issuedAt: Date, issueSlot: Int, targetTime: Date, horizon: TimeInterval, responseWindow: TimeInterval, outcome: Outcome,
        predictedWeather: Weather, predictedBand: ForecastRatingBand, shownWeather: Weather, resistanceAtIssue: Double,
        resistanceAtTarget: Double, sceneVersion: String, parameters: ForecastParameters, inputs: Inputs,
        forecastInputs: ForecastInputs? = nil, inputsAvailableAt: Date? = nil, referenceForecast: ReferenceForecast? = nil,
        issueTrigger: String? = nil, shadowForecasts: [ShadowForecast]? = nil, sharedSleepInputs: SharedSleepInputs? = nil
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
        self.forecastInputs = forecastInputs
        self.inputsAvailableAt = inputsAvailableAt
        self.referenceForecast = referenceForecast
        self.issueTrigger = issueTrigger
        self.shadowForecasts = shadowForecasts
        self.sharedSleepInputs = sharedSleepInputs
    }

    /// This record with its issue-time inputs held either whole (`forecastInputs`) or split (`sharedSleepInputs`), every other field
    /// kept (`storageForm()`, `resolvingSleepHistory`).
    func replacingInputs(forecastInputs: ForecastInputs?, sharedSleepInputs: SharedSleepInputs?) -> IssuedForecast {
        IssuedForecast(
            issuedAt: issuedAt, issueSlot: issueSlot, targetTime: targetTime, horizon: horizon, responseWindow: responseWindow,
            outcome: outcome, predictedWeather: predictedWeather, predictedBand: predictedBand, shownWeather: shownWeather,
            resistanceAtIssue: resistanceAtIssue, resistanceAtTarget: resistanceAtTarget, sceneVersion: sceneVersion,
            parameters: parameters, inputs: inputs, forecastInputs: forecastInputs, inputsAvailableAt: inputsAvailableAt,
            referenceForecast: referenceForecast, issueTrigger: issueTrigger, shadowForecasts: shadowForecasts,
            sharedSleepInputs: sharedSleepInputs
        )
    }
}

extension IssuedForecast {

    /// F0-fixed (LP6 protocol section 4): the weather the production trajectory and classifier give at `targetTime` with every
    /// parameter at the reference (section 5), and R(target) under those parameters. The parameters are stored so that the record
    /// names the reference it was computed with.
    public struct ReferenceForecast: Sendable, Equatable, Codable {
        /// The reference parameters (`IssuedForecast.referenceParameters`: the specification's initial values).
        public let parameters: ForecastParameters
        public let weather: Weather
        /// `ForecastRatingBand(weather: weather)`.
        public let band: ForecastRatingBand
        /// R(target) under `parameters` (a diagnostic; the band is what is scored).
        public let resistanceAtTarget: Double

        public init(parameters: ForecastParameters, weather: Weather, band: ForecastRatingBand, resistanceAtTarget: Double) {
            self.parameters = parameters
            self.weather = weather
            self.band = band
            self.resistanceAtTarget = resistanceAtTarget
        }

        /// Whether `recomputed` (from the stored record) reproduces this stored value: the same parameters, weather and band
        /// exactly, R(target) within `IssuedForecast.referenceResistanceTolerance` (the stored instants' JSON round trip can move
        /// it by a few ulps; see there).
        public func isReproduced(by recomputed: ReferenceForecast?) -> Bool {
            guard let recomputed else { return false }
            return recomputed.parameters == parameters && recomputed.weather == weather && recomputed.band == band
                && abs(recomputed.resistanceAtTarget - resistanceAtTarget) <= IssuedForecast.referenceResistanceTolerance
        }
    }

    /// One entry of the shadow block, `[candidateID, version, band, auxiliary]` (LP6 protocol section 11, LP3 item 1): a candidate's
    /// prediction for `targetTime`, made at issue time from inputs available then. Never shown; display code never reads it.
    public struct ShadowForecast: Sendable, Equatable, Codable {
        /// For example "C1-λ0.25".
        public let candidateID: String
        /// The candidate implementation's version (`SceneConstants.Forecast.PersonalOffset.candidateVersion` for C1).
        public let version: String
        public let weather: Weather
        /// `ForecastRatingBand(weather: weather)`: the prediction that is scored.
        public let band: ForecastRatingBand
        public let auxiliary: Auxiliary

        public init(candidateID: String, version: String, weather: Weather, band: ForecastRatingBand, auxiliary: Auxiliary) {
            self.candidateID = candidateID
            self.version = version
            self.weather = weather
            self.band = band
            self.auxiliary = auxiliary
        }

        /// Candidate-specific values, one optional member per candidate family. A family added later adds its own optional member;
        /// a build that does not know it decodes the entry without it.
        public struct Auxiliary: Sendable, Equatable, Codable {
            /// C1 (`PersonalOffsetCalibration`).
            public let personalOffset: PersonalOffset?

            public init(personalOffset: PersonalOffset?) {
                self.personalOffset = personalOffset
            }
        }

        /// What a C1 entry was computed with (protocol section 6: band, δ, λ, training count and fallback reason).
        public struct PersonalOffset: Sendable, Equatable, Codable {
            /// The penalty weight λ, in errors per grid step squared.
            public let lambda: Double
            /// k, with δ = k · 0.02.
            public let deltaSteps: Int
            /// δ, quantized like the calibrator's grid points (k = 3 gives the literal 0.06).
            public let delta: Double
            /// θ₀ + δ, the threshold the band was classified with.
            public let theta: Double
            /// The week's estimation cutoff (Monday 00:00 local: in the device's zone at issue since candidate version 1.1.0, under
            /// the issue-time UTC offset before): only answers available before it trained this δ.
            public let estimationCutoff: Date
            /// Matched pairs the objective summed over.
            public let trainingCount: Int
            /// Matched pairs left out because their record has no stored issue-time inputs (written before LP6).
            public let pairsWithoutInputs: Int
            /// Why this entry fell back to F0-fixed (δ = 0); nil when δ was estimated, including δ = 0 for lack of data.
            public let fallback: Fallback?

            public init(
                lambda: Double, deltaSteps: Int, delta: Double, theta: Double, estimationCutoff: Date, trainingCount: Int,
                pairsWithoutInputs: Int, fallback: Fallback?
            ) {
                self.lambda = lambda
                self.deltaSteps = deltaSteps
                self.delta = delta
                self.theta = theta
                self.estimationCutoff = estimationCutoff
                self.trainingCount = trainingCount
                self.pairsWithoutInputs = pairsWithoutInputs
                self.fallback = fallback
            }
        }

        /// Fallback reasons (protocol section 14). Cases are only ever added.
        public enum Fallback: String, Sendable, Codable, CaseIterable {
            /// The stored answers or records could not be read, so no δ was estimated: δ = 0 and the F0-fixed band.
            case trainingDataUnavailable
        }
    }
}
