import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// LP6 fields of the issued-forecast record (docs/plans/2026-10-22-lp6-calibration-trial-protocol.md section 11, "LP3 must
/// provide"): what `issue` stores, additive decoding, and reproducibility (item 5): F0-display, F0-fixed and every C1 shadow entry
/// recomputed from the stored data equal the stored values bit for bit. Also the shadow guarantee of section 10: the snapshot's
/// payload is byte-identical whatever the shadow block holds.
@Suite("IssuedForecast LP6 fields: issue-time inputs, F0-fixed, shadow block, reproducibility")
struct IssuedForecastReproducibilityTests {

    typealias Calibration = PersonalOffsetCalibration

    static func at(day: Int, hour: Double) -> Date { GoldenDay.at(day: day, hour: hour) }

    /// Personal parameters unlike the reference (θ 0.31, A₁₂ 0.10, general-exercise E₀ 0.35), so F0-display and F0-fixed differ.
    static let calibrated: ForecastParameters = {
        var parameters = ForecastParameters.initial
        parameters.theta = 0.31
        parameters.a12 = 0.10
        parameters.e0General = 0.35
        return parameters
    }()

    /// Seven regular nights ending at 07:00 on `day`, the last one `lastNightHours` long (GoldenDay's shape on any day). `fraction`
    /// moves every wake by that many seconds (a sub-second part, as wake times read from the devices have).
    static func inputs(
        day: Int, lastNightHours: Double = 8, workoutEnd: Date? = nil, daytimeSleep: ObservedDaytimeSleep? = nil,
        usesSteadyStateStart: Bool = false, fraction: TimeInterval = 0
    ) -> ForecastInputs {
        var episodes: [SleepEpisode] = []
        for endDay in (day - 6)...day {
            let end = at(day: endDay, hour: 7).addingTimeInterval(fraction)
            let hours = endDay == day ? lastNightHours : 8
            episodes.append(SleepEpisode(start: end.addingTimeInterval(-hours * 3_600), end: end))
        }
        return ForecastInputs(
            episodes: episodes, wakeTime: at(day: day, hour: 7).addingTimeInterval(fraction), habitualWakeSecondsOfDay: 7 * 3_600,
            lastWorkoutEnd: workoutEnd, timezoneOffset: GoldenDay.offset, usesSteadyStateStart: usesSteadyStateStart,
            daytimeSleep: daytimeSleep
        )
    }

    /// The timeline end SceneService uses without a habitual bedtime: wake + 16 h.
    static func timelineEnd(_ inputs: ForecastInputs) -> Date { inputs.wakeTime.addingTimeInterval(16 * 3_600) }

