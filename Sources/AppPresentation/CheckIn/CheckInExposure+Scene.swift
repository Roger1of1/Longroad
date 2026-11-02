import Foundation
import Insights
import SceneEngine

/// The scene's side of a check-in's exposure (LP6 protocol section 3; 31 October 2026): Insights keeps the exposure in neutral terms,
/// this maps the drawn picture into them. Pure.
extension CheckInExposure {

    /// The exposure of a picture as drawn: `parameters` are what the screen draws at `shownAt`, from `snapshot` (nil = the line-art
    /// picture, no snapshot drawn). A blank sky (`emptySky`, or no weather) is no sky; the spirit is the band whose render vector
    /// the figure wears. The shadow spirit is the current-energy reading at `shownAt` from the inputs `snapshot` was composed with
    /// (31 October 2026; `shadowSpirit(of:at:)`), nil without a snapshot or inputs.
    public init(drawn parameters: SceneParameters, snapshot: SceneSnapshot?, shownAt: Date) {
        let weather: Weather? = parameters.sketch.contains(.emptySky) ? nil : parameters.weather
        self.init(
            shownAt: shownAt,
            sky: weather.map(Self.shownSky),
            spirit: Self.band(of: parameters).map(Self.shownSpirit),
            snapshotGeneratedAt: snapshot?.generatedAt,
            sceneVersion: parameters.sceneVersion,
            shadowSpirit: snapshot.flatMap { Self.shadowSpirit(of: $0, at: shownAt) }
        )
    }

    /// LP4 Step C evidence (31 October 2026): what the figure's spirit would show at `date` under `.currentEnergy`, from the inputs
    /// `snapshot` carries (`SceneSnapshot.spiritReading(at:)` with the build's fallback), and the body's prediction alone, in neutral
    /// terms. Only what was known when `snapshot` was composed takes part: a check-in opened at `date` is answered and stored later,
    /// so its own answer is never in it. nil when the snapshot carries no inputs (written before them).
    static func shadowSpirit(of snapshot: SceneSnapshot, at date: Date) -> ShadowSpirit? {
        guard let inputs = snapshot.currentEnergyInputs else { return nil }
        let reading: SpiritReading = inputs.reading(at: date)
        return ShadowSpirit(
            source: shadowSource(reading.source),
            band: reading.band.map(Self.shownSpirit),
            value: reading.value,
            observedAt: reading.observedAt,
            expiresAt: reading.expiresAt,
            noReport: reading.noReport.map(Self.shadowNoReport),
            lastReportAt: reading.lastReportAt,
            bodyPrediction: inputs.predictedBand(at: date).map(Self.shownSpirit),
            rulesVersion: SceneConstants.Scene.CurrentEnergy.rulesVersion
        )
    }

    static func shadowSource(_ source: SpiritReading.Source) -> ShadowSpirit.Source {
        switch source {
        case .reported: .reported
        case .predicted: .predicted
        case .unknown: .unknown
        }
    }

    static func shadowNoReport(_ reason: SpiritReading.NoReport) -> ShadowSpirit.NoReport {
        switch reason {
        case .notReported: .notReported
        case .expired: .expired
        case .notAssessed: .notAssessed
        }
    }

    static func shownSky(_ weather: Weather) -> Sky {
        switch weather {
        case .clear: .clear
        case .cloudy: .cloudy
        case .rain: .rain
        }
    }

    static func shownSpirit(_ band: SpiritBand) -> CheckInExposure.Spirit {
        switch band {
        case .high: .high
        case .steady: .steady
        case .low: .low
        case .drained: .drained
        }
    }

    /// The band whose render vector the figure of `parameters` wears (the composer only ever draws one of the four); nil otherwise.
    static func band(of parameters: SceneParameters) -> SpiritBand? {
        SpiritBand.allCases.first { $0.spirit == parameters.spirit }
    }
}
