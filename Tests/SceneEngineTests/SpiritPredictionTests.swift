import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// LP4-D10 as changed by Roger (30 October 2026): without a valid energy answer, spirit is predicted from the body — the two-process
/// forecast R(t) on the sky's grid, banded with the sky's θ and hysteresis (`SceneConstants.Scene.CurrentEnergy.drainedThetaOffset`).
/// Fixtures: `GoldenDay` (habitual wake 07:00, +8 h), initial parameters.
@Suite("LP4: spirit predicted from the body")
struct SpiritPredictionTests {

    private typealias F = EnergyFixtures

    private static func timeline(_ inputs: ForecastInputs, parameters: ForecastParameters = .initial) -> [SpiritTransition] {
        CurrentEnergyPolicy.predictedTimeline(from: F.at(7), until: F.at(24), inputs: inputs, parameters: parameters)
    }

    private static func band(_ transitions: [SpiritTransition], _ hour: Double, _ minute: Double = 0) -> SpiritBand? {
        transitions.last { $0.at <= F.at(hour, minute) }?.band
    }

    /// A day's inputs with a completed nap known at issue time (LP1 `daytimeSleep`), as `SceneService` builds them.
    private static func napDay(lastNightHours: Double, napStart: Date, napEnd: Date) -> ForecastInputs {
        let base = GoldenDay.inputs(lastNightHours: lastNightHours, nap: SleepEpisode(start: napStart, end: napEnd))
        return ForecastInputs(
            episodes: base.episodes, wakeTime: base.wakeTime, habitualWakeSecondsOfDay: base.habitualWakeSecondsOfDay,
            lastWorkoutEnd: nil, timezoneOffset: base.timezoneOffset, usesSteadyStateStart: false,
            daytimeSleep: ObservedDaytimeSleep(
                issuedAt: F.at(23), episodes: [ObservedSleepEpisode(start: napStart, end: napEnd, availableAt: napEnd)]
            )
        )
    }

    @Test("The band rule with injected R (θ 0.33, h 0.02, θ_d = θ + 0.08): edges and hysteresis")
    func classifyRule() {
        let p = ForecastParameters.initial
        func band(_ r: Double, _ previous: SpiritBand?) -> SpiritBand { CurrentEnergyPolicy.classify(resistance: r, previous: previous, parameters: p) }
        // Values sit 1e-4 off each line: θ ± h is computed in floating point exactly as the sky computes it.
        // Outside the trough: high below θ − h, steady in the hysteresis band.
        #expect(band(0.20, nil) == .high && band(0.3099, .steady) == .high)
        #expect(band(0.3101, nil) == .steady && band(0.3499, .high) == .steady)
        // Entering the trough at θ + h (the sky's rain line); drained only at θ_d + h = 0.43.
        #expect(band(0.3501, .steady) == .low && band(0.4299, .low) == .low && band(0.4301, .low) == .drained)
        #expect(band(0.4301, nil) == .drained, "a jump straight past both lines (e.g. right after a hard workout)")
        // Leaving: the trough holds down to θ − h; drained holds down to θ_d − h = 0.39.
        #expect(band(0.3101, .low) == .low && band(0.3099, .low) == .high)
        #expect(band(0.3901, .drained) == .drained && band(0.3899, .drained) == .low && band(0.3099, .drained) == .high)
        // The trough lines are the sky's: the same R on either side of θ + h is rain / not rain for `WeatherForecaster.classify`.
        for r in [0.3499, 0.3501, 0.3099, 0.3101] {
            for previous in [SpiritBand.steady, .low] {
                let weather = WeatherForecaster.classify(window: [r], previous: previous == .low ? .rain : .cloudy, parameters: p)
                #expect((band(r, previous) == .low) == (weather == .rain), "\(r) after \(previous)")
            }
        }
    }

    @Test("Typical 8 h night: high in the morning, steady in the post-lunch dip, low in the evening, drained before bed")
    func typicalDay() {
        let day = Self.timeline(GoldenDay.inputs())
        #expect(Self.band(day, 10) == .high)
        #expect(Self.band(day, 14, 30) == .steady, "post-lunch dip: R ≈ 0.336, inside the hysteresis band")
        #expect(Self.band(day, 20, 30) == .low, "evening: the sky rains from 20:00")
        #expect(Self.band(day, 22) == .drained)
        // The whole arc, as computed (07:00 high, 12:55 steady, 17:55 high, 18:20 steady, 20:00 low, 21:15 drained).
        #expect(day.map(\.band) == [.high, .steady, .high, .steady, .low, .drained])
        #expect(day.first?.at == F.at(7))
    }

    @Test("Post-lunch dip: the afternoon is lower than the morning, and a 7 h night turns the dip into a trough (low)")
    func postLunchDip() {
        let eight = Self.timeline(GoldenDay.inputs())
        let seven = Self.timeline(GoldenDay.inputs(lastNightHours: 7))
        for day in [eight, seven] {
            #expect((Self.band(day, 14, 30)?.depth ?? 0) > (Self.band(day, 10)?.depth ?? 0))
        }
        #expect(Self.band(seven, 14, 30) == .low)
        #expect(Self.band(seven, 10) == .high)
    }