    /// A snapshot written the way SceneService writes it: the day's timeline from the wake to the end, the base sky the one in
    /// effect at `time`.
    static func snapshot(at time: Date, inputs: ForecastInputs, parameters: ForecastParameters) -> SceneSnapshot {
        let timeline = WeatherForecaster.timeline(
            from: inputs.wakeTime, until: timelineEnd(inputs), step: SceneConstants.Forecast.timelineStep, inputs: inputs,
            parameters: parameters
        )
        let base = SceneParameters(
            slopeTier: .gentle, position: 0.5, projectedPosition: 0.7, weather: timeline.last { $0.at <= time }?.weather,
            body: .level, spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .standing, keyframePhase: 0, sketch: [],
            figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
        return SceneSnapshot(
            base: base, generatedAt: time, weatherTimeline: timeline, postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil,
            eveningSubtitle: nil
        )
    }

    static func issue(
        at time: Date, inputs: ForecastInputs, parameters: ForecastParameters, trigger: String? = "postureOrPosition"
    ) -> IssuedForecast? {
        IssuedForecast.issue(
            snapshot: snapshot(at: time, inputs: inputs, parameters: parameters), inputs: inputs, parameters: parameters,
            timelineEnd: timelineEnd(inputs), wakeSource: .mainSleep, trigger: trigger
        )
    }

    static func roundTrip(_ record: IssuedForecast) throws -> IssuedForecast {
        try CanonicalJSON.decode(IssuedForecast.self, from: CanonicalJSON.encode(record))
    }

    /// Input variants that exercise every term: short and long nights, a general workout (calibrated E₀ ≠ reference), a nap known at
    /// issue time (LP1), and the steady-state start.
    static func variants(day: Int, issuedAt: Date, fraction: TimeInterval = 0) -> [ForecastInputs] {
        let nap = ObservedDaytimeSleep(issuedAt: issuedAt, episodes: [
            ObservedSleepEpisode(start: at(day: day, hour: 12.5), end: at(day: day, hour: 13.25), availableAt: issuedAt),
        ])
        return [
            inputs(day: day, fraction: fraction), inputs(day: day, lastNightHours: 5, fraction: fraction),
            inputs(day: day, lastNightHours: 9.5, fraction: fraction),
            inputs(day: day, lastNightHours: 6.5, workoutEnd: at(day: day, hour: 9), fraction: fraction),
            inputs(day: day, lastNightHours: 7, daytimeSleep: nap, fraction: fraction),
            inputs(day: day, usesSteadyStateStart: true, fraction: fraction),
        ]
    }

    // MARK: - What issue stores

    @Test("issue stores the full inputs (available at issue), the trigger, and F0-fixed under the reference; no shadow block yet")
    func storesLP6Fields() throws {
        let issuedAt = Self.at(day: 0, hour: 14)
        let inputs = Self.inputs(day: 0, lastNightHours: 6.5, workoutEnd: Self.at(day: 0, hour: 9))
        let record = try #require(Self.issue(at: issuedAt, inputs: inputs, parameters: Self.calibrated, trigger: "settlement"))
        #expect(record.forecastInputs == inputs)
        #expect(record.inputsAvailableAt == issuedAt)
        #expect(record.issueTrigger == "settlement")
        #expect(record.shadowForecasts == nil)
        #expect(record.parameters == Self.calibrated)
        let reference = try #require(record.referenceForecast)
        #expect(reference.parameters == .initial)
        #expect(IssuedForecast.referenceParameters == .initial)
        let fixedTimeline = WeatherForecaster.timeline(
            from: inputs.wakeTime, until: Self.timelineEnd(inputs), step: SceneConstants.Forecast.timelineStep, inputs: inputs,
            parameters: .initial
        )
        #expect(reference.weather == fixedTimeline.last { $0.at <= record.targetTime }?.weather)
        #expect(reference.band == ForecastRatingBand(weather: reference.weather))
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: .initial)
        #expect(reference.resistanceAtTarget == TwoProcessModel.resistance(at: record.targetTime, inputs: inputs, s0: s0, parameters: .initial))
        #expect(record.recordID == "issued.\(issuedAt.timeIntervalSince1970)")
        // Without a trigger the key is simply absent.
        #expect(Self.issue(at: issuedAt, inputs: inputs, parameters: Self.calibrated, trigger: nil)?.issueTrigger == nil)
    }

