import Foundation

extension IssuedForecast {

    /// The forecast a just-written scene snapshot issues (LP3 preregistration section 2). Pure and deterministic; it changes no
    /// scene output (the snapshot is built first, independently).
    ///
    /// Returns nil, issuing nothing, when: there are no forecast inputs; the sky is blank (`emptySky` or no weather); the snapshot
    /// was generated before the forecast wake time; the target time is after `timelineEnd` (the end of the issued timeline:
    /// habitual bedtime, else wake + 16 h); or a model value is not finite.
    ///
    /// - `snapshot`: the snapshot as written. `issuedAt` is its `generatedAt`; both skies come from `SceneTimelineBuilder`.
    /// - `inputs` / `parameters`: the forecast inputs (with the daytime sleep known at issue, LP1) and personal parameters the
    ///   snapshot's timeline was computed with.
    /// - `timelineEnd`: the `until` the timeline was computed to.
    /// - `wakeSource`: where `inputs.wakeTime` came from (known only to the caller).
    public static func issue(
        snapshot: SceneSnapshot,
        inputs: ForecastInputs?,
        parameters: ForecastParameters,
        timelineEnd: Date,
        wakeSource: WakeSource
    ) -> IssuedForecast? {
        typealias Pilot = SceneConstants.Forecast.Issued
        guard let inputs, !snapshot.base.sketch.contains(.emptySky), snapshot.base.weather != nil else { return nil }
        let issuedAt = snapshot.generatedAt
        let target = issuedAt.addingTimeInterval(Pilot.horizon)
        guard issuedAt >= inputs.wakeTime, target <= timelineEnd else { return nil }
        guard let predicted = SceneTimelineBuilder.weather(at: target, base: snapshot.base, transitions: snapshot.weatherTimeline),
              let shown = SceneTimelineBuilder.weather(at: issuedAt, base: snapshot.base, transitions: snapshot.weatherTimeline)
        else { return nil }

        let s0 = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: parameters)
        let atIssue = TwoProcessModel.resistance(at: issuedAt, inputs: inputs, s0: s0, parameters: parameters)
        let atTarget = TwoProcessModel.resistance(at: target, inputs: inputs, s0: s0, parameters: parameters)
        guard s0.isFinite, atIssue.isFinite, atTarget.isFinite else { return nil }

        return IssuedForecast(
            issuedAt: issuedAt,
            issueSlot: slot(of: issuedAt),
            targetTime: target,
            horizon: Pilot.horizon,
            responseWindow: Pilot.responseWindow,
            outcome: .explicitEnergyResponse,
            predictedWeather: predicted,
            predictedBand: ForecastRatingBand(weather: predicted),
            shownWeather: shown,
            resistanceAtIssue: atIssue,
            resistanceAtTarget: atTarget,
            sceneVersion: SceneEngine.version,
            parameters: parameters,
            inputs: compactInputs(inputs, wakeSource: wakeSource, homeostaticAtWake: s0, issuedAt: issuedAt)
        )
    }

    /// floor(Unix seconds / `issueInterval`): the 30-minute issue slot containing `date`.
    public static func slot(of date: Date) -> Int {
        Int((date.timeIntervalSince1970 / SceneConstants.Forecast.Issued.issueInterval).rounded(.down))
    }

    /// The first instant of `slot`.
    public static func slotStart(_ slot: Int) -> Date {
        Date(timeIntervalSince1970: Double(slot) * SceneConstants.Forecast.Issued.issueInterval)
    }

    /// The daytime-sleep summary uses the forecast's own rule (`DaytimeSleep.knownIntervals`, LP1), so it counts exactly the naps
    /// that moved S and W in the issued prediction: none from `episodes` alone, none that became available after the issue time.
    static func compactInputs(_ inputs: ForecastInputs, wakeSource: WakeSource, homeostaticAtWake: Double, issuedAt: Date) -> Inputs {
        let ended = inputs.episodes.filter { $0.end > $0.start && $0.end <= issuedAt }
        let daytimeSleep = DaytimeSleep.knownIntervals(inputs: inputs)
        return Inputs(
            wakeTime: inputs.wakeTime,
            wakeSource: wakeSource,
            usesSteadyStateStart: inputs.usesSteadyStateStart,
            habitualWakeSecondsOfDay: inputs.habitualWakeSecondsOfDay,
            timezoneOffset: inputs.timezoneOffset,
            lastWorkoutEnd: inputs.lastWorkoutEnd,
            lastWorkoutIntensity: inputs.lastWorkoutIntensity,
            travel: inputs.travel,
            homeostaticAtWake: homeostaticAtWake,
            sleepEpisodeCount: inputs.episodes.count,
            latestSleepEnd: ended.map(\.end).max(),
            sleepEpisodesAfterWake: daytimeSleep.count,
            latestDaytimeSleepEnd: daytimeSleep.last?.end
        )
    }
}
