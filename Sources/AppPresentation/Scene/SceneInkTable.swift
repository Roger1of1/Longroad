import Foundation

/// When the scene Home's words turn from the day's ink to chalk, and how strong the soft veil behind them is while they do (product v3,
/// 13 November 2026). The night falls on the picture from the top down and the hill follows last, so each zone of words flips at its
/// own share of the night (`SceneDaylight.night`); the ink never passes through grey, which no wash holds apart from. Round the flip the
/// wash is neither light enough for the ink nor dark enough for chalk, and a veil of the opposite tone lifts the contrast.
///
/// The numbers are derived and checked by `tools/watercolor-art/check_scene_ink.py` (`ZONES`), which holds every region of words to
/// 4.5:1 at the 5th percentile of its pixels over the whole of the evening's and the morning's fall in all three skies: change both
/// together. Foundation only.
public enum SceneInkTable {

    /// A zone of the picture the words sit on.
    public enum Zone: String, Sendable, CaseIterable {
        /// The verdict's block: the date and the sentence.
        case skyTop
        /// Beside the sky's piece and the figure's head: the onboarding tour example's Energy note (the scene Home's notes there
        /// until 1 December 2026, D-UI-23).
        case skyMiddle
        /// The ground: the Notebook's handle (and the tour example's Recovery note; the scene Home's ground notes until
        /// 1 December 2026).
        case ground
    }

    /// The night's share at which `zone`'s words turn to chalk.
    public static func flip(_ zone: Zone) -> Double {
        switch zone {
        case .skyTop: 0.30
        case .skyMiddle: 0.55
        case .ground: 0.45
        }
    }

    /// The veil's strength (0 to 1) at the night's share `night`, linear between the points.
    private static func points(_ zone: Zone) -> [(night: Double, strength: Double)] {
        switch zone {
        case .skyTop:
            [(0.0, 0.05), (0.1, 0.2), (0.15, 0.4), (0.25, 0.5), (0.3, 0.6), (0.4, 0.5), (0.5, 0.3), (0.6, 0.0)]
        case .skyMiddle:
            [(0.0, 0.0), (0.3, 0.0), (0.35, 0.2), (0.4, 0.45), (0.45, 0.6), (0.55, 0.6), (0.65, 0.55), (0.72, 0.4), (0.8, 0.1), (0.85, 0.0)]
        case .ground:
            [(0.0, 0.1), (0.15, 0.2), (0.3, 0.3), (0.45, 0.4), (0.5, 0.4), (0.6, 0.28), (0.7, 0.15), (0.8, 0.03), (0.85, 0.0)]
        }
    }

    /// The words are chalk in `zone` at `night` (the night's share, 0 to 1; not finite: the day's).
    public static func usesChalk(_ zone: Zone, night: Double) -> Bool {
        night.isFinite && night >= flip(zone)
    }

    /// The veil's strength behind `zone`'s words at `night`.
    public static func veilStrength(_ zone: Zone, night: Double) -> Double {
        guard night.isFinite else { return 0 }
        let table = points(zone)
        guard let first = table.first, let last = table.last else { return 0 }
        if night <= first.night { return first.strength }
        if night >= last.night { return last.strength }
        for index in 1..<table.count where night <= table[index].night {
            let a = table[index - 1], b = table[index]
            let t: Double = (night - a.night) / (b.night - a.night)
            return a.strength + (b.strength - a.strength) * t
        }
        return last.strength
    }
}