    @Test("Additive: a record without the LP6 fields encodes none of their keys and decodes them as nil (not recorded)")
    func additiveEncoding() throws {
        let full = try #require(Self.issue(at: Self.at(day: 0, hour: 10), inputs: Self.inputs(day: 0), parameters: .initial))
        let legacy = IssuedForecast(
            issuedAt: full.issuedAt, issueSlot: full.issueSlot, targetTime: full.targetTime, horizon: full.horizon,
            responseWindow: full.responseWindow, outcome: full.outcome, predictedWeather: full.predictedWeather,
            predictedBand: full.predictedBand, shownWeather: full.shownWeather, resistanceAtIssue: full.resistanceAtIssue,
            resistanceAtTarget: full.resistanceAtTarget, sceneVersion: full.sceneVersion, parameters: full.parameters, inputs: full.inputs
        )
        let text = String(decoding: try CanonicalJSON.encode(legacy), as: UTF8.self)
        for key in ["forecastInputs", "inputsAvailableAt", "referenceForecast", "issueTrigger", "shadowForecasts"] {
            #expect(!text.contains("\"\(key)\""), "\(key) is not encoded when absent")
        }
        let decoded = try CanonicalJSON.decode(IssuedForecast.self, from: Data(text.utf8))
        #expect(decoded == legacy)
        #expect(decoded.forecastInputs == nil && decoded.referenceForecast == nil && decoded.shadowForecasts == nil)
        #expect(decoded.recomputedWeather == nil && decoded.recomputedReferenceForecast == nil)
        #expect(Calibration.recomputedShadowForecasts(for: decoded, records: [], responses: []) == nil)
        // The full record round-trips; an empty shadow block adds no key.
        #expect(try Self.roundTrip(full) == full)
        #expect(try CanonicalJSON.encode(full.withShadowForecasts(nil)) == CanonicalJSON.encode(full))
    }

    // MARK: - F0 reproducibility (item 5)

