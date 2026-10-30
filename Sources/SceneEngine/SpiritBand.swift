import Foundation

/// The four spirit bands (LP4 design §4.2, `docs/plans/2026-10-22-lp4-scene-axes-design.md`). The render vectors stay in
/// `SceneConstants.Scene.SpiritByTier`; a band only names which of the four the figure wears, so no new art is needed.
///
/// Ordered from most to least energy. The names are the ones VoiceOver already uses for spirit (`SceneVocabulary`).
public enum SpiritBand: String, Sendable, Codable, CaseIterable, Hashable {
    case high
    case steady
    case low
    case drained

    /// LP4-D5 band mapping of an explicit 1…5 energy answer: 1 drained, 2 low, 3 steady, 4–5 high. Outside 1…5 → nil.
    public init?(energy: Int) {
        switch energy {
        case 1: self = .drained
        case 2: self = .low
        case 3: self = .steady
        case 4, 5: self = .high
        default: return nil
        }
    }

    /// The render vector this band draws: high = the Go vector, steady = Steady, low = Care, drained = Recover.
    public var spirit: Spirit {
        switch self {
        case .high: SceneConstants.Scene.SpiritByTier.go
        case .steady: SceneConstants.Scene.SpiritByTier.steady
        case .low: SceneConstants.Scene.SpiritByTier.care
        case .drained: SceneConstants.Scene.SpiritByTier.recover
        }
    }

    /// 0 for high … 3 for drained (the order of `allCases`). Used for "lower energy than" comparisons in tests and reports.
    public var depth: Int {
        switch self {
        case .high: 0
        case .steady: 1
        case .low: 2
        case .drained: 3
        }
    }
}
