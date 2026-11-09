import SceneEngine

extension NotebookMark {
    /// The notebook's mark for a sky: clear, cloudy, rain. One mapping for Home's weather entry and page, the onboarding tour and
    /// the Live Activity (8 November 2026, UI review U11: each had its own copy). Apart from `NotebookMark.swift`, which imports
    /// only SwiftUI and Foundation; both targets link SceneEngine.
    static func weather(_ weather: Weather) -> NotebookMark {
        switch weather {
        case .clear: .weatherClear
        case .cloudy: .weatherCloudy
        case .rain: .weatherRain
        }
    }
}