    @Test("Short night: 5 h is low through the afternoon where 8 h is steady; 3 h is drained all day")
    func shortNight() {
        let eight = Self.timeline(GoldenDay.inputs())
        let five = Self.timeline(GoldenDay.inputs(lastNightHours: 5))
        let three = Self.timeline(GoldenDay.inputs(lastNightHours: 3))
        #expect(Self.band(eight, 14, 30) == .steady && Self.band(five, 14, 30) == .low)
        #expect(Self.band(five, 7) == .low, "waking after 5 h: sleep inertia on top of the debt")
        #expect(three == [SpiritTransition(at: F.at(7), band: .drained)])
        for hour in stride(from: 7.0, through: 23.0, by: 1) {
            #expect((Self.band(five, hour)?.depth ?? 0) >= (Self.band(eight, hour)?.depth ?? 0), "\(hour)")
        }
    }

    @Test("A nap after a 6 h night: just after waking from it still heavy (inertia), by 17:00 high where the no-nap day is low")
    func nap() {
        let noNap = Self.timeline(GoldenDay.inputs(lastNightHours: 6))
        let napped = Self.timeline(Self.napDay(lastNightHours: 6, napStart: F.at(13), napEnd: F.at(13, 30)))
        #expect(Self.band(noNap, 17) == .low)
        #expect(Self.band(napped, 17) == .high)
        #expect(Self.band(napped, 13, 35) == .low, "post-nap inertia (LP1: W restarts at the nap's end)")
        // Up to the nap's start the prediction is the no-nap one (LP1 leaves R unchanged before the nap).
        for minute in stride(from: 0.0, to: 6 * 60, by: 5) {
            #expect(Self.band(noNap, 7, minute) == Self.band(napped, 7, minute))
        }
    }

    @Test("A long or hard workout ends: the prediction drops at its end (E₀ +0.20) like the sky")
    func hardWorkout() {
        let inputs = GoldenDay.inputs(workoutEnd: F.at(10), workoutIntensity: .longOrHard)
        let day = Self.timeline(inputs)
        #expect(Self.band(day, 9, 55) == .high)
        #expect(Self.band(day, 10) == .low)
    }

    @Test("Personal parameters move the prediction: a higher θ (calibrated) keeps the 7 h dip out of the trough")
    func personalParameters() {
        var personal = ForecastParameters.initial
        personal.theta = 0.37
        let seven = GoldenDay.inputs(lastNightHours: 7)
        #expect(Self.band(Self.timeline(seven), 14, 30) == .low)
        // R(14:30) ≈ 0.355: below θ + h = 0.39 (no trough), above θ − h = 0.35 (not high).
        #expect(Self.band(Self.timeline(seven, parameters: personal), 14, 30) == .steady)
        #expect(Self.band(Self.timeline(seven, parameters: personal), 10) == .high)
    }

    @Test("Spirit and sky agree at every grid point: trough exactly when it rains; a clear sky means high spirit")
    func agreesWithSky() {
        let scenarios: [ForecastInputs] = [
            GoldenDay.inputs(), GoldenDay.inputs(lastNightHours: 7), GoldenDay.inputs(lastNightHours: 6),
            GoldenDay.inputs(lastNightHours: 5), GoldenDay.inputs(lastNightHours: 3), GoldenDay.inputs(wakeHour: 9),
            GoldenDay.inputs(workoutEnd: F.at(10), workoutIntensity: .longOrHard),
            GoldenDay.inputs(lastNightHours: 7, earlierNightHours: 6, nights: 15),
            Self.napDay(lastNightHours: 6, napStart: F.at(13), napEnd: F.at(13, 30)),
        ]
        for inputs in scenarios {
            let start = inputs.wakeTime
            let spirit = CurrentEnergyPolicy.predictedTimeline(from: start, until: F.at(24), inputs: inputs, parameters: .initial)
            let sky = WeatherForecaster.timeline(
                from: start, until: F.at(24), step: SceneConstants.Forecast.timelineStep, inputs: inputs, parameters: .initial
            )
            var t = start
            while t <= F.at(24) {
                let band = spirit.last { $0.at <= t }?.band
                let weather = sky.last { $0.at <= t }?.weather
                #expect((band == .low || band == .drained) == (weather == .rain), "\(t)")
                if weather == .clear { #expect(band == .high, "\(t)") }
                t = t.addingTimeInterval(SceneConstants.Forecast.timelineStep)
            }
        }
    }

    @Test("Deterministic, changes only, grid from start; empty when the window is inverted")
    func timelineShape() {
        let inputs = GoldenDay.inputs(lastNightHours: 6)
        let once = Self.timeline(inputs)
        #expect(once == Self.timeline(inputs))
        #expect(zip(once, once.dropFirst()).allSatisfy { $0.band != $1.band && $0.at < $1.at })
        #expect(once.allSatisfy { $0.at.timeIntervalSince(F.at(7)).truncatingRemainder(dividingBy: 300) == 0 })
        #expect(CurrentEnergyPolicy.predictedTimeline(from: F.at(12), until: F.at(11), inputs: inputs, parameters: .initial).isEmpty)
        let single = CurrentEnergyPolicy.predictedTimeline(from: F.at(12), until: F.at(12), inputs: inputs, parameters: .initial)
        #expect(single.count == 1 && single[0].at == F.at(12))
    }

    @Test("Through the policy: a 7 h night at 14:30 with no answer reads 'predicted low' since 13:50, until the horizon")
    func throughThePolicy() {
        let predicted = Self.timeline(GoldenDay.inputs(lastNightHours: 7))
        let reading = F.reading([], now: F.at(14, 30), predicted: predicted, fallback: .predicted)
        #expect(reading.source == .predicted && reading.band == .low)
        #expect(reading.observedAt == F.at(13, 50))
        #expect(reading.expiresAt == F.at(21, 5), "the next predicted change (drained)")
        #expect(reading.noReport == .notReported && reading.value == nil)
    }
}
