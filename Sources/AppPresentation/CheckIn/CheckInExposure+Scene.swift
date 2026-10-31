import Foundation
import Insights
import SceneEngine

/// The scene's side of a check-in's exposure (LP6 protocol section 3; 31 October 2026): Insights keeps the exposure in neutral terms,
/// this maps the drawn picture into them. Pure.
extension CheckInExposure {

    /// The exposure of a picture as drawn: `parameters` are what the screen draws at `shownAt`, from `snapshot` (nil = the line-art
    /// picture, no snapshot drawn). A blank sky (`emptySky`, or no weather) is no sky; the spirit is the band whose render vector
    /// the figure wears.
    public init(drawn parameters: SceneParameters, snapshot: SceneSnapshot?, shownAt: Date) {
        let weather: Weather? = parameters.sketch.contains(.emptySky) ? nil : parameters.weather
        self.init(
            shownAt: shownAt,
            sky: weather.map(Self.shownSky),
            spirit: Self.band(of: parameters).map(Self.shownSpirit),
            snapshotGeneratedAt: snapshot?.generatedAt,
            sceneVersion: parameters.sceneVersion
        )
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
