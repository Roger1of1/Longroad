import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// TS-2 (research report `docs/research/2026-11-01-backend-and-prediction-research.md`, "Testing and determinism"): the spirit
/// forecast is invariant to the time-zone label when the local clock times match.
///
/// Why this holds by design (spec 10.3): the time zone enters the forecast in one place, the circadian anchor φ₂₄ = local
/// midnight of the wake day (`Calendar.deterministic(offset:)`) + the habitual wake clock time − 2 h
/// (`TwoProcessModel.circadianPhase`). S, W, E and D use only durations between instants (time since wake, sleep episodes, the
/// workout's end, the 14-day debt window). So the same local schedule lived at UTC offset o instead of o_ref shifts every instant
/// by Δ = (o_ref − o) h and φ₂₄ by the same Δ, and every component at corresponding instants is identical; with whole-second
/// instants the arithmetic is exact, so the result is bitwise equal. The scene composer itself takes resolved instants
/// (`SceneInputs.now`, `habitualBedtime`) and no offset, so the forecast is where the label can matter.
///
/// Not invariant, on purpose: the same absolute instants under a different label (the circadian term follows local clock time,
/// checked below as a control), and a change of offset between nights (TRAVEL, `CircadianTravel`), which this test does not use.
@Suite("SceneEngine metamorphic relations (TS-2)")
struct SceneEngineMetamorphicTests {

    private static let hour: TimeInterval = 3_600
    private static let p = ForecastParameters.initial
    /// The reference offset (+8 h, as `GoldenDay`) and the others, including half- and quarter-hour offsets and both extremes.
    private static let referenceOffset = 8.0
    private static let offsets: [Double] = [0, -5, 5.5, -9.5, 13.75, -12, 14, 1]

    /// A local day: 2026-03-01 local midnight at `offsetHours` is 2026-03-01T00:00Z − offset.
    private static func at(day: Int, hour h: Double, offsetHours: Double) -> Date {
        Date(timeIntervalSince1970: 1_772_323_200 - offsetHours * hour + Double(day) * 86_400 + h * hour)
    }

    /// A local-clock scenario, built at any offset from the same local times.
    struct Scenario: CustomTestStringConvertible, Sendable {
        let name: String
        /// Wake hour today and the last night's length; earlier nights are 8 h ending at `earlierWakeHour`.
        let wakeHour: Double
        let lastNightHours: Double
        let earlierWakeHour: Double
        let earlierNightHours: Double
        let habitualWakeHour: Double
        /// A 14:00–14:40 nap known at 16:00 (LP1), or none.
        let nap: Bool
        /// A workout ending at this local hour today, and its class.
        let workoutEndHour: Double?
        let workoutIntensity: WorkoutIntensity?
        let usesSteadyStateStart: Bool
        var testDescription: String { name }

        func inputs(offsetHours o: Double) -> ForecastInputs {
            var episodes: [SleepEpisode] = []
            for endDay in -13...0 {
                let wake = endDay == 0 ? wakeHour : earlierWakeHour
                let length = endDay == 0 ? lastNightHours : earlierNightHours
                let end = SceneEngineMetamorphicTests.at(day: endDay, hour: wake, offsetHours: o)
                episodes.append(SleepEpisode(start: end.addingTimeInterval(-length * SceneEngineMetamorphicTests.hour), end: end))
            }
            var daytime: ObservedDaytimeSleep?
            if nap {
                let napStart = SceneEngineMetamorphicTests.at(day: 0, hour: 14, offsetHours: o)
                let napEnd = SceneEngineMetamorphicTests.at(day: 0, hour: 14 + 40.0 / 60, offsetHours: o)
                episodes.append(SleepEpisode(start: napStart, end: napEnd))
                daytime = ObservedDaytimeSleep(
                    issuedAt: SceneEngineMetamorphicTests.at(day: 0, hour: 16, offsetHours: o),
                    episodes: [ObservedSleepEpisode(start: napStart, end: napEnd, availableAt: napEnd.addingTimeInterval(600))]
                )
            }
            return ForecastInputs(
                episodes: episodes.sorted { $0.start < $1.start },
                wakeTime: SceneEngineMetamorphicTests.at(day: 0, hour: wakeHour, offsetHours: o),
                habitualWakeSecondsOfDay: habitualWakeHour * SceneEngineMetamorphicTests.hour,
                lastWorkoutEnd: workoutEndHour.map { SceneEngineMetamorphicTests.at(day: 0, hour: $0, offsetHours: o) },
                lastWorkoutIntensity: workoutIntensity,
                timezoneOffset: o * SceneEngineMetamorphicTests.hour,
                usesSteadyStateStart: usesSteadyStateStart,
                daytimeSleep: daytime
            )
        }
    }

