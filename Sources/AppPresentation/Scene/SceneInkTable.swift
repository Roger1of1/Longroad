import Foundation

/// When the scene Home's words turn from the day's ink to chalk, and how strong the soft veil behind them is while they do (product v3,
/// 13 November 2026). The night falls on the picture from the top down and the hill follows last, so each zone of words flips at its
/// own share of the night (`SceneDaylight.night`); the ink never passes through grey, which no wash holds apart from. Round the flip the
/// wash is neither light enough for the ink nor dark enough for chalk, and a veil of the opposite tone lifts the contrast.
///
/// The numbers are derived and checked by `tools/watercolor-art/check_scene_ink.py` (`ZONES`), which holds every region of words to
/// 4.5:1 at the 5th percentile of its pixels over the whole of the evening's and the morning's fall in all three skies, and for the coast
/// by `tools/coast/ink.py`, which holds them so wherever the road has brought it: change both together. Foundation only.
public enum SceneInkTable {

    /// What the words lie on.
    public enum Picture: Sendable, Equatable {
        /// The painted sky and hill: Release's, and every picture's until 25 December 2026.
        case painted
        /// The coast he walks along on the scene Home (D-UI-27): the night falls down to the sea's horizon and no further, and under the
        /// road lies dark grass. `knowsRoad`: false where the recovery is not known, and the road and its grass are pale.
        case coast(knowsRoad: Bool)
        /// The coast at the top of a page: the night dims the whole low picture at once.
        case coastCloseUp
    }

    /// A zone of the picture the words sit on. Until 1 December 2026 there was another, the sky's middle (beside the sky's piece
    /// and the figure's head, flipping at 0.55 of the night), for the scene Home's notes and then the tour example's; it went with
    /// them (D-UI-23).
    public enum Zone: String, Sendable, CaseIterable {
        /// The date and the buttons beside it. At the top of a page behind Home's picture: its name (25 December 2026, D-UI-28).
        case skyTop
        /// The sentence under the date and what follows it. One with the date on the painted sky; the night reaches it later over the
        /// coast, where it falls less far (25 December 2026, D-UI-27).
        case sentence
        /// The same words over the coast where they are set larger than at the usual text size or come down lower (`sentence(on:)`): as
        /// far as the figure's head, where the evening stays light the longest. They turn when the sentence does, on a stronger veil. The
        /// date is in it too when nothing stands between them.
        case sentenceLow
        /// The foot of the sky at the top of the Energy page, where each stretch of the day says how much energy there is (25 December 2026,
        /// D-UI-28).
        case skyFoot
        /// The ground: the Notebook's handle and the line under it.
        case ground
    }

    /// How far under the safe top the sentence's own turn is held to 4.5:1 (points): a day's sentence and the line under it at the usual text
    /// size.
    public static let sentenceReach: Double = 190

    /// The zone of the words under the date. `reach`: how far under the safe top their column comes down (points); a landing card over them
    /// or a larger text size takes it past `sentenceReach`. `isLarge`: they are set larger than at the usual text size.
    public static func sentence(on picture: Picture, reach: Double, isLarge: Bool) -> Zone {
        switch picture {
        case .coast: isLarge || reach > sentenceReach ? .sentenceLow : .sentence
        case .painted, .coastCloseUp: .sentence
        }
    }

    /// How a zone's words turn: the night's share from which they are chalk (0: at every hour), and how strong their veil is (0 to 1) at the
    /// night's share, linear between the points.
    private struct Turn {
        let flip: Double
        let veil: [(night: Double, strength: Double)]
    }

