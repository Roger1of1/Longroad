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

    /// A zone of the picture the words sit on. Until 1 December 2026 there was another, the sky's middle (beside the sky's piece
    /// and the figure's head, flipping at 0.55 of the night), for the scene Home's notes and then the tour example's; it went with
    /// them (D-UI-23).
    public enum Zone: String, Sendable, CaseIterable {
        /// The verdict's block: the date and the sentence. At the top of a page behind Home's picture: its name (25 December 2026, D-UI-28).
        case skyTop
        /// The foot of the sky at the top of the Energy page, where each stretch of the day says how much energy there is (25 December 2026,
        /// D-UI-28).
        case skyFoot
        /// The ground: the Notebook's handle's caption.
        case ground
    }

    /// The night's share at which `zone`'s words turn to chalk.
    public static func flip(_ zone: Zone) -> Double {
        switch zone {
        case .skyTop: 0.30
        case .skyFoot: 0.67
        case .ground: 0.45
        }
    }

    /// The veil's strength (0 to 1) at the night's share `night`, linear between the points.
    private static func points(_ zone: Zone) -> [(night: Double, strength: Double)] {
        switch zone {
        case .skyTop:
            [(0.0, 0.05), (0.1, 0.2), (0.15, 0.4), (0.25, 0.5), (0.3, 0.6), (0.4, 0.5), (0.5, 0.3), (0.6, 0.0)]
        case .skyFoot:
            [
                (0.45, 0.0), (0.5, 0.1), (0.55, 0.26), (0.6, 0.38), (0.67, 0.5), (0.7, 0.46), (0.75, 0.34), (0.79, 0.22), (0.83, 0.05),
                (0.86, 0.0),
            ]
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
