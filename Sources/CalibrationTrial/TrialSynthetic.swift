import Foundation
import Insights
import SceneEngine
import VitalsCore

/// Synthetic participants made the way the device makes the data, for checking the analysis where the right answer is known (Linux
/// and Mac; `CalibrationTrialCLI synthetic`, `CalibrationTrialTests`). Each day has seven earlier nights of 5.5–9 h (seeded), a wake
/// at 07:00 (+08:00), and a record every 90 minutes from 08:00 to 21:30, issued by `IssuedForecast.issue` from the scene timeline
/// under the person's production parameters, with the five C1 entries `PersonalOffsetCalibration` computes from the records and
/// answers stored before the week's cutoff (as `PersonalOffsetShadow` does on the device). The person answers some targets
/// 10 minutes either side; the answer is the F0-fixed band moved by `bandShift` (clamped), or with probability `noisePerMille` a
/// random band. Nothing here reads a clock or the system random source.
public enum TrialSynthetic {

    public struct Person: Sendable, Equatable {
        public let studyID: String
        /// Enrolment on day `enrolmentDay` (day 0 = `epoch`, a Monday) at 07:30 local.
        public let enrolmentDay: Int
        public let days: Int
        /// The answer's band relative to F0-fixed: +1 sits one band higher (clamped at high).
        public let bandShift: Int
        public let noisePerMille: Int
        /// θ of the production parameters behind F0-display (0.33 = the reference: F0-display = F0-fixed).
        public let displayTheta: Double
        /// Target hours (local) the person answers, a subset of 09:00, 10:30, …, 22:30.
        public let answerHours: [Double]
        public let nightSource: NightSource
        public let seed: UInt64

        public init(
            studyID: String, enrolmentDay: Int = 0, days: Int, bandShift: Int, noisePerMille: Int = 0, displayTheta: Double = 0.33,
            answerHours: [Double] = [10.5, 15, 19.5], nightSource: NightSource = .whoop, seed: UInt64 = 1
        ) {
            self.studyID = studyID
            self.enrolmentDay = enrolmentDay
            self.days = days
            self.bandShift = bandShift
            self.noisePerMille = noisePerMille
            self.displayTheta = displayTheta
            self.answerHours = answerHours
            self.nightSource = nightSource
            self.seed = seed
        }

        public var enrolledAt: Date { TrialSynthetic.at(day: enrolmentDay, hour: 7.5) }
    }

    /// The stored data of one person, before and after the adapters.
    public struct Output: Sendable {
        public let records: [IssuedForecast]
        public let checkIns: [FeelCheckIn]
        public let participant: TrialParticipantData
    }

    /// Monday 2 November 2026, 00:00 at +08:00.
    public static let epoch = Date(timeIntervalSince1970: 1_793_548_800)
    public static let offset: TimeInterval = 8 * 3_600
    static let issueHours: [Double] = stride(from: 8.0, through: 21.5, by: 1.5).map { $0 }

    public static func at(day: Int, hour: Double) -> Date {
        epoch.addingTimeInterval(Double(day) * 86_400 + hour * 3_600)
    }