    @Test("The weather at the target does not depend on how far the timeline runs: it is the snapshot's own weather there")
    func weatherAtTargetIgnoresTimelineEnd() throws {
        for (index, inputs) in Self.variants(day: 0, issuedAt: Self.at(day: 0, hour: 14)).enumerated() {
            for parameters in [ForecastParameters.initial, Self.calibrated] {
                let full = WeatherForecaster.timeline(
                    from: inputs.wakeTime, until: Self.at(day: 0, hour: 24), step: SceneConstants.Forecast.timelineStep, inputs: inputs,
                    parameters: parameters
                )
                for target in stride(from: 7.0, through: 23.5, by: 1.0 / 12 * 5).map({ Self.at(day: 0, hour: $0) }) {
                    #expect(IssuedForecast.weather(at: target, inputs: inputs, parameters: parameters)
                        == full.last { $0.at <= target }?.weather, "variant \(index) at \(target)")
                }
            }
        }
        #expect(IssuedForecast.weather(at: Self.at(day: 0, hour: 6.9), inputs: Self.inputs(day: 0), parameters: .initial) == nil)
    }

    @Test("F0-display and F0-fixed recomputed from the stored record (after a JSON round trip) equal the stored values: bands bit for bit, R within its tolerance")
    func f0Reproducible() throws {
        var compared = 0
        var divergent = 0
        var shiftedR = 0
        for day in 0...1 {
            for hour in stride(from: 7.0, through: 22.0, by: 0.5) {
                // Whole seconds, and the sub-second parts every real snapshot time and most wake times have (the stored instants
                // then come back from the JSON round trip up to one ulp off).
                for (index, fraction) in [0, 0.137, 0.618_034, 0.25, 0.999_9].enumerated() {
                    let issuedAt = Self.at(day: day, hour: hour).addingTimeInterval(fraction + Double(index) * 0.011)
                    let wakeFraction = index == 0 ? 0 : 0.3 + Double(index) * 0.071
                    for inputs in Self.variants(day: day, issuedAt: issuedAt, fraction: wakeFraction) {
                        for parameters in [ForecastParameters.initial, Self.calibrated] {
                            guard let issued = Self.issue(at: issuedAt, inputs: inputs, parameters: parameters) else { continue }
                            let stored = try Self.roundTrip(issued)
                            #expect(stored.recomputedWeather == stored.predictedWeather)
                            #expect(stored.reproducesReferenceForecast == true)
                            #expect(stored.recomputedReferenceForecast?.band == stored.referenceForecast?.band)
                            #expect(stored.referenceForecast != nil)
                            if index == 0 { #expect(stored.recomputedReferenceForecast == stored.referenceForecast, "whole seconds: bit for bit") }
                            if stored.recomputedReferenceForecast != stored.referenceForecast { shiftedR += 1 }
                            compared += 1
                            if stored.referenceForecast?.band != stored.predictedBand { divergent += 1 }
                        }
                    }
                }
            }
        }
        #expect(compared > 1_500)
        #expect(divergent > 0, "premise: the calibrated parameters change some bands, so F0-display ≠ F0-fixed is exercised")
        #expect(shiftedR > 0, "premise: some round trips move R by ulps, so an exact comparison of R would fail")
        // A real difference is far outside the tolerance: R under another parameter set, or at another target.
        let issued = try #require(Self.issue(at: Self.at(day: 0, hour: 14).addingTimeInterval(0.137), inputs: Self.inputs(day: 0), parameters: .initial))
        let reference = try #require(issued.referenceForecast)
        let other = try #require(IssuedForecast.referenceForecast(inputs: Self.inputs(day: 0), targetTime: issued.targetTime, reference: Self.calibrated))
        #expect(!reference.isReproduced(by: other) && !reference.isReproduced(by: nil))
        let secondLater = try #require(IssuedForecast.referenceForecast(inputs: Self.inputs(day: 0), targetTime: issued.targetTime.addingTimeInterval(1)))
        #expect(abs(secondLater.resistanceAtTarget - reference.resistanceAtTarget) > IssuedForecast.referenceResistanceTolerance)
        #expect(!reference.isReproduced(by: secondLater))
    }

    // MARK: - C1 reproducibility (item 5)

    /// One event of the simulated person's history.
    enum Event {
        case issue(Date, ForecastInputs, legacy: Bool)
        case answer(Calibration.Response)

        var time: Date {
            switch self {
            case .issue(let time, _, _): time
            case .answer(let response): response.observedAt
            }
        }
    }

    /// 16 days from Sunday GoldenDay day 0 (cutoffs on days 1, 8 and 15): forecasts at 09:00, 12:00, 15:00 and 18:00, mostly low
    /// energy answers an hour later, a correction, a repeated id, an answer no forecast covers, and one pre-LP6 record.
    static func history() -> [Event] {
        let nights: [Double] = [8, 6, 7.5, 5.5, 8.5, 6.5, 7]
        let morning = [2, 1, 3, 2, 2, 4, 1]
        let afternoon = [2, 2, 1, 3, 2, 1, 2]
        var events: [Event] = []
        for day in 0...15 {
            for hour in [9.0, 12, 15, 18] {
                let issuedAt = at(day: day, hour: hour)
                events.append(.issue(issuedAt, inputs(day: day, lastNightHours: nights[day % 7]), legacy: day == 0 && hour == 12))
            }
            let jitter = Double(day % 5) * 37
            let ten = at(day: day, hour: 10).addingTimeInterval(jitter)
            events.append(.answer(.init(id: "feel.\(day).m", observedAt: ten, availableAt: ten, energy: morning[day % 7])))
            let four = at(day: day, hour: 16).addingTimeInterval(-jitter)
            events.append(.answer(.init(id: "feel.\(day).a", observedAt: four, availableAt: four, energy: afternoon[day % 7])))
        }
        // Day 0 13:00 answers the pre-LP6 12:00 record; day 2 corrects its 10:00 answer at 10:03; day 4 repeats an id; day 5 answers
        // at 07:30, which no forecast covers.
        let one = at(day: 0, hour: 13)
        events.append(.answer(.init(id: "feel.0.legacy", observedAt: one, availableAt: one, energy: 1)))
        let corrected = at(day: 2, hour: 10).addingTimeInterval(74 + 180)
        events.append(.answer(.init(id: "feel.2.fix", observedAt: corrected, availableAt: corrected, energy: 5)))
        let repeated = at(day: 4, hour: 16).addingTimeInterval(-148 + 1)
        events.append(.answer(.init(id: "feel.4.a", observedAt: repeated, availableAt: repeated, energy: 4)))
        let early = at(day: 5, hour: 7.5)
        events.append(.answer(.init(id: "feel.5.early", observedAt: early, availableAt: early, energy: 3)))
        return events.sorted { $0.time < $1.time }
    }

    /// Strips the LP6 fields, as a record written before them.
    static func legacy(_ record: IssuedForecast) -> IssuedForecast {
        IssuedForecast(
            issuedAt: record.issuedAt, issueSlot: record.issueSlot, targetTime: record.targetTime, horizon: record.horizon,
            responseWindow: record.responseWindow, outcome: record.outcome, predictedWeather: record.predictedWeather,
            predictedBand: record.predictedBand, shownWeather: record.shownWeather, resistanceAtIssue: record.resistanceAtIssue,
            resistanceAtTarget: record.resistanceAtTarget, sceneVersion: record.sceneVersion, parameters: record.parameters,
            inputs: record.inputs
        )
    }

    @Test("Every C1 entry recomputed from the stored records and answers equals the entry saved at issue time, bit for bit")
    func c1Reproducible() throws {
        // The device: at each issue it knows only the records stored so far and the answers given so far, estimates once per week
        // (at the first issue after the cutoff, as the app's cache does), and stores the record with its five entries.
        var stored: [Data] = []
        var answers: [Calibration.Response] = []
        var weekly: (cutoff: Date, estimates: [Calibration.Estimate])?
        var deviceEstimates: [Date: [Calibration.Estimate]] = [:]
        for event in Self.history() {
            switch event {
            case .answer(let response):
                answers.append(response)
            case .issue(let time, let inputs, let isLegacy):
                let issued = try #require(Self.issue(at: time, inputs: inputs, parameters: Self.calibrated))
                if isLegacy {
                    stored.append(try CanonicalJSON.encode(Self.legacy(issued)))
                    continue
                }
                let reference = try #require(issued.referenceForecast)
                let cutoff = Calibration.weekCutoff(at: time, timezoneOffset: inputs.timezoneOffset)
                if weekly?.cutoff != cutoff {
                    let known = try stored.map { try CanonicalJSON.decode(IssuedForecast.self, from: $0) }
                    let estimates = Calibration.estimates(records: known, responses: answers, cutoff: cutoff, reference: reference.parameters)
                    weekly = (cutoff, estimates)
                    deviceEstimates[cutoff] = estimates
                }
                let entries = try #require(Calibration.shadowForecasts(
                    inputs: inputs, targetTime: issued.targetTime, reference: reference.parameters, estimates: weekly?.estimates ?? []
                ))
                stored.append(try CanonicalJSON.encode(issued.withShadowForecasts(entries)))
            }
        }

        // Offline, from the export: everything stored, including records and answers from after each record's week began.
        let records = try stored.map { try CanonicalJSON.decode(IssuedForecast.self, from: $0) }
        #expect(records.count == 64)
        #expect(deviceEstimates.count == 4)
        for (cutoff, estimates) in deviceEstimates {
            #expect(Calibration.estimates(records: records, responses: answers, cutoff: cutoff, reference: .initial) == estimates)
        }
        var checked = 0
        for record in records {
            guard let entries = record.shadowForecasts else {
                #expect(record.forecastInputs == nil, "only the pre-LP6 record lacks the shadow block")
                continue
            }
            #expect(record.recomputedWeather == record.predictedWeather)
            #expect(record.recomputedReferenceForecast == record.referenceForecast)
            let inputs = try #require(record.forecastInputs)
            let reference = try #require(record.referenceForecast)
            let cutoff = Calibration.weekCutoff(at: record.issuedAt, timezoneOffset: inputs.timezoneOffset)
            let estimates = try #require(deviceEstimates[cutoff])
            #expect(Calibration.shadowForecasts(
                inputs: inputs, targetTime: record.targetTime, reference: reference.parameters, estimates: estimates
            ) == entries)
            #expect(entries.map(\.candidateID) == SceneConstants.Forecast.PersonalOffset.candidates.map(\.id))
            checked += 1
        }
        #expect(checked == 63)
        // The public recomputation for one record in each week (it re-estimates the week each time).
        for day in [0, 3, 10, 15] {
            let record = try #require(records.last { $0.forecastInputs != nil && $0.issuedAt < Self.at(day: day + 1, hour: 0) })
            #expect(Calibration.recomputedShadowForecasts(for: record, records: records, responses: answers) == record.shadowForecasts)
        }

        // Premises: the person's answers move δ for some λ by the last week, and the pre-LP6 pair is counted, not used.
        let last = try #require(records.last?.shadowForecasts)
        #expect(last.contains { ($0.auxiliary.personalOffset?.deltaSteps ?? 0) != 0 }, "\(last.map { $0.auxiliary.personalOffset?.deltaSteps ?? 99 })")
        #expect(last.allSatisfy { $0.auxiliary.personalOffset?.pairsWithoutInputs == 1 })
        #expect(records.first { $0.forecastInputs != nil }?.shadowForecasts?.allSatisfy {
            $0.auxiliary.personalOffset?.deltaSteps == 0 && $0.auxiliary.personalOffset?.trainingCount == 0
        } == true, "the first week has no answers before its cutoff: F0-fixed")
    }

    // MARK: - Shadow guarantee (section 10)

    @Test("The snapshot's SceneSnapshotCodec payload and timeline expansion are byte-identical whatever the shadow block holds")
    func snapshotIndependentOfShadow() throws {
        let issuedAt = Self.at(day: 0, hour: 13)
        let inputs = Self.inputs(day: 0, lastNightHours: 6)
        let snapshot = Self.snapshot(at: issuedAt, inputs: inputs, parameters: Self.calibrated)
        let payload = try SceneSnapshotCodec.encode(snapshot)
        let expansion = SceneTimelineBuilder.entries(snapshot: snapshot, from: issuedAt, until: Self.at(day: 0, hour: 23))

        let issued = try #require(IssuedForecast.issue(
            snapshot: snapshot, inputs: inputs, parameters: Self.calibrated, timelineEnd: Self.timelineEnd(inputs), wakeSource: .mainSleep
        ))
        let reference = try #require(issued.referenceForecast)
        let cutoff = Calibration.weekCutoff(at: issuedAt, timezoneOffset: inputs.timezoneOffset)
        let shifted = SceneConstants.Forecast.PersonalOffset.candidates.map { candidate in
            Calibration.Estimate(candidateID: candidate.id, lambda: candidate.lambda, deltaSteps: -4, cutoff: cutoff, trainingCount: 30, pairsWithoutInputs: 0)
        }
        let blocks: [[IssuedForecast.ShadowForecast]?] = [
            nil,
            Calibration.fallbackShadowForecasts(reference: reference, cutoff: cutoff, reason: .trainingDataUnavailable),
            Calibration.shadowForecasts(inputs: inputs, targetTime: issued.targetTime, reference: reference.parameters, estimates: shifted),
        ]
        #expect(blocks[2] != nil)
        for block in blocks {
            let record = issued.withShadowForecasts(block)
            #expect(try SceneSnapshotCodec.encode(snapshot) == payload)
            #expect(SceneTimelineBuilder.entries(snapshot: snapshot, from: issuedAt, until: Self.at(day: 0, hour: 23)) == expansion)
            #expect(record.predictedWeather == issued.predictedWeather && record.predictedBand == issued.predictedBand)
            #expect(record.shownWeather == issued.shownWeather)
            #expect(record.predictedWeather == SceneTimelineBuilder.parameters(at: record.targetTime, snapshot: snapshot).weather)
        }
    }
}