    static let scenarios: [Scenario] = [
        Scenario(name: "8 h, habitual 07:00", wakeHour: 7, lastNightHours: 8, earlierWakeHour: 7, earlierNightHours: 8,
                 habitualWakeHour: 7, nap: false, workoutEndHour: nil, workoutIntensity: nil, usesSteadyStateStart: false),
        Scenario(name: "5 h after late bed, nap, hard workout", wakeHour: 7.5, lastNightHours: 5, earlierWakeHour: 7, earlierNightHours: 7,
                 habitualWakeHour: 7, nap: true, workoutEndHour: 18.25, workoutIntensity: .longOrHard, usesSteadyStateStart: false),
        Scenario(name: "late chronotype, chronic debt, general workout", wakeHour: 10, lastNightHours: 6.5, earlierWakeHour: 9.5,
                 earlierNightHours: 6, habitualWakeHour: 9.75, nap: false, workoutEndHour: 12, workoutIntensity: .general,
                 usesSteadyStateStart: false),
        Scenario(name: "early 05:15 wake, steady-state start", wakeHour: 5.25, lastNightHours: 7, earlierWakeHour: 5.5,
                 earlierNightHours: 7.5, habitualWakeHour: 5.5, nap: false, workoutEndHour: nil, workoutIntensity: nil,
                 usesSteadyStateStart: true),
    ]

    /// Same bits, after removing the shift `delta` from the instant.
    private static func sameTimeline(_ reference: [WeatherTransition], _ shifted: [WeatherTransition], delta: TimeInterval) -> Bool {
        reference.count == shifted.count && zip(reference, shifted).allSatisfy { lhs, rhs in
            (rhs.at.timeIntervalSince1970 - delta).bitPattern == lhs.at.timeIntervalSince1970.bitPattern && lhs.weather == rhs.weather
        }
    }

    @Test("The same local schedule at another UTC offset gives the same S, C, W, E, D and weather timeline, bit for bit", arguments: scenarios)
    func localClockInvariance(scenario: Scenario) throws {
        let reference = scenario.inputs(offsetHours: Self.referenceOffset)
        let referenceS0 = TwoProcessModel.homeostaticAtWake(inputs: reference, parameters: Self.p)
        let start = reference.wakeTime
        let end = start.addingTimeInterval(17 * Self.hour)
        let referenceTimeline = WeatherForecaster.timeline(
            from: start, until: end, step: SceneConstants.Forecast.timelineStep, inputs: reference, parameters: Self.p
        )
        #expect(!referenceTimeline.isEmpty)
        for offset in Self.offsets {
            let shifted = scenario.inputs(offsetHours: offset)
            let delta = (Self.referenceOffset - offset) * Self.hour
            #expect(shifted.wakeTime.timeIntervalSince(reference.wakeTime) == delta)
            let s0 = TwoProcessModel.homeostaticAtWake(inputs: shifted, parameters: Self.p)
            #expect(s0.bitPattern == referenceS0.bitPattern, "offset \(offset): S₀ \(s0) vs \(referenceS0)")
            for minute in stride(from: -60, through: 17 * 60, by: 5) {
                let t = start.addingTimeInterval(Double(minute) * 60)
                let a = TwoProcessModel.components(at: t, inputs: reference, s0: referenceS0, parameters: Self.p)
                let b = TwoProcessModel.components(at: t.addingTimeInterval(delta), inputs: shifted, s0: s0, parameters: Self.p)
                #expect(
                    a.s.bitPattern == b.s.bitPattern && a.c.bitPattern == b.c.bitPattern && a.w.bitPattern == b.w.bitPattern
                        && a.e.bitPattern == b.e.bitPattern && a.d.bitPattern == b.d.bitPattern,
                    "offset \(offset), minute \(minute): \(a) vs \(b)"
                )
            }
            let timeline = WeatherForecaster.timeline(
                from: start.addingTimeInterval(delta), until: end.addingTimeInterval(delta), step: SceneConstants.Forecast.timelineStep,
                inputs: shifted, parameters: Self.p
            )
            #expect(Self.sameTimeline(referenceTimeline, timeline, delta: delta), "offset \(offset): \(referenceTimeline) vs \(timeline)")
            let target = start.addingTimeInterval(9.5 * Self.hour)
            #expect(
                IssuedForecast.weather(at: target, inputs: reference, parameters: Self.p)
                    == IssuedForecast.weather(at: target.addingTimeInterval(delta), inputs: shifted, parameters: Self.p)
            )
        }
    }

    @Test("Control: the same instants under a different offset label move the circadian term (it follows local clock time)")
    func sameInstantsDifferentLabelIsNotInvariant() {
        let reference = Self.scenarios[0].inputs(offsetHours: Self.referenceOffset)
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: reference, parameters: Self.p)
        for offset in Self.offsets {
            let relabelled = ForecastInputs(
                episodes: reference.episodes, wakeTime: reference.wakeTime, habitualWakeSecondsOfDay: reference.habitualWakeSecondsOfDay,
                lastWorkoutEnd: reference.lastWorkoutEnd, lastWorkoutIntensity: reference.lastWorkoutIntensity,
                timezoneOffset: offset * Self.hour, usesSteadyStateStart: reference.usesSteadyStateStart
            )
            // S does not see the label; C does, whenever the offsets differ by other than whole days.
            #expect(TwoProcessModel.homeostaticAtWake(inputs: relabelled, parameters: Self.p) == s0)
            let t = reference.wakeTime.addingTimeInterval(6 * Self.hour)
            let a = TwoProcessModel.components(at: t, inputs: reference, s0: s0, parameters: Self.p)
            let b = TwoProcessModel.components(at: t, inputs: relabelled, s0: s0, parameters: Self.p)
            #expect(a.s == b.s && a.w == b.w && a.e == b.e)
            #expect(a.c != b.c, "offset \(offset): C unchanged by the label")
        }
    }
}