    public static func generate(_ person: Person) -> Output {
        var random = TrialRandom(seed: person.seed)
        let firstDay = person.enrolmentDay
        let nights = (0..<(person.days + 7)).map { _ in 5.5 + 0.25 * Double(random.index(below: 15)) }
        var display = ForecastParameters.initial
        display.theta = person.displayTheta
        var records: [IssuedForecast] = []
        var checkIns: [FeelCheckIn] = []
        var answers: [PersonalOffsetCalibration.Response] = []
        var weekly: [Date: [PersonalOffsetCalibration.Estimate]] = [:]
        for dayIndex in 0..<person.days {
            let day = firstDay + dayIndex
            let episodes = (0..<7).map { back -> SleepEpisode in
                let end = at(day: day - back, hour: 7)
                return SleepEpisode(start: end.addingTimeInterval(-nights[dayIndex + 6 - back] * 3_600), end: end)
            }.reversed()
            let inputs = ForecastInputs(
                episodes: Array(episodes), wakeTime: at(day: day, hour: 7), habitualWakeSecondsOfDay: 7 * 3_600, lastWorkoutEnd: nil,
                timezoneOffset: offset, usesSteadyStateStart: false
            )
            let timelineEnd = inputs.wakeTime.addingTimeInterval(16 * 3_600)
            let timeline = WeatherForecaster.timeline(
                from: inputs.wakeTime, until: timelineEnd, step: SceneConstants.Forecast.timelineStep, inputs: inputs, parameters: display
            )
            for hour in issueHours {
                let issuedAt = at(day: day, hour: hour)
                guard var record = issue(at: issuedAt, inputs: inputs, parameters: display, timeline: timeline),
                      let reference = record.referenceForecast else { continue }
                let cutoff = PersonalOffsetCalibration.weekCutoff(at: issuedAt, timezoneOffset: offset)
                let estimates: [PersonalOffsetCalibration.Estimate]
                if let known = weekly[cutoff] {
                    estimates = known
                } else {
                    estimates = PersonalOffsetCalibration.estimates(
                        records: records, responses: answers, cutoff: cutoff, reference: reference.parameters
                    )
                    weekly[cutoff] = estimates
                }
                record = record.withShadowForecasts(PersonalOffsetCalibration.shadowForecasts(
                    inputs: inputs, targetTime: record.targetTime, reference: reference.parameters, estimates: estimates
                ))
                records.append(record)

                guard person.answerHours.contains(hour + 1) else { continue }
                let jitter = Double(random.index(below: 21) - 10) * 60
                let answeredAt = record.targetTime.addingTimeInterval(jitter)
                let band: TrialBand
                if random.index(below: 1_000) < person.noisePerMille {
                    band = TrialBand(rawValue: random.index(below: 3)) ?? .mid
                } else {
                    band = TrialBand(rawValue: min(max(reference.band.rawValue + person.bandShift, 0), 2)) ?? .mid
                }
                let energy = [2, 3, 4][band.rawValue]
                let checkIn = FeelCheckIn(
                    id: "feel.\(Int(answeredAt.timeIntervalSince1970))", recordedAt: answeredAt, timezoneOffset: offset,
                    slot: FeelCheckInRules.slot(recordedAt: answeredAt, timezoneOffset: offset), feel: energy, energy: energy, entry: .app
                )
                checkIns.append(checkIn)
                answers.append(PersonalOffsetCalibration.Response(
                    id: checkIn.id, observedAt: answeredAt, availableAt: answeredAt, energy: energy
                ))
            }
        }
        let runs = person.displayTheta == ForecastParameters.initial.theta ? [] : [
            TrialCalibratorRun(ranAt: at(day: firstDay, hour: 8), moved: true),
        ]
        let participant = TrialParticipantData(
            studyID: person.studyID, enrolledAt: person.enrolledAt,
            records: records.map { TrialAdapters.record($0, nightSource: person.nightSource.rawValue) },
            answers: checkIns.compactMap(TrialAdapters.answer), calibratorRuns: runs,
            source: "synthetic (shift \(person.bandShift), display θ \(person.displayTheta))"
        )
        return Output(records: records, checkIns: checkIns, participant: participant)
    }

    /// The record a scene snapshot written at `issuedAt` issues (no shadow block yet), as SceneService issues it: the day's
    /// `timeline` from the wake to wake + 16 h under `parameters`, the base sky the one in effect at `issuedAt`.
    static func issue(
        at issuedAt: Date, inputs: ForecastInputs, parameters: ForecastParameters, timeline: [WeatherTransition],
        trigger: String = "postureOrPosition"
    ) -> IssuedForecast? {
        let base = SceneParameters(
            slopeTier: .gentle, position: 0.5, projectedPosition: 0.7, weather: timeline.last { $0.at <= issuedAt }?.weather,
            body: .level, spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .standing, keyframePhase: 0, sketch: [],
            figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
        let snapshot = SceneSnapshot(
            base: base, generatedAt: issuedAt, weatherTimeline: timeline, postureTimeline: [], eveningEntryAt: nil,
            ageLineUntil: nil, eveningSubtitle: nil
        )
        return IssuedForecast.issue(
            snapshot: snapshot, inputs: inputs, parameters: parameters, timelineEnd: inputs.wakeTime.addingTimeInterval(16 * 3_600),
            wakeSource: .mainSleep, trigger: trigger
        )
    }

    /// A small population for the command's synthetic run: two thirds answer one band above F0-fixed, one third match it; every
    /// other person's display runs on θ = 0.29 (a calibrator that moved two steps), the rest on the reference.
    public static func population(count: Int, days: Int) -> [Person] {
        (0..<count).map { (index: Int) -> Person in
            let number = index + 1
            let studyID: String = number < 10 ? "SYN-0\(number)" : "SYN-\(number)"
            let shift: Int = index % 3 == 2 ? 0 : 1
            let theta: Double = index % 2 == 0 ? 0.29 : 0.33
            let source: NightSource = index % 4 == 3 ? .appleWatch : .whoop
            return Person(
                studyID: studyID, enrolmentDay: index % 5, days: days, bandShift: shift, noisePerMille: 150, displayTheta: theta,
                nightSource: source, seed: UInt64(number)
            )
        }
    }

    /// The synthetic run's plan: a fixed allocation seed, the block of this SceneEngine version, D_dev by the protocol's rule.
    public static func plan(lock: TrialPlan.Lock? = nil) -> TrialPlan {
        TrialPlan(
            allocationSeed: TrialAllocation.bytes(hex: "4c50362d73796e746865746963") ?? [],
            block: .init(id: "synthetic", sceneVersions: [SceneEngine.version]), lock: lock
        )
    }
}