    private static func turn(_ zone: Zone, on picture: Picture) -> Turn {
        switch (picture, zone) {
        case (.coast, .skyTop):
            Turn(flip: 0.33, veil: [
                (0.0, 0.08), (0.14, 0.08), (0.22, 0.26), (0.3, 0.47), (0.33, 0.52), (0.35, 0.42), (0.4, 0.34), (0.45, 0.25), (0.5, 0.1),
                (0.55, 0.02), (1.0, 0.02),
            ])
        case (.coast, .sentence):
            Turn(flip: 0.46, veil: [
                (0.2, 0.0), (0.26, 0.13), (0.3, 0.3), (0.35, 0.44), (0.4, 0.55), (0.46, 0.67), (0.55, 0.52), (0.6, 0.39), (0.65, 0.2),
                (0.7, 0.0),
            ])
        case (.coast, .sentenceLow):
            Turn(flip: 0.46, veil: [
                (0.13, 0.0), (0.21, 0.29), (0.26, 0.43), (0.35, 0.63), (0.4, 0.7), (0.46, 0.78), (0.56, 0.78), (0.6, 0.74), (0.65, 0.67),
                (0.7, 0.58), (0.74, 0.47), (0.88, 0.0),
            ])
        case (.coast(knowsRoad: true), .ground):
            Turn(flip: 0, veil: [(0.0, 0.57), (0.1, 0.42), (0.2, 0.34), (0.3, 0.25), (0.4, 0.14), (0.5, 0.0)])
        case (.coastCloseUp, .skyTop):
            Turn(flip: 0.4, veil: [
                (0.05, 0.0), (0.1, 0.09), (0.18, 0.24), (0.26, 0.4), (0.3, 0.46), (0.4, 0.57), (0.45, 0.49), (0.55, 0.36), (0.6, 0.26),
                (0.65, 0.15), (0.7, 0.09), (1.0, 0.09),
            ])
        case (.coastCloseUp, .skyFoot):
            Turn(flip: 0.63, veil: [
                (0.28, 0.0), (0.35, 0.11), (0.45, 0.24), (0.6, 0.42), (0.63, 0.46), (0.65, 0.41), (0.7, 0.31), (0.74, 0.19), (0.78, 0.05),
                (0.8, 0.0),
            ])
        // The painted sky's and the hill's; the grass of a road that is not known is as pale as the hill's wash.
        case (_, .skyTop), (_, .sentence), (_, .sentenceLow):
            Turn(flip: 0.3, veil: [
                (0.0, 0.05), (0.1, 0.2), (0.15, 0.4), (0.25, 0.5), (0.3, 0.6), (0.4, 0.5), (0.5, 0.3), (0.6, 0.0),
            ])
        case (_, .skyFoot):
            Turn(flip: 0.67, veil: [
                (0.45, 0.0), (0.5, 0.1), (0.55, 0.26), (0.6, 0.38), (0.67, 0.5), (0.7, 0.46), (0.75, 0.34), (0.79, 0.22), (0.83, 0.05),
                (0.86, 0.0),
            ])
        case (_, .ground):
            Turn(flip: 0.45, veil: [
                (0.0, 0.1), (0.15, 0.2), (0.3, 0.3), (0.45, 0.4), (0.5, 0.4), (0.6, 0.31), (0.7, 0.23), (0.8, 0.14), (0.88, 0.05),
                (0.92, 0.0),
            ])
        }
    }

    /// The night's share at which `zone`'s words turn to chalk; 0, they are chalk at every hour.
    public static func flip(_ zone: Zone, on picture: Picture = .painted) -> Double {
        turn(zone, on: picture).flip
    }

    /// The words are chalk in `zone` at `night` (the night's share, 0 to 1; not finite: the day's).
    public static func usesChalk(_ zone: Zone, on picture: Picture = .painted, night: Double) -> Bool {
        (night.isFinite ? night : 0) >= flip(zone, on: picture)
    }

    /// The veil's strength behind `zone`'s words at `night`.
    public static func veilStrength(_ zone: Zone, on picture: Picture = .painted, night: Double) -> Double {
        guard night.isFinite else { return 0 }
        let table = turn(zone, on: picture).veil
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

    /// The words lie on the coast's grass under a road that is known, which is dark at every hour.
    public static func isGrass(_ zone: Zone, on picture: Picture) -> Bool {
        zone == .ground && picture == .coast(knowsRoad: true)
    }

    /// `zone`'s quieter words are in the main ink too at `night`: over the coast while the night falls or lifts, where the quieter ink would
    /// need a veil so strong that it showed as a cloud of its own; and at every hour where they are set large or low, on the sea.
    public static func usesMainInkOnly(_ zone: Zone, on picture: Picture, night: Double) -> Bool {
        picture != .painted && (zone == .sentenceLow || (night > 0 && night < 1))
    }
}
