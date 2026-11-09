import Foundation
import ModelEngine

/// RD-2's counts for one panel (`LevelShiftEvaluation`): the shadow detector's alarms on the null runs, and per injected step the
/// detector's and production's response. Lists (delays) are concatenated in (seed, user) order, so a sum is deterministic.
public struct LevelShiftTally: Sendable, Equatable {

    /// The people a null rate is read over.
    public enum Group: Hashable, Sendable, Comparable {
        case all
        case record(CycleRecordStatus)
        case device(AppleDeviceClass)

        private var order: (Int, Int) {
            switch self {
            case .all: (0, 0)
            case .record(let status): (1, CycleRecordStatus.allCases.firstIndex(of: status) ?? 0)
            case .device(let device): (2, AppleDeviceClass.allCases.firstIndex(of: device) ?? 0)
            }
        }

        public static func < (lhs: Group, rhs: Group) -> Bool { lhs.order < rhs.order }
    }

    /// Null alarms in one group.
    public struct NullRate: Sendable, Equatable {
        public var people = 0
        public var peopleWithAlarm = 0
        /// Rows on which the series' detector was running (after warm-up).
        public var runningNights = 0
        public var alarms = 0
        /// |Δ| of the alarms over the reference spread σ.
        public var shiftsInSDs: [Double] = []
        /// Look-alikes: rows of the alarms' new segments (ĉ…alarm) and of all running rows, and of them those with drinking in the
        /// life plan or a TRAINING label.
        public var alarmSegmentNights = 0
        public var alarmSegmentDrinkingNights = 0
        public var alarmSegmentTrainingNights = 0
        public var drinkingNights = 0
        public var trainingNights = 0

        public init() {}

        public static func + (lhs: NullRate, rhs: NullRate) -> NullRate {
            var sum = lhs
            sum.people += rhs.people
            sum.peopleWithAlarm += rhs.peopleWithAlarm
            sum.runningNights += rhs.runningNights
            sum.alarms += rhs.alarms
            sum.shiftsInSDs += rhs.shiftsInSDs
            sum.alarmSegmentNights += rhs.alarmSegmentNights
            sum.alarmSegmentDrinkingNights += rhs.alarmSegmentDrinkingNights
            sum.alarmSegmentTrainingNights += rhs.alarmSegmentTrainingNights
            sum.drinkingNights += rhs.drinkingNights
            sum.trainingNights += rhs.trainingNights
            return sum
        }

        /// Alarms per person-year of running nights.
        public var perPersonYear: Double? {
            runningNights > 0 ? Double(alarms) / (Double(runningNights) / 365.25) : nil
        }
    }

    /// The people an injection's counts are read over: everyone, or by the Apple Watch's HRV construct.
    public enum Stratum: String, Hashable, Sendable, CaseIterable, Comparable {
        case all
        /// Series 12 / Ultra 4: ln RMSSD reaches the DLM and the long-term layer.
        case rmssd
        /// Series 8–11, Ultra 1–3, SE: ln SDNN reaches the band only.
        case sdnnOnly

        public static func < (lhs: Stratum, rhs: Stratum) -> Bool {
            (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
        }
    }

    /// One injection in one stratum.
    public struct Response: Sendable, Equatable {
        public var people = 0
        // The shadow detector.
        public var detected = 0
        /// Nights from the start to the alarm.
        public var delays: [Int] = []
        /// ĉ's night minus the start night.
        public var startErrors: [Int] = []
        /// The same rule on the person's null run at the same start (the chance level).
        public var chance = 0
        // Production's long-term layer.
        public var longTermCaught = 0
        public var longTermDelays: [Int] = []
        public var longTermChance = 0
        // Both, per person.
        public var bothCaught = 0
        public var detectorEarlier = 0
        public var longTermEarlier = 0
        public var detectorOnly = 0
        public var longTermOnly = 0
        // Production during the transition (`LevelShiftInjection.transitionNights` after the start).
        public var transitionNights = 0
        /// Nights whose sustained band position differs from the null run's, and of them those on the step's side.
        public var tierNightsChanged = 0
        public var tierNightsTowardStep = 0
        public var peopleWithTierChange = 0
        public var injectedRedNights = 0
        public var nullRedNights = 0
        public var injectedYellowNights = 0
        public var nullYellowNights = 0
        public var injectedWithheldNights = 0
        public var nullWithheldNights = 0

        public init() {}

        public static func + (lhs: Response, rhs: Response) -> Response {
            var sum = lhs
            sum.people += rhs.people
            sum.detected += rhs.detected
            sum.delays += rhs.delays
            sum.startErrors += rhs.startErrors
            sum.chance += rhs.chance
            sum.longTermCaught += rhs.longTermCaught
            sum.longTermDelays += rhs.longTermDelays
            sum.longTermChance += rhs.longTermChance
            sum.bothCaught += rhs.bothCaught
            sum.detectorEarlier += rhs.detectorEarlier
            sum.longTermEarlier += rhs.longTermEarlier
            sum.detectorOnly += rhs.detectorOnly
            sum.longTermOnly += rhs.longTermOnly
            sum.transitionNights += rhs.transitionNights
            sum.tierNightsChanged += rhs.tierNightsChanged
            sum.tierNightsTowardStep += rhs.tierNightsTowardStep
            sum.peopleWithTierChange += rhs.peopleWithTierChange
            sum.injectedRedNights += rhs.injectedRedNights
            sum.nullRedNights += rhs.nullRedNights
            sum.injectedYellowNights += rhs.injectedYellowNights
            sum.nullYellowNights += rhs.nullYellowNights
            sum.injectedWithheldNights += rhs.injectedWithheldNights
            sum.nullWithheldNights += rhs.nullWithheldNights
            return sum
        }
    }

    public var null: [LevelShiftShadow.Series: [Group: NullRate]] = [:]
    public var responses: [LevelShiftInjection: [Stratum: Response]] = [:]

    public init() {}

    public static func + (lhs: LevelShiftTally, rhs: LevelShiftTally) -> LevelShiftTally {
        var sum = lhs
        for (series, groups) in rhs.null {
            for (group, rate) in groups {
                sum.null[series, default: [:]][group] = (sum.null[series]?[group] ?? NullRate()) + rate
            }
        }
        for (injection, strata) in rhs.responses {
            for (stratum, response) in strata {
                sum.responses[injection, default: [:]][stratum] = (sum.responses[injection]?[stratum] ?? Response()) + response
            }
        }
        return sum
    }
}
