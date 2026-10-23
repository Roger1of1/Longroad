import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// LP3: the issued-forecast record and the pure issue function (docs/plans/2026-10-22-lp3-issued-forecast-evaluation.md).
@Suite("IssuedForecast: issue function and record")
struct IssuedForecastTests {

    private static func at(_ hour: Double) -> Date { GoldenDay.at(day: 0, hour: hour) }

    private static func base(weather: Weather?, sketch: SketchFlags = []) -> SceneParameters {
        SceneParameters(
            slopeTier: .gentle, position: 0.5, projectedPosition: 0.7, weather: weather,
            body: .level, spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .standing,
            keyframePhase: 0, sketch: sketch, figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
    }

    private static func snapshot(at hour: Double, weather: Weather? = .clear, sketch: SketchFlags = [], timeline: [WeatherTransition]) -> SceneSnapshot {
        SceneSnapshot(
            base: base(weather: weather, sketch: sketch), generatedAt: at(hour), weatherTimeline: timeline, postureTimeline: [],
            eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil
        )
    }

    /// Clear from 07:00, cloudy from 13:00, rain from 15:00, cloudy again from 16:00.
    private static let timeline = [
        WeatherTransition(at: at(7), weather: .clear),
        WeatherTransition(at: at(13), weather: .cloudy),
        WeatherTransition(at: at(15), weather: .rain),
        WeatherTransition(at: at(16), weather: .cloudy),
    ]

    private static func issue(
        _ snapshot: SceneSnapshot, inputs: ForecastInputs? = GoldenDay.inputs(), timelineEnd: Date = at(23),
        wakeSource: IssuedForecast.WakeSource = .mainSleep
    ) -> IssuedForecast? {
        IssuedForecast.issue(snapshot: snapshot, inputs: inputs, parameters: .initial, timelineEnd: timelineEnd, wakeSource: wakeSource)
    }

    @Test("The prediction is the sky the snapshot shows at issue + 60 min, banded by R-P7-32; the shown sky is the one at issue")
    func predictsSnapshotSkyAtTarget() throws {
        let forecast = try #require(Self.issue(Self.snapshot(at: 14.25, weather: .cloudy, timeline: Self.timeline)))
        #expect(forecast.issuedAt == Self.at(14.25))
        #expect(forecast.targetTime == Self.at(15.25))
        #expect(forecast.horizon == 3_600)
        #expect(forecast.responseWindow == 900)
        #expect(forecast.outcome == .explicitEnergyResponse)
        #expect(forecast.predictedWeather == .rain)
        #expect(forecast.predictedBand == .low)
        #expect(forecast.shownWeather == .cloudy)
        #expect(forecast.sceneVersion == SceneEngine.version)
        #expect(forecast.parameters == .initial)

        let clear = try #require(Self.issue(Self.snapshot(at: 9, timeline: Self.timeline)))
        #expect(clear.predictedWeather == .clear)
        #expect(clear.predictedBand == .high)
        let cloudy = try #require(Self.issue(Self.snapshot(at: 15.5, weather: .rain, timeline: Self.timeline)))
        #expect(cloudy.predictedWeather == .cloudy)
        #expect(cloudy.predictedBand == .mid)
        #expect(cloudy.shownWeather == .rain)
    }

    @Test("The prediction equals what SceneTimelineBuilder renders at the target (the widget's own expansion)")
    func matchesTimelineExpansion() throws {
        for hour in stride(from: 7.0, through: 21.5, by: 0.25) {
            let snapshot = Self.snapshot(at: hour, timeline: Self.timeline)
            let forecast = try #require(Self.issue(snapshot))
            let rendered = SceneTimelineBuilder.parameters(at: forecast.targetTime, snapshot: snapshot).weather
            #expect(rendered == forecast.predictedWeather)
        }
    }

    @Test("Model values are the two-process resistance at issue and target under the same inputs and parameters")
    func storesModelValues() throws {
        let inputs = GoldenDay.inputs()
        let forecast = try #require(Self.issue(Self.snapshot(at: 10, timeline: Self.timeline), inputs: inputs))
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: .initial)
        #expect(forecast.inputs.homeostaticAtWake == s0)
        #expect(forecast.resistanceAtIssue == TwoProcessModel.resistance(at: Self.at(10), inputs: inputs, s0: s0, parameters: .initial))
        #expect(forecast.resistanceAtTarget == TwoProcessModel.resistance(at: Self.at(11), inputs: inputs, s0: s0, parameters: .initial))
    }

