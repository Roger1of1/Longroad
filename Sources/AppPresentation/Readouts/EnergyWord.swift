import SceneEngine

/// The three words energy has everywhere: High, Medium, Low (D-UI-25, the plan's 2.1). The sky and the person's own answer are told
/// in the same three, so that they can be set side by side.
public enum EnergyWord: String, Sendable, Hashable, CaseIterable {
    case high
    case medium
    case low

    /// The sky's: clear, cloudy, rain.
    public init(_ weather: Weather) {
        switch weather {
        case .clear: self = .high
        case .cloudy: self = .medium
        case .rain: self = .low
        }
    }

    /// An answer's band; the two low ones share a word.
    public init(_ band: SpiritBand) {
        switch band {
        case .high: self = .high
        case .steady: self = .medium
        case .low, .drained: self = .low
        }
    }
}
