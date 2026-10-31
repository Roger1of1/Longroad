import Foundation

/// What the current-energy reading reads, as one value (LP4 design §5.1–§5.2; 31 October 2026): the scene day's explicit energy
/// answers, the recorded sleep starts that can cut them, the scene day's end and the predicted spirit timeline, the prediction already
/// gated by the sky (empty when the sky is blank, as `SceneComposer.spiritReading` gates it).
///
/// Each scene snapshot carries the inputs it was composed with (`SceneSnapshot.currentEnergyInputs`), so the reading can be taken at
/// any instant the snapshot is drawn from what was known when it was composed, never from anything recorded later. The check-in's
/// exposure takes it at the check-in's opening (the shadow reading, LP4 Step C evidence); Step C's timeline can change spirit on time
/// from it. Pure: `reading(at:)` is `CurrentEnergyPolicy.reading` on these values.
public struct CurrentEnergyInputs: Sendable, Equatable, Codable, Hashable {
    /// The scene day's explicit energy answers (`SceneInputs.currentEnergy`).
    public let reports: [CurrentEnergyReport]
    /// Starts of the sleep episodes recorded when the snapshot was composed (`SceneInputs.knownSleepStarts`).
    public let knownSleepStarts: [Date]
    /// The scene day's end (`SceneInputs.spiritHorizon`).
    public let horizon: Date?
    /// The predicted spirit timeline when the sky is drawn, else empty (`SceneInputs.predictedSpirit` behind `facts.hasSleepRecord`).
    public let predicted: [SpiritTransition]

    public init(reports: [CurrentEnergyReport], knownSleepStarts: [Date], horizon: Date?, predicted: [SpiritTransition]) {
        self.reports = reports
        self.knownSleepStarts = knownSleepStarts
        self.horizon = horizon
        self.predicted = predicted
    }

    /// The values `SceneComposer.spiritReading` reads from composer inputs: the prediction only when the sky is drawn
    /// (`facts.hasSleepRecord`, the gate that blanks the weather), so spirit is predicted exactly when the sky is.
    public init(_ inputs: SceneInputs) {
        self.init(
            reports: inputs.currentEnergy,
            knownSleepStarts: inputs.knownSleepStarts,
            horizon: inputs.spiritHorizon,
            predicted: inputs.facts.hasSleepRecord ? inputs.predictedSpirit : []
        )
    }

    /// The reading at `now` (`CurrentEnergyPolicy.reading`): a valid answer, else the prediction marked `.predicted`, else unknown.
    /// `fallback` defaults to the build's (`CurrentEnergyPolicy.fallback`).
    public func reading(at now: Date, fallback: CurrentEnergyPolicy.Fallback = CurrentEnergyPolicy.fallback) -> SpiritReading {
        CurrentEnergyPolicy.reading(
            reports: reports, knownSleepStarts: knownSleepStarts, horizon: horizon, predicted: predicted, now: now, fallback: fallback
        )
    }

    /// The body's prediction alone at `now`, whatever the answers and the fallback: the band a `.predicted` reading would show. nil
    /// before the timeline's first point or without one (no forecast, or a blank sky).
    public func predictedBand(at now: Date) -> SpiritBand? {
        CurrentEnergyPolicy.prediction(predicted, at: now, horizon: horizon)?.band
    }
}