    @Test("Nothing is issued without inputs, with a blank sky, before wake, or when the target is past the timeline end")
    func refusals() {
        let ordinary = Self.snapshot(at: 10, timeline: Self.timeline)
        #expect(Self.issue(ordinary) != nil)
        #expect(Self.issue(ordinary, inputs: nil) == nil)
        #expect(Self.issue(Self.snapshot(at: 10, weather: nil, sketch: [.emptySky], timeline: Self.timeline)) == nil)
        #expect(Self.issue(Self.snapshot(at: 10, weather: nil, timeline: Self.timeline)) == nil)
        #expect(Self.issue(Self.snapshot(at: 10, sketch: [.emptySky], timeline: Self.timeline)) == nil)
        // GoldenDay wakes at 07:00.
        #expect(Self.issue(Self.snapshot(at: 6.5, timeline: Self.timeline)) == nil)
        #expect(Self.issue(Self.snapshot(at: 7, timeline: Self.timeline)) != nil)
        // Target exactly at the end is still covered; one second later is not.
        #expect(Self.issue(Self.snapshot(at: 22, timeline: Self.timeline), timelineEnd: Self.at(23)) != nil)
        #expect(Self.issue(Self.snapshot(at: 22, timeline: Self.timeline), timelineEnd: Self.at(23).addingTimeInterval(-1)) == nil)
    }

    @Test("Slots are 30-minute floors of Unix time; slotStart inverts slot")
    func slots() {
        let start = Date(timeIntervalSince1970: 1_800 * 1_000_000)
        #expect(IssuedForecast.slot(of: start) == 1_000_000)
        #expect(IssuedForecast.slot(of: start.addingTimeInterval(1_799.999)) == 1_000_000)
        #expect(IssuedForecast.slot(of: start.addingTimeInterval(1_800)) == 1_000_001)
        #expect(IssuedForecast.slot(of: start.addingTimeInterval(-0.001)) == 999_999)
        #expect(IssuedForecast.slotStart(1_000_000) == start)
        #expect(IssuedForecast.slot(of: Date(timeIntervalSince1970: -1)) == -1)
    }

    @Test("Compact inputs describe what was known at issue: completed naps after wake and the latest known sleep end")
    func compactInputs() throws {
        let nap = SleepEpisode(start: Self.at(13), end: Self.at(13.5))
        let inputs = GoldenDay.inputs(nap: nap, workoutEnd: Self.at(9), workoutIntensity: .longOrHard)
        let beforeNapEnds = try #require(Self.issue(Self.snapshot(at: 13.25, timeline: Self.timeline), inputs: inputs))
        #expect(beforeNapEnds.inputs.sleepEpisodesAfterWake == 0)
        #expect(beforeNapEnds.inputs.latestSleepEnd == Self.at(7))
        #expect(beforeNapEnds.inputs.sleepEpisodeCount == inputs.episodes.count)
        let afterNap = try #require(Self.issue(Self.snapshot(at: 14, timeline: Self.timeline), inputs: inputs, wakeSource: .firstHeartRate))
        #expect(afterNap.inputs.sleepEpisodesAfterWake == 1)
        #expect(afterNap.inputs.latestSleepEnd == Self.at(13.5))
        #expect(afterNap.inputs.wakeSource == .firstHeartRate)
        #expect(afterNap.inputs.wakeTime == inputs.wakeTime)
        #expect(afterNap.inputs.lastWorkoutEnd == Self.at(9))
        #expect(afterNap.inputs.lastWorkoutIntensity == .longOrHard)
        #expect(afterNap.inputs.timezoneOffset == inputs.timezoneOffset)
        #expect(afterNap.inputs.habitualWakeSecondsOfDay == inputs.habitualWakeSecondsOfDay)
        #expect(afterNap.inputs.usesSteadyStateStart == inputs.usesSteadyStateStart)
    }

    @Test("The record round-trips through CanonicalJSON and the event kind is stable")
    func codableRoundTrip() throws {
        let inputs = GoldenDay.inputs(workoutEnd: Self.at(9))
        let forecast = try #require(Self.issue(Self.snapshot(at: 12, timeline: Self.timeline), inputs: inputs, wakeSource: .clockFallback))
        let data = try CanonicalJSON.encode(forecast)
        #expect(try CanonicalJSON.decode(IssuedForecast.self, from: data) == forecast)
        #expect(IssuedForecast.eventKind == "issuedForecast")
        #expect(IssuedForecast.Outcome.explicitEnergyResponse.rawValue == "explicitEnergyResponse")
        #expect(IssuedForecast.WakeSource.allCases.map(\.rawValue) == ["mainSleep", "firstHeartRate", "clockFallback"])
    }

    @Test("Issuing does not change the snapshot's own expansion (no scene output change)")
    func doesNotTouchSnapshot() throws {
        let snapshot = Self.snapshot(at: 10, timeline: Self.timeline)
        let before = SceneTimelineBuilder.entries(snapshot: snapshot, from: Self.at(10), until: Self.at(23))
        _ = Self.issue(snapshot)
        #expect(SceneTimelineBuilder.entries(snapshot: snapshot, from: Self.at(10), until: Self.at(23)) == before)
        #expect(SceneEngine.version == "3.6.0")
    }
}
