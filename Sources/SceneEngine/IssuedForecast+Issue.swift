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
    /// - `trigger`: the snapshot row's `reason` (LP6 `issueTrigger`).
    ///
    /// LP6 (protocol section 11): the record also keeps the complete `inputs` (available at `issuedAt`, the refresh's read time) and
    /// F0-fixed, the band under `referenceParameters` (`referenceForecast`; nil only if its R(target) is not finite, which never
    /// stops the issue: LP3's cadence does not depend on it). The shadow block is added by the caller once the person's history is
    /// read (`withShadowForecasts`), so this function stays a function of the snapshot and its inputs.
    public static func issue(
        snapshot: SceneSnapshot,
        inputs: ForecastInputs?,
        parameters: ForecastParameters,
        timelineEnd: Date,
        wakeSource: WakeSource,
        trigger: String? = nil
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
            inputs: compactInputs(inputs, wakeSource: wakeSource, homeostaticAtWake: s0, issuedAt: issuedAt),
            forecastInputs: inputs,
            inputsAvailableAt: issuedAt,
            referenceForecast: referenceForecast(inputs: inputs, targetTime: target),
            issueTrigger: trigger
        )
    }

    // MARK: - LP6: recomputation from stored inputs (protocol section 11, LP3 item 5)

    /// The reference parameters of F0-fixed and C1 (LP6 protocol section 5): the specification's initial values, all 15 fields, plus
    /// the fixed `SceneConstants.Forecast` values the trajectory uses.
    public static let referenceParameters = ForecastParameters.initial

    /// The weather the scene's timeline shows at `target` for `inputs` and `parameters`: the 5-minute timeline from the wake
    /// (`WeatherForecaster.timeline`, hysteresis carried along), its last transition at or before `target`. This is the weather the
    /// snapshot's timeline (computed from the wake to the timeline end) shows at `target`, bit for bit: every grid point up to
    /// `target` and its clear window are the same whatever the end. nil when `target` is before the wake.
    public static func weather(at target: Date, inputs: ForecastInputs, parameters: ForecastParameters) -> Weather? {
        guard target >= inputs.wakeTime else { return nil }
        return WeatherForecaster.timeline(
            from: inputs.wakeTime, until: target, step: SceneConstants.Forecast.timelineStep, inputs: inputs, parameters: parameters
        ).last?.weather
    }

    /// F0-fixed for `inputs` at `targetTime` under `reference`; nil when the weather is undefined or R(target) is not finite.
    static func referenceForecast(
        inputs: ForecastInputs, targetTime: Date, reference: ForecastParameters = IssuedForecast.referenceParameters
    ) -> ReferenceForecast? {
        guard let weather = weather(at: targetTime, inputs: inputs, parameters: reference) else { return nil }
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: reference)
        let atTarget = TwoProcessModel.resistance(at: targetTime, inputs: inputs, s0: s0, parameters: reference)
        guard atTarget.isFinite else { return nil }
        return ReferenceForecast(
            parameters: reference, weather: weather, band: ForecastRatingBand(weather: weather), resistanceAtTarget: atTarget
        )
    }

    /// F0-display recomputed from the stored inputs and the stored production parameters; nil without stored inputs.
    public var recomputedWeather: Weather? {
        forecastInputs.flatMap { Self.weather(at: targetTime, inputs: $0, parameters: parameters) }
    }

    /// F0-fixed recomputed from the stored inputs and the stored reference parameters; nil without either.
    public var recomputedReferenceForecast: ReferenceForecast? {
        guard let inputs = forecastInputs, let stored = referenceForecast else { return nil }
        return Self.referenceForecast(inputs: inputs, targetTime: targetTime, reference: stored.parameters)
    }

    /// Whether the stored F0-fixed recomputes from the stored record (`ReferenceForecast.isReproduced(by:)`); nil without stored
    /// inputs or F0-fixed.
    public var reproducesReferenceForecast: Bool? {
        guard forecastInputs != nil, let stored = referenceForecast else { return nil }
        return stored.isReproduced(by: recomputedReferenceForecast)
    }

    /// This record with its shadow block (nil leaves it without one). Used once, before the record is first stored.
    public func withShadowForecasts(_ entries: [ShadowForecast]?) -> IssuedForecast {
        IssuedForecast(
            issuedAt: issuedAt, issueSlot: issueSlot, targetTime: targetTime, horizon: horizon, responseWindow: responseWindow,
            outcome: outcome, predictedWeather: predictedWeather, predictedBand: predictedBand, shownWeather: shownWeather,
            resistanceAtIssue: resistanceAtIssue, resistanceAtTarget: resistanceAtTarget, sceneVersion: sceneVersion,
            parameters: parameters, inputs: inputs, forecastInputs: forecastInputs, inputsAvailableAt: inputsAvailableAt,
            referenceForecast: referenceForecast, issueTrigger: issueTrigger, shadowForecasts: entries,
            sharedSleepInputs: sharedSleepInputs
        )
    }

    /// How far a recomputed R(target) of F0-fixed may lie from the stored one and still reproduce it (LP6 protocol section 11, LP3
    /// item 5). The stored value was computed at issue from the instants in memory; the record keeps them as seconds since 1970
    /// (`CanonicalJSON`), and an instant with a sub-second part (every real snapshot time, and wake times read from the devices)
    /// comes back from that round trip one ulp off for about half of them: about 1.2e-7 s for an instant in 2026. R(target) is of
    /// order 1 and moves by much less than 1e-4 per second (its processes have time constants of hours), so the shift moves it by
    /// less than 1e-11 (at most 1.4e-12 over the 3,600 records of `IssuedForecastReproducibilityTests.f0Reproducible`, 31 October
    /// 2026); 1e-9 leaves a wide margin, while a real difference (another parameter, input or target) moves R by far more. Weather
    /// and band, which are what is scored, are still compared exactly.
    public static let referenceResistanceTolerance: Double = 1e-9

    /// The record's id (LP6 protocol section 11): "issued." followed by the Unix seconds of `issuedAt` (Swift's shortest round-trip
    /// form, the same on every platform). Derived, not stored: `issuedAt` never changes.
    public var recordID: String {
        "issued.\(issuedAt.timeIntervalSince1970)"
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
