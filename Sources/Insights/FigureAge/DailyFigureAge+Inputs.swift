import Foundation
import ModelEngine
import VitalsCore

extension DailyFigureAge {

    /// One morning's inputs: everything the score reads, from one day of the engine's output and the previous day's steps. Every
    /// z is the engine's own, against the person's own normal; nil means no reading. A value that is not finite counts as no
    /// reading.
    public struct Inputs: Sendable, Equatable {
        /// Lagged robust baseline z of last night's ln RMSSD (nil on SDNN-only watches, in the cold start, or without a reading).
        public var hrvZ: Double?
        /// Lagged robust baseline z of last night's sleeping heart rate.
        public var rhrZ: Double?
        /// Lagged robust baseline z of last night's breathing rate.
        public var respiratoryZ: Double?
        /// Standardized innovation of last night's total sleep time against the person's own usual (clipped ±3 by the engine).
        public var sleepDurationZ: Double?
        /// Standardized innovation of last night's sleep onset (positive = later than usual).
        public var sleepOnsetZ: Double?
        /// Standardized innovation of yesterday's steps (the previous day's row).
        public var stepsZ: Double?
        /// The night's own labels as the engine had them that day (`DailyEngineOutput.labels`).
        public var labels: Set<ContextLabel>
        public var acuteIsYellow: Bool
        /// A confirmed red night in the last seven nights, today included (the report's "likely" period).
        public var recentRed: Bool

        public init(
            hrvZ: Double? = nil, rhrZ: Double? = nil, respiratoryZ: Double? = nil, sleepDurationZ: Double? = nil,
            sleepOnsetZ: Double? = nil, stepsZ: Double? = nil, labels: Set<ContextLabel> = [], acuteIsYellow: Bool = false,
            recentRed: Bool = false
        ) {
            self.hrvZ = hrvZ
            self.rhrZ = rhrZ
            self.respiratoryZ = respiratoryZ
            self.sleepDurationZ = sleepDurationZ
            self.sleepOnsetZ = sleepOnsetZ
            self.stepsZ = stepsZ
            self.labels = labels
            self.acuteIsYellow = acuteIsYellow
            self.recentRed = recentRed
        }
    }

    /// One day's engine facts, before they are read as a morning: the night's z's and innovations, the row's own daytime steps
    /// innovation (which is "yesterday's steps" for the next morning), the night's labels and the acute flags.
    public struct Night: Sendable, Equatable {
        /// The day index (`DailyEngineOutput.dayIndex`, or the replay lab's calendar night).
        public var day: Int
        public var hrvZ: Double?
        public var rhrZ: Double?
        public var respiratoryZ: Double?
        public var sleepDurationZ: Double?
        public var sleepOnsetZ: Double?
        /// The steps innovation of this row's own daytime (the day after the night).
        public var stepsZ: Double?
        public var labels: Set<ContextLabel>
        public var acuteIsYellow: Bool
        public var cusumIsRed: Bool

        public init(
            day: Int, hrvZ: Double? = nil, rhrZ: Double? = nil, respiratoryZ: Double? = nil, sleepDurationZ: Double? = nil,
            sleepOnsetZ: Double? = nil, stepsZ: Double? = nil, labels: Set<ContextLabel> = [], acuteIsYellow: Bool = false,
            cusumIsRed: Bool = false
        ) {
            self.day = day
            self.hrvZ = hrvZ
            self.rhrZ = rhrZ
            self.respiratoryZ = respiratoryZ
            self.sleepDurationZ = sleepDurationZ
            self.sleepOnsetZ = sleepOnsetZ
            self.stepsZ = stepsZ
            self.labels = labels
            self.acuteIsYellow = acuteIsYellow
            self.cusumIsRed = cusumIsRed
        }

        /// The facts of one stored or replayed engine output: `baselineZ` of ln RMSSD, sleeping heart rate and breathing rate, the
        /// standardized innovations of total sleep time, sleep onset and steps, the night's own labels and the acute flags.
        public init(output: DailyEngineOutput) {
            self.init(
                day: output.dayIndex, hrvZ: output.baselineZ[.lnRMSSD], rhrZ: output.baselineZ[.sleepRHR],
                respiratoryZ: output.baselineZ[.respiratoryRate],
                sleepDurationZ: output.features[.totalSleepTime]?.standardizedInnovation,
                sleepOnsetZ: output.features[.sleepOnsetShift]?.standardizedInnovation,
                stepsZ: output.features[.steps]?.standardizedInnovation, labels: output.labels,
                acuteIsYellow: output.acuteIsYellow, cusumIsRed: output.cusumIsRed
            )
        }
    }

    /// One morning: its day and its inputs.
    public struct Morning: Sendable, Equatable {
        public var day: Int
        public var inputs: Inputs

        public init(day: Int, inputs: Inputs) {
            self.day = day
            self.inputs = inputs
        }
    }

    /// The mornings of `nights`, in day order: one per day (a repeated day keeps its first night), each with yesterday's steps from
    /// the previous day's night (nil when that day has none) and the seven-night red window (a red night on any of the last seven
    /// days, today included). The same reading for the app, lr-inspect and the replay lab.
    public static func mornings(_ nights: [Night]) -> [Morning] {
        var byDay: [Int: Night] = [:]
        for night in nights where byDay[night.day] == nil {
            byDay[night.day] = night
        }
        var redDays: [Int] = []
        var result: [Morning] = []
        for day in byDay.keys.sorted() {
            guard let night = byDay[day] else { continue }
            if night.cusumIsRed { redDays.append(day) }
            let recentRed = redDays.contains { $0 >= day - (Constants.redWindowNights - 1) && $0 <= day }
            let inputs = Inputs(
                hrvZ: night.hrvZ, rhrZ: night.rhrZ, respiratoryZ: night.respiratoryZ, sleepDurationZ: night.sleepDurationZ,
                sleepOnsetZ: night.sleepOnsetZ, stepsZ: byDay[day - 1]?.stepsZ, labels: night.labels,
                acuteIsYellow: night.acuteIsYellow, recentRed: recentRed
            )
            result.append(Morning(day: day, inputs: inputs))
        }
        return result
    }
}
